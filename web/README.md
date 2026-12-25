# Yap on the web

The website of Yap. Visitors see a home page. People who log in record speech
and get clean text back, write their own instructions for the LLM in Markdown,
and see their daily usage. Admins edit the default instructions.

Debug mode, a switch in the settings, adds the tools for testing: uploading an
audio file, and the context that an app would send.

It uses React, HeroUI v3, and the sidebar and auth screens from
[`auth/web`](../../auth/web/README.md).

```text
src/
├── main.tsx                 # the home page or the app, and /connect
├── home_page.tsx            # what visitors see
├── home_demo.tsx            # the moving example at the top of the home page
├── app.tsx                  # the sections, and today's usage
├── transcribe_page.tsx      # recording, below the latest texts
├── recent_texts.tsx         # the latest texts, which only this browser keeps
├── context_card.tsx         # the context that stands in for an app
├── piece_recorder.ts        # records in overlapping five-minute pieces
├── correct_in_batches.ts    # corrects about 15 minutes of speech per request
├── instructions_page.tsx    # the user's own instructions, or the default
├── admin_page.tsx           # the default instructions
├── instructions_editor.tsx  # shows instructions, and edits them
├── markdown_editor.tsx      # the editor, which loads when it is needed
├── usage_page.tsx           # today's usage, as a page and a sidebar ring
├── download_banner.tsx      # the notice about the Mac app
└── transcription_api.ts     # the requests to the service
```

The Yap apps open `/connect` to log in.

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
