import json
from datetime import datetime
from typing import Optional, Dict, Any, List

from fastapi import WebSocket, WebSocketDisconnect, APIRouter

from .mongo import db
from .utlis import to_object_id  # keep your original import name
from .chat_service import save_message, precheck_message, review_explanation
from .progress_service import add_xp, add_fix

router = APIRouter()
connections: Dict[str, WebSocket] = {}

# ✅ per-session stats collection
session_stats = db["session_stats"]


async def safe_send(uid: Optional[str], data: dict) -> None:
    uid = (uid or "").strip()
    if not uid:
        return
    ws = connections.get(uid)
    if ws:
        await ws.send_text(json.dumps(data))


def _sid(payload: dict) -> str:
    return (payload.get("session_id") or "").strip()


def _pair_key(a: Optional[str], b: Optional[str]) -> str:
    a = (a or "").strip()
    b = (b or "").strip()
    if not a or not b:
        return ""
    x, y = sorted([a, b])
    return f"{x}__{y}"


async def inc_session(session_id: str, inc: dict, base: Optional[dict] = None) -> None:
    session_id = (session_id or "").strip()
    if not session_id:
        return

    base = base or {}
    await session_stats.update_one(
        {"session_id": session_id},
        {
            "$setOnInsert": {
                "session_id": session_id,
                "created_at": datetime.utcnow().isoformat(),
                "ended": False,
                **base,
            },
            "$inc": inc,
            "$set": {"updated_at": datetime.utcnow().isoformat()},
        },
        upsert=True,
    )


async def get_session_doc(session_id: str) -> Optional[dict]:
    session_id = (session_id or "").strip()
    if not session_id:
        return None
    return await session_stats.find_one({"session_id": session_id})


def build_message_payload(saved: dict) -> dict:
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
            "session_id": saved.get("session_id"),
        },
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


# =========================
# ✅ Comparison helpers (VERY usable)
# =========================
def _i(us: dict, key: str) -> int:
    return int((us or {}).get(key) or 0)


def _user_stats_from_session(sdoc: dict, uid: str) -> dict:
    uid = (uid or "").strip()
    us = ((sdoc.get("user_stats") or {}).get(uid) or {})
    msgs = _i(us, "messages_written")

    # إذا عندك live snapshot (آخر precheck) وبدك تستخدمه وقت ما msgs=0:
    if msgs <= 0:
        live = ((sdoc.get("live") or {}).get(uid) or {})
        return {
            "messages_written": 0,
            "grammar_errors": int(live.get("grammar_errors") or 0),
            "spelling_errors": int(live.get("spelling_errors") or 0),
            "punctuation_errors": int(live.get("punctuation_errors") or 0),
            "word_choice_errors": int(live.get("word_choice_errors") or 0),
        }

    return {
        "messages_written": msgs,
        "grammar_errors": _i(us, "grammar_errors"),
        "spelling_errors": _i(us, "spelling_errors"),
        "punctuation_errors": _i(us, "punctuation_errors"),
        "word_choice_errors": _i(us, "word_choice_errors"),
    }


def _history_avg_per_session(hist_docs: List[dict], uid: str) -> dict:
    sessions = 0
    sum_g = sum_s = sum_p = sum_w = 0

    for d in (hist_docs or []):
        us = ((d.get("user_stats") or {}).get(uid) or {})
        msgs = _i(us, "messages_written")
        if msgs <= 0:
            continue

        sum_g += _i(us, "grammar_errors")
        sum_s += _i(us, "spelling_errors")
        sum_p += _i(us, "punctuation_errors")
        sum_w += _i(us, "word_choice_errors")
        sessions += 1

    if sessions == 0:
        return {
            "sessions_count": 0,
            "avg_grammar_errors": 0.0,
            "avg_spelling_errors": 0.0,
            "avg_punctuation_errors": 0.0,
            "avg_word_choice_errors": 0.0,
        }

    return {
        "sessions_count": sessions,
        "avg_grammar_errors": sum_g / sessions,
        "avg_spelling_errors": sum_s / sessions,
        "avg_punctuation_errors": sum_p / sessions,
        "avg_word_choice_errors": sum_w / sessions,
    }

def _summary(cur: dict, hist_avg: dict, partner_name: str) -> dict:
    """
    ✅ short + readable for UI.
    Example:
    اليوم Grammar: 3 — متوسطك السابق: 8.0 (−5.0) ✅ تحسّن
    """
    if (hist_avg or {}).get("sessions_count", 0) <= 0:
        return {
            "title": f"مقارنة مع {partner_name}",
            "message": "ما في سيشنات سابقة كافية للمقارنة.",
            "improved": None,
        }

    cur_g = float(cur.get("grammar_errors") or 0)
    avg_g = float(hist_avg.get("avg_grammar_errors") or 0.0)
    delta_g = cur_g - avg_g
    improved_g = cur_g < avg_g

    cur_t = float(cur.get("total_errors") or 0)
    avg_t = float(hist_avg.get("avg_total_errors") or 0.0)
    delta_t = cur_t - avg_t
    improved_t = cur_t < avg_t

    badge_g = "✅ تحسّن" if improved_g else "💡 بدها تركيز"
    badge_t = "✅ تحسّن" if improved_t else "💡 أعلى من المتوسط"

    msg = (
        f"Grammar اليوم: {int(cur_g)} — متوسطك السابق: {avg_g:.1f} "
        f"({delta_g:+.1f}) {badge_g}. "
        f"إجمالي الأخطاء اليوم: {int(cur_t)} — متوسطك السابق: {avg_t:.1f} "
        f"({delta_t:+.1f}) {badge_t}."
    )

    return {
        "title": f"مقارنة آخر سيشن مع تاريخك مع {partner_name}",
        "message": msg,
        "improved_grammar": improved_g,
        "improved_total": improved_t,
        "delta_grammar": delta_g,
        "delta_total": delta_t,
    }


async def _find_latest_ended_session_for_pair(pk: str, a: str, b: str) -> Optional[dict]:
    return await session_stats.find_one(
        {
            "ended": True,
            "$or": [
                {"pair_key": pk},
                {"sender_id": a, "receiver_id": b},
                {"sender_id": b, "receiver_id": a},
            ],
        },
        sort=[("_id", -1)],
    )


async def _find_history_ended_sessions(pk: str, a: str, b: str, exclude_sid: str) -> List[dict]:
    return await session_stats.find(
        {
            "ended": True,
            "session_id": {"$ne": exclude_sid},
            "$or": [
                {"pair_key": pk},
                {"sender_id": a, "receiver_id": b},
                {"sender_id": b, "receiver_id": a},
            ],
        }
    ).to_list(length=5000)


@router.websocket("/ws")
async def websocket(ws: WebSocket):
    await ws.accept()
    user_id = (ws.query_params.get("user_id") or "").strip()
    if user_id:
        connections[user_id] = ws

    try:
        while True:
            raw = await ws.receive_text()
            data = json.loads(raw)

            action = data.get("action")
            payload = data.get("payload", {}) or {}
            session_id = _sid(payload)

            # =========================
            # ✅ start / end session
            # =========================

            if action == "leave_session":
                sid = (payload.get("session_id") or "").strip()
                me = (payload.get("me") or "").strip()
                partner = (payload.get("partner") or "").strip()

                if not sid:
                    continue

                await session_stats.update_one(
                    {"session_id": sid, "ended": False},
                    {
                        "$set": {
                            "ended": True,
                            "ended_at": datetime.utcnow(),
                            "updated_at": datetime.utcnow(),
                            "ended_by": me,  # اختياري
                        }
                    },
                )

                continue

            if action == "start_session":
                await inc_session(
                    session_id,
                    {"sessions_started": 1},
                    base={
                        "sender_id": payload.get("sender_id"),
                        "receiver_id": payload.get("receiver_id"),
                        "pair_key": _pair_key(payload.get("sender_id"), payload.get("receiver_id")),
                    },
                )
                await safe_send(
                    payload.get("sender_id"),
                    {"action": "session_started", "payload": {"session_id": session_id}},
                )
                continue

            if action == "end_session":
                doc = await get_session_doc(session_id)
                if not doc:
                    await safe_send(
                        payload.get("sender_id"),
                        {"action": "session_summary", "payload": {"session_id": session_id, "found": False}},
                    )
                    continue

                await session_stats.update_one(
                    {"session_id": session_id},
                    {
                        "$set": {
                            "ended": True,
                            "ended_at": datetime.utcnow().isoformat(),
                            "updated_at": datetime.utcnow().isoformat(),
                        }
                    },
                )

                doc = await get_session_doc(session_id)
                if not doc:
                    await safe_send(
                        payload.get("sender_id"),
                        {"action": "session_summary", "payload": {"session_id": session_id, "found": False}},
                    )
                    continue

                doc["_id"] = str(doc["_id"])
                await safe_send(payload.get("sender_id"), {"action": "session_summary", "payload": doc})
                continue

            # =========================
            # ✅ THE RIGHT COMPARISON (what you described)
            # =========================
            if action == "compare_pair_history":
                # payload: { me, partner, base_session_id }
                me = (payload.get("me") or "").strip()
                partner = (payload.get("partner") or "").strip()
                base_sid = (payload.get("base_session_id") or "").strip()

                if not me or not partner or not base_sid:
                    out = {"found": False, "reason": "Missing me/partner/base_session_id"}
                    await safe_send(user_id, {"action": "pair_history_comparison", "payload": out})
                    continue

                pk = _pair_key(me, partner)

                # ✅ base = current session (even if ended=False)
                base_doc = await session_stats.find_one({"session_id": base_sid})
                if not base_doc:
                    # ensure it exists even if no messages yet
                    await inc_session(
                        base_sid,
                        {"sessions_started": 0},  # no-op inc triggers upsert
                        base={"sender_id": me, "receiver_id": partner, "pair_key": pk},
                    )
                    base_doc = await session_stats.find_one({"session_id": base_sid})

                if not base_doc:
                    out = {"found": False, "reason": "Base session not found"}
                    await safe_send(me, {"action": "pair_history_comparison", "payload": out})
                    continue

                sid = (base_doc.get("session_id") or "").strip()

                # ✅ history = ALL previous ended sessions for this pair (exclude current)
                hist_docs = await _find_history_ended_sessions(pk, me, partner, sid)

                cur = _user_stats_from_session(base_doc, me)
                avg = _history_avg_per_session(hist_docs, me)

                out = {
                    "found": True,
                    "me": me,
                    "partner": partner,
                    "base_session_id": sid,
                    "history_sessions_count": int(avg.get("sessions_count", 0)),
                    "current": {
                        "messages_written": int(cur.get("messages_written", 0)),
                        "grammar_errors": int(cur.get("grammar_errors", 0)),
                        "spelling_errors": int(cur.get("spelling_errors", 0)),
                        "punctuation_errors": int(cur.get("punctuation_errors", 0)),
                        "word_choice_errors": int(cur.get("word_choice_errors", 0)),
                    },
                    "history_avg": {
                        "sessions_count": int(avg.get("sessions_count", 0)),
                        "avg_grammar_errors": float(avg.get("avg_grammar_errors", 0.0)),
                        "avg_spelling_errors": float(avg.get("avg_spelling_errors", 0.0)),
                        "avg_punctuation_errors": float(avg.get("avg_punctuation_errors", 0.0)),
                        "avg_word_choice_errors": float(avg.get("avg_word_choice_errors", 0.0)),
                    },
                    "improved": {
                        "grammar": (cur.get("grammar_errors", 0) < avg.get("avg_grammar_errors", 0.0))
                        if avg.get("sessions_count", 0) > 0 else None,
                        "spelling": (cur.get("spelling_errors", 0) < avg.get("avg_spelling_errors", 0.0))
                        if avg.get("sessions_count", 0) > 0 else None,
                        "punctuation": (cur.get("punctuation_errors", 0) < avg.get("avg_punctuation_errors", 0.0))
                        if avg.get("sessions_count", 0) > 0 else None,
                        "word_choice": (cur.get("word_choice_errors", 0) < avg.get("avg_word_choice_errors", 0.0))
                        if avg.get("sessions_count", 0) > 0 else None,
                    },
                }

                # ✅ send only to "me"
                await safe_send(me, {"action": "pair_history_comparison", "payload": out})
                continue

            # =========================
            # existing actions
            # =========================
            if action == "precheck_message":
                await inc_session(
                    session_id,
                    {"prechecks": 1},
                    base={
                        "sender_id": payload.get("sender_id"),
                        "receiver_id": payload.get("receiver_id"),
                        "pair_key": _pair_key(payload.get("sender_id"), payload.get("receiver_id")),
                    },
                )

                pre = await precheck_message(payload)

                await safe_send(
                    payload.get("sender_id"),
                    {
                        "action": "precheck_result",
                        "payload": {
                            "text": pre["text"],
                            "total_errors": pre["total_errors"],
                            "status": pre["status"],
                            "sender_attempts_left": 2,
                            "language": pre["language"],
                            "errors": pre["errors"],
                            "corrected": pre["corrected"],
                            "session_id": session_id,
                        },
                    },
                )

                prog = await add_xp(payload["sender_id"], xp_add=1, inc_fields={"total_checks": 1})
                await safe_send(payload["sender_id"], {"action": "progress_update", "payload": prog})
                continue

            if action == "sender_fix_attempt":
                await inc_session(
                    session_id,
                    {"sender_fix_attempts": 1},
                    base={
                        "sender_id": payload.get("sender_id"),
                        "receiver_id": payload.get("receiver_id"),
                        "pair_key": _pair_key(payload.get("sender_id"), payload.get("receiver_id")),
                    },
                )

                attempts_left = int(payload.get("attempts_left", 2))
                attempts_left = max(0, attempts_left - 1)

                pre = await precheck_message(payload)

                await safe_send(
                    payload.get("sender_id"),
                    {
                        "action": "sender_fix_result",
                        "payload": {
                            "text": pre["text"],
                            "total_errors": pre["total_errors"],
                            "status": pre["status"],
                            "sender_attempts_left": attempts_left,
                            "language": pre["language"],
                            "errors": pre["errors"],
                            "corrected": pre["corrected"],
                            "session_id": session_id,
                        },
                    },
                )

                if pre["status"] == "clean":
                    await inc_session(session_id, {"sender_fix_success": 1})
                    prog = await add_fix(payload["sender_id"], kind="self", fixed_types=[])
                    await safe_send(payload["sender_id"], {"action": "progress_update", "payload": prog})

                continue

            if action == "send_anyway":
                saved = await save_message(payload)

                sid_final = (payload.get("session_id") or saved.get("session_id") or "").strip()
                sender = (saved.get("sender_id") or "").strip()
                receiver = (saved.get("receiver_id") or "").strip()

                g = len(saved.get("grammar_errors") or [])
                s = len(saved.get("spelling_errors") or [])
                p = len(saved.get("punctuation_errors") or [])
                w = len(saved.get("word_choice_errors") or [])
                total_err = g + s + p + w

                # ✅ IMPORTANT: store per-user breakdown (so comparison becomes correct)
                await inc_session(
                    sid_final,
                    {
                        "messages_sent": 1,

                        f"user_stats.{sender}.messages_written": 1,
                        f"user_stats.{sender}.total_errors": total_err,
                        f"user_stats.{sender}.grammar_errors": g,
                        f"user_stats.{sender}.spelling_errors": s,
                        f"user_stats.{sender}.punctuation_errors": p,
                        f"user_stats.{sender}.word_choice_errors": w,
                    },
                    base={
                        "sender_id": sender,
                        "receiver_id": receiver,
                        "pair_key": _pair_key(sender, receiver),
                    },
                )

                response = build_message_payload(saved)
                await safe_send(sender, response)
                await safe_send(receiver, response)
                continue

            if action == "sender_request_hint":
                await inc_session(session_id, {"hints_used": 1})

                msg = await db["chat"].find_one({"_id": to_object_id(payload["message_id"])})
                if not msg or msg.get("sender_hints_left", 0) <= 0:
                    continue

                def strip(errs):
                    return [{"word": e.get("word", ""), "type": e.get("type", ""), "message": e.get("message", "")} for e in (errs or [])]

                hint = {
                    "grammar": strip(msg.get("grammar_errors")),
                    "spelling": strip(msg.get("spelling_errors")),
                    "punctuation": strip(msg.get("punctuation_errors")),
                    "word_choice": strip(msg.get("word_choice_errors")),
                }

                await db["chat"].update_one({"_id": msg["_id"]}, {"$inc": {"sender_hints_left": -1}})

                await safe_send(
                    msg["sender_id"],
                    {
                        "action": "sender_hint",
                        "payload": {
                            "message_id": payload["message_id"],
                            "errors": hint,
                            "sender_hints_left": int(msg.get("sender_hints_left", 0)) - 1,
                            "session_id": session_id,
                        },
                    },
                )
                continue

            if action == "receiver_fix_attempt":
                await inc_session(session_id, {"receiver_fix_attempts": 1})

                msg = await db["chat"].find_one({"_id": to_object_id(payload["message_id"])})
                if not msg:
                    continue

                coach_id = (msg.get("receiver_id") or "").strip()
                await inc_session(session_id, {f"user_stats.{coach_id}.peer_fix_attempts": 1})

                attempt_text = (payload.get("text") or "").strip()
                if not attempt_text:
                    await inc_session(session_id, {f"user_stats.{coach_id}.peer_fix_fail": 1})
                    await safe_send(
                        msg["receiver_id"],
                        {"action": "receiver_fix_result", "payload": {"status": "wrong", "reason": "Empty correction.", "session_id": session_id}},
                    )
                    continue

                analysis = await precheck_message(
                    {
                        "text": attempt_text,
                        "sender_id": msg["receiver_id"],
                        "receiver_id": msg["sender_id"],
                        "session_id": session_id,
                    }
                )

                if analysis["status"] != "clean":
                    await inc_session(session_id, {f"user_stats.{coach_id}.peer_fix_fail": 1})
                    await safe_send(
                        msg["receiver_id"],
                        {
                            "action": "receiver_fix_result",
                            "payload": {"status": "wrong", "reason": "Still has mistakes.", "correct": msg.get("corrected_message", ""), "session_id": session_id},
                        },
                    )
                    continue

                await inc_session(session_id, {f"user_stats.{coach_id}.peer_fix_success": 1})
                await inc_session(session_id, {"receiver_fix_success": 1})

                await db["chat"].update_one({"_id": msg["_id"]}, {"$set": {"learning_state": "revealed"}})

                await safe_send(
                    msg["receiver_id"],
                    {"action": "receiver_fix_result", "payload": {"status": "correct", "message": "✅ Correct fix!", "session_id": session_id}},
                )

                reveal = {
                    "action": "reveal_correction",
                    "payload": {
                        "message_id": str(msg["_id"]),
                        "original_message_id": str(msg["_id"]),
                        "text": attempt_text,
                        "sender_id": msg["sender_id"],
                        "receiver_id": msg["receiver_id"],
                        "created_at": datetime.utcnow().isoformat(),
                        "session_id": session_id,
                    },
                }
                await safe_send(msg["sender_id"], reveal)
                await safe_send(msg["receiver_id"], reveal)

                prog_receiver = await add_fix(msg["receiver_id"], kind="peer", fixed_types=[])
                await safe_send(msg["receiver_id"], {"action": "progress_update", "payload": prog_receiver})

                prog_sender = await add_xp(msg["sender_id"], xp_add=3, inc_fields={})
                await safe_send(msg["sender_id"], {"action": "progress_update", "payload": prog_sender})

                await safe_send(
                    msg["receiver_id"],
                    {"action": "explanation_required", "payload": {"message_id": str(msg["_id"]), "session_id": session_id}},
                )
                continue

            if action == "receiver_dont_know":
                await inc_session(session_id, {"receiver_dont_know": 1})

                msg = await db["chat"].find_one({"_id": to_object_id(payload["message_id"])})
                if not msg:
                    continue

                await db["chat"].update_one({"_id": msg["_id"]}, {"$set": {"learning_state": "revealed"}})

                reveal = {
                    "action": "reveal_correction",
                    "payload": {
                        "message_id": payload["message_id"],
                        "original_message_id": payload["message_id"],
                        "text": msg.get("corrected_message", ""),
                        "sender_id": msg["sender_id"],
                        "receiver_id": msg["receiver_id"],
                        "created_at": datetime.utcnow().isoformat(),
                        "session_id": session_id,
                    },
                }
                await safe_send(msg["sender_id"], reveal)
                await safe_send(msg["receiver_id"], reveal)
                continue

            if action == "ask_peer_hint":
                await inc_session(session_id, {"peer_hint_requests": 1})

                msg = await db["chat"].find_one({"_id": to_object_id(payload["message_id"])})
                if not msg:
                    continue
                if msg.get("learning_state") == "revealed":
                    continue

                left = int(msg.get("peer_hints_left", 2))
                if left <= 0:
                    await safe_send(
                        msg["sender_id"],
                        {"action": "peer_hint", "payload": {"message_id": payload["message_id"], "text": "No hints left.", "session_id": session_id}},
                    )
                    continue

                await safe_send(
                    msg["receiver_id"],
                    {
                        "action": "peer_hint_requested",
                        "payload": {"message_id": payload["message_id"], "from_sender_id": msg["sender_id"], "hints_left": left, "session_id": session_id},
                    },
                )
                continue

            if action == "submit_peer_hint":
                await inc_session(session_id, {"peer_hints_submitted": 1})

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
                        "$push": {"peer_hints": {"from": msg["receiver_id"], "text": hint_text, "created_at": datetime.utcnow().isoformat()}},
                    },
                )

                await safe_send(
                    msg["sender_id"],
                    {
                        "action": "peer_hint",
                        "payload": {
                            "message_id": payload["message_id"],
                            "text": hint_text,
                            "peer_hints_left": new_left,
                            "created_at": datetime.utcnow().isoformat(),
                            "session_id": session_id,
                        },
                    },
                )
                continue

            if action == "request_retry_sentence":
                await inc_session(session_id, {"retry_requests": 1})

                msg = await db["chat"].find_one({"_id": to_object_id(payload["message_id"])})
                if not msg:
                    continue
                if msg.get("learning_state") == "revealed":
                    continue

                await safe_send(
                    msg["sender_id"],
                    {"action": "retry_sentence_requested", "payload": {"message_id": payload["message_id"], "from_user": msg["receiver_id"], "session_id": session_id}},
                )
                continue

            if action == "submit_retry_sentence":
                await inc_session(session_id, {"retry_attempts": 1})

                original = await db["chat"].find_one({"_id": to_object_id(payload["message_id"])})
                if not original:
                    continue

                text = (payload.get("text") or "").strip()
                if not text:
                    continue

                sender_id = original["sender_id"]
                receiver_id = original["receiver_id"]
                attempt_by = payload.get("sender_id")

                saved = await save_message(
                    {
                        "sender_id": sender_id,
                        "receiver_id": receiver_id,
                        "text": text,
                        "retry_of": str(original["_id"]),
                        "retry_by": attempt_by,
                        "message_type": "retry_attempt",
                        "session_id": session_id,
                    }
                )

                g = len(saved.get("grammar_errors") or [])
                s = len(saved.get("spelling_errors") or [])
                p = len(saved.get("punctuation_errors") or [])
                w = len(saved.get("word_choice_errors") or [])
                total_err = g + s + p + w

                # ✅ retry also counts toward sender stats
                await inc_session(
                    session_id,
                    {
                        "retry_messages_saved": 1,

                        f"user_stats.{sender_id}.messages_written": 1,
                        f"user_stats.{sender_id}.total_errors": total_err,
                        f"user_stats.{sender_id}.grammar_errors": g,
                        f"user_stats.{sender_id}.spelling_errors": s,
                        f"user_stats.{sender_id}.punctuation_errors": p,
                        f"user_stats.{sender_id}.word_choice_errors": w,
                    },
                )

                response = build_message_payload(saved)
                await safe_send(saved["sender_id"], response)
                await safe_send(saved["receiver_id"], response)
                continue

            if action == "receiver_request_example":
                msg = await db["chat"].find_one({"_id": to_object_id(payload["message_id"])})
                if not msg:
                    continue
                if msg.get("learning_state") != "revealed":
                    continue

                rule_type = (payload.get("rule_type") or msg.get("primary_rule_type") or "grammar").strip()

                await safe_send(
                    msg["sender_id"],
                    {"action": "example_requested", "payload": {"message_id": str(msg["_id"]), "from_receiver_id": msg["receiver_id"], "rule_type": rule_type, "session_id": session_id}},
                )
                continue

            if action == "sender_submit_example":
                msg = await db["chat"].find_one({"_id": to_object_id(payload["message_id"])})
                if not msg:
                    continue
                if payload.get("sender_id") != msg.get("sender_id"):
                    continue

                example_text = (payload.get("text") or "").strip()
                if not example_text:
                    continue

                rule_type = (payload.get("rule_type") or msg.get("primary_rule_type") or "grammar").strip()

                await db["chat"].update_one(
                    {"_id": msg["_id"]},
                    {"$push": {"rule_examples": {"rule_type": rule_type, "text": example_text, "from": msg.get("sender_id"), "created_at": datetime.utcnow().isoformat()}}},
                )

                await safe_send(
                    msg["receiver_id"],
                    {"action": "example_received", "payload": {"message_id": str(msg["_id"]), "rule_type": rule_type, "text": example_text, "created_at": datetime.utcnow().isoformat(), "session_id": session_id}},
                )
                continue

            if action == "submit_explanation":
                msg = await db["chat"].find_one({"_id": to_object_id(payload["message_id"])})
                if not msg:
                    continue

                explanation = (payload.get("explanation") or "").strip()
                if not explanation:
                    continue

                lang_name = msg.get("language_name") or "English"
                review = await review_explanation(explanation, lang_name)

                if not review.get("approved", True):
                    await safe_send(
                        msg["receiver_id"],
                        {
                            "action": "explanation_rejected",
                            "payload": {
                                "message_id": payload["message_id"],
                                "score": review.get("score", 0),
                                "issues": review.get("issues", []),
                                "feedback": review.get("feedback", "Please improve your explanation."),
                                "session_id": session_id,
                            },
                        },
                    )
                    continue

                await db["chat"].update_one({"_id": msg["_id"]}, {"$set": {"explanation": explanation, "explanation_ai_review": review}})

                event = {
                    "action": "explanation_added",
                    "payload": {
                        "message_id": payload["message_id"],
                        "explanation": explanation,
                        "ai_review": review,
                        "by": msg["receiver_id"],
                        "created_at": datetime.utcnow().isoformat(),
                        "session_id": session_id,
                    },
                }
                await safe_send(msg["sender_id"], event)
                await safe_send(msg["receiver_id"], event)
                continue

            # Unknown action: ignore

    except WebSocketDisconnect:
        if user_id:
            connections.pop(user_id, None)
