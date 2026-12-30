// Demo-Konten für Entdecken anlegen oder entfernen (Ferdinand 20.12.2026, Vorschlag „Demo-Konten für Entdecken“).
// Aufruf: node demo.mjs anlegen | entfernen | beitraege-entfernen | pruefen   (pruefen = nur lesen, zeigt, was da ist)
// beitraege-entfernen (24.12.2026): nur die Entdecken-Beiträge (pub + Fotos) weg, Konten/Highlights bleiben (jonas.beispiel ist Freund des Apple-Prüfkontos)
// Schreibt NUR unter den festen Demo-uids (demo_*) und deren Benutzernamen; bestehende Konten werden nie angefasst.
// Ist ein Benutzername schon an jemand anderen vergeben, bricht das Skript vor dem ersten Schreiben ab.
// Konten haben keine Anmeldung (kein Firebase-Auth-Konto): niemand kann sich als Demo-Person anmelden.
import { initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import { getStorage } from "firebase-admin/storage";
import { readFileSync } from "node:fs";
import { createHash } from "node:crypto";
import sharp from "sharp";
import { PERSONEN } from "./inhalte.mjs";

const PROJ = process.env.PROJEKT || "reiseplan-849ef", BUCKET = process.env.BUCKET || PROJ + ".firebasestorage.app";
const MODUS = process.argv[2];
if (!["anlegen", "entfernen", "beitraege-entfernen", "pruefen"].includes(MODUS)) { console.error("Aufruf: node demo.mjs anlegen|entfernen|beitraege-entfernen|pruefen"); process.exit(2); }
initializeApp({ projectId: PROJ, storageBucket: BUCKET });
const db = getFirestore(), bucket = getStorage().bucket(BUCKET);
// FOTOS = anderer Bilderordner (nur der Emulator-Test)
const FOTOS = process.env.FOTOS ? new URL("file://" + process.env.FOTOS.replace(/\/?$/, "/")) : new URL("./fotos/", import.meta.url);
const QUELLEN = JSON.parse(readFileSync(new URL("quellen.json", FOTOS)));
const fotosVon = (uid, k) => Object.keys(QUELLEN).filter((f) => f.startsWith(k + "-")).sort();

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
const credit = (f) => { const q = QUELLEN[f]; return q ? `Foto: ${q.autor} · ${q.lizenz}` : ""; };

async function pruefen() {
  for (const p of PERSONEN) {
    const [pr, un, pubs, hls] = await Promise.all([db.doc(`profiles/${p.uid}`).get(), db.doc(`usernames/${p.name}`).get(),
      db.collection("pub").where("by", "==", p.uid).get(), db.collection(`hls/${p.uid}/items`).get()]);
    console.log(`${p.uid}: Profil ${pr.exists ? "da" : "fehlt"}, Name ${un.exists ? "→ " + un.data().uid : "frei"}, pub ${pubs.size}, Highlights ${hls.size}`);
  }
}

async function namenFrei() {
  for (const p of PERSONEN) {
    const un = await db.doc(`usernames/${p.name}`).get();
    if (un.exists && un.data().uid !== p.uid) throw new Error(`Benutzername ${p.name} gehört schon ${un.data().uid} – Abbruch, nichts geschrieben.`);
    const pr = await db.doc(`profiles/${p.uid}`).get();
    if (pr.exists && pr.data().demo !== true) throw new Error(`profiles/${p.uid} ist kein Demo-Profil – Abbruch, nichts geschrieben.`);
  }
}

async function anlegen() {
  await namenFrei();
  const jetzt = Date.now();
  for (const p of PERSONEN) {
    await db.doc(`usernames/${p.name}`).set({ uid: p.uid });
    await db.doc(`profiles/${p.uid}`).set({ name: p.name, nameLower: p.name.toLowerCase(), creator: true, demo: true, at: jetzt, bio: "Beispielkonto mit Demo-Inhalten, damit Entdecken nicht leer ist. Keine echte Person.",
      pv: { msg: "f", inv: "f", rd: false, on: false } });
    const subs = db.doc(`subs/${p.uid}`); if (!(await subs.get()).exists) await subs.set({ n: 0, f: 0 });
    const hl = [];
    for (const o of p.orte) {
      const urls = [], cr = [];
      for (const f of fotosVon(p.uid, o.k)) {
        const roh = readFileSync(new URL(f, FOTOS));
        const b = await sharp(roh).rotate().resize({ width: 1080, height: 1440, fit: "inside", withoutEnlargement: true }).jpeg({ quality: 82 }).toBuffer();
        const pfad = `pub/${p.uid}/${o.k}_${sha16(b)}`;
        await bucket.file(pfad).save(b, { contentType: "image/jpeg", resumable: false, metadata: { cacheControl: "public, max-age=31536000" } });
        urls.push("st:" + pfad); cr.push(credit(f));
        if (hl.length < 6 && urls.length === 1) {
          const t = await sharp(roh).rotate().resize({ width: 360, height: 640, fit: "cover" }).jpeg({ quality: 70 }).toBuffer();
          hl.push({ u: "data:image/jpeg;base64," + t.toString("base64"), n: o.n, c: o.c, tr: p.reise, cov: !!o.hl });
        }
      }
      await db.doc(`pub/${p.uid}_${o.k}`).set({ by: p.uid, name: p.name, n: o.n, c: o.c, la: o.la, lo: o.lo, gh: geohash(o.la, o.lo, 7),
        addr: o.addr, rating: o.rating, hl: !!o.hl, note: o.note, photos: urls.slice(0, 4), cr: cr.slice(0, 4), trip: p.reise, demo: 1, at: o.at });
      console.log(`  ${p.uid}_${o.k}: ${urls.length} Fotos`);
    }
    if (hl.length) await db.doc(`hls/${p.uid}/items/demo_a`).set({ by: p.uid, lv: "a", n: p.hl, ph: hl, at: jetzt, upd: jetzt, name: p.name });
    console.log(`${p.uid} angelegt (${p.orte.length} Orte, Highlight ${hl.length} Bilder)`);
  }
}

async function entfernen() {
  for (const p of PERSONEN) {
    const pr = await db.doc(`profiles/${p.uid}`).get();
    if (pr.exists && pr.data().demo !== true) throw new Error(`profiles/${p.uid} ist kein Demo-Profil – Abbruch.`);
    const pubs = await db.collection("pub").where("by", "==", p.uid).get();
    for (const d of pubs.docs) await d.ref.delete();
    for (const d of (await db.collection(`hls/${p.uid}/items`).get()).docs) await d.ref.delete();
    for (const d of (await db.collection(`subs/${p.uid}/by`).get()).docs) await d.ref.delete();
    await db.doc(`subs/${p.uid}`).delete();
    const un = await db.doc(`usernames/${p.name}`).get(); if (un.exists && un.data().uid === p.uid) await un.ref.delete();
    await db.doc(`profiles/${p.uid}`).delete();
    await bucket.deleteFiles({ prefix: `pub/${p.uid}/` });
    console.log(`${p.uid} entfernt (${pubs.size} Beiträge)`);
  }
}

async function beitraegeEntfernen() {
  for (const p of PERSONEN) {
    const pr = await db.doc(`profiles/${p.uid}`).get();
    if (pr.exists && pr.data().demo !== true) throw new Error(`profiles/${p.uid} ist kein Demo-Profil – Abbruch.`);
    const pubs = await db.collection("pub").where("by", "==", p.uid).get();
    for (const d of pubs.docs) await d.ref.delete();
    await bucket.deleteFiles({ prefix: `pub/${p.uid}/` });
    console.log(`${p.uid}: ${pubs.size} Beiträge entfernt, Konto bleibt`);
  }
}

await ({ anlegen, entfernen, "beitraege-entfernen": beitraegeEntfernen, pruefen }[MODUS])();
await pruefen();
