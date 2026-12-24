# Contracts

## Requests

Signing up, logging in and every other account request come from the auth
library, which lists them in [its contracts](../../auth/docs/contracts.md).

Send the key as `Authorization: Bearer <key>`. It is a session token or a
service key.

| Request                  | Key     | What it does                       |
| ------------------------ | ------- | ---------------------------------- |
| `POST /v1/keys/generate` | Session | Generates a service key            |
| `GET /v1/keys`           | Session | Lists your service keys            |
| `DELETE /v1/keys/<id>`   | Session | Deletes a service key              |
| `POST /v1/transcribe`    | Service | Transcribes one piece              |
| `POST /v1/correct`       | Service | Joins and corrects the transcripts |
| `GET /v1/instructions`   | Session | Returns your saved instructions    |
| `PUT /v1/instructions`   | Session | Saves or clears your instructions  |
| `GET /v1/usage`          | Session | Returns today's usage and limits   |

## What they send and return

Bodies are JSON, except for `/v1/transcribe`, which takes a form.

| Request                  | Sends                    | Returns         |
| ------------------------ | ------------------------ | --------------- |
| `POST /v1/keys/generate` | `name`                   | The service key |
| `GET /v1/keys`           | Nothing                  | `keys`          |
| `DELETE /v1/keys/<id>`   | Nothing                  | Nothing         |
| `POST /v1/transcribe`    | `audio`, `vocabulary`    | `transcript`    |
| `POST /v1/correct`       | `transcripts`, `context` | `text`          |
| `GET /v1/instructions`   | Nothing                  | `instructions`  |
| `PUT /v1/instructions`   | `instructions`           | `instructions`  |
| `GET /v1/usage`          | Nothing                  | The usage       |

A successful request returns `200`, or `201` if it created something, or `204`
if it returns nothing. `transcript` and `text` are empty if nobody speaks.

## Service key

| Field         | Type | Rule                                |
| ------------- | ---- | ----------------------------------- |
| `id`          | UUID | Set by the service                  |
| `name`        | text | Required                            |
| `service_key` | text | Returned once, when it is generated |

## Transcribe

| Field        | Type  | Rule                                           |
| ------------ | ----- | ---------------------------------------------- |
| `audio`      | file  | Required, such as MP3, M4A, WAV or WebM        |
| `vocabulary` | texts | Optional, one form field for each name or term |

## Correct

| Field          | Type    | Rule                                       |
| -------------- | ------- | ------------------------------------------ |
| `transcripts`  | texts   | In order, up to 50,000 characters in total |
| `context`      | context | Optional                                   |
| `instructions` | text    | Optional, replaces the saved ones          |

## Context

Every field is optional. Each text holds up to 20,000 characters.

| Field                | Type  | What it holds                           |
| -------------------- | ----- | --------------------------------------- |
| `app`                | text  | The app or website, such as `Gmail`     |
| `text_before_cursor` | text  | The text just before the cursor         |
| `selected_text`      | text  | The text that the result will replace   |
| `text_after_cursor`  | text  | The text just after the cursor          |
| `screen_text`        | text  | Other text on screen, such as a chat    |
| `vocabulary`         | texts | Names and unusual terms the person uses |

## Instructions

Instructions are added to the LLM's own, and hold up to 5,000 characters. They
can change the style, such as the spelling or formatting, but the LLM still
writes down what was said instead of answering it. Saving empty text clears
them.

## Usage

Usage counts the current day in UTC, and resets at midnight UTC.

| Field                        | What it holds                             |
| ---------------------------- | ----------------------------------------- |
| `audio_minutes`              | Minutes of audio transcribed today        |
| `audio_minutes_limit`        | The daily limit                           |
| `corrected_characters`       | Characters of transcripts corrected today |
| `corrected_characters_limit` | The daily limit                           |

`/v1/transcribe` returns `429` once the audio limit is reached, and
`/v1/correct` returns `429` when a request would go over the correction limit.

## Vocabulary

| Limit                        | Value                                 |
| ---------------------------- | ------------------------------------- |
| Terms in one request         | 500                                   |
| Length of a term             | 100 characters                        |
| Terms that Deepgram receives | Those that fit in the first 500 bytes |

## Errors

| Status | When it is returned                                   |
| ------ | ----------------------------------------------------- |
| `401`  | The key is wrong, or a session ended                  |
| `404`  | You have no service key with this ID                  |
| `409`  | The email already has an account                      |
| `422`  | The audio cannot be read, or a rule above is broken   |
| `429`  | The account reached a daily limit                     |
| `502`  | Deepgram or the LLM failed, so send the request again |

Each of these has a `detail` that says what is wrong.
