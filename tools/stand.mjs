// Erzeugt aufgaben/STAND.md aus den Ordnern von aufgaben/ (siehe aufgaben/README.md).
// Aufruf: node tools/stand.mjs  (läuft auch als Action „Aufgaben-Stand“ nach jedem Push)
import { readFileSync, writeFileSync, readdirSync, existsSync } from "node:fs";
import { execFileSync } from "node:child_process";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const A = join(ROOT, "aufgaben");
const ERLEDIGT_ANZAHL = 10;

function dateien(ordner) {
  const d = join(A, ordner);
  if (!existsSync(d)) return [];
  return readdirSync(d).filter((f) => f.endsWith(".md")).sort().map((f) => lies(ordner, f));
}

function lies(ordner, f) {
  const text = readFileSync(join(A, ordner, f), "utf8");
  const zeile = (k) => {
    const m = text.match(new RegExp(`^${k}:\\s*(.*)$`, "m"));
    const v = m ? m[1].trim() : "";
    return v === "–" || v === "-" ? "" : v;
  };
  const titel = (text.match(/^#\s+(.+)$/m) || [, f])[1].trim();
  return { ordner, f, titel, stand: zeile("Stand"), thread: zeile("Thread"), version: zeile("Version") };
}

// Zeitpunkt, zu dem eine Datei zuletzt per Commit geändert/verschoben wurde (für „zuletzt erledigt“).
function zeit(a) {
  try {
    return Number(execFileSync("git", ["log", "-1", "--format=%ct", "--", `aufgaben/${a.ordner}/${a.f}`], { cwd: ROOT, encoding: "utf8" }).trim()) || 0;
  } catch { return 0; }
}

const link = (a) => `[${a.titel}](${a.ordner}/${encodeURI(a.f)})`;
const thr = (a) => (/^https?:\/\//.test(a.thread) ? ` · [Thread](${a.thread})` : "");
const liste = (arr, fn, leer) => (arr.length ? arr.map(fn).join("\n") : `_${leer}_`);

const wartet = dateien("wartet-auf-dich");
const offen = dateien("offen");
const arbeit = dateien("in-arbeit");
const testen = dateien("zu-testen");
const spaeter = dateien("spaeter");
const erledigt = dateien("erledigt").map((a) => ({ ...a, t: zeit(a) })).sort((x, y) => y.t - x.t || (x.f < y.f ? 1 : -1));

let version = "";
try { version = (readFileSync(join(ROOT, "sw.js"), "utf8").match(/VERSION\s*=\s*"[^"]*?(v\d+)"/) || [])[1] || ""; } catch {}
const ueberblick = existsSync(join(A, "ueberblick.md")) ? readFileSync(join(A, "ueberblick.md"), "utf8").replace(/^#.*\n+/, "").replace(/<!--[\s\S]*?-->\s*/g, "").trim() : "";

const md = `# Projektstand

_Automatisch erzeugt aus den Ordnern in \`aufgaben/\` (tools/stand.mjs) – nicht von Hand bearbeiten._
App-Version bei der letzten Aktualisierung: **${version || "?"}**

## Wartet auf dich (${wartet.length})

${liste(wartet, (a) => `- ${link(a)}${a.stand ? ` – ${a.stand}` : ""}${thr(a)}`, "nichts – keine Entscheidung offen")}

## Wo die App steht

${ueberblick || "_(aufgaben/ueberblick.md fehlt)_"}

## In Arbeit (${arbeit.length})

${liste(arbeit, (a) => `- ${link(a)}${a.stand ? ` – ${a.stand}` : ""}${thr(a)}`, "nichts")}

## Zu testen am iPhone (${testen.length})

${liste(testen, (a) => `- ${link(a)}${a.version ? ` · ${a.version}` : ""}${a.stand ? ` – ${a.stand}` : ""}`, "nichts")}

## Zuletzt erledigt

${liste(erledigt.slice(0, ERLEDIGT_ANZAHL), (a) => `- ${link(a)}${a.version ? ` · ${a.version}` : ""}`, "noch nichts")}${erledigt.length > ERLEDIGT_ANZAHL ? `\n- … ${erledigt.length - ERLEDIGT_ANZAHL} weitere in \`erledigt/\`` : ""}

## Als Nächstes (${offen.length}, in dieser Reihenfolge)

${liste(offen, (a) => `- ${link(a)}${a.stand && a.stand !== "Neu" ? ` – ${a.stand}` : ""}`, "nichts offen")}

## Später (${spaeter.length})

${liste(spaeter, (a) => `- ${link(a)}`, "nichts")}
`;

writeFileSync(join(A, "STAND.md"), md);
console.log(`aufgaben/STAND.md: ${wartet.length} wartet auf dich, ${arbeit.length} in Arbeit, ${testen.length} zu testen, ${erledigt.length} erledigt, ${offen.length} offen, ${spaeter.length} später`);
