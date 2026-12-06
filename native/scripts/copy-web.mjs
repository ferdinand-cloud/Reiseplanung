// Baut die PWA aus dem Hauptordner mit Vite nach native/www (Capacitor-webDir), siehe vite.config.mjs im Hauptordner.
// Die PWA bleibt die einzige Quelle: hier wird nichts von Hand geändert.
// (Früher eine feste Kopierliste; jetzt steht die Liste der mitkopierten Dateien in vite.config.mjs → STATIC.)
import { spawnSync } from "node:child_process";
import { existsSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..", "..");
const run = (cmd, args) => { const r = spawnSync(cmd, args, { cwd: root, stdio: "inherit", shell: process.platform === "win32" }); if (r.status !== 0) process.exit(r.status || 1); };
if (!existsSync(join(root, "node_modules", "vite"))) run("npm", ["install", "--no-audit", "--no-fund"]);
run("npx", ["vite", "build"]);
console.log("PWA nach native/www gebaut");
