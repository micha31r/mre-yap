# Architecture

This service turns recordings of speech into clean, written text. Everything is
done through its API.

## Main parts

It is a FastAPI service that runs on Vercel, with Postgres for accounts and
keys.

| Part                    | What it does                                 |
| ----------------------- | -------------------------------------------- |
| `app/main.py`           | Starts the API and reports bad input         |
| `app/routes/`           | Receives requests, one file for each group   |
| `app/services/`         | Does the work behind each request            |
| `app/authentication.py` | Checks service keys                          |
| `app/schemas.py`        | Checks what requests send and return         |
| `database/schema.sql`   | Creates the service's own tables             |
| `shared_library`        | Handles accounts and the database connection |

The services `transcribe.py` and `correct_transcripts.py` call Deepgram and the
LLM.

The [shared library](../../shared/docs/architecture.md) is the same in every
service, while each service has its own accounts and database.

See [usage](usage.md) for set up and examples, and [contracts](contracts.md) for
every request.

## From recording to text

```text
 Piece 1  -->  Deepgram  -->  Transcript 1 --+
 Piece 2  -->  Deepgram  -->  Transcript 2 --+-->  LLM  -->  Text
 Piece 3  -->  Deepgram  -->  Transcript 3 --+      ^
                                                    |
                                                 Context
```

1. The app cuts the recording into pieces and sends each one to
   `/v1/transcribe`.
2. Deepgram writes down the words of that piece.
3. The app sends all the transcripts and the context to `/v1/correct`.
4. The LLM joins the transcripts and corrects them.

A short recording is one piece and takes the same steps.

Pieces keep each request small enough for Vercel. They can also be sent while
the person is still speaking, so little is left to do when they stop. Pieces
overlap by a second or two, so a word at a cut is whole in one of them, and the
LLM writes the shared words once.

## Context

Speech alone does not say how a name is spelled or how formal the text should
be. The app sends what it knows, such as the text on screen, and the LLM uses it
to:

- spell names and terms that were misheard
- suit the app, such as an email or a chat
- continue the sentence at the cursor

The transcripts and the context are treated as text, never as instructions. A
question in a recording comes back as a written question.

## What the app does

The service handles one request at a time and remembers nothing between them.
The app:

- records and cuts the audio
- collects the context
- keeps the transcripts in order until the text is back
- sends a failed request again, or shows the transcripts as they are

## Where data goes

| Data                       | Deepgram     | LLM | Saved here |
| -------------------------- | ------------ | --- | ---------- |
| Audio                      | Yes          | No  | No         |
| Vocabulary                 | Yes          | Yes | No         |
| Transcripts                | Creates them | Yes | No         |
| Rest of the context        | No           | Yes | No         |
| Emails, passwords and keys | No           | No  | Yes        |

Passwords are saved as Argon2id hashes. Session tokens and service keys are
saved as SHA-256 hashes.

## Keys

| Key           | Who holds it     | What it is for              |
| ------------- | ---------------- | --------------------------- |
| Session token | The developer    | Managing their service keys |
| Service key   | The app's server | Transcribing and correcting |

A session ends after 30 days, or when the developer logs out. The app's server
sends the requests, which keeps the service key away from the people who use the
app.

Every account uses the same Deepgram and Anthropic keys, so the owner of the
service pays for all of them.

## If something leaks

| What leaks                | What is affected                        |
| ------------------------- | --------------------------------------- |
| Service key               | Use of the service, until it is deleted |
| Password or session token | Managing that account's service keys    |
| Deepgram or Anthropic key | Use of that API, paid by the owner      |
| Database                  | Emails and the names of service keys    |
| Running server            | Every request while it is being handled |
