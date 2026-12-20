// Fotos für die Demo-Konten von Wikimedia Commons holen (nur freie Lizenzen), mit Urheber und Lizenz.
// Läuft als GitHub Action (demo-fotos.yml), weil Wikimedia Anfragen aus der Cloud-Umgebung stark drosselt.
// auswahl.json: {"datei.jpg": "File:Titel.jpg"} → fotos/datei.jpg + Eintrag in fotos/quellen.json
// suche.json:   {"schluessel": "Suchbegriff"}   → fotos/kandidaten/schluessel-N.jpg (zum Aussuchen) + kandidaten/quellen.json
import { readFileSync, writeFileSync, mkdirSync, existsSync } from "node:fs";
const UA = { "User-Agent": "ReiseplanungDemoFotos/1.0 (https://github.com/ferdinand-cloud/Reiseplanung)" };
const API = "https://commons.wikimedia.org/w/api.php";
const FREI = /^(CC0|CC BY(-SA)? [0-9.]+|CC BY(-SA)?|Public domain|PD.*|Attribution)$/i;
const warte = (ms) => new Promise((r) => setTimeout(r, ms));
async function hole(u, art = "json") {
  for (let k = 0; k < 6; k++) {
    await warte(k ? 10000 * k : 800);
    const r = await fetch(u, { headers: UA });
    if (r.status === 429) continue;
    if (!r.ok) throw new Error(r.status + " " + u);
    return art === "json" ? r.json() : Buffer.from(await r.arrayBuffer());
  }
  throw new Error("429 dauerhaft " + u);
}
const text = (h) => String(h || "").replace(/<[^>]+>/g, "").replace(/\s+/g, " ").trim();
async function info(titles) {
  const q = new URLSearchParams({ action: "query", format: "json", prop: "imageinfo", iiprop: "url|extmetadata|mime|size", iiurlwidth: "1280", titles: titles.join("|") });
  const d = await hole(API + "?" + q);
  return Object.values(d.query?.pages || {}).map((p) => {
    const i = p.imageinfo?.[0] || {}, m = i.extmetadata || {};
    return { titel: p.title, url: i.thumburl || i.url, mime: i.mime, w: i.width, h: i.height,
      lizenz: text(m.LicenseShortName?.value), autor: text(m.Artist?.value).slice(0, 80) || text(m.Credit?.value).slice(0, 80),
      quelle: "https://commons.wikimedia.org/wiki/" + encodeURIComponent(p.title.replace(/ /g, "_")) };
  });
}
async function speichern(ordner, datei, x, Q) {
  if (!x || !x.url || x.mime !== "image/jpeg") { console.log("übersprungen", datei, x?.titel, x?.mime); return false; }
  if (!FREI.test(x.lizenz)) { console.log("keine freie Lizenz", datei, x.titel, x.lizenz); return false; }
  writeFileSync(`${ordner}/${datei}`, await hole(x.url, "bin"));
  Q[datei] = { autor: x.autor || "unbekannt", lizenz: x.lizenz, titel: x.titel, quelle: x.quelle, w: x.w, h: x.h };
  console.log("ok", datei, "|", x.autor, "|", x.lizenz);
  return true;
}
const dir = new URL("./fotos/", import.meta.url).pathname;
if (existsSync(dir + "auswahl.json")) {
  const A = JSON.parse(readFileSync(dir + "auswahl.json")), Q = existsSync(dir + "quellen.json") ? JSON.parse(readFileSync(dir + "quellen.json")) : {};
  for (const [datei, titel] of Object.entries(A)) {
    if (Q[datei] && existsSync(dir + datei)) continue;
    try { const [x] = await info([titel]); await speichern(dir, datei, x, Q); } catch (e) { console.log("FEHLER", datei, e.message); }
    writeFileSync(dir + "quellen.json", JSON.stringify(Q, null, 1));
  }
}
if (existsSync(dir + "suche.json")) {
  const S = JSON.parse(readFileSync(dir + "suche.json")), k = dir + "kandidaten/"; mkdirSync(k, { recursive: true });
  const Q = existsSync(k + "quellen.json") ? JSON.parse(readFileSync(k + "quellen.json")) : {};
  for (const [s, begriff] of Object.entries(S)) {
    if (Object.keys(Q).some((d) => d.startsWith(s + "-"))) continue;
    try {
      const q = new URLSearchParams({ action: "query", format: "json", list: "search", srnamespace: "6", srlimit: "12", srsearch: begriff + " filetype:bitmap" });
      const titel = ((await hole(API + "?" + q)).query?.search || []).map((x) => x.title).filter((t) => /\.jpe?g$/i.test(t));
      let n = 0;
      for (const x of await info(titel.slice(0, 12))) { if (n >= 6) break; if (await speichern(k, `${s}-${n + 1}.jpg`, x, Q)) n++; }
    } catch (e) { console.log("FEHLER Suche", s, e.message); }
    writeFileSync(k + "quellen.json", JSON.stringify(Q, null, 1));
  }
}
