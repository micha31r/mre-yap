CREATE TABLE service_keys (
    id uuid PRIMARY KEY,
    account_id uuid NOT NULL REFERENCES accounts ON DELETE CASCADE,
    name text NOT NULL,
    key_hash bytea NOT NULL UNIQUE
);
