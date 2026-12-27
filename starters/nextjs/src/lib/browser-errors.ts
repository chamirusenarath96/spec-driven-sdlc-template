import { captureException, globalHandlersIntegration, init } from "@sentry/nextjs";
import { settings } from "@/lib/error-reports";

init({ ...settings, integrations: [globalHandlersIntegration()] });

export { captureException };
