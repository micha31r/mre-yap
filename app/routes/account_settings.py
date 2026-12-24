from fastapi import APIRouter
from mre_auth.authentication import AdminAccountId, LoggedInAccountId
from mre_auth.database import DatabaseConnection

from app.schemas import CorrectionInstructions, Usage, UserInstructions
from app.services import instructions, usage


router = APIRouter()


@router.get("/v1/usage")
def get_usage(account_id: LoggedInAccountId, connection: DatabaseConnection) -> Usage:
    todays_usage = usage.find_todays_usage(connection, account_id)
    limits = usage.read_daily_limits()
    return Usage(
        audio_minutes=round(todays_usage.audio_seconds / 60, 2),
        audio_minutes_limit=limits.audio_minutes,
        corrected_characters=todays_usage.corrected_characters,
        corrected_characters_limit=limits.correction_characters,
    )


@router.get("/v1/instructions")
def get_instructions(
    account_id: LoggedInAccountId,
    connection: DatabaseConnection,
) -> UserInstructions:
    return UserInstructions(
        instructions=instructions.find_instructions(connection, account_id),
        default_instructions=instructions.find_default_instructions(connection),
    )


@router.put("/v1/instructions")
def save_instructions(
    request: CorrectionInstructions,
    account_id: LoggedInAccountId,
    connection: DatabaseConnection,
) -> UserInstructions:
    instructions.save_instructions(connection, account_id, request.instructions)
    return UserInstructions(
        instructions=request.instructions,
        default_instructions=instructions.find_default_instructions(connection),
    )


@router.get("/v1/admin/instructions")
def get_default_instructions(
    account_id: AdminAccountId,
    connection: DatabaseConnection,
) -> CorrectionInstructions:
    default_instructions = instructions.find_default_instructions(connection)
    return CorrectionInstructions(instructions=default_instructions)


@router.put("/v1/admin/instructions")
def save_default_instructions(
    request: CorrectionInstructions,
    account_id: AdminAccountId,
    connection: DatabaseConnection,
) -> CorrectionInstructions:
    instructions.save_default_instructions(connection, request.instructions)
    return request

