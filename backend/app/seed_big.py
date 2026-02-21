# # seed_big_en_db.py
# from datetime import datetime, timedelta
# from database import messages_collection, users_collection, daily_challenges_collection
#
# USER_ID = "26"
# PARTNER_ID = "23"
#
# def iso(dt: datetime) -> str:
#     return dt.isoformat()
#
# def run():
#     # تنظيف بيانات قديمة لنفس المستخدم
#     messages_collection.delete_many({"sender_id": USER_ID})
#     users_collection.delete_many({"user_id": USER_ID})
#     daily_challenges_collection.delete_many({"user_id": USER_ID})
#
#     now = datetime.now()
#     yesterday = now.date() - timedelta(days=1)
#
#     base = datetime.combine(yesterday, datetime.min.time()) + timedelta(hours=10)
#
#     def t(mins: int) -> datetime:
#         return base + timedelta(minutes=mins)
#
#     # ------------------------------------------------------------
#     # BIG English dataset (yesterday) with MANY mistakes
#     # Covers: grammar, spelling, punctuation, word_choice
#     # + some correct messages that should NOT be counted.
#     # ------------------------------------------------------------
#     messages = [
#
#         # 1) Grammar: past tense
#         {
#             "sender_id": USER_ID,
#             "receiver_id": PARTNER_ID,
#             "language": "en",
#             "text": "She go to school yesterday",
#             "original_message": "She go to school yesterday",
#             "corrected_message": "She went to school yesterday.",
#             "grammar_errors": [
#                 {"word": "go", "replacement": "went", "type": "grammar", "message": "Past tense required."}
#             ],
#             "spelling_errors": [],
#             "punctuation_errors": [
#                 {"word": "", "replacement": ".", "type": "punctuation", "message": "Missing period."}
#             ],
#             "word_choice_errors": [],
#             "has_errors": True,
#             "created_at": iso(t(0)),
#         },
#
#         # 2) Word choice: preposition
#         {
#             "sender_id": USER_ID,
#             "receiver_id": PARTNER_ID,
#             "language": "en",
#             "text": "I am interested on learning English",
#             "original_message": "I am interested on learning English",
#             "corrected_message": "I am interested in learning English.",
#             "grammar_errors": [],
#             "spelling_errors": [],
#             "punctuation_errors": [
#                 {"word": "", "replacement": ".", "type": "punctuation", "message": "Missing period."}
#             ],
#             "word_choice_errors": [
#                 {"word": "on", "replacement": "in", "type": "word_choice", "message": "Wrong preposition for 'interested'."}
#             ],
#             "has_errors": True,
#             "created_at": iso(t(12)),
#         },
#
#         # 3) Spelling: definitely
#         {
#             "sender_id": USER_ID,
#             "receiver_id": PARTNER_ID,
#             "language": "en",
#             "text": "I will definitly join the meeting",
#             "original_message": "I will definitly join the meeting",
#             "corrected_message": "I will definitely join the meeting.",
#             "grammar_errors": [],
#             "spelling_errors": [
#                 {"word": "definitly", "replacement": "definitely", "type": "spelling", "message": "Spelling correction."}
#             ],
#             "punctuation_errors": [
#                 {"word": "", "replacement": ".", "type": "punctuation", "message": "Missing period."}
#             ],
#             "word_choice_errors": [],
#             "has_errors": True,
#             "created_at": iso(t(25)),
#         },
#
#         # 4) Punctuation: missing comma + question mark
#         {
#             "sender_id": USER_ID,
#             "receiver_id": PARTNER_ID,
#             "language": "en",
#             "text": "However I dont think it is a good idea",
#             "original_message": "However I dont think it is a good idea",
#             "corrected_message": "However, I don't think it is a good idea.",
#             "grammar_errors": [
#                 {"word": "dont", "replacement": "don't", "type": "grammar", "message": "Contraction needs an apostrophe."}
#             ],
#             "spelling_errors": [],
#             "punctuation_errors": [
#                 {"word": "However", "replacement": "However,", "type": "punctuation", "message": "Comma after introductory word."},
#                 {"word": "", "replacement": ".", "type": "punctuation", "message": "Missing period."}
#             ],
#             "word_choice_errors": [],
#             "has_errors": True,
#             "created_at": iso(t(40)),
#         },
#
#         # 5) Grammar: subject-verb agreement
#         {
#             "sender_id": USER_ID,
#             "receiver_id": PARTNER_ID,
#             "language": "en",
#             "text": "My friend have two cats",
#             "original_message": "My friend have two cats",
#             "corrected_message": "My friend has two cats.",
#             "grammar_errors": [
#                 {"word": "have", "replacement": "has", "type": "grammar", "message": "Subject-verb agreement."}
#             ],
#             "spelling_errors": [],
#             "punctuation_errors": [
#                 {"word": "", "replacement": ".", "type": "punctuation", "message": "Missing period."}
#             ],
#             "word_choice_errors": [],
#             "has_errors": True,
#             "created_at": iso(t(58)),
#         },
#
#         # 6) Word choice: say/tell
#         {
#             "sender_id": USER_ID,
#             "receiver_id": PARTNER_ID,
#             "language": "en",
#             "text": "He said me that he will call later",
#             "original_message": "He said me that he will call later",
#             "corrected_message": "He told me that he would call later.",
#             "grammar_errors": [
#                 {"word": "will", "replacement": "would", "type": "grammar", "message": "Backshift in reported speech."}
#             ],
#             "spelling_errors": [],
#             "punctuation_errors": [
#                 {"word": "", "replacement": ".", "type": "punctuation", "message": "Missing period."}
#             ],
#             "word_choice_errors": [
#                 {"word": "said", "replacement": "told", "type": "word_choice", "message": "Use 'told' with an object."}
#             ],
#             "has_errors": True,
#             "created_at": iso(t(73)),
#         },
#
#         # 7) Spelling: receive
#         {
#             "sender_id": USER_ID,
#             "receiver_id": PARTNER_ID,
#             "language": "en",
#             "text": "Did you recieve my email",
#             "original_message": "Did you recieve my email",
#             "corrected_message": "Did you receive my email?",
#             "grammar_errors": [],
#             "spelling_errors": [
#                 {"word": "recieve", "replacement": "receive", "type": "spelling", "message": "Spelling correction."}
#             ],
#             "punctuation_errors": [
#                 {"word": "", "replacement": "?", "type": "punctuation", "message": "Missing question mark."}
#             ],
#             "word_choice_errors": [],
#             "has_errors": True,
#             "created_at": iso(t(90)),
#         },
#
#         # 8) Grammar + punctuation: article + apostrophe + period
#         {
#             "sender_id": USER_ID,
#             "receiver_id": PARTNER_ID,
#             "language": "en",
#             "text": "Its a useful information",
#             "original_message": "Its a useful information",
#             "corrected_message": "It's useful information.",
#             "grammar_errors": [
#                 {"word": "Its", "replacement": "It's", "type": "grammar", "message": "Use apostrophe for 'it is'."}
#             ],
#             "spelling_errors": [],
#             "punctuation_errors": [
#                 {"word": "", "replacement": ".", "type": "punctuation", "message": "Missing period."}
#             ],
#             "word_choice_errors": [
#                 {"word": "a", "replacement": "", "type": "word_choice", "message": "Uncountable noun: 'information' doesn’t take 'a'."}
#             ],
#             "has_errors": True,
#             "created_at": iso(t(110)),
#         },
#
#         # 9) Word choice: do/make
#         {
#             "sender_id": USER_ID,
#             "receiver_id": PARTNER_ID,
#             "language": "en",
#             "text": "I did a mistake in the report",
#             "original_message": "I did a mistake in the report",
#             "corrected_message": "I made a mistake in the report.",
#             "grammar_errors": [],
#             "spelling_errors": [],
#             "punctuation_errors": [
#                 {"word": "", "replacement": ".", "type": "punctuation", "message": "Missing period."}
#             ],
#             "word_choice_errors": [
#                 {"word": "did", "replacement": "made", "type": "word_choice", "message": "Collocation: 'make a mistake'."}
#             ],
#             "has_errors": True,
#             "created_at": iso(t(130)),
#         },
#
#         # 10) Grammar: comparative
#         {
#             "sender_id": USER_ID,
#             "receiver_id": PARTNER_ID,
#             "language": "en",
#             "text": "This task is more easy than the last one",
#             "original_message": "This task is more easy than the last one",
#             "corrected_message": "This task is easier than the last one.",
#             "grammar_errors": [
#                 {"word": "more easy", "replacement": "easier", "type": "grammar", "message": "Use comparative form."}
#             ],
#             "spelling_errors": [],
#             "punctuation_errors": [
#                 {"word": "", "replacement": ".", "type": "punctuation", "message": "Missing period."}
#             ],
#             "word_choice_errors": [],
#             "has_errors": True,
#             "created_at": iso(t(150)),
#         },
#
#         # ---- Correct messages (should NOT count)
#         {
#             "sender_id": USER_ID,
#             "receiver_id": PARTNER_ID,
#             "language": "en",
#             "text": "She went to school yesterday.",
#             "original_message": "She went to school yesterday.",
#             "corrected_message": "She went to school yesterday.",
#             "grammar_errors": [],
#             "spelling_errors": [],
#             "punctuation_errors": [],
#             "word_choice_errors": [],
#             "has_errors": False,
#             "created_at": iso(t(170)),
#         },
#         {
#             "sender_id": USER_ID,
#             "receiver_id": PARTNER_ID,
#             "language": "en",
#             "text": "I am interested in learning English.",
#             "original_message": "I am interested in learning English.",
#             "corrected_message": "I am interested in learning English.",
#             "grammar_errors": [],
#             "spelling_errors": [],
#             "punctuation_errors": [],
#             "word_choice_errors": [],
#             "has_errors": False,
#             "created_at": iso(t(180)),
#         },
#     ]
#
#     messages_collection.insert_many(messages)
#
#     # user doc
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
#     print("BIG English seed inserted successfully ✅")
#     print("- You should now get a full 6-question Daily Challenge (English only).")
#
# if __name__ == "__main__":
#     run()
