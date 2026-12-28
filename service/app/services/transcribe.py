from dataclasses import dataclass
from typing import Any

from deepgram import DeepgramClient
from deepgram.types import ListenV1Response


# Deepgram refuses vocabulary of more than 500 tokens. A token is at least one
# byte, so staying within 500 bytes always fits.
VOCABULARY_LIMIT_BYTES = 500

# Deepgram knows many more, and can take unclear words for any of them.
LANGUAGES = ["en", "zh"]


@dataclass
class Transcript:
    # Empty if nobody speaks in the audio.
    text: str

    # How long Deepgram found the audio to be, which the daily limit counts.
    seconds: float


def transcribe(audio: bytes, vocabulary: list[str]) -> Transcript:
    transcript, language = _listen(audio, vocabulary, language="multi", language_hint=LANGUAGES)

    if language is None or language in LANGUAGES:
        return transcript

    # A hint does not rule out the other languages. This does, but it writes everything
    # in one language, which would spoil a mix of both.
    only_these = {"additional_query_parameters": {"detect_language": LANGUAGES}}
    transcript, _ = _listen(audio, vocabulary, request_options=only_these)
    return transcript


def _listen(audio: bytes, vocabulary: list[str], **options: Any) -> tuple[Transcript, str | None]:
    """
    Return the transcript and its main language, if Deepgram names one.
    """
    response = DeepgramClient().listen.v1.media.transcribe_file(
        request=audio,
        model="nova-3",
        smart_format=True,
        keyterm=_select_first_terms(vocabulary),
        # Keeps the audio out of Deepgram's model training.
        mip_opt_out=True,
        # Keeps the names and terms out of Deepgram's usage records.
        redact_usage=True,
        **options,
    )

    # The other response type is only for requests with a callback address.
    assert isinstance(response, ListenV1Response)

    alternatives = response.results.channels[0].alternatives
    text = ""
    language = None

    if alternatives:
        text = alternatives[0].transcript or ""
        language = next(iter(alternatives[0].languages or []), None)

    return Transcript(text=text, seconds=response.metadata.duration), language


def _select_first_terms(vocabulary: list[str]) -> list[str]:
    selected_terms = []
    total_bytes = 0

    for term in vocabulary:
        total_bytes += len(term.encode())

        if total_bytes > VOCABULARY_LIMIT_BYTES:
            break

        selected_terms.append(term)

    return selected_terms
