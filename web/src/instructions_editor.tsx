import { Pencil } from "@gravity-ui/icons";
import { Button, Card, EmptyState, ScrollShadow, Skeleton, Typography } from "@heroui/react";
import { ErrorAlert, PageHeader, useAction } from "@mre/auth-web";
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

type InstructionsEditorProps = {
  title: string;
  description: string;

  // Null while they load.
  instructions: string | null;
  onSave: (instructions: string) => Promise<void>;

  // More buttons next to Edit.
  children?: ReactNode;
};

/**
 * A page that shows instructions as formatted text, and edits them as Markdown.
 */
export function InstructionsEditor({
  title,
  description,
  instructions,
  onSave,
  children,
}: InstructionsEditorProps) {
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
    <div className="flex grow flex-col gap-6">
      <PageHeader title={title} description={description}>
        {draft === null ? (
          <div className="flex gap-2">
            {children}
            <Button
              variant="tertiary"
              isDisabled={instructions === null}
              onPress={() => setDraft(instructions)}
            >
              <Pencil />
              Edit
            </Button>
          </div>
        ) : (
          <div className="flex gap-2">
            <Button variant="tertiary" isDisabled={saving.isPending} onPress={cancel}>
              Cancel
            </Button>
            <Button isPending={saving.isPending} onPress={saveDraft}>
              Save
            </Button>
          </div>
        )}
      </PageHeader>
      <ErrorAlert error={saving.error} />

      {/* Fills the rest of the page, and longer instructions scroll inside it. */}
      <Card className="h-0 min-h-80 grow overflow-hidden p-0">
        {instructions === null ? <LoadingText /> : null}
        {instructions !== null && draft === null ? (
          <ScrollShadow className="min-h-0 grow px-6 py-5">
            {instructions === "" ? (
              <EmptyState>No instructions yet.</EmptyState>
            ) : (
              <Typography.Prose className="flex flex-col gap-3 text-pretty [&_ol]:my-0 [&_p]:whitespace-pre-line [&_ul]:my-0">
                <Markdown components={SMALL_HEADINGS}>{instructions}</Markdown>
              </Typography.Prose>
            )}
          </ScrollShadow>
        ) : null}
        {draft === null ? null : (
          <Suspense fallback={<LoadingText />}>
            <MarkdownEditor label={title} value={draft} onChange={setDraft} />
          </Suspense>
        )}
      </Card>
    </div>
  );
}

function LoadingText() {
  return (
    <div className="flex flex-col gap-4 px-6 py-6">
      {["w-11/12", "w-3/4", "w-5/6", "w-1/2"].map((width) => (
        <Skeleton key={width} className={`h-4 rounded-full ${width}`} />
      ))}
    </div>
  );
}
