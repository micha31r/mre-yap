-- The names, terms and facts that a user's dictations are written with.
CREATE TABLE custom_knowledge (
    account_id uuid PRIMARY KEY REFERENCES accounts ON DELETE CASCADE,
    knowledge text NOT NULL
);
