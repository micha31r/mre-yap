# Usage

## Running your own copy

This needs [uv](https://docs.astral.sh/uv/), `psql` and a Vercel account. Fork
this repo on GitHub, clone your fork, and run the commands from its `service`
folder.

### 1. Create the database

Create a Postgres database, such as one on Neon, and its tables:

```bash
export DATABASE_URL="postgresql://..."
uv run python -m mre_auth.print_tables | psql "$DATABASE_URL"
cat database/*.sql | psql "$DATABASE_URL"
```

The second command creates the auth library's tables, and the third the
service's own.

### 2. Get the keys and settings

The service reads these environment variables:

| Environment variable          | Value                                       |
| ----------------------------- | ------------------------------------------- |
| `DATABASE_URL`                | The Postgres URL, the pooled one on Vercel  |
| `DEEPGRAM_API_KEY`            | A key from the Deepgram console             |
| `ANTHROPIC_API_KEY`           | A key from the Claude Console               |
| `LLM_MODEL`                   | Claude model, `claude-haiku-5-5` by default |
| `LLM_EFFORT`                  | How much it thinks, `medium` by default     |
| `DAILY_AUDIO_MINUTES`         | For each user, `120` by default             |
| `DAILY_CORRECTION_CHARACTERS` | For each user, `1600000` by default         |
| `TELEMETRY_URL`               | The telemetry service, optional             |
| `TELEMETRY_SERVICE_KEY`       | A key for one telemetry project, optional   |

Signing up sends a confirmation email, so the service also needs `APP_NAME` and
the email settings that the
[auth library](https://github.com/micha31r/mre-core/blob/main/auth/docs/usage.md#settings)
lists.

With both `TELEMETRY_` settings, the service records its use, as listed in
[usage statistics](../data-collection/usage-statistics.md).

`LLM_EFFORT` is `low`, `medium`, `high`, `xhigh` or `max`. A lower effort
returns the text sooner.

### 3. Deploy the service

Create a Vercel project from your fork, set its root directory to `service` and
add the environment variables.

### 4. Deploy the website

Create a second Vercel project from your fork with these settings:

| Setting                            | Value                 |
| ---------------------------------- | --------------------- |
| Root directory                     | `service/web`         |
| Framework                          | Vite                  |
| `BACKEND_URL` environment variable | The service's address |

`BACKEND_URL` is an address such as `https://transcription-api.example.com`.

Then add the website's address to the service, and deploy the service again.
Passkeys and logging in from the apps need it:

| Environment variable | Value                                           |
| -------------------- | ----------------------------------------------- |
| `PASSKEY_RP_ID`      | The website's domain, such as `yap.example.com` |
| `PASSKEY_ORIGIN`     | Its address, such as `https://yap.example.com`  |

In your fork, write your own address and services in these files in
`service/web/`:

| File                   | What it holds                               |
| ---------------------- | ------------------------------------------- |
| `index.html`           | What search engines and link previews show  |
| `vercel.json`          | The address of the public pages             |
| `src/site.tsx`         | Your email address, and links               |
| `src/privacy_page.tsx` | What the privacy policy says about your app |
| `src/texts/help.md`    | The help page                               |

### 5. Sign up

Open the website, sign up and confirm your email.

Everyone who signs up uses your Deepgram and Anthropic keys. To keep the service
to yourself, sign up first, then
[close sign-up](https://github.com/micha31r/mre-core/blob/main/auth/docs/usage.md#closing-sign-up).

### 6. Become an admin

An admin can change the default instructions for every user. Make yourself one
directly in the database, such as in Neon's SQL editor:

```sql
UPDATE accounts SET is_admin = true WHERE email = 'you@example.com';
```

### 7. Use it in the apps

On the login screen of a Yap app, right-click the logo on a Mac, or hold it on
an iPhone. Choose "Change server…" and enter the service's address.

## Running it locally

Set the same environment variables, with a database that has the tables, and
start the service from the `service` folder:

```bash
uv sync --group development
uv run uvicorn app.main:app
```

Then [start the website](../../service/web/README.md#run-it-locally).

## Changing the tables

The files in `database/` run in the order of their numbers, and each one runs
once in every database. To change the tables:

1. Add a file with the next number, such as `002_languages.sql`.
2. Run it in the database of each deployed copy.
3. Deploy the service.

```bash
psql "$DATABASE_URL" -f database/002_languages.sql
```

The auth library has
[such files](https://github.com/micha31r/mre-core/tree/main/auth/database) too.
When a new version of it adds one, run that file before deploying the service
with that version.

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

[An admin](#6-become-an-admin) sets the default
[instructions](architecture.md#instructions) for every user, and each user can
replace them with their own through `PUT /v1/instructions`.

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

Run these from the `service` folder, with any Postgres database:

```bash
uv sync --group development
TEST_DATABASE_URL="postgresql://localhost/postgres" uv run pytest
```

The tests create a schema named `transcription_test`, and delete it afterwards.
They replace Deepgram and the LLM with stand-ins, so they need no API keys.
