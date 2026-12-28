import { Link } from "@heroui/react";
import { LinkButton } from "mre-core/ui";

import { DOWNLOAD_URL } from "./download_banner";
import { countDownload } from "./site_events";


export const CONTACT_EMAIL = "hey@michaelren.dev";

// The same parts on every page for visitors.
export const SITE = {
  appName: "Yap",
  repositoryUrl: "https://github.com/micha31r/mre-yap",
  logInHref: "/login",
  actions: (
    <div className="flex flex-wrap justify-center gap-3">
      <LinkButton href={DOWNLOAD_URL} size="lg" onPress={countDownload}>
        Download for Mac
      </LinkButton>
      <LinkButton href="/login" size="lg" variant="tertiary">
        Open the web app
      </LinkButton>
    </div>
  ),
  closing: "Start talking.",
  footer: (
    <>
      <Link className="text-sm text-muted" href="/privacy">
        Privacy
      </Link>
      <Link className="text-sm text-muted" href="/support">
        Help
      </Link>
    </>
  ),
};
