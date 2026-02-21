# # seed_fr.py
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
#             "language": "fr",
#             "text": "Elle aller à l'école hier",
#             "original_message": "Elle aller à l'école hier",
#             "corrected_message": "Elle est allée à l'école hier.",
#             "grammar_errors": [
#                 {
#                     "word": "aller",
#                     "replacement": "est allée",
#                     "type": "grammar",
#                     "message": "Temps/auxiliaire incorrect (passé composé)."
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
#             "language": "fr",
#             "text": "Je suis tres content aujourd'hui",
#             "original_message": "Je suis tres content aujourd'hui",
#             "corrected_message": "Je suis très content aujourd'hui.",
#             "grammar_errors": [],
#             "spelling_errors": [
#                 {
#                     "word": "tres",
#                     "replacement": "très",
#                     "type": "spelling",
#                     "message": "Accent manquant."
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
#             "language": "fr",
#             "text": "Je m'intéresse en apprendre le français",
#             "original_message": "Je m'intéresse en apprendre le français",
#             "corrected_message": "Je m'intéresse à apprendre le français.",
#             "grammar_errors": [],
#             "spelling_errors": [],
#             "punctuation_errors": [],
#             "word_choice_errors": [
#                 {
#                     "word": "en",
#                     "replacement": "à",
#                     "type": "word_choice",
#                     "message": "Préposition incorrecte."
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
#             "language": "fr",
#             "text": "Je m'intéresse à apprendre le français.",
#             "original_message": "Je m'intéresse à apprendre le français.",
#             "corrected_message": "Je m'intéresse à apprendre le français.",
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
#     print("✅ French seed inserted successfully")
#
# if __name__ == "__main__":
#     run()
