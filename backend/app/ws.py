import json
from datetime import datetime
from fastapi import WebSocket, WebSocketDisconnect, APIRouter
from .mongo import db
from .utlis import to_object_id
from .chat_service import save_message, precheck_message, review_explanation
from .progress_service import add_xp, add_fix

router = APIRouter()
connections = {}

async def safe_send(uid, data):
    ws = connections.get(uid)
    if ws:
        await ws.send_text(json.dumps(data))

def build_message_payload(saved: dict):
    payload = {
        "action": "message_with_errors",
        "payload": {
            "_id": str(saved["_id"]),
            "sender_id": saved["sender_id"],
            "receiver_id": saved["receiver_id"],
            "text": saved["original_message"],
            "errors": {
                "grammar": saved.get("grammar_errors", []),
                "spelling": saved.get("spelling_errors", []),
                "punctuation": saved.get("punctuation_errors", []),
                "word_choice": saved.get("word_choice_errors", []),
            },
            "language": saved.get("language"),
            "language_name": saved.get("language_name"),
            "primary_rule_type": saved.get("primary_rule_type"),
            "sender_hints_left": saved.get("sender_hints_left", 2),
            "learning_state": saved.get("learning_state", "locked"),
            "is_corrected": saved.get("is_corrected", False),
            "created_at": saved.get("created_at") or datetime.utcnow().isoformat(),
        }
    }

    if "message_type" in saved:
        payload["payload"]["message_type"] = saved["message_type"]
    if "retry_of" in saved:
        payload["payload"]["retry_of"] = saved["retry_of"]
    if "retry_by" in saved:
        payload["payload"]["retry_by"] = saved["retry_by"]
    if "explanation" in saved:
        payload["payload"]["explanation"] = saved["explanation"]
    if "explanation_ai_review" in saved:
        payload["payload"]["explanation_ai_review"] = saved["explanation_ai_review"]

    return payload

@router.websocket("/ws")
async def websocket(ws: WebSocket):
    await ws.accept()
    user_id = ws.query_params.get("user_id")
    connections[user_id] = ws

    try:
        while True:
            raw = await ws.receive_text()
            data = json.loads(raw)

            action = data.get("action")
            payload = data.get("payload", {})


            if action == "precheck_message":
                pre = await precheck_message(payload)

                await safe_send(payload["sender_id"], {
                    "action": "precheck_result",
                    "payload": {
                        "text": pre["text"],
                        "total_errors": pre["total_errors"],
                        "status": pre["status"],
                        "sender_attempts_left": 2,
                        "language": pre["language"],
                        "errors": pre["errors"],
                        "corrected": pre["corrected"],
                    }
                })

                prog = await add_xp(payload["sender_id"], xp_add=1, inc_fields={"total_checks": 1})
                await safe_send(payload["sender_id"], {"action": "progress_update", "payload": prog})
                continue


            if action == "sender_fix_attempt":
                attempts_left = int(payload.get("attempts_left", 2))
                attempts_left = max(0, attempts_left - 1)

                pre = await precheck_message(payload)

                await safe_send(payload["sender_id"], {
                    "action": "sender_fix_result",
                    "payload": {
                        "text": pre["text"],
                        "total_errors": pre["total_errors"],
                        "status": pre["status"],
                        "sender_attempts_left": attempts_left,
                        "language": pre["language"],
                        "errors": pre["errors"],
                        "corrected": pre["corrected"],
                    }
                })

                if pre["status"] == "clean":
                    prog = await add_fix(payload["sender_id"], kind="self", fixed_types=[])
                    await safe_send(payload["sender_id"], {"action": "progress_update", "payload": prog})

                continue


            if action == "send_anyway":
                saved = await save_message(payload)
                response = build_message_payload(saved)

                await safe_send(saved["sender_id"], response)
                await safe_send(saved["receiver_id"], response)
                continue


            if action == "sender_request_hint":
                msg = await db["chat"].find_one({"_id": to_object_id(payload["message_id"])})
                if not msg or msg.get("sender_hints_left", 0) <= 0:
                    continue

                def strip(errs):
                    return [{
                        "word": e.get("word", ""),
                        "type": e.get("type", ""),
                        "message": e.get("message", "")
                    } for e in (errs or [])]

                hint = {
                    "grammar": strip(msg.get("grammar_errors")),
                    "spelling": strip(msg.get("spelling_errors")),
                    "punctuation": strip(msg.get("punctuation_errors")),
                    "word_choice": strip(msg.get("word_choice_errors")),
                }

                await db["chat"].update_one(
                    {"_id": msg["_id"]},
                    {"$inc": {"sender_hints_left": -1}}
                )

                await safe_send(msg["sender_id"], {
                    "action": "sender_hint",
                    "payload": {
                        "message_id": payload["message_id"],
                        "errors": hint,
                        "sender_hints_left": int(msg.get("sender_hints_left", 0)) - 1
                    }
                })
                continue


            if action == "receiver_fix_attempt":
                msg = await db["chat"].find_one({"_id": to_object_id(payload["message_id"])})
                if not msg:
                    continue

                attempt_text = (payload.get("text") or "").strip()
                if not attempt_text:
                    await safe_send(msg["receiver_id"], {
                        "action": "receiver_fix_result",
                        "payload": {"status": "wrong", "reason": "Empty correction."}
                    })
                    continue

                analysis = await precheck_message({
                    "text": attempt_text,
                    "sender_id": msg["receiver_id"],
                    "receiver_id": msg["sender_id"]
                })

                if analysis["status"] != "clean":
                    await safe_send(msg["receiver_id"], {
                        "action": "receiver_fix_result",
                        "payload": {
                            "status": "wrong",
                            "reason": "Still has mistakes.",
                            "correct": msg.get("corrected_message", "")
                        }
                    })
                    continue

                await db["chat"].update_one(
                    {"_id": msg["_id"]},
                    {"$set": {"learning_state": "revealed"}}
                )

                await safe_send(msg["receiver_id"], {
                    "action": "receiver_fix_result",
                    "payload": {"status": "correct", "message": "✅ Correct fix!"}
                })

                reveal = {
                    "action": "reveal_correction",
                    "payload": {
                        "message_id": str(msg["_id"]),
                        "original_message_id": str(msg["_id"]),
                        "text": attempt_text,
                        "sender_id": msg["sender_id"],
                        "receiver_id": msg["receiver_id"],
                        "created_at": datetime.utcnow().isoformat(),
                    }
                }
                await safe_send(msg["sender_id"], reveal)
                await safe_send(msg["receiver_id"], reveal)


                prog_receiver = await add_fix(msg["receiver_id"], kind="peer", fixed_types=[])
                await safe_send(msg["receiver_id"], {"action": "progress_update", "payload": prog_receiver})

                prog_sender = await add_xp(msg["sender_id"], xp_add=3, inc_fields={})
                await safe_send(msg["sender_id"], {"action": "progress_update", "payload": prog_sender})

                await safe_send(msg["receiver_id"], {
                    "action": "explanation_required",
                    "payload": {"message_id": str(msg["_id"])}
                })
                continue


            if action == "receiver_dont_know":
                msg = await db["chat"].find_one({"_id": to_object_id(payload["message_id"])})
                if not msg:
                    continue

                await db["chat"].update_one(
                    {"_id": msg["_id"]},
                    {"$set": {"learning_state": "revealed"}}
                )

                reveal = {
                    "action": "reveal_correction",
                    "payload": {
                        "message_id": payload["message_id"],
                        "original_message_id": payload["message_id"],
                        "text": msg.get("corrected_message", ""),
                        "sender_id": msg["sender_id"],
                        "receiver_id": msg["receiver_id"],
                        "created_at": datetime.utcnow().isoformat(),
                    }
                }
                await safe_send(msg["sender_id"], reveal)
                await safe_send(msg["receiver_id"], reveal)
                continue


            if action == "ask_peer_hint":
                msg = await db["chat"].find_one({"_id": to_object_id(payload["message_id"])})
                if not msg:
                    continue

                if msg.get("learning_state") == "revealed":
                    continue

                left = int(msg.get("peer_hints_left", 2))
                if left <= 0:
                    await safe_send(msg["sender_id"], {
                        "action": "peer_hint",
                        "payload": {"message_id": payload["message_id"], "text": "No hints left."}
                    })
                    continue

                await safe_send(msg["receiver_id"], {
                    "action": "peer_hint_requested",
                    "payload": {
                        "message_id": payload["message_id"],
                        "from_sender_id": msg["sender_id"],
                        "hints_left": left
                    }
                })
                continue

            if action == "submit_peer_hint":
                msg = await db["chat"].find_one({"_id": to_object_id(payload["message_id"])})
                if not msg:
                    continue

                hint_text = (payload.get("text") or "").strip()
                if not hint_text:
                    continue

                left = int(msg.get("peer_hints_left", 2))
                if left <= 0:
                    continue

                new_left = left - 1

                await db["chat"].update_one(
                    {"_id": msg["_id"]},
                    {
                        "$set": {"peer_hints_left": new_left},
                        "$push": {
                            "peer_hints": {
                                "from": msg["receiver_id"],
                                "text": hint_text,
                                "created_at": datetime.utcnow().isoformat()
                            }
                        }
                    }
                )

                await safe_send(msg["sender_id"], {
                    "action": "peer_hint",
                    "payload": {
                        "message_id": payload["message_id"],
                        "text": hint_text,
                        "peer_hints_left": new_left,
                        "created_at": datetime.utcnow().isoformat()
                    }
                })
                continue


            if action == "request_retry_sentence":
                # payload: {message_id}
                msg = await db["chat"].find_one({"_id": to_object_id(payload["message_id"])})
                if not msg:
                    continue

                if msg.get("learning_state") == "revealed":
                    continue

                await safe_send(msg["sender_id"], {
                    "action": "retry_sentence_requested",
                    "payload": {
                        "message_id": payload["message_id"],
                        "from_user": msg["receiver_id"]
                    }
                })
                continue

            if action == "submit_retry_sentence":
                # payload: { message_id, text, sender_id }
                original = await db["chat"].find_one({"_id": to_object_id(payload["message_id"])})
                if not original:
                    continue

                text = (payload.get("text") or "").strip()
                if not text:
                    continue

                sender_id = original["sender_id"]
                receiver_id = original["receiver_id"]
                attempt_by = payload.get("sender_id")

                saved = await save_message({
                    "sender_id": sender_id,
                    "receiver_id": receiver_id,
                    "text": text,
                    "retry_of": str(original["_id"]),
                    "retry_by": attempt_by,
                    "message_type": "retry_attempt",
                })

                response = build_message_payload(saved)
                await safe_send(saved["sender_id"], response)
                await safe_send(saved["receiver_id"], response)
                continue




            if action == "receiver_request_example":
                # payload: { message_id, rule_type? }
                msg = await db["chat"].find_one({"_id": to_object_id(payload["message_id"])})
                if not msg:
                    continue

                # allow request only after correction is revealed
                if msg.get("learning_state") != "revealed":
                    continue

                rule_type = (payload.get("rule_type") or msg.get("primary_rule_type") or "grammar").strip()

                await safe_send(msg["sender_id"], {
                    "action": "example_requested",
                    "payload": {
                        "message_id": str(msg["_id"]),
                        "from_receiver_id": msg["receiver_id"],
                        "rule_type": rule_type,
                    }
                })
                continue


            if action == "sender_submit_example":
                # payload: { message_id, text, rule_type? }
                msg = await db["chat"].find_one({"_id": to_object_id(payload["message_id"])})
                if not msg:
                    continue

                # only the original sender can provide the example
                if payload.get("sender_id") != msg.get("sender_id"):
                    continue

                example_text = (payload.get("text") or "").strip()
                if not example_text:
                    continue

                rule_type = (payload.get("rule_type") or msg.get("primary_rule_type") or "grammar").strip()

                await db["chat"].update_one(
                    {"_id": msg["_id"]},
                    {"$push": {
                        "rule_examples": {
                            "rule_type": rule_type,
                            "text": example_text,
                            "from": msg.get("sender_id"),
                            "created_at": datetime.utcnow().isoformat(),
                        }
                    }}
                )

                await safe_send(msg["receiver_id"], {
                    "action": "example_received",
                    "payload": {
                        "message_id": str(msg["_id"]),
                        "rule_type": rule_type,
                        "text": example_text,
                        "created_at": datetime.utcnow().isoformat(),
                    }
                })
                continue

            if action == "submit_explanation":
                # payload: { message_id, explanation }
                msg = await db["chat"].find_one({"_id": to_object_id(payload["message_id"])})
                if not msg:
                    continue

                explanation = (payload.get("explanation") or "").strip()
                if not explanation:
                    continue

                # AI review (do not store bad explanations)
                lang_name = msg.get("language_name") or "English"
                review = await review_explanation(explanation, lang_name)

                if not review.get("approved", True):
                    await safe_send(msg["receiver_id"], {
                        "action": "explanation_rejected",
                        "payload": {
                            "message_id": payload["message_id"],
                            "score": review.get("score", 0),
                            "issues": review.get("issues", []),
                            "feedback": review.get("feedback", "Please improve your explanation.")
                        }
                    })
                    continue

                await db["chat"].update_one(
                    {"_id": msg["_id"]},
                    {"$set": {"explanation": explanation, "explanation_ai_review": review}}
                )

                event = {
                    "action": "explanation_added",
                    "payload": {
                        "message_id": payload["message_id"],
                        "explanation": explanation,
                        "ai_review": review,
                        "by": msg["receiver_id"],
                        "created_at": datetime.utcnow().isoformat()
                    }
                }
                await safe_send(msg["sender_id"], event)
                await safe_send(msg["receiver_id"], event)
                continue

    except WebSocketDisconnect:
        connections.pop(user_id, None)


