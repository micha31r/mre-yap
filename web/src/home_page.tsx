import { Button, Card, buttonVariants } from "@heroui/react";
import { Logo } from "@mre/auth-web";
import type { ReactNode } from "react";

import { HomeDemo } from "./home_demo";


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
  const actions = (
    <div className="flex flex-wrap justify-center gap-3">
      <a href={downloadUrl} className={buttonVariants({ size: "lg" })}>
        Download for Mac
      </a>
      <Button size="lg" variant="tertiary" onPress={onLogIn}>
        Open the web app
      </Button>
    </div>
  );

  return (
    <>
      <header className="sticky top-0 z-10 bg-background">
        <div className="mx-auto flex h-16 max-w-6xl items-center justify-between px-4 sm:px-6">
          <div className="flex items-center gap-2.5 font-semibold tracking-tight">
            <Logo className="size-6" />
            Yap
          </div>
          <Button variant="tertiary" onPress={onLogIn}>
            Log in
          </Button>
        </div>
      </header>
      <main className="mx-auto max-w-6xl px-4 sm:px-6">
        <section className="flex flex-col items-center pt-10 text-center sm:pt-14">
          <h1 className="text-5xl leading-none font-medium tracking-tighter sm:text-7xl lg:text-[5rem]">
            You talk. <span className="inline-block">Yap types.</span>
          </h1>
          <p className="mt-4 mb-7 text-lg text-balance text-muted">
            Hold a key, speak, and let go. Clean text lands in the app you are in.
          </p>
          {actions}
        </section>
        <section aria-label="How it works" className="pt-10 sm:pt-12">
          <HomeDemo />
        </section>

        <section className="pt-28 sm:pt-40">
          <h2 className="mb-10 text-4xl leading-none font-medium tracking-tighter text-balance sm:mb-12 sm:text-[3.375rem]">
            It writes what you meant.
          </h2>
          <div className="grid gap-4 md:grid-cols-2">
            <Feature title="No filler words" description="Ums, repeats and false starts are left out.">
              <p className="text-muted">
                <s>um so</s> can we move it to <s>monday no</s> tuesday
              </p>
              <p className="font-medium">Can we move it to Tuesday?</p>
            </Feature>
            <Feature
              title="Names spelled right"
              description="Taken from your list, and the text around your cursor."
            >
              <p className="text-muted">ask shivon and win to join</p>
              <p className="font-medium">Ask Siobhán and Nguyen to join.</p>
            </Feature>
            <Feature
              className="md:col-span-2 md:grid md:grid-cols-3 md:*:last:col-span-2"
              title="Your own instructions"
              description="Tell Yap how to write, in plain words."
            >
              <dl className="flex flex-col gap-5">
                {INSTRUCTION_EXAMPLES.map(({ instruction, text }) => (
                  <div key={instruction} className="grid gap-1 sm:grid-cols-2 sm:items-baseline">
                    <dt className="text-base text-muted">{instruction}</dt>
                    <dd className="font-medium">{text}</dd>
                  </div>
                ))}
              </dl>
            </Feature>
          </div>
        </section>

        <section className="flex flex-col items-center gap-10 py-32 text-center sm:py-48">
          <h2 className="text-5xl leading-none font-medium tracking-tighter sm:text-7xl lg:text-[5rem]">
            Start talking.
          </h2>
          {actions}
        </section>
      </main>
    </>
  );
}

type FeatureProps = {
  title: string;
  description: string;
  className?: string;
  children: ReactNode;
};

function Feature({ title, description, className = "", children }: FeatureProps) {
  return (
    <Card className={`gap-8 p-6 sm:p-8 ${className}`}>
      <div>
        <h3 className="text-xl font-medium tracking-tight">{title}</h3>
        <p className="mt-1 text-balance text-muted">{description}</p>
      </div>
      <div className="flex grow flex-col justify-center gap-4 rounded-xl bg-background p-6 text-lg tracking-tight text-balance sm:p-8">
        {children}
      </div>
    </Card>
  );
}
