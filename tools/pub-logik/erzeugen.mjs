// Erzeugt functions/lib/pub-logik.js aus dem App-Code (src/teile): derselbe Privatsphäre-Filter pubOf
// auf dem Server wie im Browser (Schritt 4 Backend-Plan, 10.12.2026). Nie von Hand ändern, sondern neu erzeugen:
//   node tools/pub-logik/erzeugen.mjs            – schreibt die Datei
//   node tools/pub-logik/erzeugen.mjs --pruefen  – Fehler, wenn sie nicht zum App-Code passt (Test in functions/test)
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const NAMEN = ["jclone", "privOf", "privSet", "pubOf", "aktPub", "obsCfg", "obsSeenP", "obsHid", "obsKeep", "todayKey", "shareFor"];
export const ZIEL = path.join(ROOT, "functions/lib/pub-logik.js");

// Quelltext einer Funktion „function NAME(…){…}“ – Klammern zählen, Zeichenketten, Kommentare und reguläre Ausdrücke überspringen
function ausschneiden(src, name){
  const start = src.search(new RegExp("^function " + name + "\\(", "m"));
  if(start < 0) throw new Error("Funktion nicht gefunden: " + name);
  let i = src.indexOf("{", start), tiefe = 0;
  for(; i < src.length; i++){
    const c = src[i];
    if(c === '"' || c === "'" || c === "`"){ for(i++; i < src.length && src[i] !== c; i++) if(src[i] === "\\") i++; continue; }
    if(c === "/" && src[i + 1] === "/"){ i = src.indexOf("\n", i); continue; }
    if(c === "/" && src[i + 1] === "*"){ i = src.indexOf("*/", i) + 1; continue; }
    if(c === "{") tiefe++;
    else if(c === "}" && --tiefe === 0) return src.slice(start, i + 1);
  }
  throw new Error("Ende nicht gefunden: " + name);
}

export function erzeugen(){
  const dir = path.join(ROOT, "src/teile");
  const alle = fs.readdirSync(dir).filter((f) => f.endsWith(".js")).sort().map((f) => fs.readFileSync(path.join(dir, f), "utf8")).join("\n");
  // „heute“ hängt im Browser am Gerätedatum; der Server setzt den Tag der Reise (Ortszeit) mit mitHeute(tag, fn)
  const teile = NAMEN.map((n) => ausschneiden(alle, n).replace(/^function todayKey\(/, "function todayKeyGeraet("));
  teile.push("var HEUTE = null;\nfunction todayKey(){ return HEUTE || todayKeyGeraet(); }\nfunction mitHeute(tag, fn){ HEUTE = tag; try { return fn(); } finally { HEUTE = null; } }");
  return "// ERZEUGT von tools/pub-logik/erzeugen.mjs aus src/teile – nicht von Hand ändern (sonst schlägt der Test fehl).\n" +
    "// Privatsphäre-Filter: öffentliche Fassung einer Reise für Beobachter und Freigaben je Beobachter (wie die App sie schreibt).\n" +
    "/* eslint-disable */\n" + teile.join("\n") + "\nexport { pubOf, privOf, privSet, shareFor, mitHeute };\n";
}

if(process.argv[1] && fileURLToPath(import.meta.url) === path.resolve(process.argv[1])){
  const neu = erzeugen();
  if(process.argv.includes("--pruefen")){
    const alt = fs.existsSync(ZIEL) ? fs.readFileSync(ZIEL, "utf8") : "";
    if(alt !== neu){ console.error("functions/lib/pub-logik.js passt nicht zum App-Code → node tools/pub-logik/erzeugen.mjs"); process.exit(1); }
    console.log("pub-logik.js = App-Code ✓");
  } else { fs.writeFileSync(ZIEL, neu); console.log("functions/lib/pub-logik.js geschrieben"); }
}
