# # seed_ar.py
# from datetime import datetime, timedelta
# from database import messages_collection, users_collection, daily_challenges_collection
#
# USER_ID = "26"
#
# def iso(dt: datetime) -> str:
#     return dt.isoformat()
#
# def run():
#     # تنظيف أي بيانات قديمة
#     messages_collection.delete_many({"sender_id": USER_ID})
#     users_collection.delete_many({"user_id": USER_ID})
#     daily_challenges_collection.delete_many({"user_id": USER_ID})
#
#     now = datetime.now()
#     yesterday = now.date() - timedelta(days=1)
#
#     t1 = datetime.combine(yesterday, datetime.min.time()) + timedelta(hours=9)
#     t2 = datetime.combine(yesterday, datetime.min.time()) + timedelta(hours=13)
#     t3 = datetime.combine(yesterday, datetime.min.time()) + timedelta(hours=17)
#
#     messages = [
#         # -------------------------
#         # Grammar error (agreement)
#         # -------------------------
#         {
#             "sender_id": USER_ID,
#             "receiver_id": "23",
#             "language": "ar",
#             "text": "الطلاب يدرس في الجامعة",
#             "original_message": "الطلاب يدرس في الجامعة",
#             "corrected_message": "الطلاب يدرسون في الجامعة.",
#             "grammar_errors": [
#                 {
#                     "word": "يدرس",
#                     "replacement": "يدرسون",
#                     "type": "grammar",
#                     "message": "عدم تطابق الفعل مع الفاعل (جمع)."
#                 }
#             ],
#             "spelling_errors": [],
#             "punctuation_errors": [],
#             "word_choice_errors": [],
#             "has_errors": True,
#             "created_at": iso(t1),
#         },
#
#         # -------------------------
#         # Word choice error (preposition)
#         # -------------------------
#         {
#             "sender_id": USER_ID,
#             "receiver_id": "23",
#             "language": "ar",
#             "text": "أنا مهتم في تعلم اللغة الإنجليزية",
#             "original_message": "أنا مهتم في تعلم اللغة الإنجليزية",
#             "corrected_message": "أنا مهتم بتعلم اللغة الإنجليزية.",
#             "grammar_errors": [],
#             "spelling_errors": [],
#             "punctuation_errors": [],
#             "word_choice_errors": [
#                 {
#                     "word": "في",
#                     "replacement": "ب",
#                     "type": "word_choice",
#                     "message": "حرف الجر غير مناسب هنا."
#                 }
#             ],
#             "has_errors": True,
#             "created_at": iso(t2),
#         },
#
#         # -------------------------
#         # Spelling error
#         # -------------------------
#         {
#             "sender_id": USER_ID,
#             "receiver_id": "23",
#             "language": "ar",
#             "text": "أنا أحب التعلُم كثيرآ",
#             "original_message": "أنا أحب التعلُم كثيرآ",
#             "corrected_message": "أنا أحب التعلّم كثيرًا.",
#             "grammar_errors": [],
#             "spelling_errors": [
#                 {
#                     "word": "كثيرآ",
#                     "replacement": "كثيرًا",
#                     "type": "spelling",
#                     "message": "كتابة التنوين بشكل صحيح."
#                 }
#             ],
#             "punctuation_errors": [],
#             "word_choice_errors": [],
#             "has_errors": True,
#             "created_at": iso(t3),
#         },
#
#         # -------------------------
#         # Correct message (ignored)
#         # -------------------------
#         {
#             "sender_id": USER_ID,
#             "receiver_id": "23",
#             "language": "ar",
#             "text": "أنا مهتم بتعلم اللغة الإنجليزية.",
#             "original_message": "أنا مهتم بتعلم اللغة الإنجليزية.",
#             "corrected_message": "أنا مهتم بتعلم اللغة الإنجليزية.",
#             "grammar_errors": [],
#             "spelling_errors": [],
#             "punctuation_errors": [],
#             "word_choice_errors": [],
#             "has_errors": False,
#             "created_at": iso(t3 + timedelta(minutes=30)),
#         },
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
#         "created_at": datetime.utcnow().isoformat(),
#     })
#
#     print("✅ Arabic seed inserted successfully")
#
# if __name__ == "__main__":
#     run()
