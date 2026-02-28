# # seed_es.py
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
#         # Grammar error (verb agreement)
#         # -------------------------
#         {
#             "sender_id": USER_ID,
#             "receiver_id": "23",
#             "language": "es",
#             "text": "Ella ir a la escuela ayer",
#             "original_message": "Ella ir a la escuela ayer",
#             "corrected_message": "Ella fue a la escuela ayer.",
#             "grammar_errors": [
#                 {
#                     "word": "ir",
#                     "replacement": "fue",
#                     "type": "grammar",
#                     "message": "Tiempo verbal incorrecto (pretérito)."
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
#         # Spelling error (accent)
#         # -------------------------
#         {
#             "sender_id": USER_ID,
#             "receiver_id": "23",
#             "language": "es",
#             "text": "Estoy muy feliz hoy porque es sabado",
#             "original_message": "Estoy muy feliz hoy porque es sabado",
#             "corrected_message": "Estoy muy feliz hoy porque es sábado.",
#             "grammar_errors": [],
#             "spelling_errors": [
#                 {
#                     "word": "sabado",
#                     "replacement": "sábado",
#                     "type": "spelling",
#                     "message": "Falta tilde."
#                 }
#             ],
#             "punctuation_errors": [],
#             "word_choice_errors": [],
#             "has_errors": True,
#             "created_at": iso(t2),
#         },
#
#         # -------------------------
#         # Word choice error (preposition)
#         # -------------------------
#         {
#             "sender_id": USER_ID,
#             "receiver_id": "23",
#             "language": "es",
#             "text": "Estoy interesado en aprender el español",
#             "original_message": "Estoy interesado en aprender el español",
#             "corrected_message": "Estoy interesado en aprender español.",
#             "grammar_errors": [],
#             "spelling_errors": [],
#             "punctuation_errors": [],
#             "word_choice_errors": [
#                 {
#                     "word": "en",
#                     "replacement": "(remove)",
#                     "type": "word_choice",
#                     "message": "Preposición innecesaria en esta estructura."
#                 }
#             ],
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
#             "language": "es",
#             "text": "Ella fue a la escuela ayer.",
#             "original_message": "Ella fue a la escuela ayer.",
#             "corrected_message": "Ella fue a la escuela ayer.",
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
#     print("✅ Spanish seed inserted successfully")
#
# if __name__ == "__main__":
#     run()
