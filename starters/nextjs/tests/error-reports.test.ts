// @vitest-environment node
import { createServer } from "node:http";
import { mkdirSync, mkdtempSync, writeFileSync } from "node:fs";
import type { AddressInfo } from "node:net";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { afterAll, beforeAll, beforeEach, expect, test, vi } from "vitest";
import { onlyNeeded, routeOf } from "@/lib/error-reports";
import { listRoutes } from "@/lib/routes";

// A fake receiver in place of the error service: keeps every byte it gets.
const received: string[] = [];
const receiver = createServer((request, response) => {
  const parts: Buffer[] = [];
  request.on("data", (part) => parts.push(part));
  request.on("end", () => {
    received.push(`${request.url}\n${JSON.stringify(request.headers)}\n${Buffer.concat(parts)}`);
    response.end("{}");
  });
});
let address = "";

beforeAll(async () => {
  await new Promise<void>((ready) => receiver.listen(0, "127.0.0.1", ready));
  address = `http://key@127.0.0.1:${(receiver.address() as AddressInfo).port}/1`;
});
afterAll(() => receiver.close());
beforeEach(() => {
  received.length = 0;
  vi.resetModules();
  vi.unstubAllEnvs();
  vi.stubEnv("NEXT_RUNTIME", "nodejs");
});

const secrets = ["203.0.113.7", "session=abc", "alice@example.com", "Alice", "4111", "hidden-query"];

async function failOnce() {
  const { register, onRequestError } = await import("@/instrumentation");
  await register();
  await onRequestError(
    new TypeError("x is undefined"),
    {
      path: "/orders/Alice?mail=alice@example.com&q=hidden-query",
      method: "POST",
      headers: { cookie: "session=abc", "x-forwarded-for": "203.0.113.7", "user-agent": "Alice's phone", referer: "https://x.test/?card=4111" },
    },
    { routerKind: "App Router", routePath: "/orders/[id]", routeType: "render", renderSource: "react-server-components", revalidateReason: undefined },
  );
  const { getClient, setUser, flush } = await import("@sentry/nextjs");
  setUser({ email: "alice@example.com" });
  await flush(2000);
  return getClient();
}

test("US4-1 without the setting, nothing is sent and nothing is started", async () => {
  vi.stubEnv("NEXT_PUBLIC_SENTRY_DSN", "");
  expect(await failOnce()).toBeUndefined();
  expect(received).toEqual([]);
});

test("US3-2 with the setting, the error is sent without anything about the visitor", async () => {
  vi.stubEnv("NEXT_PUBLIC_SENTRY_DSN", address);
  vi.stubEnv("APP_ROUTES", '["/orders/[id]"]');
  vi.stubEnv("APP_ENVIRONMENT", "production");
  await failOnce();
  expect(received).toHaveLength(1);
  expect(received[0]).toContain('"type":"TypeError"');
  expect(received[0]).toContain('"transaction":"/orders/[id]"');
  expect(received[0]).toContain('"environment":"production"');
  for (const secret of secrets) expect(received[0]).not.toContain(secret);
});

test("only the named facts of an event are kept", () => {
  const event = onlyNeeded({
    type: undefined,
    event_id: "1",
    user: { email: "alice@example.com", ip_address: "203.0.113.7" },
    request: { url: "https://x.test/orders/Alice", cookies: { session: "abc" }, data: "4111" },
    breadcrumbs: [{ message: "typed alice@example.com" }],
    extra: { form: "4111" },
    tags: { user: "Alice" },
    contexts: { device: { name: "Alice's phone" } },
    exception: {
      values: [
        {
          type: "TypeError",
          value: "x is undefined",
          stacktrace: {
            frames: [
              { filename: "https://x.test/_next/static/a.js?u=Alice", function: "load", lineno: 1, vars: { card: "4111" } },
              { filename: "https://x.test/orders/Alice?q=hidden-query", context_line: "Alice" },
            ],
          },
        },
      ],
    },
  });
  expect(event?.exception?.values?.[0].stacktrace?.frames?.map((frame) => frame.filename)).toEqual(["https://x.test/_next/static/a.js", "page"]);
  for (const secret of [...secrets, '"abc"']) expect(JSON.stringify(event)).not.toContain(secret);
  expect(onlyNeeded({ type: undefined, message: "a note" })).toBeNull();
});

test("an address becomes the route with placeholders", () => {
  const known = ["/", "/files/[...path]", "/orders/[id]", "/orders/new", "/shop/[[...rest]]"];
  const cases = { "/": "/", "/orders/Alice": "/orders/[id]", "/orders/new/": "/orders/new", "/orders/[id]": "/orders/[id]", "/files/a/b": "/files/[...path]", "/files": undefined, "/shop": "/shop/[[...rest]]", "/orders/1/2": undefined, "/Alice": undefined };
  for (const [path, route] of Object.entries(cases)) expect(routeOf(path, known), path).toBe(route);
  expect(routeOf(undefined, known)).toBeUndefined();
});

test("the routes come from the folders of the app", () => {
  const app = mkdtempSync(join(tmpdir(), "app-"));
  for (const dir of ["", "(shop)/orders/[id]", "@side/orders", "_lib", "(.)photo", "empty"]) {
    mkdirSync(join(app, dir), { recursive: true });
    if (dir !== "empty") writeFileSync(join(app, dir, "page.tsx"), "");
  }
  mkdirSync(join(app, "api/pay"), { recursive: true });
  writeFileSync(join(app, "api/pay/route.ts"), "");
  expect(listRoutes(app)).toEqual(["/", "/api/pay", "/orders", "/orders/[id]"]);
  expect(listRoutes(join(app, "none"))).toEqual([]);
});
