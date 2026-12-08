// Erzeugt die App-Symbole (icons/*.png) aus icons/logo.svg. Aufruf: node tools/logo.mjs  (braucht Playwright, z. B. aus tests/)
import { readFileSync, writeFileSync } from "node:fs";
import { createRequire } from "node:module";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const req = createRequire(join(root, "tests", "x.js"));
let chromium; try { ({ chromium } = req("playwright")); } catch (e) { ({ chromium } = createRequire(import.meta.url)("playwright")); }
const svg = readFileSync(join(root, "icons", "logo.svg"), "utf8");
const b = await chromium.launch(), p = await b.newPage();
for (const [name, size] of [["icon-192.png", 192], ["icon-512.png", 512], ["icon-maskable-512.png", 512], ["apple-touch-icon.png", 180]]) {
  await p.setViewportSize({ width: size, height: size });
  await p.setContent("<body style='margin:0'>" + svg.replace(/width="1024" height="1024"/, `width="${size}" height="${size}" style="display:block"`) + "</body>");
  writeFileSync(join(root, "icons", name), await p.screenshot({ type: "png" }));
}
await b.close();
console.log("icons/*.png aus icons/logo.svg erzeugt");
