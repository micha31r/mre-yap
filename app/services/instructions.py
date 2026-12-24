from pathlib import Path
from uuid import UUID

from psycopg import Connection
from psycopg.rows import DictRow


# Used until an admin saves default instructions of their own.
BUNDLED_INSTRUCTIONS = (Path(__file__).parent.parent / "default_instructions.txt").read_text()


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


def find_default_instructions(connection: Connection[DictRow]) -> str:
    """
    Return the admin's default instructions, or the bundled ones until an admin
    saves their own.
    """
    row = connection.execute("SELECT instructions FROM default_instructions").fetchone()

    if row is None:
        return BUNDLED_INSTRUCTIONS

    instructions: str = row["instructions"]
    return instructions


def save_default_instructions(connection: Connection[DictRow], instructions: str) -> None:
    connection.execute(
        """
        INSERT INTO default_instructions (instructions)
        VALUES (%s)
        ON CONFLICT (id) DO UPDATE SET instructions = excluded.instructions
        """,
        [instructions],
    )


def choose_instructions(connection: Connection[DictRow], account_id: UUID) -> str:
    """
    Return the user's own instructions if they saved some, and the admin's default
    ones otherwise.
    """
    own_instructions = find_instructions(connection, account_id)

    if own_instructions:
        return own_instructions

    return find_default_instructions(connection)

