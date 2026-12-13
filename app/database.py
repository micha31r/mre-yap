import os, psycopg
from collections.abc import Iterator
from typing import Annotated

from fastapi import Depends
from psycopg import Connection
from psycopg.rows import DictRow, dict_row


def connect_to_database() -> Connection[DictRow]:
    """
    Prepared statements are off, because a pooled Postgres URL can send each
    transaction to a different server connection.
    """
    return psycopg.connect(
        os.environ["DATABASE_URL"],
        prepare_threshold=None,
        row_factory=dict_row,
    )


def open_connection() -> Iterator[Connection[DictRow]]:
    """
    Open a connection for one request, which commits unless the request fails.
    """

    with connect_to_database() as connection:
        yield connection


# The function scope commits before the response is sent, so a client is told of
# success only after its data is saved.
DatabaseConnection = Annotated[
    Connection[DictRow],
    Depends(open_connection, scope="function"),
]
