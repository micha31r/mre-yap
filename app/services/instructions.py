from uuid import UUID

from psycopg import Connection
from psycopg.rows import DictRow


def find_instructions(connection: Connection[DictRow], account_id: UUID) -> str:
    """
    Return the account's saved instructions, or empty text if it has none.
    """
    row = connection.execute(
        "SELECT instructions FROM correction_instructions WHERE account_id = %s",
        [account_id],
    ).fetchone()

    if row is None:
        return ""

    instructions: str = row["instructions"]
    return instructions


def save_instructions(
    connection: Connection[DictRow],
    account_id: UUID,
    instructions: str,
) -> None:
    """
    Save the account's instructions, replacing earlier ones. Empty text removes them.
    """

    if not instructions:
        connection.execute(
            "DELETE FROM correction_instructions WHERE account_id = %s",
            [account_id],
        )
        return

    connection.execute(
        """
        INSERT INTO correction_instructions (account_id, instructions)
        VALUES (%s, %s)
        ON CONFLICT (account_id) DO UPDATE SET instructions = excluded.instructions
        """,
        [
            account_id,
            instructions,
        ],
    )
