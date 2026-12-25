import { Check, Copy } from "@gravity-ui/icons";
import { Button, Card } from "@heroui/react";
import { useStoredValue } from "@mre/auth-web";
import { useEffect, useState } from "react";


const STORAGE_KEY = "recent_texts";
const MOST_TEXTS = 100;
const COPIED_MILLISECONDS = 2000;

type RecentText = {
  id: string;
  text: string;
  createdAt: number;
};

function parseTexts(storedTexts: string | null): RecentText[] {
  return storedTexts === null ? [] : JSON.parse(storedTexts);
}

export function deleteRecentTexts() {
  localStorage.removeItem(STORAGE_KEY);
}

/**
 * The latest texts, oldest first. They are only kept in this browser.
 */
export function useRecentTexts() {
  const [storedTexts, setStoredTexts] = useStoredValue(STORAGE_KEY);

  function addRecentText(text: string) {
    const newText: RecentText = {
      id: crypto.randomUUID(),
      text,
      createdAt: Date.now(),
    };

    // Another tab can have added a text while this one was on its way.
    const currentTexts = parseTexts(localStorage.getItem(STORAGE_KEY));
    setStoredTexts(JSON.stringify([...currentTexts, newText].slice(-MOST_TEXTS)));
  }

  return {
    recentTexts: parseTexts(storedTexts),
    addRecentText,
    clearRecentTexts: () => setStoredTexts(null),
  };
}

function describeTime(time: Date): string {
  const isToday = time.toDateString() === new Date().toDateString();
  return time.toLocaleString([], {
    dateStyle: isToday ? undefined : "medium",
    timeStyle: "short",
  });
}

export function RecentTextCard({ recentText }: { recentText: RecentText }) {
  const time = new Date(recentText.createdAt);

  return (
    <Card>
      <Card.Content>
        <p className="wrap-anywhere text-pretty whitespace-pre-wrap">{recentText.text}</p>
      </Card.Content>
      <Card.Footer className="justify-between">
        <time className="text-sm text-muted" dateTime={time.toISOString()}>
          {describeTime(time)}
        </time>
        <CopyButton text={recentText.text} />
      </Card.Footer>
    </Card>
  );
}

function CopyButton({ text }: { text: string }) {
  const [isCopied, setIsCopied] = useState(false);

  useEffect(() => {
    if (!isCopied) {
      return;
    }

    const timer = setTimeout(() => setIsCopied(false), COPIED_MILLISECONDS);

    return () => clearTimeout(timer);
  }, [isCopied]);

  async function copyText() {
    await navigator.clipboard.writeText(text);
    setIsCopied(true);
  }

  return (
    <Button size="sm" variant="tertiary" onPress={copyText}>
      {isCopied ? <Check /> : <Copy />}
      {isCopied ? "Copied" : "Copy"}
    </Button>
  );
}
