import { apiRequest } from "mre-core/auth";

import { sharesStatistics } from "./usage_statistics";


type SiteEventName = "site.visited" | "app.downloaded";

// Where the visitor came from, or empty. The browser forgets it when the tab closes, so
// opening more pages is still one visit.
const SOURCE_KEY = "visit_source";
const LONGEST_SOURCE = 100;

export function countVisit() {
  if (sessionStorage.getItem(SOURCE_KEY) === null) {
    sessionStorage.setItem(SOURCE_KEY, findSource());
    sendEvent("site.visited");
  }
}

export function countDownload() {
  sendEvent("app.downloaded");
}

function findSource(): string {
  const parameters = new URLSearchParams(location.search);
  const campaign = parameters.get("utm_source") ?? parameters.get("ref");
  const source = campaign ?? readHost(document.referrer);
  return source.trim().toLowerCase().slice(0, LONGEST_SOURCE);
}

function readHost(address: string): string {
  if (!URL.canParse(address)) {
    return "";
  }

  const { hostname } = new URL(address);
  return hostname === location.hostname ? "" : hostname.replace(/^www\./, "");
}

function sendEvent(name: SiteEventName) {
  if (!sharesStatistics()) {
    return;
  }

  const source = sessionStorage.getItem(SOURCE_KEY) || undefined;

  // Nobody should notice when an event is lost.
  apiRequest("POST", "/v1/site_events", { name, source }).catch(() => {});
}
