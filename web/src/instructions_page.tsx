import { Button, Spinner, toast } from "@heroui/react";
import { ErrorAlert, FormDialog, PageHeader, useAction } from "@mre/auth-web";
import { useEffect, useState } from "react";

import { InstructionsCard } from "./instructions_card";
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

  if (saved === null) {
    return <Spinner color="current" className="mx-auto" />;
  }

  const defaultInstructions = saved.default_instructions;
  const isDefault = saved.instructions === "" || saved.instructions === defaultInstructions;

  async function save(instructions: string) {
    // Nothing of their own is saved for the default, so they get its later changes.
    const ownInstructions = instructions === defaultInstructions ? "" : instructions;
    setSaved(await saveInstructions(ownInstructions));
    toast.success("Saved.");
  }

  async function reset() {
    setSaved(await saveInstructions(""));
  }

  return (
    <div className="flex flex-col gap-6">
      <PageHeader title="Instructions" description="Help Yap correct mistakes and improve dictation accuracy." />
      <InstructionsCard
        label="Instructions"
        instructions={isDefault ? defaultInstructions : saved.instructions}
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
      </InstructionsCard>
    </div>
  );
}
