import { Button, toast } from "@heroui/react";
import { ErrorAlert, FormDialog, useAction } from "@mre/auth-web";
import { useEffect, useState } from "react";

import { InstructionsEditor } from "./instructions_editor";
import { loadInstructions, saveInstructions } from "./transcription_api";
import type { UserInstructions } from "./transcription_api";


export function InstructionsPage() {
  const [saved, setSaved] = useState<UserInstructions | null>(null);
  const loading = useAction();

  useEffect(() => {
    loading.run(async () => setSaved(await loadInstructions()));
  }, []);

  if (loading.error !== null) {
    return <ErrorAlert error={loading.error} />;
  }

  // Both are null while they load.
  const defaultInstructions = saved?.default_instructions ?? null;
  const instructions = saved?.instructions || defaultInstructions;
  const isDefault = instructions === defaultInstructions;

  async function save(newInstructions: string) {
    // Nothing of their own is saved for the default, so they get its later changes.
    const ownInstructions = newInstructions === defaultInstructions ? "" : newInstructions;
    setSaved(await saveInstructions(ownInstructions));
    toast.success("Saved.");
  }

  async function reset() {
    setSaved(await saveInstructions(""));
  }

  return (
    <InstructionsEditor
      title="Instructions"
      description="Help Yap correct mistakes and improve dictation accuracy."
      instructions={instructions}
      onSave={save}
    >
      <FormDialog
        trigger={
          <Button variant="danger-soft" isDisabled={isDefault}>
            Reset to default
          </Button>
        }
        title="Reset to default?"
        description="Your own instructions will be deleted."
        submitLabel="Reset"
        submitVariant="danger"
        onSubmit={reset}
      />
    </InstructionsEditor>
  );
}
