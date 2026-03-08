#import_build_sentence.py سابقاً
#app/games/build_sentence/importer.py الان
from app.core.text_utils import build_sentence_from_mcq, tokenize, tokens_to_sentence
import os
import csv
import random
import argparse
from pathlib import Path
from pymongo import MongoClient

from app.core.databases import db


ALLOWED_LEVELS = {"A1", "A2", "B1", "B2"}


def get_correct_option(row: dict) -> str:
    raw = (row.get("correct_index") or "").strip()

    # لو فاضي أو مش رقم → نرجّع "" عشان نعمل skip
    if not raw.isdigit():
        return ""

    idx = int(raw)  # 0-based (0..3)

    options = [
        (row.get("option_a") or "").strip(),
        (row.get("option_b") or "").strip(),
        (row.get("option_c") or "").strip(),
        (row.get("option_d") or "").strip(),
    ]

    # لو خارج 0..3 أو الخيار نفسه فاضي → skip
    if idx < 0 or idx >= len(options):
        return ""
    if not options[idx]:
        return ""

    return options[idx]


def get_level(row: dict) -> str:
    if row.get("cefr_level"):
        return str(row["cefr_level"]).strip()
    if row.get("level"):
        return str(row["level"]).strip()
    return ""


def is_grammar_skill(row: dict) -> bool:
    skill = (row.get("skill") or "").strip().lower()
    return skill == "grammar"


def is_validated(row: dict) -> bool:
    if "validated" not in row:
        return True
    return str(row["validated"]).strip().lower() in {"true", "1", "yes"}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--csv_path", required=True)
    parser.add_argument("--language_code", required=True)
    args = parser.parse_args()

    csv_path = Path(args.csv_path)
    if not csv_path.exists():
        raise FileNotFoundError(f"CSV not found at: {csv_path}")

    language_code = args.language_code.strip()

    col = db["game_items"]

    count = 0
    with csv_path.open("r", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        for row in reader:
            level = get_level(row)
            if level not in ALLOWED_LEVELS:
                continue

            # نقبل فقط Grammar
            if not is_grammar_skill(row):
                continue

            # إذا موجود validated لازم يكون true
            if not is_validated(row):
                continue

            q_text = (row.get("question") or "").strip()
            if not q_text:
                continue

            correct = get_correct_option(row)
            if not correct:
                continue

            sentence = build_sentence_from_mcq(q_text, correct)

            tokens = tokenize(sentence)
            if len(tokens) < 2:
                continue

            raw_id = (row.get("id") or "").strip()
            question_id = f"BS_{language_code}_{raw_id}" if raw_id else f"BS_{language_code}_{count}"

            doc = {
                "question_id": question_id,
                "game_type": "build_sentence",
                "language_code": language_code,
                "cefr_level": level,
                "prompt": "Arrange the words to form a correct sentence:",
                "correct_sentence": tokens_to_sentence(tokens),
                "tokens": tokens,
                "source": row.get("source"),
                "skill": (row.get("skill") or "").strip().title(),
            }

            col.update_one({"question_id": question_id}, {"$set": doc}, upsert=True)
            count += 1

    print(f"Imported/Upserted: {count} build-sentence items for {language_code}")


if __name__ == "__main__":
    main()