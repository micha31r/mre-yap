# App Store privacy

The answers under App Privacy in App Store Connect, and the reasons for them.
`Phone/PrivacyInfo.xcprivacy` holds the same answers. App Store Connect takes
changes at any time, without a new version of the app.

## The answers

Tick these purposes, and no others:

| Data type             | App Functionality | Analytics |
| --------------------- | ----------------- | --------- |
| Audio Data            | Yes               |           |
| Contacts              | Yes               |           |
| Email Address         | Yes               |           |
| Other Data Types      | Yes               |           |
| Other User Content    | Yes               |           |
| Other Diagnostic Data | Yes               | Yes       |
| Other Usage Data      | Yes               | Yes       |
| Performance Data      | Yes               | Yes       |
| User ID               | Yes               | Yes       |
| Coarse Location       |                   | Yes       |
| Product Interaction   | Yes               | Yes       |

For every type:

- [ ] Linked to the user's identity: Yes
- [ ] Used for tracking: No

## What each type is in Yap

- Audio Data: the voice recording.
- Contacts: the names that the person imports.
- Email Address: what the person logs in with.
- Other Data Types: the password's hash, two-factor authentication and the
  signed agreement. Apple has no type of its own for them.
- Other User Content: transcripts, the text around the cursor, custom knowledge
  and instructions.
- Other Diagnostic Data: the kind of problem, the versions of the app and the
  system, and the kind of device.
- Other Usage Data: seconds of audio and characters of text. They are for the
  daily limits and the statistics.
- Performance Data: how long the text took.
- User ID: the account's ID. The service finds the account by it, and telemetry
  counts people by its hash.
- Coarse Location: the country.
- Product Interaction: opening the app, and how a dictation started and ended.
  It also shows when dictations fail, which Apple counts as App Functionality.

## Why all of it is linked

Apple accepts "No" only when a person's identifiers are removed before the data
is collected, and nobody can match the two again. In Yap:

- Every request carries the session, so the service knows the account.
- Every item in telemetry has a hash of the account's ID. It is always the same
  for one account, and whoever runs both services can make it again.

## Why none of it is for tracking

Tracking means joining the data with data from other companies for ads, or
giving it to a data broker. Yap has no ads and does neither.

## Why none of it is for marketing

Yap only emails codes, to confirm an address or reset a password. When a mailing
list starts, tick Developer's Advertising or Marketing for Email Address.

## Not declared

- Emails or Text Messages: the text around the cursor can be part of one, but
  Apple counts free text as Other User Content.
- Name: an account has only an email address.
- Device ID: the kind of device, such as `iPhone18,1`, is the same for every
  device of that kind.
- Precise Location: Yap knows only the country.
- Crash Data: only Apple collects it.
- Customer Support: people write an email, outside the app.
- Sensitive Info: Yap never asks for it, and Apple counts what people say as
  Audio Data.

The definitions are in Apple's
[App privacy details](https://developer.apple.com/app-store/app-privacy-details/).
