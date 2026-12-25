import { AppLogin, AuthProvider, RequireAuth, openLogIn } from "@mre/auth-web";
import { StrictMode } from "react";
import { createRoot } from "react-dom/client";

import { App } from "./app";
import { DOWNLOAD_URL } from "./download_banner";
import { HomePage } from "./home_page";
import "./index.css";


const isAppLogin = window.location.pathname === "/connect";

createRoot(document.getElementById("root")!).render(
  <StrictMode>
    <AuthProvider appName="Yap">
      {isAppLogin ? (
        <RequireAuth>
          <AppLogin appName="Yap for Mac" callbackUrl="mreyap://login" />
        </RequireAuth>
      ) : (
        <RequireAuth home={<HomePage downloadUrl={DOWNLOAD_URL} onLogIn={openLogIn} />}>
          <App />
        </RequireAuth>
      )}
    </AuthProvider>
  </StrictMode>,
);
