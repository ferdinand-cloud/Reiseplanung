// Echte Lage und ein freies Foto je Ort holen (läuft als GitHub Action, Wikimedia drosselt die Cloud-Umgebung der Threads).
// Quelle Lage: Koordinaten des englischen Wikipedia-Artikels. Quelle Foto: Hauptbild des Artikels (pageimages, nur freie Bilder),
// Lizenz und Urheber aus Wikimedia Commons. Ergebnis: daten.json (eine Zeile je Ort), Probleme stehen im Protokoll und in daten.json (fehler).
import { writeFileSync, readFileSync, existsSync } from "node:fs";
import { STAEDTE } from "./orte.mjs";
const UA = { "User-Agent": "YovamoEmpfehlungen/1.0 (https://github.com/ferdinand-cloud/Reiseplanung)" };
const WP = "https://en.wikipedia.org/w/api.php", CO = "https://commons.wikimedia.org/w/api.php";
// frei = Nutzung mit Namensnennung erlaubt, auch gewerblich (CC BY/BY-SA inkl. Länderfassungen, CC0, gemeinfrei, Free Art License, KOGL Typ 1); GFDL nicht (verlangt den ganzen Lizenztext)
export const FREI = /^(CC0( 1\.0)?|CC BY(-SA)?( [0-9.]+( [a-z]{2,3})?)?|Public domain|PD.*|Attribution|FAL|Free Art License|KOGL Type 1)$/i;
const warte = (ms) => new Promise((r) => setTimeout(r, ms));
async function hole(u) {
  for (let k = 0; k < 6; k++) { await warte(k ? 8000 * k : 500); const r = await fetch(u, { headers: UA }); if (r.status === 429) continue; if (!r.ok) throw new Error(r.status + " " + u); return r.json(); }
  throw new Error("429 dauerhaft");
}
const text = (h) => String(h || "").replace(/<[^>]+>/g, "").replace(/\s+/g, " ").trim();
export function km(a, b, c, d) { const R = 6371, r = Math.PI / 180, x = Math.sin((c - a) * r / 2) ** 2 + Math.cos(a * r) * Math.cos(c * r) * Math.sin((d - b) * r / 2) ** 2; return 2 * R * Math.asin(Math.sqrt(x)); }
const AUSW = new URL("./auswahl.json", import.meta.url), ZIEL = new URL("./daten.json", import.meta.url);
const ERSATZ = existsSync(AUSW) ? JSON.parse(readFileSync(AUSW)) : {};   // {schluessel: "File:…"} = Foto von Hand gewählt
const alle = STAEDTE.flatMap((s) => s.orte.map((o) => ({ s, o, key: s.k + "_" + o[0] })));
const out = [];
for (let i = 0; i < alle.length; i += 20) {
  const teil = alle.slice(i, i + 20);
  const q = new URLSearchParams({ action: "query", format: "json", formatversion: "2", redirects: "1", prop: "coordinates|pageimages", colimit: "max", pilimit: "max", piprop: "name", pilicense: "free", titles: teil.map((x) => x.o[1]).join("|") });
  const d = await hole(WP + "?" + q);
  const umleit = {}; for (const r of [...(d.query.normalized || []), ...(d.query.redirects || [])]) umleit[r.from] = r.to;
  const seiten = {}; for (const p of d.query.pages) seiten[p.title] = p;
  for (const x of teil) {
    let t = x.o[1]; while (umleit[t]) t = umleit[t];
    const p = seiten[t] || {}, c = p.coordinates?.[0];
    const z = { key: x.key, stadt: x.s.s, wiki: t, n: x.o[2], c: x.o[3], rating: x.o[4], note: x.o[7], fehler: [] };
    if (p.missing || !p.pageid) z.fehler.push("Artikel fehlt");
    if (c) { z.la = +c.lat.toFixed(5); z.lo = +c.lon.toFixed(5); z.abw = +km(x.o[5], x.o[6], c.lat, c.lon).toFixed(2); if (z.abw > 5) z.fehler.push(`Lage weicht ${z.abw} km ab`); }
    else z.fehler.push("keine Koordinaten");
    z.datei = ERSATZ[x.key] || (p.pageimage ? "File:" + p.pageimage.replace(/_/g, " ") : "");
    if (!z.datei) z.fehler.push("kein Foto");
    out.push(z);
  }
}
// Lizenz, Urheber, Bildadresse je Foto (Commons)
async function infos(titel) {
  const res = {};
  for (let i = 0; i < titel.length; i += 10) {
    const q = new URLSearchParams({ action: "query", format: "json", formatversion: "2", redirects: "1", prop: "imageinfo", iiprop: "url|extmetadata|mime|size", iiurlwidth: "1280", titles: titel.slice(i, i + 10).join("|") });
    const d = await hole(CO + "?" + q);
    const umleit = {}; for (const r of [...(d.query?.normalized || []), ...(d.query?.redirects || [])]) umleit[r.from] = r.to;
    const seiten = {}; for (const p of d.query?.pages || []) seiten[p.title] = p;
    for (const t0 of titel.slice(i, i + 10)) {
      let t = t0; while (umleit[t]) t = umleit[t];
      const ii = seiten[t]?.imageinfo?.[0]; if (!ii) { res[t0] = null; continue; }
      const m = ii.extmetadata || {};
      res[t0] = { datei: t, url: ii.thumburl || ii.url, mime: ii.mime, w: ii.width, h: ii.height,
        lizenz: text(m.LicenseShortName?.value), autor: (text(m.Artist?.value) || text(m.Credit?.value)).slice(0, 80) || "unbekannt",
        quelle: "https://commons.wikimedia.org/wiki/" + encodeURIComponent(t.replace(/ /g, "_")) };
    }
  }
  return res;
}
const NICHT = /logo|map|karte|plan|coat of arms|wappen|sign\b|diagram|\.svg$/i;
const gut = (x) => x && FREI.test(x.lizenz) && /^image\/jpeg$/.test(x.mime) && Math.max(x.w, x.h) >= 1000 && !NICHT.test(x.datei);
const I = await infos([...new Set(out.filter((z) => z.datei).map((z) => z.datei))]);
for (const z of out) {
  let x = z.datei ? I[z.datei] : null;
  // Hauptbild ungeeignet (Logo, unfreie Lizenz, zu klein, nicht auf Commons): erstes passendes Foto aus der Commons-Suche
  if (!gut(x) && !ERSATZ[z.key]) {
    const q = new URLSearchParams({ action: "query", format: "json", list: "search", srnamespace: "6", srlimit: "15", srsearch: z.wiki + " filetype:bitmap" });
    const titel = ((await hole(CO + "?" + q)).query?.search || []).map((s) => s.title).filter((t) => /\.jpe?g$/i.test(t) && !NICHT.test(t));
    const kand = await infos(titel);
    const y = titel.map((t) => kand[t]).find(gut);
    if (y) { x = y; z.gesucht = 1; }
  }
  if (!x) { z.fehler.push(z.datei ? "Foto nicht auf Commons" : "kein Foto"); continue; }
  z.fehler = z.fehler.filter((f) => f !== "kein Foto");
  Object.assign(z, x);
  if (!FREI.test(z.lizenz)) z.fehler.push("Lizenz " + z.lizenz);
  if (!/^image\/jpeg$/.test(z.mime)) z.fehler.push("Format " + z.mime);
}
writeFileSync(ZIEL, "[\n" + out.map((z) => JSON.stringify(z)).join(",\n") + "\n]\n");
const schlecht = out.filter((z) => z.fehler.length);
console.log(`${out.length} Orte, ${out.length - schlecht.length} ohne Fehler`);
for (const z of schlecht) console.log("PROBLEM", z.key, z.wiki, "|", z.fehler.join("; "));
