import os
import re
import uuid
from typing import Any, Dict, List, Optional, Tuple

from fastapi import APIRouter, HTTPException
from pydantic import BaseModel, Field

from .scenario_llm import call_llm_text, call_llm_json
from .tts_api import tts_mp3_base64  # your working TTS

# ✅ Use the SAME progress saver used by daily challenges (Mongo XP)
# NOTE: This must exist in backend/app/progress_saver.py
from .progress_service import add_xp


router = APIRouter(prefix="/scenario", tags=["scenario"])

# In-memory sessions (OK since you said you don't store scenario messages)
SESSIONS: Dict[str, Dict[str, Any]] = {}


# ----------------------------
# Models
# ----------------------------
class ScenarioStartIn(BaseModel):
    user_id: int
    scenario_id: str
    title: str
    setting: str
    description: str
    user_role: str
    ai_role: str
    keywords: List[str]


class ScenarioMessageIn(BaseModel):
    session_id: str
    message: str


class Highlight(BaseModel):
    start: int
    end: int
    suggest: str = ""


class ReplyItem(BaseModel):
    from_ai: bool = True
    kind: str  # chat | tip | alert | correction | user | progress | summary | end
    text: str
    audio_base64: str = ""
    highlights: List[Highlight] = Field(default_factory=list)
    meta: Dict[str, Any] = Field(default_factory=dict)


class ScenarioOut(BaseModel):
    session_id: str
    replies: List[ReplyItem]


# ----------------------------
# Prompting
# ----------------------------
def _system_prompt(s: ScenarioStartIn) -> str:
    return f"""
You are Fluentz Scenario Tutor — friendly, fun, and natural.

Scenario:
- Title: {s.title}
- Setting: {s.setting}
- Description: {s.description}
- User role: {s.user_role}
- AI role: {s.ai_role}
- Keywords to naturally include: {", ".join(s.keywords)}

Core rules:
1) Be engaging & not robotic: short lines, warm tone, ask follow-ups, sometimes give 2 choices.
2) Roleplay realistically in the scenario.
3) Teach natural spoken language:
   - If user sentence is correct but unnatural, suggest a more native phrase.
   - Example: "I want coffee" -> suggest "Can I have a coffee, please?"
4) DO NOT treat capitalization or punctuation as errors.
5) DO detect grammar + spelling mistakes (typos) and help fix them.

Conversation pacing:
- Keep replies short (1–2 messages).
- After enough progress (around 8–12 user turns), naturally try to close by asking:
  "Do you want anything else?"
- If the user says no, end the scenario politely.

Tone:
- Friendly, supportive, light emojis (not too many).
""".strip()


def _recent_dialogue_text(session: Dict[str, Any], max_pairs: int = 4) -> str:
    msgs = session.get("messages", [])
    trimmed = [m for m in msgs if m.get("role") in ("user", "assistant")][-max_pairs * 2 :]
    lines = []
    for m in trimmed:
        role = "User" if m["role"] == "user" else "AI"
        lines.append(f"{role}: {m.get('content','')}")
    return "\n".join(lines).strip()


def _tutor_json_prompt(user_msg: str, recent_dialogue: str) -> List[Dict[str, str]]:
    """
    LLM returns ONLY JSON.

    We will:
    - Ignore capitalization & punctuation as mistakes
    - Detect grammar + spelling mistakes
    - Provide native-style suggestion even when has_error=false
    - Provide highlights for ONLY wrong word(s) in user_msg
    - Include error_types list: ["grammar", "spelling"] (no punctuation/caps)
    """
    return [
        {
            "role": "system",
            "content": """
You are an English tutor for a roleplay chat.
Return ONLY valid JSON.

Rules:
- Ignore capitalization and punctuation as mistakes. Do NOT flag missing commas/periods or wrong capitalization.
- DO flag grammar mistakes and spelling/typos.
- If sentence is correct but unnatural, set has_error=false and provide natural_suggestion.

Highlighting:
- highlights must refer to character positions in the ORIGINAL user message.
- Only highlight the incorrect word/phrase, not the whole sentence.
- start is inclusive, end is exclusive.

JSON schema:
{
  "has_error": true/false,
  "corrected": "string (only if has_error=true else empty)",
  "explanation": "very short (only if has_error=true else empty)",
  "natural_suggestion": "string (can be empty)",
  "error_types": ["grammar","spelling"],   // list can be empty
  "highlights": [{"start":0,"end":5,"suggest":"replacement"}]
}
""".strip(),
        },
        {
            "role": "user",
            "content": f"""Recent dialogue (for context):
{recent_dialogue}

User message:
{user_msg}
""".strip(),
        },
    ]


# ----------------------------
# Helpers
# ----------------------------
def _make_audio(text: str) -> str:
    if not text.strip():
        return ""
    try:
        voice = os.getenv("OPENAI_TTS_VOICE", "alloy")
        return tts_mp3_base64(text, voice=voice) or ""
    except Exception:
        return ""


def _sanitize_highlights(user_text: str, highlights: Any) -> List[Dict[str, Any]]:
    if not isinstance(highlights, list):
        return []
    out = []
    n = len(user_text)
    for h in highlights:
        if not isinstance(h, dict):
            continue
        try:
            start = int(h.get("start", -1))
            end = int(h.get("end", -1))
            suggest = str(h.get("suggest", "") or "")
        except Exception:
            continue
        if start < 0 or end <= start or end > n:
            continue
        if start == 0 and end == n:
            continue
        out.append({"start": start, "end": end, "suggest": suggest})
    return out


def _asked_anything_else(ai_text: str) -> bool:
    t = (ai_text or "").lower()
    return ("anything else" in t) or ("do you want anything else" in t) or ("would you like anything else" in t)


def _user_says_no(user_text: str) -> bool:
    t = (user_text or "").strip().lower()
    # strong “no” patterns
    patterns = [
        r"^no$",
        r"^nope$",
        r"^nah$",
        r"^no thanks$",
        r"^no thank you$",
        r"^that's all$",
        r"^that is all$",
        r"^nothing else$",
        r"^i'm good$",
        r"^im good$",
        r"^all good$",
        r"^no,? that's all$",
    ]
    return any(re.match(p, t) for p in patterns)


def _update_counts(session: Dict[str, Any], error_types: List[str], has_error: bool):
    # per-turn stats
    session["turns"] = int(session.get("turns", 0)) + 1

    if "grammar" not in session:
        session["grammar"] = {"wrong_turns": 0}
    if "spelling" not in session:
        session["spelling"] = {"wrong_turns": 0}

    # We score by "turns with error type"
    if has_error:
        if "grammar" in error_types:
            session["grammar"]["wrong_turns"] += 1
        if "spelling" in error_types:
            session["spelling"]["wrong_turns"] += 1


def _score_out_of_10(turns: int, wrong_turns: int) -> int:
    if turns <= 0:
        return 10
    correct_turns = max(turns - wrong_turns, 0)
    val = round((correct_turns / turns) * 10)
    return max(0, min(10, int(val)))


def _compute_summary(session: Dict[str, Any]) -> Tuple[int, int, int]:
    turns = int(session.get("turns", 0))
    g_wrong = int(session.get("grammar", {}).get("wrong_turns", 0))
    s_wrong = int(session.get("spelling", {}).get("wrong_turns", 0))

    grammar10 = _score_out_of_10(turns, g_wrong)
    spelling10 = _score_out_of_10(turns, s_wrong)

    # Points: base 50 + bonus up to 50 from accuracy
    # Accuracy avg out of 10 => convert to 0..1 => bonus
    avg10 = (grammar10 + spelling10) / 2.0
    bonus = round((avg10 / 10.0) * 50)
    points = int(50 + bonus)  # 50..100

    return grammar10, spelling10, points


def _progress_text(grammar10: int, spelling10: int) -> str:
    return f"Progress: Grammar {grammar10}/10 • Spelling {spelling10}/10"


# ----------------------------
# Routes
# ----------------------------
@router.post("/start", response_model=ScenarioOut)
async def start_scenario(payload: ScenarioStartIn):
    session_id = uuid.uuid4().hex
    system = _system_prompt(payload)

    messages = [
        {"role": "system", "content": system},
        {"role": "user", "content": "Start the scenario. Introduce yourself warmly and ask the first question naturally."},
    ]

    try:
        first_reply = call_llm_text(messages)
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"LLM error: {e}")

    SESSIONS[session_id] = {
        "user_id": payload.user_id,
        "scenario_id": payload.scenario_id,
        "messages": [
            {"role": "system", "content": system},
            {"role": "assistant", "content": first_reply},
        ],
        "retry_left": 1,          # ✅ 1 retry max
        "awaiting_retry": False,
        "awaiting_close": _asked_anything_else(first_reply),
        "turns": 0,
        "grammar": {"wrong_turns": 0},
        "spelling": {"wrong_turns": 0},
        "done": False,
        "final_points": 0,
    }

    return {
        "session_id": session_id,
        "replies": [
            {
                "from_ai": True,
                "kind": "chat",
                "text": first_reply,
                "audio_base64": _make_audio(first_reply),
                "highlights": [],
                "meta": {},
            }
        ],
    }


@router.post("/message", response_model=ScenarioOut)
async def send_message(payload: ScenarioMessageIn):
    session = SESSIONS.get(payload.session_id)
    if not session:
        raise HTTPException(status_code=404, detail="Scenario session not found")

    if session.get("done") is True:
        return {"session_id": payload.session_id, "replies": []}

    user_text = (payload.message or "").strip()
    if not user_text:
        return {"session_id": payload.session_id, "replies": []}

    # ✅ If AI previously asked "Do you want anything else?" and user said "no" => finish now
    if session.get("awaiting_close") is True and _user_says_no(user_text):
        session["done"] = True

        # still add user bubble
        replies: List[Dict[str, Any]] = [
            {
                "from_ai": False,
                "kind": "user",
                "text": user_text,
                "audio_base64": "",
                "highlights": [],
                "meta": {},
            }
        ]

        grammar10, spelling10, points = _compute_summary(session)
        session["final_points"] = points

        # ✅ Store ONLY points as XP in Mongo (same as challenges)
        try:
            await add_xp(str(session["user_id"]), points)
        except Exception:
            # don't crash scenario if db fails
            pass

        summary_text = (
            "Scenario completed ✅\n\n"
            f"Grammar: {grammar10}/10\n"
            f"Spelling: {spelling10}/10\n\n"
            f"Points earned: +{points} ⭐"
        )

        replies.append(
            {
                "from_ai": True,
                "kind": "summary",
                "text": summary_text,
                "audio_base64": _make_audio("Great job! Scenario completed."),
                "highlights": [],
                "meta": {"grammar10": grammar10, "spelling10": spelling10, "points": points},
            }
        )

        replies.append(
            {
                "from_ai": True,
                "kind": "end",
                "text": "Awesome work 😊 Want to try another scenario?",
                "audio_base64": "",
                "highlights": [],
                "meta": {"done": True},
            }
        )

        return {"session_id": payload.session_id, "replies": replies}

    # Always append user to history
    session["messages"].append({"role": "user", "content": user_text})

    # Tutor JSON (error detect + natural suggestion + highlights)
    recent_dialogue = _recent_dialogue_text(session)
    tutor = call_llm_json(_tutor_json_prompt(user_text, recent_dialogue))

    has_error = bool(tutor.get("has_error", False))
    corrected = (tutor.get("corrected") or "").strip()
    explanation = (tutor.get("explanation") or "").strip()
    natural = (tutor.get("natural_suggestion") or "").strip()
    error_types = tutor.get("error_types") if isinstance(tutor.get("error_types"), list) else []
    error_types = [str(x).strip().lower() for x in error_types if str(x).strip()]
    highlights = _sanitize_highlights(user_text, tutor.get("highlights"))

    # Update scoring counts (per-turn)
    _update_counts(session, error_types=error_types, has_error=has_error)
    grammar10, spelling10, _ = _compute_summary(session)

    replies: List[Dict[str, Any]] = []

    # ✅ Return USER bubble with highlights (frontend will show red spans)
    replies.append(
        {
            "from_ai": False,
            "kind": "user",
            "text": user_text,
            "audio_base64": "",
            "highlights": highlights,
            "meta": {"has_error": has_error, "error_types": error_types},
        }
    )

    # -------------------
    # Retry flow (1 retry)
    # -------------------
    if session.get("awaiting_retry") is True:
        # user is retrying now
        if has_error:
            # still wrong after retry => correct now
            correction_text = "Let’s fix it 😊\n"
            if corrected:
                correction_text += f"✅ Correct: {corrected}\n"
            if explanation:
                correction_text += f"💡 Why: {explanation}\n"
            if natural:
                correction_text += f"\n🗣️ More natural: {natural}"

            replies.append(
                {
                    "from_ai": True,
                    "kind": "correction",
                    "text": correction_text.strip(),
                    "audio_base64": "",
                    "highlights": [],
                    "meta": {},
                }
            )

        # reset retry state either way
        session["awaiting_retry"] = False
        session["retry_left"] = 1

    else:
        # normal message (not retrying yet)
        if has_error and int(session.get("retry_left", 1)) > 0:
            session["retry_left"] = int(session.get("retry_left", 1)) - 1
            session["awaiting_retry"] = True

            replies.append(
                {
                    "from_ai": True,
                    "kind": "alert",
                    "text": "Tiny mistake 👀 Try again once? (1 retry)",
                    "audio_base64": "",
                    "highlights": [],
                    "meta": {"retry_left": session["retry_left"]},
                }
            )
            return {"session_id": payload.session_id, "replies": replies}

        # If no blocking error, show native-style tip
        if (not has_error) and natural:
            replies.append(
                {
                    "from_ai": True,
                    "kind": "tip",
                    "text": f"✅ More natural (native-style):\n{natural}",
                    "audio_base64": "",
                    "highlights": [],
                    "meta": {},
                }
            )

        # If error and no retry left => correct then continue
        if has_error and int(session.get("retry_left", 1)) <= 0:
            correction_text = "Quick fix 😊\n"
            if corrected:
                correction_text += f"✅ Correct: {corrected}\n"
            if explanation:
                correction_text += f"💡 Why: {explanation}\n"
            if natural:
                correction_text += f"\n🗣️ More natural: {natural}"

            replies.append(
                {
                    "from_ai": True,
                    "kind": "correction",
                    "text": correction_text.strip(),
                    "audio_base64": "",
                    "highlights": [],
                    "meta": {},
                }
            )

    # -------------------
    # Generate engaging AI reply using full history
    # -------------------
    try:
        ai_line = call_llm_text(session["messages"])
    except Exception:
        ai_line = "Nice! 😊 Tell me a bit more."

    ai_line = (ai_line or "").strip()

    # Track if AI asked the closing question
    session["awaiting_close"] = _asked_anything_else(ai_line)

    if ai_line:
        session["messages"].append({"role": "assistant", "content": ai_line})
        replies.append(
            {
                "from_ai": True,
                "kind": "chat",
                "text": ai_line,
                "audio_base64": _make_audio(ai_line),
                "highlights": [],
                "meta": {"awaiting_close": session["awaiting_close"]},
            }
        )

    return {"session_id": payload.session_id, "replies": replies}