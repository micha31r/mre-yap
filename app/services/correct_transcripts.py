import json, os
from typing import Literal, cast

from anthropic import Anthropic, APIError, APITimeoutError

from app.schemas import Context


Effort = Literal["low", "medium", "high", "xhigh", "max"]

# Vercel stops a request after 300 seconds. A retry would not fit, so the app sends
# the request again instead.
TIMEOUT_SECONDS = 280

# The reply is about as long as the transcripts, so a short recording cannot run up
# the cost of a long one. The first part leaves room for the LLM to think.
THINKING_TOKENS = 8_000
TOKENS_PER_CHARACTER = 2
MOST_OUTPUT_TOKENS = 32_000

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
    """
    The LLM failed before doing any work, so there is nothing to pay for.
    """


class UnfinishedCorrectionError(Exception):
    """
    The LLM did work that has to be paid for, but did not finish the text. The same
    request would most likely end the same way.
    """


def correct_transcripts(transcripts: list[str], context: Context, instructions: str) -> str:
    """
    Join the transcripts of one recording and return them as clean, written text,
    following the built-in instructions and then these ones. Raise CorrectionError
    or UnfinishedCorrectionError if that fails.
    """
    system_prompt = f"{BUILT_IN_INSTRUCTIONS}\n{instructions}".strip()

    llm_input = {
        "context": context.model_dump(exclude_defaults=True),
        "transcripts": transcripts,
    }
    message = json.dumps(llm_input, ensure_ascii=False)

    # An app that cuts text inside an emoji sends half of it, which cannot be encoded.
    message = message.encode(errors="replace").decode()

    transcript_characters = sum(len(transcript) for transcript in transcripts)
    most_tokens = THINKING_TOKENS + TOKENS_PER_CHARACTER * transcript_characters

    try:
        with Anthropic(timeout=TIMEOUT_SECONDS, max_retries=0) as client:
            response = client.messages.create(
                model=os.environ.get("LLM_MODEL") or "claude-haiku-5-5",
                max_tokens=min(most_tokens, MOST_OUTPUT_TOKENS),
                output_config={"effort": cast(Effort, os.environ.get("LLM_EFFORT") or "medium")},
                system=system_prompt,
                messages=[
                    {
                        "role": "user",
                        "content": message,
                    },
                ],
            )
    except APITimeoutError as error:
        raise UnfinishedCorrectionError(str(error))
    except APIError as error:
        raise CorrectionError(str(error))

    if response.stop_reason != "end_turn":
        raise UnfinishedCorrectionError(f"The LLM stopped early: {response.stop_reason}")

    texts = [block.text for block in response.content if block.type == "text"]
    return "".join(texts).strip()
