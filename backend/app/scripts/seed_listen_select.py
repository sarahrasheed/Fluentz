import asyncio
from typing import List
from app.games.listen_select.generator import generate_listen_select_item
from app.core.databases import GAME_ITEMS


# 👇 بدنا عدد قليل للتست
LANGS: List[str] = ["en", "ar", "es"]
LEVELS: List[str] = ["A1", "A2", "B1", "B2", "C1", "C2"]

PER_BUCKET = 5          # ✅ 5 فقط لكل مستوى
CONCURRENCY = 2         # 👈 لا تكبريه عشان ما يبطئ TTS
MAX_EXTRA_TRIES = 40    # retries في حال GPT أعاد جمل مكررة


async def count_existing(language_code: str, level: str) -> int:
    return await GAME_ITEMS.count_documents({
        "game_type": "listen_select",
        "language_code": language_code,
        "cefr_level": level,
    })


async def exists_same_correct_norm(language_code: str, level: str, correct_norm: str) -> bool:
    doc = await GAME_ITEMS.find_one({
        "game_type": "listen_select",
        "language_code": language_code,
        "cefr_level": level,
        "correct_norm": correct_norm,
    })
    return doc is not None


async def generate_and_store(lang: str, lvl: str) -> bool:
    try:
        item = await generate_listen_select_item(language_code=lang, level=lvl)

        # حماية إضافية ضد التكرار
        if await exists_same_correct_norm(lang, lvl, item.get("correct_norm")):
            return False

        await GAME_ITEMS.update_one(
            {"question_id": item["question_id"]},
            {"$set": item},
            upsert=True,
        )

        return True

    except Exception as e:
        msg = str(e)
        # تجاهل أخطاء التكرار أو JSON
        if "Sentences are not unique" in msg or "validation" in msg:
            return False

        print(f"   ⚠ error: {e}")
        return False


async def seed_bucket(lang: str, lvl: str):
    existing = await count_existing(lang, lvl)
    remaining = max(0, PER_BUCKET - existing)

    if remaining == 0:
        print(f"  ✅ {lang}/{lvl} already has {existing}/5")
        return 0

    print(f"  🔄 {lang}/{lvl} generating {remaining} items...")

    created = 0
    tries = 0

    sem = asyncio.Semaphore(CONCURRENCY)

    async def worker():
        async with sem:
            return await generate_and_store(lang, lvl)

    while created < remaining and tries < (remaining + MAX_EXTRA_TRIES):
        batch = min(CONCURRENCY, remaining - created)
        tasks = [asyncio.create_task(worker()) for _ in range(batch)]
        results = await asyncio.gather(*tasks)

        saved_now = sum(1 for r in results if r)
        created += saved_now
        tries += batch

        print(f"    -> {created}/{remaining} (tries={tries})")

    return created


async def main():
    print("🚀 FAST SEED MODE (5 per bucket)")
    total = 0

    for lang in LANGS:
        for lvl in LEVELS:
            print(f"\nBucket: {lang}/{lvl}")
            total += await seed_bucket(lang, lvl)

    print(f"\n✅ Done. Total created: {total}")
    print("Audio files saved under: app/static/audio/<lang>/")


if __name__ == "__main__":
    asyncio.run(main())