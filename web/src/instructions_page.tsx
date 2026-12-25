import { Button, Card, EmptyState, Spinner, TextArea, TextField, toast } from "@heroui/react";
import { ErrorAlert, PageHeader, useAction } from "@mre/auth-web";
import { useEffect, useState } from "react";

import { loadInstructions, saveInstructions } from "./transcription_api";
import type { UserInstructions } from "./transcription_api";


export function InstructionsPage() {
  const [savedInstructions, setSavedInstructions] = useState<UserInstructions | null>(null);
  const [draft, setDraft] = useState("");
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
    saving.run(async () => {
      showInstructions(await saveInstructions(instructions));
      toast.success(successMessage);
    });
  }

  if (loading.error !== null) {
    return <ErrorAlert error={loading.error} />;
  }

  if (savedInstructions === null) {
    return <Spinner className="mx-auto" />;
  }

  const defaultInstructions = savedInstructions.default_instructions;
  let appliedNow = "The default instructions apply, because you have none of your own.";

  if (savedInstructions.instructions !== "") {
    appliedNow = "Your own instructions apply, instead of the default.";
  }

  return (
    <div className="flex flex-col gap-6">
      <PageHeader title="Instructions" description={appliedNow} />
      <ErrorAlert error={saving.error} />
      <div className="grid gap-4 lg:grid-cols-2">
        <Card>
          <Card.Header>
            <Card.Title>Your own instructions</Card.Title>
            <Card.Description>
              They replace the default completely, for every correction.
            </Card.Description>
          </Card.Header>
          <Card.Content>
            <TextField
              aria-label="Your own instructions"
              value={draft}
              variant="secondary"
              onChange={setDraft}
            >
              <TextArea rows={14} placeholder="Such as: write in British English." />
            </TextField>
          </Card.Content>
          <Card.Footer className="flex-wrap gap-2">
            <Button
              isPending={saving.isPending}
              onPress={() => save(draft, "Your instructions are saved.")}
            >
              Save
            </Button>
            <Button
              variant="tertiary"
              isDisabled={saving.isPending || savedInstructions.instructions === ""}
              onPress={() => save("", "The default instructions apply again.")}
            >
              Go back to the default
            </Button>
          </Card.Footer>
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
              <EmptyState>An admin has not set default instructions yet.</EmptyState>
            ) : (
              <p className="text-sm whitespace-pre-wrap">{defaultInstructions}</p>
            )}
          </Card.Content>
          <Card.Footer>
            <Button
              variant="tertiary"
              isDisabled={defaultInstructions === ""}
              onPress={() => setDraft(defaultInstructions)}
            >
              Copy into your own
            </Button>
          </Card.Footer>
        </Card>
      </div>
    </div>
  );
}
