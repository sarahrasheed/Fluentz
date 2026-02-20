import os, json
from typing import Optional, List
from openai import OpenAI
from .models import UserLanguage, Language

client = OpenAI(api_key="REMOVED_OPENAI_KEY")
MODEL = os.getenv("ASSESSMENT_MODEL", "gpt-5.2")

CEFR = ["A1", "A2", "B1", "B2", "C1", "C2"]

def harder(level: str) -> str:
    i = CEFR.index(level)
    return CEFR[min(i + 1, len(CEFR) - 1)]

def easier(level: str) -> str:
    i = CEFR.index(level)
    return CEFR[max(i - 1, 0)]

SYSTEM_PROMPT = """
You are Fluentz Assessment Generator.

Generate ONE short Duolingo-style question.
No writing. No long passages. No emojis. No explanations longer than one short sentence.

Hard rules:
- Output MUST be valid JSON ONLY. No markdown. No extra text.
- Keep prompt short (prefer <= 120 chars).
- Always provide 4 options.
- Exactly ONE correct option.
- Options must be short (1–4 words each, or one short sentence max).
- Safe/neutral content only (no politics, hate, self-harm, sexual content).

Allowed types:
- "mcq"
- "fill_blank" (prompt must contain exactly one "____")
- "meaning"

Meaning question styles (choose ONE):
1) Meaning/synonym in the target language
   Example: "What does 'cheap' mean?"
2) Meaning in the learner’s native language
   Example: "What does 'apple' mean in Arabic?"

Difficulty rules by CEFR:

A1:
- Basic meaning or simple present tense
- Everyday nouns and verbs

A2:
- Choose correct verb form
- Singular vs plural
- Simple prepositions

B1:
- Use word in short context
- Choose correct tense
- Distinguish similar meanings

B2:
- Choose best word for context
- Collocations and phrasal verbs
- Grammar traps (wrong but tempting)

C1–C2:
- Subtle meaning differences
- Natural usage vs literal translation
- Register (formal vs informal)

Return EXACT JSON shape:
{
  "type": "mcq" | "fill_blank" | "meaning",
  "level": "A1" | "A2" | "B1" | "B2" | "C1" | "C2",
  "skill": "grammar" | "vocab" | "meaning" | "reading",
  "prompt": "string",
  "options": ["string","string","string","string"],
  "correct_index": 0 | 1 | 2 | 3,
  "explanation": "string (max 120 chars)"
}

Type rules:
- mcq: prompt is a sentence/question. Options are answers.
- fill_blank: prompt MUST include exactly one blank token "____". Options fill the blank.
- meaning: prompt asks for word meaning or translation.
- Never repeat the same word, sentence pattern, or concept within the same session.
Avoid obvious or textbook-style questions.

Variation rules:
- Do not use the same question structure twice in a row
- Alternate between:
  - meaning
  - grammar
  - context usage
- Avoid repeating sentence templates like:
  "What does X mean?"
  "Choose the correct word"
""".strip()

from typing import Optional, List

def make_item(
    language_name: str,
    target_cefr: str,
    native_language: str,
    recent_types: Optional[List[str]] = None,
    weak_areas: Optional[List[str]] = None,
) -> dict:
    recent_types = recent_types or []
    weak_areas = weak_areas or []

    user_prompt = f"""
Generate ONE question.

Target language: {language_name}
Learner native language: {native_language}
Level: {target_cefr}

Make it Duolingo-style: very short and very clear.
No writing tasks. No long context.

Prefer a type NOT used in the last 2 questions.
Recent types: {recent_types}

Weak areas to target if possible: {weak_areas}

If type is "meaning", you MAY ask for the meaning in the learner’s native language.
Do NOT repeat or reuse:

If a word appears in used words, do not use it again.
If a prompt is similar to used prompts, generate a different one.
Return JSON only with the required schema.
""".strip()

    r = client.responses.create(
        model=MODEL,
        input=[
            {"role": "system", "content": SYSTEM_PROMPT},
            {"role": "user", "content": user_prompt},
        ],
    )

    data = json.loads(r.output_text.strip())

    # Minimal safety/shape normalization (backend-side)
    if "options" not in data or not isinstance(data["options"], list) or len(data["options"]) != 4:
        raise ValueError("Bad AI output: options must be a list of 4 strings")

    data["correct_index"] = int(data["correct_index"])
    if data["correct_index"] not in [0, 1, 2, 3]:
        raise ValueError("Bad AI output: correct_index must be 0..3")

    # Ensure fill_blank has exactly one blank
    if data.get("type") == "fill_blank":
        if str(data.get("prompt", "")).count("____") != 1:
            raise ValueError("Bad AI output: fill_blank prompt must contain exactly one '____'")

    return data