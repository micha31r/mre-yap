# Yap

Type by talking, on a Mac and an iPhone. Yap records what you say and turns it
into clean text in the app you are using.

It sends the recording to the transcription service in `service/`, and needs an
account there. You log in through the browser, and Yap keeps only a session
token, in the Keychain.

- [Data collection](docs/data-collection): what is collected about a person, and
  when
- [Prerelease checklist](docs/prerelease-checklist): what to test before a
  release
- [Service](docs/service): how the service works, and its requests

To run the service yourself, follow
[running your own copy](docs/service/usage.md#running-your-own-copy).

```text
mre-yap/
├── Shared/          # what both apps use
│   ├── Account/     # logging in, usage and instructions
│   ├── Dictation/   # from the recorded audio to the text
│   ├── Look/        # colors, buttons and the logo
│   └── Service/     # requests to the service and the session
├── Mac/             # the hotkey, the widget and the main window
├── Phone/           # the iPhone app
├── Keyboard/        # its keyboard
├── KeyboardLink/    # what the iPhone app and the keyboard share
├── SharedTests/     # run with the tests of both apps
├── MacTests/
├── PhoneTests/
├── Config/          # Info.plist and entitlements
├── docs/
├── scripts/
└── service/         # the transcription service
    └── web/         # its website
```

## How it works

```text
 Speak  -->  Record  -->  /v1/transcribe  -->  /v1/correct  -->  Text
                          for each piece       for all pieces
```

When the service cannot correct a recording, the text is what it heard. When it
cannot transcribe one, Yap keeps the recording and offers to try again.

### On a Mac

Hold the hotkey to speak, and let go to finish. To speak hands-free, press it
twice, and once more to finish. Esc cancels.

| Where the focus is     | What happens to the text                   |
| ---------------------- | ------------------------------------------ |
| A text box             | It is pasted, and the clipboard comes back |
| Somewhere else         | It waits in the widget to be copied        |
| The app does not say   | It is pasted and also waits in the widget  |
| Moved since finishing  | It waits in the widget to be copied        |

The last 100 texts stay on the Mac until you clear them or log out. Yap needs
two permissions:

| Permission    | Why                                                        |
| ------------- | ---------------------------------------------------------- |
| Microphone    | To record while you talk                                   |
| Accessibility | To notice the hotkey, find the text box and paste the text |

### On an iPhone

Record in the app, or use the Yap keyboard in any other app. It types like the
English keyboard of iOS, with emoji and swiping from letter to letter, and the
button at its top right starts a dictation.

The last 100 texts stay on the phone until you clear them or log out. Swipe one
right to copy or share it, and left to delete it. Swiping all the way copies or
deletes it at once.

iOS gives a keyboard no microphone, so the app records for it. Once the keyboard
is turned on, Yap keeps the microphone open until you close the app, also while
you use other apps. When Yap is closed, the keyboard opens it:

```text
 Start on the keyboard  -->  Yap opens and records  -->  Swipe back
                                                             |
 Text in the text box   <--  Stop on the keyboard  <---------+
```

The keyboard needs Full Access to reach the app.

## Developing

Open `Yap.xcodeproj` in Xcode 27 or later, and run the `Yap` scheme for the Mac
or `YapPhone` for the iPhone. The Mac's debug build is a separate app, "Yap
Debug", with its own settings and permissions. To use a service that runs on
`localhost`, right-click the logo on the login screen. Logging in on an iPhone
needs an https address, because Safari keeps no login without it.

To put the apps on your own devices, replace these everywhere in the repo:

| Text         | With                                      |
| ------------ | ----------------------------------------- |
| `F79UX4SH99` | Your Apple Developer team                 |
| `to.mre.yap` | An identifier of yours, `com.example.yap` |

Run the tests:

```bash
xcodebuild -project Yap.xcodeproj -scheme Yap test
xcodebuild -project Yap.xcodeproj -scheme YapPhone \
  -destination 'platform=iOS Simulator,name=iPhone 17' test
```

Make the emoji and words of the keyboard again, from the data of Unicode and
Tatoeba:

```bash
scripts/keyboard_data.py
```

## Building the Mac app

Build a signed `build/Yap.zip` for your own Macs:

```bash
scripts/release.sh --test
```

The build number is the number of commits, followed by the date and time when
there are uncommitted changes. While Yap's window is open, "About Yap" in its
menu shows it.

To install the app, unzip it, quit any older Yap, and move the new one to the
Applications folder. macOS blocks a test build that came through a browser or
AirDrop. To allow it, do one of these:

- Open it once. Then click "Open Anyway" in System Settings, under Privacy &
  Security, within an hour.
- Run `xattr -dr com.apple.quarantine /Applications/Yap.app` before opening it.

## Making a release

`scripts/release.sh` publishes both apps from `main`. Add `mac` or `phone` for
only one of them.

| App    | Where it goes                                                         |
| ------ | --------------------------------------------------------------------- |
| Mac    | A release on GitHub, notarized by Apple so that it opens on any Mac   |
| iPhone | App Store Connect, for TestFlight and for the next App Store version  |

The website's download buttons always open the newest release on GitHub.

Set this up once:

1. Install the [GitHub CLI](https://cli.github.com) and run `gh auth login`.
2. In App Store Connect, under Users and Access, create a team key with the App
   Manager role. Save its file in `~/.appstoreconnect/private_keys/`.
3. Write the key's two IDs to `.env.release`, which Git ignores:

   ```bash
   APP_STORE_KEY_ID=...
   APP_STORE_ISSUER_ID=...
   ```

For each release:

1. Raise `MARKETING_VERSION` in the project, and commit and push it. Another
   build of an iPhone version that is not in the App Store yet can keep its
   number.
2. Run `scripts/release.sh`.
3. Test the new build with the [checklists](docs/prerelease-checklist).
4. In App Store Connect, choose the new build for the version and submit it.

## Licences

The code is under the [MIT licence](LICENSE). Two files of the keyboard have
their own:

| File | Licence |
| --- | --- |
| `Keyboard/Data/Emoji.txt` | From Unicode, under the [Unicode License V3](LICENSE-UNICODE.txt) |
| `Keyboard/Data/Words.txt` | Counted in sentences of [Tatoeba](https://tatoeba.org), under [CC BY 2.0](https://creativecommons.org/licenses/by/2.0/) |
