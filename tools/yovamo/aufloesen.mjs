// Echte Lage und ein freies Foto je Ort holen (läuft als GitHub Action, Wikimedia drosselt die Cloud-Umgebung der Threads).
// Quelle Lage: Koordinaten des englischen Wikipedia-Artikels. Quelle Foto: Hauptbild des Artikels (pageimages, nur freie Bilder),
// Lizenz und Urheber aus Wikimedia Commons. Ergebnis: daten.json (eine Zeile je Ort), Probleme stehen im Protokoll und in daten.json (fehler).
import { writeFileSync, readFileSync, existsSync } from "node:fs";
import { STAEDTE } from "./orte.mjs";
const UA = { "User-Agent": "YovamoEmpfehlungen/1.0 (https://github.com/ferdinand-cloud/Reiseplanung)" };
const WP = "https://en.wikipedia.org/w/api.php", CO = "https://commons.wikimedia.org/w/api.php";
export const FREI = /^(CC0|CC BY(-SA)? [0-9.]+|CC BY(-SA)?|Public domain|PD.*|Attribution)$/i;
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
  const q = new URLSearchParams({ action: "query", format: "json", formatversion: "2", redirects: "1", prop: "coordinates|pageimages", piprop: "name", pilicense: "free", titles: teil.map((x) => x.o[1]).join("|") });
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
// Lizenz, Urheber, Bildadresse je Foto (Commons), 40 je Abfrage
for (let i = 0; i < out.length; i += 40) {
  const teil = out.slice(i, i + 40).filter((z) => z.datei);
  const q = new URLSearchParams({ action: "query", format: "json", formatversion: "2", redirects: "1", prop: "imageinfo", iiprop: "url|extmetadata|mime|size", iiurlwidth: "1280", titles: teil.map((z) => z.datei).join("|") });
  const d = await hole(CO + "?" + q);
  const umleit = {}; for (const r of [...(d.query.normalized || []), ...(d.query.redirects || [])]) umleit[r.from] = r.to;
  const seiten = {}; for (const p of d.query.pages) seiten[p.title] = p;
  for (const z of teil) {
    let t = z.datei; while (umleit[t]) t = umleit[t];
    const ii = seiten[t]?.imageinfo?.[0]; if (!ii) { z.fehler.push("Foto nicht auf Commons"); continue; }
    const m = ii.extmetadata || {};
    Object.assign(z, { datei: t, url: ii.thumburl || ii.url, mime: ii.mime, w: ii.width, h: ii.height,
      lizenz: text(m.LicenseShortName?.value), autor: (text(m.Artist?.value) || text(m.Credit?.value)).slice(0, 80) || "unbekannt",
      quelle: "https://commons.wikimedia.org/wiki/" + encodeURIComponent(t.replace(/ /g, "_")) });
    if (!FREI.test(z.lizenz)) z.fehler.push("Lizenz " + z.lizenz);
    if (!/^image\/(jpeg|png|webp)$/.test(z.mime)) z.fehler.push("Format " + z.mime);
  }
}
writeFileSync(ZIEL, "[\n" + out.map((z) => JSON.stringify(z)).join(",\n") + "\n]\n");
const schlecht = out.filter((z) => z.fehler.length);
console.log(`${out.length} Orte, ${out.length - schlecht.length} ohne Fehler`);
for (const z of schlecht) console.log("PROBLEM", z.key, z.wiki, "|", z.fehler.join("; "));
