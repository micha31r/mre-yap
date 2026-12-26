import { AccountPage, AppLogin, AuthProvider, RequireAuth } from "@mre/auth-web";
import { StrictMode } from "react";
import { createRoot } from "react-dom/client";

import { App } from "./app";
import { HomePage } from "./home_page";
import { deleteRecentTexts } from "./recent_texts";
import "./index.css";


// The apps for the Mac and iPhone open the first two.
function Page() {
  if (window.location.pathname === "/connect") {
    return (
      <RequireAuth>
        <AppLogin appName="Yap" callbackUrl="mreyap://login" />
      </RequireAuth>
    );
  }

  if (window.location.pathname === "/account") {
    return (
      <RequireAuth>
        <AccountPage />
      </RequireAuth>
    );
  }

  return (
    <RequireAuth home={<HomePage />}>
      <App />
    </RequireAuth>
  );
}

createRoot(document.getElementById("root")!).render(
  <StrictMode>
    <AuthProvider appName="Yap" onLogOut={deleteRecentTexts}>
      <Page />
    </AuthProvider>
  </StrictMode>,
);
