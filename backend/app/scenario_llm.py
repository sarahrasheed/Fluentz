import os
import json
from typing import Any, Dict, List

from dotenv import load_dotenv
from openai import OpenAI

load_dotenv()

client = OpenAI(api_key=os.getenv("OPENAI_API_KEY"))
DEFAULT_MODEL = os.getenv("OPENAI_CHAT_MODEL", "gpt-4o-mini")


def call_llm_text(messages: List[Dict[str, str]], model: str = DEFAULT_MODEL) -> str:
    """
    Normal chat response (plain text).
    """
    resp = client.chat.completions.create(
        model=model,
        messages=messages,
        temperature=0.75,
    )
    return (resp.choices[0].message.content or "").strip()


def call_llm_json(messages: List[Dict[str, str]], model: str = DEFAULT_MODEL) -> Dict[str, Any]:
    """
    JSON-only response.
    """
    resp = client.chat.completions.create(
        model=model,
        messages=messages,
        temperature=0.2,
        response_format={"type": "json_object"},
    )
    raw = (resp.choices[0].message.content or "").strip()
    try:
        return json.loads(raw)
    except Exception:
        return {
            "has_error": False,
            "corrected": "",
            "explanation": "",
            "natural_suggestion": "",
            "error_types": [],
            "highlights": [],
        }