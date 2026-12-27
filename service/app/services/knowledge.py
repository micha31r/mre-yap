from uuid import UUID

from psycopg import Connection
from psycopg.rows import DictRow


def find_knowledge(connection: Connection[DictRow], account_id: UUID) -> str:
    """
    Return the account's custom knowledge, or empty text if it has none.
    """
    row = connection.execute(
        "SELECT knowledge FROM custom_knowledge WHERE account_id = %s",
        [account_id],
    ).fetchone()

    if row is None:
        return ""

    knowledge: str = row["knowledge"]
    return knowledge


def save_knowledge(connection: Connection[DictRow], account_id: UUID, knowledge: str) -> None:
    connection.execute(
        """
        INSERT INTO custom_knowledge (account_id, knowledge)
        VALUES (%s, %s)
        ON CONFLICT (account_id) DO UPDATE SET knowledge = excluded.knowledge
        """,
        [
            account_id,
            knowledge,
        ],
    )
