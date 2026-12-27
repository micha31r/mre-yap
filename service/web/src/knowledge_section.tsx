import { Button, Skeleton, TextArea, TextField, Typography, toast } from "@heroui/react";
import { ErrorAlert, useAction } from "mre-core/ui";
import { useEffect, useState } from "react";

import { loadKnowledge, saveKnowledge } from "./transcription_api";


// The apps cut it off after this too.
const MOST_CHARACTERS = 10_000;

/**
 * The names, terms and facts for every dictation, which the apps share.
 */
export function KnowledgeSection() {
  // Null while it loads.
  const [saved, setSaved] = useState<string | null>(null);
  const [draft, setDraft] = useState("");
  const loading = useAction();
  const saving = useAction();

  useEffect(() => {
    loading.run(async () => {
      const knowledge = await loadKnowledge();
      setSaved(knowledge);
      setDraft(knowledge);
    });
  }, []);

  function save() {
    saving.run(async () => {
      // Another device may have changed it since this page loaded.
      const latest = await loadKnowledge();
      const knowledge = await saveKnowledge(latest === saved ? draft : joinLines(latest, draft));
      setSaved(knowledge);
      setDraft(knowledge);
      toast.success("Saved.");
    });
  }

  return (
    <section className="flex flex-col gap-3">
      <div className="flex items-center justify-between">
        <Typography type="h2" className="text-base">Custom knowledge</Typography>
        <Button
          size="sm"
          isDisabled={saved === null || draft === saved}
          isPending={saving.isPending}
          onPress={save}
        >
          Save
        </Button>
      </div>
      <ErrorAlert error={loading.error ?? saving.error} />
      {saved === null ? (
        <Skeleton className="h-28 rounded-2xl" />
      ) : (
        <TextField aria-label="Custom knowledge" value={draft} onChange={setDraft}>
          <TextArea
            className="h-28 resize-none"
            maxLength={MOST_CHARACTERS}
            placeholder="Names, terms and facts"
          />
        </TextField>
      )}
    </section>
  );
}

function joinLines(latest: string, draft: string): string {
  const lines = latest.split("\n");
  return [...lines, ...draft.split("\n").filter((line) => !lines.includes(line))].join("\n");
}
