/* index.html aus den Teilen unter src/ zusammensetzen (Umbau Schritt 3b).
   Quelle der App sind src/huelle.html (HTML-Gerüst), src/app.css (Gestaltung) und src/teile/*.js (Programm, eine gemeinsame IIFE).
   index.html wird daraus erzeugt und bleibt im Repo, damit GitHub Pages und die Klicktests unverändert laufen.
   In index.html markieren Zeilen der Form  /\*@@ src/teile/01-grund.js @@*\/  den Anfang eines Teils, /\*@@ ende @@*\/ das Ende eines Blocks.

   node tools/bauen.mjs            src/ → index.html (verweigert, wenn index.html seit dem letzten Commit direkt geändert wurde)
   node tools/bauen.mjs --zurueck  index.html → src/ (übernimmt direkte Änderungen an index.html in die Teile)
   node tools/bauen.mjs --pruefen  Fehler, wenn index.html nicht genau dem Bau aus src/ entspricht (GitHub Action „Bauen“) */
import fs from "node:fs";
import path from "node:path";
import { execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const HTML = path.join(ROOT, "index.html"), HUELLE = path.join(ROOT, "src", "huelle.html");
const MARK = /^\/\*@@ (\S+) @@\*\/$/;
const read = f => fs.readFileSync(f, "utf8");

// Text mit Markierungen → {huelle, teile:{pfad: text}}
function teilen(text){
  const lines = text.split("\n"), out = [], teile = {}; let cur = null;
  for(const l of lines){
    const m = MARK.exec(l);
    if(m){ out.push(l); cur = m[1]==="ende" ? null : m[1]; if(cur){ if(teile[cur]!==undefined) throw new Error("Teil doppelt: "+cur); teile[cur] = []; } continue; }
    if(cur) teile[cur].push(l); else out.push(l);
  }
  if(cur) throw new Error("Teil ohne Ende-Markierung: "+cur);
  for(const k in teile) teile[k] = teile[k].join("\n")+"\n";
  return {huelle: out.join("\n"), teile};
}
// Hülle + Teile → Text
function bauen(){
  const lines = read(HUELLE).split("\n"), out = [];
  for(const l of lines){
    out.push(l); const m = MARK.exec(l);
    if(m && m[1]!=="ende"){ const f = path.join(ROOT, m[1]); if(!fs.existsSync(f)) throw new Error("fehlt: "+m[1]);
      const t = read(f); out.push(t.endsWith("\n") ? t.slice(0, -1) : t); }
  }
  return out.join("\n");
}
function gitHead(){ try { return execFileSync("git", ["show", "HEAD:index.html"], {cwd: ROOT, encoding: "utf8", maxBuffer: 64e6, stdio: ["ignore", "pipe", "ignore"]}); } catch(e){ return null; } }

const mode = process.argv[2] || "";
if(mode==="--zurueck"){
  const {huelle, teile} = teilen(read(HTML));
  fs.mkdirSync(path.dirname(HUELLE), {recursive: true}); fs.writeFileSync(HUELLE, huelle);
  for(const k in teile){ const f = path.join(ROOT, k); fs.mkdirSync(path.dirname(f), {recursive: true}); fs.writeFileSync(f, teile[k]); }
  console.log("index.html → src/ ("+Object.keys(teile).length+" Teile)");
} else if(mode==="--pruefen"){
  if(bauen()!==read(HTML)){ console.error("index.html entspricht nicht dem Bau aus src/. Änderungen in src/ machen und `node tools/bauen.mjs` ausführen (oder direkte Änderungen mit `node tools/bauen.mjs --zurueck` übernehmen)."); process.exit(1); }
  console.log("index.html = Bau aus src/ ✓");
} else {
  const neu = bauen(), alt = read(HTML), head = gitHead();
  if(alt!==neu && head!==null && alt!==head && mode!=="--erzwingen"){
    console.error("index.html wurde seit dem letzten Commit direkt geändert. Erst `node tools/bauen.mjs --zurueck` (übernimmt sie nach src/), dann in src/ weiterarbeiten. Überschreiben trotzdem: --erzwingen");
    process.exit(1);
  }
  if(alt!==neu) fs.writeFileSync(HTML, neu);
  console.log(alt===neu ? "index.html ist aktuell" : "index.html aus src/ gebaut");
}
