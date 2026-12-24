from typing import Annotated
from uuid import UUID

from mre_auth.schemas import Name
from pydantic import BaseModel, ConfigDict, Field, field_validator


# The LLM can correct about an hour of English speech within the five minutes that
# Vercel allows a request.
LONGEST_TRANSCRIPTS_CHARACTERS = 50_000

# The LLM is paid by the length of what it reads.
ContextText = Annotated[str, Field(max_length=20_000)]
VocabularyTerm = Annotated[str, Field(min_length=1, max_length=100)]
Instructions = Annotated[str, Field(max_length=5_000)]
Vocabulary = Annotated[list[VocabularyTerm], Field(max_length=500)]


class GenerateServiceKeyRequest(BaseModel):
    name: Name


class ServiceKey(BaseModel):
    id: UUID
    name: str


class GeneratedServiceKey(ServiceKey):
    service_key: str


class ServiceKeyList(BaseModel):
    keys: list[ServiceKey]


class Context(BaseModel):
    # Refuses a misspelled field, which would otherwise have no effect.
    model_config = ConfigDict(extra="forbid")

    app: ContextText = ""
    text_before_cursor: ContextText = ""
    selected_text: ContextText = ""
    text_after_cursor: ContextText = ""
    screen_text: ContextText = ""
    vocabulary: Vocabulary = []


class Transcription(BaseModel):
    transcript: str


class CorrectRequest(BaseModel):
    transcripts: list[str]
    context: Context = Context()

    # Replaces the account's saved instructions for this request.
    instructions: Instructions | None = None

    @field_validator("transcripts")
    @classmethod
    def check_total_length(cls, transcripts: list[str]) -> list[str]:
        total_characters = sum(len(transcript) for transcript in transcripts)

        if total_characters > LONGEST_TRANSCRIPTS_CHARACTERS:
            raise ValueError(
                f"Send at most {LONGEST_TRANSCRIPTS_CHARACTERS} characters in one request."
            )

        return transcripts


class CorrectedText(BaseModel):
    text: str


class CorrectionInstructions(BaseModel):
    instructions: Instructions


class Usage(BaseModel):
    audio_minutes: float
    audio_minutes_limit: int
    corrected_characters: int
    corrected_characters_limit: int
