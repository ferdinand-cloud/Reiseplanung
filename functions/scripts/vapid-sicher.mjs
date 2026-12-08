/* Legt einmalig das VAPID-Schlüsselpaar für Web-Push an (läuft in der GitHub Action mit dem Dienstkonto).
   - privat: srv/vapid = {pub, priv, at}  → nur der Server (Regeln: srv/* ohne Zugriff aus der App)
   - öffentlich: config/push = {vapid: pub, on: true} → liest die App (config/* lesen alle Angemeldeten)
   Vorhandene Schlüssel bleiben unverändert (sonst wären alle Geräte-Abos ungültig). */
import { initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import * as webpush from "web-push";

initializeApp({ projectId: process.env.PROJEKT || "reiseplan-849ef" });
const db = getFirestore();
const ref = db.doc("srv/vapid");
const d = await ref.get();
let pub;
if (d.exists && d.data().pub && d.data().priv) { pub = d.data().pub; console.log("VAPID-Schlüssel vorhanden"); }
else {
  const k = webpush.generateVAPIDKeys();
  await ref.set({ pub: k.publicKey, priv: k.privateKey, at: Date.now() });
  pub = k.publicKey; console.log("VAPID-Schlüssel neu angelegt");
}
const c = await db.doc("config/push").get();
if (!c.exists || c.data().vapid !== pub) await db.doc("config/push").set({ vapid: pub, on: true }, { merge: true });
console.log("config/push.vapid =", pub.slice(0, 12) + "…");
