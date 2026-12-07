// Neues Design veröffentlichen: kopiert den gebauten Stand des Design-Zweigs nach neu/ (läuft dann unter …/Reiseplanung/neu/).
// Aufruf auf main:  node tools/neu-holen.mjs [zweig]   – danach neu/ committen und pushen. neu/ nie von Hand bearbeiten.
import { execSync } from "node:child_process";
import { rmSync, mkdirSync, readFileSync } from "node:fs";
const ZWEIG = process.argv[2] || "claude/project-thread-4034v9";
const DATEIEN = ["index.html", "sw.js", "manifest.webmanifest", "firebase.js", "pmtiles.js", "maplibre-gl.js", "maplibre-gl.css", "maplibre-LICENSE.txt",
  "bus.json", "nyc-sched.json", "airports.json", "icons", "fonts"];
execSync(`git fetch -q origin ${ZWEIG}`, { stdio: "inherit" });
rmSync("neu", { recursive: true, force: true }); mkdirSync("neu");
execSync(`git archive FETCH_HEAD ${DATEIEN.join(" ")} | tar -x -C neu`, { stdio: "inherit", shell: "/bin/bash" });
const sw = readFileSync("neu/sw.js", "utf8"), v = (/const VERSION = "([^"]+)"/.exec(sw) || [])[1] || "";
if (!/^reiseplan-neu-v\d+$/.test(v)) { console.error("neu/sw.js hat keinen eigenen Speichernamen (reiseplan-neu-vNNN): " + v); process.exit(1); }
console.log("neu/ = " + ZWEIG + " @ " + execSync("git rev-parse --short FETCH_HEAD").toString().trim() + " (" + v + ")");
