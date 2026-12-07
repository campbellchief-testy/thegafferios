import { defineConfig, devices } from "@playwright/test";
export default defineConfig({
  testDir: "./e2e",
  use: { baseURL: "http://127.0.0.1:4183", ...devices["Desktop Chrome"] },
  webServer: { command: "npm run dev -- --port 4183", url: "http://127.0.0.1:4183", reuseExistingServer: !process.env.CI },
});
