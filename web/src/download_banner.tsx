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
      className="flex flex-wrap items-center justify-center gap-x-4 gap-y-2 border-b border-separator bg-surface px-4 py-2 text-sm"
    >
      <span className="font-medium">Dictate into any app with Yap for Mac.</span>
      <div className="flex gap-1">
        <a className={buttonVariants({ size: "sm", variant: "tertiary" })} href={DOWNLOAD_URL}>
          Download
        </a>
        <Button size="sm" variant="ghost" onPress={() => hideFor(REMIND_AFTER_DAYS)}>
          Remind me later
        </Button>
        <Button size="sm" variant="ghost" onPress={() => hideFor(HIDDEN_DAYS)}>
          Hide
        </Button>
      </div>
    </aside>
  );
}
