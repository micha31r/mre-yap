import hashlib, secrets
from datetime import timedelta
from uuid import UUID

from nacl.exceptions import InvalidkeyError
from nacl.pwhash import argon2id
from psycopg import Connection
from psycopg.rows import DictRow


SESSION_LIFETIME = timedelta(days=30)


def create_token() -> str:
    return secrets.token_urlsafe(32)


def hash_token(token: str) -> bytes:
    return hashlib.sha256(token.encode()).digest()


def sign_up(connection: Connection[DictRow], email: str, password: str) -> bool:
    """
    Create an account and return True, or return False if the email is taken.
    """
    password_hash = argon2id.str(password.encode()).decode()

    result = connection.execute(
        """
        INSERT INTO accounts (email, password_hash)
        VALUES (%s, %s)
        ON CONFLICT (email) DO NOTHING
        """,
        [
            email.lower(),
            password_hash,
        ],
    )
    return result.rowcount == 1


def log_in(connection: Connection[DictRow], email: str, password: str) -> str | None:
    """
    Start a session and return its token, or None for a wrong email or password.
    """
    account = connection.execute(
        "SELECT id, password_hash FROM accounts WHERE email = %s",
        [email.lower()],
    ).fetchone()

    if account is None:
        # Hashing takes as long as verifying, so the response time does not show
        # which emails have an account.
        argon2id.str(password.encode())
        return None

    try:
        argon2id.verify(account["password_hash"].encode(), password.encode())
    except InvalidkeyError:
        return None

    session_token = create_token()

    connection.execute(
        "INSERT INTO sessions (token_hash, account_id, expires_at) VALUES (%s, %s, now() + %s)",
        [
            hash_token(session_token),
            account["id"],
            SESSION_LIFETIME,
        ],
    )
    return session_token


def log_out(connection: Connection[DictRow], session_token: str) -> None:
    connection.execute(
        "DELETE FROM sessions WHERE token_hash = %s",
        [hash_token(session_token)],
    )


def find_account_id(connection: Connection[DictRow], session_token: str) -> UUID | None:
    session = connection.execute(
        "SELECT account_id FROM sessions WHERE token_hash = %s AND expires_at > now()",
        [hash_token(session_token)],
    ).fetchone()

    if session is None:
        return None

    account_id: UUID = session["account_id"]
    return account_id
