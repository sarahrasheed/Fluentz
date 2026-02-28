from fastapi import APIRouter, HTTPException
from pydantic import BaseModel
from typing import Optional
import base64
import os
from openai import OpenAI

router = APIRouter(prefix="/tts", tags=["TTS"])

client = OpenAI(api_key=os.getenv("OPENAI_API_KEY"))

class TTSPayload(BaseModel):
    text: str
    voice: Optional[str] = "alloy"  # you can change later

@router.post("/speak")
def speak_tts(payload: TTSPayload):
    text = (payload.text or "").strip()
    if not text:
        raise HTTPException(status_code=400, detail="Text is empty")

    try:
        # ✅ Correct way: use streaming response and collect bytes
        # This pattern is shown in openai-python example using with_streaming_response + stream_to_file. :contentReference[oaicite:0]{index=0}
        audio_bytes = b""
        with client.audio.speech.with_streaming_response.create(
            model=os.getenv("OPENAI_TTS_MODEL", "tts-1"),
            voice=payload.voice or "alloy",
            input=text,
            response_format="mp3",
        ) as response:
            for chunk in response.iter_bytes():
                audio_bytes += chunk

        b64 = base64.b64encode(audio_bytes).decode("utf-8")
        return {"audio_base64": b64}

    except Exception as e:
        raise HTTPException(status_code=500, detail=f"TTS error: {e}")

def tts_mp3_base64(text: str, voice: str = "alloy") -> str:
    text = (text or "").strip()
    if not text:
        return ""

    audio_bytes = b""
    with client.audio.speech.with_streaming_response.create(
        model=os.getenv("OPENAI_TTS_MODEL", "tts-1"),
        voice=voice,
        input=text,
        response_format="mp3",
    ) as response:
        for chunk in response.iter_bytes():
            audio_bytes += chunk

    return base64.b64encode(audio_bytes).decode("utf-8")