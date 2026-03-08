# app/core/openai_client.py
import os
from dotenv import load_dotenv
from openai import AsyncOpenAI

load_dotenv()  # loads .env from current working directory

def get_openai_client() -> AsyncOpenAI:
    api_key = os.getenv("OPENAI_API_KEY")
    if not api_key:
        raise RuntimeError("Missing OPENAI_API_KEY in environment (.env)")
    return AsyncOpenAI(api_key=api_key)

def get_chat_model() -> str:
    return os.getenv("OPENAI_CHAT_MODEL", "gpt-4o-mini")

def get_tts_model() -> str:
    return os.getenv("OPENAI_TTS_MODEL", "tts-1")

def get_public_base_url() -> str:
    return os.getenv("PUBLIC_BASE_URL", "http://127.0.0.1:8000").rstrip("/")

def ls_allow_runtime_generation() -> bool:
    # "true/1/yes" => True otherwise False
    return os.getenv("LS_ALLOW_RUNTIME_GENERATION", "false").strip().lower() in {"true", "1", "yes"}