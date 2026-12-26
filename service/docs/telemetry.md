# Telemetry

Each request that succeeds adds one item to the
[telemetry service](https://github.com/micha31r/mre-telemetry):

| Item                    | Added by              | Tags                    |
| ----------------------- | --------------------- | ----------------------- |
| `audio.transcribed`     | `POST /v1/transcribe` | `account`, `seconds`    |
| `transcripts.corrected` | `POST /v1/correct`    | `account`, `characters` |

| Tag          | What it holds                                          |
| ------------ | ------------------------------------------------------ |
| `account`    | The account's random ID, not its email                 |
| `seconds`    | The length of the audio                                |
| `characters` | How much the LLM read, as counted for the daily limits |

An item also has the time it was added, and its account as the visitor. Audio,
transcripts, context, instructions and corrected text are never recorded.

Telemetry deletes the items after 90 days, which `LIFESPAN_DAYS` in
`app/services/metrics.py` sets. Items are sent after the reply, so nobody waits
for them, and one that cannot be sent is lost.

Nothing is recorded without `TELEMETRY_URL` and `TELEMETRY_SERVICE_KEY`.
