import { AccountPage, AppLogin, AuthProvider, RequireAuth } from "mre-core/auth";
import { HelpPage } from "mre-core/pages";
import { usePagePath } from "mre-core/ui";
import { StrictMode, useEffect } from "react";
import { createRoot } from "react-dom/client";

import { App } from "./app";
import { HomePage } from "./home_page";
import { PrivacyPage } from "./privacy_page";
import { deleteRecentTexts } from "./recent_texts";
import { CONTACT_EMAIL, SITE } from "./site";
import helpText from "./texts/help.md?raw";
import "./index.css";


// The other pages keep the title of index.html.
const PAGE_TITLES: Record<string, string> = {
  "/privacy": "Privacy Policy | Yap",
  "/support": "Help | Yap",
};
const DEFAULT_TITLE = document.title;

function Page() {
  const path = usePagePath();

  useEffect(() => {
    document.title = PAGE_TITLES[path] ?? DEFAULT_TITLE;
  }, [path]);

  switch (path) {
    // The apps for the Mac and iPhone open these two.
    case "/connect":
      return (
        <RequireAuth>
          <AppLogin appName="Yap" callbackUrl="mreyap://login" />
        </RequireAuth>
      );
    case "/account":
      return (
        <RequireAuth>
          <AccountPage />
        </RequireAuth>
      );
    case "/privacy":
      return <PrivacyPage />;
    case "/support":
      return (
        <HelpPage {...SITE} email={CONTACT_EMAIL}>
          {helpText}
        </HelpPage>
      );
    default:
      return (
        <RequireAuth home={<HomePage />}>
          <App />
        </RequireAuth>
      );
  }
}

createRoot(document.getElementById("root")!).render(
  <StrictMode>
    <AuthProvider appName="Yap" deleteLocalData={deleteRecentTexts} privacyPath="/privacy">
      <Page />
    </AuthProvider>
  </StrictMode>,
);
