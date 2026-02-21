# daily_challenges_routes.py  (Motor Async version)

import os
from datetime import datetime, date, time, timedelta, timezone
from typing import Dict, Any, Optional, List
from .models import AnswerOnePayload,SubmitResponse
from dotenv import load_dotenv
from fastapi import APIRouter, HTTPException
from zoneinfo import ZoneInfo
from pydantic import BaseModel
# ✅ استيراد db من ملف المونغو (Motor)Pay
from .mongo import db  # <-- غيّر الاسم إذا ملفك اسمه غير هيك



from .generator import (
    ERROR_TYPES,
    aggregate_mistakes,
    select_six_questions,
    _lang_norm,
    is_correct_answer,
)

router = APIRouter()

load_dotenv()
TZ = ZoneInfo(os.getenv("TZ_NAME", "Asia/Hebron"))

# ✅ Collections من نفس db الموجود بملف mongo_db.py
users_collection = db["users"]
print("Ibraheem Nasser Hello Dailu Challange")
daily_challenges_collection = db["daily_challenges"]
messages_collection = db["chat"]
print("Ibraheem Nasser Hello Dailu Challange 2")
# (اختياري) indexes — Motor لازم await
@router.on_event("startup")
async def _ensure_indexes():
    try:
        await users_collection.create_index("user_id", unique=True)
        await daily_challenges_collection.create_index([("user_id", 1), ("challenge_date", 1)], unique=True)
        await messages_collection.create_index([("sender_id", 1), ("created_at", 1)])
    except Exception:
        pass




# ---------- Helpers ----------
def _today_local() -> date:
    return datetime.now(TZ).date()

def _yesterday_local() -> date:
    return _today_local() - timedelta(days=1)

def _end_of_today_local_iso() -> str:
    today = _today_local()
    end_dt = datetime.combine(today, time(23, 59, 59), tzinfo=TZ)
    return end_dt.isoformat()

async def _ensure_user(user_id: str) -> Dict[str, Any]:
    user = await users_collection.find_one({"user_id": user_id})
    if user:
        return user

    doc = {
        "user_id": user_id,
        "points": 0,
        "streak": 0,
        "last_challenge_date": None,
        "unseen_bank": {t: [] for t in ERROR_TYPES},
        "seen_bank": {t: [] for t in ERROR_TYPES},
        "created_at": datetime.utcnow().isoformat(),
    }
    await users_collection.insert_one(doc)
    return doc

async def _find_today_challenge(user_id: str, today_str: str) -> Optional[Dict[str, Any]]:
    return await daily_challenges_collection.find_one({"user_id": user_id, "challenge_date": today_str})

from datetime import datetime, timedelta, time, timezone

async def _messages_for_day(user_id: str, day: date) -> List[Dict[str, Any]]:
    # حدود اليوم "محلي" Asia/Hebron
    local_start = datetime.combine(day, time(0, 0, 0), tzinfo=TZ)
    local_end = local_start + timedelta(days=1)

    # نحول الحدود لـ UTC naive datetime
    utc_start = local_start.astimezone(timezone.utc).replace(tzinfo=None)
    utc_end = local_end.astimezone(timezone.utc).replace(tzinfo=None)

    print("=== DEBUG _messages_for_day ===")
    print("user_id:", user_id, "type:", type(user_id))
    print("day(local):", day.isoformat())
    print("local_start:", local_start.isoformat())
    print("local_end  :", local_end.isoformat())
    print("utc_start  :", utc_start.isoformat())
    print("utc_end    :", utc_end.isoformat())

    # (A) عينة من آخر رسالة لليوزر (بدون فلترة has_errors)
    sample_any = await messages_collection.find_one(
        {"sender_id": str(user_id)},
        sort=[("created_at", -1)]
    )
    print("SAMPLE_ANY:", {
        "sender_id": sample_any.get("sender_id") if sample_any else None,
        "has_errors": sample_any.get("has_errors") if sample_any else None,
        "created_at": sample_any.get("created_at") if sample_any else None,
        "type_created_at": str(type(sample_any.get("created_at"))) if sample_any else None,
    })

    # (B) count بسيط: كم رسالة عنده has_errors=True أصلاً؟
    cnt_has_errors = await messages_collection.count_documents({
        "sender_id": str(user_id),
        "has_errors": True
    })
    print("COUNT has_errors True:", cnt_has_errors)

    # (C) جرّب aggregation بس لتحويل التاريخ وشوف كم وثيقة قدرت تتحول
    pipeline_probe = [
        {"$match": {"sender_id": str(user_id), "has_errors": True}},
        {"$addFields": {
            "__createdAtDate": {
                "$dateFromString": {
                    "dateString": "$created_at",
                    "timezone": "UTC",
                    "onError": None,   # مهم
                    "onNull": None
                }
            }
        }},
        {"$match": {"__createdAtDate": {"$ne": None}}},
        {"$count": "ok_parsed"}
    ]
    probe = await messages_collection.aggregate(pipeline_probe).to_list(length=None)
    print("PARSE_OK_COUNT:", probe)

    # (D) هذا الاستعلام النهائي
    pipeline = [
        {"$match": {"sender_id": str(user_id), "has_errors": True}},
        {"$addFields": {
            "__createdAtDate": {
                "$dateFromString": {
                    "dateString": "$created_at",
                    "timezone": "UTC",
                    "onError": None,
                    "onNull": None
                }
            }
        }},
        {"$match": {
            "__createdAtDate": {"$gte": utc_start, "$lt": utc_end}
        }},
        {"$project": {"__createdAtDate": 0}},
        {"$limit": 5}  # عشان الديبق
    ]

    docs = await messages_collection.aggregate(pipeline).to_list(length=None)
    print("FINAL_MATCH_COUNT:", len(docs))
    if docs:
        print("FIRST_MATCH created_at:", docs[0].get("created_at"))

    print("=== END DEBUG ===")
    return docs





def _challenge_response(doc: Dict[str, Any]) -> Dict[str, Any]:
    if "_id" in doc:
        doc["_id"] = str(doc["_id"])

    qlist = doc.get("questions") or []
    safe_questions = []
    for q in qlist:
        q2 = dict(q)
        q2.pop("correct_answer", None)
        safe_questions.append(q2)

    doc["questions"] = safe_questions
    return doc

async def _expire_if_needed(ch: Dict[str, Any]) -> None:
    expires_at = ch.get("expires_at")
    if not expires_at:
        return

    try:
        exp_dt = datetime.fromisoformat(expires_at)
    except ValueError:
        return

    if datetime.now(TZ) > exp_dt:
        await daily_challenges_collection.update_one(
            {"_id": ch["_id"]},
            {"$set": {"status": "missed", "missed_at": datetime.utcnow().isoformat()}}
        )
        raise HTTPException(status_code=409, detail="Challenge expired (missed).")


# ---------- Routes ----------
@router.get("/")
async def root():
    return {"status": "Backend running"}

@router.get("/daily-challenges/{user_id}/today")
async def get_or_create_today(user_id: str):
    user = await _ensure_user(user_id)

    today = _today_local()
    yesterday = _yesterday_local()
    today_str = today.isoformat()

    existing = await _find_today_challenge(user_id, today_str)

    # ✅ إذا موجود ومش empty رجّعه عادي
    if existing and existing.get("status") != "empty":
        return _challenge_response(existing)

    # ✅ إذا موجود لكنه empty: افحص مبارح و"حوّله" لو في أسئلة
    messages = await _messages_for_day(user_id, yesterday)
    stats = aggregate_mistakes(messages)

    unseen_bank = user.get("unseen_bank") or {t: [] for t in ERROR_TYPES}
    seen_bank = user.get("seen_bank") or {t: [] for t in ERROR_TYPES}

    questions, unseen_bank, seen_bank = select_six_questions(stats, unseen_bank, seen_bank)

    await users_collection.update_one(
        {"user_id": user_id},
        {"$set": {"unseen_bank": unseen_bank, "seen_bank": seen_bank}},
        upsert=True,
    )

    # ✅ إذا ما طلع أسئلة، خليه empty (وحدّث الوثيقة إن كانت موجودة)
    if len(questions) == 0:
        doc = {
            "user_id": user_id,
            "challenge_date": today_str,
            "source_date": yesterday.isoformat(),
            "timezone": "Asia/Hebron",
            "status": "empty",
            "created_at": datetime.utcnow().isoformat(),
            "expires_at": _end_of_today_local_iso(),
            "questions": [],
            "progress": {"answers": [], "score": 0},
            "completed_at": None,
            "missed_at": None,
        }

        if existing:
            await daily_challenges_collection.update_one(
                {"_id": existing["_id"]},
                {"$set": doc}
            )
            existing.update(doc)
            return _challenge_response(existing)

        await daily_challenges_collection.insert_one(doc)
        return _challenge_response(doc)

    # ✅ إذا طلع أسئلة: حوّل empty إلى active بدل ما تضل محجوزة
    active_doc = {
        "user_id": user_id,
        "challenge_date": today_str,
        "source_date": yesterday.isoformat(),
        "timezone": "Asia/Hebron",
        "status": "active",
        "created_at": datetime.utcnow().isoformat(),
        "expires_at": _end_of_today_local_iso(),
        "questions": questions,
        "progress": {"answers": [], "score": 0},
        "completed_at": None,
        "missed_at": None,
    }

    if existing:
        await daily_challenges_collection.update_one(
            {"_id": existing["_id"]},
            {"$set": active_doc}
        )
        existing.update(active_doc)
        return _challenge_response(existing)

    await daily_challenges_collection.insert_one(active_doc)
    return _challenge_response(active_doc)



@router.get("/daily-challenges/{user_id}/calendar")
async def get_calendar_statuses(
    user_id: str,
    months: int = 3,
    start: Optional[str] = None,
    end: Optional[str] = None,
):
    await _ensure_user(user_id)

    today = _today_local()

    if end:
        try:
            end_d = date.fromisoformat(end)
        except ValueError:
            raise HTTPException(status_code=400, detail="Invalid end date. Use YYYY-MM-DD.")
    else:
        end_d = today

    if start:
        try:
            start_d = date.fromisoformat(start)
        except ValueError:
            raise HTTPException(status_code=400, detail="Invalid start date. Use YYYY-MM-DD.")
    else:
        months = max(1, int(months))
        start_d = end_d - timedelta(days=30 * months)

    if start_d > end_d:
        raise HTTPException(status_code=400, detail="start must be <= end.")

    start_str = start_d.isoformat()
    end_str = end_d.isoformat()

    cursor = daily_challenges_collection.find(
        {"user_id": user_id, "challenge_date": {"$gte": start_str, "$lte": end_str}},
        {"_id": 0, "challenge_date": 1, "status": 1, "progress.score": 1, "questions": 1},
    )

    docs = await cursor.to_list(length=None)

    days = []
    for doc in docs:
        qcount = len(doc.get("questions") or [])
        score = (doc.get("progress") or {}).get("score", 0)
        days.append({
            "date": doc.get("challenge_date"),
            "status": doc.get("status", "empty"),
            "score": int(score or 0),
            "total_questions": int(qcount),
        })

    days.sort(key=lambda x: x["date"] or "")

    return {
        "user_id": user_id,
        "timezone": "Asia/Hebron",
        "start": start_str,
        "end": end_str,
        "days": days,
    }

@router.post("/daily-challenges/{user_id}/answer")
async def answer_one(user_id: str, payload: AnswerOnePayload):
    today_str = _today_local().isoformat()
    ch = await _find_today_challenge(user_id, today_str)
    if not ch:
        raise HTTPException(status_code=404, detail="No challenge for today.")

    if ch.get("status") != "active":
        raise HTTPException(status_code=409, detail="Challenge not active.")

    await _expire_if_needed(ch)

    qlist = ch.get("questions") or []
    qmap = {q.get("question_id"): q for q in qlist}
    q = qmap.get(payload.question_id)
    if not q:
        raise HTTPException(status_code=404, detail="Question not found.")

    answers = (ch.get("progress") or {}).get("answers") or []

    rec = next((a for a in answers if a.get("question_id") == payload.question_id), None)
    if not rec:
        rec = {
            "question_id": payload.question_id,
            "attempts": 0,
            "is_correct": False,
            "earned_points": 0,
            "locked": False,
            "last_answer": None,
        }
        answers.append(rec)

    if rec.get("locked"):
        raise HTTPException(status_code=409, detail="Question already locked.")

    lang = _lang_norm(q.get("language"))
    correct = is_correct_answer(payload.answer, q.get("correct_answer", ""), lang)

    rec["attempts"] = int(rec.get("attempts", 0)) + 1
    rec["last_answer"] = payload.answer

    reveal = False
    if correct:
        rec["is_correct"] = True
        rec["earned_points"] = 10 if rec["attempts"] == 1 else 5
        rec["locked"] = True
        reveal = True
    else:
        if rec["attempts"] >= 2:
            rec["earned_points"] = 0
            rec["locked"] = True
            reveal = True

    score = sum(int(a.get("earned_points", 0) or 0) for a in answers)

    await daily_challenges_collection.update_one(
        {"_id": ch["_id"]},
        {"$set": {"progress.answers": answers, "progress.score": score}}
    )

    return {
        "question_id": payload.question_id,
        "is_correct": rec["is_correct"],
        "attempts": rec["attempts"],
        "locked": rec["locked"],
        "reveal_answer": reveal,
        "correct_answer": q.get("correct_answer") if reveal else None,
        "earned_points": rec["earned_points"],
        "score": score,
    }

@router.post("/daily-challenges/{user_id}/submit", response_model=SubmitResponse)
async def submit_today(user_id: str):
    user = await _ensure_user(user_id)
    today = _today_local()
    today_str = today.isoformat()

    ch = await _find_today_challenge(user_id, today_str)
    if not ch:
        raise HTTPException(status_code=404, detail="No challenge for today. Call /today first.")

    status = ch.get("status")
    if status == "completed":
        raise HTTPException(status_code=409, detail="Challenge already completed.")
    if status == "missed":
        raise HTTPException(status_code=409, detail="Challenge is missed/expired.")
    if status == "empty":
        raise HTTPException(status_code=409, detail="Empty challenge (no questions).")

    await _expire_if_needed(ch)

    qlist = ch.get("questions") or []
    answers = (ch.get("progress") or {}).get("answers") or []

    if len(answers) < len(qlist) or any(not a.get("locked") for a in answers):
        raise HTTPException(status_code=400, detail="Finish all questions before submit.")

    correct_count = sum(1 for a in answers if a.get("is_correct"))
    total_q = len(qlist)

    points_gained = sum(int(a.get("earned_points", 0) or 0) for a in answers)

    last_date = user.get("last_challenge_date")
    streak = int(user.get("streak", 0) or 0)
    points = int(user.get("points", 0) or 0)

    if last_date:
        last_obj = date.fromisoformat(last_date)
        if last_obj == (today - timedelta(days=1)):
            streak += 1
            points_gained += 5
        elif last_obj < (today - timedelta(days=1)):
            streak = 1
        else:
            streak = max(streak, 1)
    else:
        streak = 1

    await users_collection.update_one(
        {"user_id": user_id},
        {"$set": {"points": points + points_gained, "streak": streak, "last_challenge_date": today_str}},
        upsert=True
    )

    await daily_challenges_collection.update_one(
        {"_id": ch["_id"]},
        {"$set": {"status": "completed", "completed_at": datetime.utcnow().isoformat()}}
    )

    return SubmitResponse(
        points_gained=points_gained,
        total_points=points + points_gained,
        streak=streak,
        correct_count=correct_count,
        total_questions=total_q,
    )

@router.post("/daily-challenges/expire-yesterday")
async def expire_yesterday():
    yesterday_str = _yesterday_local().isoformat()
    res = await daily_challenges_collection.update_many(
        {"challenge_date": yesterday_str, "status": "active"},
        {"$set": {"status": "missed", "missed_at": datetime.utcnow().isoformat()}}
    )
    return {"expired_count": res.modified_count, "status": "ok"}
