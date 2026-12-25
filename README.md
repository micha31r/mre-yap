# Yap

A Mac app that types what you say. Hold the hotkey to speak, and let go to turn
it into clean text in the app you are using.

It sends the recording to the transcription service in
[mre-core](https://github.com/micha31r/mre-core), and needs an account there.
You log in through the browser, and Yap keeps only a session token, in the
Keychain.

```text
mre-yap/
├── Yap/
│   ├── App/         # starts the app, preferences and permissions
│   ├── Dictation/   # hotkey, recording, focus and pasting
│   ├── Service/     # requests to the service and the session
│   ├── Widget/      # the floating widget
│   └── Window/      # the pages of the main window
├── YapTests/
├── Config/          # Info.plist and entitlements
└── scripts/release.sh
```

## How it works

```text
 Hold the hotkey  -->  Record  -->  /v1/transcribe  -->  /v1/correct  -->  Text
                                    for each piece       for all pieces
```

| Where the focus is     | What happens to the text                   |
| ---------------------- | ------------------------------------------ |
| A text box             | It is pasted, and the clipboard comes back |
| Somewhere else         | It waits in the widget to be copied        |
| The app does not say   | It is pasted and also waits in the widget  |
| Moved since letting go | It waits in the widget to be copied        |

The last 10 texts stay in the menu bar menu until Yap quits. When the service
cannot correct a recording, the text is what it heard. When it cannot transcribe
one, the widget keeps the recording and offers to try again.

Yap needs two permissions:

| Permission    | Why                                                        |
| ------------- | ---------------------------------------------------------- |
| Microphone    | To record while the hotkey is held                         |
| Accessibility | To notice the hotkey, find the text box and paste the text |

## Developing

Open `Yap.xcodeproj` in Xcode 27 or later and run it. The debug build is a
separate app, "Yap Debug", with its own settings and permissions. The Account
page can point it at a service that runs on `localhost`.

Run the tests:

```bash
xcodebuild -project Yap.xcodeproj -scheme Yap test
```

## Releasing

Save the notarization login once, with an app-specific password from
[account.apple.com](https://account.apple.com):

```bash
xcrun notarytool store-credentials Yap --team-id F79UX4SH99
```

Then raise `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in the project, and
build `build/Yap.zip`:

```bash
scripts/release.sh
```
