import json
from datetime import datetime
from typing import Optional, Dict, List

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


# ==========================================================
# ✅ FIX HIGHLIGHTING: Normalize errors to consistent schema
# Ensures: type, start, end(EXCLUSIVE), span, message, replacement
# Also fixes inclusive-end and punctuation span mismatch.
# ==========================================================
def normalize_errors(text: str, errs: list, default_type: str) -> list:
    text = text or ""
    out = []

    for e in (errs or []):
        if not isinstance(e, dict):
            continue

        t = (e.get("type") or default_type or "").strip() or default_type
        msg = (e.get("message") or e.get("msg") or "").strip()

        # DB may use replace or replacement
        rep = (
            (e.get("replacement") or "")
            or (e.get("replace") or "")
            or (e.get("suggestion") or "")
        ).strip()

        span = (e.get("span") or e.get("word") or "").strip()

        s = e.get("start")
        en = e.get("end")

        try:
            s = int(s) if s is not None else None
        except Exception:
            s = None

        try:
            en = int(en) if en is not None else None
        except Exception:
            en = None

        # If no usable range -> send without highlight info
        if s is None or en is None or s < 0 or en <= s:
            out.append(
                {
                    "type": t,
                    "message": msg,
                    "replacement": rep,
                    "span": span,
                }
            )
            continue

        # bounds
        if s >= len(text):
            out.append(
                {
                    "type": t,
                    "message": msg,
                    "replacement": rep,
                    "span": span,
                }
            )
            continue

        en = min(en, len(text))

        # ✅ Make end EXCLUSIVE and match span if possible
        if span:
            # A) if end was inclusive
            if text[s:en] != span and (en + 1) <= len(text) and text[s:en + 1] == span:
                en = en + 1

            # B) if span includes punctuation and is longer than range
            if (en - s) < len(span):
                en = min(len(text), s + len(span))

        if en <= s:
            out.append(
                {
                    "type": t,
                    "message": msg,
                    "replacement": rep,
                    "span": span,
                }
            )
            continue

        if not span:
            span = text[s:en]

        out.append(
            {
                "type": t,
                "start": s,
                "end": en,  # ✅ EXCLUSIVE
                "span": span,
                "message": msg,
                "replacement": rep,
            }
        )

    return out


# =========================
# ✅ NEW HELPERS: error flags
# =========================
def _has_errors(total_errors: int) -> bool:
    return int(total_errors or 0) > 0


def _has_errors_text(total_errors: int) -> str:
    return "has error" if _has_errors(total_errors) else "no error"


def _is_correct_from_status(status: str) -> bool:
    return (status or "").strip().lower() == "clean"


def build_message_payload(saved: dict) -> dict:
    text = saved.get("original_message") or ""

    # compute fallback totals from arrays
    g_f = len(saved.get("grammar_errors") or [])
    s_f = len(saved.get("spelling_errors") or [])
    p_f = len(saved.get("punctuation_errors") or [])
    w_f = len(saved.get("word_choice_errors") or [])
    total_fallback = g_f + s_f + p_f + w_f

    # ✅ prefer DB stored fields when present (for total_errors only)
    total_err = int(
        saved.get("total_errors") if saved.get("total_errors") is not None else total_fallback
    )

    # ✅ ALWAYS compute flags from total_errors (source of truth)
    has_errors = (total_err > 0)
    is_correct = (total_err == 0)
    has_errors_text = _has_errors_text(total_err)

    payload = {
        "action": "message_with_errors",
        "payload": {
            "_id": str(saved["_id"]),
            "sender_id": saved["sender_id"],
            "receiver_id": saved["receiver_id"],
            "text": text,

            # ✅ FLAGS (consistent)
            "total_errors": total_err,
            "has_errors": has_errors,
            "has_errors_text": has_errors_text,
            "is_correct": is_correct,

            "errors": {
                "grammar": normalize_errors(text, saved.get("grammar_errors", []), "grammar"),
                "spelling": normalize_errors(text, saved.get("spelling_errors", []), "spelling"),
                "punctuation": normalize_errors(text, saved.get("punctuation_errors", []), "punctuation"),
                "word_choice": normalize_errors(text, saved.get("word_choice_errors", []), "word_choice"),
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
# ✅ Comparison + scoring helpers
# =========================
def _i(us: dict, key: str) -> int:
    return int((us or {}).get(key) or 0)


def _safe_div(a: float, b: float) -> float:
    return 0.0 if b == 0 else a / b


def _clamp(v: float, lo: float, hi: float) -> float:
    return lo if v < lo else (hi if v > hi else v)


def _accuracy_score(total_errors: int, messages: int) -> float:
    m = max(1, int(messages or 0))
    err_per_msg = _safe_div(float(total_errors), float(m))
    score = 100.0 - (err_per_msg * 18.0)
    return _clamp(score, 0.0, 100.0)


def _independence_score(hints: int, messages: int) -> float:
    m = max(1, int(messages or 0))
    hint_rate = _safe_div(float(hints), float(m))
    score = 100.0 - (hint_rate * 25.0)
    return _clamp(score, 0.0, 100.0)


def _improvement_score(retry_improved: int, retry_total: int) -> float:
    t = int(retry_total or 0)
    if t <= 0:
        return 60.0  # neutral
    rate = _clamp(_safe_div(float(retry_improved), float(t)), 0.0, 1.0)
    return rate * 100.0


def _overall_score(acc: float, imp: float, indep: float) -> float:
    # weights (tweak anytime)
    return (acc * 0.45) + (imp * 0.30) + (indep * 0.25)


def _session_score_for_user(sdoc: dict, uid: str) -> float:
    uid = (uid or "").strip()
    us = ((sdoc.get("user_stats") or {}).get(uid) or {})

    msgs = int(us.get("messages_written") or 0)
    total_err = int(us.get("total_errors") or 0)

    hints = int(us.get("hints_used") or 0)

    rt = int(us.get("retry_total") or 0)
    ri = int(us.get("retry_improved") or 0)

    acc = _accuracy_score(total_err, msgs)
    indep = _independence_score(hints, msgs)
    imp = _improvement_score(ri, rt)
    return _overall_score(acc, imp, indep)


def _user_stats_from_session(sdoc: dict, uid: str) -> dict:
    uid = (uid or "").strip()
    us = ((sdoc.get("user_stats") or {}).get(uid) or {})
    msgs = _i(us, "messages_written")

    # fallback live snapshot (optional)
    if msgs <= 0:
        live = ((sdoc.get("live") or {}).get(uid) or {})
        return {
            "messages_written": 0,
            "total_errors": int(live.get("total_errors") or 0),
            "grammar_errors": int(live.get("grammar_errors") or 0),
            "spelling_errors": int(live.get("spelling_errors") or 0),
            "punctuation_errors": int(live.get("punctuation_errors") or 0),
            "word_choice_errors": int(live.get("word_choice_errors") or 0),
            "hints_used": int(live.get("hints_used") or 0),
            "retry_total": int(live.get("retry_total") or 0),
            "retry_improved": int(live.get("retry_improved") or 0),
        }

    return {
        "messages_written": msgs,
        "total_errors": _i(us, "total_errors"),
        "grammar_errors": _i(us, "grammar_errors"),
        "spelling_errors": _i(us, "spelling_errors"),
        "punctuation_errors": _i(us, "punctuation_errors"),
        "word_choice_errors": _i(us, "word_choice_errors"),
        "hints_used": _i(us, "hints_used"),
        "retry_total": _i(us, "retry_total"),
        "retry_improved": _i(us, "retry_improved"),
        "retry_clean": _i(us, "retry_clean"),
    }


def _history_avg_per_session(hist_docs: List[dict], uid: str) -> dict:
    sessions = 0
    sum_g = sum_s = sum_p = sum_w = 0
    sum_total = 0
    sum_msgs = 0
    sum_hints = 0
    sum_rt = 0
    sum_ri = 0

    for d in (hist_docs or []):
        us = ((d.get("user_stats") or {}).get(uid) or {})
        msgs = _i(us, "messages_written")
        if msgs <= 0:
            continue

        g = _i(us, "grammar_errors")
        s = _i(us, "spelling_errors")
        p = _i(us, "punctuation_errors")
        w = _i(us, "word_choice_errors")
        total = _i(us, "total_errors")

        sum_g += g
        sum_s += s
        sum_p += p
        sum_w += w
        sum_total += total
        sum_msgs += msgs

        sum_hints += _i(us, "hints_used")
        sum_rt += _i(us, "retry_total")
        sum_ri += _i(us, "retry_improved")

        sessions += 1

    if sessions == 0:
        return {
            "sessions_count": 0,
            "avg_messages_written": 0.0,
            "avg_total_errors": 0.0,
            "avg_grammar_errors": 0.0,
            "avg_spelling_errors": 0.0,
            "avg_punctuation_errors": 0.0,
            "avg_word_choice_errors": 0.0,
            "avg_hints_used": 0.0,
            "avg_retry_total": 0.0,
            "avg_retry_improved": 0.0,
        }

    return {
        "sessions_count": sessions,
        "avg_messages_written": sum_msgs / sessions,
        "avg_total_errors": sum_total / sessions,
        "avg_grammar_errors": sum_g / sessions,
        "avg_spelling_errors": sum_s / sessions,
        "avg_punctuation_errors": sum_p / sessions,
        "avg_word_choice_errors": sum_w / sessions,
        "avg_hints_used": sum_hints / sessions,
        "avg_retry_total": sum_rt / sessions,
        "avg_retry_improved": sum_ri / sessions,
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

                if not sid:
                    continue

                await session_stats.update_one(
                    {"session_id": sid, "ended": False},
                    {
                        "$set": {
                            "ended": True,
                            "ended_at": datetime.utcnow(),
                            "updated_at": datetime.utcnow(),
                            "ended_by": me,  # optional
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
                    {"$set": {"ended": True, "ended_at": datetime.utcnow().isoformat(), "updated_at": datetime.utcnow().isoformat()}},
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
                            "has_errors": _has_errors(pre["total_errors"]),
                            "has_errors_text": _has_errors_text(pre["total_errors"]),
                            "is_correct": _is_correct_from_status(pre["status"]),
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
                            "has_errors": _has_errors(pre["total_errors"]),
                            "has_errors_text": _has_errors_text(pre["total_errors"]),
                            "is_correct": _is_correct_from_status(pre["status"]),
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

                # ✅ STORE FLAGS IN DB
                has_errors = (total_err > 0)
                is_correct = (total_err == 0)
                has_errors_text = "has error" if has_errors else "no error"

                # ✅ IMPORTANT: ensure _id is ObjectId
                _oid = saved.get("_id")
                try:
                    _oid = to_object_id(str(_oid))
                except Exception:
                    # if already ObjectId or conversion fails, keep as is
                    pass

                await db["chat"].update_one(
                    {"_id": _oid},
                    {
                        "$set": {
                            "total_errors": total_err,
                            "has_errors": has_errors,
                            "has_errors_text": has_errors_text,
                            "is_correct": is_correct,
                            "updated_at": datetime.utcnow().isoformat(),
                        }
                    },
                )

                # ✅ reflect in saved object too
                saved["total_errors"] = total_err
                saved["has_errors"] = has_errors
                saved["has_errors_text"] = has_errors_text
                saved["is_correct"] = is_correct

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
                msg = await db["chat"].find_one({"_id": to_object_id(payload["message_id"])})
                if not msg:
                    continue

                hint_owner = (msg.get("sender_id") or "").strip()

                await inc_session(
                    session_id,
                    {
                        "hints_used": 1,
                        f"user_stats.{hint_owner}.hints_used": 1,
                    },
                )

                if msg.get("sender_hints_left", 0) <= 0:
                    continue

                orig_text = msg.get("original_message") or ""

                # ✅ DO NOT strip ranges anymore (needed for correct coloring)
                hint = {
                    "grammar": normalize_errors(orig_text, msg.get("grammar_errors"), "grammar"),
                    "spelling": normalize_errors(orig_text, msg.get("spelling_errors"), "spelling"),
                    "punctuation": normalize_errors(orig_text, msg.get("punctuation_errors"), "punctuation"),
                    "word_choice": normalize_errors(orig_text, msg.get("word_choice_errors"), "word_choice"),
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
                        {"action": "receiver_fix_result",
                         "payload": {"status": "wrong", "reason": "Empty correction.", "session_id": session_id}},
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
                            "payload": {"status": "wrong", "reason": "Still has mistakes.",
                                        "correct": msg.get("corrected_message", ""), "session_id": session_id},
                        },
                    )
                    continue

                await inc_session(session_id, {f"user_stats.{coach_id}.peer_fix_success": 1})
                await inc_session(session_id, {"receiver_fix_success": 1})

                await db["chat"].update_one({"_id": msg["_id"]}, {"$set": {"learning_state": "revealed"}})

                await safe_send(
                    msg["receiver_id"],
                    {"action": "receiver_fix_result",
                     "payload": {"status": "correct", "message": "✅ Correct fix!", "session_id": session_id}},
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
                    {"action": "explanation_required",
                     "payload": {"message_id": str(msg["_id"]), "session_id": session_id}},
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
                        {"action": "peer_hint",
                         "payload": {"message_id": payload["message_id"], "text": "No hints left.",
                                     "session_id": session_id}},
                    )
                    continue

                await safe_send(
                    msg["receiver_id"],
                    {
                        "action": "peer_hint_requested",
                        "payload": {"message_id": payload["message_id"], "from_sender_id": msg["sender_id"],
                                    "hints_left": left, "session_id": session_id},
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
                        "$push": {"peer_hints": {"from": msg["receiver_id"], "text": hint_text,
                                                 "created_at": datetime.utcnow().isoformat()}},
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
                    {"action": "retry_sentence_requested",
                     "payload": {"message_id": payload["message_id"], "from_user": msg["receiver_id"],
                                 "session_id": session_id}},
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

                orig_g = len(original.get("grammar_errors") or [])
                orig_s = len(original.get("spelling_errors") or [])
                orig_p = len(original.get("punctuation_errors") or [])
                orig_w = len(original.get("word_choice_errors") or [])
                orig_total = orig_g + orig_s + orig_p + orig_w

                improved = 1 if total_err < orig_total else 0
                clean = 1 if total_err == 0 else 0

                # ✅ STORE FLAGS IN DB (chat) for retry message too
                has_errors = (total_err > 0)
                is_correct = (total_err == 0)
                has_errors_text = "has error" if has_errors else "no error"

                _oid = saved.get("_id")
                try:
                    _oid = to_object_id(str(_oid))
                except Exception:
                    pass

                await db["chat"].update_one(
                    {"_id": _oid},
                    {
                        "$set": {
                            "total_errors": total_err,
                            "has_errors": has_errors,
                            "has_errors_text": has_errors_text,
                            "is_correct": is_correct,
                            "updated_at": datetime.utcnow().isoformat(),
                        }
                    },
                )

                # ✅ reflect in saved object too
                saved["total_errors"] = total_err
                saved["has_errors"] = has_errors
                saved["has_errors_text"] = has_errors_text
                saved["is_correct"] = is_correct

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

                        f"user_stats.{sender_id}.retry_total": 1,
                        f"user_stats.{sender_id}.retry_improved": improved,
                        f"user_stats.{sender_id}.retry_clean": clean,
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
                    {"action": "example_requested",
                     "payload": {"message_id": str(msg["_id"]), "from_receiver_id": msg["receiver_id"],
                                 "rule_type": rule_type, "session_id": session_id}},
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
                    {"$push": {
                        "rule_examples": {"rule_type": rule_type, "text": example_text, "from": msg.get("sender_id"),
                                          "created_at": datetime.utcnow().isoformat()}}}
                )

                await safe_send(
                    msg["receiver_id"],
                    {"action": "example_received",
                     "payload": {"message_id": str(msg["_id"]), "rule_type": rule_type, "text": example_text,
                                 "created_at": datetime.utcnow().isoformat(), "session_id": session_id}},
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

                await db["chat"].update_one(
                    {"_id": msg["_id"]},
                    {"$set": {"explanation": explanation, "explanation_ai_review": review}},
                )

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
    except Exception:
        if user_id:
            connections.pop(user_id, None)
    return
