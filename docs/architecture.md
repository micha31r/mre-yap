# Architecture

This service turns recordings of speech into clean, written text. Everything is
done through its API.

One developer deploys each copy, sets its settings such as the API keys, and
chooses its admins. Users sign up to that copy, log in and use it.

## Main parts

It is a FastAPI service that runs on Vercel, with Postgres for accounts,
instructions and daily usage.

| Part                    | What it does                                 |
| ----------------------- | -------------------------------------------- |
| `app/main.py`           | Starts the API and reports bad input         |
| `app/routes/`           | Receives requests, one file for each group   |
| `app/services/`         | Does the work behind each request            |
| `app/authentication.py` | Checks session tokens                        |
| `app/schemas.py`        | Checks what requests send and return         |
| `database/schema.sql`   | Creates the service's own tables             |
| `mre_auth`              | Handles accounts and the database connection |

The services `transcribe.py` and `correct_transcripts.py` call Deepgram and the
LLM.

The [auth library](../../auth/docs/architecture.md) is the same in every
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

## Instructions

```text
 Built-in instruction       always: correct with minimal changes
        +
 A user's own instructions, if they saved some
   or the admin's default instructions
        |
        v
 The LLM's prompt
```

The built-in instruction is short and only says what to do with the transcripts.
The admin's default is the real prompt, and `app/default_instructions.txt` is
used until an admin saves their own. A user's own instructions replace the
default completely, for every request they make.

## Daily limits

Each user has two daily limits, which reset at midnight UTC: minutes of audio
sent to Deepgram, and characters sent to the LLM, counting the transcripts,
context and instructions. A correction reserves its characters before calling
the LLM, so requests sent at once cannot pass the limit together. It gives them
back only if the LLM failed before doing any work, because everything else is
paid for. Both are settings of the deployment, so whoever runs it decides how
much each user can use. Deepgram reports the length of each piece, which is what
counts.

The LLM's reply is limited too, by the length of the transcripts.

## Where data goes

| Data                 | Deepgram     | LLM | Saved here |
| -------------------- | ------------ | --- | ---------- |
| Audio                | Yes          | No  | No         |
| Vocabulary           | Yes          | Yes | No         |
| Transcripts          | Creates them | Yes | No         |
| Rest of the context  | No           | Yes | No         |
| Emails and passwords | No           | No  | Yes        |
| Instructions         | No           | Yes | Yes        |
| Daily usage totals   | No           | No  | Yes        |

Each request asks Deepgram not to keep the audio for training its models.
Passwords are saved as Argon2id hashes, and session tokens as SHA-256 hashes.

## Who does what

| Who       | Recognised by         | What they can do                      |
| --------- | --------------------- | ------------------------------------- |
| Developer | The settings          | Everything, such as choosing admins   |
| Admin     | Its `is_admin` column | Set the default instructions          |
| User      | A session token       | Transcribe, correct, own instructions |

A session ends after 30 days, or when the user logs out. An admin is also a
user, with their own instructions and limits.

Each deployment takes its Deepgram and Anthropic keys from its own settings, so
anyone can run their own copy with their own keys. Every user of a deployment
uses that deployment's keys, so whoever runs it pays for the use.

With `TELEMETRY_URL` and `TELEMETRY_SERVICE_KEY` set, each request records its
use in one telemetry project. A failure to record never fails the request.

## If something leaks

| What leaks                | What is affected                        |
| ------------------------- | --------------------------------------- |
| Password or session token | That user's use of the service          |
| Deepgram or Anthropic key | Use of that API, paid by the deployment |
| Database                  | Emails, instructions and daily usage    |
| Running server            | Every request while it is being handled |
