from typing import Annotated
from uuid import UUID

from fastapi import Depends, HTTPException
from mre_auth import accounts
from mre_auth.authentication import BearerToken
from mre_auth.database import connect_to_database


def check_session_briefly(session_token: BearerToken) -> UUID:
    """
    Return the logged-in account. Use a connection of its own, so that none stays
    open during the long calls to Deepgram and the LLM.
    """

    with connect_to_database() as connection:
        account_id = accounts.find_account_id(connection, session_token)

    if account_id is None:
        raise HTTPException(401, "The session token is wrong or has expired.")

    return account_id


UserAccountId = Annotated[UUID, Depends(check_session_briefly)]
