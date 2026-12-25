import { ArrowsRotateRight } from "@gravity-ui/icons";
import { Button, Card, ProgressBar, Spinner } from "@heroui/react";
import { ErrorAlert, PageHeader, useAction } from "@mre/auth-web";
import { useEffect, useState } from "react";

import { loadUsage } from "./transcription_api";
import type { Usage } from "./transcription_api";


type UsageCardProps = {
  title: string;
  used: number;
  limit: number;
  unit: string;
};

function UsageCard({ title, used, limit, unit }: UsageCardProps) {
  return (
    <Card>
      <Card.Header>
        <Card.Description>{title}</Card.Description>
      </Card.Header>
      <Card.Content className="gap-3">
        <p className="text-sm text-muted">
          <span className="text-2xl font-semibold text-foreground">{used.toLocaleString()}</span>{" "}
          of {limit.toLocaleString()} {unit}
        </p>
        <ProgressBar aria-label={title} value={Math.min(used, limit)} maxValue={limit}>
          <ProgressBar.Track>
            <ProgressBar.Fill />
          </ProgressBar.Track>
        </ProgressBar>
      </Card.Content>
    </Card>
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
    <div className="flex flex-col gap-6">
      <PageHeader title="Usage today" description="Each limit resets at midnight UTC.">
        <Button variant="tertiary" isPending={loading.isPending} onPress={refreshUsage}>
          <ArrowsRotateRight />
          Refresh
        </Button>
      </PageHeader>
      <ErrorAlert error={loading.error} />
      {usage === null && loading.isPending ? <Spinner className="self-center" /> : null}
      {usage === null ? null : (
        <div className="grid gap-4 md:grid-cols-2">
          <UsageCard
            title="Audio transcribed"
            used={usage.audio_minutes}
            limit={usage.audio_minutes_limit}
            unit="minutes"
          />
          <UsageCard
            title="Transcripts corrected"
            used={usage.corrected_characters}
            limit={usage.corrected_characters_limit}
            unit="characters"
          />
        </div>
      )}
    </div>
  );
}
