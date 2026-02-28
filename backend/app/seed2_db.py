# # seed2_db.py
# from datetime import datetime, timedelta, time
# from zoneinfo import ZoneInfo
# import random
#
# from database import messages_collection, users_collection, daily_challenges_collection
#
# TZ = ZoneInfo("Asia/Hebron")
# USER_ID = "26"
#
# def iso(dt: datetime) -> str:
#     return dt.isoformat()
#
# def day_str(d):
#     return d.isoformat()
#
# def run():
#     # تنظيف أي بيانات قديمة لنفس المستخدم
#     messages_collection.delete_many({"sender_id": USER_ID})
#     users_collection.delete_many({"user_id": USER_ID})
#     daily_challenges_collection.delete_many({"user_id": USER_ID})
#
#     now = datetime.now(TZ)
#     today = now.date()
#     yesterday = today - timedelta(days=1)
#
#     # -------------------------
#     # 1) Seed messages (أخطاء أمس) - عشان /today يولّد أسئلة
#     # -------------------------
#     t1 = datetime.combine(yesterday, time(10, 0), tzinfo=TZ)
#     t2 = datetime.combine(yesterday, time(14, 0), tzinfo=TZ)
#     t3 = datetime.combine(yesterday, time(18, 0), tzinfo=TZ)
#
#     messages = [
#         {
#             "sender_id": USER_ID,
#             "receiver_id": "23",
#             "language": "en",
#             "text": "She go to school yesterday",
#             "original_message": "She go to school yesterday",
#             "corrected_message": "She went to school yesterday.",
#             "grammar_errors": [{"word": "go", "replacement": "went", "type": "grammar", "message": "Past tense required."}],
#             "spelling_errors": [],
#             "punctuation_errors": [],
#             "word_choice_errors": [],
#             "has_errors": True,
#             "created_at": iso(t1)
#         },
#         {
#             "sender_id": USER_ID,
#             "receiver_id": "23",
#             "language": "ar",
#             "text": "انا مهتم في تعلم اللغة الانجليزية",
#             "original_message": "انا مهتم في تعلم اللغة الانجليزية",
#             "corrected_message": "أنا مهتم بتعلم اللغة الإنجليزية.",
#             "grammar_errors": [],
#             "spelling_errors": [],
#             "punctuation_errors": [],
#             "word_choice_errors": [{"word": "في", "replacement": "ب", "type": "word_choice", "message": "Incorrect preposition."}],
#             "has_errors": True,
#             "created_at": iso(t2)
#         },
#         {
#             "sender_id": USER_ID,
#             "receiver_id": "23",
#             "language": "fr",
#             "text": "Je suis interesé par apprendre le français",
#             "original_message": "Je suis interesé par apprendre le français",
#             "corrected_message": "Je suis intéressé par apprendre le français.",
#             "grammar_errors": [],
#             "spelling_errors": [{"word": "interesé", "replacement": "intéressé", "type": "spelling", "message": "Accent missing."}],
#             "punctuation_errors": [],
#             "word_choice_errors": [],
#             "has_errors": True,
#             "created_at": iso(t3)
#         },
#         # رسالة صحيحة (ما لازم تنحسب)
#         {
#             "sender_id": USER_ID,
#             "receiver_id": "23",
#             "language": "en",
#             "text": "She went to school yesterday.",
#             "original_message": "She went to school yesterday.",
#             "corrected_message": "She went to school yesterday.",
#             "grammar_errors": [],
#             "spelling_errors": [],
#             "punctuation_errors": [],
#             "word_choice_errors": [],
#             "has_errors": False,
#             "created_at": iso(t3 + timedelta(minutes=30))
#         }
#     ]
#     messages_collection.insert_many(messages)
#
#     # -------------------------
#     # 2) Seed user
#     # -------------------------
#     users_collection.insert_one({
#         "user_id": USER_ID,
#         "points": 120,
#         "streak": 3,
#         "last_challenge_date": (today - timedelta(days=1)).isoformat(),
#         "unseen_bank": { "grammar_errors": [], "spelling_errors": [], "punctuation_errors": [], "word_choice_errors": [] },
#         "seen_bank":   { "grammar_errors": [], "spelling_errors": [], "punctuation_errors": [], "word_choice_errors": [] },
#         "created_at": datetime.utcnow().isoformat()
#     })
#
#     # -------------------------
#     # 3) Seed calendar challenges (آخر 90 يوم)
#     # -------------------------
#     start = today - timedelta(days=90)
#
#     def end_of_day_iso(d):
#         return datetime.combine(d, time(23, 59, 59), tzinfo=TZ).isoformat()
#
#     # أسئلة وهمية بسيطة فقط عشان الكالندر/الـ UI (الـ /today الحقيقي يولّد أسئلة من messages)
#     dummy_questions = [
#         {
#             "question_id": "q1",
#             "question_type": "mcq_word",
#             "language": "en",
#             "prompt": "Choose the correct past tense of 'go':",
#             "options": ["goed", "went", "goes", "going"],
#             "correct_answer": "went",
#         },
#         {
#             "question_id": "q2",
#             "question_type": "fill_blank",
#             "language": "en",
#             "prompt": "Fill the blank: She ___ to school yesterday.",
#             "options": None,
#             "correct_answer": "went",
#         },
#     ]
#
#     docs = []
#     random.seed(7)
#
#     for i in range(91):
#         d = start + timedelta(days=i)
#         d_str = day_str(d)
#
#         # خلي اليوم active (عشان Start)
#         if d == today:
#             status = "active"
#         else:
#             # وزّعي statuses بشكل واقعي
#             r = random.random()
#             if r < 0.55:
#                 status = "completed"
#             elif r < 0.75:
#                 status = "missed"
#             elif r < 0.90:
#                 status = "empty"
#             else:
#                 status = "completed"
#
#         # progress حسب status
#         if status == "completed":
#             answers = [
#                 {"question_id": "q1", "attempts": 1, "is_correct": True,  "earned_points": 10, "locked": True, "last_answer": "went"},
#                 {"question_id": "q2", "attempts": 2, "is_correct": True,  "earned_points": 5,  "locked": True, "last_answer": "went"},
#             ]
#             score = 2
#             questions = dummy_questions
#             completed_at = datetime.utcnow().isoformat()
#             missed_at = None
#         elif status == "missed":
#             answers = []
#             score = 0
#             questions = dummy_questions
#             completed_at = None
#             missed_at = datetime.utcnow().isoformat()
#         elif status == "active":
#             answers = []
#             score = 0
#             questions = dummy_questions  # وجودها يخلي total يظهر
#             completed_at = None
#             missed_at = None
#         else:  # empty
#             answers = []
#             score = 0
#             questions = []
#             completed_at = None
#             missed_at = None
#
#         docs.append({
#             "user_id": USER_ID,
#             "challenge_date": d_str,
#             "source_date": (d - timedelta(days=1)).isoformat(),
#             "timezone": "Asia/Hebron",
#             "status": status,
#             "created_at": datetime.utcnow().isoformat(),
#             "expires_at": end_of_day_iso(d),
#             "questions": questions,
#             "progress": {"answers": answers, "score": score},
#             "completed_at": completed_at,
#             "missed_at": missed_at,
#         })
#
#     if docs:
#         daily_challenges_collection.insert_many(docs)
#
#     print("Seed data inserted successfully ✅")
#     print(f"- Inserted messages: {len(messages)}")
#     print(f"- Inserted challenges (calendar): {len(docs)}")
#
# if __name__ == "__main__":
#     run()
