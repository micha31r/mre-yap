# Contracts

## Requests

Signing up, logging in and every other account request come from the auth
library, which lists them in
[its contracts](https://github.com/micha31r/mre-core/blob/main/auth/docs/contracts.md).

Users send their session token as `Authorization: Bearer <token>`, or a browser
sends the `__Host-session` cookie that logging in sets. Admins are the users
that the developer marked with `is_admin` in the database.

| Request                      | Who      | What it does                     |
| ---------------------------- | -------- | -------------------------------- |
| `POST /v1/transcribe`        | A user   | Transcribes one piece            |
| `POST /v1/correct`           | A user   | Joins and corrects transcripts   |
| `GET /v1/instructions`       | A user   | Their own and the default        |
| `PUT /v1/instructions`       | A user   | Saves or clears them             |
| `GET /v1/knowledge`          | A user   | Their custom knowledge           |
| `PUT /v1/knowledge`          | A user   | Saves or clears it               |
| `GET /v1/usage`              | A user   | Their usage and limits today     |
| `POST /v1/app_events`        | A user   | Counts an event for telemetry    |
| `POST /v1/site_events`       | Anybody  | Counts a visit or a download     |
| `GET /v1/admin/instructions` | An admin | Returns the default instructions |
| `PUT /v1/admin/instructions` | An admin | Saves the default instructions   |

## What they send and return

Bodies are JSON, except for `/v1/transcribe`, which takes a form.

| Request                      | Sends                    | Returns        |
| ---------------------------- | ------------------------ | -------------- |
| `POST /v1/transcribe`        | `audio`, `vocabulary`    | `transcript`   |
| `POST /v1/correct`           | `transcripts`, `context` | `text`         |
| `GET /v1/instructions`       | Nothing                  | Both           |
| `PUT /v1/instructions`       | `instructions`           | Both           |
| `GET /v1/knowledge`          | Nothing                  | `knowledge`    |
| `PUT /v1/knowledge`          | `knowledge`              | `knowledge`    |
| `GET /v1/usage`              | Nothing                  | The usage      |
| `POST /v1/app_events`        | An event                 | Nothing        |
| `POST /v1/site_events`       | `name`, `source`         | Nothing        |
| `GET /v1/admin/instructions` | Nothing                  | `instructions` |
| `PUT /v1/admin/instructions` | `instructions`           | `instructions` |

A successful request returns `200`, or `204` without a body. `transcript` and
`text` are empty if nobody speaks.

`/v1/transcribe` and `/v1/correct` add an item to
[telemetry](../data-collection/usage-statistics.md) when their address ends in
`?share_statistics=true`.

## Transcribe

| Field        | Type  | Rule                                           |
| ------------ | ----- | ---------------------------------------------- |
| `audio`      | file  | Required, such as MP3, M4A, WAV or WebM        |
| `vocabulary` | texts | Optional, one form field for each name or term |

## Correct

| Field         | Type    | Rule                                       |
| ------------- | ------- | ------------------------------------------ |
| `transcripts` | texts   | In order, up to 50,000 characters in total |
| `context`     | context | Optional                                   |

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
| `knowledge`          | text  | Facts to get right, in any form         |

## Instructions

| Instructions | Who sets them | When they are used                            |
| ------------ | ------------- | --------------------------------------------- |
| Built-in     | The service   | Always: correct with minimal changes, no "um" |
| Default      | An admin      | For every user without their own              |
| A user's own | That user     | Instead of the default, always                |

The built-in ones also keep the text in English or simplified Chinese, unless a
user's own ask for another language.

Each holds up to 10,000 characters. Saving empty text clears them.

`/v1/instructions` returns both the user's own `instructions` and the
`default_instructions`, so a user can start their own from a copy of the
default. Only an admin can change the default.

## Usage

Usage is counted for each user, for the current day in UTC, and resets at
midnight UTC.

| Field                        | What it holds                      |
| ---------------------------- | ---------------------------------- |
| `audio_minutes`              | Minutes of audio transcribed today |
| `audio_minutes_limit`        | The daily limit                    |
| `corrected_characters`       | Characters the LLM read today      |
| `corrected_characters_limit` | The daily limit                    |

`/v1/transcribe` returns `429` once the audio limit is reached, and
`/v1/correct` returns `429` when a request would go over the correction limit.
A correction counts the transcripts, the context and the instructions, since
the LLM reads all of them. It counts after a `422` from the LLM too, but not
after a `502`.
A piece's length is only known once Deepgram has heard it, so the last piece of
the day can take the audio past its limit.

## App events

| Field             | Type   | Rule                                            |
| ----------------- | ------ | ----------------------------------------------- |
| `name`            | text   | Required, one of [these items](../data-collection/usage-statistics.md)    |
| `platform`        | text   | Required, `iphone` or `mac`                     |
| `app_version`     | text   | Required, digits and dots                       |
| `system_version`  | text   | Required, digits and dots                       |
| `device`          | text   | Required, letters, digits, `_` and `,`          |
| `source`          | text   | `button`, `keyboard`, `hotkey` or `hands_free`  |
| `waiting_seconds` | number | 0 to 3,600                                      |
| `problem`         | text   | One of those in `AppEvent`, in `app/schemas.py` |

## Vocabulary

| Limit                        | Value                                 |
| ---------------------------- | ------------------------------------- |
| Terms in one request         | 500                                   |
| Length of a term             | 100 characters                        |
| Terms that Deepgram receives | Those that fit in the first 500 bytes |

## Errors

| Status | When it is returned                                   |
| ------ | ----------------------------------------------------- |
| `401`  | The session token is wrong, or the session ended      |
| `403`  | Only an admin can make this request                   |
| `422`  | The audio cannot be read, or a rule above is broken   |
| `422`  | The LLM did not finish, so keep the transcripts       |
| `429`  | The user reached a daily limit                        |
| `502`  | Deepgram or the LLM failed, so send the request again |

Each of these has a `detail` that says what is wrong.
