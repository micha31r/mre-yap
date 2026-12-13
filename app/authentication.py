from fastapi import HTTPException
from shared_library.authentication import BearerToken
from shared_library.database import connect_to_database

from app.services import service_keys


def check_service_key(service_key: BearerToken) -> None:
    """
    Use a connection of its own, so that none stays open during the long calls to
    Deepgram and the LLM.
    """

    with connect_to_database() as connection:
        is_valid = service_keys.is_service_key(connection, service_key)

    if not is_valid:
        raise HTTPException(401, "The service key is wrong.")
