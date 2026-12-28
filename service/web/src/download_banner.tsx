import { Xmark } from "@gravity-ui/icons";
import { Button } from "@heroui/react";
import { LinkButton, useStoredValue } from "mre-core/ui";

import { countDownload } from "./site_events";


const DAY_MILLISECONDS = 24 * 60 * 60 * 1000;
const HIDDEN_DAYS = 30;
const REMIND_AFTER_DAYS = 1;

// The newest release, which scripts/release.sh makes.
export const DOWNLOAD_URL =
  "https://github.com/micha31r/mre-yap/releases/latest/download/Yap.zip";

export function DownloadBanner() {
  const [hiddenUntil, setHiddenUntil] = useStoredValue("download_banner_hidden_until");
  const isMac = navigator.userAgent.includes("Macintosh");

  if (!isMac || Date.now() < Number(hiddenUntil)) {
    return null;
  }

  function hideFor(days: number) {
    setHiddenUntil(String(Date.now() + days * DAY_MILLISECONDS));
  }

  return (
    <aside
      aria-label="Download"
      className="flex min-h-14 flex-wrap items-center gap-x-3 gap-y-2 border-b border-separator bg-surface px-4 text-sm max-md:py-2"
    >
      <img alt="" className="size-9 drop-shadow-sm" src="/app_icon.png" />
      <span className="font-medium">Dictate into any app with Yap for Mac.</span>
      <LinkButton href={DOWNLOAD_URL} size="sm" variant="tertiary" onPress={countDownload}>
        Download
      </LinkButton>
      <div className="ms-auto flex gap-1">
        <Button
          className="text-muted"
          size="sm"
          variant="ghost"
          onPress={() => hideFor(REMIND_AFTER_DAYS)}
        >
          Remind me later
        </Button>
        <Button
          isIconOnly
          aria-label="Hide"
          className="text-muted"
          size="sm"
          variant="ghost"
          onPress={() => hideFor(HIDDEN_DAYS)}
        >
          <Xmark />
        </Button>
      </div>
    </aside>
  );
}
