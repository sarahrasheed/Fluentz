import os
from openai import OpenAI

_client = OpenAI(api_key=os.getenv("OPENAI_API_KEY"))

def call_llm(messages):
    model = os.getenv("OPENAI_MODEL", "gpt-4o-mini")
    resp = _client.chat.completions.create(
        model=model,
        messages=messages,
        temperature=0.7,
    )
    return resp.choices[0].message.content