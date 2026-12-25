// docs/images/*.excalidraw -> animated *.svg for the README.
//
// The drawing is exported by Excalidraw itself (fonts embedded), then animated
// with SMIL and CSS only, because GitHub runs no JavaScript in images. Nothing
// is ever hidden: a dot and a highlight walk through the numbered steps.
//
// Each element's customData says when it is active (steps count from 1):
//   {"steps": [2, 5]}             highlight this shape or text in steps 2 and 5
//   {"move": [[2, 0, 0.5]]}       send a dot along this arrow in step 2, during
//                                 the first half of the step
import { build } from "esbuild";
import { chromium } from "playwright";
import { createServer } from "node:http";
import { readFileSync, writeFileSync, readdirSync, existsSync } from "node:fs";
import { createRequire } from "node:module";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const STEP_SECONDS = 3.5;
const here = dirname(fileURLToPath(import.meta.url));
const images = join(here, "..");
const assets = join(dirname(createRequire(import.meta.url).resolve("@excalidraw/excalidraw")), ".");
const fontRoot = [assets, join(assets, "dist/prod"), join(assets, "../prod")].find((d) => existsSync(join(d, "fonts")));

const { outputFiles } = await build({
  stdin: { contents: 'import { exportToSvg } from "@excalidraw/excalidraw"; window.exportToSvg = exportToSvg;', resolveDir: here },
  bundle: true, write: false, minify: true, format: "iife", logLevel: "error",
  define: { "process.env.NODE_ENV": '"production"', "import.meta.env": "{}" },
});
const server = createServer((req, res) => {
  const path = decodeURIComponent(req.url.split("?")[0]);
  if (path === "/") return res.end('<!doctype html><script>window.EXCALIDRAW_ASSET_PATH="/"</script><script src="/bundle.js"></script>');
  if (path === "/bundle.js") return res.end(outputFiles[0].text);
  const file = join(fontRoot, path);
  if (!file.startsWith(fontRoot) || !existsSync(file)) { res.statusCode = 404; return res.end(); }
  res.end(readFileSync(file));
}).listen(0, "127.0.0.1");
await new Promise((r) => server.once("listening", r));
const browser = await chromium.launch({ executablePath: process.env.CHROMIUM_PATH });
const page = await browser.newPage();
await page.goto(`http://127.0.0.1:${server.address().port}`);

for (const name of readdirSync(images).filter((f) => f.endsWith(".excalidraw"))) {
  const scene = JSON.parse(readFileSync(join(images, name), "utf8"));
  const svg = await page.evaluate(async ({ scene, STEP_SECONDS }) => {
    const PAD = 24, NS = "http://www.w3.org/2000/svg";
    const elements = scene.elements.filter((e) => !e.isDeleted);
    const svg = await window.exportToSvg({
      elements, files: null, exportPadding: PAD,
      appState: { exportBackground: true, viewBackgroundColor: scene.appState.viewBackgroundColor },
    });
    const make = (tag, attrs, parent) => {
      const n = document.createElementNS(NS, tag);
      for (const [k, v] of Object.entries(attrs)) n.setAttribute(k, v);
      parent?.append(n);
      return n;
    };
    const box = (e) => {
      const xs = e.points ? e.points.map((p) => e.x + p[0]) : [e.x, e.x + e.width];
      const ys = e.points ? e.points.map((p) => e.y + p[1]) : [e.y, e.y + e.height];
      return [Math.min(...xs), Math.min(...ys), Math.max(...xs), Math.max(...ys)];
    };
    const minX = Math.min(...elements.map((e) => box(e)[0])), minY = Math.min(...elements.map((e) => box(e)[1]));
    // The exporter places the drawing itself; read the offset off the first shape.
    const first = elements.find((e) => e.type === "rectangle");
    const at = svg.querySelector(":scope > g[transform]").getAttribute("transform").match(/translate\(([-\d.]+) ([-\d.]+)\)/);
    const dx = first === elements[0] ? at[1] - first.x : PAD - minX, dy = first === elements[0] ? at[2] - first.y : PAD - minY;

    const count = Math.max(...elements.flatMap((e) => [...(e.customData?.steps ?? []), ...(e.customData?.move ?? []).map((m) => m[0])]));
    const total = count * STEP_SECONDS, t = (x) => +(x / count).toFixed(5);
    // value list for an attribute that is 1 inside [from, to] (in steps), else 0
    const window_ = (from, to, fade) => {
      const k = [[0, from <= 0 ? 1 : 0]];
      if (from > 0) k.push([from, 0], [from + fade, 1]);
      k.push([to - fade, 1], [to, 0], [count, 0]);
      const keys = k.filter((p, i) => i === 0 || p[0] > k[i - 1][0]);
      return { keyTimes: keys.map((p) => t(p[0])).join(";"), values: keys.map((p) => p[1]).join(";") };
    };
    const loop = { dur: `${total}s`, repeatCount: "indefinite" };

    const background = svg.querySelector(":scope > rect");
    background.setAttribute("rx", 16);
    const halos = make("g", { class: "motion" });
    const dots = make("g", { class: "motion" });
    for (const e of elements) {
      for (const step of e.customData?.steps ?? []) {
        const g = 7;
        const r = make("rect", { x: e.x + dx - g, y: e.y + dy - g, width: e.width + 2 * g, height: e.height + 2 * g, rx: 14, fill: "#ffd43b", opacity: 0 }, halos);
        make("animate", { attributeName: "opacity", ...window_(step - 1, step, 0.08), ...loop }, r);
      }
      for (const [step, a, b] of e.customData?.move ?? []) {
        const from = step - 1 + a, to = step - 1 + b;
        const path = "M" + e.points.map((p) => `${+(e.x + p[0] + dx).toFixed(1)} ${+(e.y + p[1] + dy).toFixed(1)}`).join("L");
        const c = make("circle", { r: 9, fill: "#f03e3e", stroke: "#fff", "stroke-width": 2.5, opacity: 0 }, dots);
        const keys = from > 0 ? [0, from, to, count] : [0, to, count], points = from > 0 ? [0, 0, 1, 1] : [0, 1, 1];
        if (to >= count) { keys.pop(); points.pop(); }
        make("animateMotion", { path, calcMode: "linear", keyTimes: keys.map(t).join(";"), keyPoints: points.join(";"), ...loop }, c);
        make("animate", { attributeName: "opacity", ...window_(from, to, 0.02), ...loop }, c);
      }
    }
    // Highlights go behind the drawing, but in front of the zone backgrounds.
    const zones = elements.filter((e) => e.customData?.zone).length;
    [...svg.querySelectorAll(":scope > g")][zones].before(halos);
    svg.append(dots);
    const style = make("style", {}, null);
    style.textContent = "@media (prefers-reduced-motion: reduce){.motion{display:none}}";
    svg.querySelector("defs").append(style);
    svg.querySelector("metadata")?.remove();
    svg.setAttribute("role", "img");
    const title = make("title", {}, null);
    title.textContent = scene.title;
    svg.prepend(title);
    return new XMLSerializer().serializeToString(svg);
  }, { scene, STEP_SECONDS });
  const out = name.replace(/\.excalidraw$/, ".svg");
  writeFileSync(join(images, out), svg + "\n");
  console.log(`${out}: ${Math.round(svg.length / 1024)} KB`);
}
await browser.close();
server.close();
