import { Button, Card, Description, Spinner, TextArea, TextField, toast } from "@heroui/react";
import { ErrorAlert, PageHeader, useAction } from "@mre/auth-web";
import { useEffect, useState } from "react";

import { loadDefaultInstructions, saveDefaultInstructions } from "./transcription_api";


export function AdminPage() {
  const [draft, setDraft] = useState<string | null>(null);
  const loading = useAction();
  const saving = useAction();

  useEffect(() => {
    loading.run(async () => {
      const defaultInstructions = await loadDefaultInstructions();
      setDraft(defaultInstructions.instructions);
    });
  }, []);

  function save(instructions: string) {
    saving.run(async () => {
      await saveDefaultInstructions(instructions);
      toast.success("The default instructions are saved.");
    });
  }

  if (loading.error !== null) {
    return <ErrorAlert error={loading.error} />;
  }

  if (draft === null) {
    return <Spinner className="mx-auto" />;
  }

  return (
    <div className="flex flex-col gap-6">
      <PageHeader
        title="Default instructions"
        description="They apply to every user without their own, from their next correction."
      />
      <ErrorAlert error={saving.error} />
      <Card>
        <Card.Content>
          <TextField
            aria-label="Default instructions"
            value={draft}
            variant="secondary"
            onChange={setDraft}
          >
            <TextArea rows={16} />
            <Description>Up to 10,000 characters.</Description>
          </TextField>
        </Card.Content>
        <Card.Footer>
          <Button isPending={saving.isPending} onPress={() => save(draft)}>
            Save
          </Button>
        </Card.Footer>
      </Card>
    </div>
  );
}
