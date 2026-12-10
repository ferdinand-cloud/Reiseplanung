// Erzeugt aufgaben/STAND.md aus den Ordnern von aufgaben/ (Ablauf: aufgaben/README.md).
// Aufruf: node tools/stand.mjs  (läuft als Action „Aufgaben-Stand“ nach jedem Push, der aufgaben/ ändert)
import { readFileSync, writeFileSync, readdirSync, existsSync } from "node:fs";
import { join, dirname } from "node:path";
import { execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const ROOT = join(dirname(fileURLToPath(import.meta.url)), "..");
const A = join(ROOT, "aufgaben");

function dateien(ordner) {
  const d = join(A, ordner);
  if (!existsSync(d)) return [];
  return readdirSync(d).filter((f) => f.endsWith(".md")).sort().map((f) => lies(ordner, f));
}

function lies(ordner, f) {
  const text = readFileSync(join(A, ordner, f), "utf8").replace(/<!--[\s\S]*?-->/g, "");
  const zeile = (k) => {
    const m = text.match(new RegExp(`^${k}:\\s*(.*)$`, "mi"));
    const v = m ? m[1].trim() : "";
    return v === "–" || v === "-" ? "" : v;
  };
  const titel = (text.match(/^#\s+(.+)$/m) || [, f])[1].trim();
  const thread = (text.match(/Thread:\s*(.+)$/m) || [])[1]?.trim() || "";
  return { ordner, f, titel, thread, pruefen: zeile("Prüfen"), entscheiden: zeile("Entscheiden"), entschieden: zeile("Entschieden"), nichtok: zeile("Nicht ok") };
}

const link = (a) => `[${a.titel}](${a.ordner}/${encodeURI(a.f)})`;
const url = (a) => (a.thread.match(/https?:\/\/\S+/) || [])[0];
const thr = (a) => (url(a) ? ` · [Thread](${url(a)})` : a.thread && a.thread !== "–" ? ` · Thread: ${a.thread}` : "");
const liste = (arr, fn, leer) => (arr.length ? arr.map(fn).join("\n") : `_${leer}_`);
const mit = (t) => (t ? ` – ${t}` : "");

const wartet = dateien("wartet-auf-dich");
const testen = dateien("zu-testen");
const arbeit = dateien("in-arbeit");
const offen = dateien("offen");
const spaeter = dateien("spaeter");

let version = "";
try { version = (readFileSync(join(ROOT, "sw.js"), "utf8").match(/VERSION\s*=\s*"[^"]*?(v\d+)"/) || [])[1] || ""; } catch {}
const ueberblick = existsSync(join(A, "ueberblick.md"))
  ? readFileSync(join(A, "ueberblick.md"), "utf8").replace(/^#.*\n+/, "").replace(/<!--[\s\S]*?-->\s*/g, "").trim()
  : "";

let ueDatum = "";
try {
  const iso = execFileSync("git", ["log", "-1", "--format=%cs", "--", "aufgaben/ueberblick.md"], { cwd: ROOT, encoding: "utf8" }).trim();
  if (iso) { const [j, m, t] = iso.split("-"); ueDatum = `${t}.${m}.${j}`; }
} catch {}

const md = `# Projektstand

_Automatisch erzeugt aus den Ordnern in \`aufgaben/\` (tools/stand.mjs) – nicht von Hand bearbeiten. App-Version beim Erzeugen: **${version || "?"}** · „Wo die App steht“ zuletzt geändert: **${ueDatum || "?"}**_

## Wartet auf deine Entscheidung (${wartet.length})

${liste(wartet, (a) => `- ${link(a)}${mit(a.entscheiden)}${thr(a)}`, "nichts")}

## Zu testen am iPhone (${testen.length})

${liste(testen, (a) => `- ${link(a)}${mit(a.pruefen)}`, "nichts")}

## In Arbeit (${arbeit.length})

${liste(arbeit, (a) => `- ${link(a)}${a.entschieden ? ` – entschieden: ${a.entschieden}` : ""}${thr(a)}`, "nichts")}

## Als Nächstes (${offen.length}, in dieser Reihenfolge)

${liste(offen, (a) => `- ${link(a)}${a.nichtok ? ` – nicht ok: ${a.nichtok}` : ""}`, "nichts")}

## Später (${spaeter.length})

${liste(spaeter, (a) => `- ${link(a)}`, "nichts")}

## Wo die App steht${ueDatum ? ` (Stand ${ueDatum})` : ""}

${ueberblick || "_(aufgaben/ueberblick.md fehlt)_"}
`;

writeFileSync(join(A, "STAND.md"), md);
console.log(`aufgaben/STAND.md: ${wartet.length} wartet, ${testen.length} zu testen, ${arbeit.length} in Arbeit, ${offen.length} offen, ${spaeter.length} später`);
