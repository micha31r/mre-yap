import { PrivacyPage as PrivacyPolicy } from "mre-core/pages";

import { CONTACT_EMAIL, SITE } from "./site";


const COLLECTED = `
- your email address, password and two-factor authentication details
- when you dictate, your voice recordings and transcripts, the text around your cursor and the
  name of the app you are using
- the instructions, names and knowledge you add, including names from your contacts
- how much you use Yap, a record of your consent, and technical information such as your IP
  address.
`;

const RECIPIENTS = `
- [Deepgram](https://deepgram.com/privacy), which receives your recordings and the names and
  terms you add, to turn speech into text
- [Anthropic](https://www.anthropic.com/legal/privacy), which receives your transcripts, the text
  around your cursor, the name of the app, and the instructions, names and knowledge you add, to
  correct the text with AI
- Service providers that host our service and send our emails`;

const RECIPIENT_DETAILS = `
Deepgram, Anthropic and our service providers are likely to be located in the United States.

You can withdraw your permission to send your data to Deepgram and Anthropic at any time, by
stopping data processing in the settings.
`;

const RETENTION = `
We do not keep your recordings or transcripts on our server. We keep your account, instructions
and daily usage until you delete your account, which you can do in the settings of the website or
the iPhone app. Statistics about each dictation are deleted after 90 days.
`;

export function PrivacyPage() {
  return (
    <PrivacyPolicy
      {...SITE}
      email={CONTACT_EMAIL}
      location="Melbourne, Australia"
      updatedOn="27 December 2026"
      collected={COLLECTED}
      sources="via our website <https://yap.mre.to>, via our apps for Mac and iPhone"
      secondaryPurposes="usage limits and statistics"
      sensitive="What you dictate may include Sensitive information."
      aboutOthers="when someone who uses Yap adds names from their contacts"
      recipients={RECIPIENTS}
      recipientDetails={RECIPIENT_DETAILS}
      retention={RETENTION}
    />
  );
}
