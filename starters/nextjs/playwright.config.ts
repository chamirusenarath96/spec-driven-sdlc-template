import { defineConfig } from "@playwright/test";

const url = "http://localhost:3100";

export default defineConfig({
  testDir: "tests/browser",
  // The pull request shows both. Keep them if you change this file.
  outputDir: "browser-results/files",
  reporter: [["list"], ["json", { outputFile: "browser-results/results.json" }]],
  forbidOnly: !!process.env.CI,
  use: {
    baseURL: url,
    // One picture at the end of each test, and a video when it fails.
    screenshot: { mode: "on", fullPage: true },
    video: "retain-on-failure",
  },
  projects: [
    { name: "phone, 320 px", use: { viewport: { width: 320, height: 640 } } },
    { name: "computer, 1280 px", use: { viewport: { width: 1280, height: 800 } } },
  ],
  // The production build: run "npm run build" first.
  webServer: { command: "npm start -- --port 3100", url, timeout: 60_000 },
});
