import { Button, buttonVariants } from "@heroui/react";
import { Logo } from "@mre/auth-web";

import { GlassPanels } from "./glass_panels";


const INSTRUCTION_EXAMPLES = [
  { instruction: "Write times as digits.", text: "Let’s meet at 3." },
  { instruction: "No capitals, no periods.", text: "let’s meet at three" },
  { instruction: "Translate everything into French.", text: "Retrouvons-nous à trois heures." },
];

type HomePageProps = {
  downloadUrl: string;
  onLogIn: () => void;
};

export function HomePage({ downloadUrl, onLogIn }: HomePageProps) {
  return (
    <div className="overflow-x-clip">
      <div className="mx-auto max-w-7xl px-6 sm:px-10">
        <header className="flex h-16 items-center justify-between">
          <div className="flex items-center gap-2.5 font-semibold tracking-tight">
            <Logo className="size-6" />
            Yap
          </div>
          <Button variant="tertiary" onPress={onLogIn}>
            Log in
          </Button>
        </header>
        <main>
          <section className="grid grid-cols-1 lg:*:[grid-area:1/1]">
            <div className="z-10 justify-self-start pt-14 sm:pt-20">
              <h1 className="text-5xl leading-none font-semibold tracking-tighter sm:text-7xl xl:text-8xl">
                You talk.
                <br />
                Yap types.
              </h1>
              <p className="mt-6 max-w-xs text-lg text-balance text-muted">
                Hold a key, speak, and let go. Clean text lands in the app you are in.
              </p>
              <div className="mt-8 flex flex-wrap gap-3">
                <a href={downloadUrl} className={buttonVariants({ size: "lg" })}>
                  Download for Mac
                </a>
                <Button size="lg" variant="tertiary" onPress={onLogIn}>
                  Open the web app
                </Button>
              </div>
            </div>
            <GlassPanels />
          </section>
          <section className="grid gap-10 py-24 sm:py-32 lg:grid-cols-[2fr_3fr]">
            <h2 className="text-3xl font-semibold tracking-tight text-balance sm:text-4xl">
              Write your own instructions.
            </h2>
            <dl className="border-t border-border">
              {INSTRUCTION_EXAMPLES.map(({ instruction, text }) => (
                <div
                  key={instruction}
                  className="grid gap-1 border-b border-border py-6 sm:grid-cols-2 sm:items-baseline"
                >
                  <dt className="font-mono text-sm text-muted">- {instruction}</dt>
                  <dd className="text-xl font-medium tracking-tight">{text}</dd>
                </div>
              ))}
            </dl>
          </section>
        </main>
      </div>
    </div>
  );
}
