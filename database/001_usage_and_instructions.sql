-- What each account used on each day, in UTC, for the daily limits.
CREATE TABLE daily_usage (
    account_id uuid NOT NULL REFERENCES accounts ON DELETE CASCADE,
    day date NOT NULL,
    audio_seconds double precision NOT NULL DEFAULT 0,
    corrected_characters bigint NOT NULL DEFAULT 0,
    PRIMARY KEY (account_id, day)
);

-- The admin's instructions for the LLM, used for every user without their own.
-- The single row has the ID true.
CREATE TABLE default_instructions (
    id boolean PRIMARY KEY DEFAULT true CHECK (id),
    instructions text NOT NULL
);

-- A user's own instructions, which replace the default ones for that user.
CREATE TABLE correction_instructions (
    account_id uuid PRIMARY KEY REFERENCES accounts ON DELETE CASCADE,
    instructions text NOT NULL
);
