/* Yovamo – Server-Teil (Firebase Cloud Functions, 2. Generation)
   1) pushChat: neue Chat-Nachricht → Web-Push an die anderen Mitglieder (Home-Bildschirm-App, iOS 16.4+)
      1b) reaktionPush: Reaktion auf eine eigene Chat-Nachricht → Web-Push an die Verfasserin (18.12.2026)
   2) notbremse: Budget-Meldung über Pub/Sub → Stufe 1 Push aus, Stufe 2 Abrechnung trennen
   3) mailBestaetigen / mailPasswort: gestaltete E-Mails von noreply@yovamo.com über Brevo (statt Firebase-Standardmails)
   4) beobachterAbend (stündlich) / antwortPush: Mitteilungen für Beobachter einer Reise (Beginn, Tageszusammenfassung, Rückkehr)
      und bei Antworten auf eigene Kommentare (Ferdinand 10.12.2026, F4)
   5) pubVergleich: Privatsphäre-Filter parallel auf dem Server nachrechnen und mit dem Stand der App vergleichen
      (Schritt 4 Backend-Plan, nur lesen + Zählung in srv/pubvergleich, ändert keine Reise)
   6) pubSchreiben: schreibt die öffentliche Fassung einer Reise und die Freigaben je Beobachter selbst, wenn eine App
      nur trips/{id}/priv/data geändert hat (iPhone-App; Schritt 4 Phase 2, 13.12.2026). Web-Schreibvorgänge: nichts zu tun.

   1c) iPhone-App: jede Mitteilung geht zusätzlich über Apple (APNs) an push/{uid}/ios/{token} (24.12.2026, lib/apns-logik.js)

   7) kontoLoeschen: Konto mit frischer Anmeldung löschen (iPhone-App, später Web-App; Ferdinand 13.12.2026), lib/konto-loeschen.js

   Kostenbremsen im Code: wenige Instanzen (maxInstances), kleiner Speicher, keine Wiederholung bei Fehlern,
   höchstens MAX_EMPF Empfänger und MAX_GERAETE Geräte je Person, alte Ereignisse werden übersprungen.
   Deploy nur über die GitHub Action „Firebase Functions“ (manuell gestartet). */
import { initializeApp } from "firebase-admin/app";
import { getFirestore, FieldValue } from "firebase-admin/firestore";
import { setGlobalOptions } from "firebase-functions/v2";
import { onDocumentCreated, onDocumentUpdated, onDocumentWritten } from "firebase-functions/v2/firestore";
import { onMessagePublished } from "firebase-functions/v2/pubsub";
import { onSchedule } from "firebase-functions/v2/scheduler";
import { onCall, HttpsError } from "firebase-functions/v2/https";
import { getAuth } from "firebase-admin/auth";
import { logger } from "firebase-functions";
import * as webpush from "web-push";
import { CloudBillingClient } from "@google-cloud/billing";
import { mail, adresse, kennung, ziel, rateMail, tagOk, ABSENDER, eigenerLink } from "./lib/mail-logik.js";
import { meldenswert, empfaenger, stumm, erwaehnt, inhalt, abo, bremsStufe, rate, MAX_GERAETE, absender, schonGelesen, nachricht, aktiv, neueReaktion, WARTE_DIENST_MS, reaktionInhalt, MAX_ALTER_MS, ABSENDER as APP_ADRESSE } from "./lib/push-logik.js";
import { faellig, erinnerung, reisende, beobachter, reiseAus, reiseNachricht, markiert, markiertNachricht, freund, freundNachricht, SUCH_TAGE } from "./lib/beobachter-logik.js";

import { kommentarEmpf, kommentarText, artAus, reiseAenderung, reiseText, beobAnfrage, ankuendigung, tipp, artNachricht, FRISCH_MS, storyHerz, storyHerzText } from "./lib/mitteilung-logik.js";
import { vergleiche, stichprobe } from "./lib/pub-vergleich.js";
import { geraet as iosGeraet, mitTon as apnsMitTon, tonFuer as apnsTonFuer, jwt as apnsJwt, zugang as apnsZugang, anfrage as apnsAnfrage, entfernen as apnsEntfernen, ungelesenChats, mitZahl as apnsMitZahl, HOST as APNS_HOST, JWT_ERNEUERN_S } from "./lib/apns-logik.js";
import * as http2 from "node:http2";
import { planen, freigabe, gleich } from "./lib/pub-schreiben.js";
import { pruefen as kontoPruefen, abraeumen as kontoAbraeumen } from "./lib/konto-loeschen.js";

initializeApp();
const db = getFirestore();

// Region = Ort der Firestore-Datenbank (setzt die GitHub Action in functions/.env)
const REGION = process.env.REGION || "europe-west3";
const PROJ = process.env.PROJEKT || "reiseplan-849ef";
setGlobalOptions({ region: REGION, maxInstances: 2, memory: "256MiB", timeoutSeconds: 30, concurrency: 1, cpu: "gcf_gen1" });
// Jede Funktion läuft mit eigenem Dienstkonto und nur den nötigen Rechten (nicht mit dem Standardkonto, das oft „Bearbeiter“ ist):
// push-chat: nur Firestore · notbremse: Abrechnung des Projekts trennen + Firestore srv/bremse (functions/einrichten.sh legt beide an)
const SA_PUSH = `push-chat@${PROJ}.iam.gserviceaccount.com`;
const SA_BREMSE = `notbremse@${PROJ}.iam.gserviceaccount.com`;
// mail-versand: Firestore (srv/brevo, Ratenbremse) + Firebase Auth (Links erzeugen), sonst nichts
const SA_MAIL = `mail-versand@${PROJ}.iam.gserviceaccount.com`;

/* ---------- 1) Push bei neuer Chat-Nachricht ---------- */
// VAPID-Anmeldung (JWT) je Push-Dienst höchstens einmal pro Stunde neu erzeugen (Apple: zu häufig neue Tokens → Ablehnung),
// gültig 12 h (Apple: höchstens 24 h).
const JWT = new Map();
function anmeldung(endpoint, v) {
  const aud = new URL(endpoint).origin, jetzt = Date.now(), c = JWT.get(aud);
  if (c && jetzt - c.at < 3600e3) return c.auth;
  const h = webpush.getVapidHeaders(aud, v.sub, v.pub, v.priv, "aes128gcm", Math.floor(jetzt / 1000) + 12 * 3600);
  JWT.set(aud, { at: jetzt, auth: h.Authorization });
  return h.Authorization;
}
let VAPID = null;
async function vapid() {
  if (VAPID) return VAPID;
  const d = await db.doc("srv/vapid").get(); // nur der Server liest srv/* (Regeln: kein Zugriff aus der App)
  const v = d.exists ? d.data() : null;
  if (!v || !v.pub || !v.priv) return null;
  // Apple (web.push.apple.com) lehnt Absender mit ungültiger Adresse ab (403 BadJwtToken), z. B. „…@….invalid“ – deshalb
  // die öffentliche Adresse der App (kein persönliches Datum). Fehler 08.12.2026: Push kam am iPhone nie an.
  v.sub = absender(v.mail);
  webpush.setVapidDetails(v.sub, v.pub, v.priv);
  VAPID = v;
  return v;
}

// Stufe 1 der Notbremse schaltet Push über srv/bremse = {push:false} ab (höchstens einmal je Minute gelesen)
let BREMSE = { at: 0, aus: false };
async function pushAus() {
  if (Date.now() - BREMSE.at < 60000) return BREMSE.aus;
  const d = await db.doc("srv/bremse").get();
  BREMSE = { at: Date.now(), aus: d.exists && d.data().push === false };
  return BREMSE.aus;
}
// Ratenbremse je Absender (srv/rl_{uid}), in einer Transaktion
async function rateOk(uid) {
  const ref = db.doc("srv/rl_" + uid);
  return db.runTransaction(async (tx) => {
    const d = await tx.get(ref);
    const r = rate(d.exists ? d.data() : null);
    if (r.ok) tx.set(ref, r.neu);
    return r.ok;
  });
}

/* ---------- 1c) Push an die iPhone-App über Apple (APNs) ----------
   Gleiche Texte und Schalter wie Web-Push: jede Stelle, die Web-Push schickt, ruft zusätzlich anIphones(uid, nachricht).
   Schlüssel in srv/apns (schreibt die Action „Firebase Functions“ aus den GitHub-Secrets APNS_KEY_ID/APNS_KEY_P8/APPLE_TEAM_ID,
   scripts/apns-sicher.mjs). Fehlt er, passiert nichts (Web-Push läuft unverändert weiter). */
let APNS = { at: 0, cfg: null };
async function apnsCfg() {
  if (Date.now() - APNS.at < 300e3) return APNS.cfg;
  const d = await db.doc("srv/apns").get().catch(() => null);
  APNS = { at: Date.now(), cfg: d && d.exists ? d.data() : null };
  return APNS.cfg;
}
const APNS_JWT = new Map();
function apnsToken(z) {
  const k = z.team + ":" + z.kid, jetzt = Math.floor(Date.now() / 1000), c = APNS_JWT.get(k);
  if (c && jetzt - c.at < JWT_ERNEUERN_S) return c.t;
  const t = apnsJwt(z.team, z.kid, z.p8, jetzt);
  APNS_JWT.set(k, { at: jetzt, t });
  return t;
}
// eine HTTP/2-Verbindung je Umgebung, wiederverwendet solange die Instanz lebt (Apple: Verbindung offen halten)
const APNS_SITZ = new Map();
function apnsSitzung(env) {
  const alt = APNS_SITZ.get(env);
  if (alt && !alt.closed && !alt.destroyed) return alt;
  const s = http2.connect("https://" + APNS_HOST[env]);
  s.on("error", () => {}); s.on("goaway", () => s.close());
  s.setTimeout(240e3, () => s.close());
  APNS_SITZ.set(env, s);
  return s;
}
function apnsSchicken(env, token, z, a) {
  return new Promise((ok) => {
    let fertig = false;
    const ende = (r) => { if (!fertig) { fertig = true; ok(r); } };
    try {
      const req = apnsSitzung(env).request(Object.assign({ ":method": "POST", ":path": "/3/device/" + token, authorization: "bearer " + apnsToken(z), "apns-topic": z.bundle, "content-type": "application/json" }, a.kopf));
      let status = 0, text = "";
      req.setEncoding("utf8");
      req.on("response", (h) => { status = h[":status"]; });
      req.on("data", (c) => { text += c; });
      req.on("end", () => ende({ status, grund: text }));
      req.on("error", (e) => ende({ status: 0, grund: String(e && e.message) }));
      req.setTimeout(8e3, () => { req.close(); ende({ status: 0, grund: "Zeitüberschreitung" }); });
      req.end(a.nutzlast);
    } catch (e) { ende({ status: 0, grund: String(e && e.message) }); }
  });
}
/* Zahl am App-Symbol für Chat-Push (wie WhatsApp und die Web-App: ungelesene Chats). Kostet zwei Abfragen je Empfänger mit
   iPhone (eigene Chats, eigene Chat-Einstellungen), deshalb nur, wenn ein iPhone angemeldet ist, und höchstens 300 Chats. */
async function chatZahl(uid, cid, rd) {
  const [cs, cf] = await Promise.all([
    db.collection("chats").where("members", "array-contains", uid).limit(300).get(),
    db.collection(`chcfg/${uid}/c`).limit(300).get(),
  ]);
  const cfgs = {}; cf.docs.forEach((x) => { cfgs[x.id] = x.data(); });
  return ungelesenChats(cs.docs.map((x) => ({ id: x.id, d: x.data() })), rd && rd.m, cfgs, uid, cid);
}
async function anIphones(uid, webJson, zahl, chatTon) {
  const cfg = await apnsCfg();
  if (!cfg) return 0;
  const a = apnsAnfrage(webJson);
  if (!a) return 0;
  const qs = await db.collection(`push/${uid}/ios`).orderBy("at", "desc").limit(MAX_GERAETE).get().catch(() => null);
  if (!qs || qs.empty) return 0;
  let a1 = a;
  if (zahl) { try { a1 = apnsMitZahl(a, await zahl()); } catch (e) { logger.warn("Zahl am Symbol nicht berechnet", { grund: String(e && e.message).slice(0, 120) }); } }
  let n = 0;
  await Promise.all(qs.docs.map(async (d) => {
    const g = iosGeraet(d.id, d.data());
    const z = g && apnsZugang(cfg, g.env);
    if (!z) return;
    const at = apnsMitTon(a1, apnsTonFuer(chatTon, g.ton)); // Ton des Chats (chcfg.ton), sonst des Geräts (Einstellungen › Mitteilungen › Ton, Standard Esel)
    let r = await apnsSchicken(g.env, g.token, z, at);
    // Verbindung eingeschlafen (Instanz war eingefroren): neu verbinden und einmal wiederholen
    if (r.status === 0) { const s = APNS_SITZ.get(g.env); if (s) s.destroy(); APNS_SITZ.delete(g.env); r = await apnsSchicken(g.env, g.token, z, at); }
    if (r.status === 200) { n++; return; }
    if (apnsEntfernen(r.status, r.grund)) { await d.ref.delete().catch(() => {}); logger.info("iPhone abgemeldet", { status: r.status, grund: String(r.grund).slice(0, 80), env: g.env }); }
    else logger.warn("iPhone-Push fehlgeschlagen", { status: r.status, grund: String(r.grund).slice(0, 200), env: g.env });
  }));
  return n;
}

export const pushChat = onDocumentCreated({ document: "chats/{cid}/msgs/{mid}", retry: false, serviceAccount: SA_PUSH }, async (ev) => {
  const msg = ev.data && ev.data.data();
  if (!meldenswert(msg, Date.now(), Date.parse(ev.time) || 0)) return;
  const cid = ev.params.cid;
  if (await pushAus()) { logger.info("Push aus (Notbremse Stufe 1)"); return; }
  if (!(await vapid())) { logger.warn("Kein VAPID-Schlüssel in srv/vapid – Push übersprungen"); return; }
  const cs = await db.doc("chats/" + cid).get();
  if (!cs.exists) return;
  const chat = cs.data();
  // Empfänger nur aus der Mitgliederliste auf dem Server, nie aus Feldern der Nachricht; Absender muss Mitglied sein
  const an = empfaenger(chat, msg.from);
  if (!an.length) return;
  if (!(await rateOk(msg.from))) { logger.warn("Ratenbremse", { from: msg.from }); return; }
  // Name aus profiles/{absender} (ändert nur die Person selbst) statt chat.names (dürfen alle Mitglieder schreiben → fälschbar)
  const pf = await db.doc("profiles/" + msg.from).get();
  const name = pf.exists && typeof pf.data().name === "string" ? pf.data().name : "";
  const chatN = Object.assign({}, chat, { names: { [msg.from]: name } });
  let gesendet = 0, entfernt = 0, offen = 0, iphone = 0;
  await Promise.all(an.map(async (uid) => {
    const [cfg, pref, blk, rd] = await Promise.all([db.doc(`chcfg/${uid}/c/${cid}`).get(), db.doc(`push/${uid}`).get(), db.doc(`blocks/${uid}_${msg.from}`).get(), db.doc(`chread/${uid}`).get()]);
    if (blk.exists) return; // Empfänger hat den Absender blockiert
    if (schonGelesen(rd.exists ? rd.data() : null, cid, msg)) return; // verspätet zugestellt (z. B. Wiederholung), aber schon im Chat gelesen
    const p = pref.exists ? pref.data() : null;
    const erw = erwaehnt(chat, msg, uid);
    if (!p || stumm(cfg.exists ? cfg.data() : null, p, erw)) return;
    if (aktiv(p)) { offen++; return; } // App gerade offen → eigener Hinweis in der App statt Push
    const payload = nachricht(inhalt(chatN, msg, cid, p.pv !== "name", erw));
    const subs = await db.collection(`push/${uid}/subs`).orderBy("at", "desc").limit(MAX_GERAETE).get();
    await Promise.all(subs.docs.map(async (s) => {
      const a = abo(s.data());
      if (!a) return;
      try {
        const v = await vapid();
        // ohne topic: jede Nachricht kommt an, der Service Worker zählt sie („4 neue“)
        const r = await webpush.sendNotification(a, payload, { TTL: 86400, timeout: WARTE_DIENST_MS, urgency: "high", vapidDetails: null, headers: { Authorization: anmeldung(a.endpoint, v) } });
        gesendet++;
        // Gerätekennung (Dokument-ID, kein persönliches Datum) und Alter des Abos: zeigt, an welches Gerät der Push ging (Fehler 10.12.2026)
        if (r && r.headers && r.headers["apns-id"]) logger.info("Push angenommen", { apns: r.headers["apns-id"], status: r.statusCode, geraet: s.id, aboTage: Math.round((Date.now() - (+s.data().at || 0)) / 864e5) });
      } catch (e) {
        // Gerät abgemeldet / Abo abgelaufen → Eintrag löschen
        // 403 VapidPkHashMismatch: Abo gehört zu einem anderen Schlüssel → ebenfalls unbrauchbar
        if (e && (e.statusCode === 404 || e.statusCode === 410 || (e.statusCode === 403 && /VapidPkHashMismatch/.test(String(e.body))))) { await s.ref.delete().catch(() => {}); entfernt++; }
        else logger.warn("Push fehlgeschlagen", { status: e && e.statusCode, grund: String((e && e.body) || (e && e.message) || "").slice(0, 200), apns: e && e.headers && e.headers["apns-id"], dienst: String(a.endpoint).split("/")[2] });
      }
    }));
    iphone += await anIphones(uid, payload, () => chatZahl(uid, cid, rd.exists ? rd.data() : null), cfg.exists ? cfg.data().ton : "");
  }));
  logger.info("pushChat", { cid, an: an.length, gesendet, entfernt, offen, iphone });
});

/* Reaktion auf eine Chat-Nachricht → Push an die Verfasserin (Ferdinand 18.12.2026). Läuft bei jeder Änderung einer Nachricht
   (Reaktion, Stimme, Bearbeiten), endet ohne Lesen, wenn keine neue fremde Reaktion dazukam. Gleiche Schalter wie Chat-Nachrichten:
   push/{uid}.off.chat, Chat stumm, blockiert, App offen (dort zeigt der Hinweis in der App die Reaktion, chats/{cid}.ev). */
export const reaktionPush = onDocumentUpdated({ document: "chats/{cid}/msgs/{mid}", retry: false, serviceAccount: SA_PUSH }, async (ev) => {
  const vor = ev.data && ev.data.before && ev.data.before.exists ? ev.data.before.data() : null;
  const nach = ev.data && ev.data.after && ev.data.after.exists ? ev.data.after.data() : null;
  const r = neueReaktion(vor, nach);
  if (!r) return;
  if (ev.time && Date.now() - Date.parse(ev.time) > MAX_ALTER_MS) return;
  if (await pushAus()) return;
  if (!(await vapid())) return;
  const cid = ev.params.cid, an = nach.from;
  const cs = await db.doc("chats/" + cid).get();
  if (!cs.exists) return;
  const chat = cs.data(), m = Array.isArray(chat.members) ? chat.members : [];
  if (!m.includes(r.von) || !m.includes(an)) return; // beide müssen (noch) Mitglied sein
  const [cfg, pref, blk] = await Promise.all([db.doc(`chcfg/${an}/c/${cid}`).get(), db.doc(`push/${an}`).get(), db.doc(`blocks/${an}_${r.von}`).get()]);
  if (blk.exists) return;
  const p = pref.exists ? pref.data() : null;
  if (!p || stumm(cfg.exists ? cfg.data() : null, p)) return;
  if (aktiv(p)) return; // App offen → Hinweis in der App
  if (!(await rateOk(r.von))) return;
  const name = (await profilName(r.von)) || "";
  const chatN = Object.assign({}, chat, { names: { [r.von]: name } });
  const n = await anGeraete(an, nachricht(reaktionInhalt(chatN, nach, r, cid, p.pv !== "name")));
  logger.info("reaktionPush", { cid, gesendet: n });
});

/* ---------- 2) Notbremse, stufenweise (Sicherheitsprüfung 08.12.2026, K2/K3) ----------
   Das Budget (Google Cloud › Abrechnung › Budgets, 2 €) meldet sich mehrmals täglich über das Pub/Sub-Thema „budget-notbremse“.
   Stufe 1 (Kosten ≥ 2 €): nur Push aus (srv/bremse.push = false). Wird automatisch wieder an, sobald die Kosten unter dem Budget
           liegen (neuer Monat).
   Stufe 2 (Kosten ≥ 5 €): Abrechnung des Projekts trennen (Google-Anleitung „Disable billing usage with notifications“).
           Alle kostenpflichtigen Dienste stoppen, das Projekt fällt auf die kostenlosen Grenzen zurück. Wieder verknüpfen nur von Hand.
   Eigenes Dienstkonto „notbremse“: nur „Projekt-Abrechnungsmanager“ + Firestore (für srv/bremse), kein Recht auf Code. */
const billing = new CloudBillingClient();
export const notbremse = onMessagePublished({ topic: "budget-notbremse", retry: false, maxInstances: 1, serviceAccount: SA_BREMSE }, async (ev) => {
  let daten = null;
  try { daten = ev.data.message.json; } catch (e) { daten = null; }
  if (!daten) { try { daten = JSON.parse(Buffer.from(ev.data.message.data, "base64").toString()); } catch (e) { daten = null; } }
  await brevoLebenszeichen().catch((e) => logger.warn("Brevo-Lebenszeichen fehlgeschlagen", { grund: String(e && e.message).slice(0, 200) }));
  const stufe = bremsStufe(daten);
  const info = { stufe, kosten: daten && daten.costAmount, budget: daten && daten.budgetAmount };
  if (stufe < 0) { logger.warn("Budget-Meldung unlesbar", info); return; }
  const ref = db.doc("srv/bremse");
  const alt = (await ref.get()).data() || {};
  if (stufe === 0) {
    if (alt.push === false) { await ref.set({ push: true, at: Date.now(), ...info }, { merge: true }); logger.info("Notbremse gelöst: Push wieder an", info); }
    return;
  }
  if (alt.push !== false) { await ref.set({ push: false, at: Date.now(), ...info }, { merge: true }); logger.warn("NOTBREMSE Stufe 1: Push aus", info); }
  if (stufe < 2) return;
  const name = "projects/" + PROJ;
  let an = true;
  try { const [b] = await billing.getProjectBillingInfo({ name }); an = !!b.billingEnabled; } catch (e) { an = true; }
  if (!an) { logger.info("Abrechnung schon getrennt"); return; }
  await billing.updateProjectBillingInfo({ name, projectBillingInfo: { billingAccountName: "" } });
  await ref.set({ abrechnung: "getrennt", atAbr: Date.now() }, { merge: true });
  logger.error("NOTBREMSE Stufe 2: Abrechnung getrennt", info);
});

/* ---------- 3) E-Mails über Brevo (Ferdinand 09.12.2026: Entwurf A „Ruhiges Glas“, Versand über Brevo) ----------
   Firebase erlaubt beim Bestätigen keinen eigenen Text, deshalb erzeugt der Server den echten Firebase-Link
   (Admin SDK) und verschickt die gestaltete Mail selbst. Schlüssel nur in Firestore srv/brevo = {key} (Regeln: srv/* gesperrt),
   nie im Repo. Fehlt der Schlüssel oder streikt Brevo, antwortet die Funktion „unavailable“ und die App nimmt die
   bisherige Firebase-Mail (nichts geht verloren).
   Missbrauchsschutz: je Konto bzw. je Adresse 3 Mails/Stunde, alle zusammen 250/Tag, Passwort-Mail verrät nie,
   ob es die Adresse gibt. */
let BREVO = { at: 0, key: "" };
async function brevoKey() {
  if (Date.now() - BREVO.at < 300e3) return BREVO.key;
  const d = await db.doc("srv/brevo").get();
  BREVO = { at: Date.now(), key: d.exists && typeof d.data().key === "string" ? d.data().key.trim() : "" };
  return BREVO.key;
}
async function bremseMail(id) {
  return db.runTransaction(async (tx) => {
    const rRef = db.doc("srv/ml_" + id), tRef = db.doc("srv/mail_tag");
    const [r, t] = await Promise.all([tx.get(rRef), tx.get(tRef)]);
    const a = rateMail(r.exists ? r.data() : null), b = tagOk(t.exists ? t.data() : null);
    if (!a.ok || !b.ok) return a.ok ? "tag" : "stunde";
    tx.set(rRef, a.neu); tx.set(tRef, b.neu);
    return "";
  });
}
async function senden(an, m, art) {
  const key = await brevoKey();
  if (!key) throw new HttpsError("unavailable", "kein-schluessel");
  const r = await fetch("https://api.brevo.com/v3/smtp/email", {
    method: "POST",
    headers: { "api-key": key, "content-type": "application/json", accept: "application/json" },
    body: JSON.stringify({ sender: ABSENDER, to: [{ email: an }], subject: m.betreff, htmlContent: m.html, textContent: m.text, tags: [art] }),
    signal: AbortSignal.timeout(10000)
  }).catch((e) => ({ ok: false, status: 0, text: async () => String(e && e.message) }));
  if (!r.ok) {
    logger.error("Brevo lehnt ab", { art, status: r.status, grund: String(await r.text().catch(() => "")).slice(0, 300) });
    throw new HttpsError("unavailable", "versand");
  }
}
async function profilName(uid) {
  const pf = await db.doc("profiles/" + uid).get().catch(() => null);
  return pf && pf.exists && typeof pf.data().name === "string" ? pf.data().name : "";
}
/* Brevo sperrt API-Schlüssel nach 90 Tagen ohne Nutzung (Ferdinand 10.12.2026: „mindestens alle 85 Tage“).
   Die Budget-Meldungen kommen mehrmals täglich über die Notbremse; dabei höchstens alle 7 Tage eine harmlose Leseabfrage
   (Statistik der Transaktions-Mails, keine Mail, keine Kosten). Ergebnis in srv/brevo.ping/pingOk. */
const PING_ALLE_MS = 7 * 864e5;
async function brevoLebenszeichen() {
  const ref = db.doc("srv/brevo");
  const d = await ref.get();
  const v = d.exists ? d.data() : null;
  if (!v || typeof v.key !== "string" || !v.key.trim()) return;
  if (typeof v.ping === "number" && Date.now() - v.ping < PING_ALLE_MS) return;
  const r = await fetch("https://api.brevo.com/v3/smtp/statistics/aggregatedReport?days=1", { headers: { "api-key": v.key.trim(), accept: "application/json" }, signal: AbortSignal.timeout(10000) });
  await ref.set({ ping: Date.now(), pingOk: r.ok, pingStatus: r.status }, { merge: true });
  if (r.ok) logger.info("Brevo-Lebenszeichen ok"); else logger.error("Brevo-Schlüssel antwortet nicht (abgelaufen?) – neuen Schlüssel in srv/brevo eintragen", { status: r.status });
}
const MAIL_OPT = { serviceAccount: SA_MAIL, maxInstances: 2, concurrency: 1, timeoutSeconds: 20 };

export const mailBestaetigen = onCall(MAIL_OPT, async (req) => {
  const a = req.auth;
  const an = adresse(a && a.token && a.token.email);
  if (!a || !an) throw new HttpsError("unauthenticated", "anmelden");
  if (a.token.email_verified) return { ok: true, schon: true };
  if (!(await brevoKey())) throw new HttpsError("unavailable", "kein-schluessel");
  const zu = await bremseMail(kennung("u:" + a.uid));
  if (zu) throw new HttpsError("resource-exhausted", zu);
  const z = ziel(req.data && req.data.url);
  const link = eigenerLink(await getAuth().generateEmailVerificationLink(an, z ? { url: z } : undefined), z);
  await senden(an, mail("bestaetigen", link, await profilName(a.uid)), "bestaetigen");
  logger.info("Mail bestätigen verschickt", { uid: a.uid });
  return { ok: true };
});

export const mailPasswort = onCall(MAIL_OPT, async (req) => {
  const an = adresse(req.data && req.data.email);
  if (!an) throw new HttpsError("invalid-argument", "adresse");
  if (!(await brevoKey())) throw new HttpsError("unavailable", "kein-schluessel");
  const zu = await bremseMail(kennung("m:" + an));
  if (zu) throw new HttpsError("resource-exhausted", zu);
  let u = null;
  try { u = await getAuth().getUserByEmail(an); } catch (e) { u = null; }
  if (!u || u.disabled) { logger.info("Passwort-Mail: Adresse unbekannt (keine Mail)"); return { ok: true }; } // nichts verraten
  const z = ziel(req.data && req.data.url);
  const link = eigenerLink(await getAuth().generatePasswordResetLink(an, z ? { url: z } : undefined), z);
  await senden(an, mail("passwort", link, await profilName(u.uid)), "passwort");
  logger.info("Mail Passwort verschickt", { uid: u.uid });
  return { ok: true };
});

/* ---------- 4) Mitteilungen für Beobachter einer Reise (Ferdinand 10.12.2026, F4; Bericht beobachter-start/bericht.md) ----------
   Stündlich: Reisen, die in den letzten SUCH_TAGE Tagen gespeichert wurden und Beobachter haben → fällige Mitteilungen
   (losgereist / Tageszusammenfassung abends Ortszeit / wieder zurück). Was schon geschickt ist, steht in srv/obs_{reise}
   (nur der Server). Grundlage ist der öffentliche Teil (trips/{id}.json), also nur, was Beobachter ohnehin sehen.
   Aus: push/{uid}.off.reise (App: Einstellungen › Mitteilungen › Reisen) und beim Reisenden t.obsV.sum = false (nur Tageszusammenfassung).
   Dazu (16.12.2026) die Abend-Erinnerung an Besitzer/Mitreisende um 19 Uhr Ortszeit, wenn Beobachter heute noch nichts sehen (erinnerung()),
   aus je Reise mit t.obsV.erin = false.
   Notbremse Stufe 1 gilt auch hier. Cloud Scheduler: 1 Auftrag (3 je Konto kostenlos). */
async function anGeraete(uid, payload) {
  const subs = await db.collection(`push/${uid}/subs`).orderBy("at", "desc").limit(MAX_GERAETE).get();
  let n = 0;
  await Promise.all(subs.docs.map(async (s) => {
    const a = abo(s.data());
    if (!a) return;
    try {
      const v = await vapid();
      await webpush.sendNotification(a, payload, { TTL: 6 * 3600, timeout: WARTE_DIENST_MS, urgency: "normal", vapidDetails: null, headers: { Authorization: anmeldung(a.endpoint, v) } });
      n++;
    } catch (e) {
      if (e && (e.statusCode === 404 || e.statusCode === 410 || (e.statusCode === 403 && /VapidPkHashMismatch/.test(String(e.body))))) await s.ref.delete().catch(() => {});
      else logger.warn("Reise-Push fehlgeschlagen", { status: e && e.statusCode, dienst: String(a.endpoint).split("/")[2] });
    }
  }));
  return n + (await anIphones(uid, payload));
}
const SEITE = 100, MAX_REISEN = 500; // Kostenbremse: höchstens 500 gelesene Reisen je Stunde
const OBS_OPT = { serviceAccount: SA_PUSH, maxInstances: 1, timeoutSeconds: 120 };
export const beobachterAbend = onSchedule(Object.assign({ schedule: "5 * * * *", timeZone: "Etc/UTC", retryCount: 0 }, OBS_OPT), async () => {
  if (await pushAus()) { logger.info("Push aus (Notbremse Stufe 1)"); return; }
  if (!(await vapid())) return;
  const jetzt = Date.now();
  // seitenweise, zuletzt geänderte zuerst: vorher fielen ab 500 Reisen gerade die neuesten heraus, und alle lagen zugleich im Speicher
  let reisen = 0, gesendet = 0, geprueft = 0, letzte = null;
  const basis = db.collection("trips").where("updatedAt", ">=", jetzt - SUCH_TAGE * 864e5).orderBy("updatedAt", "desc").limit(SEITE);
  while (geprueft < MAX_REISEN) {
    const qs = await (letzte ? basis.startAfter(letzte) : basis).get();
    geprueft += qs.size; letzte = qs.docs[qs.size - 1] || null;
    for (const d of qs.docs) {
      const doc = d.data();
      if (doc.deleted || !doc.json) continue;
      const an = beobachter(doc);
      if (!an.length) continue;
      let t = null; try { t = JSON.parse(doc.json); } catch (e) { continue; }
      const sref = db.doc("srv/obs_" + d.id), st = await sref.get(), stand = st.exists ? st.data() : {};
      let wer = "";
      const pf = doc.owner ? await db.doc("profiles/" + doc.owner).get() : null;
      if (pf && pf.exists && typeof pf.data().name === "string") wer = pf.data().name;
      const L = faellig(t, jetzt, stand, wer), E = erinnerung(t, jetzt, stand, an.length);
      if (!L.length && !E) continue;
      reisen++;
      // erst vermerken, dann senden: lieber eine Mitteilung verpassen als doppelt schicken
      const neu = {}; L.forEach((m) => { neu[m.art] = m.key; }); if (E) neu.erin = E.key;
      await sref.set(Object.assign({ at: jetzt }, neu), { merge: true });
      if (L.length) for (const uid of an) {
        const p = await db.doc("push/" + uid).get(), pref = p.exists ? p.data() : null;
        if (!pref || reiseAus(pref)) continue;
        for (const m of L) gesendet += await anGeraete(uid, reiseNachricht({ tid: d.id, art: m.art, title: m.title, body: m.body }, APP_ADRESSE));
      }
      // Abend-Erinnerung an Besitzer und Mitreisende (nicht, wenn die App gerade offen ist: dann sieht man es ohnehin)
      if (E) for (const uid of reisende(doc)) {
        const p = await db.doc("push/" + uid).get(), pref = p.exists ? p.data() : null;
        if (!pref || (pref.off && pref.off.trip) || aktiv(pref)) continue;
        gesendet += await anGeraete(uid, reiseNachricht({ tid: d.id, art: E.art, title: E.title, body: E.body }, APP_ADRESSE));
      }
    }
    if (qs.size < SEITE) break;
  }
  if (geprueft >= MAX_REISEN) logger.warn("beobachterAbend: Obergrenze erreicht, ältere Reisen nicht geprüft", { geprueft });
  logger.info("beobachterAbend", { geprueft, reisen, gesendet });
});

/* Kommentare, Erwähnungen, Antworten und Herzen (Ferdinand 11.12.2026 „Alle vier ergänzen“; vorher nur Antworten unter off.reise).
   trips/{tid}/comments|pcomments/{cid} → je Person höchstens eine Mitteilung (Erwähnung > Antwort > dein Foto > Kommentar in deiner Reise);
   Herzen (pid lk:/lc:) nur an die Person, deren Foto/Kommentar es ist. Aus: push/{uid}.off.cmt bzw. .like */
async function kommentarSenden(ev, priv) {
  const c = ev.data && ev.data.data();
  const tid = ev.params.tid;
  if (!c || typeof c.by !== "string" || !c.by) return;
  if (await pushAus()) return;
  const ts = await db.doc("trips/" + tid).get();
  if (!ts.exists) return;
  const doc = ts.data();
  const pid = typeof c.pid === "string" ? c.pid : "";
  const fid = /^(ph|lk):([A-Za-z0-9_-]{1,80})$/.exec(pid);
  const foto = fid ? await db.doc(`trips/${tid}/photos/${fid[2]}`).get() : null;
  const fd = foto && foto.exists ? foto.data() : null;
  // Herz am Kommentar: Empfänger aus dem Kommentar selbst, nicht aus dem frei beschreibbaren Feld cby
  const kid = /^lc:([A-Za-z0-9_-]{1,80})$/.exec(pid);
  let kd = null;
  if (kid) { const k = await db.doc(`trips/${tid}/${priv ? "pcomments" : "comments"}/${kid[1]}`).get(); kd = k.exists ? k.data() : null; c.cby = kd ? kd.by : ""; }
  const L = kommentarEmpf(c, doc, fd, priv);
  if (!L.length) return;
  if (!(await vapid())) return;
  if (!(await rateOk(c.by))) return;
  const wer = (await profilName(c.by)) || "Jemand";
  let t = null; try { t = JSON.parse(doc.json || "{}"); } catch (e) { t = {}; }
  // Herz am Kommentar: Ziel ist, worunter der Kommentar steht (Ort oder Foto ph:…)
  const kpid = kid ? (kd && typeof kd.pid === "string" ? kd.pid : "") : pid;
  const kf = /^ph:([A-Za-z0-9_-]{1,80})$/.exec(kpid);
  const ort = fd && typeof fd.place === "string" ? fd.place : /^[A-Za-z0-9_-]{1,80}$/.test(kpid) ? kpid : "";
  // Tipp öffnet das Foto (ph:ID, App sucht den Ort dazu), sonst den Ort (Ferdinand 18.12.2026)
  const fotoZiel = fid ? "ph:" + fid[2] : kf ? kpid : ort;
  const wo = ort && t.places && t.places[ort] && typeof t.places[ort].n === "string" ? t.places[ort].n : "";
  let gesendet = 0;
  await Promise.all(L.map(async (e) => {
    const [p, blk] = await Promise.all([db.doc("push/" + e.an).get(), db.doc(`blocks/${e.an}_${c.by}`).get()]);
    const pref = p.exists ? p.data() : null;
    if (!pref || blk.exists || artAus(pref, e.art) || aktiv(pref)) return;
    const x = kommentarText(e.k, wer, doc.name || t.name, wo, c.text, pref.pv !== "name");
    gesendet += await anGeraete(e.an, artNachricht({ tid, pid: fotoZiel, art: e.art, title: x.title, body: x.body }, APP_ADRESSE));
  }));
  logger.info("kommentarPush", { tid, an: L.length, gesendet });
}
export const antwortPush = onDocumentCreated({ document: "trips/{tid}/comments/{cid}", retry: false, serviceAccount: SA_PUSH }, (ev) => kommentarSenden(ev, false));
export const antwortPushPriv = onDocumentCreated({ document: "trips/{tid}/pcomments/{cid}", retry: false, serviceAccount: SA_PUSH }, (ev) => kommentarSenden(ev, true));

/* Reisen: Beitritte (an Besitzer), Einladungen (an eingeladene Person, gefunden über ihre Freundschaft mit der einladenden Person:
   follows/{eingeladen}_{besitzer}.fromEmail – der Server braucht so kein Recht auf Firebase Auth), Beobachter-Anfragen (an Besitzer).
   Aus: push/{uid}.off.trip */
async function einzeln(an, von, art, payload) {
  const [p, blk] = await Promise.all([db.doc("push/" + an).get(), db.doc(`blocks/${an}_${von}`).get()]);
  const pref = p.exists ? p.data() : null;
  if (!pref || blk.exists || artAus(pref, art) || aktiv(pref)) return 0;
  return anGeraete(an, payload(pref));
}
export const reisePush = onDocumentWritten({ document: "trips/{tid}", retry: false, serviceAccount: SA_PUSH, maxInstances: 2, timeoutSeconds: 20 }, async (ev) => {
  const vor = ev.data && ev.data.before && ev.data.before.exists ? ev.data.before.data() : null;
  const nach = ev.data && ev.data.after && ev.data.after.exists ? ev.data.after.data() : null;
  const r = reiseAenderung(vor, nach);
  if (!r.beitritt.length && !r.einladung.length) return;
  if (ev.time && Date.now() - Date.parse(ev.time) > FRISCH_MS) return;
  if (await pushAus()) return;
  if (!(await vapid())) return;
  const tid = ev.params.tid, reise = typeof nach.name === "string" ? nach.name : "";
  let n = 0;
  for (const b of r.beitritt) {
    const x = reiseText("join", (await profilName(b.wer)) || "Jemand", reise, b.beob);
    n += await einzeln(b.an, b.wer, "trip", () => artNachricht({ tid, art: "trip", title: x.title, body: x.body }, APP_ADRESSE));
  }
  if (r.einladung.length && (await rateOk(nach.owner))) {
    const wer = (await profilName(nach.owner)) || "Jemand";
    for (const e of r.einladung) {
      const q = await db.collection("follows").where("to", "==", nach.owner).where("fromEmail", "==", e.mail).limit(1).get();
      const an = q.empty ? "" : q.docs[0].data().from;
      if (!an || an === nach.owner || arr0(nach.members).includes(an)) continue;
      // fromEmail setzt die Person selbst → nur gegenseitige Freundschaft zählt (Besitzer → eingeladene Person besteht und ist angenommen)
      const zur = await db.doc(`follows/${nach.owner}_${an}`).get();
      if (!zur.exists || zur.data().st === "req") continue;
      const x = reiseText("inv", wer, reise, e.beob);
      n += await einzeln(an, nach.owner, "trip", () => artNachricht({ art: "trip", zu: ["einladungen", "1"], title: x.title, body: x.body }, APP_ADRESSE));
    }
  }
  logger.info("reisePush", { tid, beitritt: r.beitritt.length, einladung: r.einladung.length, gesendet: n });
});
function arr0(x) { return Array.isArray(x) ? x : []; }
export const beobAnfragePush = onDocumentCreated({ document: "vreqs/{id}", retry: false, serviceAccount: SA_PUSH }, async (ev) => {
  const v = ev.data && ev.data.data();
  if (!v || typeof v.trip !== "string" || !/^[A-Za-z0-9_-]{1,80}$/.test(v.trip)) return;
  const ts = await db.doc("trips/" + v.trip).get();
  const a = beobAnfrage(v, ev.params.id, ts.exists ? ts.data() : null);
  if (!a) return;
  if (await pushAus()) return;
  if (!(await vapid())) return;
  if (!(await rateOk(a.von))) return;
  const x = reiseText("vreq", (await profilName(a.von)) || "Jemand", a.reise, true);
  const n = await einzeln(a.an, a.von, "trip", () => artNachricht({ art: "trip", zu: ["anfrage", v.trip], title: x.title, body: x.body }, APP_ADRESSE));
  logger.info("beobAnfragePush", { gesendet: n });
});

/* Reisepläne und Tipps: Ankündigung planIn/{an}/items/{id} (nicht bei nt:false), Tipp planTips/{an}/items/{id}. Aus: push/{uid}.off.plan */
async function planSenden(a, zu) {
  if (!a) return 0;
  if (await pushAus()) return 0;
  if (!(await vapid())) return 0;
  if (!(await rateOk(a.von))) return 0;
  const title = a.titel(await profilName(a.von)); // Name aus dem Profil, nicht aus dem frei beschreibbaren Eintrag
  return einzeln(a.an, a.von, "plan", (pref) => artNachricht({ art: "plan", zu: zu || a.zu, title, body: pref.pv === "name" ? "Neu in Yovamo" : a.body }, APP_ADRESSE));
}
export const ankuendigungPush = onDocumentCreated({ document: "planIn/{an}/items/{id}", retry: false, serviceAccount: SA_PUSH }, async (ev) => {
  const n = await planSenden(ankuendigung(ev.data && ev.data.data(), ev.params.an), ["ankuendigung", ev.params.id]);
  logger.info("ankuendigungPush", { gesendet: n });
});
export const tippPush = onDocumentCreated({ document: "planTips/{an}/items/{id}", retry: false, serviceAccount: SA_PUSH }, async (ev) => {
  const n = await planSenden(tipp(ev.data && ev.data.data(), ev.params.an));
  logger.info("tippPush", { gesendet: n });
});

/* (19) Personen auf Fotos markieren: Eintrag tagIn/{an}/items/{id} → Push an die markierte Person (abschaltbar: push/{uid}.off.tag) */
export const markiertPush = onDocumentCreated({ document: "tagIn/{an}/items/{id}", retry: false, serviceAccount: SA_PUSH }, async (ev) => {
  const c = ev.data && ev.data.data();
  const a = markiert(c, ev.params.an);
  if (!a) return;
  if (await pushAus()) return;
  if (!(await vapid())) return;
  const p = await db.doc("push/" + a.an).get(), pref = p.exists ? p.data() : null;
  if (!pref || (pref.off && pref.off.tag) || aktiv(pref)) return;
  const blk = await db.doc(`blocks/${a.an}_${c.by}`).get();
  if (blk.exists) return;
  if (!(await rateOk(c.by))) return;
  const pf = await db.doc("profiles/" + c.by).get();
  const wer = pf.exists && typeof pf.data().name === "string" ? pf.data().name : "Jemand";
  const title = String(wer).slice(0, 40) + " hat dich markiert";
  const body = pref.pv === "name" ? "Neue Markierung" : "Du bist " + a.text;
  const n = await anGeraete(a.an, markiertNachricht({ title, body, id: ev.params.id }, APP_ADRESSE));
  logger.info("markiertPush", { gesendet: n });
});

/* Herz an einer Story → Push an den Besitzer (Ferdinand 16.12.2026 „Push wie bei Foto-Likes“; abschaltbar wie Foto-Herzen: push/{uid}.off.like).
   Läuft bei jedem Schreiben in v (auch Ansehen), endet dann aber sofort ohne Lesen, wenn lk nicht neu auf true steht. */
export const storyHerzPush = onDocumentWritten({ document: "stories/{uid}/items/{sid}/v/{vid}", retry: false, serviceAccount: SA_PUSH }, async (ev) => {
  const vorher = ev.data && ev.data.before && ev.data.before.exists ? ev.data.before.data() : null;
  const nachher = ev.data && ev.data.after && ev.data.after.exists ? ev.data.after.data() : null;
  const a = storyHerz(vorher, nachher, ev.params.uid, ev.params.vid);
  if (!a) return;
  if (await pushAus()) return;
  if (!(await vapid())) return;
  const [p, blk] = await Promise.all([db.doc("push/" + a.an).get(), db.doc(`blocks/${a.an}_${a.von}`).get()]);
  const pref = p.exists ? p.data() : null;
  if (!pref || blk.exists || artAus(pref, "like") || aktiv(pref)) return;
  if (!(await rateOk(a.von))) return;
  const x = storyHerzText((await profilName(a.von)) || "Jemand", pref.pv !== "name");
  const n = await anGeraete(a.an, artNachricht({ art: "like", zu: ["story", ev.params.sid], title: x.title, body: x.body }, APP_ADRESSE));
  logger.info("storyHerzPush", { gesendet: n });
});

/* Freundschaftsanfrage / angenommen: follows/{von}_{an} → Push (abschaltbar: push/{uid}.off.friend, Regeln Stand 20) */
export const freundPush = onDocumentWritten({ document: "follows/{id}", retry: false, serviceAccount: SA_PUSH }, async (ev) => {
  const vor = ev.data && ev.data.before && ev.data.before.exists ? ev.data.before.data() : null;
  const nach = ev.data && ev.data.after && ev.data.after.exists ? ev.data.after.data() : null;
  const a = freund(vor, nach);
  if (!a || ev.params.id !== nach.from + "_" + nach.to) return;
  if (await pushAus()) return;
  if (!(await vapid())) return;
  const p = await db.doc("push/" + a.an).get(), pref = p.exists ? p.data() : null;
  if (!pref || (pref.off && pref.off.friend) || aktiv(pref)) return;
  const blk = await db.doc(`blocks/${a.an}_${a.von}`).get();
  if (blk.exists) return;
  if (!(await rateOk(a.von))) return;
  const wer = String((await profilName(a.von)) || "Jemand").slice(0, 40);
  const title = a.art === "req" ? "Freundschaftsanfrage" : wer + " hat angenommen";
  const body = a.art === "req" ? wer + " möchte mit dir befreundet sein" : "Ihr seid jetzt Freunde";
  const n = await anGeraete(a.an, freundNachricht({ title, body }, APP_ADRESSE));
  logger.info("freundPush", { art: a.art, gesendet: n });
});

/* ---------- 5) Privatsphäre-Filter parallel prüfen (Schritt 4, Phase 1) ----------
   Bei jeder Änderung einer Reise: öffentliche Fassung selbst berechnen (gleicher Code wie die App) und mit trips/{id}.json vergleichen.
   Schreibt nur Zähler und bei Abweichung die Namen der betroffenen Schlüssel nach srv/pubvergleich (keine Inhalte, keine Personen). */
export const pubVergleich = onDocumentWritten({ document: "trips/{tid}", retry: false, serviceAccount: SA_PUSH, maxInstances: 2, timeoutSeconds: 20 }, async (ev) => {
  const nach = ev.data && ev.data.after && ev.data.after.exists ? ev.data.after.data() : null;
  if(!nach || nach.deleted || !nach.json || !stichprobe(ev.id)) return;
  const vor = ev.data.before && ev.data.before.exists ? ev.data.before.data() : null;
  if(vor && vor.json === nach.json && vor.updatedAt === nach.updatedAt) return; // nur Mitglieder/Rollen geändert
  const priv = await db.doc(`trips/${ev.params.tid}/priv/data`).get();
  let r;
  try { r = vergleiche(nach, priv.exists ? priv.data() : null); } catch(e){ r = { art: "anders", schluessel: ["(Fehler: " + String(e && e.message).slice(0, 80) + ")"] }; }
  const upd = { [r.art]: FieldValue.increment(1), at: Date.now() };
  if(r.art === "anders") upd.letzte = { [ev.params.tid]: { at: Date.now(), schluessel: r.schluessel.slice(0, 20) } };
  if(r.art === "uebersprungen") upd.gruende = { [r.grund]: FieldValue.increment(1) };
  await db.doc("srv/pubvergleich").set(upd, { merge: true });
  if(r.art === "anders") logger.warn("pubVergleich: Abweichung", { schluessel: r.schluessel });
});

/* ---------- 6) Privatsphäre-Filter auf dem Server (Schritt 4 Phase 2, 13.12.2026) ----------
   Auslöser priv/data. Ist priv/data neuer als die Reise (nur die iPhone-App schreibt so), rechnet der Server
   json = pubOf(voll) und share/{beobachter} = shareFor(voll, beobachter) – in einer Transaktion mit dem
   AKTUELLEN Stand beider Dokumente (Ereignisse kommen mindestens einmal und nicht in Reihenfolge, daher nie den
   Ereignis-Inhalt verwenden). Schreibt die Web-App (Reise + priv/data mit gleichem updatedAt), passiert nichts. */
export const pubSchreiben = onDocumentWritten({ document: "trips/{tid}/priv/data", retry: false, serviceAccount: SA_PUSH, maxInstances: 2, timeoutSeconds: 30 }, async (ev) => {
  const nach = ev.data && ev.data.after && ev.data.after.exists ? ev.data.after.data() : null;
  if(!nach || !nach.json) return; // gelöscht oder leer
  const tid = ev.params.tid, tripRef = db.doc(`trips/${tid}`), privRef = db.doc(`trips/${tid}/priv/data`);
  const r = await db.runTransaction(async (tx) => {
    const [ts, ps] = await Promise.all([tx.get(tripRef), tx.get(privRef)]);
    const plan = planen(ts.exists ? ts.data() : null, ps.exists ? ps.data() : null, Date.now());
    if(plan.art !== "schreiben") return plan;
    const refs = plan.beob.map((u) => db.doc(`trips/${tid}/share/${u}`));
    const alt = refs.length ? await tx.getAll(...refs) : [];
    let n = 0;
    plan.beob.forEach((u, i) => {
      const js = freigabe(plan.voll, u, plan.tag), a = alt[i] && alt[i].exists ? alt[i].data() : null;
      if(gleich(a ? a.json : "", js)) return;
      tx.set(refs[i], { json: js, updatedAt: Date.now() }); n++;
    });
    tx.set(tripRef, plan.reise, { merge: true });
    return { art: "geschrieben", freigaben: n };
  });
  if(r.art === "geschrieben") logger.info("pubSchreiben: öffentliche Fassung vom Server", { freigaben: r.freigaben });
});

/* ---------- 7) Konto löschen (Ferdinand 13.12.2026: „Auf dem Server (Function)“) ----------
   Aufruf nur angemeldet und mit frischer Anmeldung (App fragt vorher das Passwort ab, höchstens 5 min alt).
   Räumt ab wie acctWipe in der Web-App (lib/konto-loeschen.js), dann wird die Anmeldung gelöscht.
   Dienstkonto mail-versand: hat genau Firestore + Firebase Auth (functions/mail-einrichten.sh). */
export const kontoLoeschen = onCall({ serviceAccount: SA_MAIL, maxInstances: 2, concurrency: 1, timeoutSeconds: 120 }, async (req) => {
  const nein = kontoPruefen(req.auth, Date.now());
  if (nein === "unauthenticated") throw new HttpsError("unauthenticated", "anmelden");
  if (nein) throw new HttpsError("failed-precondition", "passwort-erneut");
  if (!req.data || req.data.bestaetigt !== true) throw new HttpsError("invalid-argument", "bestaetigen");
  const me = req.auth.uid, mail = (req.auth.token && req.auth.token.email_verified && adresse(req.auth.token.email)) || ""; // unbestätigte Adresse: nie fremde Einladungen zurückziehen
  const { zahl, fehler } = await kontoAbraeumen(db, FieldValue, me, mail);
  if (fehler.length) logger.warn("Konto löschen: einzelne Schritte fehlgeschlagen", { uid: me, n: fehler.length, erste: fehler.slice(0, 5) });
  await getAuth().deleteUser(me);
  logger.info("Konto gelöscht", { uid: me, ...zahl });
  return { ok: true };
});
