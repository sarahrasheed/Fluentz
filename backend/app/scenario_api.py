from fastapi import APIRouter, HTTPException
from pydantic import BaseModel
from typing import List, Dict, Any
import uuid
from .tts_api import tts_mp3_base64

from .scenario_llm import call_llm  # we will create this file in Step 2
import os

router = APIRouter(prefix="/scenario", tags=["Scenario"])

# MVP in-memory sessions (later we can move to DB/Redis)
SESSIONS: Dict[str, Dict[str, Any]] = {}


class ScenarioStartIn(BaseModel):
    user_id: int
    scenario_id: str
    title: str
    setting: str
    description: str
    user_role: str
    ai_role: str
    keywords: List[str] = []


class ScenarioStartOut(BaseModel):
    session_id: str
    reply: str
    audio_base64: str = ""


def _system_prompt(p: ScenarioStartIn) -> str:
    kw = ", ".join(p.keywords[:12]) if p.keywords else ""
    return (
        "You are Fluentz ScenarioBot, an educational role-play assistant for language learning.\n"
        f"Scenario Title: {p.title}\n"
        f"Setting: {p.setting}\n"
        f"Scenario: {p.description}\n"
        f"User role: {p.user_role}\n"
        f"Your role (AI): {p.ai_role}\n\n"
        "Rules:\n"
        f"- Always stay in character as {p.ai_role}.\n"
        "- Start with a friendly welcome.\n"
        "- Keep replies short and natural (1–3 sentences).\n"
        "- Ask simple follow-up questions to continue the roleplay.\n"
        "- Be encouraging.\n"
        "- If the user makes a language mistake: correct gently (briefly) then continue.\n"
        f"{'Keywords to use when possible: ' + kw if kw else ''}\n"
    )


@router.post("/start", response_model=ScenarioStartOut)
def start_scenario(payload: ScenarioStartIn):
    session_id = str(uuid.uuid4())

    messages = [
        {"role": "system", "content": _system_prompt(payload)},
        {
            "role": "user",
            "content": (
                f"Start now. Greet the user warmly as the {payload.ai_role}. "
                f"Encourage them to practice. Ask the first question to begin."
            ),
        },
    ]

    try:
        reply = call_llm(messages)
        audio_b64 = tts_mp3_base64(reply, voice=os.getenv("OPENAI_TTS_VOICE", "alloy"))
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"LLM error: {e}")

    SESSIONS[session_id] = {"messages": messages + [{"role": "assistant", "content": reply}]}

    return {"session_id": session_id, "reply": reply, "audio_base64": audio_b64}

class ScenarioMessageIn(BaseModel):
    session_id: str
    message: str


class ScenarioMessageOut(BaseModel):
    reply: str
    audio_base64: str = ""


@router.post("/message", response_model=ScenarioMessageOut)
def send_message(payload: ScenarioMessageIn):
    session = SESSIONS.get(payload.session_id)
    if not session:
        raise HTTPException(status_code=404, detail="Scenario session not found")

    messages = session["messages"]

    # Add user message
    messages.append({"role": "user", "content": payload.message})
    

    try:
        reply = call_llm(messages)
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"LLM error: {e}")

    # Save AI reply
    messages.append({"role": "assistant", "content": reply})

    audio_b64 = tts_mp3_base64(reply, voice=os.getenv("OPENAI_TTS_VOICE", "alloy"))
    return {"reply": reply, "audio_base64": audio_b64}