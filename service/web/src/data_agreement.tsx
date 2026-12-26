import { Separator, Typography } from "@heroui/react";
import { AgreementRow, RequireAgreement } from "mre-core/auth";
import { SettingsSection } from "mre-core/ui";
import { Fragment } from "react";
import type { ReactNode } from "react";


// The same as in Shared/Account/DataAgreement.swift, because the apps ask for it too.
const TYPE = "data_processing";
const VERSION = "2026-12-27-2";

const COMPANIES = [
  {
    name: "Deepgram",
    task: "Speech to text",
    data: "Receives your recordings and the names and terms you add.",
  },
  {
    name: "Anthropic",
    task: "AI correction",
    data:
      "Receives the text, what is around your cursor, and your names, knowledge and instructions.",
  },
];

/**
 * Asks before Yap sends anything to the companies that turn speech into text.
 */
export function DataAgreement({ children }: { children: ReactNode }) {
  return (
    <RequireAgreement
      type={TYPE}
      version={VERSION}
      title="Data processing"
      description="Yap sends your data to these companies to turn your speech into text."
      details={COMPANIES.map(({ name, task, data }, index) => (
        <Fragment key={name}>
          {index === 0 ? null : <Separator />}
          <div className="text-sm">
            <div className="flex justify-between gap-4">
              <Typography type="h2" className="text-sm">
                {name}
              </Typography>
              <span className="text-muted">{task}</span>
            </div>
            <p className="mt-1 text-pretty text-muted">{data}</p>
          </div>
        </Fragment>
      ))}
      agreeLabel="Allow"
      refuseLabel="Don’t allow"
      refusal={{
        title: "Yap can’t work without this",
        description: "It needs both companies to turn your speech into text.",
      }}
    >
      {children}
    </RequireAgreement>
  );
}

export function PrivacySettings() {
  return (
    <SettingsSection title="Privacy">
      <AgreementRow
        type={TYPE}
        title="Data processing"
        description="Yap can’t turn speech into text without it."
      />
    </SettingsSection>
  );
}
