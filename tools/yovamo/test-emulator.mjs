// Test gegen den Emulator: anlegen → prüfen → erneut anlegen → entfernen, fremdes Konto bleibt unberührt, belegter Name bricht ab.
// Aufruf (aus regeln/): npx firebase emulators:exec --project demo-rp --only firestore,storage "node ../tools/yovamo/test-emulator.mjs"
import { execFileSync } from "node:child_process";
import { initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import { getStorage } from "firebase-admin/storage";
import { mkdirSync, writeFileSync, readFileSync } from "node:fs";
import sharp from "sharp";
const dir = "/tmp/yovamo-test"; mkdirSync(dir, { recursive: true });
writeFileSync(`${dir}/b.jpg`, await sharp({ create: { width: 1600, height: 1200, channels: 3, background: "#5a8cc8" } }).jpeg().toBuffer());
// Testdaten: echte daten.json, Bild aus Datei statt aus dem Netz
const echt = JSON.parse(readFileSync(new URL("./daten.json", import.meta.url)));
const daten = echt.map((z) => ({ ...z, url: `file://${dir}/b.jpg` }));
writeFileSync(`${dir}/daten.json`, JSON.stringify(daten));
const N = daten.filter((z) => !z.fehler.length).length;
const env = { ...process.env, PROJEKT: "demo-rp", BUCKET: "demo-rp.appspot.com", DATEN: `${dir}/daten.json` };
initializeApp({ projectId: "demo-rp", storageBucket: env.BUCKET });
const db = getFirestore(), bucket = getStorage().bucket(env.BUCKET);
const lauf = (m) => execFileSync("node", [new URL("./yovamo.mjs", import.meta.url).pathname, m], { env, encoding: "utf8" });
const ok = (b, t) => { if (!b) { console.error("FEHLER: " + t); process.exit(1); } console.log("ok " + t); };
const zahl = async () => (await db.collection("pub").where("by", "==", "yovamo").get()).size;
ok(N >= 200, `mindestens 200 fehlerfreie Orte (${N})`);
await db.doc("profiles/echt").set({ name: "echt", nameLower: "echt" });
await db.doc("pub/echt_x").set({ by: "echt", n: "Echter Ort" });
lauf("anlegen");
ok(await zahl() === N, N + " Beiträge angelegt");
const p = (await db.collection("pub").where("by", "==", "yovamo").limit(1).get()).docs[0].data();
ok(p.photos.length === 1 && p.photos[0].startsWith("st:pub/yovamo/") && p.cr[0].startsWith("Foto: ") && p.gh.length === 7 && p.off === 1 && p.name === "Yovamo", "Foto in Storage, Urheber, Geohash, offiziell");
const pr = (await db.doc("profiles/yovamo").get()).data();
ok(pr.off === true && pr.creator === true && pr.nameLower === "yovamo" && pr.photo.startsWith("data:image/jpeg") && (await db.doc("usernames/yovamo").get()).data().uid === "yovamo", "Profil + Benutzername");
const [f] = await bucket.getFiles({ prefix: "pub/yovamo/" }); ok(f.length === N, "je Beitrag eine Storage-Datei");
const ats = (await db.collection("pub").where("by", "==", "yovamo").orderBy("at", "desc").limit(3).get()).docs.map((d) => d.data().addr);
ok(new Set(ats).size === 3, "Städte im Feed abwechselnd: " + ats.join(", "));
const aus = lauf("anlegen"); ok(await zahl() === N && /0 Fotos neu/.test(aus), "zweimal anlegen = nichts doppelt, kein Foto neu");
lauf("entfernen");
ok(await zahl() === 0 && !(await db.doc("profiles/yovamo").get()).exists && !(await db.doc("usernames/yovamo").get()).exists, "entfernt");
const [f2] = await bucket.getFiles({ prefix: "pub/yovamo/" }); ok(f2.length === 0, "Storage leer");
ok((await db.doc("profiles/echt").get()).exists && (await db.doc("pub/echt_x").get()).exists, "echtes Konto unberührt");
await db.doc("usernames/yovamo").set({ uid: "echt" });
let abbruch = false; try { lauf("anlegen"); } catch (e) { abbruch = /gehört schon/.test(String(e.stderr)); }
ok(abbruch && await zahl() === 0, "belegter Benutzername → Abbruch ohne Schreiben");
// echte Daten: jeder Ort mit Lage nahe der erwarteten, freier Lizenz und Urheber
for (const z of echt.filter((z) => !z.fehler.length)) ok(z.abw <= 5 && /^(CC|Public|PD|Attribution|FAL|Free Art|KOGL Type 1)/i.test(z.lizenz) && z.autor && z.url, "Nachweis " + z.key);
console.log("ALLES OK");
