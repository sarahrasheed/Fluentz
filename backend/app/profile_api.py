from typing import Any, Dict, List
from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session
from sqlalchemy import select

from .db import get_db
from .models import User, LearnerProfile, UserLanguage, UserInterest, Language, Interest

# (Optional) if you want points/level from Mongo (same system as daily challenges)
try:
    from .mongo import db as mongo_db
except Exception:
    mongo_db = None

router = APIRouter(prefix="/profile", tags=["profile"])


async def _get_progress(user_id: int) -> Dict[str, Any]:
    """
    Returns {xp, level} if Mongo exists, else zeros.
    """
    if mongo_db is None:
        return {"xp": 0, "level": 1}

    doc = await mongo_db["user_progress"].find_one({"user_id": str(user_id)}) or {}
    return {
        "xp": int(doc.get("xp", 0)),
        "level": int(doc.get("level", 1)),
    }


@router.get("/{user_id}")
async def get_profile(user_id: int, db: Session = Depends(get_db)):
    user = db.execute(select(User).where(User.id == user_id)).scalar_one_or_none()
    if not user:
        raise HTTPException(status_code=404, detail="User not found")

    lp = db.execute(
        select(LearnerProfile).where(LearnerProfile.user_id == user_id)
    ).scalar_one_or_none()

    # Languages
    langs = db.execute(
        select(UserLanguage.type, Language.id, Language.code, Language.name)
        .join(Language, Language.id == UserLanguage.language_id)
        .where(UserLanguage.user_id == user_id)
    ).all()

    native_langs = []
    fluent_langs = []
    target_langs = []

    for t, lid, code, name in langs:
        item = {"id": int(lid), "code": code, "name": name}
        if t == "native":
            native_langs.append(item)
        elif t == "fluent":
            fluent_langs.append(item)
        else:
            target_langs.append(item)

    # Interests
    interests_rows = db.execute(
        select(Interest.id, Interest.name)
        .join(UserInterest, UserInterest.interest_id == Interest.id)
        .where(UserInterest.user_id == user_id)
        .order_by(Interest.name)
    ).all()

    interests = [{"id": int(iid), "name": name} for (iid, name) in interests_rows]

    progress = await _get_progress(user_id)

    return {
        "id": int(user.id),
        "name": user.full_name,
        "email": user.email,
        "role": user.role,
        "onboarding_status": user.onboarding_status,

        "bio": (lp.short_description if lp else "") or "",
        "gender": (lp.gender if lp else None),
        "date_of_birth": (lp.date_of_birth.isoformat() if lp and lp.date_of_birth else None),
        "profile_photo_url": (lp.profile_photo_url if lp else "") or "",

        "languages": {
            "native": native_langs,
            "fluent": fluent_langs,
            "target": target_langs,
        },
        "interests": interests,

        # ✅ unified user points system (xp)
        "xp": progress["xp"],
        "level": progress["level"],
    }