import { AppLogin, AuthProvider, RequireAuth } from "@mre/auth-web";
import { StrictMode } from "react";
import { createRoot } from "react-dom/client";

import { App } from "./app";
import "./index.css";


const isAppLogin = window.location.pathname === "/connect";

createRoot(document.getElementById("root")!).render(
  <StrictMode>
    <AuthProvider appName="Transcription">
      <RequireAuth>
        {isAppLogin ? <AppLogin appName="Yap" callbackUrl="mreyap://login" /> : <App />}
      </RequireAuth>
    </AuthProvider>
  </StrictMode>,
);
