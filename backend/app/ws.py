import json
from datetime import datetime
from typing import Optional, Dict, List, Tuple

from fastapi import WebSocket, WebSocketDisconnect, APIRouter

from .mongo import db
from .utlis import to_object_id  # keep your original import name
from .chat_service import (
    save_message,
    precheck_message,
    review_explanation,
    review_rule_example,
    review_retry_sentence,
)
from .progress_service import add_xp, add_fix

router = APIRouter()
connections: Dict[str, WebSocket] = {}

# ✅ per-session stats collection
session_stats = db["session_stats"]

# ✅ NEW: lifetime totals + ratings (for 100 msgs -> 5 stars)
user_totals = db["user_totals"]      # { user_id, messages_written, ... }
user_ratings = db["user_ratings"]    # { rater_id, ratee_id, session_id, stars, ... }

RATING_ELIGIBILITY_MESSAGES = 100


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
            },
            "$inc": inc,
            "$set": {
                "updated_at": datetime.utcnow().isoformat(),
                **(base or {}),  # ✅ خليها SET مش setOnInsert
            },
        },
        upsert=True,
    )


async def get_session_doc(session_id: str) -> Optional[dict]:
    session_id = (session_id or "").strip()
    if not session_id:
        return None
    return await session_stats.find_one({"session_id": session_id})


def _expand_to_word_bounds(text: str, s: int, en: int) -> Tuple[int, int]:
    """
    Expand a [s,en) range to cover the full word if the range starts/ends inside a word.
    Uses isalnum() as a simple word-char heuristic.
    """
    while s > 0 and text[s - 1].isalnum() and text[s].isalnum():
        s -= 1

    while en < len(text) and text[en - 1].isalnum() and text[en].isalnum():
        en += 1

    return s, en


def normalize_errors(text: str, errs: list, default_type: str) -> list:
    """
    Normalizes errors to consistent schema:
    type, start, end(EXCLUSIVE), span, message, replacement

    Fixes:
    - inclusive end -> exclusive end
    - punctuation span mismatch
    - broken highlights where start/end land inside a word (for grammar/spelling/word_choice)
    """
    text = text or ""
    out = []

    for e in (errs or []):
        if not isinstance(e, dict):
            continue

        t = (e.get("type") or default_type or "").strip() or default_type
        msg = (e.get("message") or e.get("msg") or "").strip()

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
            out.append({"type": t, "message": msg, "replacement": rep, "span": span})
            continue

        if s >= len(text):
            out.append({"type": t, "message": msg, "replacement": rep, "span": span})
            continue

        en = min(en, len(text))

        # ✅ Make end EXCLUSIVE and match span if possible
        if span:
            real_index = text.find(span)
            if real_index != -1:
                s = real_index
                en = real_index + len(span)

            if (en - s) < len(span):
                en = min(len(text), s + len(span))

        # ✅ avoid partial-word highlights (word-level types only)
        if t in {"grammar", "spelling", "word_choice"}:
            s, en = _expand_to_word_bounds(text, s, en)

        if en <= s:
            out.append({"type": t, "message": msg, "replacement": rep, "span": span})
            continue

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

    g_f = len(saved.get("grammar_errors") or [])
    s_f = len(saved.get("spelling_errors") or [])
    p_f = len(saved.get("punctuation_errors") or [])
    w_f = len(saved.get("word_choice_errors") or [])
    total_fallback = g_f + s_f + p_f + w_f

    total_err = int(
        saved.get("total_errors") if saved.get("total_errors") is not None else total_fallback
    )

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
            "peer_hints_left": saved.get("peer_hints_left", 2),
            "peer_hints": saved.get("peer_hints", []),
            "learning_state": saved.get("learning_state", "locked"),
            "is_corrected": saved.get("is_corrected", False),
            "created_at": saved.get("created_at") or datetime.utcnow().isoformat(),
            "session_id": saved.get("session_id"),
            "rule_examples": saved.get("rule_examples", []),
            "explanation": saved.get("explanation"),
            "explanation_ai_review": saved.get("explanation_ai_review"),
        },
    }

    for k in ("message_type", "retry_of", "retry_by"):
        if k in saved:
            payload["payload"][k] = saved[k]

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
        return 60.0
    rate = _clamp(_safe_div(float(retry_improved), float(t)), 0.0, 1.0)
    return rate * 100.0


def _overall_score(acc: float, imp: float, indep: float) -> float:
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

    # If no messages in this session, keep zeros (works for early-exit sessions)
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


async def _find_history_ended_sessions(pk: str, a: str, b: str, exclude_sid: str) -> List[dict]:
    """
    Return ended sessions for this pair, excluding the current session_id.
    """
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


# ==========================================================
# ✅ Ratings API
# ==========================================================
@router.get("/reviews/user/{user_id}")
async def get_user_rating_summary(user_id: str):
    uid = (user_id or "").strip()

    pipeline = [
        {"$match": {"ratee_id": uid}},
        {"$group": {"_id": "$ratee_id", "avg_stars": {"$avg": "$stars"}, "ratings_count": {"$sum": 1}}},
    ]

    agg = await user_ratings.aggregate(pipeline).to_list(length=1)
    if not agg:
        return {"user_id": uid, "avg_stars": 0.0, "ratings_count": 0}

    return {
        "user_id": uid,
        "avg_stars": round(float(agg[0]["avg_stars"]), 2),
        "ratings_count": int(agg[0]["ratings_count"]),
    }


async def inc_user_total_messages(uid: str, inc: int = 1) -> None:
    uid = (uid or "").strip()
    if not uid:
        return
    await user_totals.update_one(
        {"user_id": uid},
        {
            "$setOnInsert": {"user_id": uid, "created_at": datetime.utcnow().isoformat()},
            "$inc": {"messages_written": int(inc)},
            "$set": {"updated_at": datetime.utcnow().isoformat()},
        },
        upsert=True,
    )


async def get_user_total_messages(uid: str) -> int:
    uid = (uid or "").strip()
    if not uid:
        return 0
    doc = await user_totals.find_one({"user_id": uid})
    return int((doc or {}).get("messages_written") or 0)


def _stars_ok(stars) -> int:
    try:
        s = int(stars)
    except Exception:
        s = 0
    return max(1, min(5, s))


async def submit_user_rating(
    rater_id: str,
    ratee_id: str,
    stars: int,
    session_id: Optional[str] = None,
) -> dict:
    rater_id = (rater_id or "").strip()
    ratee_id = (ratee_id or "").strip()
    session_id = (session_id or "").strip() or None

    if not rater_id or not ratee_id or rater_id == ratee_id:
        return {"ok": False, "reason": "Invalid users."}

    total = await get_user_total_messages(rater_id)
    if total < RATING_ELIGIBILITY_MESSAGES:
        return {
            "ok": False,
            "reason": "Not eligible yet.",
            "messages_written": total,
            "needed": max(0, RATING_ELIGIBILITY_MESSAGES - total),
        }

    stars = _stars_ok(stars)

    # ✅ One rating per (rater -> ratee) per session (if session_id present)
    filt = {"rater_id": rater_id, "ratee_id": ratee_id}
    if session_id is not None:
        filt["session_id"] = session_id

    await user_ratings.update_one(
        filt,
        {
            "$set": {
                "rater_id": rater_id,
                "ratee_id": ratee_id,
                "session_id": session_id,
                "stars": stars,
                "updated_at": datetime.utcnow().isoformat(),
            },
            "$setOnInsert": {"created_at": datetime.utcnow().isoformat()},
        },
        upsert=True,
    )

    pipeline = [
        {"$match": {"ratee_id": ratee_id}},
        {"$group": {"_id": "$ratee_id", "avg": {"$avg": "$stars"}, "count": {"$sum": 1}}},
    ]
    agg = await user_ratings.aggregate(pipeline).to_list(length=1)
    avg = float(agg[0]["avg"]) if agg else 0.0
    count = int(agg[0]["count"]) if agg else 0

    return {
        "ok": True,
        "ratee_id": ratee_id,
        "stars": stars,
        "avg_stars": round(avg, 2),
        "ratings_count": count,
    }


def _safe_json_loads(raw: str) -> dict:
    try:
        d = json.loads(raw)
        return d if isinstance(d, dict) else {}
    except Exception:
        return {}


def _first_error(saved_chat_doc: dict) -> dict:
    # Return first error dict (with replacement) if available
    for key in ("grammar_errors", "spelling_errors", "punctuation_errors", "word_choice_errors"):
        lst = saved_chat_doc.get(key) or []
        if isinstance(lst, list) and lst:
            e = lst[0]
            return e if isinstance(e, dict) else {}
    return {}


async def _get_chat_doc(message_id: str) -> Optional[dict]:
    mid = (message_id or "").strip()
    if not mid:
        return None
    try:
        oid = to_object_id(mid)
    except Exception:
        return None
    return await db["chat"].find_one({"_id": oid})


async def _reveal_for_both(message_id: str, corrected_text: str, sender_id: str, receiver_id: str) -> None:
    corrected_text = (corrected_text or "").strip()
    await safe_send(sender_id, {"action": "reveal_correction", "payload": {"message_id": message_id, "text": corrected_text}})
    await safe_send(receiver_id, {"action": "reveal_correction", "payload": {"message_id": message_id, "text": corrected_text}})


@router.websocket("/ws")
async def websocket(ws: WebSocket):
    await ws.accept()
    user_id = (ws.query_params.get("user_id") or "").strip()
    if user_id:
        connections[user_id] = ws

    try:
        while True:
            raw = await ws.receive_text()
            data = _safe_json_loads(raw)

            action = data.get("action")
            payload = data.get("payload", {}) or {}
            session_id = _sid(payload)

            # =========================
            # ✅ eligibility check (100 messages -> can rate)
            # =========================
            if action == "can_rate_check":
                uid = (payload.get("user_id") or payload.get("sender_id") or "").strip()
                total = await get_user_total_messages(uid)
                ok = total >= RATING_ELIGIBILITY_MESSAGES
                await safe_send(
                    uid,
                    {
                        "action": "can_rate_result",
                        "payload": {
                            "ok": ok,
                            "messages_written": total,
                            "needed": max(0, RATING_ELIGIBILITY_MESSAGES - total),
                            "session_id": session_id,
                        },
                    },
                )
                continue

            # =========================
            # ✅ submit rating (5 stars)
            # payload: { rater_id, ratee_id, stars, session_id }
            # =========================
            if action == "submit_rating":
                rater = (payload.get("rater_id") or payload.get("sender_id") or "").strip()
                ratee = (payload.get("ratee_id") or payload.get("receiver_id") or "").strip()
                stars = payload.get("stars", 0)

                res = await submit_user_rating(rater, ratee, stars, session_id or None)

                await safe_send(rater, {"action": "rating_result", "payload": res})
                if res.get("ok"):
                    await safe_send(ratee, {"action": "rating_received", "payload": res})
                continue

            # =========================
            # ✅ leave_session (END on back button)
            # =========================
            if action == "leave_session":
                sid = (payload.get("session_id") or "").strip()
                me = (payload.get("me") or "").strip()
                partner = (payload.get("partner") or "").strip()

                if not sid:
                    continue

                pk = _pair_key(me, partner)

                await session_stats.update_one(
                    {"session_id": sid},
                    {
                        "$set": {
                            "ended": True,
                            "ended_at": datetime.utcnow().isoformat(),
                            "updated_at": datetime.utcnow().isoformat(),
                            "ended_by": me,

                            # ✅ مهم جدًا: ثبّت حقول الربط
                            "pair_key": pk,
                            "sender_id": me,
                            "receiver_id": partner,
                        },
                        "$setOnInsert": {
                            "session_id": sid,
                            "created_at": datetime.utcnow().isoformat(),
                        },
                    },
                    upsert=True,
                )

                await safe_send(me, {
                    "action": "session_ended",
                    "payload": {"ok": True, "session_id": sid}
                })
                continue

            # =========================
            # ✅ end session (Report button)
            # =========================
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
            # ✅ compare: current session vs history avg
            # =========================
            if action == "compare_pair_history":
                me = (payload.get("me") or payload.get("sender_id") or "").strip()
                partner = (payload.get("partner") or payload.get("receiver_id") or "").strip()
                base_sid = (payload.get("base_session_id") or payload.get("session_id") or "").strip()

                if not me or not partner:
                    await safe_send(me, {
                        "action": "pair_history_comparison",
                        "payload": {"ok": False, "reason": "Missing users", "session_id": base_sid}
                    })
                    continue

                pk = _pair_key(me, partner)

                # If no base_sid given, try latest ended session
                if not base_sid:
                    last = await session_stats.find_one(
                        {"ended": True, "$or": [{"pair_key": pk}, {"sender_id": me, "receiver_id": partner}, {"sender_id": partner, "receiver_id": me}]},
                        sort=[("ended_at", -1)],
                    )
                    base_sid = (last or {}).get("session_id", "")

                cur_doc = await get_session_doc(base_sid)
                if not cur_doc:
                    cur_doc = {}

                hist_docs = await _find_history_ended_sessions(pk, me, partner, exclude_sid=base_sid)

                current = _user_stats_from_session(cur_doc or {}, me)
                history_avg = _history_avg_per_session(hist_docs, me)

                improved = {
                    "grammar": int(current.get("grammar_errors", 0)) < float(history_avg.get("avg_grammar_errors", 0.0)),
                    "spelling": int(current.get("spelling_errors", 0)) < float(history_avg.get("avg_spelling_errors", 0.0)),
                    "punctuation": int(current.get("punctuation_errors", 0)) < float(history_avg.get("avg_punctuation_errors", 0.0)),
                    "word_choice": int(current.get("word_choice_errors", 0)) < float(history_avg.get("avg_word_choice_errors", 0.0)),
                }

                await safe_send(me, {
                    "action": "pair_history_comparison",
                    "payload": {
                        "ok": True,
                        "current": current,
                        "history_avg": history_avg,
                        "improved": improved,
                        "session_id": base_sid,
                    }
                })
                continue

            # =========================
            # ✅ PRECHECK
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

            # =========================
            # ✅ sender tries to fix
            # =========================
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

            # =========================
            # ✅ send anyway (final)
            # =========================
            if action == "send_anyway":
                saved = await save_message(payload)

                sid_final = (payload.get("session_id") or saved.get("session_id") or "").strip()
                sender = (saved.get("sender_id") or "").strip()
                receiver = (saved.get("receiver_id") or "").strip()

                # ✅ lifetime count for sender (100 msgs unlock rating)
                await inc_user_total_messages(sender, 1)

                g = len(saved.get("grammar_errors") or [])
                s = len(saved.get("spelling_errors") or [])
                p = len(saved.get("punctuation_errors") or [])
                w = len(saved.get("word_choice_errors") or [])
                total_err = g + s + p + w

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

            # =========================
            # ✅ sender_request_hint (AI hint)
            # =========================
            if action == "sender_request_hint":
                mid = (payload.get("message_id") or "").strip()
                uid = (payload.get("sender_id") or payload.get("user_id") or user_id or "").strip()
                if not mid or not uid:
                    continue

                doc = await _get_chat_doc(mid)
                if not doc:
                    continue

                # decrement hints (min 0)
                cur_left = int(doc.get("sender_hints_left") or 0)
                new_left = max(0, cur_left - 1)

                # for UI we send errors always (same as stored normalized)
                text = doc.get("original_message") or ""
                errs = {
                    "grammar": normalize_errors(text, doc.get("grammar_errors", []), "grammar"),
                    "spelling": normalize_errors(text, doc.get("spelling_errors", []), "spelling"),
                    "punctuation": normalize_errors(text, doc.get("punctuation_errors", []), "punctuation"),
                    "word_choice": normalize_errors(text, doc.get("word_choice_errors", []), "word_choice"),
                }

                await db["chat"].update_one(
                    {"_id": doc["_id"]},
                    {"$set": {"sender_hints_left": new_left, "updated_at": datetime.utcnow().isoformat()}},
                )

                await inc_session(session_id, {f"user_stats.{uid}.hints_used": 1})
                await safe_send(uid, {"action": "sender_hint", "payload": {"message_id": mid, "errors": errs, "sender_hints_left": new_left}})
                continue

            # =========================
            # ✅ receiver_fix_attempt (one try)
            # =========================
            if action == "receiver_fix_attempt":
                mid = (payload.get("message_id") or "").strip()
                attempt_text = (payload.get("text") or "").strip()
                if not mid:
                    continue

                doc = await _get_chat_doc(mid)
                if not doc:
                    continue

                correct = (doc.get("corrected_message") or "").strip()
                sender = (doc.get("sender_id") or "").strip()
                receiver = (doc.get("receiver_id") or "").strip()

                is_ok = (attempt_text == correct) and bool(correct)

                if is_ok:
                    await db["chat"].update_one(
                        {"_id": doc["_id"]},
                        {"$set": {"learning_state": "revealed", "is_corrected": True, "updated_at": datetime.utcnow().isoformat()}},
                    )
                    await inc_session(session_id, {"receiver_fix_success": 1})
                    await safe_send(receiver, {"action": "receiver_fix_result", "payload": {"status": "correct", "message": "Great job!"}})
                    await _reveal_for_both(mid, correct, sender, receiver)
                else:
                    await inc_session(session_id, {"receiver_fix_fail": 1})
                    await safe_send(receiver, {"action": "receiver_fix_result", "payload": {"status": "wrong", "correct": correct, "reason": "Incorrect fix."}})
                    # reveal for both
                    await db["chat"].update_one(
                        {"_id": doc["_id"]},
                        {"$set": {"learning_state": "revealed", "is_corrected": True, "updated_at": datetime.utcnow().isoformat()}},
                    )
                    await _reveal_for_both(mid, correct, sender, receiver)

                continue

            # =========================
            # ✅ receiver_dont_know (reveal)
            # =========================
            if action == "receiver_dont_know":
                mid = (payload.get("message_id") or "").strip()
                if not mid:
                    continue
                doc = await _get_chat_doc(mid)
                if not doc:
                    continue

                correct = (doc.get("corrected_message") or "").strip()
                sender = (doc.get("sender_id") or "").strip()
                receiver = (doc.get("receiver_id") or "").strip()

                await db["chat"].update_one(
                    {"_id": doc["_id"]},
                    {"$set": {"learning_state": "revealed", "is_corrected": True, "updated_at": datetime.utcnow().isoformat()}},
                )
                await inc_session(session_id, {"receiver_dont_know": 1})
                await _reveal_for_both(mid, correct, sender, receiver)
                continue

            # =========================
            # ✅ ask_peer_hint (sender asks receiver)
            # =========================
            if action == "ask_peer_hint":
                mid = (payload.get("message_id") or "").strip()
                if not mid:
                    continue
                doc = await _get_chat_doc(mid)
                if not doc:
                    continue

                sender = (doc.get("sender_id") or "").strip()
                receiver = (doc.get("receiver_id") or "").strip()

                # decrement peer_hints_left on sender side (stored on message)
                cur_left = int(doc.get("peer_hints_left") or 0)
                if cur_left <= 0:
                    await safe_send(sender, {"action": "peer_hint", "payload": {"message_id": mid, "text": "No hints left.", "peer_hints_left": 0}})
                    continue

                new_left = max(0, cur_left - 1)
                await db["chat"].update_one(
                    {"_id": doc["_id"]},
                    {"$set": {"peer_hints_left": new_left, "updated_at": datetime.utcnow().isoformat()}},
                )

                await safe_send(receiver, {"action": "peer_hint_requested", "payload": {"message_id": mid, "hints_left": new_left}})
                continue

            # =========================
            # ✅ submit_peer_hint (receiver writes hint)
            # =========================
            if action == "submit_peer_hint":
                mid = (payload.get("message_id") or "").strip()
                text = (payload.get("text") or "").strip()
                if not mid or not text:
                    continue

                doc = await _get_chat_doc(mid)
                if not doc:
                    continue

                sender = (doc.get("sender_id") or "").strip()
                receiver = (doc.get("receiver_id") or "").strip()

                hint_obj = {"text": text, "created_at": datetime.utcnow().isoformat()}
                await db["chat"].update_one(
                    {"_id": doc["_id"]},
                    {"$push": {"peer_hints": hint_obj}, "$set": {"updated_at": datetime.utcnow().isoformat()}},
                )

                # send to both
                out = {"action": "peer_hint", "payload": {"message_id": mid, "text": text, "created_at": hint_obj["created_at"], "peer_hints_left": int(doc.get("peer_hints_left") or 0)}}
                await safe_send(sender, out)
                await safe_send(receiver, out)
                continue

            # =========================
            # ✅ receiver_try_form_submit (mini quiz)
            # =========================
            if action == "receiver_try_form_submit":
                mid = (payload.get("message_id") or "").strip()
                wrong_word = (payload.get("wrong_word") or "").strip()
                correct_word = (payload.get("correct_word") or "").strip()
                reason = (payload.get("reason") or "").strip()

                if not mid:
                    continue

                doc = await _get_chat_doc(mid)
                if not doc:
                    continue

                receiver = (doc.get("receiver_id") or "").strip()

                e = _first_error(doc)
                exp_wrong = (e.get("word") or e.get("span") or "").strip()
                exp_correct = (e.get("replacement") or e.get("replace") or "").strip()

                ok = bool(reason) and (correct_word.lower() == exp_correct.lower()) and (wrong_word.lower() == exp_wrong.lower() or not exp_wrong)
                await safe_send(receiver, {"action": "try_form_result", "payload": {"ok": ok, "feedback": "✅ Correct" if ok else "❌ Wrong"}})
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

            # =========================
            # ✅ request_retry_sentence (receiver -> sender)
            # =========================
            if action == "request_retry_sentence":
                mid = (payload.get("message_id") or "").strip()
                if not mid:
                    continue

                doc = await _get_chat_doc(mid)
                if not doc:
                    continue

                sender = (doc.get("sender_id") or "").strip()
                await safe_send(sender, {"action": "retry_sentence_requested", "payload": {"message_id": mid}})
                continue

            # =========================
            # ✅ submit_retry_sentence (sender writes new sentence)
            # =========================
            if action == "submit_retry_sentence":
                mid = (payload.get("message_id") or "").strip()
                new_text = (payload.get("text") or "").strip()
                sender_id = (payload.get("sender_id") or payload.get("user_id") or "").strip()

                if not mid or not new_text:
                    continue

                orig = await _get_chat_doc(mid)
                if not orig:
                    continue

                # Review the retry sentence (AI)
                review = await review_retry_sentence(
                    {
                        "text": new_text,
                        "language": orig.get("language") or "en",
                        "primary_rule_type": orig.get("primary_rule_type") or "grammar",
                        "original_message_id": mid,
                    }
                )

                if not review.get("ok", True):
                    await safe_send(sender_id, {"action": "retry_sentence_rejected", "payload": {"feedback": review.get("feedback", "Retry rejected.")}})
                    continue

                # Save as a new message (reuse save_message contract)
                saved = await save_message(
                    {
                        "sender_id": orig.get("sender_id"),
                        "receiver_id": orig.get("receiver_id"),
                        "text": new_text,
                        "language": orig.get("language"),
                        "language_name": orig.get("language_name"),
                        "session_id": orig.get("session_id") or session_id,
                        "message_type": "retry_attempt",
                        "retry_of": mid,
                        "retry_by": orig.get("sender_id"),
                        "primary_rule_type": orig.get("primary_rule_type"),
                    }
                )

                # compute errors
                g = len(saved.get("grammar_errors") or [])
                s = len(saved.get("spelling_errors") or [])
                p = len(saved.get("punctuation_errors") or [])
                w = len(saved.get("word_choice_errors") or [])
                total_err = g + s + p + w

                saved["total_errors"] = total_err
                saved["has_errors"] = total_err > 0
                saved["has_errors_text"] = _has_errors_text(total_err)
                saved["is_correct"] = total_err == 0

                # mark retry improved if fewer errors than original
                orig_total = int(orig.get("total_errors") or 0)
                improved = 1 if total_err < orig_total else 0
                clean = 1 if total_err == 0 else 0

                sid_final = (saved.get("session_id") or session_id or "").strip()
                sender = (saved.get("sender_id") or "").strip()
                receiver = (saved.get("receiver_id") or "").strip()

                await inc_session(
                    sid_final,
                    {
                        "retry_sentences": 1,
                        f"user_stats.{sender}.messages_written": 1,
                        f"user_stats.{sender}.total_errors": total_err,
                        f"user_stats.{sender}.grammar_errors": g,
                        f"user_stats.{sender}.spelling_errors": s,
                        f"user_stats.{sender}.punctuation_errors": p,
                        f"user_stats.{sender}.word_choice_errors": w,
                        f"user_stats.{sender}.retry_total": 1,
                        f"user_stats.{sender}.retry_improved": improved,
                        f"user_stats.{sender}.retry_clean": clean,
                    },
                    base={"sender_id": sender, "receiver_id": receiver, "pair_key": _pair_key(sender, receiver)},
                )

                response = build_message_payload(saved)
                await safe_send(sender, response)
                await safe_send(receiver, response)
                continue

            # =========================
            # ✅ receiver_request_example (receiver -> sender)
            # =========================
            if action == "receiver_request_example":
                mid = (payload.get("message_id") or "").strip()
                rule_type = (payload.get("rule_type") or "grammar").strip()
                if not mid:
                    continue

                doc = await _get_chat_doc(mid)
                if not doc:
                    continue

                sender = (doc.get("sender_id") or "").strip()
                await safe_send(sender, {"action": "example_requested", "payload": {"message_id": mid, "rule_type": rule_type}})
                continue

            # =========================
            # ✅ sender_submit_example (sender writes an example)
            # =========================
            if action == "sender_submit_example":
                mid = (payload.get("message_id") or "").strip()
                text = (payload.get("text") or "").strip()
                rule_type = (payload.get("rule_type") or "grammar").strip()
                sender_uid = (payload.get("sender_id") or "").strip()

                if not mid or not text:
                    continue

                doc = await _get_chat_doc(mid)
                if not doc:
                    continue

                # AI review
                rv = await review_rule_example({"text": text, "rule_type": rule_type, "language": doc.get("language") or "en"})
                if rv.get("ok") is False:
                    await safe_send(sender_uid, {"action": "example_rejected", "payload": {"feedback": rv.get("feedback", "Example rejected.")}})
                    continue

                ex = {"rule_type": rule_type, "text": text, "created_at": datetime.utcnow().isoformat()}
                await db["chat"].update_one(
                    {"_id": doc["_id"]},
                    {"$push": {"rule_examples": ex}, "$set": {"updated_at": datetime.utcnow().isoformat()}},
                )

                sender = (doc.get("sender_id") or "").strip()
                receiver = (doc.get("receiver_id") or "").strip()

                await safe_send(sender, {"action": "example_received", "payload": {"message_id": mid, **ex}})
                await safe_send(receiver, {"action": "example_received", "payload": {"message_id": mid, **ex}})
                continue

            # =========================
            # ✅ submit_explanation (receiver explains correction)
            # =========================
            if action == "submit_explanation":
                mid = (payload.get("message_id") or "").strip()
                explanation = (payload.get("explanation") or "").strip()
                if not mid or not explanation:
                    continue

                doc = await _get_chat_doc(mid)
                if not doc:
                    continue

                receiver = (doc.get("receiver_id") or "").strip()
                sender = (doc.get("sender_id") or "").strip()

                rv = await review_explanation({"text": explanation, "language": doc.get("language") or "en"})
                if rv.get("ok") is False:
                    await safe_send(receiver, {"action": "explanation_rejected", "payload": {"message_id": mid, "feedback": rv.get("feedback", "Please improve your explanation."), "score": rv.get("score"), "issues": rv.get("issues", [])}})
                    continue

                ai_review = {"score": rv.get("score", ""), "feedback": rv.get("feedback", "")}
                await db["chat"].update_one(
                    {"_id": doc["_id"]},
                    {"$set": {"explanation": explanation, "explanation_ai_review": ai_review, "updated_at": datetime.utcnow().isoformat()}},
                )

                out = {"action": "explanation_added", "payload": {"message_id": mid, "ai_review": ai_review}}
                await safe_send(sender, out)
                await safe_send(receiver, out)
                continue

            # Unknown action: ignore

    except WebSocketDisconnect:
        if user_id:
            connections.pop(user_id, None)
    except Exception:
        if user_id:
            connections.pop(user_id, None)
    finally:
        if user_id:
            connections.pop(user_id, None)
