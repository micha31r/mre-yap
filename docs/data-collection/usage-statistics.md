# Usage statistics

The service adds items to one project of the
[telemetry service](https://github.com/micha31r/mre-telemetry).

## What the service counts

Each of these requests adds an item when it succeeds:

| Item                    | Added by              | Tags         |
| ----------------------- | --------------------- | ------------ |
| `audio.transcribed`     | `POST /v1/transcribe` | `seconds`    |
| `transcripts.corrected` | `POST /v1/correct`    | `characters` |

| Tag          | What it holds                                          |
| ------------ | ------------------------------------------------------ |
| `seconds`    | The length of the audio                                |
| `characters` | How much the LLM read, as counted for the daily limits |

## What the apps report

The Mac and iPhone apps send these with `POST /v1/app_events`:

| Item                  | When                                        |
| --------------------- | ------------------------------------------- |
| `app.opened`          | The Mac app starts, or the iPhone app opens |
| `dictation.finished`  | The text is ready                           |
| `dictation.cancelled` | The person cancels                          |
| `dictation.failed`    | There is no text                            |

| Tag               | What it holds                                       |
| ----------------- | --------------------------------------------------- |
| `platform`        | `iphone` or `mac`                                   |
| `app_version`     | Such as `1.5`                                       |
| `system_version`  | The version of iOS or macOS                         |
| `device`          | The kind of device, such as `iPhone18,1`            |
| `source`          | `button`, `keyboard`, `hotkey` or `hands_free`      |
| `waiting_seconds` | From the end of the speech to the text              |
| `problem`         | Why a dictation failed, such as `no_speech`         |
| `country`         | Two letters, which Vercel finds from the IP address |

The service refuses an event with any other field or value.

## Privacy

An item has the time it was added, and the account's ID as its visitor, which
telemetry only keeps as a hash. The hash is always the same for one account, so
the items count as linked to the person. Audio, transcripts, context,
instructions, corrected text, emails and IP addresses are never recorded.

"Share usage statistics" in the settings turns all of this off for one device.
The apps then send no events, and the service adds an item for the two requests
above only when their address ends in `?share_statistics=true`. The iPhone app
also shows the switch on the page where a person allows data processing, and
sends no event before that.

When you change what is recorded, follow
[this list](README.md#when-this-changes).

Telemetry keeps the items, also after the account is deleted. Its ID is gone by
then, so the hash no longer leads to anybody. Items are sent after the reply, so
nobody waits for them, and one that cannot be sent is lost.

Nothing is recorded without `TELEMETRY_URL` and `TELEMETRY_SERVICE_KEY`.
