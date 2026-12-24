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
const ERSATZ = existsSync(AUSW) ? JSON.parse(readFileSync(AUSW)) : {};   // {schluessel: "File:…"} = Foto von Hand gewählt, "suche:Begriffe" = Commons-Suche mit diesen Begriffen, "aus" = Ort auslassen
const WD = "https://www.wikidata.org/w/api.php";
const alle = STAEDTE.flatMap((s) => s.orte.map((o) => ({ s, o, key: s.k + "_" + o[0] })));
// Artikel holen (Koordinaten, Hauptbild, Wikidata-Kennung); Weiterleitungen folgen
async function artikel(titel) {
  const res = {};
  for (let i = 0; i < titel.length; i += 20) {
    const q = new URLSearchParams({ action: "query", format: "json", formatversion: "2", redirects: "1", prop: "coordinates|pageimages|pageprops", colimit: "max", pilimit: "max", piprop: "name", pilicense: "free", ppprop: "wikibase_item", titles: titel.slice(i, i + 20).join("|") });
    const d = await hole(WP + "?" + q);
    const umleit = {}; for (const r of [...(d.query.normalized || []), ...(d.query.redirects || [])]) umleit[r.from] = r.to;
    const seiten = {}; for (const p of d.query.pages) seiten[p.title] = p;
    for (const t0 of titel.slice(i, i + 20)) { let t = t0; while (umleit[t]) t = umleit[t]; const p = seiten[t]; res[t0] = p && !p.missing && p.pageid ? { ...p, title: t } : null; }
  }
  return res;
}
const A = await artikel(alle.map((x) => x.o[1]));
// Artikel nicht gefunden: Wikipedia-Suche „Name Stadt“, erster Treffer (die Lageprüfung unten fängt falsche Treffer ab)
for (const x of alle) if (!A[x.o[1]]) {
  const q = new URLSearchParams({ action: "query", format: "json", list: "search", srlimit: "1", srsearch: x.o[2] + " " + x.s.s });
  const t = (await hole(WP + "?" + q)).query?.search?.[0]?.title;
  if (t) { x.gesuchtWiki = t; Object.assign(A, await artikel([t])); A[x.o[1]] = A[t]; }
}
// Wikidata: Koordinaten (P625) und Bild (P18), falls der Artikel keine hat
const ids = [...new Set(Object.values(A).filter(Boolean).map((p) => p.pageprops?.wikibase_item).filter(Boolean))], W = {};
for (let i = 0; i < ids.length; i += 50) {
  const q = new URLSearchParams({ action: "wbgetentities", format: "json", props: "claims", ids: ids.slice(i, i + 50).join("|") });
  const d = await hole(WD + "?" + q);
  for (const [id, e] of Object.entries(d.entities || {})) {
    const k = e.claims?.P625?.[0]?.mainsnak?.datavalue?.value, b = e.claims?.P18?.[0]?.mainsnak?.datavalue?.value;
    W[id] = { la: k?.latitude, lo: k?.longitude, bild: b ? "File:" + b : "" };
  }
}
const out = [];
for (const x of alle) {
  const p = A[x.o[1]], w = W[p?.pageprops?.wikibase_item] || {};
  const z = { key: x.key, stadt: x.s.s, wiki: p?.title || x.o[1], n: x.o[2], c: x.o[3], rating: x.o[4], note: x.o[7], fehler: [] };
  if (x.gesuchtWiki) z.gesuchtWiki = 1;
  if (!p) z.fehler.push("Artikel fehlt");
  const c = p?.coordinates?.[0], la = c ? c.lat : w.la, lo = c ? c.lon : w.lo;
  if (la != null) { z.la = +la.toFixed(5); z.lo = +lo.toFixed(5); z.abw = +km(x.o[5], x.o[6], la, lo).toFixed(2); if (!c) z.lageWd = 1; if (z.abw > 5) z.fehler.push(`Lage weicht ${z.abw} km ab`); }
  else z.fehler.push("keine Koordinaten");
  // Foto-Kandidaten der Reihe nach: von Hand gewählt, Hauptbild des Artikels, Wikidata-Bild
  z.kand = [/^suche:|^aus$/.test(ERSATZ[x.key] || "") ? "" : ERSATZ[x.key], p?.pageimage ? "File:" + p.pageimage.replace(/_/g, " ") : "", w.bild].filter(Boolean);
  out.push(z);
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
const I = await infos([...new Set(out.flatMap((z) => z.kand))]);
for (const z of out) {
  if (ERSATZ[z.key] === "aus") { z.fehler.push("ausgelassen (kein passendes freies Foto)"); delete z.kand; continue; }
  const such0 = /^suche:/.test(ERSATZ[z.key] || "") ? ERSATZ[z.key].slice(6) : "", hand = such0 ? "" : ERSATZ[z.key];
  let x = such0 ? null : hand ? I[hand] : z.kand.map((t) => I[t]).find(gut);
  if (!x) z.abgelehnt = z.kand.map((t) => { const y = I[t]; return t + " → " + (y ? [y.lizenz, y.mime, Math.max(y.w, y.h)].join(" ") : "fehlt"); });
  // kein passendes Bild (Logo, unfreie Lizenz, zu klein, nicht auf Commons): erstes passendes Foto aus der Commons-Suche
  if (!x) {
    for (const such of [such0, z.n + " " + z.stadt, z.wiki].filter(Boolean)) {
      const q = new URLSearchParams({ action: "query", format: "json", list: "search", srnamespace: "6", srlimit: "20", srsearch: such + " filetype:bitmap" });
      const titel = ((await hole(CO + "?" + q)).query?.search || []).map((s) => s.title).filter((t) => /\.jpe?g$/i.test(t) && !NICHT.test(t));
      const kand = await infos(titel);
      x = titel.map((t) => kand[t]).find(gut);
      if (x) { z.gesucht = such; break; }
    }
  }
  delete z.kand;
  if (!x) { z.fehler.push("kein Foto"); continue; }
  Object.assign(z, x);
  if (!FREI.test(z.lizenz)) z.fehler.push("Lizenz " + z.lizenz);
  if (!/^image\/jpeg$/.test(z.mime)) z.fehler.push("Format " + z.mime);
}
writeFileSync(ZIEL, "[\n" + out.map((z) => JSON.stringify(z)).join(",\n") + "\n]\n");
const schlecht = out.filter((z) => z.fehler.length);
console.log(`${out.length} Orte, ${out.length - schlecht.length} ohne Fehler`);
for (const z of schlecht) console.log("PROBLEM", z.key, z.wiki, "|", z.fehler.join("; "));
