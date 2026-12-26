import { fileURLToPath } from "node:url";
import { defineConfig } from "vitest/config";

export default defineConfig({
  resolve: { alias: { "@": fileURLToPath(new URL("./src", import.meta.url)) } },
  test: {
    environment: "jsdom",
    include: ["tests/**/*.test.{ts,tsx}"],
    setupFiles: ["./tests/setup.ts"],
    // CI reads both files. Keep them if you change the test tool.
    reporters: ["default", ["json", { outputFile: "test-results.json" }]],
    coverage: { include: ["src/**"], reporter: ["text", "json-summary"] },
  },
});
