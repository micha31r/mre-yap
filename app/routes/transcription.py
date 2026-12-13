import httpx, logging
from typing import Annotated

from deepgram.core.api_error import ApiError
from deepgram.errors import BadRequestError
from fastapi import APIRouter, Depends, File, Form, HTTPException

from app.authentication import check_service_key
from app.schemas import CorrectedText, CorrectRequest, Transcription, Vocabulary
from app.services.correct_transcripts import CorrectionError, correct_transcripts
from app.services.transcribe import transcribe


logger = logging.getLogger(__name__)

router = APIRouter()


@router.post("/v1/transcribe", dependencies=[Depends(check_service_key)])
def transcribe_audio(
    audio: Annotated[bytes, File()],
    vocabulary: Annotated[Vocabulary, Form()] = [],
) -> Transcription:
    try:
        transcript = transcribe(audio, vocabulary)
    except BadRequestError:
        raise HTTPException(422, "The audio could not be read.")
    except (ApiError, httpx.HTTPError):
        logger.exception("Deepgram failed.")
        raise HTTPException(502, "The audio could not be transcribed. Try again.")

    return Transcription(transcript=transcript)


@router.post("/v1/correct", dependencies=[Depends(check_service_key)])
def correct(request: CorrectRequest) -> CorrectedText:
    spoken_transcripts = [transcript for transcript in request.transcripts if transcript]

    if not spoken_transcripts:
        return CorrectedText(text="")

    try:
        text = correct_transcripts(spoken_transcripts, request.context)
    except CorrectionError:
        logger.exception("The LLM failed.")
        raise HTTPException(502, "The transcripts could not be corrected. Try again.")

    return CorrectedText(text=text)
