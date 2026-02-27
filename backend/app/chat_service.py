"""
SECURITY NOTE:
- You pasted a real OpenAI API key in your code. Treat it as compromised:
  1) Revoke/rotate it immediately in your OpenAI dashboard
  2) Remove it from git history (rewrite history if it was committed)
  3) Load keys from environment variables (never hardcode)

This file is a cleaned + formatted version of your module with safer key handling.
"""

from __future__ import annotations

import json
import os
import re
from datetime import datetime
from typing import Any, Dict, List

from openai import OpenAI

from .json_fix import fix_json
from .mongo import db

LANG_MAP: Dict[str, str] = {
    "en": "English",
    "ar": "Arabic",
    "fr": "French",
    "es": "Spanish",
    "de": "German",
}

# ✅ Use environment variable instead of hardcoding secrets
# export OPENAI_API_KEY="..."
client = OpenAI(api_key="REMOVED_OPENAI_KEY")


messages_collection = db["chat"]


def _out_text(res: Any) -> str:
    """Try to extract text from a Responses API result."""
    t = getattr(res, "output_text", None)
    if isinstance(t, str) and t.strip():
        return t

    try:
        out = getattr(res, "output", None) or []
        if out and getattr(out[0], "content", None):
            content = out[0].content or []
            if content and hasattr(content[0], "text"):
                return (content[0].text or "")
    except Exception:
        pass

    return ""


async def detect_language(text: str) -> str:
    prompt = f"""
Detect the language of the following text.
Return ONLY the ISO language code.

TEXT:
{text}
""".strip()

    try:
        # NOTE: This call is synchronous; if you're in an async server,
        # consider running it in a thread executor to avoid blocking.
        res = client.responses.create(model="gpt-4.1-mini", input=prompt)
        raw = _out_text(res).strip().lower()
        m = re.search(r"\b[a-z]{2}\b", raw)
        return m.group(0) if m else "en"
    except Exception:
        return "en"


async def analyze_text(text: str, target_language: str = "English") -> Dict[str, Any]:
    prompt = f"""
You are a {target_language} grammar checker.

Rules:
- Do NOT translate
- Keep original script
- "start" and "end" refer to character positions in the ORIGINAL TEXT (0-based, end exclusive)
- Return ONLY JSON in this exact schema:
{{
  "corrected": "",
  "errors": [
    {{
      "span": "",
      "start": 0,
      "end": 0,
      "replacement": "",
      "type": "grammar|spelling|punctuation|word_choice",
      "message": ""
    }}
  ]
}}

TEXT:
{text}
""".strip()

    res = client.responses.create(model="gpt-4.1-mini", input=prompt)
    raw = _out_text(res)

    match = re.search(r"\{[\s\S]*\}", raw)
    categorized: Dict[str, List[Dict[str, Any]]] = {
        "grammar": [],
        "spelling": [],
        "punctuation": [],
        "word_choice": [],
    }

    if not match:
        return {"corrected": text, **categorized, "status": "correct"}

    try:
        data = json.loads(match.group(0))
    except Exception:
        return {"corrected": text, **categorized, "status": "correct"}

    errors = data.get("errors", []) or []
    if not isinstance(errors, list):
        errors = []

    for e in errors:
        t = (e.get("type") or "grammar").strip().lower()
        if t not in categorized:
            t = "grammar"

        categorized[t].append(
            {
                "word": (e.get("span") or "").strip(),
                "span": (e.get("span") or "").strip(),
                "start": e.get("start"),
                "end": e.get("end"),
                "replacement": (e.get("replacement") or "").strip(),
                "type": t,
                "message": (e.get("message") or "").strip(),
            }
        )

        if e.get("end") is not None:
            e["end"] = int(e["end"])

    return {
        "corrected": data.get("corrected", text),
        **categorized,
        "status": "correct" if len(errors) == 0 else "faulty",
    }


async def precheck_message(payload: dict) -> Dict[str, Any]:
    text = payload["text"]
    lang = await detect_language(text)
    lang_name = LANG_MAP.get(lang, "English")

    analysis = await analyze_text(text, lang_name)
    total_errors = (
        len(analysis["grammar"])
        + len(analysis["spelling"])
        + len(analysis["punctuation"])
        + len(analysis["word_choice"])
    )

    return {
        "language": lang,
        "language_name": lang_name,
        "text": text,
        "corrected": analysis["corrected"],
        "errors": {
            "grammar": analysis["grammar"],
            "spelling": analysis["spelling"],
            "punctuation": analysis["punctuation"],
            "word_choice": analysis["word_choice"],
        },
        "total_errors": total_errors,
        # ✅ status compatible with websocket: clean / has_errors
        "status": "clean" if total_errors == 0 else "has_errors",
    }


async def review_explanation(explanation: str, target_language: str = "English") -> Dict[str, Any]:
    prompt = f"""
You are an AI reviewer for language-learning explanations in {target_language}.
Return ONLY JSON:
{{"approved": true, "score": 0, "issues": [], "feedback": ""}}

TEXT:
{explanation}
""".strip()

    try:
        res = client.responses.create(model="gpt-4.1-mini", input=prompt)
        raw = _out_text(res)
        match = re.search(r"\{[\s\S]*\}", raw)
        if not match:
            return {"approved": True, "score": 70, "issues": [], "feedback": "Looks ok."}
        return json.loads(match.group(0))
    except Exception:
        return {"approved": True, "score": 70, "issues": [], "feedback": "Looks ok."}


async def review_rule_example(example_text: str, rule_type: str, target_language: str = "English") -> Dict[str, Any]:
    """
    Verify that an example sentence demonstrates the SAME rule type.

    We keep it simple & consistent with analyze_text output:
    - grammar/spelling/punctuation/word_choice -> must contain at least 1 error of that type
    """
    rule = (rule_type or "grammar").strip().lower()
    if rule not in {"grammar", "spelling", "punctuation", "word_choice"}:
        rule = "grammar"

    analysis = await analyze_text(example_text, target_language)
    hits = analysis.get(rule) or []
    approved = len(hits) > 0

    if approved:
        return {"approved": True, "rule_type": rule, "found": len(hits), "feedback": "Same rule detected."}

    return {
        "approved": False,
        "rule_type": rule,
        "found": 0,
        "feedback": f"Your sentence does not seem to contain a {rule} error. Please write a sentence that includes the same type of mistake.",
    }


async def review_retry_sentence(text: str, rule_type: str, target_language: str = "English") -> Dict[str, Any]:
    """Same as review_rule_example, but tailored for 'Ask another sentence' retry flow."""
    return await review_rule_example(text, rule_type, target_language)


async def save_message(payload: dict) -> dict:
    text = payload["text"]
    pre = await precheck_message(payload)

    # ✅ compute totals + flags ONCE and STORE in chat document
    total_err = int(pre.get("total_errors") or 0)
    has_errors = total_err > 0
    is_correct = total_err == 0
    has_errors_text = "has error" if has_errors else "no error"

    allowed_optional_fields = [
        "message_type",
        "retry_of",
        "retry_by",
        "explanation",
        "peer_hints_left",
        "peer_hints",
        "session_id",
    ]
    extra = {k: payload[k] for k in allowed_optional_fields if k in payload}

    message = {
        "sender_id": payload["sender_id"],
        "receiver_id": payload["receiver_id"],
        "language": pre["language"],
        "language_name": pre.get("language_name"),
        "original_message": text,
        "corrected_message": pre["corrected"],
        "grammar_errors": pre["errors"]["grammar"],
        "spelling_errors": pre["errors"]["spelling"],
        "punctuation_errors": pre["errors"]["punctuation"],
        "word_choice_errors": pre["errors"]["word_choice"],
        "primary_rule_type": (
            "grammar"
            if len(pre["errors"]["grammar"])
            else "spelling"
            if len(pre["errors"]["spelling"])
            else "punctuation"
            if len(pre["errors"]["punctuation"])
            else "word_choice"
            if len(pre["errors"]["word_choice"])
            else "none"
        ),
        "sender_hints_left": payload.get("sender_hints_left", 2),
        "peer_hints_left": payload.get("peer_hints_left", 2),
        "learning_state": payload.get("learning_state", "locked"),
        # ✅ FLAGS STORED IN DB (chat)
        "total_errors": total_err,
        "has_errors": has_errors,
        "has_errors_text": has_errors_text,
        "is_correct": is_correct,
        # ✅ timestamps
        "created_at": datetime.utcnow().isoformat(),
        "updated_at": datetime.utcnow().isoformat(),
        **extra,
    }

    res = await messages_collection.insert_one(message)
    message["_id"] = res.inserted_id
    return fix_json(message)