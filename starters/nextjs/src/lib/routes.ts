import { existsSync, readdirSync } from "node:fs";
import { join } from "node:path";

/** The addresses of the app, read from its folders, such as "/orders/[id]". Only for next.config.ts. */
export function listRoutes(folder: string): string[] {
  const found = new Set<string>();
  const walk = (dir: string, route: string) => {
    for (const entry of readdirSync(dir, { withFileTypes: true })) {
      const { name } = entry;
      if (!entry.isDirectory()) {
        if (/^(page|route)\.(tsx?|jsx?)$/.test(name)) found.add(route || "/");
        // "_private" and intercepted "(.)photo" are no addresses of their own.
      } else if (!name.startsWith("_") && !/^\(\.+\)/.test(name)) {
        // "(group)" and "@slot" are not part of the address.
        walk(join(dir, name), /^(\(.*\)|@.*)$/.test(name) ? route : `${route}/${name}`);
      }
    }
  };
  if (existsSync(folder)) walk(folder, "");
  return [...found].sort();
}
