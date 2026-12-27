// Without the setting, the code of the error service is not even loaded.
if (process.env.NEXT_PUBLIC_SENTRY_DSN) void import("@/lib/browser-errors");
