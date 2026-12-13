from deepgram import DeepgramClient
from deepgram.types import ListenV1Response


# Deepgram refuses vocabulary of more than 500 tokens. A token is at least one
# byte, so staying within 500 bytes always fits.
VOCABULARY_LIMIT_BYTES = 500


def transcribe(audio: bytes, vocabulary: list[str]) -> str:
    """
    Return the words in the audio, or empty text if nobody speaks in it.
    """
    response = DeepgramClient().listen.v1.media.transcribe_file(
        request=audio,
        model="nova-3",
        language="multi",
        smart_format=True,
        keyterm=_select_first_terms(vocabulary),
    )

    # The other response type is only for requests with a callback address.
    assert isinstance(response, ListenV1Response)

    alternatives = response.results.channels[0].alternatives

    if not alternatives:
        return ""

    return alternatives[0].transcript or ""


def _select_first_terms(vocabulary: list[str]) -> list[str]:
    selected_terms = []
    total_bytes = 0

    for term in vocabulary:
        total_bytes += len(term.encode())

        if total_bytes > VOCABULARY_LIMIT_BYTES:
            break

        selected_terms.append(term)

    return selected_terms
