// Prüf-Konto für Apples App-Prüfung (Ferdinand 21.12.2026, Thread „App-Store-Start vorbereiten“, Guideline 2.1).
// Aufruf: node pruefkonto.mjs anlegen | entfernen | pruefen   (pruefen = nur lesen)
// Legt EIN echtes Anmelde-Konto an (feste uid PRUEF_UID, E-Mail PRUEF_EMAIL, bestätigt), dazu:
//   – laufende Beispielreise Lissabon (gestern bis in drei Tagen, Orte, Tagesplan, Unterkunft, Abrechnung mit Gast),
//   – Freundschaft mit dem Beispielkonto jonas.beispiel (demo_jonas, muss vorher per demo-anlegen da sein),
//   – einen Chat mit jonas.beispiel.
// Das Passwort wird zufällig erzeugt und NUR in srv/pruefkonto gespeichert (keine App hat Zugriff, Ferdinand liest es in der
// Firebase-Konsole › Firestore › srv › pruefkonto). Es erscheint nie im Protokoll der Action (Repo ist öffentlich).
// Prüfer dürfen „Konto löschen“ ausprobieren: danach einfach erneut „anlegen“ (legt alles neu an, neues Passwort nur mit NEUES_PASSWORT=1).
// Schreibt nur unter der festen uid, ihrem Benutzernamen, der festen Reise-ID und dem festen Chat; fremde Konten werden nie angefasst.
import { initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import { getAuth } from "firebase-admin/auth";
import { randomBytes } from "node:crypto";

const PROJ = process.env.PROJEKT || "reiseplan-849ef";
const UID = process.env.PRUEF_UID || "pruefkonto_apple";
const EMAIL = (process.env.PRUEF_EMAIL || "app-review@yovamo.com").toLowerCase();
const NAME = "yovamo.review", FREUND = "demo_jonas", FREUND_NAME = "jonas.beispiel";
const TRIP = "t_pruef_lissabon", CHAT = [UID, FREUND].sort().join("_");
const MODUS = process.argv[2];
if (!["anlegen", "entfernen", "pruefen"].includes(MODUS)) { console.error("Aufruf: node pruefkonto.mjs anlegen|entfernen|pruefen"); process.exit(2); }
initializeApp({ projectId: PROJ });
const db = getFirestore(), auth = getAuth();

const tag = (d) => { const t = new Date(Date.now() + d * 864e5); return t.toISOString().slice(0, 10); };

// Beispielreise im Format der Web-App (newTripObj, docs/DATENMODELL.md), Tage relativ zu heute: läuft gerade
function reise(jetzt = Date.now()) {
  const d = (n) => new Date(jetzt + n * 864e5).toISOString().slice(0, 10);
  const P = [
    ["p1", "Miradouro da Senhora do Monte", "aussicht", 38.7192, -9.1328, "Largo Monte"],
    ["p2", "Castelo de São Jorge", "sight", 38.7139, -9.1335, "R. de Santa Cruz do Castelo"],
    ["p3", "Time Out Market", "essen", 38.7069, -9.1459, "Av. 24 de Julho 49"],
    ["p4", "Pastéis de Belém", "cafe", 38.6975, -9.2032, "R. de Belém 84"],
    ["p5", "Mosteiro dos Jerónimos", "kultur", 38.6979, -9.2068, "Praça do Império"],
    ["p6", "LX Factory", "shop", 38.7036, -9.1786, "R. Rodrigues de Faria 103"],
    ["p7", "Jardim da Estrela", "park", 38.7134, -9.1597, "Praça da Estrela"],
    ["p8", "Park Bar", "bar", 38.7110, -9.1470, "Calçada do Combro 58"],
  ];
  const places = {};
  for (const [id, n, c, la, lo, addr] of P) places[id] = { id, n, c, la, lo, addr, list: "l_main", note: "" };
  return {
    id: TRIP, name: "Lissabon", start: d(-1), end: d(3), arr: "", dep: "",
    hotels: [{ id: "h1", n: "Casa do Bairro", la: 38.7112, lo: -9.1440, from: d(-1), to: d(3) }],
    orte: [{ id: "o1", n: "Lissabon", la: 38.7223, lo: -9.1393, from: d(-1), to: d(3) }],
    journal: { [d(-1)]: { text: "Angekommen, erster Abend in der Alfama." } }, places,
    lists: [{ id: "l_main", name: "Gemerkt" }],
    order: { [d(-1)]: ["p1", "p2"], [d(0)]: ["p4", "p5", "p6"], [d(1)]: ["p7", "p3", "p8"] },
    done: { p1: 1, p2: 1 }, times: { p4: "09:30", p3: "19:00" }, notes: { p4: "Früh da sein, sonst lange Schlange." },
    rating: { p1: 2, p2: 6 }, rateU: { [UID]: { p1: 2, p2: 6 } }, cover: { mo: "lissabon" }, updatedAt: jetzt,
  };
}

async function pruefen() {
  let u = null; try { u = await auth.getUser(UID); } catch {}
  const [pr, un, tr, ch, f1, f2, srv, fr] = await Promise.all([db.doc(`profiles/${UID}`).get(), db.doc(`usernames/${NAME}`).get(),
    db.doc(`trips/${TRIP}`).get(), db.doc(`chats/${CHAT}`).get(), db.doc(`follows/${UID}_${FREUND}`).get(), db.doc(`follows/${FREUND}_${UID}`).get(),
    db.doc("srv/pruefkonto").get(), db.doc(`profiles/${FREUND}`).get()]);
  console.log(`Anmeldung ${u ? "da (" + (u.emailVerified ? "bestätigt" : "unbestätigt") + ")" : "fehlt"}, Profil ${pr.exists ? "da" : "fehlt"}, Name ${un.exists ? "→ " + (un.data().uid === UID ? "Prüf-Konto" : "jemand anderem") : "frei"}, Reise ${tr.exists && !tr.data().deleted ? "da" : "fehlt"}, Chat ${ch.exists ? "da" : "fehlt"}, Freundschaft ${f1.exists && f2.exists ? "da" : "fehlt"}, Passwort in srv/pruefkonto ${srv.exists ? "da" : "fehlt"}, Freund ${FREUND_NAME} ${fr.exists ? "da" : "fehlt (erst demo-anlegen)"}`);
}

async function vorab() {
  const un = await db.doc(`usernames/${NAME}`).get();
  if (un.exists && un.data().uid !== UID) throw new Error(`Benutzername ${NAME} gehört schon jemand anderem – Abbruch, nichts geschrieben.`);
  try { const e = await auth.getUserByEmail(EMAIL); if (e.uid !== UID) throw new Error(`E-Mail gehört schon einem anderen Konto – Abbruch, nichts geschrieben.`); }
  catch (e) { if (!/auth\/user-not-found/.test(String(e.code || e.message))) throw e; }
  const tr = await db.doc(`trips/${TRIP}`).get();
  if (tr.exists && tr.data().owner !== UID) throw new Error(`Reise ${TRIP} gehört nicht dem Prüf-Konto – Abbruch, nichts geschrieben.`);
  const fr = await db.doc(`profiles/${FREUND}`).get();
  if (!fr.exists || fr.data().demo !== true) throw new Error(`${FREUND_NAME} fehlt – erst Aufgabe demo-anlegen ausführen. Nichts geschrieben.`);
}

async function anlegen() {
  await vorab();
  const srvRef = db.doc("srv/pruefkonto"), alt = await srvRef.get();
  const neu = !alt.exists || process.env.NEUES_PASSWORT === "1";
  const pw = neu ? randomBytes(12).toString("base64url") : alt.data().pw;
  let da = true; try { await auth.getUser(UID); } catch { da = false; }
  if (da) await auth.updateUser(UID, { email: EMAIL, emailVerified: true, password: pw, displayName: NAME, disabled: false });
  else await auth.createUser({ uid: UID, email: EMAIL, emailVerified: true, password: pw, displayName: NAME });
  if (neu) await srvRef.set({ email: EMAIL, pw, uid: UID, at: Date.now(), hinweis: "Prüf-Konto für Apple (App Review). In App Store Connect › App-Prüfung › Anmeldeinformationen eintragen. Nie ins Repo." });
  const jetzt = Date.now();
  await db.doc(`usernames/${NAME}`).set({ uid: UID });
  await db.doc(`profiles/${UID}`).set({ name: NAME, nameLower: NAME, tos: 1, tosAt: jetzt, at: jetzt, pruef: true,
    bio: "Prüf-Konto für die App-Prüfung (App Review).", pv: { msg: "f", inv: "f", rd: true, on: true } }, { merge: true });
  // Freundschaft in beide Richtungen (docs/DATENMODELL.md: Freunde = gegenseitig, st 'ok')
  await db.doc(`follows/${UID}_${FREUND}`).set({ from: UID, to: FREUND, at: jetzt, st: "ok" });
  await db.doc(`follows/${FREUND}_${UID}`).set({ from: FREUND, to: UID, at: jetzt, st: "ok" });
  // Reise: Dokument + priv/data mit gleichem updatedAt (wie die Web-App, dann rechnet der Server nichts nach)
  const t = reise(jetzt), json = JSON.stringify(t);
  await db.doc(`trips/${TRIP}`).set({ json, name: t.name, updatedAt: jetzt, deleted: false, owner: UID, members: [UID], viewers: [], admins: [],
    invites: [], viewInvites: [], memberEmails: { [UID]: EMAIL } });
  await db.doc(`trips/${TRIP}/priv/data`).set({ json, updatedAt: jetzt });
  // Abrechnung: eine Ausgabe mit einem Gast ohne Konto
  await db.doc(`trips/${TRIP}/kosten/_cfg`).set({ kw: "EUR", g: { g_mia: { n: "Mia" } } });
  await db.doc(`trips/${TRIP}/kosten/k1`).set({ art: "a", t: "Abendessen Time Out Market", b: 4800, w: "EUR", p: UID, s: { [UID]: 2400, g_mia: 2400 },
    m: "g", d: jetzt - 864e5, tag: 1, pid: "p3", cat: "essen", cr: UID, at: jetzt - 864e5 });
  // Chat mit dem Beispielkonto
  const msgs = [[FREUND, "Hi! Schon in Lissabon angekommen?", 26], [UID, "Ja, seit gestern – Castelo war super.", 25],
    [FREUND, "Dann unbedingt noch zum Miradouro da Senhora do Monte, am besten abends.", 24]];
  const cref = db.doc(`chats/${CHAT}`), b = db.batch();
  const last = msgs[msgs.length - 1], lastAt = jetzt - last[2] * 36e5;
  b.set(cref, { members: [UID, FREUND].sort(), names: { [UID]: NAME, [FREUND]: FREUND_NAME }, at: lastAt,
    last: { t: last[1].slice(0, 140), from: last[0], at: lastAt, place: "", ph: false } });
  msgs.forEach(([from, t, h], i) => b.set(cref.collection("msgs").doc("m" + (i + 1)), { from, t, at: jetzt - h * 36e5 }));
  await b.commit();
  console.log(`Prüf-Konto ${NAME} angelegt (${da ? "aktualisiert" : "neu"}). Reise Lissabon ${t.start}–${t.end}, Freund ${FREUND_NAME}, Chat mit 3 Nachrichten.`);
  console.log(neu ? "Neues Passwort in Firestore srv/pruefkonto (Konsole)." : "Passwort unverändert (srv/pruefkonto).");
}

async function entfernen() {
  const un = await db.doc(`usernames/${NAME}`).get();
  if (un.exists && un.data().uid === UID) await un.ref.delete();
  for (const p of [`follows/${UID}_${FREUND}`, `follows/${FREUND}_${UID}`, `profiles/${UID}`, `trips/${TRIP}/priv/data`, `trips/${TRIP}/kosten/k1`, `trips/${TRIP}/kosten/_cfg`, "srv/pruefkonto"]) await db.doc(p).delete();
  const tr = await db.doc(`trips/${TRIP}`).get(); if (tr.exists && tr.data().owner === UID) await tr.ref.delete();
  const cref = db.doc(`chats/${CHAT}`), ms = await cref.collection("msgs").get();
  for (const m of ms.docs) await m.ref.delete();
  await cref.delete();
  try { await auth.deleteUser(UID); } catch (e) { if (!/user-not-found/.test(String(e.code || e.message))) throw e; }
  console.log("Prüf-Konto entfernt.");
}

if (MODUS === "pruefen") await pruefen();
else if (MODUS === "anlegen") await anlegen();
else await entfernen();
