import { Pencil } from "@gravity-ui/icons";
import { Button, Card, EmptyState, ScrollShadow, Spinner, Typography } from "@heroui/react";
import { ErrorAlert, useAction } from "@mre/auth-web";
import { Suspense, lazy, useState } from "react";
import type { ReactNode } from "react";
import Markdown from "react-markdown";


// The editor is large, so it only loads when someone edits.
const MarkdownEditor = lazy(() => import("./markdown_editor"));

// The preview's headings are small, because they sit inside a card.
const SMALL_HEADINGS = {
  h1: "h4",
  h2: "h5",
  h3: "h6",
} as const;

// Longer instructions scroll inside the card.
const CARD_HEIGHT = "max-h-[60dvh] min-h-64";

type InstructionsCardProps = {
  label: string;
  instructions: string;
  onSave: (instructions: string) => Promise<void>;

  // More buttons next to Edit.
  children?: ReactNode;
};

/**
 * Shows instructions as formatted text, and edits them as Markdown.
 */
export function InstructionsCard({
  label,
  instructions,
  onSave,
  children,
}: InstructionsCardProps) {
  const [draft, setDraft] = useState<string | null>(null);
  const saving = useAction();

  function saveDraft() {
    saving.run(async () => {
      await onSave(draft ?? "");
      setDraft(null);
    });
  }

  function cancel() {
    saving.clearError();
    setDraft(null);
  }

  return (
    <div className="flex flex-col gap-4">
      <Card className="overflow-hidden p-0">
        {draft === null ? (
          <ScrollShadow className={`${CARD_HEIGHT} px-6 py-5`}>
            {instructions === "" ? (
              <EmptyState>No instructions yet.</EmptyState>
            ) : (
              <Typography.Prose className="flex flex-col gap-3 text-pretty [&_ol]:my-0 [&_p]:whitespace-pre-line [&_ul]:my-0">
                <Markdown components={SMALL_HEADINGS}>{instructions}</Markdown>
              </Typography.Prose>
            )}
          </ScrollShadow>
        ) : (
          <Suspense fallback={<Spinner color="current" className="m-auto my-28" />}>
            <ScrollShadow className={CARD_HEIGHT}>
              <MarkdownEditor label={label} value={draft} onChange={setDraft} />
            </ScrollShadow>
          </Suspense>
        )}
      </Card>
      <ErrorAlert error={saving.error} />
      {draft === null ? (
        <div className="flex justify-end gap-2">
          {children}
          <Button variant="tertiary" onPress={() => setDraft(instructions)}>
            <Pencil />
            Edit
          </Button>
        </div>
      ) : (
        <div className="flex justify-end gap-2">
          <Button variant="tertiary" isDisabled={saving.isPending} onPress={cancel}>
            Cancel
          </Button>
          <Button isPending={saving.isPending} onPress={saveDraft}>
            Save
          </Button>
        </div>
      )}
    </div>
  );
}
