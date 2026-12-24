import { Tabs } from "@heroui/react";
import { AccountSettings, useAuth } from "@mre/auth-web";

import { AdminPage } from "./admin_page";
import { InstructionsPage } from "./instructions_page";
import { TranscribePage } from "./transcribe_page";
import { UsagePage } from "./usage_page";


export function App() {
  const { account } = useAuth();
  const isAdmin = account?.is_admin === true;

  return (
    <div className="mx-auto flex w-full max-w-5xl flex-col gap-4 p-4">
      <h1 className="text-2xl font-semibold">Transcription</h1>
      <Tabs>
        <Tabs.ListContainer>
          <Tabs.List aria-label="Pages">
            <Tabs.Tab id="transcribe">
              Transcribe
              <Tabs.Indicator />
            </Tabs.Tab>
            <Tabs.Tab id="instructions">
              Instructions
              <Tabs.Indicator />
            </Tabs.Tab>
            <Tabs.Tab id="usage">
              Usage
              <Tabs.Indicator />
            </Tabs.Tab>
            {isAdmin ? (
              <Tabs.Tab id="admin">
                Admin
                <Tabs.Indicator />
              </Tabs.Tab>
            ) : null}
            <Tabs.Tab id="account">
              Account
              <Tabs.Indicator />
            </Tabs.Tab>
          </Tabs.List>
        </Tabs.ListContainer>

        {/* Stays mounted, so a recording and its transcripts survive visits to other tabs. */}
        <Tabs.Panel id="transcribe" className="pt-4 data-inert:hidden" shouldForceMount>
          <TranscribePage />
        </Tabs.Panel>
        <Tabs.Panel id="instructions" className="pt-4">
          <InstructionsPage />
        </Tabs.Panel>
        <Tabs.Panel id="usage" className="pt-4">
          <UsagePage />
        </Tabs.Panel>
        {isAdmin ? (
          <Tabs.Panel id="admin" className="pt-4">
            <AdminPage />
          </Tabs.Panel>
        ) : null}
        <Tabs.Panel id="account" className="pt-4">
          <AccountSettings />
        </Tabs.Panel>
      </Tabs>
    </div>
  );
}
