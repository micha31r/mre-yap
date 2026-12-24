# Usage

## Set up

Run these from the `transcription` folder, with
[uv](https://docs.astral.sh/uv/) installed:

```bash
uv sync --group development
psql "$DATABASE_URL" -f database/schema.sql
```

The second command creates the service's own tables. Create the auth library's
tables first, from the copy it installs:

```bash
uv run python -c "
from importlib.resources import files
print(files('mre_auth.tables').joinpath('schema.sql').read_text())
" | psql "$DATABASE_URL"
```

Then set these environment variables:

| Environment variable          | Value                                         |
| ----------------------------- | --------------------------------------------- |
| `DATABASE_URL`                | The Postgres URL, the pooled one on Vercel    |
| `DEEPGRAM_API_KEY`            | A key from the Deepgram console               |
| `ANTHROPIC_API_KEY`           | A key from the Claude Console                 |
| `LLM_MODEL`                   | A Claude model, `claude-haiku-5-5` by default |
| `LLM_EFFORT`                  | How much it thinks, `medium` by default       |
| `DAILY_AUDIO_MINUTES`         | Per user, `300` by default                    |
| `DAILY_CORRECTION_CHARACTERS` | Per user, `4000000` by default                |
| `TELEMETRY_URL`               | The telemetry service, optional               |
| `TELEMETRY_SERVICE_KEY`       | A key for one telemetry project, optional     |

Signing up sends a confirmation email, so the service also needs the email
settings that the [auth library](../../auth/docs/usage.md#settings) lists, along
with any it needs for passkeys and the authenticator app.

The two `DAILY_` settings are the daily limits for each user, in minutes of
audio and characters that the LLM reads. They reset at midnight UTC.

With both `TELEMETRY_` settings, each request records its use in telemetry, as
`audio.transcribed` with the `seconds`, and `transcripts.corrected` with the
`characters`. Both have the user's `account` as a tag.

`LLM_EFFORT` is `low`, `medium`, `high`, `xhigh` or `max`. A lower effort
returns the text sooner.

Start the service:

```bash
uv run uvicorn app.main:app
```

## Deploy to Vercel

Create a Vercel project from this repo, set its root directory to
`transcription` and add the environment variables. Keep the setting that
includes files outside the root directory on, because the build installs the
library from `auth`.

## Example

Users sign up, confirm their email and log in:

```bash
curl localhost:8000/v1/signup --json \
  '{"email": "jason@example.com", "password": "a long password"}'

curl localhost:8000/v1/email/confirm \
  --json '{"email": "jason@example.com", "code": "<code from the email>"}'

curl localhost:8000/v1/login --json \
  '{"email": "jason@example.com", "password": "a long password"}'
```

With the session token from logging in, they transcribe each piece of a
recording, then correct all the pieces together:

```bash
curl localhost:8000/v1/transcribe \
  -H "Authorization: Bearer $SESSION_TOKEN" \
  -F audio=@piece_1.m4a -F vocabulary=Nguyen -F vocabulary=Kubernetes

curl localhost:8000/v1/correct \
  -H "Authorization: Bearer $SESSION_TOKEN" \
  --json '{
    "transcripts": ["um can you send the", "send the invoice to win"],
    "context": {"app": "Gmail", "vocabulary": ["Nguyen", "Kubernetes"]}
  }'
```

See [contracts](contracts.md) for every request, field and limit. The running
service also lists them at `/docs`.

## Recording in pieces

A short recording is one piece. Cut a longer one while it is still being
recorded, and transcribe each piece as soon as it is ready. Only the last piece
is then left to transcribe when the person stops speaking.

| Rule                                    | Why                                |
| --------------------------------------- | ---------------------------------- |
| Cut a piece about every five minutes    | Vercel accepts up to 4.5 MB        |
| Make each piece a file that plays alone | Deepgram reads each one separately |
| Start each piece a second or two early  | A word at the cut is whole in one  |
| Keep the transcripts in order           | `/v1/correct` joins them that way  |
| Keep them until the text is back        | The service stores nothing         |

The LLM removes the words that two pieces share.

One `/v1/correct` request takes up to 50,000 characters, about an hour of
English speech. For more, send the rest in another request, with the end of the
corrected text as `text_before_cursor`.

## Sending good context

Context is what lets the LLM spell names correctly and match the writing around
the cursor. Send whatever the app has, because every field is optional.

| Advice                                       | Why                          |
| -------------------------------------------- | ---------------------------- |
| Put names in `vocabulary`, with the person's | Names are misheard the most  |
| Keep everyday words out of `vocabulary`      | Deepgram hears them anyway   |
| Put the most important terms first           | Deepgram gets only the first |
| Send the text nearest to the cursor          | It matters the most          |
| Add a space around the result where needed   | It comes back without one    |

## Changing how the text is written

The LLM always gets a short built-in instruction to correct the transcripts with
minimal changes. The admin adds the real prompt, which every user gets, and each
user can replace it with their own.

| Instructions | Who sets them | Request                      |
| ------------ | ------------- | ---------------------------- |
| The default  | An admin      | `PUT /v1/admin/instructions` |
| A user's own | That user     | `PUT /v1/instructions`       |

A user's own instructions replace the default completely, for every request
they make. Saving empty text goes back to the default. Users can read the
default through `GET /v1/instructions`, so they can start from a copy.

Make yourself an admin directly in the database, such as in Neon's SQL editor:

```sql
UPDATE accounts SET is_admin = true WHERE email = 'you@example.com';
```

Until an admin saves their own, the service uses
`app/default_instructions.txt`. To change them, edit a copy of that file, log
in, then upload it:

```bash
jq -Rs '{instructions: .}' my_instructions.txt | curl -X PUT \
  localhost:8000/v1/admin/instructions \
  -H "Authorization: Bearer $SESSION_TOKEN" --json @-
```

Changes take effect at once, without changing the app.

## When a request fails

Send it again after a `502`. A `429` means the account reached a daily limit,
which `GET /v1/usage` shows. If `/v1/correct` keeps failing, or returns a `422`,
show the transcripts as they are, so nothing that was said is lost.

## Running the tests

Run these from the `transcription` folder, with any Postgres database:

```bash
uv sync --group development
TEST_DATABASE_URL="postgresql://localhost/postgres" uv run pytest
```

The tests create a schema named `transcription_test`, and delete it afterwards.
They replace Deepgram and the LLM with stand-ins, so they need no API keys.
