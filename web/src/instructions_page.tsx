import { Button, Card, Description, Label, Spinner, TextArea, TextField } from "@heroui/react";
import { ErrorAlert, SuccessAlert, useAction } from "@mre/auth-web";
import { useEffect, useState } from "react";

import { loadInstructions, saveInstructions } from "./transcription_api";
import type { UserInstructions } from "./transcription_api";


export function InstructionsPage() {
  const [savedInstructions, setSavedInstructions] = useState<UserInstructions | null>(null);
  const [draft, setDraft] = useState("");
  const [notice, setNotice] = useState<string | null>(null);
  const loading = useAction();
  const saving = useAction();

  function showInstructions(instructions: UserInstructions) {
    setSavedInstructions(instructions);
    setDraft(instructions.instructions);
  }

  useEffect(() => {
    loading.run(async () => showInstructions(await loadInstructions()));
  }, []);

  function save(instructions: string, successMessage: string) {
    setNotice(null);

    saving.run(async () => {
      showInstructions(await saveInstructions(instructions));
      setNotice(successMessage);
    });
  }

  if (loading.error !== null) {
    return <ErrorAlert error={loading.error} />;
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
          <ErrorAlert error={saving.error} />
          <SuccessAlert message={notice} />
          <div className="flex flex-wrap gap-2">
            <Button
              isPending={saving.isPending}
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
              isDisabled={saving.isPending}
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
