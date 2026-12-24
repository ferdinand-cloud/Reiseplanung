// Offizielle Empfehlungen der App (Konto @yovamo) für Entdecken anlegen oder entfernen (Ferdinand 24.12.2026).
// Aufruf: node yovamo.mjs anlegen | entfernen | pruefen   (pruefen = nur lesen)
// Schreibt NUR unter der festen uid "yovamo" (profiles, usernames/yovamo, subs, pub/yovamo_*, Storage pub/yovamo/); bestehende Konten werden nie angefasst.
// Ist der Benutzername „yovamo“ schon an jemand anderen vergeben, bricht das Skript vor dem ersten Schreiben ab.
// Das Konto hat keine Anmeldung (kein Firebase-Auth-Konto): niemand kann sich als Yovamo anmelden.
// Inhalte: daten.json (aus orte.mjs + Wikipedia/Commons, aufloesen.mjs). Orte mit Fehlern (Lage, Lizenz) werden ausgelassen.
import { initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import { getStorage } from "firebase-admin/storage";
import { readFileSync } from "node:fs";
import { createHash } from "node:crypto";
import sharp from "sharp";

export const UID = "yovamo", NAME = "Yovamo", MIN = 200;
const PROJ = process.env.PROJEKT || "reiseplan-849ef", BUCKET = process.env.BUCKET || PROJ + ".firebasestorage.app";
const MODUS = process.argv[2];
if (!["anlegen", "entfernen", "pruefen"].includes(MODUS)) { console.error("Aufruf: node yovamo.mjs anlegen|entfernen|pruefen"); process.exit(2); }
initializeApp({ projectId: PROJ, storageBucket: BUCKET });
const db = getFirestore(), bucket = getStorage().bucket(BUCKET);
const DATEN = JSON.parse(readFileSync(process.env.DATEN || new URL("./daten.json", import.meta.url)));
const UA = { "User-Agent": "YovamoEmpfehlungen/1.0 (https://github.com/ferdinand-cloud/Reiseplanung)" };
const warte = (ms) => new Promise((r) => setTimeout(r, ms));

// wie geohash() der Web-App (06-kommentare-entdecken.js)
const GH32 = "0123456789bcdefghjkmnpqrstuvwxyz";
export function geohash(la, lo, prec = 7) {
  let bit = 0, ch = 0, even = true, out = ""; const lat = [-90, 90], lon = [-180, 180];
  while (out.length < prec) {
    const r = even ? lon : lat, v = even ? lo : la, mid = (r[0] + r[1]) / 2;
    if (v >= mid) { ch = ch * 2 + 1; r[0] = mid; } else { ch = ch * 2; r[1] = mid; }
    even = !even; if (++bit === 5) { out += GH32[ch]; bit = 0; ch = 0; }
  }
  return out;
}
const sha16 = (b) => createHash("sha256").update(b).digest("hex").slice(0, 32);

// Reihenfolge im Feed: Städte abwechselnd (nicht 9× dieselbe Stadt hintereinander), Zeitpunkte über die letzten Wochen verteilt
export function reihenfolge(daten) {
  const ok = daten.filter((z) => !z.fehler?.length), je = {};
  for (const z of ok) (je[z.stadt] ||= []).push(z);
  const st = Object.keys(je), out = [];
  for (let i = 0; out.length < ok.length; i++) for (const s of st) if (je[s][i]) out.push(je[s][i]);
  return out;
}

async function bild(url) {
  if (url.startsWith("file://")) return readFileSync(new URL(url));
  for (let k = 0; k < 6; k++) {
    await warte(k ? 8000 * k : 700);
    const r = await fetch(url, { headers: UA });
    if (r.status === 429) continue; if (!r.ok) throw new Error(r.status + " " + url);
    return Buffer.from(await r.arrayBuffer());
  }
  throw new Error("429 dauerhaft " + url);
}

async function pruefen() {
  const [pr, un, pubs] = await Promise.all([db.doc(`profiles/${UID}`).get(), db.doc(`usernames/${UID}`).get(), db.collection("pub").where("by", "==", UID).get()]);
  console.log(`${UID}: Profil ${pr.exists ? "da" + (pr.data().off ? " (offiziell)" : " (NICHT offiziell)") : "fehlt"}, Name ${un.exists ? "→ " + un.data().uid : "frei"}, Beiträge ${pubs.size}`);
  return pubs.size;
}

async function frei() {
  const un = await db.doc(`usernames/${UID}`).get();
  if (un.exists && un.data().uid !== UID) throw new Error(`Benutzername ${UID} gehört schon ${un.data().uid} – Abbruch, nichts geschrieben.`);
  const pr = await db.doc(`profiles/${UID}`).get();
  if (pr.exists && pr.data().off !== true) throw new Error(`profiles/${UID} ist kein offizielles Konto – Abbruch, nichts geschrieben.`);
}

async function anlegen() {
  const liste = reihenfolge(DATEN);
  if (liste.length < MIN) throw new Error(`Nur ${liste.length} fehlerfreie Orte (mindestens ${MIN}) – Abbruch, nichts geschrieben.`);
  await frei();
  const jetzt = Date.now();
  const logo = readFileSync(process.env.LOGO || new URL("../../icons/icon-192.png", import.meta.url));
  const av = "data:image/jpeg;base64," + (await sharp(logo).resize(160, 160).flatten({ background: "#ffffff" }).jpeg({ quality: 85 }).toBuffer()).toString("base64");
  await db.doc(`usernames/${UID}`).set({ uid: UID });
  await db.doc(`profiles/${UID}`).set({ name: NAME, nameLower: UID, creator: true, off: true, photo: av, at: jetzt,
    bio: "Offizielle Empfehlungen von Yovamo aus den großen Städten der Welt. Fotos von Wikimedia Commons, Urheber am Foto.",
    pv: { msg: "f", inv: "f", rd: false, on: false } }, { merge: true });
  const subs = db.doc(`subs/${UID}`); if (!(await subs.get()).exists) await subs.set({ n: 0, f: 0 });
  let neu = 0;
  for (let i = 0; i < liste.length; i++) {
    const z = liste[i], ref = db.doc(`pub/${UID}_${z.key}`), alt = await ref.get();
    // schon angelegt: nur Texte/Zeitpunkt auffrischen, Foto bleibt (nicht erneut laden)
    let photos = alt.exists ? alt.data().photos : null;
    if (!photos?.length || alt.data().src !== z.datei) {
      const roh = await bild(z.url);
      const b = await sharp(roh).rotate().resize({ width: 1080, height: 1440, fit: "inside", withoutEnlargement: true }).jpeg({ quality: 82 }).toBuffer();
      const pfad = `pub/${UID}/${z.key}_${sha16(b)}`;
      await bucket.file(pfad).save(b, { contentType: "image/jpeg", resumable: false, metadata: { cacheControl: "public, max-age=31536000" } });
      if (photos?.length) for (const u of photos) await bucket.file(u.replace(/^st:/, "")).delete().catch(() => {});
      photos = ["st:" + pfad]; neu++;
    }
    await ref.set({ by: UID, name: NAME, n: z.n, c: z.c, la: z.la, lo: z.lo, gh: geohash(z.la, z.lo, 7), addr: z.stadt, rating: z.rating, hl: false,
      note: z.note, photos, cr: [`Foto: ${z.autor} · ${z.lizenz}`], src: z.datei, trip: z.stadt, off: 1,
      at: jetzt - (i + 1) * 3 * 3600 * 1000 });   // alle 3 Stunden einer, neuester zuerst
    if (i % 25 === 0) console.log(`  ${i + 1}/${liste.length} ${z.key}`);
  }
  // Beiträge, die nicht mehr in daten.json stehen (oder jetzt Fehler haben), entfernen
  const soll = new Set(liste.map((z) => `${UID}_${z.key}`));
  for (const d of (await db.collection("pub").where("by", "==", UID).get()).docs) if (!soll.has(d.id)) {
    for (const u of d.data().photos || []) await bucket.file(String(u).replace(/^st:/, "")).delete().catch(() => {});
    await d.ref.delete(); console.log("  entfernt", d.id);
  }
  console.log(`${UID} angelegt: ${liste.length} Beiträge, ${neu} Fotos neu geladen`);
}

async function entfernen() {
  const pr = await db.doc(`profiles/${UID}`).get();
  if (pr.exists && pr.data().off !== true) throw new Error(`profiles/${UID} ist kein offizielles Konto – Abbruch.`);
  const pubs = await db.collection("pub").where("by", "==", UID).get();
  for (const d of pubs.docs) await d.ref.delete();
  for (const d of (await db.collection(`subs/${UID}/by`).get()).docs) await d.ref.delete();
  await db.doc(`subs/${UID}`).delete();
  const un = await db.doc(`usernames/${UID}`).get(); if (un.exists && un.data().uid === UID) await un.ref.delete();
  if (pr.exists) await pr.ref.delete();
  await bucket.deleteFiles({ prefix: `pub/${UID}/` });
  console.log(`${UID} entfernt (${pubs.size} Beiträge)`);
}

await ({ anlegen, entfernen, pruefen }[MODUS])();
await pruefen();
