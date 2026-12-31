/* Schritt 4 Backend-Plan (10.12.2026), Phase 1 „parallel vergleichen“: Der Server rechnet die öffentliche Fassung einer Reise
   selbst (pubOf aus pub-logik.js = derselbe Code wie in der App) und vergleicht sie mit dem, was die App geschrieben hat.
   Er schreibt dabei NICHTS an der Reise. Erst wenn beide eine Woche gleich sind, übernimmt der Server (Phase 2, eigene Freigabe). */
import { pubOf, mitHeute } from "./pub-logik.js";

// Nur etwa jede 20. Speicherung vergleichen (Ferdinand 19.12.2026, D2): spart Lesen, Schreiben und den Engpass srv/pubvergleich.
// Aus der Ereignis-Kennung statt Zufall: eine wiederholte Zustellung entscheidet gleich.
export const STICHPROBE = 20;
export function stichprobe(id, n = STICHPROBE){ let h = 0; for(const c of String(id || "")) h = (h * 31 + c.charCodeAt(0)) >>> 0; return h % n === 0; }

// JSON mit sortierten Schlüsseln (Reihenfolge der Schlüssel ist egal, Reihenfolge in Listen nicht)
export function kanon(v){
  if(Array.isArray(v)) return "[" + v.map(kanon).join(",") + "]";
  if(v && typeof v === "object") return "{" + Object.keys(v).filter((k) => v[k] !== undefined).sort().map((k) => JSON.stringify(k) + ":" + kanon(v[k])).join(",") + "}";
  return JSON.stringify(v === undefined ? null : v);
}
// Kalendertag der Reise zur Zeit „at“ (tzo = Minuten östlich von UTC, wie die App ihn meldet; fehlt er: UTC)
export function tagAm(at, tzo){ return new Date(at + (Number(tzo) || 0) * 60000).toISOString().slice(0, 10); }
const tagPlus = (k, n) => new Date(Date.parse(k + "T12:00:00Z") + n * 864e5).toISOString().slice(0, 10);

// Ergebnis: {art:"gleich"|"anders"|"uebersprungen", grund?, schluessel?: [oberste Schlüssel mit Unterschied]}
// Nur Schlüsselnamen, nie Inhalte (die Zusammenfassung liegt in srv/pubvergleich).
export function vergleiche(trip, priv){
  if(!trip || trip.deleted || !trip.json) return { art: "uebersprungen", grund: "leer" };
  let pub, voll;
  try { pub = JSON.parse(trip.json); } catch(e){ return { art: "uebersprungen", grund: "json kaputt" }; }
  if(priv && priv.json){
    if((priv.updatedAt || 0) !== (trip.updatedAt || 0)) return { art: "uebersprungen", grund: "Stände verschieden" };
    try { voll = JSON.parse(priv.json); } catch(e){ return { art: "uebersprungen", grund: "priv kaputt" }; }
  } else voll = pub; // ohne Privates: öffentliche Fassung = volle Fassung, pubOf darf nichts mehr ändern
  const soll = kanon(pub), tag = tagAm(trip.updatedAt || Date.now(), voll.tzo);
  let best = null;
  for(const t of [tag, tagPlus(tag, -1), tagPlus(tag, 1)]){ // „heute“ hängt am Gerätedatum der App
    const ist = mitHeute(t, () => pubOf(voll));
    if(kanon(ist) === soll) return { art: "gleich" };
    if(!best) best = ist;
  }
  const keys = new Set([...Object.keys(best), ...Object.keys(pub)]);
  return { art: "anders", schluessel: [...keys].filter((k) => kanon(best[k]) !== kanon(pub[k])).sort() };
}
