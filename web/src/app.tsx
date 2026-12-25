import { ChartColumn, Microphone, PencilToLine, Shield } from "@gravity-ui/icons";
import { AppShell, useAuth } from "@mre/auth-web";
import type { AppSection } from "@mre/auth-web";

import { AdminPage } from "./admin_page";
import { InstructionsPage } from "./instructions_page";
import { TranscribePage } from "./transcribe_page";
import { UsagePage } from "./usage_page";


export function App() {
  const { account } = useAuth();
  const sections: AppSection[] = [
    {
      id: "transcribe",
      label: "Transcribe",
      icon: <Microphone />,
      content: <TranscribePage />,

      // A recording and its transcripts survive visits to other sections.
      staysMounted: true,
    },
    {
      id: "instructions",
      label: "Instructions",
      icon: <PencilToLine />,
      content: <InstructionsPage />,
    },
    {
      id: "usage",
      label: "Usage",
      icon: <ChartColumn />,
      content: <UsagePage />,
    },
  ];

  if (account?.is_admin === true) {
    sections.push({
      id: "admin",
      label: "Admin",
      icon: <Shield />,
      content: <AdminPage />,
    });
  }

  return <AppShell sections={sections} />;
}
