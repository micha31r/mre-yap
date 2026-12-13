# Contracts

## Requests

Send the key as `Authorization: Bearer <key>`. It is a session token or a
service key.

| Request                  | Key     | What it does                       |
| ------------------------ | ------- | ---------------------------------- |
| `POST /v1/signup`        | None    | Creates an account                 |
| `POST /v1/login`         | None    | Starts a session                   |
| `POST /v1/logout`        | Session | Ends the session                   |
| `POST /v1/keys/generate` | Session | Generates a service key            |
| `GET /v1/keys`           | Session | Lists your service keys            |
| `DELETE /v1/keys/<id>`   | Session | Deletes a service key              |
| `POST /v1/transcribe`    | Service | Transcribes one piece              |
| `POST /v1/correct`       | Service | Joins and corrects the transcripts |

## What they send and return

Bodies are JSON, except for `/v1/transcribe`, which takes a form.

| Request                  | Sends                    | Returns         |
| ------------------------ | ------------------------ | --------------- |
| `POST /v1/signup`        | `email`, `password`      | Nothing         |
| `POST /v1/login`         | `email`, `password`      | `session_token` |
| `POST /v1/logout`        | Nothing                  | Nothing         |
| `POST /v1/keys/generate` | `name`                   | The service key |
| `GET /v1/keys`           | Nothing                  | `keys`          |
| `DELETE /v1/keys/<id>`   | Nothing                  | Nothing         |
| `POST /v1/transcribe`    | `audio`, `vocabulary`    | `transcript`    |
| `POST /v1/correct`       | `transcripts`, `context` | `text`          |

A successful request returns `200`, or `201` if it created something, or `204`
if it returns nothing. `transcript` and `text` are empty if nobody speaks.

## Account

| Field      | Type | Rule                                              |
| ---------- | ---- | ------------------------------------------------- |
| `email`    | text | One account per address, ignoring capital letters |
| `password` | text | At least 12 characters                            |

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

## Vocabulary

| Limit                        | Value                                 |
| ---------------------------- | ------------------------------------- |
| Terms in one request         | 500                                   |
| Length of a term             | 100 characters                        |
| Terms that Deepgram receives | Those that fit in the first 500 bytes |

## Errors

| Status | When it is returned                                     |
| ------ | ------------------------------------------------------- |
| `401`  | The key, email or password is wrong, or a session ended |
| `404`  | You have no service key with this ID                    |
| `409`  | The email already has an account                        |
| `422`  | The audio cannot be read, or a rule above is broken     |
| `502`  | Deepgram or the LLM failed, so send the request again   |

Each of these has a `detail` that says what is wrong.
