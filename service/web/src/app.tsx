import { Microphone, PencilToLine, Shield } from "@gravity-ui/icons";
import { AppShell, useAuth } from "mre-core/auth";
import { DebugSettings, useAction, useDebugMode } from "mre-core/ui";
import type { AppSection } from "mre-core/ui";
import { useEffect, useState } from "react";

import { AdminPage } from "./admin_page";
import { DownloadBanner } from "./download_banner";
import { InstructionsPage } from "./instructions_page";
import { TranscribePage } from "./transcribe_page";
import { loadUsage } from "./transcription_api";
import type { Usage } from "./transcription_api";
import { UsageDonut, UsagePage, UsageTooltip } from "./usage_page";
import { PrivacySettings } from "./usage_statistics";


export function App() {
  const { account } = useAuth();
  const isDebugMode = useDebugMode();
  const [usage, setUsage] = useState<Usage | null>(null);
  const loadingUsage = useAction();

  function refreshUsage() {
    loadingUsage.run(async () => setUsage(await loadUsage()));
  }

  // The Mac app adds to the usage while this page is in the background.
  useEffect(() => {
    refreshUsage();
    window.addEventListener("focus", refreshUsage);

    return () => {
      window.removeEventListener("focus", refreshUsage);
    };
  }, []);

  const sections: AppSection[] = [
    {
      id: "transcribe",
      label: "Transcribe",
      icon: <Microphone />,
      content: <TranscribePage isDebugMode={isDebugMode} onUsageChanged={refreshUsage} />,

      // A recording and its transcripts survive visits to other sections.
      staysMounted: true,
    },
    {
      id: "instructions",
      label: "Instructions",
      icon: <PencilToLine />,
      content: <InstructionsPage />,
    },
  ];

  if (account?.is_admin === true) {
    sections.push({
      id: "admin",
      label: "Admin",
      icon: <Shield />,
      content: <AdminPage />,
      isExtra: true,
    });
  }

  sections.push({
    id: "usage",
    label: "Usage",
    icon: <UsageDonut usage={usage} />,
    tooltip: <UsageTooltip usage={usage} />,
    content: <UsagePage usage={usage} error={loadingUsage.error} />,
    isStatus: true,
  });

  return (
    <AppShell
      sections={sections}
      settings={
        <>
          <PrivacySettings />
          <DebugSettings description="Upload audio and test with context." />
        </>
      }
      banner={<DownloadBanner />}
    />
  );
}
