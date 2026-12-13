from fastapi import APIRouter, Depends, HTTPException

from app.authentication import BearerToken, check_session
from app.database import DatabaseConnection
from app.schemas import CreatedSession, LogInRequest, SignUpRequest
from app.services import accounts


router = APIRouter()


@router.post("/v1/signup", status_code=204)
def sign_up(request: SignUpRequest, connection: DatabaseConnection) -> None:
    if not accounts.sign_up(connection, request.email, request.password):
        raise HTTPException(409, "This email already has an account.")


@router.post("/v1/login")
def log_in(request: LogInRequest, connection: DatabaseConnection) -> CreatedSession:
    session_token = accounts.log_in(connection, request.email, request.password)

    if session_token is None:
        raise HTTPException(401, "The email or password is wrong.")

    return CreatedSession(session_token=session_token)


@router.post("/v1/logout", status_code=204, dependencies=[Depends(check_session)])
def log_out(session_token: BearerToken, connection: DatabaseConnection) -> None:
    accounts.log_out(connection, session_token)
