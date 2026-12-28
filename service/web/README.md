# Yap on the web

The website of Yap. Visitors see a home page. People who log in record speech
and get clean text back, write their own instructions for the LLM in Markdown,
and see their daily usage. Admins edit the default instructions.

Debug mode, a switch in the settings, adds the tools for testing: uploading an
audio file, and the context that an app would send.

It uses React, HeroUI v3, and the sidebar and login pages of
[mre-core](https://github.com/micha31r/mre-core).

```text
src/
├── main.tsx                 # which page an address shows
├── site.tsx                 # what the pages for visitors share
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
├── usage_statistics.tsx     # the switch for sharing them
├── privacy_page.tsx         # Yap's part of the privacy policy, at /privacy
├── texts/help.md            # the answers at /support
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
[transcription service](../../docs/service/usage.md) runs, so the session cookie belongs to
the local address.

`npm run build` checks the types and builds the page into `dist`.

## Deploy to Vercel

See [running your own copy](../../docs/service/usage.md#running-your-own-copy).
`vercel.json` forwards `/v1` to `BACKEND_URL`, tells search engines the address
of each public page, and sends every other path to `index.html`.

## Passkeys

A passkey belongs to one website, so the transcription service's
`PASSKEY_RP_ID` and `PASSKEY_ORIGIN` must match this page's address, such as
`localhost` and `http://localhost:5173` in development.
