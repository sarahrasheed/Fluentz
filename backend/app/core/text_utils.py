#app/core/text_utils.py
import re

#WORD_RE = re.compile(r"[A-Za-z']+|[0-9]+|[.,!?;:]")
WORD_RE = re.compile(r"[^\W\d_']+(?:'[^\W\d_]+)?|[0-9]+|[.,!?;:]", re.UNICODE)
PUNCT = {".", ",", "!", "?", ";", ":"}

def build_sentence_from_mcq(question: str, correct_option: str) -> str:
    s = question.replace("___", correct_option).replace("_____", correct_option)
    s = re.sub(r"\s+", " ", s).strip()
    return s

def tokenize(sentence: str):
    return WORD_RE.findall(sentence)

def tokens_to_sentence(tokens):
    out = []
    for t in tokens:
        if t in PUNCT and out:
            out[-1] = out[-1] + t
        else:
            out.append(t)
    return " ".join(out)

def normalize(s: str) -> str:
    return re.sub(r"\s+", " ", s).strip().lower()

def is_punct(token: str) -> bool:
    return token in PUNCT

def strip_punct_tokens(tokens: list[str]) -> list[str]:
    """Used for A1/A2: punctuation ثابتة (ما تنرسل ضمن tokens)."""
    return [t for t in tokens if not is_punct(t)]