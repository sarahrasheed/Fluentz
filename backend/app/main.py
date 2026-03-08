from fastapi import FastAPI, Depends, HTTPException, UploadFile, File
from fastapi.staticfiles import StaticFiles
from sqlalchemy.orm import Session
from sqlalchemy import select, desc
from datetime import datetime, timedelta
from .connection import router as connection_router
from .ws import router as ws_router
import json
from .dailyChallenges import router as daily_challenges_router
from .matching_service import get_recommendations
import uuid
import shutil
from dotenv import load_dotenv
load_dotenv(override=True)
import os
import base64
import hmac
import hashlib
from pydantic import BaseModel
from .scenario_api import router as scenario_router
from .tts_api import router as tts_router
from .scenario_points import router as scenario_points_router
from .profile_api import router as profile_router
from pathlib import Path
from .games.build_sentence.service import router as build_sentence_router
from .games.listen_select.service import router as listen_select_router

from .db import get_db
from .models import (
    User,
    EmailOtpCode,
    LanguageAssessment,
    LearnerProfile,
    UserLanguage,
    UserInterest,
    Language,
    Interest,
    AnswerOnePayload,
    SubmitResponse,
)

from .schemas import (
    RegisterIn, RegisterOut,
    VerifyOtpIn, ResendOtpIn,
    LoginIn, LoginOut,
    SubmitAssessmentIn,
    CompleteProfileIn,
)

from .security import (
    hash_password, verify_password,
    create_access_token,
    generate_otp, otp_hash
)
from .emailer import send_otp_email

from .ai_test import make_item, harder, easier

app = FastAPI(title="Fluentz API")
app.include_router(connection_router)
app.include_router(ws_router)
app.include_router(daily_challenges_router)
app.include_router(scenario_router)
app.include_router(tts_router)
app.include_router(scenario_points_router)
app.include_router(profile_router)
app.include_router(build_sentence_router)
app.include_router(listen_select_router)

# =========================
# Uploads (Profile Photos)
# =========================
UPLOAD_DIR = "uploads"
os.makedirs(UPLOAD_DIR, exist_ok=True)
app.mount("/uploads", StaticFiles(directory=UPLOAD_DIR), name="uploads")

BASE_DIR = Path(__file__).resolve().parent
STATIC_DIR = BASE_DIR / "static"

if STATIC_DIR.exists():
    app.mount("/static", StaticFiles(directory=str(STATIC_DIR)), name="static")

OTP_EXPIRE_MINUTES = 10
OTP_ATTEMPTS = 5


# =========================
# Health
# =========================
@app.get("/health")
def health():
    return {"status": "ok"}

from app.core.databases import GAME_ITEMS

@app.get("/debug/listen-items")
async def debug_listen_items():
    count = await GAME_ITEMS.count_documents({"game_type": "listen_select"})
    one = await GAME_ITEMS.find_one({"game_type": "listen_select"})
    return {
        "count": count,
        "sample": one,
    }
# =========================
# Auth: Register
# =========================
@app.post("/auth/register", response_model=RegisterOut)
def register(payload: RegisterIn, db: Session = Depends(get_db)):
    existing = db.execute(select(User).where(User.email == payload.email)).scalar_one_or_none()
    if existing:
        raise HTTPException(status_code=409, detail="Email already exists")

    user = User(
        full_name=payload.full_name,
        email=payload.email,
        password_hash=hash_password(payload.password),
        role="learner",
        is_email_verified=False,
        onboarding_status="registered"
    )
    db.add(user)
    db.commit()
    db.refresh(user)

    otp = generate_otp()
    code = EmailOtpCode(
        user_id=user.id,
        otp_hash=otp_hash(int(user.id), otp),
        expires_at=datetime.utcnow() + timedelta(minutes=OTP_EXPIRE_MINUTES),
        used_at=None,
        attempts_left=OTP_ATTEMPTS
    )
    db.add(code)
    db.commit()

    send_otp_email(user.email, otp)
    return {"user_id": int(user.id), "message": "Registered. OTP sent."}


# =========================
# Auth: Resend OTP
# =========================
@app.post("/auth/resend-otp")
def resend_otp(payload: ResendOtpIn, db: Session = Depends(get_db)):
    user = db.execute(select(User).where(User.email == payload.email)).scalar_one_or_none()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    if user.is_email_verified:
        return {"message": "Email already verified"}

    otp = generate_otp()
    code = EmailOtpCode(
        user_id=user.id,
        otp_hash=otp_hash(int(user.id), otp),
        expires_at=datetime.utcnow() + timedelta(minutes=OTP_EXPIRE_MINUTES),
        used_at=None,
        attempts_left=OTP_ATTEMPTS
    )
    db.add(code)
    db.commit()

    send_otp_email(user.email, otp)
    return {"message": "OTP resent"}


# =========================
# Auth: Verify OTP
# =========================
@app.post("/auth/verify-otp")
def verify_otp(payload: VerifyOtpIn, db: Session = Depends(get_db)):
    user = db.execute(select(User).where(User.email == payload.email)).scalar_one_or_none()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    if user.is_email_verified:
        return {
            "message": "Already verified",
            "user_id": int(user.id),
            "next_step": "profile_setup"
        }

    otp_row = db.execute(
        select(EmailOtpCode)
        .where(EmailOtpCode.user_id == user.id)
        .where(EmailOtpCode.used_at.is_(None))
        .order_by(desc(EmailOtpCode.created_at), desc(EmailOtpCode.id))
        .limit(1)
    ).scalar_one_or_none()

    if not otp_row:
        raise HTTPException(status_code=400, detail="No active OTP. Resend OTP.")

    if datetime.utcnow() > otp_row.expires_at:
        raise HTTPException(status_code=400, detail="OTP expired. Resend OTP.")

    if otp_row.attempts_left <= 0:
        raise HTTPException(status_code=400, detail="Too many attempts. Resend OTP.")

    if otp_hash(int(user.id), payload.otp) != otp_row.otp_hash:
        otp_row.attempts_left -= 1
        db.commit()
        raise HTTPException(status_code=400, detail=f"Invalid OTP. Attempts left: {otp_row.attempts_left}")

    otp_row.used_at = datetime.utcnow()
    user.is_email_verified = True
    user.onboarding_status = "verified"
    db.commit()

    return {
        "message": "Email verified",
        "user_id": int(user.id),
        "next_step": "profile_setup"
    }


# =========================
# Auth: Login
# =========================
@app.post("/auth/login", response_model=LoginOut)
def login(payload: LoginIn, db: Session = Depends(get_db)):
    user = db.execute(select(User).where(User.email == payload.email)).scalar_one_or_none()
    if not user or not verify_password(payload.password, user.password_hash):
        raise HTTPException(status_code=401, detail="Invalid email or password")

    if not user.is_email_verified:
        raise HTTPException(status_code=403, detail="Email not verified")

    token = create_access_token(int(user.id), user.role)
    return {
        "access_token": token,
        "role": user.role,
        "onboarding_status": user.onboarding_status,
        "user_id": int(user.id),
        "login_name": user.full_name,

    }


class MatchingRequest(BaseModel):
    user_id: int


@app.post("/matching/recommend")
def matching_recommend(payload: MatchingRequest, db: Session = Depends(get_db)):
    user_id = payload.user_id

    user = db.execute(
        select(User).where(User.id == user_id)
    ).scalar_one_or_none()

    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    if user.onboarding_status not in ("profile_completed", "assessed"):
        raise HTTPException(
            status_code=400,
            detail="User must complete profile first"
        )

    recommendations = get_recommendations(db, user_id=user_id, limit=20)

    return {
        "user_id": user_id,
        "recommended_matches": [
            {
                "id": r["user_id"],
                "name": r["full_name"],
                "age": r["age"] if r["age"] is not None else "unknown",
                "interests": r["shared_interests"],
                "score": float(r["score"]),
                "profile_picture": r["profile_photo_url"],
            }
            for r in recommendations
        ]
    }


# =========================
# (Optional) Simple assessment submit (manual)
# =========================
@app.post("/assessment/submit")
def submit_assessment(user_id: int, payload: SubmitAssessmentIn, db: Session = Depends(get_db)):
    user = db.execute(select(User).where(User.id == user_id)).scalar_one_or_none()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    a = LanguageAssessment(
        user_id=user.id,
        language_id=payload.language_id,
        level=payload.level,
        score=payload.score
    )
    db.add(a)
    user.onboarding_status = "assessed"
    db.commit()

    return {"message": "Assessment saved", "status": user.onboarding_status}


# =========================
# Profile: Upload Photo
# =========================
@app.post("/profile/upload-photo")
async def upload_profile_photo(file: UploadFile = File(...)):
    if not file.content_type or not file.content_type.startswith("image/"):
        raise HTTPException(status_code=400, detail="File must be an image")

    ext = os.path.splitext(file.filename or "")[1].lower()
    if ext not in [".jpg", ".jpeg", ".png", ".webp"]:
        ext = ".jpg"

    filename = f"{uuid.uuid4().hex}{ext}"
    path = os.path.join(UPLOAD_DIR, filename)

    with open(path, "wb") as buffer:
        shutil.copyfileobj(file.file, buffer)

    return {"photo_url": f"/uploads/{filename}"}


# =========================
# Profile: Complete
# =========================
@app.post("/profile/complete")
def complete_profile(payload: CompleteProfileIn, db: Session = Depends(get_db)):
    user = db.execute(select(User).where(User.id == payload.user_id)).scalar_one_or_none()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    if user.onboarding_status not in ("verified", "profile_completed", "assessed"):
        raise HTTPException(status_code=400, detail="User must verify email first")

    lp = db.execute(select(LearnerProfile).where(LearnerProfile.user_id == user.id)).scalar_one_or_none()
    if not lp:
        lp = LearnerProfile(
            user_id=user.id,
            date_of_birth=payload.date_of_birth,
            gender=payload.gender,
            short_description=payload.short_description,
            profile_photo_url=payload.profile_photo_url
        )
        db.add(lp)
    else:
        lp.date_of_birth = payload.date_of_birth
        lp.gender = payload.gender
        lp.short_description = payload.short_description
        lp.profile_photo_url = payload.profile_photo_url

    db.query(UserLanguage).filter(UserLanguage.user_id == user.id).delete()
    db.query(UserInterest).filter(UserInterest.user_id == user.id).delete()
    db.flush()

    db.add(UserLanguage(user_id=user.id, language_id=payload.native_language_id, type="native"))

    for lid in payload.fluent_language_ids:
        if lid != payload.native_language_id:
            db.add(UserLanguage(user_id=user.id, language_id=lid, type="fluent"))

    for lid in payload.target_language_ids:
        if lid == payload.native_language_id:
            continue
        db.add(UserLanguage(
            user_id=user.id,
            language_id=lid,
            type="target",
            proficiency_level=None
        ))

    for iid in sorted(set(payload.interest_ids)):
        db.add(UserInterest(user_id=user.id, interest_id=iid))

    if user.onboarding_status != "assessed":
        user.onboarding_status = "profile_completed"

    db.commit()
    return {"message": "Profile completed", "status": user.onboarding_status}


# =========================
# Meta
# =========================
@app.get("/meta/languages")
def list_languages(db: Session = Depends(get_db)):
    rows = db.execute(select(Language).order_by(Language.name)).scalars().all()
    return [{"id": int(r.id), "code": r.code, "name": r.name} for r in rows]


@app.get("/meta/interests")
def list_interests(db: Session = Depends(get_db)):
    rows = db.execute(select(Interest).order_by(Interest.name)).scalars().all()
    return [{"id": int(r.id), "name": r.name} for r in rows]


# ============================================================
# AI Assessment — STATELESS, NO SESSION TABLES
# ============================================================

ASSESSMENT_SECRET = os.getenv("ASSESSMENT_SECRET", "dev-secret-change-me")


def _b64url_encode(b: bytes) -> str:
    return base64.urlsafe_b64encode(b).decode().rstrip("=")


def _b64url_decode(s: str) -> bytes:
    pad = "=" * (-len(s) % 4)
    return base64.urlsafe_b64decode(s + pad)


def sign_json(payload: dict) -> str:
    raw = json.dumps(payload, separators=(",", ":"), sort_keys=True).encode()
    sig = hmac.new(ASSESSMENT_SECRET.encode(), raw, hashlib.sha256).digest()
    return _b64url_encode(raw) + "." + _b64url_encode(sig)


def verify_json(token: str) -> dict:
    try:
        raw_b64, sig_b64 = token.split(".")
        raw = _b64url_decode(raw_b64)
        sig = _b64url_decode(sig_b64)
        expected = hmac.new(ASSESSMENT_SECRET.encode(), raw, hashlib.sha256).digest()
        if not hmac.compare_digest(sig, expected):
            raise ValueError("bad signature")
        return json.loads(raw.decode())
    except Exception:
        raise HTTPException(status_code=400, detail="Invalid or tampered token")


def get_native_language_name(db: Session, user_id: int) -> str:
    native_name = db.execute(
        select(Language.name)
        .join(UserLanguage, UserLanguage.language_id == Language.id)
        .where(UserLanguage.user_id == user_id)
        .where(UserLanguage.type == "native")
        .limit(1)
    ).scalar_one_or_none()

    return native_name or "English"


def summarize_strengths_weaknesses(skill_stats: dict):
    """
    Returns:
      strengths: top 2 skills
      weaknesses: bottom 2 skills (not overlapping)
      table: list of dicts {skill, accuracy, seen, correct}
    """
    rows = []
    skill_stats = skill_stats or {}
    for skill, s in skill_stats.items():
        try:
            seen = int(s.get("seen", 0))
            correct = int(s.get("correct", 0))
        except Exception:
            continue
        if seen <= 0:
            continue
        acc = correct / max(seen, 1)
        rows.append((skill, acc, seen, correct))

    # best -> worst
    rows.sort(key=lambda x: (x[1], x[2]), reverse=True)

    strengths = [r[0] for r in rows[:2]]
    weaknesses = [r[0] for r in rows[-2:]] if len(rows) >= 3 else []
    weaknesses = [w for w in weaknesses if w not in strengths]

    table = [
        {"skill": skill, "accuracy": round(acc, 3), "seen": seen, "correct": correct}
        for (skill, acc, seen, correct) in rows
    ]
    return strengths, weaknesses, table


MAX_QUESTIONS = 15


class AiAssessmentStartIn(BaseModel):
    user_id: int
    language_id: int


class AiAssessmentAnswerIn(BaseModel):
    state_token: str
    answer_key: str
    choice_index: int  # 0..3


@app.post("/assessment/ai/start")
def ai_assessment_start(payload: AiAssessmentStartIn, db: Session = Depends(get_db)):
    user = db.execute(select(User).where(User.id == payload.user_id)).scalar_one_or_none()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    if user.onboarding_status != "profile_completed":
        raise HTTPException(status_code=400, detail="User must complete profile first")

    lang = db.execute(select(Language).where(Language.id == payload.language_id)).scalar_one_or_none()
    if not lang:
        raise HTTPException(status_code=400, detail="Invalid language_id")

    native_language = get_native_language_name(db, int(user.id))

    estimated = "A1"
    step = 1
    recent_types = []

    q = make_item(
        lang.name,
        estimated,
        native_language=native_language,
        recent_types=recent_types,
        weak_areas=[],
    )

    # ✅ include meaning + reading etc
    skill_stats = {
        "vocab": {"seen": 0, "correct": 0},
        "grammar": {"seen": 0, "correct": 0},
        "reading": {"seen": 0, "correct": 0},
        "meaning": {"seen": 0, "correct": 0},
    }

    state_token = sign_json({
        "user_id": int(user.id),
        "language_id": int(lang.id),
        "step": step,
        "estimated": estimated,
        "recent_types": [q["type"]],
        "correct_streak": 0,
        "wrong_streak": 0,
        "skill_stats": skill_stats,
        "ts": int(datetime.utcnow().timestamp())
    })

    answer_key = sign_json({
        "user_id": int(user.id),
        "language_id": int(lang.id),
        "step": step,
        "correct_index": int(q["correct_index"]),
        "type": q["type"],
        "level": estimated,
        "skill": q.get("skill", "vocab"),  # ✅ add skill
    })

    return {
        "done": False,
        "step": step,
        "total": MAX_QUESTIONS,
        "type": q["type"],
        "target_cefr": estimated,
        "skill": q.get("skill", "vocab"),
        "prompt": q["prompt"],
        "options": q["options"],
        "state_token": state_token,
        "answer_key": answer_key
    }


@app.post("/assessment/ai/answer")
def ai_assessment_answer(payload: AiAssessmentAnswerIn, db: Session = Depends(get_db)):
    state = verify_json(payload.state_token)
    key = verify_json(payload.answer_key)

    if (
        key.get("user_id") != state.get("user_id")
        or key.get("language_id") != state.get("language_id")
        or key.get("step") != state.get("step")
    ):
        raise HTTPException(status_code=400, detail="Token mismatch")

    user_id = int(state["user_id"])
    language_id = int(state["language_id"])
    step = int(state["step"])
    estimated = str(state["estimated"])

    user = db.execute(select(User).where(User.id == user_id)).scalar_one_or_none()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")
    if user.onboarding_status != "profile_completed":
        raise HTTPException(status_code=400, detail="User must complete profile first")

    lang = db.execute(select(Language).where(Language.id == language_id)).scalar_one_or_none()
    if not lang:
        raise HTTPException(status_code=400, detail="Invalid language_id")

    native_language = get_native_language_name(db, user_id)

    choice_index = int(payload.choice_index)
    if choice_index not in [0, 1, 2, 3]:
        raise HTTPException(status_code=400, detail="choice_index must be 0..3")

    correct_index = int(key.get("correct_index"))
    is_correct = choice_index == correct_index

    # -------------------------
    # ✅ update skill stats
    # -------------------------
    skill = str(key.get("skill") or "vocab")
    skill_stats = state.get("skill_stats") or {}
    if not isinstance(skill_stats, dict):
        skill_stats = {}

    if skill not in skill_stats or not isinstance(skill_stats.get(skill), dict):
        skill_stats[skill] = {"seen": 0, "correct": 0}

    skill_stats[skill]["seen"] = int(skill_stats[skill].get("seen", 0)) + 1
    if is_correct:
        skill_stats[skill]["correct"] = int(skill_stats[skill].get("correct", 0)) + 1

    # streaks
    correct_streak = int(state.get("correct_streak", 0))
    wrong_streak = int(state.get("wrong_streak", 0))

    if is_correct:
        correct_streak += 1
        wrong_streak = 0
    else:
        wrong_streak += 1
        correct_streak = 0

    if correct_streak >= 2:
        estimated = harder(estimated)
        correct_streak = 0
    elif wrong_streak >= 2:
        estimated = easier(estimated)
        wrong_streak = 0

    next_step = step + 1

    # finish
    if next_step > MAX_QUESTIONS:
        saved_level = "beginner" if estimated in ("A1", "A2") else (
            "intermediate" if estimated in ("B1", "B2") else "advanced"
        )

        strengths, weaknesses, table = summarize_strengths_weaknesses(skill_stats)

        db.add(LanguageAssessment(
            user_id=user_id,
            language_id=language_id,
            level=saved_level,
            score=MAX_QUESTIONS
        ))
        user.onboarding_status = "assessed"
        db.commit()

        return {
            "done": True,
            "final_cefr": estimated,
            "saved_level": saved_level,
            "score": MAX_QUESTIONS,
            "total": MAX_QUESTIONS,
            "strengths": strengths,
            "weaknesses": weaknesses,
            "skill_breakdown": table,
            "message": "Assessment completed"
        }

    recent_types = state.get("recent_types", [])
    if not isinstance(recent_types, list):
        recent_types = []

    q = make_item(
        lang.name,
        estimated,
        native_language=native_language,
        recent_types=recent_types[-2:],
        weak_areas=[],
    )

    new_recent_types = (recent_types + [q["type"]])[-5:]

    next_state_token = sign_json({
        "user_id": user_id,
        "language_id": language_id,
        "step": next_step,
        "estimated": estimated,
        "recent_types": new_recent_types,
        "correct_streak": correct_streak,
        "wrong_streak": wrong_streak,
        "skill_stats": skill_stats,  # ✅ keep stats in token
        "ts": int(datetime.utcnow().timestamp())
    })

    next_answer_key = sign_json({
        "user_id": user_id,
        "language_id": language_id,
        "step": next_step,
        "correct_index": int(q["correct_index"]),
        "type": q["type"],
        "level": estimated,
        "skill": q.get("skill", "vocab"),  # ✅ keep skill here too
    })

    return {
        "done": False,
        "prev_result": {
            "is_correct": is_correct,
            "correct_index": correct_index,
        },
        "step": next_step,
        "total": MAX_QUESTIONS,
        "type": q["type"],
        "target_cefr": estimated,
        "skill": q.get("skill", "vocab"),
        "prompt": q["prompt"],
        "options": q["options"],
        "state_token": next_state_token,
        "answer_key": next_answer_key
    }


