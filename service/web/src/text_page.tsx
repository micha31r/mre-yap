import { Card, Typography } from "@heroui/react";
import { SiteLayout } from "mre-core/ui";
import Markdown from "react-markdown";

import { SITE } from "./site";


type TextPageProps = {
  // Written in Markdown. A quote is shown as a card.
  children: string;
};

export function TextPage({ children }: TextPageProps) {
  return (
    <SiteLayout {...SITE}>
      <Typography.Prose className="mx-auto max-w-2xl pt-10 text-pretty sm:pt-14 [&_h1]:mb-6 [&_h1]:text-5xl [&_h1]:leading-none [&_h1]:font-medium [&_h1]:tracking-tighter [&_h2]:mt-10 [&_h2]:mb-3 [&_h2]:text-xl [&_p+p]:mt-4">
        <Markdown
          components={{
            blockquote: ({ children: quote }) => (
              <Card className="mt-10 p-6 text-balance text-muted">{quote}</Card>
            ),
          }}
        >
          {children}
        </Markdown>
      </Typography.Prose>
    </SiteLayout>
  );
}
