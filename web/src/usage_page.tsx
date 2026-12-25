import { Card, ProgressBar, ProgressCircle, Skeleton } from "@heroui/react";
import { ErrorAlert, PageHeader } from "@mre/auth-web";

import type { Usage } from "./transcription_api";


type Meter = {
  title: string;
  used: number;
  limit: number;
  unit: string;
};

function listMeters(usage: Usage): Meter[] {
  return [
    {
      title: "Audio",
      used: Math.round(usage.audio_minutes),
      limit: usage.audio_minutes_limit,
      unit: "minutes",
    },
    {
      title: "Text",
      used: usage.corrected_characters,
      limit: usage.corrected_characters_limit,
      unit: "characters",
    },
  ];
}

function describeMeter({ used, limit, unit }: Meter): string {
  return `${used.toLocaleString()} of ${limit.toLocaleString()} ${unit}`;
}

function getUsedPercent({ used, limit }: Meter): number {
  return Math.min(100, (100 * used) / limit);
}

/**
 * The limits reset at midnight UTC, shown in the person's own time.
 */
function describeReset(): string {
  const reset = new Date();
  reset.setUTCHours(24, 0, 0, 0);
  const time = reset.toLocaleTimeString([], {
    hour: "numeric",
    minute: "2-digit",
  });
  return `Resets at ${time}.`;
}

/**
 * How much of today's limit is used, for whichever limit is closer.
 */
export function UsageDonut({ usage }: { usage: Usage | null }) {
  const percents = usage === null ? [0] : listMeters(usage).map(getUsedPercent);

  return (
    <ProgressCircle
      aria-label="Used today"
      className="[--progress-circle-track-stroke:color-mix(in_oklab,var(--foreground)_18%,transparent)]"
      size="sm"
      value={Math.max(...percents)}
    >
      <ProgressCircle.Track>
        <ProgressCircle.TrackCircle />
        <ProgressCircle.FillCircle />
      </ProgressCircle.Track>
    </ProgressCircle>
  );
}

export function UsageTooltip({ usage }: { usage: Usage | null }) {
  if (usage === null) {
    return "Usage";
  }

  return (
    <div className="flex flex-col gap-1">
      <span className="font-medium">Used today</span>
      {listMeters(usage).map((meter) => (
        <span key={meter.title}>{describeMeter(meter)}</span>
      ))}
      <span className="text-muted">{describeReset()}</span>
    </div>
  );
}

type UsagePageProps = {
  usage: Usage | null;
  error: unknown;
};

export function UsagePage({ usage, error }: UsagePageProps) {
  return (
    <div className="flex flex-col gap-6">
      <PageHeader title="Usage today" description={describeReset()} />
      <ErrorAlert error={error} />
      {usage === null && error === null ? (
        <Card>
          <Card.Content className="gap-6">
            {["audio", "text"].map((meter) => (
              <div key={meter} className="flex flex-col gap-3">
                <Skeleton className="h-4 w-1/3 rounded-full" />
                <Skeleton className="h-2 rounded-full" />
              </div>
            ))}
          </Card.Content>
        </Card>
      ) : null}
      {usage === null ? null : (
        <Card>
          <Card.Content className="gap-6">
            {listMeters(usage).map((meter) => (
              <div key={meter.title} className="flex flex-col gap-2">
                <div className="flex items-baseline justify-between gap-4 text-sm">
                  <span className="font-medium">{meter.title}</span>
                  <span className="text-muted tabular-nums">{describeMeter(meter)}</span>
                </div>
                <ProgressBar aria-label={meter.title} value={getUsedPercent(meter)}>
                  <ProgressBar.Track>
                    <ProgressBar.Fill />
                  </ProgressBar.Track>
                </ProgressBar>
              </div>
            ))}
          </Card.Content>
        </Card>
      )}
    </div>
  );
}
