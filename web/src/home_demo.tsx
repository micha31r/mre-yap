import { Pause, Play } from "@gravity-ui/icons";
import { Button, Tabs } from "@heroui/react";
import { Logo } from "@mre/auth-web";
import { useEffect, useState } from "react";
import type { ReactNode } from "react";

import "./home_demo.css";


type Phase = "idle" | "listening" | "working" | "written";

type Scene = {
  id: string;
  label: string;
  title: string;
  spoken: string;
  written: string;
};

const SCENES: Scene[] = [
  {
    id: "chat",
    label: "Chat",
    title: "Priya",
    spoken: "um yeah lets do two no wait three",
    written: "Yeah, let’s do three",
  },
  {
    id: "email",
    label: "Email",
    title: "New message",
    spoken: "hi shivon the uh launch is now friday can you send the the final logo by wednesday thanks",
    written:
      "Hi Siobhán,\n\nThe launch is now Friday. Can you send the final logo by Wednesday?\n\nThanks",
  },
  {
    id: "note",
    label: "Note",
    title: "Notes",
    spoken: "things to pack passports um chargers and uh a gift for mum",
    written: "Things to pack:\n•  Passports\n•  Chargers\n•  A gift for Mum",
  },
];

const WORD_MILLISECONDS = 230;

const NEXT_PHASE: Record<Phase, Phase> = {
  idle: "listening",
  listening: "working",
  working: "written",
  written: "idle",
};

function measurePhase(phase: Phase, scene: Scene) {
  switch (phase) {
    case "idle":
      return 1000;
    case "listening":
      return scene.spoken.split(" ").length * WORD_MILLISECONDS + 500;
    case "working":
      return 900;
    case "written":
      return 3500;
  }
}

/**
 * Plays how Yap is used: hold the key, speak, let go, and the text is there.
 */
export function HomeDemo() {
  const [isStill] = useState(() => matchMedia("(prefers-reduced-motion: reduce)").matches);
  const [isPlaying, setIsPlaying] = useState(!isStill);
  const [phase, setPhase] = useState<Phase>(isStill ? "written" : "idle");
  const [sceneIndex, setSceneIndex] = useState(0);
  const scene = SCENES[sceneIndex];

  useEffect(() => {
    if (!isPlaying) {
      return;
    }

    const timer = setTimeout(() => {
      setPhase(NEXT_PHASE[phase]);

      if (phase === "written") {
        setSceneIndex((sceneIndex + 1) % SCENES.length);
      }
    }, measurePhase(phase, scene));

    return () => clearTimeout(timer);
  }, [isPlaying, phase, scene, sceneIndex]);

  function showScene(id: string) {
    setSceneIndex(SCENES.findIndex((other) => other.id === id));
    setPhase(isPlaying ? "idle" : "written");
  }

  function togglePlaying() {
    setIsPlaying(!isPlaying);
    setPhase(isPlaying ? "written" : "idle");
  }

  return (
    <Tabs
      className="items-center gap-4"
      selectedKey={scene.id}
      onSelectionChange={(id) => showScene(String(id))}
    >
      <div className="order-last flex items-center gap-2">
        <Tabs.ListContainer>
          <Tabs.List aria-label="Examples">
            {SCENES.map(({ id, label }) => (
              <Tabs.Tab key={id} id={id}>
                {label}
                <Tabs.Indicator />
              </Tabs.Tab>
            ))}
          </Tabs.List>
        </Tabs.ListContainer>
        <Button
          isIconOnly
          aria-label={isPlaying ? "Pause" : "Play"}
          variant="tertiary"
          onPress={togglePlaying}
        >
          {isPlaying ? <Pause /> : <Play />}
        </Button>
      </div>
      <div className="relative isolate flex w-full flex-col items-center overflow-hidden rounded-2xl px-4 pt-6 pb-5 sm:rounded-3xl sm:px-12 sm:pt-10">
        <img
          alt=""
          className="absolute inset-0 -z-10 size-full object-cover dark:brightness-75"
          src="/home_backdrop.webp"
        />
        {SCENES.map(({ id, title }) => (
          <Tabs.Panel key={id} className="w-full max-w-3xl p-0" id={id}>
            <Window title={title}>
              <SceneContent id={id}>
                {phase === "written" ? (
                  <span className="animate-[home-appear_200ms]">{scene.written}</span>
                ) : null}
                <Caret />
              </SceneContent>
            </Window>
          </Tabs.Panel>
        ))}
        <Speech scene={scene} phase={phase} />
        <div aria-hidden className="relative">
          <Key isPressed={phase === "listening"} />
          <Widget phase={phase} />
        </div>
      </div>
    </Tabs>
  );
}

type WindowProps = {
  title: string;
  children: ReactNode;
};

function Window({ title, children }: WindowProps) {
  return (
    <div className="flex h-80 flex-col overflow-hidden rounded-xl bg-surface text-sm shadow-2xl ring-1 ring-black/10 sm:h-72 sm:text-base">
      <div className="relative flex h-10 shrink-0 items-center justify-center border-b border-separator text-sm font-medium">
        <div className="absolute left-4 flex gap-2">
          {["close", "minimize", "zoom"].map((button) => (
            <span key={button} className="size-3 rounded-full bg-default" />
          ))}
        </div>
        {title}
      </div>
      {children}
    </div>
  );
}

type SceneContentProps = {
  id: string;

  // The text at the cursor.
  children: ReactNode;
};

function SceneContent({ id, children }: SceneContentProps) {
  switch (id) {
    case "chat":
      return (
        <div className="flex grow flex-col gap-2 p-4 sm:p-6">
          <p className="mt-auto w-fit rounded-2xl bg-default px-4 py-2">Coffee today?</p>
          <p className="w-fit rounded-2xl bg-default px-4 py-2">What time works for you?</p>
          <p className="mt-4 rounded-2xl px-4 py-2.5 ring-1 ring-border">{children}</p>
        </div>
      );
    case "email":
      return (
        <div className="px-4 sm:px-6">
          <p className="border-b border-separator py-2.5">
            <span className="text-muted">To</span> Siobhán Byrne
          </p>
          <p className="border-b border-separator py-2.5">
            <span className="text-muted">Subject</span> New launch date
          </p>
          <p className="py-4 whitespace-pre-line">{children}</p>
        </div>
      );
    default:
      return (
        <div className="p-6 sm:px-12 sm:py-8">
          <p className="mb-4 text-2xl font-semibold tracking-tight">Lisbon</p>
          <p className="leading-relaxed whitespace-pre-line">{children}</p>
        </div>
      );
  }
}

function Caret() {
  return (
    <span
      aria-hidden
      className="ml-px inline-block h-[1.2em] w-0.5 animate-[home-blink_1.1s_steps(1)_infinite] bg-focus align-[-0.22em] motion-reduce:animate-none"
    />
  );
}

type SpeechProps = {
  scene: Scene;
  phase: Phase;
};

function Speech({ scene, phase }: SpeechProps) {
  return (
    <div className="flex h-24 items-center text-center sm:h-18">
      {phase === "listening" ? (
        <p className="max-w-xl rounded-xl bg-black/60 px-4 py-2 text-sm text-balance text-white sm:text-base">
          {scene.spoken.split(" ").map((word, index) => (
            <span
              key={index}
              className="animate-[home-appear_200ms_backwards]"
              style={{ animationDelay: `${index * WORD_MILLISECONDS}ms` }}
            >
              {word}{" "}
            </span>
          ))}
        </p>
      ) : null}
    </div>
  );
}

function Key({ isPressed }: { isPressed: boolean }) {
  return (
    <span
      className={`absolute right-full mr-3 flex size-11 items-end rounded-lg bg-white p-1.5 text-sm leading-none font-medium text-neutral-800 transition-all duration-100 ${isPressed ? "translate-y-0.5 brightness-90" : "shadow-[0_3px_0_var(--color-neutral-400)]"}`}
    >
      fn
    </span>
  );
}

const LEVELS = [0.4, 0.7, 0.5, 1, 0.8, 0.6, 0.9, 0.5, 1, 0.7, 0.45, 0.6];

/**
 * The widget of the Mac app, which is always dark.
 */
function Widget({ phase }: { phase: Phase }) {
  const isIdle = phase === "idle" || phase === "written";

  return (
    <div className="dark flex h-11 w-24 items-center justify-center">
      <div
        className={`flex items-center justify-center rounded-2xl bg-background ring-1 ring-white/20 transition-all duration-200 ${isIdle ? "h-2.5 w-11" : "h-8 w-24"}`}
      >
        {phase === "listening" ? (
          <div className="flex h-5 items-center gap-[3px]">
            {LEVELS.map((level, index) => (
              <span
                key={index}
                className="w-[3px] animate-[home-level_300ms_ease-in-out_infinite_alternate] rounded-full bg-accent"
                style={{ height: `${level * 100}%`, animationDelay: `${index * -170}ms` }}
              />
            ))}
          </div>
        ) : null}
        {phase === "working" ? <Logo isAnimated className="size-5" /> : null}
      </div>
    </div>
  );
}
