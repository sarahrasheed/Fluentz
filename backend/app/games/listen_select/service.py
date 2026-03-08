# app/games/listen_select/service.py
import random
from typing import Optional

from fastapi import APIRouter, HTTPException, Query, Depends
from sqlalchemy.orm import Session
from sqlalchemy import select, desc

from app.core.databases import GAME_ITEMS, GAME_SESSIONS, GAME_SERVED
from app.core.openai_client import ls_allow_runtime_generation
from app.games.listen_select.schema import SubmitBody, GiveUpBody
from app.games.listen_select.generator import generate_listen_select_item

# SQL (MySQL)
from app.db import get_db
from app.models import UserLanguage, LanguageAssessment, Language, User  # User optional for points

router = APIRouter(prefix="/games/listen-select", tags=["Listen & Select"])

# تحويل مستوى MySQL إلى CEFR المستخدم في الأسئلة
ASSESSMENT_TO_CEFR = {
    "beginner": "A1",
    "intermediate": "B1",
    "advanced": "C1",
}

ALLOWED_LEVELS = {"A1", "A2", "B1", "B2", "C1", "C2"}  # CEFR

def calc_points(is_correct: bool, attempt_no: int) -> int:
    if not is_correct:
        return 0
    return {1: 10, 2: 7, 3: 4}.get(attempt_no, 0)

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

    # لو بدك تضبط mapping لتطلع A2/B2/C2 غيّر ASSESSMENT_TO_CEFR فوق
    if cefr_level not in ALLOWED_LEVELS:
        raise HTTPException(status_code=400, detail=f"Mapped CEFR level not allowed: {cefr_level}")

    return str(language_code), str(cefr_level), str(language_name), language_id

async def expected_attempt_no(user_id: str, question_id: str) -> int:
    last = await GAME_SESSIONS.find(
        {"user_id": user_id, "question_id": question_id, "game_type": "listen_select"},
        {"attempt_no": 1, "_id": 0},
    ).sort("_id", -1).limit(1).to_list(length=1)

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
    language_code, level, language_name, language_id = get_user_target_sql(db, user_id)

    exclude_set = set()
    if exclude_ids:
        exclude_set = {x.strip() for x in exclude_ids.split(",") if x.strip()}

    recent_sessions = await GAME_SERVED.find(
        {
            "user_id": user_id,
            "game_type": "listen_select",
            "language_code": language_code,
            "cefr_level": level,
        },
        {"question_id": 1, "_id": 0},
    ).sort("_id", -1).limit(150).to_list(length=150)

    recent_ids = {s.get("question_id") for s in recent_sessions if s.get("question_id")}
    all_excludes = recent_ids.union(exclude_set)

    query = {"game_type": "listen_select", "language_code": language_code, "cefr_level": level}
    if all_excludes:
        query["question_id"] = {"$nin": list(all_excludes)}

    items = await GAME_ITEMS.find(query).limit(50).to_list(length=50)

    if items:
        q = random.choice(items)
    else:
        if not ls_allow_runtime_generation():
            raise HTTPException(
                status_code=404,
                detail="No pre-generated questions found. Run: python -m app.scripts.seed_listen_select",
            )
        q = await generate_listen_select_item(language_code=language_code, level=level)
        await GAME_ITEMS.update_one({"question_id": q["question_id"]}, {"$set": q}, upsert=True)

    question_id = q["question_id"]
    prompt = q.get("prompt", "Listen and choose the correct sentence:")
    audio_url = q.get("audio_url")
    options = q.get("options", [])

    if not options or len(options) != 4:
        raise HTTPException(status_code=500, detail="Invalid question format: options must be 4")

    await GAME_SERVED.insert_one(
        {
            "user_id": user_id,
            "question_id": question_id,
            "game_type": "listen_select",
            "language_code": language_code,
            "cefr_level": level,
            "served_audio_url": audio_url,
            "served_options": options,
        }
    )

    return {
        "question_id": question_id,
        "cefr_level": level,
        "language_code": language_code,
        "language_name": language_name,  # ✅ اسم لغة التارجت
        "language_id": language_id,      # ✅ id التارجت
        "prompt": prompt,
        "audio_url": audio_url,
        "options": options,
        "max_attempts": 3,
        "hints": ["replay_audio", "eliminate_one", "show_answer"],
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

    # ✅ بدل Mongo USERS: نجيب target من MySQL (لو احتجناه للتسجيل)
    language_code, level, language_name, language_id = get_user_target_sql(db, body.user_id)

    q = await GAME_ITEMS.find_one({"question_id": body.question_id})
    if not q:
        raise HTTPException(status_code=404, detail="Question not found")

    correct_index = int(q.get("correct_index", 0))
    options = q.get("options", [])
    if len(options) != 4:
        raise HTTPException(status_code=500, detail="Invalid question format in DB")

    if body.selected_index < 0 or body.selected_index >= 4:
        raise HTTPException(status_code=400, detail="selected_index out of range")

    is_correct = body.selected_index == correct_index
    points = calc_points(is_correct, body.attempt_no)

    await GAME_SESSIONS.insert_one(
        {
            "user_id": body.user_id,
            "question_id": body.question_id,
            "game_type": "listen_select",
            "language_code": language_code,
            "cefr_level": level,
            "is_correct": is_correct,
            "selected_index": body.selected_index,
            "time_spent_sec": body.time_spent_sec,
            "points_earned": points,
            "attempt_no": body.attempt_no,
        }
    )

    # ✅ تحديث نقاط المستخدم في MySQL إذا كان عندك عمود games_points
    if points > 0 and body.user_id.isdigit():
        uid = int(body.user_id)
        user_obj = db.execute(select(User).where(User.id == uid)).scalar_one_or_none()
        if user_obj is not None and hasattr(user_obj, "games_points"):
            try:
                current = getattr(user_obj, "games_points") or 0
                setattr(user_obj, "games_points", int(current) + int(points))
                db.commit()
            except Exception:
                db.rollback()

    return {
        "is_correct": is_correct,
        "points_earned": points,
        "correct_index": correct_index,
        "correct_option": options[correct_index],
        "selected_option": options[body.selected_index],
    }

@router.post("/give-up")
async def give_up(body: GiveUpBody, db: Session = Depends(get_db)):
    exp = await expected_attempt_no(body.user_id, body.question_id)
    if exp == 4:
        raise HTTPException(status_code=400, detail="No attempts left for this question")
    if body.attempt_no != exp:
        raise HTTPException(status_code=400, detail=f"Invalid attempt_no. Expected {exp}")

    # ✅ بدل Mongo USERS
    language_code, level, language_name, language_id = get_user_target_sql(db, body.user_id)

    q = await GAME_ITEMS.find_one({"question_id": body.question_id})
    if not q:
        raise HTTPException(status_code=404, detail="Question not found")

    correct_index = int(q.get("correct_index", 0))
    options = q.get("options", [])
    if len(options) != 4:
        raise HTTPException(status_code=500, detail="Invalid question format in DB")

    await GAME_SESSIONS.insert_one(
        {
            "user_id": body.user_id,
            "question_id": body.question_id,
            "game_type": "listen_select",
            "language_code": language_code,
            "cefr_level": level,
            "is_correct": False,
            "selected_index": None,
            "time_spent_sec": body.time_spent_sec,
            "points_earned": 0,
            "attempt_no": body.attempt_no,
            "hints_used": body.hints_used,
            "gave_up": True,
        }
    )

    return {"status": "ok", "correct_index": correct_index, "correct_option": options[correct_index]}