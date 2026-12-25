import { Button, Card, Description, Label, Spinner, TextArea, TextField } from "@heroui/react";
import { ErrorAlert, SuccessAlert, useAction } from "@mre/auth-web";
import { useEffect, useState } from "react";

import { loadDefaultInstructions, saveDefaultInstructions } from "./transcription_api";


export function AdminPage() {
  const [draft, setDraft] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);
  const loading = useAction();
  const saving = useAction();

  useEffect(() => {
    loading.run(async () => {
      const defaultInstructions = await loadDefaultInstructions();
      setDraft(defaultInstructions.instructions);
    });
  }, []);

  function save(instructions: string) {
    setNotice(null);

    saving.run(async () => {
      await saveDefaultInstructions(instructions);
      setNotice("The default instructions are saved.");
    });
  }

  if (loading.error !== null) {
    return <ErrorAlert error={loading.error} />;
  }

  if (draft === null) {
    return <Spinner />;
  }

  return (
    <Card>
      <Card.Header>
        <Card.Title>Default instructions</Card.Title>
        <Card.Description>
          They apply to every user without their own instructions, from their next correction.
        </Card.Description>
      </Card.Header>
      <Card.Content className="flex flex-col gap-4">
        <TextField value={draft} onChange={setDraft}>
          <Label>Default instructions for the LLM</Label>
          <TextArea rows={16} />
          <Description>Up to 10,000 characters.</Description>
        </TextField>
        <ErrorAlert error={saving.error} />
        <SuccessAlert message={notice} />
        <div>
          <Button isPending={saving.isPending} onPress={() => save(draft)}>
            Save
          </Button>
        </div>
      </Card.Content>
    </Card>
  );
}
