from typing import Annotated, Literal

from mre_auth.schemas import Text
from pydantic import BaseModel, ConfigDict, Field, field_validator


# The LLM can correct about an hour of English speech within the five minutes that
# Vercel allows a request.
LONGEST_TRANSCRIPTS_CHARACTERS = 50_000

# The LLM is paid by the length of what it reads.
ContextText = Annotated[str, Field(max_length=20_000)]
VocabularyTerm = Annotated[str, Field(min_length=1, max_length=100)]
Instructions = Annotated[Text, Field(max_length=10_000)]
Knowledge = Annotated[Text, Field(max_length=20_000)]
Vocabulary = Annotated[list[VocabularyTerm], Field(max_length=500)]
VersionNumber = Annotated[str, Field(pattern=r"^[0-9.]{1,20}$")]


class Context(BaseModel):
    # Refuses a misspelled field, which would otherwise have no effect.
    model_config = ConfigDict(extra="forbid")

    app: ContextText = ""
    text_before_cursor: ContextText = ""
    selected_text: ContextText = ""
    text_after_cursor: ContextText = ""
    screen_text: ContextText = ""
    vocabulary: Vocabulary = []
    knowledge: ContextText = ""


class AppEvent(BaseModel):
    """
    Something that happened in the Mac or iPhone app.
    """

    # Refuses anything else, so that no text of the person can end up in telemetry.
    model_config = ConfigDict(extra="forbid")

    name: Literal[
        "app.opened",
        "dictation.finished",
        "dictation.cancelled",
        "dictation.failed",
        "keyboard.turned_on",
    ]
    platform: Literal["iphone", "mac"]
    app_version: VersionNumber
    system_version: VersionNumber

    # Such as "iPhone18,1".
    device: Annotated[str, Field(pattern=r"^[A-Za-z0-9_,]{1,40}$")]

    # How the dictation was started.
    source: Literal["button", "keyboard", "hotkey", "hands_free"] | None = None

    # From the end of the speech to the text.
    waiting_seconds: Annotated[float, Field(ge=0, le=3600)] | None = None

    # Why the dictation failed.
    problem: (
        Literal[
            "logged_out",
            "microphone_failed",
            "no_microphone",
            "no_permission",
            "no_speech",
            "other",
            "refused",
            "unavailable",
        ]
        | None
    ) = None


class SiteEvent(BaseModel):
    """
    Something that a visitor did on the website, without saying who.
    """
    model_config = ConfigDict(extra="forbid")

    name: Literal["site.visited", "app.downloaded"]

    # Where the visitor came from, such as "google.com".
    source: Annotated[str, Field(min_length=1, max_length=100)] | None = None


class Transcription(BaseModel):
    transcript: str


class CorrectRequest(BaseModel):
    transcripts: list[str]
    context: Context = Context()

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


class UserInstructions(BaseModel):
    instructions: str

    # The admin's default, which applies while the user's own are empty. Users see
    # it so that they can start their own from a copy.
    default_instructions: str


class CustomKnowledge(BaseModel):
    knowledge: Knowledge


class Usage(BaseModel):
    audio_minutes: float
    audio_minutes_limit: int
    corrected_characters: int
    corrected_characters_limit: int
