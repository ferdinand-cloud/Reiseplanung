// Probelauf von bilder.mjs im Emulator (nie gegen die echte Datenbank):
//   cd regeln && npx firebase emulators:exec --project demo-rp --only firestore,storage "node ../tools/fotos-umzug/test-bilder.mjs"
// Legt Beispieldaten im alten Format an, führt zaehlen → kopieren → kopieren (Fortsetzen) → aufraeumen → zurueckholen aus und prüft das Ergebnis.
import { initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import { getStorage } from "firebase-admin/storage";
import { spawnSync } from "node:child_process";

if(!process.env.FIRESTORE_EMULATOR_HOST || !process.env.FIREBASE_STORAGE_EMULATOR_HOST){ console.error("Nur im Emulator starten."); process.exit(2); }
const PROJ = "demo-rp", BUCKET = "demo-rp.appspot.com";
initializeApp({ projectId: PROJ, storageBucket: BUCKET });
const db = getFirestore(), bucket = getStorage().bucket(BUCKET);
const JPG = (n) => "data:image/jpeg;base64," + Buffer.concat([Buffer.from([0xFF, 0xD8, 0xFF, 0xE0]), Buffer.alloc(50 + n, n), Buffer.from([0xFF, 0xD9])]).toString("base64");
const TON = "data:audio/mp4;base64," + Buffer.alloc(1500, 7).toString("base64");
let bad = 0; const ok = (c, m) => { console.log((c ? "✓ " : "✗ ") + m); if(!c) bad++; };
const lauf = (modus) => { const r = spawnSync(process.execPath, [new URL("./bilder.mjs", import.meta.url).pathname, modus], { encoding: "utf8", env: Object.assign({}, process.env, { PROJEKT: PROJ, BUCKET }) });
  console.log((r.stdout || "") + (r.stderr || "")); return r; };
const da = async (p) => (await bucket.file(p).exists())[0];

// Beispieldaten im alten Format
const c = db.collection("chats").doc("aa_bb"), ms = c.collection("msgs");
await c.set({ members: ["aa", "bb"] });
await ms.doc("i1").set({ from: "aa", img: JPG(1) });
await ms.doc("m1").set({ from: "aa", at: 1, t: "", al: [{ id: "i1", th: JPG(0), w: 1, h: 1 }] });
const halb = TON.length >> 1;
await ms.doc("v1").set({ from: "bb", aud: TON.slice(0, halb), i: 0, n: 2, mt: "audio/mp4" });
await ms.doc("v1_1").set({ from: "bb", aud: TON.slice(halb), i: 1, n: 2, mt: "audio/mp4" });
await ms.doc("m2").set({ from: "bb", at: 2, t: "", vo: { id: "v1", n: 2, d: 1, mt: "audio/mp4", wv: "1" } });
const st = db.collection("stories").doc("aa").collection("items").doc("s1");
await st.set({ by: "aa", lv: "g", to: ["bb", "cc"], tg: ["dd"], exp: new Date(Date.now() + 3600000), th: "" });
await st.collection("img").doc("0").set({ d: JPG(2) });
await db.collection("profiles").doc("aa").set({ name: "aa", photo: JPG(3) });
await db.collection("recs").doc("aa").collection("items").doc("t1_p1").set({ by: "aa", photos: [JPG(4), JPG(5)] });
await db.collection("pub").doc("aa_t1_p1").set({ by: "aa", photos: [JPG(4)] });

let r = lauf("zaehlen");
ok(r.status === 0 && /Chat-Fotos: noch umzuziehen 1/.test(r.stdout) && /Sprachnachrichten: noch umzuziehen 1/.test(r.stdout) && /Stories: noch umzuziehen 1/.test(r.stdout)
  && /Profilbilder: noch umzuziehen 1/.test(r.stdout) && /Empfehlungen \(recs\/pub\): noch umzuziehen 3/.test(r.stdout), "zählen findet alles");
ok(!(await da("chats/aa_bb/img/i1")), "zählen legt keine Datei an");

r = lauf("kopieren");
ok(r.status === 0, "kopieren ohne Fehler");
ok(await da("chats/aa_bb/img/i1") && (await ms.doc("m1").get()).data().al[0].st === 1 && !!(await ms.doc("i1").get()).data().img, "Chat-Foto kopiert, st gesetzt, Base64 bleibt");
const [mdI] = await bucket.file("chats/aa_bb/img/i1").getMetadata(); ok(mdI.metadata.by === "aa" && mdI.contentType === "image/jpeg", "Chat-Foto: by und Typ");
const [mdV] = await bucket.file("chats/aa_bb/vo/v1").getMetadata(); ok(mdV.metadata.by === "bb" && mdV.contentType === "audio/mp4" && +mdV.size === 1500, "Sprache als eine Datei, by, Typ, Größe");
ok((await ms.doc("m2").get()).data().vo.st === 1 && (await ms.doc("v1_1").get()).exists, "Sprache: vo.st, Teile bleiben");
const [mdS] = await bucket.file("stories/aa/s1").getMetadata(); ok(mdS.metadata.lv === "g" && mdS.metadata.to === "bb,cc" && mdS.metadata.tg === "dd" && +mdS.metadata.exp > Date.now() && mdS.metadata.by === "aa", "Story: Sichtbarkeit in den Metadaten");
ok((await st.get()).data().st === 1 && (await st.collection("img").doc("0").get()).exists, "Story: st, img/0 bleibt");
const pr = (await db.collection("profiles").doc("aa").get()).data(); ok(/^st:profiles\/aa\/av_[0-9a-f]{32}$/.test(pr.photoSt) && !!pr.photo && await da(pr.photoSt.slice(3)), "Profilbild: photoSt, photo bleibt");
ok((await db.collection("recs").doc("aa").collection("items").doc("t1_p1").get()).data().photos.every(u => u.startsWith("data:")), "Empfehlung: Feld unverändert beim Kopieren");

r = lauf("kopieren");
ok(r.status === 0 && /Chat-Fotos: kopiert 0/.test(r.stdout), "zweiter Lauf setzt fort, kopiert nichts doppelt");

r = lauf("aufraeumen");
ok(r.status === 0, "aufräumen ohne Fehler");
ok(!(await ms.doc("i1").get()).exists && !(await ms.doc("v1").get()).exists && !(await ms.doc("v1_1").get()).exists, "Chat: Bild-/Ton-Dokumente entfernt");
ok(!(await st.collection("img").doc("0").get()).exists, "Story: img/0 entfernt");
ok(!(await db.collection("profiles").doc("aa").get()).data().photo, "Profilbild: photo entfernt");
const rc = (await db.collection("recs").doc("aa").collection("items").doc("t1_p1").get()).data().photos, pb = (await db.collection("pub").doc("aa_t1_p1").get()).data().photos;
ok(rc.length === 2 && rc.every(u => /^st:recs\/aa\/t1_p1_[0-9a-f]{32}$/.test(u)) && /^st:pub\/aa\/t1_p1_[0-9a-f]{32}$/.test(pb[0]), "Empfehlungen: photos zeigen auf Dateien");

r = lauf("zurueckholen");
ok(r.status === 0, "zurückholen ohne Fehler");
ok((await ms.doc("i1").get()).data().img === JPG(1), "Chat-Foto zurück");
ok((await ms.doc("v1").get()).data().aud + (await ms.doc("v1_1").get()).data().aud === TON, "Sprache zurück (gleiche Teile)");
ok((await st.collection("img").doc("0").get()).data().d === JPG(2), "Story zurück");
ok((await db.collection("profiles").doc("aa").get()).data().photo === JPG(3), "Profilbild zurück");
ok((await db.collection("recs").doc("aa").collection("items").doc("t1_p1").get()).data().photos[1] === JPG(5), "Empfehlung zurück");
console.log(bad ? bad + " FEHLER" : "Probelauf: alles bestanden");
process.exit(bad ? 1 : 0);
