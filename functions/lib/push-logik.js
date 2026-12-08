/* Reine Logik für Push-Mitteilungen (ohne Firebase), damit sie sich ohne Server testen lässt.
   Datenmodell (siehe auch firestore-regeln (15)):
   - chats/{cid} = {members:[uid], names:{uid:Name}, grp?, gname?/name?}
   - chats/{cid}/msgs/{mid} = {from, at, t?, photo?, place?, day?, vo?, poll?, sys?, al?}
   - chcfg/{uid}/c/{cid} = {mute:bool, …}  (persönlich stumm)
   - push/{uid} = {off:{chat:true}}         (Mitteilungen › Chat-Nachrichten aus)
   - push/{uid}/subs/{sid} = {ep, k:{p256dh, auth}, at, ua} (ein Eintrag je Gerät) */

export const MAX_EMPF = 50;        // mehr Empfänger je Nachricht nie (Kostenbremse)
export const MAX_GERAETE = 5;      // höchstens so viele Geräte je Person
export const MAX_ALTER_MS = 10 * 60 * 1000; // ältere Nachrichten (z. B. nachgeholte Ereignisse) nicht mehr melden
export const MAX_PRO_MIN = 100;    // höchstens so viele Push-auslösende Nachrichten je Absender und Minute
export const STUFE1_EUR = 2;       // Notbremse Stufe 1 (nur Push aus) ab 2 € im Monat (Ferdinand 08.12.2026)
export const STUFE2_EUR = 5;       // Notbremse Stufe 2 (Abrechnung trennen) ab 5 € im Monat

/** Soll diese Nachricht überhaupt eine Mitteilung auslösen? */
export function meldenswert(msg, jetzt = Date.now()) {
  if (!msg || typeof msg !== "object") return false;
  if (typeof msg.from !== "string" || !msg.from) return false;
  // Teile von Sprachnachrichten/Fotoalben haben kein „at“ und sind keine eigene Nachricht
  if (typeof msg.at !== "number") return false;
  if (msg.sys) return false; // Systemzeilen („Gruppe erstellt“ …)
  if (jetzt - msg.at > MAX_ALTER_MS) return false;
  return true;
}

/** Empfänger: alle Mitglieder außer dem Absender, gedeckelt */
export function empfaenger(chat, from) {
  const m = Array.isArray(chat && chat.members) ? chat.members : [];
  if (!m.includes(from)) return []; // Absender muss Mitglied sein (Regeln prüfen das schon, hier noch einmal)
  return [...new Set(m)].filter((u) => typeof u === "string" && u && u !== from).slice(0, MAX_EMPF);
}

/** Persönlich ausgeschaltet? cfg = chcfg/{uid}/c/{cid}, pref = push/{uid} */
export function stumm(cfg, pref) {
  if (pref && pref.off && pref.off.chat) return true;
  if (cfg && cfg.mute) return true;
  return false;
}

function kurz(s, n) { s = String(s || "").replace(/\s+/g, " ").trim(); return s.length > n ? s.slice(0, n - 1) + "…" : s; }

/** Inhalt der Mitteilung: Titel = Absender (Gruppe: Gruppenname), Text = Nachricht oder Art.
    vorschau = false („nur Neue Nachricht von …“, Einstellung je Person push/{uid}.pv === "name"): kein Inhalt auf dem Sperrbildschirm */
export function inhalt(chat, msg, cid, vorschau = true) {
  const names = (chat && chat.names) || {};
  const wer = kurz(names[msg.from] || "Neue Nachricht", 40);
  const grp = !!(chat && chat.grp);
  const gname = grp ? kurz(chat.name || (chat.trip ? "Reisechat" : "Gruppe"), 40) : "";
  let text = vorschau ? kurz(msg.t, 140) : "Neue Nachricht";
  if (!vorschau && !grp) text = "Neue Nachricht von " + wer;
  if (!text) {
    if (msg.vo) text = "Sprachnachricht";
    else if (msg.photo || msg.al) text = "Foto";
    else if (msg.poll) text = "Abstimmung: " + kurz(msg.poll.q, 100);
    else if (msg.day) text = "Tag geteilt";
    else if (msg.place) text = "Ort: " + kurz(msg.place.n || msg.place.name, 100);
    else text = "Neue Nachricht";
  }
  return {
    title: grp ? gname : wer,
    body: grp ? wer + ": " + text : text,
    tag: "chat-" + cid,     // gleiche Unterhaltung ersetzt die vorige Mitteilung
    cid,
  };
}

/** Abo aus Firestore → Format für web-push */
export function abo(d) {
  if (!d || typeof d.ep !== "string" || !/^https:\/\//.test(d.ep) || !d.k || !d.k.p256dh || !d.k.auth) return null;
  return { endpoint: d.ep, keys: { p256dh: d.k.p256dh, auth: d.k.auth } };
}

/** Budget-Meldung (Pub/Sub) auswerten → Stufe der Notbremse.
    Feste Grenzen in der Währung des Rechnungskontos (€), unabhängig von der Budgethöhe (Budget in Google: 2 €).
    0 = unter 2 € (Push wieder an, z. B. im neuen Monat) · 1 = ab 2 € → nur Push aus · 2 = ab 5 € → Abrechnung trennen */
export function bremsStufe(daten) {
  if (!daten || typeof daten.costAmount !== "number") return -1; // unbekannt: nichts tun
  if (daten.costAmount >= STUFE2_EUR) return 2;
  if (daten.costAmount >= STUFE1_EUR) return 1;
  return 0;
}

/** Ratenbremse je Absender: rl = {m (Minute), n (Anzahl)} → {ok, neu} */
export function rate(rl, jetzt = Date.now()) {
  const m = Math.floor(jetzt / 60000);
  const n = rl && rl.m === m ? (rl.n || 0) : 0;
  if (n >= MAX_PRO_MIN) return { ok: false, neu: { m, n } };
  return { ok: true, neu: { m, n: n + 1 } };
}
