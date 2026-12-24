import tailwindcss from "@tailwindcss/vite";
import react from "@vitejs/plugin-react";
import { defineConfig } from "vite";


export default defineConfig({
  plugins: [
    react(),
    tailwindcss(),
  ],
  resolve: {
    preserveSymlinks: true,

    // auth/web can have its own node_modules from a local install. These load
    // from this app's node_modules, so the page has one React.
    dedupe: [
      "react",
      "react-dom",
      "@heroui/react",
      "@simplewebauthn/browser",
      "qrcode.react",
    ],
  },
  optimizeDeps: {
    // Serves the auth library as source, so edits to it show without a restart.
    exclude: ["@mre/auth-web"],
  },
  server: {
    proxy: {
      "/v1": {
        target: "https://mre-transcription.vercel.app",
        changeOrigin: true,
      },
    },
  },
});
