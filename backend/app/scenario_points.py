from fastapi import APIRouter, HTTPException
from pydantic import BaseModel
from datetime import datetime

from .mongo import db

router = APIRouter(prefix="/scenario", tags=["Scenario"])

users_collection = db["users"]
scenario_scores_collection = db["scenario_scores"]  # optional history/log

# --- same idea as dailyChallenges.py ---
async def _ensure_user(user_id: str):
    user = await users_collection.find_one({"user_id": user_id})
    if user:
        return user

    doc = {
        "user_id": user_id,
        "points": 0,
        "streak": 0,                 # exists in your schema already (daily challenges)
        "last_challenge_date": None, # exists in your schema already
        "unseen_bank": {},
        "seen_bank": {},
        "created_at": datetime.utcnow().isoformat(),
    }
    await users_collection.insert_one(doc)
    return doc


class ScenarioFinishIn(BaseModel):
    user_id: str
    session_id: str
    scenario_id: str | None = None
    title: str | None = None

    # stats you calculated during the scenario (recommended)
    turns: int = 0
    mistakes_total: int = 0
    mistakes_fixed: int = 0
    hints_used: int = 0


def _calculate_points(payload: ScenarioFinishIn) -> int:
    """
    Completion-only points (no streaks).
    Friendly formula:
      - Base completion points = 30
      - Bonus for learning (fixed mistakes) up to +20
      - Small penalty for too many hints
    """
    base = 30
    bonus = min(20, max(0, payload.mistakes_fixed * 2))
    hint_penalty = min(10, max(0, payload.hints_used * 2))
    total = base + bonus - hint_penalty
    return max(10, total)  # always give something if finished


@router.post("/finish")
async def finish_scenario(payload: ScenarioFinishIn):
    user = await _ensure_user(payload.user_id)

    points_before = int(user.get("points", 0) or 0)
    points_gained = _calculate_points(payload)
    points_after = points_before + points_gained

    # ✅ update SAME user points field
    await users_collection.update_one(
        {"user_id": payload.user_id},
        {"$set": {"points": points_after}},
        upsert=True,
    )

    # (optional) store scenario score history
    await scenario_scores_collection.insert_one({
        "user_id": payload.user_id,
        "session_id": payload.session_id,
        "scenario_id": payload.scenario_id,
        "title": payload.title,
        "turns": payload.turns,
        "mistakes_total": payload.mistakes_total,
        "mistakes_fixed": payload.mistakes_fixed,
        "hints_used": payload.hints_used,
        "points_gained": points_gained,
        "created_at": datetime.utcnow().isoformat(),
    })

    return {
        "points_gained": points_gained,
        "total_points": points_after,
        "feedback": {
            "turns": payload.turns,
            "mistakes_total": payload.mistakes_total,
            "mistakes_fixed": payload.mistakes_fixed,
            "hints_used": payload.hints_used,
        }
    }