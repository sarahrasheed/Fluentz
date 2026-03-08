#app/games/listen_select/generator.py
import json
import os
import re
import uuid
from pathlib import Path
from typing import Dict, List, Tuple
import asyncio
from fastapi import HTTPException
from app.core.openai_client import get_openai_client, get_chat_model, get_tts_model, get_public_base_url

ALLOWED_LEVELS = {"A1", "A2", "B1", "B2", "C1", "C2"}
ALLOWED_LANGS = {"en", "ar", "es"}  # English, Arabic, Spanish

PUNCT_RE = re.compile(r"\s+")

def _norm(s: str) -> str:
    return PUNCT_RE.sub(" ", s).strip().lower()

def _validate_payload(correct: str, distractors: List[str]) -> None:
    if not correct or not isinstance(correct, str):
        raise ValueError("Missing/invalid correct sentence")
    if not distractors or len(distractors) != 3:
        raise ValueError("distractors must be length 3")

    all_sents = [correct] + distractors
    if any(not isinstance(x, str) or not x.strip() for x in all_sents):
        raise ValueError("All sentences must be non-empty strings")

    # Ensure uniqueness (normalized)
    norms = [_norm(x) for x in all_sents]
    if len(set(norms)) != 4:
        raise ValueError("Sentences are not unique")

    # Basic sanity length
    if len(correct) < 5:
        raise ValueError("Correct sentence too short")

def _lang_name(code: str) -> str:
    return {"en": "English", "ar": "Modern Standard Arabic", "es": "Spanish"}[code]

def _tts_voice_for_lang(code: str) -> str:
    # OpenAI voices are not language-locked, but pick one stable voice
    # (Keeps consistent feel across languages; MSA will still sound fine)
    # You can change later if you prefer.
    return "alloy"

def _prompt_for(level: str, language_code: str) -> str:
    # One final prompt suitable for thesis / defense
    lang_full = _lang_name(language_code)
    extra_ar = " (Fusha). Avoid dialect." if language_code == "ar" else ""

    return f"""
You are a language-learning content generator.

Generate ONE listening multiple-choice question.

Constraints:
- Language: {lang_full}{extra_ar} (language_code: {language_code})
- CEFR level: {level}
- Skill focus: Grammar + natural everyday sentence.
- Output exactly:
  - ONE correct sentence (grammatically correct)
  - THREE incorrect sentences (realistic learner mistakes only: tense, agreement, auxiliaries, prepositions)
- All 4 sentences must be DIFFERENT (not punctuation-only changes).
- Keep vocabulary and structure appropriate for CEFR {level}.
- Avoid proper nouns, slang, or culturally sensitive content.

Return ONLY valid JSON in this schema:
{{
  "correct": "...",
  "distractors": ["...", "...", "..."],
  "topic": "short topic label"
}}
""".strip()

async def generate_listen_select_item(language_code: str, level: str) -> Dict:
    if language_code not in ALLOWED_LANGS:
        raise HTTPException(status_code=400, detail="Unsupported language_code (en/ar/es)")
    if level not in ALLOWED_LEVELS:
        raise HTTPException(status_code=400, detail="Unsupported level (A1/A2/B1/B2/C1/C2)")

    client = get_openai_client()
    model = get_chat_model()

    prompt = _prompt_for(level, language_code)

    last_error = None
    # ✅ retry عدة مرات لحد ما نطلع 4 جمل unique وصحيحة
    for attempt in range(1, 9):  # 8 tries
        try:
            try:
                resp = await client.chat.completions.create(
                    model=model,
                    temperature=0.8,
                    messages=[
                        {"role": "system", "content": "Return JSON only. No extra text."},
                        {"role": "user", "content": prompt},
                    ],
                    response_format={"type": "json_object"},
                )
                content = resp.choices[0].message.content
            except Exception:
                resp = await client.chat.completions.create(
                    model=model,
                    temperature=0.8,
                    messages=[
                        {"role": "system", "content": "Return JSON only. No extra text."},
                        {"role": "user", "content": prompt},
                    ],
                )
                content = resp.choices[0].message.content

            data = json.loads(content)

            correct = (data.get("correct") or "").strip()
            distractors = data.get("distractors") or []
            if isinstance(distrors := distractors, tuple):
                distractors = list(distrors)

            _validate_payload(correct, distractors)

            # Build options + shuffle
            options = [{"text": correct}] + [{"text": x.strip()} for x in distractors]
            import random
            random.shuffle(options)
            correct_index = next(i for i, o in enumerate(options) if _norm(o["text"]) == _norm(correct))

            question_id = f"LS_{language_code}_{level}_{uuid.uuid4().hex[:8]}"

            audio_url = await synthesize_and_store_audio(
                text=correct,
                language_code=language_code,
                question_id=question_id,
            )

            return {
                "question_id": question_id,
                "game_type": "listen_select",
                "language_code": language_code,
                "cefr_level": level,
                "prompt": "Listen and choose the correct sentence:",
                "audio_url": audio_url,
                "options": options,
                "correct_index": correct_index,
                "skill": "Grammar",
                "source": "gpt_tts_v1",
                "topic": (data.get("topic") or "").strip(),
                "correct_text": correct,
                "correct_norm": _norm(correct),
            }

        except Exception as e:
            last_error = e
            # ✅ backoff صغير قبل retry
            await asyncio.sleep(0.25 * attempt)

    raise HTTPException(status_code=500, detail=f"Failed to generate a valid unique item after retries: {last_error}")

async def synthesize_and_store_audio(text: str, language_code: str, question_id: str) -> str:
    client = get_openai_client()
    tts_model = get_tts_model()
    base_url = get_public_base_url()
    voice = _tts_voice_for_lang(language_code)

    base_dir = Path(__file__).resolve().parents[2]  # app/
    static_dir = base_dir / "static" / "audio" / language_code
    print(static_dir)
    static_dir.mkdir(parents=True, exist_ok=True)

    filename = f"{question_id}.mp3"
    path = static_dir / filename

    try:
        # ✅ SDK-compatible: use response_format (not format)
        # Prefer streaming if available (most stable across versions)
        if hasattr(client.audio.speech, "with_streaming_response"):
            async with client.audio.speech.with_streaming_response.create(
                model=tts_model,
                voice=voice,
                input=text,
                response_format="mp3",
            ) as resp:
                # some versions: resp.stream_to_file is async
                if hasattr(resp, "stream_to_file"):
                    maybe = resp.stream_to_file(path)
                    if hasattr(maybe, "__await__"):
                        await maybe
                else:
                    audio_bytes = await resp.read()
                    path.write_bytes(audio_bytes)
        else:
            resp = await client.audio.speech.create(
                model=tts_model,
                voice=voice,
                input=text,
                response_format="mp3",
            )

            audio_bytes = None
            if hasattr(resp, "read"):
                audio_bytes = await resp.read()
            elif hasattr(resp, "content"):
                audio_bytes = resp.content
            elif hasattr(resp, "bytes"):
                audio_bytes = resp.bytes()

            if not audio_bytes:
                raise RuntimeError("TTS response did not contain audio bytes")

            path.write_bytes(audio_bytes)

    except Exception as e:
        raise HTTPException(status_code=500, detail=f"TTS generation failed: {e}")

    return f"{base_url}/static/audio/{language_code}/{filename}"