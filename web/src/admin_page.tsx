import { toast } from "@heroui/react";
import { ErrorAlert, useAction } from "@mre/auth-web";
import { useEffect, useState } from "react";

import { InstructionsEditor } from "./instructions_editor";
import { loadDefaultInstructions, saveDefaultInstructions } from "./transcription_api";


export function AdminPage() {
  const [saved, setSaved] = useState<string | null>(null);
  const loading = useAction();

  useEffect(() => {
    loading.run(async () => setSaved((await loadDefaultInstructions()).instructions));
  }, []);

  if (loading.error !== null) {
    return <ErrorAlert error={loading.error} />;
  }

  async function save(instructions: string) {
    setSaved((await saveDefaultInstructions(instructions)).instructions);
    toast.success("Saved.");
  }

  return (
    <InstructionsEditor
      title="Default instructions"
      description="Used by everyone without their own."
      instructions={saved}
      onSave={save}
    />
  );
}
