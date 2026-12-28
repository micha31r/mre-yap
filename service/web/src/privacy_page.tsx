import { PrivacyPage as PrivacyPolicy } from "mre-core/pages";

import { CONTACT_EMAIL, SITE } from "./site";


const COLLECTED = `
- your email address, password and two-factor authentication details;
- when you dictate, your voice recordings and transcripts, the text around your cursor and the
  name of the app you are using;
- the instructions, names and knowledge you add, including names from your contacts;
- statistics about how you use our apps: when you open them and dictate, how long it takes, any
  errors, the version of the app, your device and its system, and your country, which we work out
  from your IP address;
- how many people sign up, delete their account, visit our website and download our apps, and
  which websites they come from, without recording who they are;
- how much you use Yap, a record of your consent, and technical information such as your IP
  address.
`;

const RECIPIENTS = `
- [Deepgram](https://deepgram.com/privacy), which receives your recordings and the names and
  terms you add, to turn speech into text;
- [Anthropic](https://www.anthropic.com/legal/privacy), which receives your transcripts, the text
  around your cursor, the name of the app, and the instructions, names and knowledge you add, to
  correct the text with AI;
- Service providers that host our service and send our emails;`;

const RECIPIENT_DETAILS = `
You can withdraw your permission to send your data to Deepgram and Anthropic at any time, by
stopping data processing in the settings of the iPhone app, or by no longer dictating with Yap.
`;

const RETENTION = `
We do not keep your recordings or transcripts on our server. We keep your account, instructions,
custom knowledge and daily usage until you delete your account, which you can do in the settings
of the website or the iPhone app.

Statistics about how you use Yap never include what you say or your email address. We keep them
after you delete your account, but can then no longer link them to you. You can turn them off in
the settings.
`;

export function PrivacyPage() {
  return (
    <PrivacyPolicy
      {...SITE}
      email={CONTACT_EMAIL}
      location="Melbourne, Australia"
      updatedOn="28 December 2026"
      collected={COLLECTED}
      sources="via our website <https://yap.mre.to> and via our apps for Mac and iPhone"
      secondaryPurposes="usage limits, statistics and improving our apps"
      sensitive="What you dictate may include Sensitive information."
      recipients={RECIPIENTS}
      recipientDetails={RECIPIENT_DETAILS}
      retention={RETENTION}
    />
  );
}
