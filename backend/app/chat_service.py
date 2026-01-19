from datetime import datetime
from .mongo import db
from .json_fix import fix_json
from openai import OpenAI
import os
import json
import re

LANG_MAP = {
    "en": "English",
    "ar": "Arabic",
    "fr": "French",
    "es": "Spanish",
    "de": "German"
}

client = OpenAI(api_key="REMOVED_OPENAI_KEY")
messages_collection = db["chat"]

async def detect_language(text: str) -> str:
    prompt = f"""
Detect the language of the following text.
Return ONLY the ISO language code.

TEXT:
{text}
"""
    res = client.responses.create(
        model="gpt-4.1-mini",
        input=prompt
    )
    return res.output[0].content[0].text.strip().lower()

async def analyze_text(text: str, target_language="English"):
    prompt = f"""
You are a {target_language} grammar checker.

Rules:
- Do NOT translate
- Keep original script
- Return ONLY JSON in this exact schema:

{{
  "corrected": "",
  "errors": [
    {{
      "word": "",
      "replacement": "",
      "type": "grammar|spelling|punctuation|word_choice",
      "message": ""
    }}
  ]
}}

TEXT:
{text}
"""
    res = client.responses.create(
        model="gpt-4.1-mini",
        input=prompt
    )

    raw = res.output[0].content[0].text
    match = re.search(r"\{[\s\S]*\}", raw)

    categorized = {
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

    for e in errors:
        t = (e.get("type") or "").strip()
        if t not in categorized:
            t = "grammar"
        categorized[t].append({
            "word": e.get("word", ""),
            "replacement": e.get("replacement", ""),
            "type": t,
            "message": e.get("message", ""),
        })

    return {
        "corrected": data.get("corrected", text),
        **categorized,
        "status": "correct" if len(errors) == 0 else "faulty"
    }



async def review_explanation(explanation: str, target_language="English"):
    """AI review for receiver explanation.

    Returns JSON:
      {"approved": bool, "score": 0-100, "issues": [..], "feedback": "..."}
    """
    prompt = f"""
You are an AI reviewer for language-learning explanations in {target_language}.

Return ONLY JSON in this exact schema:
{{
  \"approved\": true,
  \"score\": 0,
  \"issues\": [],
  \"feedback\": \"\"
}}

Rules:
- Do not include the full corrected sentence as the explanation.
- Explain the rule briefly (1-3 sentences).
- Be respectful and safe.
- If the explanation is too short, vague, or incorrect, set approved=false and explain why.

TEXT:
{explanation}
"""

    res = client.responses.create(
        model="gpt-4.1-mini",
        input=prompt
    )

    raw = res.output[0].content[0].text
    match = re.search(r"\{[\s\S]*\}", raw)
    if not match:
        return {"approved": True, "score": 70, "issues": [], "feedback": "Looks ok."}

    try:
        data = json.loads(match.group(0))
    except Exception:
        return {"approved": True, "score": 70, "issues": [], "feedback": "Looks ok."}

    # Normalize fields
    approved = bool(data.get("approved", True))
    score = data.get("score", 0)
    try:
        score = int(score)
    except Exception:
        score = 0
    score = max(0, min(100, score))

    issues = data.get("issues", []) or []
    if not isinstance(issues, list):
        issues = [str(issues)]

    feedback = (data.get("feedback", "") or "").strip()

    return {
        "approved": approved,
        "score": score,
        "issues": [str(x) for x in issues],
        "feedback": feedback,
    }

async def precheck_message(payload: dict):
    text = payload["text"]
    lang = await detect_language(text)
    lang_name = LANG_MAP.get(lang, "English")
    analysis = await analyze_text(text, lang_name)

    total_errors = (
        len(analysis["grammar"]) +
        len(analysis["spelling"]) +
        len(analysis["punctuation"]) +
        len(analysis["word_choice"])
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
        "status": "clean" if total_errors == 0 else "has_errors",
    }

async def save_message(payload: dict):
    """
    payload must include:
      sender_id, receiver_id, text

    optional metadata supported:
      message_type, retry_of, retry_by, explanation, peer_hints_left, peer_hints, etc.
    """
    text = payload["text"]
    pre = await precheck_message(payload)

    # ✅ keep optional metadata safely
    allowed_optional_fields = [
        "message_type",
        "retry_of",
        "retry_by",
        "explanation",
        "peer_hints_left",
        "peer_hints",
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
            "grammar" if len(pre["errors"]["grammar"]) else
            "spelling" if len(pre["errors"]["spelling"]) else
            "punctuation" if len(pre["errors"]["punctuation"]) else
            "word_choice" if len(pre["errors"]["word_choice"]) else
            "none"
        ),

        # defaults
        "sender_hints_left": payload.get("sender_hints_left", 2),
        "peer_hints_left": payload.get("peer_hints_left", 2),
        "learning_state": payload.get("learning_state", "locked"),
        "created_at": datetime.utcnow().isoformat(),

        **extra,
    }

    res = await messages_collection.insert_one(message)
    message["_id"] = res.inserted_id
    return fix_json(message)

