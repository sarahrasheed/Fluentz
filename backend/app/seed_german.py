# # seed_de.py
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
#         # Grammar error (verb conjugation)
#         # -------------------------
#         {
#             "sender_id": USER_ID,
#             "receiver_id": "23",
#             "language": "de",
#             "text": "Ich gehen gestern zur Schule",
#             "original_message": "Ich gehen gestern zur Schule",
#             "corrected_message": "Ich ging gestern zur Schule.",
#             "grammar_errors": [
#                 {
#                     "word": "gehen",
#                     "replacement": "ging",
#                     "type": "grammar",
#                     "message": "Falsche Verbform (Präteritum)."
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
#         # Spelling error (umlaut / spelling)
#         # -------------------------
#         {
#             "sender_id": USER_ID,
#             "receiver_id": "23",
#             "language": "de",
#             "text": "Ich mochte heute Kaffee trinken",
#             "original_message": "Ich mochte heute Kaffee trinken",
#             "corrected_message": "Ich möchte heute Kaffee trinken.",
#             "grammar_errors": [],
#             "spelling_errors": [
#                 {
#                     "word": "mochte",
#                     "replacement": "möchte",
#                     "type": "spelling",
#                     "message": "Umlaut fehlt."
#                 }
#             ],
#             "punctuation_errors": [],
#             "word_choice_errors": [],
#             "has_errors": True,
#             "created_at": iso(t2),
#         },
#
#         # -------------------------
#         # Word choice error (wrong preposition)
#         # -------------------------
#         {
#             "sender_id": USER_ID,
#             "receiver_id": "23",
#             "language": "de",
#             "text": "Ich interessiere mich für Deutsch lernen",
#             "original_message": "Ich interessiere mich für Deutsch lernen",
#             "corrected_message": "Ich interessiere mich dafür, Deutsch zu lernen.",
#             "grammar_errors": [],
#             "spelling_errors": [],
#             "punctuation_errors": [],
#             "word_choice_errors": [
#                 {
#                     "word": "für",
#                     "replacement": "dafür, ... zu",
#                     "type": "word_choice",
#                     "message": "Unpassende Konstruktion/Präposition."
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
#             "language": "de",
#             "text": "Ich ging gestern zur Schule.",
#             "original_message": "Ich ging gestern zur Schule.",
#             "corrected_message": "Ich ging gestern zur Schule.",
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
#     print("✅ German seed inserted successfully")
#
# if __name__ == "__main__":
#     run()
