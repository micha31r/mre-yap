# Usage statistics

The service adds items to one project of the
[telemetry service](https://github.com/micha31r/mre-telemetry).

## What the service counts

`POST /v1/transcribe` and `POST /v1/correct` add these:

| Item                    | When                         | Tags                                    |
| ----------------------- | ---------------------------- | --------------------------------------- |
| `audio.transcribed`     | Audio is transcribed         | `seconds`                               |
| `transcripts.corrected` | Text is corrected            | `characters`, `words` and both `tokens` |
| `limit.reached`         | A daily limit stops somebody | `limit`                                 |

| Tag             | What it holds                                          |
| --------------- | ------------------------------------------------------ |
| `seconds`       | The length of the audio                                |
| `characters`    | How much the LLM read, as counted for the daily limits |
| `words`         | The words of the corrected text, split at spaces       |
| `input_tokens`  | What the LLM is paid for reading                       |
| `output_tokens` | What it is paid for writing                            |
| `limit`         | `audio` or `corrections`                               |

## What is counted without saying who

These items have no visitor:

| Item              | When                                              |
| ----------------- | ------------------------------------------------- |
| `account.created` | A new account confirms its email                  |
| `account.deleted` | A person deletes their account                    |
| `site.visited`    | The home page opens, once in each browser tab     |
| `app.downloaded`  | Somebody presses a download button on the website |

The website sends the last two with `POST /v1/site_events`. Their `source` is
the `utm_source` or `ref` of the address, or else the website that linked to
Yap, such as `google.com`. Telemetry skips known bots, which it recognizes by
their browser's name and does not keep.

## What the apps report

The Mac and iPhone apps send these with `POST /v1/app_events`:

| Item                  | When                                        |
| --------------------- | ------------------------------------------- |
| `app.opened`          | The Mac app starts, or the iPhone app opens |
| `dictation.finished`  | The text is ready                           |
| `dictation.cancelled` | The person cancels                          |
| `dictation.failed`    | There is no text                            |
| `keyboard.turned_on`  | The iPhone's keyboard is on, once a device  |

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

## What to look at

| Question               | Items and tags                                     |
| ---------------------- | -------------------------------------------------- |
| How many use Yap       | Visitors of all items, by day or month             |
| How many accounts      | `account.created` minus `account.deleted`          |
| How much they write    | The sum of `words`                                 |
| What it costs          | Sums of `seconds`, `input_tokens`, `output_tokens` |
| Who might pay for more | Visitors of `limit.reached`                        |
| How they find Yap      | `site.visited` and `app.downloaded`, by `source`   |

## Privacy

An item has the time it was added. All but the ones counted without saying who
also have the account's ID as their visitor, which telemetry only keeps as a
hash. The hash is always the same for one account, so the items count as linked
to the person. Audio, transcripts, context, instructions, corrected text, emails
and IP addresses are never recorded.

"Share usage statistics" in the settings turns this off for one device, apart
from the count of accounts. The apps and the website then send no events, and
the service adds an item for transcribing and correcting only when the address
ends in `?share_statistics=true`. The iPhone app also shows the switch on the
page where a person allows data processing, and sends no event before that.

When you change what is recorded, follow
[this list](README.md#when-this-changes).

Telemetry keeps the items, also after the account is deleted. They are
de-identified then, because the ID behind the hash is gone. An item that cannot
be sent is lost.

Nothing is recorded without `TELEMETRY_URL` and `TELEMETRY_SERVICE_KEY`.
