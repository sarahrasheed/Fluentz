from sqlalchemy import select, desc
from sqlalchemy.orm import Session

# app/games/build_sentence/service.py
from app.core.databases import GAME_ITEMS, GAME_SESSIONS, GAME_SERVED, USERS
from app.core.text_utils import tokens_to_sentence, normalize, strip_punct_tokens, is_punct
import random
from fastapi import APIRouter, HTTPException, Depends, Query
from pydantic import BaseModel, Field
from typing import Optional

from app.db import get_db
from app.models import UserLanguage, Language, LanguageAssessment

router = APIRouter(prefix="/games/build-sentence", tags=["Build Sentence"])

ASSESSMENT_TO_CEFR = {
    "beginner": "A1",
    "intermediate": "B1",
    "advanced": "C1",
}

ALLOWED_LEVELS = {"A1", "A2", "B1", "B2", "C1", "C2"}  # CEFR

# ✅ Fallback order: إذا ما في أسئلة بالمستوى الحالي، ننزل لمستويات أقل
LEVEL_FALLBACK_ORDER = {
    "C2": ["C2", "C1", "B2", "B1", "A2", "A1"],
    "C1": ["C1", "B2", "B1", "A2", "A1"],
    "B2": ["B2", "B1", "A2", "A1"],
    "B1": ["B1", "A2", "A1"],
    "A2": ["A2", "A1"],
    "A1": ["A1"],
}


class SubmitBody(BaseModel):
    user_id: str
    question_id: str
    selected_tokens: list[str]
    time_spent_sec: int = 0
    attempt_no: int = 1  # 1..3


class GiveUpBody(BaseModel):
    user_id: str
    question_id: str
    time_spent_sec: int = 0
    attempt_no: int = 1
    hints_used: list[str] = Field(default_factory=list)


def calc_points(is_correct: bool, attempt_no: int) -> int:
    if not is_correct:
        return 0
    return {1: 10, 2: 7, 3: 4}.get(attempt_no, 0)


def distractor_count_for_level(level: str) -> int:
    if level == "B1":
        return 1
    if level == "B2":
        return 2
    return 0


def apply_punct_rule(level: str, tokens: list[str]) -> list[str]:
    # A1/A2 punctuation ثابتة => نشيلها من اللعبة
    if level in {"A1", "A2"}:
        return strip_punct_tokens(tokens)
    return tokens


def normalize_lang_code(code: str) -> str:
    # ✅ توحيد اللغة لمنع mismatch مثل EN/en
    return str(code or "").strip().lower()


def get_user_target_sql(db: Session, user_id: str) -> tuple[str, str, str, int]:
    """
    يرجّع:
      language_code, cefr_level, language_name, language_id

    - language_id من user_languages حيث type='target' (الأحدث)
    - اللغة من languages
    - المستوى من آخر language_assessments لنفس user_id + language_id
    """
    if not user_id.isdigit():
        raise HTTPException(status_code=400, detail="user_id must be numeric")
    uid = int(user_id)

    # 1) target language_id من user_languages
    target_row = db.execute(
        select(UserLanguage.language_id)
        .where(UserLanguage.user_id == uid)
        .where(UserLanguage.type == "target")
        .order_by(desc(UserLanguage.created_at))
        .limit(1)
    ).first()

    if not target_row:
        raise HTTPException(status_code=404, detail="Target language not found for user")

    language_id = int(target_row[0])

    # 2) code + name من languages
    lang_row = db.execute(
        select(Language.code, Language.name)
        .where(Language.id == language_id)
        .limit(1)
    ).first()

    if not lang_row:
        raise HTTPException(status_code=404, detail="Language not found")

    language_code, language_name = lang_row

    # 3) آخر assessment level لنفس اللغة
    assess_row = db.execute(
        select(LanguageAssessment.level)
        .where(LanguageAssessment.user_id == uid)
        .where(LanguageAssessment.language_id == language_id)
        .order_by(desc(LanguageAssessment.created_at), desc(LanguageAssessment.id))
        .limit(1)
    ).first()

    if not assess_row:
        raise HTTPException(status_code=404, detail="No assessment found for user's target language")

    assess_level = str(assess_row[0]).lower()
    cefr_level = ASSESSMENT_TO_CEFR.get(assess_level)

    if not cefr_level:
        raise HTTPException(status_code=400, detail=f"Invalid assessment level: {assess_level}")

    if cefr_level not in ALLOWED_LEVELS:
        raise HTTPException(status_code=400, detail=f"Mapped CEFR level not allowed: {cefr_level}")

    return normalize_lang_code(language_code), str(cefr_level), str(language_name), language_id


async def sample_distractors(language_code: str, level: str, exclude: set[str], k: int) -> list[str]:
    if k <= 0:
        return []

    docs = (
        await GAME_ITEMS.find(
            {"game_type": "build_sentence", "language_code": language_code, "cefr_level": level},
            {"tokens": 1, "_id": 0},
        )
        .limit(200)
        .to_list(length=200)
    )

    candidates: list[str] = []
    for d in docs:
        for t in d.get("tokens", []):
            if is_punct(t):
                continue
            if t.lower() in exclude:
                continue
            if len(t) <= 1:
                continue
            candidates.append(t)

    uniq, seen = [], set()
    for c in candidates:
        key = c.lower()
        if key in seen:
            continue
        seen.add(key)
        uniq.append(c)

    random.shuffle(uniq)
    return uniq[:k]


async def expected_attempt_no(user_id: str, question_id: str) -> int:
    # استثني served events (ما إلها attempt_no)
    last = (
        await GAME_SESSIONS.find(
            {"user_id": user_id, "question_id": question_id, "game_type": "build_sentence"},
            {"attempt_no": 1, "_id": 0},
        )
        .sort("_id", -1)
        .limit(1)
        .to_list(length=1)
    )

    if not last:
        return 1

    last_no = int(last[0].get("attempt_no", 1))
    if last_no >= 3:
        return 4
    return last_no + 1


@router.get("/next")
async def next_question(
    user_id: str,
    exclude_ids: Optional[str] = Query(default=None),
    db: Session = Depends(get_db),
):
    language_code, level, _, _ = get_user_target_sql(db, user_id)

    # ✅ IDs ممنوعة داخل الجولة (من الفرونت)
    exclude_set = set()
    if exclude_ids:
        exclude_set = {x.strip() for x in exclude_ids.split(",") if x.strip()}

    # ✅ history: آخر N أسئلة انعرضت
    recent_sessions = (
        await GAME_SERVED.find(
            {
                "user_id": user_id,
                "game_type": "build_sentence",
                "language_code": language_code,
                "cefr_level": level,
            },
            {"question_id": 1, "_id": 0},
        )
        .sort("_id", -1)
        .limit(150)
        .to_list(length=150)
    )

    recent_ids = {s.get("question_id") for s in recent_sessions if s.get("question_id")}
    all_excludes = recent_ids.union(exclude_set)

    # ✅ جرّب مستويات fallback
    levels_to_try = LEVEL_FALLBACK_ORDER.get(level, [level])

    items = []
    picked_level = level

    # 1) حاول مع history excludes
    for lvl in levels_to_try:
        query = {"game_type": "build_sentence", "language_code": language_code, "cefr_level": lvl}
        if all_excludes:
            query["question_id"] = {"$nin": list(all_excludes)}

        items = await GAME_ITEMS.find(query).limit(200).to_list(length=200)
        if items:
            picked_level = lvl
            break

    # 2) fallback ثاني بدون history (بس exclude_ids من الفرونت)
    if not items:
        for lvl in levels_to_try:
            query2 = {"game_type": "build_sentence", "language_code": language_code, "cefr_level": lvl}
            if exclude_set:
                query2["question_id"] = {"$nin": list(exclude_set)}

            items = await GAME_ITEMS.find(query2).limit(200).to_list(length=200)
            if items:
                picked_level = lvl
                break

    if not items:
        raise HTTPException(status_code=404, detail="No questions for your target language/level")

    q = random.choice(items)

    correct_tokens_full = q.get("tokens", [])
    correct_tokens_for_game = apply_punct_rule(picked_level, correct_tokens_full)

    dcount = distractor_count_for_level(picked_level)
    exclude_words = {t.lower() for t in correct_tokens_for_game}
    distractors = await sample_distractors(language_code, picked_level, exclude_words, dcount)

    shuffled = correct_tokens_for_game[:] + distractors[:]
    random.shuffle(shuffled)

    # ✅ log served
    await GAME_SERVED.insert_one(
        {
            "user_id": user_id,
            "question_id": q["question_id"],
            "game_type": "build_sentence",
            "language_code": language_code,
            "cefr_level": picked_level,
            "served_tokens": shuffled,
            "served_distractors": distractors,
        }
    )

    return {
        "question_id": q["question_id"],
        "cefr_level": picked_level,  # ✅ المستوى الفعلي
        "language_code": language_code,
        "prompt": q.get("prompt", "Arrange the words to form a correct sentence:"),
        "shuffled_tokens": shuffled,
        "max_attempts": 3,
        "hints": ["reveal_first"],
    }


@router.post("/submit")
async def submit(body: SubmitBody, db: Session = Depends(get_db)):
    exp = await expected_attempt_no(body.user_id, body.question_id)
    if exp == 4:
        raise HTTPException(status_code=400, detail="No attempts left for this question")
    if body.attempt_no != exp:
        raise HTTPException(status_code=400, detail=f"Invalid attempt_no. Expected {exp}")
    if body.attempt_no < 1 or body.attempt_no > 3:
        raise HTTPException(status_code=400, detail="attempt_no must be 1..3")

    language_code, level, _, _ = get_user_target_sql(db, body.user_id)

    q = await GAME_ITEMS.find_one({"question_id": body.question_id})
    if not q:
        raise HTTPException(status_code=404, detail="Question not found")

    user_sentence = tokens_to_sentence(body.selected_tokens)

    correct_tokens_for_game = apply_punct_rule(level, q.get("tokens", []))
    correct_sentence_for_game = tokens_to_sentence(correct_tokens_for_game)

    is_correct = normalize(user_sentence) == normalize(correct_sentence_for_game)
    points = calc_points(is_correct, body.attempt_no)

    await GAME_SESSIONS.insert_one(
        {
            "user_id": body.user_id,
            "question_id": body.question_id,
            "game_type": "build_sentence",
            "language_code": language_code,
            "cefr_level": level,
            "is_correct": is_correct,
            "selected_tokens": body.selected_tokens,
            "time_spent_sec": body.time_spent_sec,
            "points_earned": points,
            "attempt_no": body.attempt_no,
        }
    )

    if points > 0:
        await USERS.update_one({"user_id": body.user_id}, {"$inc": {"games_points": points}})

    return {
        "is_correct": is_correct,
        "points_earned": points,
        "correct_sentence": correct_sentence_for_game,
        "user_sentence": user_sentence,
    }


@router.get("/history")
async def history(user_id: str, limit: int = 20):
    if limit < 1 or limit > 100:
        raise HTTPException(status_code=400, detail="limit must be 1..100")

    sessions = (
        await GAME_SESSIONS.find(
            {"user_id": user_id, "game_type": "build_sentence", "event": {"$ne": "served"}},
            {"_id": 0},
        )
        .sort("_id", -1)
        .limit(limit)
        .to_list(length=limit)
    )

    return {"items": sessions}


@router.get("/stats")
async def stats(user_id: str):
    sessions = await GAME_SESSIONS.find(
        {"user_id": user_id, "game_type": "build_sentence", "event": {"$ne": "served"}}
    ).to_list(length=10000)

    total_attempts = len(sessions)
    correct_attempts = sum(1 for s in sessions if s.get("is_correct") is True)
    total_points = sum(int(s.get("points_earned", 0)) for s in sessions)

    accuracy = (correct_attempts / total_attempts * 100) if total_attempts > 0 else 0

    per_level = {}
    for s in sessions:
        lvl = s.get("cefr_level", "unknown")
        per_level[lvl] = per_level.get(lvl, 0) + 1

    return {
        "total_attempts": total_attempts,
        "correct_attempts": correct_attempts,
        "accuracy": round(accuracy, 2),
        "total_points": total_points,
        "attempts_per_level": per_level,
    }


@router.get("/hint")
async def hint(
    user_id: str,
    question_id: str,
    hint_type: str,
    db: Session = Depends(get_db),
):
    _, level, _, _ = get_user_target_sql(db, user_id)

    q = await GAME_ITEMS.find_one({"question_id": question_id})
    if not q:
        raise HTTPException(status_code=404, detail="Question not found")

    if hint_type == "reveal_first":
        tokens = apply_punct_rule(level, q.get("tokens", []))
        first = tokens[0] if tokens else ""
        return {"hint_type": "reveal_first", "first_token": first}

    if hint_type == "show_answer":
        correct_tokens_for_game = apply_punct_rule(level, q.get("tokens", []))
        return {"hint_type": "show_answer", "correct_sentence": tokens_to_sentence(correct_tokens_for_game)}

    if hint_type == "remove_one":
        served = (
            await GAME_SERVED.find(
                {"user_id": user_id, "question_id": question_id, "game_type": "build_sentence"},
                {"served_distractors": 1, "_id": 0},
            )
            .sort("_id", -1)
            .limit(1)
            .to_list(length=1)
        )

        served_distractors = served[0].get("served_distractors", []) if served else []
        if not served_distractors:
            return {"hint_type": "remove_one", "remove_token": None}

        return {"hint_type": "remove_one", "remove_token": random.choice(served_distractors)}

    raise HTTPException(status_code=400, detail="hint_type must be reveal_first or remove_one or show_answer")


@router.post("/give-up")
async def give_up(body: GiveUpBody, db: Session = Depends(get_db)):
    exp = await expected_attempt_no(body.user_id, body.question_id)
    if exp == 4:
        raise HTTPException(status_code=400, detail="No attempts left for this question")
    if body.attempt_no != exp:
        raise HTTPException(status_code=400, detail=f"Invalid attempt_no. Expected {exp}")

    language_code, level, _, _ = get_user_target_sql(db, body.user_id)

    q = await GAME_ITEMS.find_one({"question_id": body.question_id})
    if not q:
        raise HTTPException(status_code=404, detail="Question not found")

    await GAME_SESSIONS.insert_one(
        {
            "user_id": body.user_id,
            "question_id": body.question_id,
            "game_type": "build_sentence",
            "language_code": language_code,
            "cefr_level": level,
            "is_correct": False,
            "selected_tokens": [],
            "time_spent_sec": body.time_spent_sec,
            "points_earned": 0,
            "attempt_no": body.attempt_no,
            "hints_used": body.hints_used,
            "gave_up": True,
        }
    )

    correct_tokens_for_game = apply_punct_rule(level, q.get("tokens", []))
    correct_sentence_for_game = tokens_to_sentence(correct_tokens_for_game)

    return {"status": "ok", "correct_sentence": correct_sentence_for_game}