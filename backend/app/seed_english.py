# # seed_en_only.py
# from datetime import datetime, timedelta
# from database import messages_collection, users_collection, daily_challenges_collection
#
# USER_ID = "26"
#
# def iso(dt: datetime) -> str:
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
#         # 1️⃣ Grammar error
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
#         # 2️⃣ Spelling error
#         {
#             "sender_id": USER_ID,
#             "receiver_id": "23",
#             "language": "en",
#             "text": "I am realy interested in learning English",
#             "original_message": "I am realy interested in learning English",
#             "corrected_message": "I am really interested in learning English.",
#             "grammar_errors": [],
#             "spelling_errors": [
#                 {
#                     "word": "realy",
#                     "replacement": "really",
#                     "type": "spelling",
#                     "message": "Misspelled word."
#                 }
#             ],
#             "punctuation_errors": [],
#             "word_choice_errors": [],
#             "has_errors": True,
#             "created_at": iso(t2)
#         },
#
#         # 3️⃣ Word choice error
#         {
#             "sender_id": USER_ID,
#             "receiver_id": "23",
#             "language": "en",
#             "text": "I am interested on learning new languages",
#             "original_message": "I am interested on learning new languages",
#             "corrected_message": "I am interested in learning new languages.",
#             "grammar_errors": [],
#             "spelling_errors": [],
#             "punctuation_errors": [],
#             "word_choice_errors": [
#                 {
#                     "word": "on",
#                     "replacement": "in",
#                     "type": "word_choice",
#                     "message": "Incorrect preposition."
#                 }
#             ],
#             "has_errors": True,
#             "created_at": iso(t3)
#         },
#
#         # 4️⃣ Correct message (should NOT be counted)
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
#     print("English-only seed data inserted successfully ✅")
#
# if __name__ == "__main__":
#     run()
