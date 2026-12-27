import type { ErrorEvent, NodeOptions } from "@sentry/nextjs";

/** Reports go out only with this address. Set it only for the live app: docs/SETUP.md. */
export const dsn = process.env.NEXT_PUBLIC_SENTRY_DSN;

const routes: string[] = JSON.parse(process.env.APP_ROUTES || "[]");

/** "/orders/123" becomes "/orders/[id]", so no name or number of a visitor is sent. */
export function routeOf(path: string | undefined, known = routes): string | undefined {
  if (!path) return undefined;
  if (known.includes(path)) return path;
  const parts = path.split("/").filter(Boolean);
  const fits = (route: string) => {
    const wanted = route.split("/").filter(Boolean);
    for (const [i, part] of wanted.entries()) {
      if (part.startsWith("[[...")) return true;
      if (part.startsWith("[...")) return parts.length > i;
      if (i >= parts.length || (part !== parts[i] && !part.startsWith("["))) return false;
    }
    return wanted.length === parts.length;
  };
  // A fixed part wins over a placeholder, and that over "the rest".
  const rank = (route: string) => route.replace(/\[+\.\.\.[^/]*/g, "~").replace(/\[[^/]*/g, "}");
  return known.filter(fits).sort((a, b) => (rank(a) < rank(b) ? -1 : 1))[0];
}

/** A new event with only what is needed to fix an error. What is not named here is never sent. */
export function onlyNeeded(event: ErrorEvent): ErrorEvent | null {
  const values = event.exception?.values;
  if (!values?.length) return null;
  const path = (event.contexts?.nextjs?.router_path as string | undefined) ?? globalThis.location?.pathname;
  return {
    type: undefined,
    event_id: event.event_id,
    timestamp: event.timestamp,
    platform: event.platform,
    level: event.level,
    environment: event.environment,
    transaction: routeOf(path) ?? "unknown",
    exception: {
      values: values.map(({ type, value, stacktrace }) => ({
        type,
        value,
        stacktrace: stacktrace && {
          frames: stacktrace.frames?.map((frame) => ({
            filename: fileOf(frame.filename),
            function: frame.function,
            lineno: frame.lineno,
            colno: frame.colno,
            in_app: frame.in_app,
          })),
        },
      })),
    },
  };
}

/** The address of a page can hold personal data, the address of a script can't. */
function fileOf(name: string | undefined) {
  if (!name || !/^[a-z-]+:\/\//.test(name)) return name;
  return name.includes("/_next/") ? name.replace(/[?#].*$/, "") : "page";
}

/** Everything the SDK would collect on its own is off. */
export const settings = {
  dsn,
  environment: process.env.APP_ENVIRONMENT,
  defaultIntegrations: false,
  dataCollection: {
    userInfo: false,
    cookies: false,
    httpHeaders: false,
    httpBodies: [],
    urlQueryParams: false,
    stackFrameVariables: false,
    frameContextLines: 0,
    databaseQueryData: false,
  },
  maxBreadcrumbs: 0,
  sendClientReports: false,
  beforeSend: onlyNeeded,
} satisfies NodeOptions;
