import { join } from "node:path";
import type { NextConfig } from "next";
import { listRoutes } from "./src/lib/routes";

const nextConfig: NextConfig = {
  env: {
    // For error reports: src/lib/error-reports.ts. Only "production" opens issues.
    APP_ROUTES: JSON.stringify(listRoutes(join(process.cwd(), "src/app"))),
    APP_ENVIRONMENT: process.env.VERCEL_ENV || process.env.SENTRY_ENVIRONMENT || "development",
  },
  cacheComponents: true,
  partialPrefetching: true,
  turbopack: {
    rules: {
      "*.css": {
        loaders: ["@tailwindcss/turbopack"],
        as: "*.css",
      },
    },
  },
};

export default nextConfig;
