import { Button, Link, buttonVariants } from "@heroui/react";
import { openLogIn } from "mre-core/auth";
import { HomeFeature, HomeLayout, HomeList, TypedText } from "mre-core/ui";

import { DOWNLOAD_URL } from "./download_banner";
import { HomeDemo } from "./home_demo";


const INSTRUCTION_EXAMPLES = [
  { label: "Write times as digits.", text: "Let’s meet at 3." },
  { label: "No capitals, no periods.", text: "let’s meet at three" },
  { label: "Translate everything into French.", text: "Retrouvons-nous à trois heures." },
];

export function HomePage() {
  return (
    <HomeLayout
      appName="Yap"
      onLogIn={openLogIn}
      title={
        <>
          You talk. <span className="inline-block">Yap types.</span>
        </>
      }
      description="Hold a key, speak, and let go. Clean text lands in the app you are in."
      actions={
        <div className="flex flex-wrap justify-center gap-3">
          <a href={DOWNLOAD_URL} className={buttonVariants({ size: "lg" })}>
            Download for Mac
          </a>
          <Button size="lg" variant="tertiary" onPress={openLogIn}>
            Open the web app
          </Button>
        </div>
      }
      demo={<HomeDemo />}
      featuresTitle="Reads like you typed it."
      features={
        <>
          <HomeFeature
            title="No filler words."
            description="Ums, repeats and false starts are left out."
          >
            <Dictation
              spoken={[
                { text: "um so", isLeftOut: true },
                { text: "can we move it to" },
                { text: "monday no", isLeftOut: true },
                { text: "tuesday" },
              ]}
              written="Can we move it to Tuesday?"
            />
          </HomeFeature>
          <HomeFeature
            title="Names spelled right."
            description="Taken from your list, and the text around your cursor."
          >
            <Dictation
              spoken={[{ text: "ask shivon and win to join" }]}
              written="Ask Siobhán and Nguyen to join."
            />
          </HomeFeature>
          <HomeFeature
            isWide
            title="Your own instructions."
            description="Tell Yap how to write, in plain words."
          >
            <HomeList rows={INSTRUCTION_EXAMPLES} />
          </HomeFeature>
        </>
      }
      closing="Start talking."
      footer={
        <>
          <Link className="text-sm text-muted" href="/privacy">
            Privacy
          </Link>
          <Link className="text-sm text-muted" href="/support">
            Help
          </Link>
        </>
      }
    />
  );
}

const WORD_MILLISECONDS = 180;

type DictationProps = {
  spoken: { text: string; isLeftOut?: boolean }[];
  written: string;
};

/**
 * Shows what was said word by word, crosses out what is left out, and types the
 * result.
 */
function Dictation({ spoken, written }: DictationProps) {
  const words = spoken.flatMap(({ text, isLeftOut }) =>
    text.split(" ").map((word) => ({ word, isLeftOut })),
  );
  const spokenEnd = words.length * WORD_MILLISECONDS + 300;
  const writtenStart = spokenEnd + 500;

  return (
    <>
      <p className="self-end rounded-2xl bg-neutral-900 px-5 py-3 text-balance text-neutral-100 dark:bg-black/40">
        {words.map(({ word, isLeftOut }, index) => (
          <span
            key={index}
            className="home-appear"
            style={{ animationDelay: `${index * WORD_MILLISECONDS}ms` }}
          >
            {isLeftOut ? (
              <s className="home-leave-out" style={{ animationDelay: `${spokenEnd}ms` }}>
                {word}
              </s>
            ) : (
              word
            )}{" "}
          </span>
        ))}
      </p>
      <p
        className="home-appear self-start rounded-2xl bg-surface px-5 py-3 text-balance shadow-lg shadow-black/5 dark:bg-default"
        style={{ animationDelay: `${writtenStart}ms` }}
      >
        <TypedText delay={writtenStart + 200}>{written}</TypedText>
      </p>
    </>
  );
}
