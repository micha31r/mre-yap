from typing import Annotated
from uuid import UUID

from fastapi import Depends, HTTPException
from mre_auth.authentication import BearerToken
from mre_auth.database import connect_to_database

from app.services import service_keys


def check_service_key(service_key: BearerToken) -> UUID:
    """
    Return the account that owns the service key. Use a connection of its own, so
    that none stays open during the long calls to Deepgram and the LLM.
    """

    with connect_to_database() as connection:
        account_id = service_keys.find_account_id(connection, service_key)

    if account_id is None:
        raise HTTPException(401, "The service key is wrong.")

    return account_id


ServiceKeyAccountId = Annotated[UUID, Depends(check_service_key)]
