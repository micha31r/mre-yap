from dataclasses import dataclass

from deepgram import DeepgramClient
from deepgram.types import ListenV1Response


# Deepgram refuses vocabulary of more than 500 tokens. A token is at least one
# byte, so staying within 500 bytes always fits.
VOCABULARY_LIMIT_BYTES = 500


@dataclass
class Transcript:
    # Empty if nobody speaks in the audio.
    text: str

    # How long Deepgram found the audio to be, which the daily limit counts.
    seconds: float


def transcribe(audio: bytes, vocabulary: list[str]) -> Transcript:
    response = DeepgramClient().listen.v1.media.transcribe_file(
        request=audio,
        model="nova-3",
        language="multi",
        smart_format=True,
        keyterm=_select_first_terms(vocabulary),
        # Keeps the audio out of Deepgram's model training.
        mip_opt_out=True,
        # Keeps the names and terms out of Deepgram's usage records.
        redact_usage=True,
    )

    # The other response type is only for requests with a callback address.
    assert isinstance(response, ListenV1Response)

    alternatives = response.results.channels[0].alternatives
    text = ""

    if alternatives:
        text = alternatives[0].transcript or ""

    return Transcript(text=text, seconds=response.metadata.duration)


def _select_first_terms(vocabulary: list[str]) -> list[str]:
    selected_terms = []
    total_bytes = 0

    for term in vocabulary:
        total_bytes += len(term.encode())

        if total_bytes > VOCABULARY_LIMIT_BYTES:
            break

        selected_terms.append(term)

    return selected_terms
