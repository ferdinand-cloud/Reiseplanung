/* Schritt 4 Backend-Plan, Phase 2 (13.12.2026): Der Server schreibt die öffentliche Fassung einer Reise selbst.
   Auslöser: trips/{id}/priv/data (vollständige Reise der Mitreisenden). Eine App, die nur priv/data schreibt
   (iPhone-App), muss den Privatsphäre-Filter nicht nachbauen: der Server setzt trips/{id}.json = pubOf(voll)
   und die Freigaben je Beobachter trips/{id}/share/{uid} = shareFor(voll, uid) – derselbe Code wie im Browser.
   Die Web-App schreibt Reise und priv/data in EINER Transaktion mit gleichem updatedAt → hier „schon aktuell“,
   der Server ändert dann nichts (sie bleibt, wie sie ist). Nur reine Rechnung, kein Firestore-Zugriff (testbar). */
import { pubOf, shareFor, mitHeute } from "./pub-logik.js";
import { kanon, tagAm } from "./pub-vergleich.js";

export const MAX_BEOB = 50; // Freigaben höchstens für so viele Beobachter je Durchgang (Kostenbremse)

// trip = Daten von trips/{id}, priv = Daten von priv/data, jetzt = Serverzeit (ms)
// Ergebnis: {art:"nichts", grund} oder {art:"schreiben", reise:{json,updatedAt,name}, beob:[uid…], voll}
export function planen(trip, priv, jetzt){
  if(!trip) return { art: "nichts", grund: "keine Reise" };
  if(trip.deleted) return { art: "nichts", grund: "gelöscht" };
  if(!priv || !priv.json) return { art: "nichts", grund: "kein priv" };
  const pu = Number(priv.updatedAt) || 0, tu = Number(trip.updatedAt) || 0;
  if(pu <= tu) return { art: "nichts", grund: "schon aktuell" }; // Web-App (gleicher Stand) oder Reise ist neuer
  let voll;
  try { voll = JSON.parse(priv.json); } catch(e){ return { art: "nichts", grund: "priv kaputt" }; }
  if(!voll || typeof voll !== "object" || Array.isArray(voll)) return { art: "nichts", grund: "priv kaputt" };
  // „Erlebtes und heute“: heute = Kalendertag in Ortszeit der Reisenden (tzo), sonst UTC
  const tag = tagAm(jetzt, voll.tzo);
  const pub = mitHeute(tag, () => pubOf(voll));
  const json = JSON.stringify(pub);
  const reise = { json, updatedAt: pu, name: String(voll.name || trip.name || "") };
  const beob = (Array.isArray(trip.viewers) ? trip.viewers : []).filter((u) => typeof u === "string" && u).slice(0, MAX_BEOB);
  return { art: "schreiben", reise, beob, voll, tag };
}

// Freigabe-Text für einen Beobachter ("" = nichts freigegeben), wie shareSync in der Web-App
export function freigabe(voll, uid, tag){
  const sh = mitHeute(tag, () => shareFor(voll, uid));
  return sh ? JSON.stringify(sh) : "";
}

// Nur schreiben, was sich geändert hat (spart Schreibvorgänge und unnötige Auslöser)
export function gleich(altJson, neuJson){
  if((altJson || "") === (neuJson || "")) return true;
  if(!altJson || !neuJson) return false;
  try { return kanon(JSON.parse(altJson)) === kanon(JSON.parse(neuJson)); } catch(e){ return false; }
}
