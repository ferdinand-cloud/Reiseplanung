/* Reine Logik für Push an die iPhone-App über Apple (APNs, HTTP/2 mit Schlüssel-Anmeldung), ohne Firebase testbar.
   Seit 24.12.2026 (Thread „Push-Mitteilungen in der iPhone-App bauen“). Quellen: Apple-Doku „Establishing a token-based
   connection to APNs“, „Sending notification requests to APNs“, „Generating a remote notification“, „Handling notification
   responses from APNs“.
   Datenmodell:
   - push/{uid}/ios/{token} = {env: "dev"|"prod", at, v?, ton?}  (Gerätekennung der iPhone-App, Dokument-ID = Kennung in Hex;
     ton = gewählter Mitteilungston, fehlt = Esel „I-A“ als Standard, Ferdinand 24.12.2026; Regeln (28)/(29))
   - chcfg/{uid}/c/{chat}.ton = eigener Ton für diesen Chat (geht vor dem Gerät, 25.12.2026)
   - srv/apns = {team, kid, p8, kidDev?, p8Dev?, bundle?}    (nur der Server; schreibt die Action aus GitHub-Secrets)
   Die Nutzlast entsteht aus derselben Web-Push-Nachricht (nachricht/artNachricht/reiseNachricht …), damit Web und iPhone
   dasselbe sagen (docs/PUSH-DESIGN.md). */
import { createSign, createPrivateKey } from "node:crypto";

export const BUNDLE = "com.yovamo.app";
export const HOST = { prod: "api.push.apple.com", dev: "api.sandbox.push.apple.com" };
export const MAX_NUTZLAST = 4096;           // Apple: höchstens 4 KB für normale Mitteilungen
export const JWT_ERNEUERN_S = 40 * 60;      // Apple: frühestens nach 20, spätestens nach 60 Minuten neu

/** Mitteilungstöne der iPhone-App: Kennung → Dateiname im App-Bundle (apple/Yovamo/Toene/, Apple: caf/aiff/wav, < 30 s).
    „std“ = iPhone-Standardton. Unbekannt oder fehlend = Esel (Standard seit 24.12.2026, Ferdinand). Fehlt die Datei auf einem
    älteren App-Stand, spielt iOS den Standardton. Neue Töne: hier, in der App (MitteilungsTon) und in den Regeln (28) ergänzen. */
export const TOENE = { esel: "esel.caf", wal: "wal.caf", drache: "drache.caf", biber: "biber.caf", std: "default" };
export const TON_STANDARD = "esel";
export function gueltigerTon(t) { return typeof t === "string" && Object.hasOwn(TOENE, t); }
export function tonVon(d) { const t = d && d.ton; return gueltigerTon(t) ? t : TON_STANDARD; }
/** Ton für eine Mitteilung: eigener Ton des Chats (chcfg/{uid}/c/{chat}.ton, seit 25.12.2026) vor dem Ton des Geräts */
export function tonFuer(chatTon, geraetTon) { return gueltigerTon(chatTon) ? chatTon : gueltigerTon(geraetTon) ? geraetTon : TON_STANDARD; }

/** Gerätekennung aus Firestore prüfen → {token, env, ton} oder null */
export function geraet(id, d) {
  if (typeof id !== "string" || !/^[0-9a-f]{64,200}$/.test(id)) return null;
  const env = d && d.env === "dev" ? "dev" : d && d.env === "prod" ? "prod" : "";
  if (!env) return null;
  return { token: id, env, ton: tonVon(d) };
}

/** Anfrage (aus anfrage()) mit dem Ton des Geräts. Leise Mitteilungen (Herzen) bleiben ohne Ton. */
export function mitTon(a, ton) {
  if (!a) return a;
  const n = JSON.parse(a.nutzlast);
  if (!n.aps || !n.aps.sound) return a;
  n.aps.sound = TOENE[Object.hasOwn(TOENE, ton) ? ton : TON_STANDARD];
  return Object.assign({}, a, { nutzlast: JSON.stringify(n) });
}

function b64url(b) { return Buffer.from(b).toString("base64").replace(/=+$/, "").replace(/\+/g, "-").replace(/\//g, "_"); }

/** Anmelde-Token (JWT, ES256) aus Team-ID, Key-ID und privatem Schlüssel (.p8-Inhalt). sek = Ausstellzeit in Sekunden */
export function jwt(team, kid, p8, sek = Math.floor(Date.now() / 1000)) {
  const kopf = b64url(JSON.stringify({ alg: "ES256", kid }));
  const inhalt = b64url(JSON.stringify({ iss: team, iat: sek }));
  const s = createSign("SHA256");
  s.update(kopf + "." + inhalt);
  // APNs erwartet die Signatur als r||s (64 Byte, „ieee-p1363“), nicht DER
  const sig = s.sign({ key: createPrivateKey(schluessel(p8)), dsaEncoding: "ieee-p1363" });
  return kopf + "." + inhalt + "." + b64url(sig);
}

/** .p8-Inhalt auch dann lesbar machen, wenn Zeilenumbrüche beim Einfügen verloren gingen */
export function schluessel(p8) {
  let t = String(p8 || "").trim().replace(/\\n/g, "\n");
  if (!/-----BEGIN PRIVATE KEY-----/.test(t)) t = "-----BEGIN PRIVATE KEY-----\n" + t + "\n-----END PRIVATE KEY-----";
  const roh = t.replace(/-----(BEGIN|END) PRIVATE KEY-----/g, "").replace(/\s+/g, "");
  return "-----BEGIN PRIVATE KEY-----\n" + roh.replace(/(.{64})/g, "$1\n").replace(/\n$/, "") + "\n-----END PRIVATE KEY-----\n";
}

/** Schlüssel je Umgebung aus srv/apns: Apple vergibt seit 2025 auch Schlüssel nur für Sandbox oder nur für Production.
    Ein Schlüssel für beide (kid/p8) reicht; kidDev/p8Dev nur, wenn es für die Entwicklung einen eigenen gibt. */
export function zugang(cfg, env) {
  if (!cfg || typeof cfg.team !== "string" || !/^[A-Z0-9]{10}$/.test(cfg.team)) return null;
  const kid = env === "dev" && cfg.kidDev ? cfg.kidDev : cfg.kid;
  const p8 = env === "dev" && cfg.p8Dev ? cfg.p8Dev : cfg.p8;
  if (typeof kid !== "string" || !/^[A-Z0-9]{10}$/.test(kid) || typeof p8 !== "string" || p8.length < 100) return null;
  return { team: cfg.team, kid, p8, bundle: typeof cfg.bundle === "string" && cfg.bundle ? cfg.bundle : BUNDLE };
}

function kurz(s, n) { s = String(s || "").replace(/\s+/g, " ").trim(); return s.length > n ? s.slice(0, n - 1) + "…" : s; }

/** Ziel der Mitteilung als Abfrageteil („?chat=…“, „?reise=…&ort=…“, „?mitteilungen=1“) aus der Web-Adresse navigate */
export function zielVon(navigate) {
  try { const u = new URL(String(navigate || "")); return u.search || ""; } catch (e) { return ""; }
}

/** Web-Push-Nachricht (JSON-Text wie nachricht()/artNachricht()) → APNs-Anfrage {kopf, nutzlast} oder null.
    Stapel (thread-id) nach Entscheidung 5B (Ferdinand 13.12.2026): je Chat, je Reise, Soziales zusammen.
    Herzen leise (passive, ohne Ton; Entscheidung 2C). mutable-content für die spätere Service Extension (Profilbild, Bild). */
export function anfrage(webJson, jetzt = Date.now()) {
  let m = null;
  try { m = typeof webJson === "string" ? JSON.parse(webJson) : webJson; } catch (e) { m = null; }
  const n = m && m.notification;
  if (!n || typeof n !== "object") return null;
  const data = n.data && typeof n.data === "object" ? n.data : {};
  const go = zielVon(n.navigate);
  const q = new URLSearchParams(go);
  const cid = typeof data.cid === "string" && data.cid ? data.cid : q.get("chat") || "";
  const art = cid ? "chat" : typeof data.art === "string" ? data.art : "";
  const reise = q.get("reise") || "";
  const stapel = cid ? "chat-" + cid : reise ? "reise-" + reise : "sozial";
  const leise = art === "like";
  const aps = {
    alert: { title: kurz(n.title || "Yovamo", 120), body: kurz(n.body || "", 400) },
    "thread-id": stapel,
    "mutable-content": 1,
    "interruption-level": leise ? "passive" : "active",
  };
  if (!leise) aps.sound = "default";
  if (cid) aps.category = "CHAT";
  const nutzlast = { aps, go };
  if (cid) nutzlast.cid = cid;
  if (art) nutzlast.art = art;
  if (data.wer) nutzlast.wer = kurz(data.wer, 40);
  if (data.grp) { nutzlast.grp = 1; nutzlast.gname = kurz(data.gname, 40); }
  if (data.np) nutzlast.np = 1;
  let text = JSON.stringify(nutzlast);
  if (Buffer.byteLength(text) > MAX_NUTZLAST) { aps.alert.body = kurz(aps.alert.body, 100); text = JSON.stringify(nutzlast); }
  const kopf = {
    "apns-push-type": "alert",
    "apns-priority": leise ? "5" : "10",
    "apns-expiration": String(Math.floor(jetzt / 1000) + (cid ? 86400 : 6 * 3600)),
  };
  return { kopf, nutzlast: text, stapel };
}

/** Antwort von Apple auswerten: Kennung löschen? (410 Unregistered = App gelöscht/Push aus; 400 BadDeviceToken = ungültig
    oder falsche Umgebung). Alles andere (403 Schlüssel, 429, 5xx) nur protokollieren. */
export function entfernen(status, grund) {
  if (status === 410) return true;
  if (status === 400 && /BadDeviceToken|DeviceTokenNotForTopic/.test(String(grund || ""))) return true;
  return false;
}

/** Zahl am App-Symbol wie die Web-App (chBadge/pushAppBadge, wie WhatsApp „ungelesene Chats“): Chats, deren letzte Nachricht
    von jemand anderem stammt und neuer ist als die eigene Lesestelle (chread/{uid}.m bzw. altes chat.read), ohne stumme,
    archivierte und gelöschte (ausgeblendete) Chats. Der Chat der gerade gemeldeten Nachricht zählt immer mit (seine letzte
    Nachricht ist beim Senden evtl. noch nicht eingetragen). chats = [{id, d}], gelesen = chread.m, cfgs = {cid: chcfg} */
export function ungelesenChats(chats, gelesen, cfgs, uid, cid) {
  const g = gelesen && typeof gelesen === "object" ? gelesen : {};
  const c0 = cfgs || {};
  const weg = (id) => { const c = c0[id] || {}; return !!c.mute || !!c.arc; };
  const ids = new Set();
  for (const { id, d } of chats || []) {
    const L = (d && d.last) || {};
    if (!L.at || !L.from || L.from === uid || weg(id)) continue;
    const c = c0[id] || {};
    if (typeof c.del === "number" && L.at <= c.del) continue;
    const r = Math.max(+g[id] || 0, +((d.read || {})[uid]) || 0);
    if (L.at > r) ids.add(id);
  }
  if (cid && !weg(cid)) ids.add(cid);
  return Math.min(ids.size, 999);
}

/** Anfrage mit Zahl am App-Symbol (aps.badge); ohne Zahl bleibt das Symbol, wie es ist */
export function mitZahl(a, zahl) {
  if (!a || typeof zahl !== "number" || !(zahl >= 0)) return a;
  const n = JSON.parse(a.nutzlast);
  n.aps.badge = Math.round(zahl);
  return Object.assign({}, a, { nutzlast: JSON.stringify(n) });
}
