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

export const MAX_WARTE_MS = 24 * 3600 * 1000; // ohne Netz geschriebene Nachricht: höchstens so lange nach dem Tippen noch melden

/** Soll diese Nachricht überhaupt eine Mitteilung auslösen? an = Zeitpunkt, zu dem sie beim Server ankam (ev.time).
    Ohne Netz geschrieben trägt eine Nachricht die Zeit des Tippens; zählte die, blieb der Push nach 10 min Funkloch aus (25.12.2026). */
export function meldenswert(msg, jetzt = Date.now(), an = 0) {
  if (!msg || typeof msg !== "object") return false;
  if (typeof msg.from !== "string" || !msg.from) return false;
  // Teile von Sprachnachrichten/Fotoalben haben kein „at“ und sind keine eigene Nachricht
  if (typeof msg.at !== "number") return false;
  if (msg.sys) return false; // Systemzeilen („Gruppe erstellt“ …)
  if (jetzt - msg.at > MAX_WARTE_MS) return false;
  if (jetzt - Math.max(msg.at, an > 0 ? an : 0) > MAX_ALTER_MS) return false;
  return true;
}

/** Empfänger: alle Mitglieder außer dem Absender, gedeckelt */
export function empfaenger(chat, from) {
  const m = Array.isArray(chat && chat.members) ? chat.members : [];
  if (!m.includes(from)) return []; // Absender muss Mitglied sein (Regeln prüfen das schon, hier noch einmal)
  return [...new Set(m)].filter((u) => typeof u === "string" && u && u !== from).slice(0, MAX_EMPF);
}

/** Persönlich ausgeschaltet? cfg = chcfg/{uid}/c/{cid}, pref = push/{uid}.
    Archivierte Chats bleiben immer still; eine @-Erwähnung kommt auch bei stummer Gruppe an (beides Ferdinand 25.12.2026). */
export function stumm(cfg, pref, erw = false) {
  if (pref && pref.off && pref.off.chat) return true;
  if (cfg && cfg.arc) return true;
  if (cfg && cfg.mute && !erw) return true;
  return false;
}

/** Wird diese Person in der Nachricht mit @ erwähnt? msgs/{mid}.mn = {uid: Name im Text}, nur in Gruppen.
    Der Name muss wirklich mit @ im Text stehen, sonst ließe sich „stumm“ mit unsichtbaren Erwähnungen umgehen. */
export function erwaehnt(chat, msg, uid) {
  if (!chat || !chat.grp || !msg || !msg.mn || typeof msg.mn !== "object" || Array.isArray(msg.mn)) return false;
  const n = Object.prototype.hasOwnProperty.call(msg.mn, uid) ? msg.mn[uid] : null;
  return typeof n === "string" && !!n.trim() && String(msg.t || "").includes("@" + n);
}

function kurz(s, n) { s = String(s || "").replace(/\s+/g, " ").trim(); return s.length > n ? s.slice(0, n - 1) + "…" : s; }

function dauer(s) { s = Math.max(0, Math.round(+s || 0)); return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0"); }
/** Art der Nachricht in Worten, wenn sie keinen Text hat (Gestaltung A, Ferdinand 08.12.2026) */
export function art(msg) {
  if (msg.eo) return "Foto · Einmalansicht";   // nie ein Bild im Push (25.12.2026)
  if (msg.vo) return "Sprachnachricht" + (+msg.vo.d > 0 ? " · " + dauer(msg.vo.d) : "");
  if (Array.isArray(msg.al)) return msg.al.length > 1 ? msg.al.length + " Fotos" : "Foto";
  if (msg.photo) return "Foto" + (msg.photo.n ? " · " + kurz(msg.photo.n, 60) : "");
  if (msg.poll) { const n = Array.isArray(msg.poll.o) ? msg.poll.o.length : 0; return "Abstimmung: " + kurz(msg.poll.q, 90) + (n ? " · " + n + " Optionen" : ""); }
  if (msg.day) return "Tag geteilt" + (msg.day.dt ? " · " + kurz(msg.day.dt, 30) : "");
  if (msg.place) return "Ort · " + kurz(msg.place.n || msg.place.name, 90);
  if (msg.trip) return "Reise" + (msg.trip.n ? " · " + kurz(msg.trip.n, 90) : "");
  if (msg.ct) return "Kontakt" + (msg.ct.n ? " · " + kurz(msg.ct.n, 60) : "");
  if (msg.doc) return "PDF" + (msg.doc.n ? " · " + kurz(msg.doc.n, 90) : "");
  if (msg.eta) return (msg.eta.st === "arr" ? "Angekommen · " : "Unterwegs · ") + kurz(msg.eta.n, 90);
  return "Neue Nachricht";
}

/** Inhalt der Mitteilung (Gestaltung A, wie iMessage): Einzelchat Titel = Absender, Gruppe Titel = „Max in Tokio 2027“;
    Text = Nachricht oder Art. Zusätzlich für das Zusammenfassen im Service Worker (Gestaltung B):
    wer (Absender), grp/gname (Gruppe), np (keine Vorschau).
    vorschau = false („nur Neue Nachricht von …“, Einstellung je Person push/{uid}.pv === "name"): kein Inhalt auf dem Sperrbildschirm */
export function inhalt(chat, msg, cid, vorschau = true, erw = false) {
  const names = (chat && chat.names) || {};
  const wer = kurz(names[msg.from] || "Jemand", 40);
  const grp = !!(chat && chat.grp);
  const gname = grp ? kurz(chat.name || (chat.trip ? "Reisechat" : "Gruppe"), 40) : "";
  let text = vorschau ? (kurz(msg.t, 140) || art(msg)) : "Neue Nachricht";
  if (!vorschau && !grp) text = "Neue Nachricht von " + wer;
  if (erw) text = vorschau ? "Hat dich erwähnt: " + text : "Hat dich erwähnt";
  const o = {
    title: grp ? kurz(wer + " in " + gname, 80) : wer,
    body: text,
    tag: "chat-" + cid,     // gleiche Unterhaltung: Service Worker fasst zusammen („4 neue“)
    cid,
    wer,
  };
  if (grp) { o.grp = 1; o.gname = gname; }
  if (!vorschau) o.np = 1;
  return o;
}

/** Abo aus Firestore → Format für web-push */
// Nur echte Push-Dienste der Browser (Apple, Google, Mozilla, Microsoft): Das Feld ep schreibt die App, der Server ruft es auf.
export const PUSH_DIENSTE = ["push.apple.com", "googleapis.com", "push.services.mozilla.com", "notify.windows.com"];
export function dienstOk(ep) {
  let u; try { u = new URL(ep); } catch (e) { return false; }
  return u.protocol === "https:" && !u.username && !u.password && (u.port === "" || u.port === "443") && PUSH_DIENSTE.some((d) => u.hostname === d || u.hostname.endsWith("." + d));
}
export const WARTE_DIENST_MS = 8000; // so lange höchstens auf einen Push-Dienst warten
export function abo(d) {
  if (!d || typeof d.ep !== "string" || !dienstOk(d.ep) || !d.k || !d.k.p256dh || !d.k.auth) return null;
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

/** Absender-Angabe (VAPID „sub“). Apple lehnt ungültige Adressen ab (403 BadJwtToken), z. B. „…@….invalid“ oder localhost.
    Standard: öffentliche Adresse der App (kein persönliches Datum). */
export const ABSENDER = "https://ferdinand-cloud.github.io/Reiseplanung/";
export function absender(mail) {
  const m = typeof mail === "string" ? mail.trim() : "";
  if (/\.invalid\b|localhost|\.local\b|example\./i.test(m)) return ABSENDER;
  if (/^mailto:[^@\s]+@[^@\s]+\.[a-z]{2,}$/i.test(m) || /^https:\/\/[^\s/]+\.[a-z]{2,}(\/\S*)?$/i.test(m)) return m;
  return ABSENDER;
}

/** Hat der Empfänger die Nachricht schon gelesen? chread/{uid} = {m:{chatId: Zeitpunkt}} (08c-lesen.js).
    Fehler 08.12.2026: nach Behebung der Aufrufrechte kamen ältere, längst gelesene Nachrichten als Push nach. */
export function schonGelesen(chread, cid, msg) {
  const t = chread && chread.m && chread.m[cid];
  return typeof t === "number" && msg && typeof msg.at === "number" && t >= msg.at;
}

/** Nachricht als „Declarative Web Push“ (Apple, iOS/iPadOS 18.4+, Safari 18.5+): Das iPhone zeigt die Mitteilung
    notfalls auch OHNE Service Worker an (kein „stiller Push“, der nach 3 Fällen das Abo löscht), und ein Tipp öffnet
    „navigate“ direkt (notificationclick ist auf iOS unzuverlässig, wenn die App nicht läuft).
    mutable: der Service Worker darf die Mitteilung ersetzen (Zusammenfassen „4 neue“). WebKit liest mutable je nach
    Version oben oder in notification → beides. Eigene Felder nur in notification.data (strenger Parser).
    Ältere iOS-Versionen und andere Browser bekommen dasselbe JSON im push-Ereignis (sw.js liest notification). */
export const MAX_NUTZLAST = 3000; // Apple: höchstens 3993 Byte Klartext
export function nachricht(o, basis = ABSENDER) {
  const data = { cid: o.cid, wer: o.wer };
  if (o.grp) { data.grp = 1; data.gname = o.gname; }
  if (o.np) data.np = 1;
  if (o.rx) data.rx = 1;
  const m = {
    web_push: 8030,
    mutable: true,
    notification: {
      title: o.title || "Yovamo",
      body: o.body || "Neue Nachricht",
      lang: "de",
      dir: "auto",
      navigate: basis + (o.cid ? "?chat=" + encodeURIComponent(o.cid) : ""),
      // tag nur zum Wiederfinden (iOS ersetzt damit nichts; getNotifications() liefert bei Declarative kein data mit)
      tag: (o.cid ? "chat-" + o.cid : "rp") + "-" + Date.now().toString(36),
      silent: false,
      mutable: true,
      data,
    },
  };
  let j = JSON.stringify(m);
  if (Buffer.byteLength(j) > MAX_NUTZLAST) { m.notification.body = String(m.notification.body).slice(0, 100); j = JSON.stringify(m); }
  return j;
}

/** Person nutzt die App gerade (push/{uid}.akt = Lebenszeichen alle 40 s, solange die App sichtbar ist; 0 beim Verlassen).
    Dann keinen Push schicken – die offene App zeigt ihren eigenen Hinweis. iOS verlangt zu jedem Push eine sichtbare
    Mitteilung, darum muss der Server entscheiden, nicht der Service Worker (Ferdinand 09.12.2026). */
export const AKTIV_MS = 60 * 1000;
export function aktiv(pref, jetzt = Date.now()) {
  const t = pref && pref.akt;
  return typeof t === "number" && t > 0 && jetzt - t < AKTIV_MS && t <= jetzt + 60000;
}

/** Reaktion auf eine Chat-Nachricht (Ferdinand 18.12.2026: „wer reagiert, löst beim Verfasser keinen Push aus“).
    msgs/{mid}.rx = {uid: Emoji}. Neu gesetzte oder geänderte Reaktion einer ANDEREN Person als der Verfasserin → {von, e};
    Entfernen, eigene Reaktionen, Systemzeilen und Teile ohne Absender → null. Empfänger ist immer nach.from (Server, nicht fälschbar). */
export function neueReaktion(vor, nach) {
  if (!nach || typeof nach !== "object" || typeof nach.from !== "string" || !nach.from || nach.sys) return null;
  const a = vor && vor.rx && typeof vor.rx === "object" ? vor.rx : {};
  const b = nach.rx && typeof nach.rx === "object" ? nach.rx : {};
  for (const u of Object.keys(b)) {
    const e = b[u];
    if (u === nach.from || typeof e !== "string" || !e || e.length > 16 || e === a[u]) continue;
    return { von: u, e };
  }
  return null;
}

/** Inhalt der Reaktions-Mitteilung (wie Hinweis in der App, 08c-chat-hinweis.js cbnText): Titel wie beim Chat,
    Text „Hat mit ❤️ auf „…“ reagiert“; ohne Vorschau nur „Hat auf deine Nachricht reagiert“. rx = 1: der Service Worker
    fasst sie nicht mit Nachrichten zusammen und zählt den Chat nicht als ungelesen. */
export function reaktionInhalt(chat, msg, r, cid, vorschau = true) {
  const o = inhalt(chat, { from: r.von }, cid, true);
  const a = msg && !msg.t ? art(msg) : "";
  const was = kurz(msg && msg.t, 60) || (a && a !== "Neue Nachricht" ? kurz(a, 60) : "deine Nachricht");
  o.body = vorschau ? "Hat mit " + r.e + " auf „" + was + "“ reagiert" : "Hat auf deine Nachricht reagiert";
  if (!vorschau) o.np = 1;
  o.rx = 1;
  return o;
}
