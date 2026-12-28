# Data collection

What Yap collects about a person, when, what for and for how long.

- [Usage statistics](usage-statistics.md): every event and field
- [App Store privacy](app-store-privacy.md): the answers in App Store Connect

"Stored" means in the service's own database, until the account is deleted.

## Visiting the website

- A visit to the home page and a press on a download button: to count them in
  telemetry, without saying who
- The website that the visitor came from: to know how people find Yap. The
  browser keeps it until the tab closes.

## Signing up and logging in

This happens on the website, which the apps open.

- Email address: to log in, and to send codes through the email provider.
  Stored, also when it is never confirmed.
- Password: to log in. Stored as a hash.
- Authenticator secret, passkeys and recovery codes: for two-factor
  authentication, if the person sets it up. Stored, the recovery codes as
  hashes.
- Codes sent by email: to confirm an address or reset a password. Stored as
  hashes until the next code.
- Session: to stay logged in for 30 days. Stored as a hash.
- Another sign-up or deleted account: to count them in telemetry, without saying
  who.
- Wrong passwords: to stop somebody from guessing. The time and a hash of the
  email typed in are stored, until anybody gets one wrong more than an hour
  later.

## Allowing data processing

Only the iPhone app asks for this.

- The version of the text, the version of the app and the time: to show what the
  person agreed to, and when they withdrew it. Stored.

## Dictating

The service passes these on. It stores only the instructions and the custom
knowledge:

| What                                           | Deepgram | Anthropic |
| ---------------------------------------------- | -------- | --------- |
| The voice recording                            | Yes      |           |
| Names and terms from the custom knowledge      | Yes      | Yes       |
| Names imported from the contacts               | Yes      | Yes       |
| The rest of the custom knowledge               |          | Yes       |
| The transcript                                 |          | Yes       |
| The text around the cursor                     |          | Yes       |
| The name of the app in use, Mac only           |          | Yes       |
| The person's own instructions                  |          | Yes       |

- Deepgram turns the recording into text, and uses the names to spell them
  right.
- Anthropic corrects the text, and uses the rest to get it right.
- Neither gets the account or its email address.
- Contact names leave the device only with a dictation. Phone numbers and other
  details are never read.
- How long they keep it follows from their own rules:
  [Deepgram](https://deepgram.com/privacy) and
  [Anthropic](https://privacy.claude.com/en/articles/7996866-how-long-do-you-store-my-organization-s-data).

## After a dictation

- Seconds of audio and characters of text for each day: for the daily limits and
  the usage page. Stored.

## While "Share usage statistics" is on

These go to telemetry, which keeps them. They show how Yap is used over time and
what goes wrong:

- When the app is opened, and when a dictation finishes, fails or is cancelled
- How it was started, how long the text took, and the kind of problem
- The version of the app and the system, and the kind of device
- The country, which Vercel finds from the IP address
- The seconds, characters, words and AI tokens of each dictation, also from the
  website
- When a daily limit stops somebody, and when the keyboard is turned on
- A hash of the account's ID with each of these, to count people

## Saving instructions and custom knowledge

- The person's own instructions: to correct their texts the way they want.
  Stored until they are reset.
- The custom knowledge: to have it on all their devices. Stored until they
  delete the text.

## With every request

- IP address: it reaches Vercel, which runs the service. Yap reads only the
  country, and stores no IP address.

## What stays on the device

- The last 100 texts
- Names imported from the contacts, apart from what a dictation sends
- What is typed on the keyboard, apart from the text around the cursor in a
  dictation, and the recent emoji
- Settings, and the session token

## How a person stops it

| What they do                     | What happens                              |
| -------------------------------- | ----------------------------------------- |
| Turn off Share usage statistics  | This device sends no more statistics      |
| Turn off Use nearby text         | No text around the cursor or name of app  |
| Stop data processing, on iPhone  | Dictating stops until they allow it again |
| Log out                          | The device deletes texts and knowledge    |
| Delete the account               | Everything stored with it is deleted      |

Statistics stay after the account is deleted. They are de-identified then,
because the ID behind their hash is gone.

## When this changes

- [ ] Update this folder
- [ ] Update the privacy policy and its date, in
      `service/web/src/privacy_page.tsx`
- [ ] Update `Phone/PrivacyInfo.xcprivacy`
- [ ] Update App Privacy in App Store Connect
- [ ] If a company receives something new, update the iPhone app's
      `AgreementPage` and raise `DataAgreement.version`, so that it asks again
