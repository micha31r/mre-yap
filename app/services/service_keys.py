from uuid import UUID, uuid4

from mre_auth.tokens import create_token, hash_token
from psycopg import Connection
from psycopg.rows import DictRow

from app.schemas import GeneratedServiceKey, ServiceKey


def generate_service_key(
    connection: Connection[DictRow],
    account_id: UUID,
    name: str,
) -> GeneratedServiceKey:
    """
    Create a service key for an account and return it. Only its hash is stored, so
    it cannot be shown again.
    """
    key_id = uuid4()
    service_key = create_token()

    connection.execute(
        "INSERT INTO service_keys (id, account_id, name, key_hash) VALUES (%s, %s, %s, %s)",
        [
            key_id,
            account_id,
            name,
            hash_token(service_key),
        ],
    )
    return GeneratedServiceKey(id=key_id, name=name, service_key=service_key)


def list_service_keys(connection: Connection[DictRow], account_id: UUID) -> list[ServiceKey]:
    rows = connection.execute(
        "SELECT id, name FROM service_keys WHERE account_id = %s ORDER BY name, id",
        [account_id],
    )
    return [ServiceKey(**row) for row in rows]


def delete_service_key(connection: Connection[DictRow], account_id: UUID, key_id: UUID) -> bool:
    """
    Delete a service key and return True, or False if the account has no such key.
    The key stops working at once.
    """
    result = connection.execute(
        "DELETE FROM service_keys WHERE id = %s AND account_id = %s",
        [
            key_id,
            account_id,
        ],
    )
    return result.rowcount == 1


def find_account_id(connection: Connection[DictRow], service_key: str) -> UUID | None:
    row = connection.execute(
        "SELECT account_id FROM service_keys WHERE key_hash = %s",
        [hash_token(service_key)],
    ).fetchone()

    if row is None:
        return None

    account_id: UUID = row["account_id"]
    return account_id
