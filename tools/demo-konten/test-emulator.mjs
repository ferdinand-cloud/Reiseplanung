// Test gegen den Emulator: anlegen → prüfen → entfernen, fremdes Konto bleibt unberührt, belegter Name bricht ab.
// Aufruf (aus regeln/): npx firebase emulators:exec --project demo-rp --only firestore,storage "node ../tools/demo-konten/test-emulator.mjs"
import { execFileSync } from "node:child_process";
import { initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import { getStorage } from "firebase-admin/storage";
import { mkdirSync, writeFileSync, copyFileSync } from "node:fs";
import sharp from "sharp";
import { PERSONEN } from "./inhalte.mjs";
// Testbilder: je Ort zwei einfarbige JPEGs + quellen.json
const dir = "/tmp/demo-konten-test"; mkdirSync(dir, { recursive: true }); const q = {};
const bild = await sharp({ create: { width: 1200, height: 1600, channels: 3, background: "#5a8cc8" } }).jpeg().toBuffer();
for (const p of PERSONEN) for (const o of p.orte) for (const n of [1, 2]) { const f = `${o.k}-${n}.jpg`; writeFileSync(`${dir}/${f}`, bild); q[f] = { autor: "Test", lizenz: "CC0" }; }
writeFileSync(`${dir}/quellen.json`, JSON.stringify(q));
const env = { ...process.env, PROJEKT: "demo-rp", BUCKET: "demo-rp.appspot.com", FOTOS: dir };
initializeApp({ projectId: "demo-rp", storageBucket: env.BUCKET });
const db = getFirestore(), bucket = getStorage().bucket(env.BUCKET);
const lauf = (m) => execFileSync("node", [new URL("./demo.mjs", import.meta.url).pathname, m], { env, encoding: "utf8" });
const ok = (b, t) => { if (!b) { console.error("FEHLER: " + t); process.exit(1); } console.log("ok " + t); };
await db.doc("profiles/echt").set({ name: "echt", nameLower: "echt" });
await db.doc("pub/echt_x").set({ by: "echt", n: "Echter Ort" });
lauf("anlegen");
const pubs = await db.collection("pub").where("demo", "==", 1).get();
const N = PERSONEN.reduce((a, p) => a + p.orte.length, 0);
ok(pubs.size === N, N + " Demo-Beiträge angelegt (" + pubs.size + ")");
const p0 = pubs.docs.find((d) => d.id === "demo_hannah_joes").data();
ok(p0.photos.length >= 1 && p0.photos.every((u) => u.startsWith("st:pub/demo_hannah/joes_")) && p0.cr.length === p0.photos.length && p0.gh.length === 7, "Fotos in Storage, Urheber je Foto, Geohash");
const [f] = await bucket.getFiles({ prefix: "pub/demo_hannah/" }); ok(f.length >= 5, "Storage-Dateien da");
ok((await db.doc("profiles/demo_mira").get()).data().demo === true && (await db.doc("usernames/mira.beispiel").get()).data().uid === "demo_mira", "Profil + Benutzername");
ok((await db.doc("hls/demo_tom/items/demo_a").get()).data().ph.length >= 1, "Highlight");
lauf("anlegen"); ok((await db.collection("pub").where("demo", "==", 1).get()).size === N, "zweimal anlegen = nichts doppelt");
lauf("beitraege-entfernen");
ok((await db.collection("pub").where("demo", "==", 1).get()).size === 0 && (await db.doc("profiles/demo_jonas").get()).exists && (await db.doc("hls/demo_tom/items/demo_a").get()).exists, "nur Beiträge entfernt, Konten bleiben");
const [fb] = await bucket.getFiles({ prefix: "pub/demo_" }); ok(fb.length === 0, "Beitragsfotos weg");
lauf("entfernen");
ok((await db.collection("pub").where("demo", "==", 1).get()).size === 0 && !(await db.doc("profiles/demo_jonas").get()).exists && !(await db.doc("usernames/jonas.beispiel").get()).exists, "entfernt");
const [f2] = await bucket.getFiles({ prefix: "pub/demo_" }); ok(f2.length === 0, "Storage leer");
ok((await db.doc("profiles/echt").get()).exists && (await db.doc("pub/echt_x").get()).exists, "echtes Konto unberührt");
await db.doc("usernames/tom.beispiel").set({ uid: "echt" });
let abbruch = false; try { lauf("anlegen"); } catch (e) { abbruch = /gehört schon/.test(String(e.stderr)); }
ok(abbruch && (await db.collection("pub").where("demo", "==", 1).get()).size === 0, "belegter Benutzername → Abbruch ohne Schreiben");

// echte Fotos: jeder Ort hat mindestens ein Foto mit Urheber und freier Lizenz
const echt = JSON.parse((await import("node:fs")).readFileSync(new URL("./fotos/quellen.json", import.meta.url)));
for (const p of PERSONEN) for (const o of p.orte) ok(Object.keys(echt).some((f) => f.startsWith(o.k + "-") && echt[f].autor && /^(CC|Public|PD)/.test(echt[f].lizenz)), "Foto mit Nachweis für " + o.k);
console.log("ALLES OK");
