import { Button, Card, Description, Label, Spinner, TextArea, TextField } from "@heroui/react";
import { useEffect, useState } from "react";

import { ErrorAlert, SuccessAlert } from "./request_alerts";
import { loadDefaultInstructions, saveDefaultInstructions } from "./transcription_api";


export function AdminPage() {
  const [draft, setDraft] = useState<string | null>(null);
  const [loadError, setLoadError] = useState<unknown>(null);
  const [saveError, setSaveError] = useState<unknown>(null);
  const [notice, setNotice] = useState<string | null>(null);
  const [isSaving, setIsSaving] = useState(false);

  useEffect(() => {
    loadDefaultInstructions()
      .then((defaultInstructions) => setDraft(defaultInstructions.instructions))
      .catch(setLoadError);
  }, []);

  async function save(instructions: string) {
    setIsSaving(true);
    setSaveError(null);
    setNotice(null);

    try {
      const savedInstructions = await saveDefaultInstructions(instructions);
      setDraft(savedInstructions.instructions);
      setNotice("The default instructions are saved.");
    } catch (error) {
      setSaveError(error);
    } finally {
      setIsSaving(false);
    }
  }

  if (loadError !== null) {
    return <ErrorAlert error={loadError} />;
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
        <ErrorAlert error={saveError} />
        <SuccessAlert message={notice} />
        <div>
          <Button isPending={isSaving} onPress={() => save(draft)}>
            Save
          </Button>
        </div>
      </Card.Content>
    </Card>
  );
}
