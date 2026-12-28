import httpx, logging
from typing import Annotated

from deepgram.core.api_error import ApiError
from deepgram.errors import BadRequestError
from fastapi import APIRouter, BackgroundTasks, File, Form, HTTPException
from mre_auth.database import connect_to_database

from app.authentication import UserAccountId
from app.schemas import CorrectedText, CorrectRequest, Transcription, Vocabulary
from app.services import instructions, usage
from app.services.metrics import record_metric
from app.services.correct_transcripts import (
    CorrectionError,
    UnfinishedCorrectionError,
    correct_transcripts,
)
from app.services.transcribe import transcribe


logger = logging.getLogger(__name__)

router = APIRouter()


# These requests open short connections of their own, so that none stays open
# during the long calls to Deepgram and the LLM.


@router.post("/v1/transcribe")
def transcribe_audio(
    account_id: UserAccountId,
    audio: Annotated[bytes, File()],
    background_tasks: BackgroundTasks,
    vocabulary: Annotated[Vocabulary, Form()] = [],
    share_statistics: bool = False,
) -> Transcription:
    limits = usage.read_daily_limits()

    with connect_to_database() as connection:
        todays_usage = usage.find_todays_usage(connection, account_id)

    if todays_usage.audio_seconds >= limits.audio_minutes * 60:
        if share_statistics:
            record_metric("limit.reached", {"limit": "audio"}, account_id)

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

    if share_statistics:
        tags = {"seconds": transcript.seconds}
        background_tasks.add_task(record_metric, "audio.transcribed", tags, account_id)

    return Transcription(transcript=transcript.text)


@router.post("/v1/correct")
def correct(
    request: CorrectRequest,
    account_id: UserAccountId,
    background_tasks: BackgroundTasks,
    share_statistics: bool = False,
) -> CorrectedText:
    spoken_transcripts = [transcript for transcript in request.transcripts if transcript]

    if not spoken_transcripts:
        return CorrectedText(text="")

    limits = usage.read_daily_limits()

    with connect_to_database() as connection:
        chosen_instructions = instructions.choose_instructions(connection, account_id)

        # Counts everything the LLM reads, so a large context cannot get around
        # the limit.
        transcript_characters = sum(len(transcript) for transcript in spoken_transcripts)
        context_characters = len(request.context.model_dump_json(exclude_defaults=True))
        characters = transcript_characters + context_characters + len(chosen_instructions)

        reserved_day = usage.reserve_corrected_characters(
            connection,
            account_id,
            characters,
            limits.correction_characters,
        )

    if reserved_day is None:
        if share_statistics:
            record_metric("limit.reached", {"limit": "corrections"}, account_id)

        message = "The daily limit of corrections is reached. It resets at midnight UTC."
        raise HTTPException(429, message)

    try:
        correction = correct_transcripts(spoken_transcripts, request.context, chosen_instructions)
    except CorrectionError:
        logger.exception("The LLM failed.")

        with connect_to_database() as connection:
            usage.refund_corrected_characters(connection, account_id, reserved_day, characters)

        raise HTTPException(502, "The transcripts could not be corrected. Try again.")
    except UnfinishedCorrectionError:
        logger.exception("The LLM did not finish.")
        raise HTTPException(422, "The transcripts could not be corrected.")

    if share_statistics:
        tags = {
            "characters": characters,
            "words": len(correction.text.split()),
            "input_tokens": correction.input_tokens,
            "output_tokens": correction.output_tokens,
        }
        background_tasks.add_task(record_metric, "transcripts.corrected", tags, account_id)

    return CorrectedText(text=correction.text)
