import asyncio
import base64
import json
from datetime import datetime
from io import BytesIO
from typing import Dict
from .chat_service import detect_language
import httpx
from gtts import gTTS
from fastapi import APIRouter, WebSocket, WebSocketDisconnect
from bson import ObjectId

from .chat_service import save_message, correct_message
from .mongo import db

router = APIRouter()

# ================= CONNECTIONS =================
# الآن نسمح لكل مستخدم بأن يكون له socket واحد فقط (key هو user_id)
connections: Dict[str, WebSocket] = {}

# ================= HELPERS =================
def to_object_id(id_str: str):
    try:
        return ObjectId(id_str)
    except Exception:
        return id_str

async def safe_send(user_id: str, payload: dict):
    ws = connections.get(user_id.lower())
    if ws:
        try:
            await ws.send_text(json.dumps(payload))
        except Exception:
            connections.pop(user_id.lower(), None)

def conversation_id_for(a: str, b: str) -> str:
    try:
        return "_".join(sorted([a.lower(), b.lower()]))
    except Exception:
        return f"{a}_{b}"

async def translate_message(text: str, target="ar"):
    url = (
        "https://translate.googleapis.com/translate_a/single"
        f"?client=gtx&sl=auto&tl={target}&dt=t&q={text}"
    )
    async with httpx.AsyncClient() as client:
        res = await client.get(url)
        data = res.json()
        return data[0][0][0]

async def tts_message(text: str, lang="en"):
    def generate():
        mp3_fp = BytesIO()
        gTTS(text=text, lang=lang).write_to_fp(mp3_fp)
        mp3_fp.seek(0)
        return base64.b64encode(mp3_fp.read()).decode()
    return await asyncio.to_thread(generate)

# ================= WEBSOCKET =================
@router.websocket("/ws")
async def websocket_endpoint(ws: WebSocket):
    await ws.accept()

    user_id = ws.query_params.get("user_id")
    if not user_id:
        await ws.close()
        return

    user_key = user_id.lower()
    connections[user_key] = ws
    print(f"[WS CONNECTED] {user_key}")

    try:
        while True:
            raw = await ws.receive_text()
            try:
                data = json.loads(raw)
            except Exception:
                continue

            action = (data.get("action") or "").strip()
            payload = data.get("payload") or {}

            if action == "send_message":
                receiver = payload.get("receiver_id")
                temp_id = payload.get("temp_id")
                text = payload.get("text", "")

                # 🔥 اكتشاف لغة النص
                detected_language = await detect_language(text)

                # 🔥 خزّن الرسالة مع اللغة
                payload["language"] = detected_language

                saved_message = await save_message(payload)

                response_payload = {
                    "message_id": str(saved_message["_id"]),
                    "sender_id": user_id,
                    "receiver_id": receiver,
                    "message": saved_message["original_message"],
                    "corrected": saved_message["corrected_message"],

                    "errors": {
                        "grammar": saved_message.get("grammar_errors", []),
                        "spelling": saved_message.get("spelling_errors", []),
                        "punctuation": saved_message.get("punctuation_errors", []),
                        "word_choice": saved_message.get("word_choice_errors", []),
                    },

                    "learning_state": "locked",
                    "language": detected_language,
                    "created_at": saved_message.get("created_at"),
                    "temp_id": temp_id,
                }

                for uid in [receiver, user_id]:
                    await safe_send(uid, {
                        "action": "message_with_errors",
                        "payload": response_payload
                    })

                continue

            if action == "correction_attempt":
                msg_id = payload.get("message_id")
                attempt = payload.get("text", "")

                message = await db["chat"].find_one({"_id": to_object_id(msg_id)})
                if not message:
                    continue

                sender_id = message["sender_id"]
                receiver_id = message["receiver_id"]


                language = message.get("language", "English")

                ai = await correct_message(attempt, target_language=language)

                if ai.get("status") != "correct":
                    await safe_send(receiver_id, {
                        "action": "correction_result",
                        "payload": {
                            "status": "wrong",
                            "correct": message["corrected_message"],
                            "reason": "Still incorrect for " + language
                        }
                    })
                    continue

                await safe_send(receiver_id, {
                    "action": "correction_result",
                    "payload": {"status": "correct", "message": "Correct fix 👏"}
                })

                corrected_message = {
                    "_id": str(ObjectId()),
                    "sender_id": receiver_id,
                    "receiver_id": sender_id,
                    "text": attempt,
                    "is_corrected": True,
                    "learning_state": "revealed",
                    "created_at": datetime.utcnow().isoformat(),
                }

                await safe_send(sender_id, {"action": "message", "payload": corrected_message})
                continue

            # ================= CORRECTION FAILED =================
            if action == "correction_failed":
                message_id = payload.get("message_id")
                message = await db["chat"].find_one({"_id": to_object_id(message_id)})
                if not message:
                    continue
                sender_id = message["sender_id"]
                receiver_id = message["receiver_id"]

                hint_payload = {
                    "message_id": message_id,
                    "learning_state": "revealed",
                    "errors": {
                        "grammar": message.get("grammar_errors", []),
                        "spelling": message.get("spelling_errors", []),
                        "punctuation": message.get("punctuation_errors", []),
                        "word_choice": message.get("word_choice_errors", []),
                    }
                }
                for uid in [sender_id, receiver_id]:
                    await safe_send(uid, {"action": "self_learning_hint", "payload": hint_payload})

                correction_message = {
                    "_id": str(ObjectId()),
                    "sender_id": receiver_id,
                    "receiver_id": sender_id,
                    "text": message["corrected_message"],
                    "is_correction": True,
                    "original_message_id": message_id,
                    "created_at": datetime.utcnow().isoformat(),
                }
                await safe_send(sender_id, {
                    "action": "corrected_message",
                    "payload": {
                        "original_message_id": message_id,
                        "sender_id": receiver_id,
                        "receiver_id": sender_id,
                        "text": message["corrected_message"],
                        "created_at": datetime.utcnow().isoformat(),
                    }
                })
                continue

            # ================= REQUEST REPORT =================
            if action == "request_report":
                with_user = payload.get("with_user")
                limit = int(payload.get("limit", 50))
                query = (
                    {"conversation_id": conversation_id_for(user_id, with_user)}
                    if with_user else {"$or": [{"sender_id": user_id}, {"receiver_id": user_id}]}
                )
                records = await db["learning_errors"].find(query).sort("timestamp", 1).to_list(limit)
                type_counts = {"grammar": 0, "spelling": 0, "punctuation": 0, "word_choice": 0}
                per_user = {}
                for r in records:
                    uid = r["sender_id"]
                    per_user.setdefault(uid, []).append(r)
                    for k in type_counts:
                        type_counts[k] += len(r["errors"].get(k, []))
                report = {"generated_at": datetime.utcnow().isoformat(), "type_counts": type_counts, "per_user": per_user}
                await safe_send(user_id, {"action": "educational_report", "payload": report})
                continue

            # ================= TRANSLATE =================
            if action == "translate":
                translated = await translate_message(payload["text"], payload.get("target", "ar"))
                await ws.send_text(json.dumps({
                    "action": "translation",
                    "payload": {"original": payload["text"], "translated": translated}
                }))
                continue

            # ================= TTS =================
            if action == "tts":
                audio = await tts_message(payload["text"], payload.get("lang", "en"))
                await ws.send_text(json.dumps({"action": "tts", "payload": {"audio": audio}}))
                continue

            # ================= REPLACE =================
            if action == "replace":
                await db["user_errors"].insert_one({
                    "user_id": payload.get("user_id"),
                    "message_id": payload.get("messageId"),
                    "wrong": payload.get("text"),
                    "correct": payload.get("correct"),
                    "type": payload.get("type", "other"),
                    "reason": payload.get("reason", ""),
                    "timestamp": datetime.utcnow(),
                    "used_in_challenge": False,
                })
                await ws.send_text(json.dumps({"action": "replace_saved", "payload": {"messageId": payload.get("messageId")}}))
                continue

            # ================= UNKNOWN =================
            await safe_send(user_id, {"action": "unknown_action", "payload": {"action": action}})

    except WebSocketDisconnect:
        print(f"[WS DISCONNECTED] {user_key}")
        connections.pop(user_key, None)

    except Exception as e:
        print("WS ERROR:", e)
        connections.pop(user_key, None)
