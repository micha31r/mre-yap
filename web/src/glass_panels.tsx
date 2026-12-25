import { useEffect, useState } from "react";
import type { CSSProperties, ReactNode } from "react";

import "./home_page.css";


const PANEL_COUNT = 5;

type CutProps = {
  words: string;
  kind: "filler" | "correction";

  // The rest of the line.
  children: ReactNode;
};

/**
 * Words that fade out before the rest of the line moves into their place. The box
 * that moves is as wide as the words, so the distance needs no measuring.
 */
function Cut({ words, kind, children }: CutProps) {
  return (
    <span className="relative inline-block">
      <span className={`glass-${kind}`}>{words}</span>
      <span className="glass-rest absolute inset-0">
        <span className="absolute left-full">{children}</span>
      </span>
    </span>
  );
}

function Sentence() {
  return (
    <p className="glass-sentence">
      <Cut words="um so " kind="filler">
        <span className="relative inline-block">
          <span className="glass-raw">lets</span>
          <span className="glass-clean absolute right-0">Let’s</span>
        </span>{" "}
        <Cut words="uh " kind="filler">
          meet at{" "}
          <Cut words="two no wait " kind="correction">
            three
            <span className="glass-clean">
              .<span className="glass-caret" />
            </span>
          </Cut>
        </Cut>
      </Cut>
    </p>
  );
}

/**
 * Speech falls through panes of glass, and each one takes away what should not be
 * written.
 */
export function GlassPanels() {
  const [isFontLoaded, setIsFontLoaded] = useState(false);

  // Chrome can keep the distances of the first font when Inter arrives after the
  // animation has started.
  useEffect(() => {
    document.fonts.load('500 1em "Inter Variable"').finally(() => setIsFontLoaded(true));
  }, []);

  return (
    <div aria-hidden className={`glass-stage ${isFontLoaded ? "" : "glass-paused"}`}>
      <div className="glass-stack">
        {Array.from({ length: PANEL_COUNT }, (_, index) => (
          <div key={index} className="glass-panel" style={{ "--panel": index } as CSSProperties}>
            <div className="glass-frost absolute inset-0 overflow-hidden rounded-[inherit]" />
            <div className="glass-finish glass-clean absolute inset-0 rounded-[inherit]" />
            <div className="glass-rim absolute inset-0 rounded-[inherit]" />
            <Sentence />
          </div>
        ))}
      </div>
    </div>
  );
}
