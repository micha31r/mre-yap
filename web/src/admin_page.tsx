import { Spinner, toast } from "@heroui/react";
import { ErrorAlert, PageHeader, useAction } from "@mre/auth-web";
import { useEffect, useState } from "react";

import { InstructionsCard } from "./instructions_card";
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

  if (saved === null) {
    return <Spinner color="current" className="mx-auto" />;
  }

  async function save(instructions: string) {
    setSaved((await saveDefaultInstructions(instructions)).instructions);
    toast.success("Saved.");
  }

  return (
    <div className="flex flex-col gap-6">
      <PageHeader title="Default instructions" description="Used by everyone without their own." />
      <InstructionsCard label="Default instructions" instructions={saved} onSave={save} />
    </div>
  );
}
