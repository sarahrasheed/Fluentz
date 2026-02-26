# generator.py
import hashlib
from collections import defaultdict
from typing import Any, Dict, List, Optional, Set, Tuple

ERROR_TYPES = ["grammar_errors", "spelling_errors", "punctuation_errors", "word_choice_errors"]
SUPPORTED_LANGS = {"en", "ar", "fr", "es", "de", "tr"}

PROMPTS = {
    "en": {
        "mcq_sentence": "Choose the correct sentence:",
        "mcq_word": "Choose the correct answer:\n{s}",
        "fill_blank": "Fix the highlighted word:\n{s}",
    },
    "ar": {
        "mcq_sentence": "اختر الجملة الصحيحة:",
        "mcq_word": "اختر الإجابة الصحيحة:\n{s}",
        "fill_blank": "املأ الفراغ:\n{s}",
    },
    "fr": {
        "mcq_sentence": "Choisissez la phrase correcte :",
        "mcq_word": "Choisissez la bonne réponse :\n{s}",
        "fill_blank": "Complétez le blanc :\n{s}",
    },
    "es": {
        "mcq_sentence": "Elige la oración correcta:",
        "mcq_word": "Elige la respuesta correcta:\n{s}",
        "fill_blank": "Completa el espacio en blanco:\n{s}",
    },
    "de": {
        "mcq_sentence": "Wähle den korrekten Satz:",
        "mcq_word": "Wähle die richtige Antwort:\n{s}",
        "fill_blank": "Fülle die Lücke aus:\n{s}",
    },
    "tr": {
        "mcq_sentence": "Doğru cümleyi seçin:",
        "mcq_word": "Doğru cevabı seçin:\n{s}",
        "fill_blank": "Boşluğu doldurun:\n{s}",
    },
}

def _lang_norm(lang: Optional[str]) -> str:
    lang = (lang or "en").strip().lower()
    return lang if lang in SUPPORTED_LANGS else "en"

def _pack(lang: str) -> Dict[str, str]:
    return PROMPTS.get(_lang_norm(lang), PROMPTS["en"])

def _uid(*parts: str) -> str:
    raw = "|".join(parts).encode("utf-8")
    return hashlib.sha1(raw).hexdigest()[:16]

def _blank_sentence(original: str, wrong_word: str) -> str:
    if not original:
        return "_____"
    if wrong_word and wrong_word in original:
        return original.replace(wrong_word, "_____", 1)  # only first occurrence
    return original + "\n_____"

def _highlight_wrong_word(original: str, wrong_word: str) -> str:
    """
    Show the original sentence but highlight the wrong word.
    Example: She [go] to school yesterday
    """
    if not original:
        return f"[{wrong_word}]" if wrong_word else ""

    if wrong_word and wrong_word in original:
        return original.replace(wrong_word, f"[{wrong_word}]", 1)  # first occurrence only

    # fallback if not found in original
    return original + (f"\n[{wrong_word}]" if wrong_word else "")


def normalize_for_compare(ans: str, lang: str) -> str:
    """
    Policy #3 (agreed):
    - Always strip spaces
    - English: case-insensitive
    - Arabic/French/Spanish/German/Turkish: strip only (accents matter)
    """
    lang = _lang_norm(lang)
    ans = (ans or "").strip()
    if lang == "en":
        return ans.lower()
    return ans

def is_correct_answer(user_answer: str, correct_answer: str, lang: str) -> bool:
    return normalize_for_compare(user_answer, lang) == normalize_for_compare(correct_answer, lang)

def aggregate_mistakes(messages: List[Dict[str, Any]]) -> Dict[str, List[Dict[str, Any]]]:
    """
    Build mistakes list from yesterday messages.
    A mistake is a small object we can later turn into a question.
    """
    stats = defaultdict(list)

    for msg in messages:
        msg_id = str(msg.get("_id", ""))
        lang = _lang_norm(msg.get("language"))
        original = (msg.get("original_message") or msg.get("text") or "").strip()
        corrected = (msg.get("corrected_message") or original).strip()

        for etype in ERROR_TYPES:
            arr = msg.get(etype, []) or []
            for idx, err in enumerate(arr):
                wrong = (err.get("word") or "").strip()
                correct = (err.get("replacement") or "").strip()

                # uid: stable per message+etype+idx+wrong+correct
                mid = _uid(msg_id, etype, str(idx), wrong, correct)

                stats[etype].append({
                    "uid": mid,
                    "error_type": etype,
                    "language": lang,
                    "source_message_id": msg_id,
                    "original_message": original,
                    "corrected_message": corrected,
                    "wrong_word": wrong,
                    "correct_word": correct,
                    "hint": err.get("message"),
                })

    return dict(stats)

def _stable_shuffle_two(options: List[str], seed: str) -> List[str]:
    # deterministic swap based on seed hash
    if len(options) != 2:
        return options
    h = hashlib.sha1(seed.encode("utf-8")).hexdigest()
    return options if int(h[-1], 16) % 2 == 0 else [options[1], options[0]]

def make_question(m: Dict[str, Any], qtype: str) -> Dict[str, Any]:
    """
    qtype ∈ {"fill_blank", "mcq_word", "mcq_sentence"}
    MCQ options are ALWAYS 2.
    """
    lang = _lang_norm(m.get("language"))
    pack = _pack(lang)

    wrong = (m.get("wrong_word") or "").strip()
    correct = (m.get("correct_word") or "").strip()
    original = (m.get("original_message") or "").strip()
    corrected = (m.get("corrected_message") or "").strip()

    qid = _uid("q", qtype, m["uid"])

    if qtype == "mcq_sentence":
        # ✅ حماية: إذا original == corrected ما في معنى لسؤال جملة
        if original and corrected and original.strip() == corrected.strip():
            if wrong and correct:
                return make_question(m, "mcq_word")
            return make_question(m, "fill_blank")

        options = [o for o in [original, corrected] if o]
        if len(options) < 2:
            options = [corrected or original or "", corrected or original or ""]

        options = _stable_shuffle_two(options, qid)

        return {
            "question_id": qid,
            "question_type": "mcq_sentence",
            "language": lang,
            "prompt": pack["mcq_sentence"],
            "options": options,
            "correct_answer": corrected,
            "meta": {
                "mistake_uid": m["uid"],
                "error_type": m["error_type"],
                "source_message_id": m["source_message_id"],
                "wrong_word": wrong,
                "correct_word": correct,
            },
        }

    if qtype == "mcq_word":
        s = _blank_sentence(original, wrong)
        options = [o for o in [wrong, correct] if o]
        if len(options) < 2:
            options = [correct or wrong or "", correct or wrong or ""]

        options = _stable_shuffle_two(options, qid)

        return {
            "question_id": qid,
            "question_type": "mcq_word",
            "language": lang,
            "prompt": pack["mcq_word"].format(s=s),
            "options": options,
            "correct_answer": correct,
            "meta": {
                "mistake_uid": m["uid"],
                "error_type": m["error_type"],
                "source_message_id": m["source_message_id"],
                "wrong_word": wrong,
                "correct_word": correct,
            },
        }

    # fill_blank (fix highlighted wrong word)
    s = _highlight_wrong_word(original, wrong)

    return {
        "question_id": qid,
        "question_type": "fill_blank",
        "language": lang,
        "prompt": pack["fill_blank"].format(s=s),
        "options": None,
        "correct_answer": correct,
        "meta": {
            "mistake_uid": m["uid"],
            "error_type": m["error_type"],
            "source_message_id": m["source_message_id"],
            "wrong_word": wrong,
            "correct_word": correct,
        },
    }



def _dedupe_by_uid(items: List[Dict[str, Any]]) -> List[Dict[str, Any]]:
    seen = set()
    out = []
    for it in items:
        uid = it.get("uid")
        if uid and uid not in seen:
            out.append(it)
            seen.add(uid)
    return out

def update_user_banks_with_new_mistakes(
    stats: Dict[str, List[Dict[str, Any]]],
    unseen_bank: Dict[str, List[Dict[str, Any]]],
    seen_bank: Dict[str, List[Dict[str, Any]]],
) -> Dict[str, List[Dict[str, Any]]]:
    """
    Add new mistakes from yesterday into unseen_bank (if not already in unseen or seen).
    """
    # Build existing uid sets per type
    existing_unseen = {t: {m["uid"] for m in (unseen_bank.get(t) or [])} for t in ERROR_TYPES}
    existing_seen = {t: {m["uid"] for m in (seen_bank.get(t) or [])} for t in ERROR_TYPES}

    for t in ERROR_TYPES:
        unseen_bank.setdefault(t, [])
        for m in stats.get(t, []) or []:
            uid = m["uid"]
            if uid in existing_unseen[t] or uid in existing_seen[t]:
                continue
            unseen_bank[t].append(m)
            existing_unseen[t].add(uid)

        unseen_bank[t] = _dedupe_by_uid(unseen_bank[t])

    return unseen_bank

def _pop_next(
    bank: Dict[str, List[Dict[str, Any]]],
    types_priority: List[str],
    used_uids: Set[str],
) -> Optional[Tuple[str, Dict[str, Any]]]:
    """
    Pop first available mistake in priority order (without repeating uid).
    Returns (etype, mistake) or None.
    """
    for t in types_priority:
        lst = bank.get(t) or []
        for i, m in enumerate(lst):
            if m["uid"] not in used_uids:
                # pop it
                picked = lst.pop(i)
                return t, picked
    return None

def select_six_questions(
    stats: Dict[str, List[Dict[str, Any]]],
    unseen_bank: Dict[str, List[Dict[str, Any]]],
    seen_bank: Dict[str, List[Dict[str, Any]]],
) -> Tuple[List[Dict[str, Any]], Dict[str, List[Dict[str, Any]]], Dict[str, List[Dict[str, Any]]]]:
    """
    Final selection logic (agreed):
    - 6 questions template: 2 fill_blank + 2 mcq_word + 2 mcq_sentence
    - Prefer unseen, then seen (revision) to complete 6
    - No repeated mistake_uid in same challenge
    - If no mistakes at all (unseen+seen empty) -> return [] and caller sets status=empty
    """
    # Add new mistakes from today’s stats to unseen_bank first
    unseen_bank = update_user_banks_with_new_mistakes(stats, unseen_bank, seen_bank)

    used_uids: Set[str] = set()
    questions: List[Dict[str, Any]] = []

    # Define which error-types we prefer for each question type
    prefer_for_fill_blank = ["spelling_errors", "word_choice_errors", "grammar_errors", "punctuation_errors"]
    prefer_for_mcq_word   = ["word_choice_errors", "spelling_errors", "grammar_errors", "punctuation_errors"]
    prefer_for_sentence   = ["grammar_errors", "punctuation_errors", "word_choice_errors", "spelling_errors"]

    template = ["fill_blank", "fill_blank", "mcq_word", "mcq_word", "mcq_sentence", "mcq_sentence"]

    def take_one(qtype: str) -> bool:
        nonlocal unseen_bank, seen_bank, used_uids, questions

        if qtype == "fill_blank":
            pri = prefer_for_fill_blank
        elif qtype == "mcq_word":
            pri = prefer_for_mcq_word
        else:
            pri = prefer_for_sentence

        # 1) Try unseen
        pick = _pop_next(unseen_bank, pri, used_uids)
        source = "unseen"

        # 2) If none, try seen
        if not pick:
            pick = _pop_next(seen_bank, pri, used_uids)
            source = "seen"

        if not pick:
            return False

        etype, m = pick
        used_uids.add(m["uid"])

        # Convert mistake -> question
        q = make_question(m, qtype)
        questions.append(q)

        # Move picked unseen -> seen (if it came from unseen)
        if source == "unseen":
            seen_bank.setdefault(etype, [])
            seen_bank[etype].append(m)

        return True

    # Main pass: fill template
    for slot in template:
        take_one(slot)

    # If still less than 6, fill with any remaining (unseen then seen), as mcq_sentence (safest)
    while len(questions) < 6:
        pick = _pop_next(unseen_bank, prefer_for_sentence, used_uids)
        source = "unseen"
        if not pick:
            pick = _pop_next(seen_bank, prefer_for_sentence, used_uids)
            source = "seen"
        if not pick:
            break

        etype, m = pick
        used_uids.add(m["uid"])
        q = make_question(m, "mcq_sentence")
        questions.append(q)
        if source == "unseen":
            seen_bank.setdefault(etype, [])
            seen_bank[etype].append(m)

    return questions, unseen_bank, seen_bank
