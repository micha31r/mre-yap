# Transcription web

A small web page for trying the transcription service in a browser. People
sign up and log in, record speech or upload a file, and get clean text back.
They can also save their own instructions for the LLM and see their daily
usage. Admins edit the default instructions on an extra tab.

It uses React, HeroUI v3 with its default look, and the auth screens from
[`auth/web`](../../auth/web/README.md).

```text
src/
├── main.tsx               # the login screens around the app, and /connect
├── app.tsx                # the sections
├── transcribe_page.tsx    # recording, and the text before and after correction
├── context_card.tsx       # the context that stands in for an app
├── piece_recorder.ts      # records in overlapping five-minute pieces
├── correct_in_batches.ts  # corrects about 15 minutes of speech per request
├── instructions_page.tsx  # the user's own instructions
├── usage_page.tsx         # today's usage against the limits
├── admin_page.tsx         # the default instructions
└── transcription_api.ts   # the requests to the service
```

The Yap app for the Mac opens `/connect` to log in.

## Run it locally

```bash
npm install
npm run dev
```

Open `http://localhost:5173`. Browsers allow the microphone on `localhost`
without HTTPS. Vite forwards `/v1` to `http://localhost:8000`, where the
[transcription service](../docs/usage.md) runs, so the session cookie belongs to
the local address.

`npm run build` checks the types and builds the page into `dist`.

## Deploy to Vercel

Create a Vercel project from this repo with these settings:

| Setting                                  | Value               |
| ---------------------------------------- | ------------------- |
| Root directory                           | `transcription/web` |
| Framework                                | Vite                |
| Include files outside the root directory | On                  |
| `BACKEND_URL` environment variable       | The service         |

The build installs the auth screens from `../../auth/web`, which is why it
needs files outside the root directory. `BACKEND_URL` is an address such as
`https://transcription-api.example.com`. `vercel.json` forwards `/v1` to it and
sends every other path to `index.html`.

## Passkeys

A passkey belongs to one website, so the transcription service's
`PASSKEY_RP_ID` and `PASSKEY_ORIGIN` must match this page's address, such as
`localhost` and `http://localhost:5173` in development.
