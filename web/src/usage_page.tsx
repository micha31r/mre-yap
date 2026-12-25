import { Button, Card, Label, ProgressBar, Spinner } from "@heroui/react";
import { ErrorAlert, useAction } from "@mre/auth-web";
import { useEffect, useState } from "react";

import { loadUsage } from "./transcription_api";
import type { Usage } from "./transcription_api";


type UsageBarProps = {
  label: string;
  used: number;
  limit: number;
  unit: string;
};

function UsageBar({ label, used, limit, unit }: UsageBarProps) {
  const valueLabel = `${used.toLocaleString()} of ${limit.toLocaleString()} ${unit}`;

  return (
    <ProgressBar value={Math.min(used, limit)} maxValue={limit} valueLabel={valueLabel}>
      <Label>{label}</Label>
      <ProgressBar.Output />
      <ProgressBar.Track>
        <ProgressBar.Fill />
      </ProgressBar.Track>
    </ProgressBar>
  );
}

export function UsagePage() {
  const [usage, setUsage] = useState<Usage | null>(null);
  const loading = useAction();

  function refreshUsage() {
    loading.run(async () => setUsage(await loadUsage()));
  }

  useEffect(() => {
    refreshUsage();
  }, []);

  return (
    <Card>
      <Card.Header>
        <Card.Title>Usage today</Card.Title>
        <Card.Description>Each limit resets at midnight UTC.</Card.Description>
      </Card.Header>
      <Card.Content className="flex flex-col gap-4">
        {usage === null && loading.isPending ? <Spinner /> : null}
        {usage === null ? null : (
          <>
            <UsageBar
              label="Audio transcribed"
              used={usage.audio_minutes}
              limit={usage.audio_minutes_limit}
              unit="minutes"
            />
            <UsageBar
              label="Transcripts corrected"
              used={usage.corrected_characters}
              limit={usage.corrected_characters_limit}
              unit="characters"
            />
          </>
        )}
        <ErrorAlert error={loading.error} />
        <div>
          <Button variant="secondary" isPending={loading.isPending} onPress={refreshUsage}>
            Refresh
          </Button>
        </div>
      </Card.Content>
    </Card>
  );
}
