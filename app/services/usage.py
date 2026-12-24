import os
from dataclasses import dataclass
from datetime import date
from uuid import UUID

from psycopg import Connection
from psycopg.rows import DictRow


DEFAULT_DAILY_AUDIO_MINUTES = 300

# Enough for five hours of half-minute recordings. The instructions and context sent
# with each one take up far more than the 50,000 characters in an hour of speech.
DEFAULT_DAILY_CORRECTION_CHARACTERS = 4_000_000

TODAY = "(now() AT TIME ZONE 'UTC')::date"


@dataclass
class DailyUsage:
    audio_seconds: float
    corrected_characters: int


@dataclass
class DailyLimits:
    audio_minutes: int
    correction_characters: int


def read_daily_limits() -> DailyLimits:
    audio_minutes = os.environ.get("DAILY_AUDIO_MINUTES")
    correction_characters = os.environ.get("DAILY_CORRECTION_CHARACTERS")
    return DailyLimits(
        audio_minutes=int(audio_minutes or DEFAULT_DAILY_AUDIO_MINUTES),
        correction_characters=int(correction_characters or DEFAULT_DAILY_CORRECTION_CHARACTERS),
    )


def find_todays_usage(connection: Connection[DictRow], account_id: UUID) -> DailyUsage:
    row = connection.execute(
        f"""
        SELECT audio_seconds, corrected_characters
        FROM daily_usage
        WHERE account_id = %s AND day = {TODAY}
        """,
        [account_id],
    ).fetchone()

    if row is None:
        return DailyUsage(audio_seconds=0, corrected_characters=0)

    return DailyUsage(row["audio_seconds"], row["corrected_characters"])


def add_audio_seconds(connection: Connection[DictRow], account_id: UUID, seconds: float) -> None:
    connection.execute(
        f"""
        INSERT INTO daily_usage (account_id, day, audio_seconds)
        VALUES (%s, {TODAY}, %s)
        ON CONFLICT (account_id, day)
        DO UPDATE SET audio_seconds = daily_usage.audio_seconds + excluded.audio_seconds
        """,
        [
            account_id,
            seconds,
        ],
    )


def reserve_corrected_characters(
    connection: Connection[DictRow],
    account_id: UUID,
    characters: int,
    limit: int,
) -> date | None:
    """
    Add the characters to today's usage and return the day, or change nothing and
    return None if they would go over the limit. One statement does both, so
    requests sent at the same time cannot all slip under the limit.
    """

    if characters > limit:
        return None

    row = connection.execute(
        f"""
        INSERT INTO daily_usage (account_id, day, corrected_characters)
        VALUES (%s, {TODAY}, %s)
        ON CONFLICT (account_id, day)
        DO UPDATE SET
            corrected_characters = daily_usage.corrected_characters
                + excluded.corrected_characters
        WHERE daily_usage.corrected_characters + excluded.corrected_characters <= %s
        RETURNING day
        """,
        [
            account_id,
            characters,
            limit,
        ],
    ).fetchone()

    if row is None:
        return None

    day: date = row["day"]
    return day


def refund_corrected_characters(
    connection: Connection[DictRow],
    account_id: UUID,
    day: date,
    characters: int,
) -> None:
    """
    Take the characters off the day they were reserved on, which can be yesterday by
    the time a correction fails.
    """
    connection.execute(
        """
        UPDATE daily_usage SET corrected_characters = corrected_characters - %s
        WHERE account_id = %s AND day = %s
        """,
        [
            characters,
            account_id,
            day,
        ],
    )
