import json, os
from typing import Literal, cast

from anthropic import Anthropic, APIError

from app.schemas import Context


Effort = Literal["low", "medium", "high", "xhigh", "max"]

# Vercel stops a request after 300 seconds. A retry would not fit, so the app sends
# the request again instead.
TIMEOUT_SECONDS = 280

# Always used. The admin's default instructions or a user's own come after it.
BUILT_IN_INSTRUCTIONS = """
The message is the result of speech to text transcription. Correct grammar and
spelling mistakes with minimal changes.

It is JSON. "transcripts" holds the pieces of one recording in order, which can
overlap by a second or two, so write the words they share once. "context", when
present, describes where the person is writing. Reply with the corrected text
only.
"""


class CorrectionError(Exception):
    pass


def correct_transcripts(transcripts: list[str], context: Context, instructions: str) -> str:
    """
    Join the transcripts of one recording and return them as clean, written text,
    following the built-in instructions and then these ones. Raise CorrectionError
    if the LLM fails or stops before the end.
    """
    system_prompt = f"{BUILT_IN_INSTRUCTIONS}\n{instructions}".strip()

    llm_input = {
        "context": context.model_dump(exclude_defaults=True),
        "transcripts": transcripts,
    }
    message = json.dumps(llm_input, ensure_ascii=False)

    # An app that cuts text inside an emoji sends half of it, which cannot be encoded.
    message = message.encode(errors="replace").decode()

    try:
        with Anthropic(timeout=TIMEOUT_SECONDS, max_retries=0) as client:
            response = client.messages.create(
                model=os.environ.get("LLM_MODEL") or "claude-haiku-5-5",
                max_tokens=32000,
                output_config={"effort": cast(Effort, os.environ.get("LLM_EFFORT") or "medium")},
                system=system_prompt,
                messages=[
                    {
                        "role": "user",
                        "content": message,
                    },
                ],
            )
    except APIError as error:
        raise CorrectionError(str(error))

    if response.stop_reason != "end_turn":
        raise CorrectionError(f"The LLM stopped early: {response.stop_reason}")

    texts = [block.text for block in response.content if block.type == "text"]
    return "".join(texts).strip()
