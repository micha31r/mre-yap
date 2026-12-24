CREATE TABLE service_keys (
    id uuid PRIMARY KEY,
    account_id uuid NOT NULL REFERENCES accounts ON DELETE CASCADE,
    name text NOT NULL,
    key_hash bytea NOT NULL UNIQUE
);

-- What each account used on each day, in UTC, for the daily limits.
CREATE TABLE daily_usage (
    account_id uuid NOT NULL REFERENCES accounts ON DELETE CASCADE,
    day date NOT NULL,
    audio_seconds double precision NOT NULL DEFAULT 0,
    corrected_characters bigint NOT NULL DEFAULT 0,
    PRIMARY KEY (account_id, day)
);

-- Instructions an account adds to the LLM's own, used by each correction.
CREATE TABLE correction_instructions (
    account_id uuid PRIMARY KEY REFERENCES accounts ON DELETE CASCADE,
    instructions text NOT NULL
);
