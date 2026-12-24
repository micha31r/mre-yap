import httpx, logging
from typing import Annotated

from deepgram.core.api_error import ApiError
from deepgram.errors import BadRequestError
from fastapi import APIRouter, File, Form, HTTPException
from mre_auth.database import connect_to_database

from app.authentication import UserAccountId
from app.schemas import CorrectedText, CorrectRequest, Transcription, Vocabulary
from app.services import instructions, usage
from app.services.metrics import TagValue, record_metric
from app.services.correct_transcripts import CorrectionError, correct_transcripts
from app.services.transcribe import transcribe


logger = logging.getLogger(__name__)

router = APIRouter()


# These requests open short connections of their own, so that none stays open
# during the long calls to Deepgram and the LLM.


@router.post("/v1/transcribe")
def transcribe_audio(
    account_id: UserAccountId,
    audio: Annotated[bytes, File()],
    vocabulary: Annotated[Vocabulary, Form()] = [],
) -> Transcription:
    limits = usage.read_daily_limits()

    with connect_to_database() as connection:
        todays_usage = usage.find_todays_usage(connection, account_id)

    if todays_usage.audio_seconds >= limits.audio_minutes * 60:
        message = "The daily limit of audio is reached. It resets at midnight UTC."
        raise HTTPException(429, message)

    try:
        transcript = transcribe(audio, vocabulary)
    except BadRequestError:
        raise HTTPException(422, "The audio could not be read.")
    except (ApiError, httpx.HTTPError):
        logger.exception("Deepgram failed.")
        raise HTTPException(502, "The audio could not be transcribed. Try again.")

    with connect_to_database() as connection:
        usage.add_audio_seconds(connection, account_id, transcript.seconds)

    tags: dict[str, TagValue] = {
        "account": str(account_id),
        "seconds": transcript.seconds,
    }
    record_metric("audio.transcribed", tags)
    return Transcription(transcript=transcript.text)


@router.post("/v1/correct")
def correct(request: CorrectRequest, account_id: UserAccountId) -> CorrectedText:
    spoken_transcripts = [transcript for transcript in request.transcripts if transcript]

    if not spoken_transcripts:
        return CorrectedText(text="")

    characters = sum(len(transcript) for transcript in spoken_transcripts)
    limits = usage.read_daily_limits()

    with connect_to_database() as connection:
        todays_usage = usage.find_todays_usage(connection, account_id)
        chosen_instructions = instructions.choose_instructions(connection, account_id)

    if todays_usage.corrected_characters + characters > limits.correction_characters:
        message = "The daily limit of corrections is reached. It resets at midnight UTC."
        raise HTTPException(429, message)

    try:
        text = correct_transcripts(spoken_transcripts, request.context, chosen_instructions)
    except CorrectionError:
        logger.exception("The LLM failed.")
        raise HTTPException(502, "The transcripts could not be corrected. Try again.")

    with connect_to_database() as connection:
        usage.add_corrected_characters(connection, account_id, characters)

    tags: dict[str, TagValue] = {
        "account": str(account_id),
        "characters": characters,
    }
    record_metric("transcripts.corrected", tags)
    return CorrectedText(text=text)
