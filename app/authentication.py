from typing import Annotated
from uuid import UUID

from fastapi import Depends, HTTPException
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from app.database import DatabaseConnection, connect_to_database
from app.services import accounts, service_keys


BearerCredentials = Annotated[
    HTTPAuthorizationCredentials | None,
    Depends(HTTPBearer(auto_error=False)),
]


def read_bearer_token(credentials: BearerCredentials) -> str:
    if credentials is None:
        raise HTTPException(401, "Send a key as Authorization: Bearer <key>.")

    return credentials.credentials


BearerToken = Annotated[str, Depends(read_bearer_token)]


def check_session(session_token: BearerToken, connection: DatabaseConnection) -> UUID:
    account_id = accounts.find_account_id(connection, session_token)

    if account_id is None:
        raise HTTPException(401, "The session token is wrong or has expired.")

    return account_id


def check_service_key(service_key: BearerToken) -> None:
    """
    Use a connection of its own, so that none stays open during the long calls to
    Deepgram and the LLM.
    """

    with connect_to_database() as connection:
        is_valid = service_keys.is_service_key(connection, service_key)

    if not is_valid:
        raise HTTPException(401, "The service key is wrong.")


LoggedInAccountId = Annotated[UUID, Depends(check_session)]
