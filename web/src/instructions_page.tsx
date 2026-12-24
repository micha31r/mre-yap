import { Button, Card, Description, Label, Spinner, TextArea, TextField } from "@heroui/react";
import { useEffect, useState } from "react";

import { ErrorAlert, SuccessAlert } from "./request_alerts";
import { loadInstructions, saveInstructions } from "./transcription_api";
import type { UserInstructions } from "./transcription_api";


export function InstructionsPage() {
  const [savedInstructions, setSavedInstructions] = useState<UserInstructions | null>(null);
  const [draft, setDraft] = useState("");
  const [loadError, setLoadError] = useState<unknown>(null);
  const [saveError, setSaveError] = useState<unknown>(null);
  const [notice, setNotice] = useState<string | null>(null);
  const [isSaving, setIsSaving] = useState(false);

  useEffect(() => {
    loadInstructions()
      .then((loadedInstructions) => {
        setSavedInstructions(loadedInstructions);
        setDraft(loadedInstructions.instructions);
      })
      .catch(setLoadError);
  }, []);

  async function save(instructions: string, successMessage: string) {
    setIsSaving(true);
    setSaveError(null);
    setNotice(null);

    try {
      const updatedInstructions = await saveInstructions(instructions);
      setSavedInstructions(updatedInstructions);
      setDraft(updatedInstructions.instructions);
      setNotice(successMessage);
    } catch (error) {
      setSaveError(error);
    } finally {
      setIsSaving(false);
    }
  }

  if (loadError !== null) {
    return <ErrorAlert error={loadError} />;
  }

  if (savedInstructions === null) {
    return <Spinner />;
  }

  const defaultInstructions = savedInstructions.default_instructions;
  let appliedNow = "The default instructions apply, because you have none of your own.";

  if (savedInstructions.instructions !== "") {
    appliedNow = "Your own instructions apply, instead of the default.";
  }

  return (
    <div className="flex flex-col gap-4">
      <Card>
        <Card.Header>
          <Card.Title>Your instructions</Card.Title>
          <Card.Description>{appliedNow}</Card.Description>
        </Card.Header>
        <Card.Content className="flex flex-col gap-4">
          <TextField value={draft} onChange={setDraft}>
            <Label>Your own instructions for the LLM</Label>
            <TextArea rows={12} />
            <Description>They replace the default completely, for every correction.</Description>
          </TextField>
          <ErrorAlert error={saveError} />
          <SuccessAlert message={notice} />
          <div className="flex flex-wrap gap-2">
            <Button
              isPending={isSaving}
              onPress={() => save(draft, "Your instructions are saved.")}
            >
              Save
            </Button>
            <Button
              variant="secondary"
              isDisabled={defaultInstructions === ""}
              onPress={() => setDraft(defaultInstructions)}
            >
              Start from the default
            </Button>
            <Button
              variant="secondary"
              isDisabled={isSaving}
              onPress={() => save("", "The default instructions apply again.")}
            >
              Use the default
            </Button>
          </div>
        </Card.Content>
      </Card>
      <Card>
        <Card.Header>
          <Card.Title>Default instructions</Card.Title>
          <Card.Description>
            An admin sets these for every user without their own.
          </Card.Description>
        </Card.Header>
        <Card.Content>
          {defaultInstructions === "" ? (
            <p>An admin has not set default instructions yet.</p>
          ) : (
            <TextField isReadOnly value={defaultInstructions} aria-label="Default instructions">
              <TextArea rows={12} />
            </TextField>
          )}
        </Card.Content>
      </Card>
    </div>
  );
}
