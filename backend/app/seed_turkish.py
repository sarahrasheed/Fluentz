# # seed_tr.py
# #from datetime import datetime, timedelta
# #from database import messages_collection, users_collection, daily_challenges_collection
#
# #USER_ID = "26"
#
# #def iso(dt: datetime) -> str:
#     return dt.isoformat()
#
# #def run():
#  #   # تنظيف أي بيانات قديمة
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
#         # Grammar error (tense/person agreement)
#         # -------------------------
#         {
#             "sender_id": USER_ID,
#             "receiver_id": "23",
#             "language": "tr",
#             "text": "Dün okula git",
#             "original_message": "Dün okula git",
#             "corrected_message": "Dün okula gittim.",
#             "grammar_errors": [
#                 {
#                     "word": "git",
#                     "replacement": "gittim",
#                     "type": "grammar",
#                     "message": "Fiil çekimi yanlış (geçmiş zaman + kişi eki)."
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
#         # Spelling error (Turkish diacritics)
#         # -------------------------
#         {
#             "sender_id": USER_ID,
#             "receiver_id": "23",
#             "language": "tr",
#             "text": "Bugun kahve icmek istiyorum",
#             "original_message": "Bugun kahve icmek istiyorum",
#             "corrected_message": "Bugün kahve içmek istiyorum.",
#             "grammar_errors": [],
#             "spelling_errors": [
#                 {
#                     "word": "Bugun",
#                     "replacement": "Bugün",
#                     "type": "spelling",
#                     "message": "Türkçe karakter eksik (ü)."
#                 },
#                 {
#                     "word": "icmek",
#                     "replacement": "içmek",
#                     "type": "spelling",
#                     "message": "Türkçe karakter eksik (ç)."
#                 }
#             ],
#             "punctuation_errors": [],
#             "word_choice_errors": [],
#             "has_errors": True,
#             "created_at": iso(t2),
#         },
#
#         # -------------------------
#         # Word choice error (wrong postposition/preposition usage)
#         # -------------------------
#         {
#             "sender_id": USER_ID,
#             "receiver_id": "23",
#             "language": "tr",
#             "text": "İngilizce öğrenmek ile ilgileniyorum",
#             "original_message": "İngilizce öğrenmek ile ilgileniyorum",
#             "corrected_message": "İngilizce öğrenmekle ilgileniyorum.",
#             "grammar_errors": [],
#             "spelling_errors": [],
#             "punctuation_errors": [],
#             "word_choice_errors": [
#                 {
#                     "word": "ile",
#                     "replacement": "-le/-la",
#                     "type": "word_choice",
#                     "message": "Daha doğal kullanım: bitişik ek (-le/-la)."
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
#             "language": "tr",
#             "text": "Dün okula gittim.",
#             "original_message": "Dün okula gittim.",
#             "corrected_message": "Dün okula gittim.",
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
#     print("✅ Turkish seed inserted successfully")
#
# if __name__ == "__main__":
#     run()
