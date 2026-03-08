#app/games/listen_select/schema.py
from pydantic import BaseModel, Field
from typing import Optional, List, Dict, Any

class Option(BaseModel):
    text: str
    audio_url: Optional[str] = None

class NextQuestionResponse(BaseModel):
    question_id: str
    cefr_level: str
    language_code: str
    prompt: str
    audio_url: Optional[str] = None
    options: List[Option]
    max_attempts: int = 3
    hints: List[str] = Field(default_factory=lambda: ["replay_audio", "eliminate_one", "show_answer"])

class SubmitBody(BaseModel):
    user_id: str
    question_id: str
    selected_index: int
    time_spent_sec: int = 0
    attempt_no: int = 1  # 1..3

class GiveUpBody(BaseModel):
    user_id: str
    question_id: str
    time_spent_sec: int = 0
    attempt_no: int = 1
    hints_used: list[str] = Field(default_factory=list)