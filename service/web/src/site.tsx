import { Button, Link, buttonVariants } from "@heroui/react";

import { DOWNLOAD_URL } from "./download_banner";


function openWebApp() {
  window.location.assign("/#log-in");
}

// The same parts on every page for visitors.
export const SITE = {
  appName: "Yap",
  repositoryUrl: "https://github.com/micha31r/mre-yap",
  onLogIn: openWebApp,
  actions: (
    <div className="flex flex-wrap justify-center gap-3">
      <a href={DOWNLOAD_URL} className={buttonVariants({ size: "lg" })}>
        Download for Mac
      </a>
      <Button size="lg" variant="tertiary" onPress={openWebApp}>
        Open the web app
      </Button>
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
