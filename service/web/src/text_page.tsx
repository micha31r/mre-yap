import { Typography } from "@heroui/react";
import { Logo } from "mre-core/ui";
import Markdown from "react-markdown";


type TextPageProps = {
  // Written in Markdown.
  children: string;
};

export function TextPage({ children }: TextPageProps) {
  return (
    <main className="mx-auto flex max-w-2xl flex-col gap-10 px-4 py-5 pb-24 sm:px-6">
      <a href="/" className="flex items-center gap-2.5 self-start font-semibold tracking-tight">
        <Logo className="size-6" />
        Yap
      </a>
      <Typography.Prose className="text-pretty [&_h1]:mb-4 [&_h2]:mt-10 [&_h2]:mb-3 [&_h2]:text-xl">
        <Markdown>{children}</Markdown>
      </Typography.Prose>
    </main>
  );
}
