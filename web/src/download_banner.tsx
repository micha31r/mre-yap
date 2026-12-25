import { Xmark } from "@gravity-ui/icons";
import { Button, buttonVariants } from "@heroui/react";
import { useStoredValue } from "@mre/auth-web";


const DAY_MILLISECONDS = 24 * 60 * 60 * 1000;
const HIDDEN_DAYS = 30;
const REMIND_AFTER_DAYS = 1;

// Replace this with the address of the Mac app's zip once it can be downloaded.
export const DOWNLOAD_URL = "#";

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
      className="sticky top-0 z-10 flex flex-wrap items-center gap-x-3 gap-y-2 border-b border-separator bg-surface px-4 py-2 text-sm"
    >
      <img alt="" className="size-9 drop-shadow-sm" src="/app_icon.png" />
      <span className="font-medium">Dictate into any app with Yap for Mac.</span>
      <a className={buttonVariants({ size: "sm", variant: "tertiary" })} href={DOWNLOAD_URL}>
        Download
      </a>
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
