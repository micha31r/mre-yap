import tailwindcss from "@tailwindcss/vite";
import react from "@vitejs/plugin-react";
import { defineConfig } from "vite";


export default defineConfig({
  plugins: [
    react(),
    tailwindcss(),
  ],
  resolve: {
    // auth/web imports these from this app's node_modules, so the page has one React.
    dedupe: [
      "react",
      "react-dom",
      "@gravity-ui/icons",
      "@heroui/react",
      "@simplewebauthn/browser",
      "qrcode.react",
    ],
  },
  server: {
    proxy: {
      "/v1": "http://localhost:8000",
    },
  },
});
