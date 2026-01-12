from datetime import datetime
from .mongo import db
from .json_fix import fix_json
from openai import OpenAI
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

# -----------------------------------------------------------
# DETECT LANGUAGE — RETURNS LANGUAGE NAME
# -----------------------------------------------------------
async def detect_language(text: str) -> str:
    prompt = f"""
Detect the language of the following text.
Return ONLY the ISO language code.
Examples:
English -> en
Arabic -> ar
French -> fr
Spanish -> es
German -> de

TEXT:
{text}
"""
    response = client.responses.create(
        model="gpt-4.1-mini",
        input=prompt
    )
    raw = response.output[0].content[0].text.strip().lower()
    return raw.split()[0]


# -----------------------------------------------------------
# SAVE MESSAGE — STORE CORRECTED + ORIGINAL + CATEGORIZED ERRORS
# -----------------------------------------------------------
async def save_message(payload):
    original_text = payload.get("text", "")

    lang_code = await detect_language(original_text)
    language_name = LANG_MAP.get(lang_code, "English")

    correction = await correct_message(original_text, language_name)

    message = {
        **payload,

        # Original & corrected versions
        "original_message": original_text,
        "corrected_message": correction["corrected"],

        # Categorized errors stored separately
        "grammar_errors": correction["grammar"],
        "spelling_errors": correction["spelling"],
        "punctuation_errors": correction["punctuation"],
        "word_choice_errors": correction["word_choice"],

        # Status (correct or faulty)
        "status": correction["status"],

        "created_at": datetime.utcnow().isoformat(),
        "is_delivered": False,
        "is_read": False
    }

    result = await messages_collection.insert_one(message)
    message["_id"] = result.inserted_id
    return fix_json(message)


# -----------------------------------------------------------
# CORRECT MESSAGE — RETURNS CATEGORIZED ERRORS (WITH TARGET LANGUAGE)
# -----------------------------------------------------------
async def correct_message(text: str, target_language: str = "English"):
    prompt = f"""
    You are an advanced {target_language} grammar checker.

    IMPORTANT RULES:
    - The user's text is written in {target_language}.
    - You MUST NOT translate it.
    - You MUST NOT change the language.
    - You MUST keep the original script (Arabic stays Arabic, French stays French).
    - Only fix mistakes in the same language.

    TASK:
    - Correct the user's text.
    - Detect each error.
    - Classify errors into:
      grammar
      spelling
      punctuation
      word_choice

    Return ONLY valid JSON:
    {{
      "corrected": "",
      "errors": [
        {{
          "word": "",
          "replacement": "",
          "type": "",
          "message": ""
        }}
      ]
    }}

    USER TEXT:
    {text}
    """

    response = client.responses.create(
        model="gpt-4.1-mini",
        input=prompt
    )

    raw = response.output[0].content[0].text.strip()

    # Extract JSON from model output
    json_match = re.search(r"\{[\s\S]*\}", raw)

    if not json_match:
        return {
            "original": text,
            "corrected": text,
            "grammar": [],
            "spelling": [],
            "punctuation": [],
            "word_choice": [],
            "status": "correct"
        }

    clean_json = json_match.group(0)

    try:
        data = json.loads(clean_json)
    except:
        return {
            "original": text,
            "corrected": text,
            "grammar": [],
            "spelling": [],
            "punctuation": [],
            "word_choice": [],
            "status": "correct"
        }

    corrected_text = data.get("corrected", text)
    errors = data.get("errors", [])

    # Categorize errors
    grammar = []
    spelling = []
    punctuation = []
    word_choice = []

    for e in errors:
        t = e.get("type")
        if t == "grammar":
            grammar.append(e)
        elif t == "spelling":
            spelling.append(e)
        elif t == "punctuation":
            punctuation.append(e)
        elif t == "word_choice":
            word_choice.append(e)

    status = "correct" if not errors else "faulty"

    return {
        "original": text,
        "corrected": corrected_text,
        "grammar": grammar,
        "spelling": spelling,
        "punctuation": punctuation,
        "word_choice": word_choice,
        "status": status
    }
