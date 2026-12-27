import type { Instrumentation } from "next";

const on = () => process.env.NEXT_PUBLIC_SENTRY_DSN && process.env.NEXT_RUNTIME === "nodejs";

export async function register() {
  if (!on()) return;
  const { init } = await import("@sentry/nextjs");
  const { settings } = await import("@/lib/error-reports");
  init({ ...settings, enableOpenTelemetrySetup: false, enableRuntimeChannelInjection: false });
}

export const onRequestError: Instrumentation.onRequestError = async (...args) => {
  if (!on()) return;
  const { captureRequestError } = await import("@sentry/nextjs");
  captureRequestError(...args);
};
