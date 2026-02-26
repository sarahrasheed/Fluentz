# # seed1_db.py
# from datetime import datetime, timedelta
# from database import messages_collection, users_collection, daily_challenges_collection
#
# USER_ID = "26"
#
# def iso(dt: datetime) -> str:
#
#     return dt.isoformat()
#
# def run():
#     # تنظيف أي بيانات قديمة لنفس المستخدم
#     messages_collection.delete_many({"sender_id": USER_ID})
#     users_collection.delete_many({"user_id": USER_ID})
#     daily_challenges_collection.delete_many({"user_id": USER_ID})
#
#     now = datetime.now()
#     yesterday = now.date() - timedelta(days=1)
#
#     t1 = datetime.combine(yesterday, datetime.min.time()) + timedelta(hours=10)
#     t2 = datetime.combine(yesterday, datetime.min.time()) + timedelta(hours=14)
#     t3 = datetime.combine(yesterday, datetime.min.time()) + timedelta(hours=18)
#
#     messages = [
#         # English - grammar
#         {
#             "sender_id": USER_ID,
#             "receiver_id": "23",
#             "language": "en",
#             "text": "She go to school yesterday",
#             "original_message": "She go to school yesterday",
#             "corrected_message": "She went to school yesterday.",
#             "grammar_errors": [
#                 {
#                     "word": "go",
#                     "replacement": "went",
#                     "type": "grammar",
#                     "message": "Past tense required."
#                 }
#             ],
#             "spelling_errors": [],
#             "punctuation_errors": [],
#             "word_choice_errors": [],
#             "has_errors": True,
#             "created_at": iso(t1)
#         },
#
#         # Arabic - word choice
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
#             "word_choice_errors": [
#                 {
#                     "word": "في",
#                     "replacement": "ب",
#                     "type": "word_choice",
#                     "message": "Incorrect preposition."
#                 }
#             ],
#             "has_errors": True,
#             "created_at": iso(t2)
#         },
#
#         # French - spelling
#         {
#             "sender_id": USER_ID,
#             "receiver_id": "23",
#             "language": "fr",
#             "text": "Je suis interesé par apprendre le français",
#             "original_message": "Je suis interesé par apprendre le français",
#             "corrected_message": "Je suis intéressé par apprendre le français.",
#             "grammar_errors": [],
#             "spelling_errors": [
#                 {
#                     "word": "interesé",
#                     "replacement": "intéressé",
#                     "type": "spelling",
#                     "message": "Accent missing."
#                 }
#             ],
#             "punctuation_errors": [],
#             "word_choice_errors": [],
#             "has_errors": True,
#             "created_at": iso(t3)
#         },
#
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
#
#     messages_collection.insert_many(messages)
#
#     users_collection.insert_one({
#         "user_id": USER_ID,
#         "points": 0,
#         "streak": 0,
#         "last_challenge_date": None,
#         "unseen_bank": {
#             "grammar_errors": [],
#             "spelling_errors": [],
#             "punctuation_errors": [],
#             "word_choice_errors": []
#         },
#         "seen_bank": {
#             "grammar_errors": [],
#             "spelling_errors": [],
#             "punctuation_errors": [],
#             "word_choice_errors": []
#         },
#         "created_at": datetime.utcnow().isoformat()
#     })
#
#     print("Seed data inserted successfully ✅")
#
# if __name__ == "__main__":
#     run()
