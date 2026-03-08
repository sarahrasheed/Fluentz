import json
from datetime import datetime
from typing import List, Dict, Any

from fastapi import APIRouter, HTTPException, status, Depends
from pydantic import BaseModel, Field
from bson import ObjectId
from sqlalchemy.orm import Session
from sqlalchemy import select

from .mongo import db
from .ws import connections
from .db import get_db
from .models import User, LearnerProfile



router = APIRouter()

# =========================================================
# Models
# =========================================================
class ConnectionRequestCreate(BaseModel):
    sender_id: str
    receiver_id: str
    target_language: str
    sender_name: str
    receiver_name: str


class ConnectionRequestDB(ConnectionRequestCreate):
    status: str = "pending"
    created_at: datetime = Field(default_factory=datetime.utcnow)


class RatingIn(BaseModel):
    rater_id: str
    rated_id: str
    rating: int = Field(..., ge=1, le=5)


class ConnectionResponseIn(BaseModel):
    request_id: str
    action: str  # accept / reject


# =========================================================
# Helpers
# =========================================================
def normalize_id(v: Any) -> str:
    return str(v).strip().lower()


def normalize_doc(doc: Dict) -> Dict:
    out = {}
    for k, v in doc.items():
        out[k] = str(v) if isinstance(v, ObjectId) else v
    return out


async def safe_send(user_id: str, payload: Dict):
    if not user_id:
        return

    key = normalize_id(user_id)
    ws = connections.get(key)

    if not ws:
        print(f"[safe_send] no websocket for '{key}'")
        return

    try:
        await ws.send_text(json.dumps(payload, default=str))
    except Exception as e:
        print(f"[safe_send] error → {e}")
        connections.pop(key, None)


# =========================================================
# CONNECTION REQUEST
# =========================================================
@router.post("/connection_request", status_code=status.HTTP_201_CREATED)
async def send_request(req: ConnectionRequestCreate):
    sender = normalize_id(req.sender_id)
    receiver = normalize_id(req.receiver_id)
    target_language = req.target_language.strip().lower()
    sender_name = req.sender_name.strip()
    receiver_name = req.receiver_name.strip()

    if sender == receiver:
        raise HTTPException(400, "Cannot send request to yourself")

    existing = await db["connection_requests"].find_one({
        "sender_id": sender,
        "receiver_id": receiver,
        "status": "pending"
    })

    if existing:
        return {
            "msg": "Already requested",
            "request_id": str(existing["_id"])
        }

    doc = {
        "sender_id": sender,
        "sender_name": sender_name,
        "receiver_id": receiver,
        "receiver_name": receiver_name,
        "target_language": target_language,
        "status": "pending",
        "created_at": datetime.utcnow()
    }

    res = await db["connection_requests"].insert_one(doc)

    await safe_send(receiver, {
        "action": "incoming_request",
        "payload": {
            "sender_id": sender,
            "sender_name": sender_name,
            "receiver_id": receiver,
            "receiver_name": receiver_name,
            "target_language": target_language,
            "request_id": str(res.inserted_id),
        }
    })

    return {
        "msg": "Request sent",
        "request_id": str(res.inserted_id)
    }


# =========================================================
# GET PENDING REQUESTS
# =========================================================
@router.get("/connection_requests/{user_id}", response_model=List[Dict])
async def get_requests(user_id: str, sql_db: Session = Depends(get_db)):
    uid = normalize_id(user_id)

    reqs = await db["connection_requests"].find({
        "receiver_id": uid,
        "status": "pending"
    }).to_list(200)

    result = []
    for r in reqs:
        r = normalize_doc(r)

        sender_id_str = str(r.get("sender_id", "")).strip()
        sender_name = r.get("sender_name", "") or ""
        sender_photo_url = ""

        try:
            sender_id_int = int(sender_id_str)

            user = sql_db.execute(
                select(User).where(User.id == sender_id_int)
            ).scalar_one_or_none()

            lp = sql_db.execute(
                select(LearnerProfile).where(LearnerProfile.user_id == sender_id_int)
            ).scalar_one_or_none()

            if user and getattr(user, "full_name", None):
                sender_name = user.full_name

            if lp and getattr(lp, "profile_photo_url", None):
                sender_photo_url = lp.profile_photo_url or ""
        except Exception:
            pass

        result.append({
            "_id": r["_id"],
            "sender_id": r.get("sender_id", ""),
            "sender_name": sender_name,
            "sender_photo_url": sender_photo_url,
            "receiver_id": r.get("receiver_id", ""),
            "receiver_name": r.get("receiver_name", ""),
            "target_language": r.get("target_language", ""),
            "status": r.get("status", "pending"),
            "created_at": r.get("created_at"),
        })

    return result


# =========================================================
# ACCEPT / REJECT
# =========================================================
@router.post("/connection_response")
async def respond(req: ConnectionResponseIn, sql_db: Session = Depends(get_db)):
    action = req.action.lower()

    conn_req = await db["connection_requests"].find_one({
        "_id": ObjectId(req.request_id)
    })

    if not conn_req:
        raise HTTPException(404, "Request not found")

    sender_id = normalize_id(conn_req["sender_id"])
    receiver_id = normalize_id(conn_req["receiver_id"])

    if action == "accept":
        # ✅ get real names from SQL
        sender_name = conn_req.get("sender_name", "") or ""
        receiver_name = conn_req.get("receiver_name", "") or ""

        try:
            sender_user = sql_db.execute(
                select(User).where(User.id == int(sender_id))
            ).scalar_one_or_none()

            receiver_user = sql_db.execute(
                select(User).where(User.id == int(receiver_id))
            ).scalar_one_or_none()

            if sender_user and getattr(sender_user, "full_name", None):
                sender_name = sender_user.full_name

            if receiver_user and getattr(receiver_user, "full_name", None):
                receiver_name = receiver_user.full_name
        except Exception:
            pass

        existing_connection = await db["connections"].find_one({
            "$or": [
                {"user1_id": sender_id, "user2_id": receiver_id},
                {"user1_id": receiver_id, "user2_id": sender_id},
            ]
        })

        if not existing_connection:
            await db["connections"].insert_one({
                "user1_id": sender_id,
                "user1_name": sender_name,
                "user2_id": receiver_id,
                "user2_name": receiver_name,
                "target_language": conn_req.get("target_language", ""),
                "created_at": datetime.utcnow()
            })

        await db["connection_requests"].update_one(
            {"_id": ObjectId(req.request_id)},
            {"$set": {"status": "accepted"}}
        )

        await safe_send(sender_id, {
            "action": "connection_accepted",
            "payload": {
                "other_user_id": receiver_id,
                "other_user_name": receiver_name
            }
        })

        await safe_send(receiver_id, {
            "action": "connection_accepted",
            "payload": {
                "other_user_id": sender_id,
                "other_user_name": sender_name
            }
        })

        return {"msg": "accepted"}

    await db["connection_requests"].update_one(
        {"_id": ObjectId(req.request_id)},
        {"$set": {"status": "rejected"}}
    )

    return {"msg": "rejected"}


# =========================================================
# GET CONNECTIONS
# =========================================================
@router.get("/connections/{user_id}")
async def get_connections(user_id: str):
    uid = normalize_id(user_id)

    conns = await db["connections"].find({
        "$or": [{"user1_id": uid}, {"user2_id": uid}]
    }).to_list(500)

    out = []
    for c in conns:
        c = normalize_doc(c)
        other_id = c["user2_id"] if c["user1_id"] == uid else c["user1_id"]
        other_name = c["user2_name"] if c["user1_id"] == uid else c["user1_name"]
        out.append({
            "connection_id": c["_id"],
            "user_id": other_id,
            "user_name": other_name,
            "created_at": c.get("created_at")
        })

    return {
        "user_id": uid,
        "connections": out
    }


@router.get("/user_connections/{user_id}", response_model=List[Dict])
async def get_user_connections(user_id: str):
    uid = normalize_id(user_id)

    conns = await db["connections"].find({
        "$or": [{"user1_id": uid}, {"user2_id": uid}]
    }).to_list(500)

    result = []
    for c in conns:
        c = normalize_doc(c)
        other_id = c["user2_id"] if c["user1_id"] == uid else c["user1_id"]
        other_name = c["user2_name"] if c["user1_id"] == uid else c["user1_name"]
        result.append({
            "user_id": other_id,
            "user_name": other_name,
            "connected_at": c.get("created_at", "")
        })

    return result