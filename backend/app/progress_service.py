from datetime import datetime
from .mongo import db

progress_col = db["user_progress"]

def calc_level(xp: int) -> int:
    return (xp // 100) + 1

async def add_xp(user_id: str, xp_add: int, inc_fields: dict | None = None):
    inc_fields = inc_fields or {}
    inc_fields["xp"] = inc_fields.get("xp", 0) + xp_add
    inc_fields["total_checks"] = inc_fields.get("total_checks", 0)

    await progress_col.update_one(
        {"user_id": user_id},
        {
            "$inc": inc_fields,
            "$set": {"updated_at": datetime.utcnow().isoformat()}
        },
        upsert=True
    )

    doc = await progress_col.find_one({"user_id": user_id}) or {}
    xp = int(doc.get("xp", 0))
    level = calc_level(xp)

    await progress_col.update_one(
        {"user_id": user_id},
        {"$set": {"level": level}}
    )

    doc = await progress_col.find_one({"user_id": user_id}) or {}
    # رجّع نسخة جاهزة للإرسال
    return {
        "user_id": user_id,
        "xp": int(doc.get("xp", 0)),
        "level": int(doc.get("level", 1)),
        "total_checks": int(doc.get("total_checks", 0)),
        "successful_fixes": int(doc.get("successful_fixes", 0)),
        "self_fixes": int(doc.get("self_fixes", 0)),
        "peer_fixes": int(doc.get("peer_fixes", 0)),
        "mistakes_fixed": doc.get("mistakes_fixed", {
            "grammar": 0, "spelling": 0, "punctuation": 0, "word_choice": 0
        })
    }

async def add_fix(user_id: str, kind: str, fixed_types: list[str]):
    # kind: "self" or "peer"
    inc = {
        "successful_fixes": 1,
        "xp": 10 if kind == "self" else 15,
    }
    if kind == "self":
        inc["self_fixes"] = 1
    else:
        inc["peer_fixes"] = 1

    # عدّاد أنواع الأخطاء اللي انحلت
    # نخزنها في mistakes_fixed.*
    update_inc = {}
    for t in fixed_types:
        update_inc[f"mistakes_fixed.{t}"] = update_inc.get(f"mistakes_fixed.{t}", 0) + 1

    await progress_col.update_one(
        {"user_id": user_id},
        {
            "$inc": {**inc, **update_inc},
            "$set": {"updated_at": datetime.utcnow().isoformat()}
        },
        upsert=True
    )

    doc = await progress_col.find_one({"user_id": user_id}) or {}
    xp = int(doc.get("xp", 0))
    level = calc_level(xp)
    await progress_col.update_one({"user_id": user_id}, {"$set": {"level": level}})

    doc = await progress_col.find_one({"user_id": user_id}) or {}
    return {
        "user_id": user_id,
        "xp": int(doc.get("xp", 0)),
        "level": int(doc.get("level", 1)),
        "total_checks": int(doc.get("total_checks", 0)),
        "successful_fixes": int(doc.get("successful_fixes", 0)),
        "self_fixes": int(doc.get("self_fixes", 0)),
        "peer_fixes": int(doc.get("peer_fixes", 0)),
        "mistakes_fixed": doc.get("mistakes_fixed", {
            "grammar": 0, "spelling": 0, "punctuation": 0, "word_choice": 0
        })
    }
