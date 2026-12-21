// Test gegen den Emulator: Prüf-Konto anlegen → prüfen → zweimal anlegen → entfernen; fremde Daten bleiben, belegte E-Mail/Name bricht ab.
// Aufruf (aus regeln/): npx firebase emulators:exec --project demo-rp --only firestore,auth "node ../tools/demo-konten/test-pruefkonto.mjs"
import { execFileSync } from "node:child_process";
import { initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import { getAuth } from "firebase-admin/auth";
const env = { ...process.env, PROJEKT: "demo-rp" };
initializeApp({ projectId: "demo-rp" });
const db = getFirestore(), auth = getAuth();
const lauf = (m, e = {}) => execFileSync("node", [new URL("./pruefkonto.mjs", import.meta.url).pathname, m], { env: { ...env, ...e }, encoding: "utf8" });
const ok = (b, t) => { if (!b) { console.error("FEHLER: " + t); process.exit(1); } console.log("ok " + t); };
const UID = "pruefkonto_apple";
let fehlt = false; try { lauf("anlegen"); } catch (e) { fehlt = /demo-anlegen/.test(String(e.stderr)); }
ok(fehlt && !(await db.doc(`profiles/${UID}`).get()).exists, "ohne Beispielkonto → Abbruch ohne Schreiben");
await db.doc("profiles/demo_jonas").set({ name: "jonas.beispiel", demo: true });
await db.doc("profiles/echt").set({ name: "echt" }); await db.doc("trips/t_echt").set({ owner: "echt", json: "{}" });
const out = lauf("anlegen");
ok(!/[A-Za-z0-9_-]{16}/.test(out.replace(/pruefkonto_apple|srv\/pruefkonto|yovamo\.review|jonas\.beispiel/g, "")), "Passwort nicht im Protokoll");
const u = await auth.getUser(UID); ok(u.emailVerified && u.email === "app-review@yovamo.com", "Anmeldung bestätigt");
const pw = (await db.doc("srv/pruefkonto").get()).data().pw; ok(pw && pw.length >= 16, "Passwort in srv/pruefkonto");
const tr = (await db.doc("trips/t_pruef_lissabon").get()).data(), t = JSON.parse(tr.json);
ok(tr.owner === UID && tr.members[0] === UID && Object.keys(t.places).length === 8 && Object.keys(t.order).length === 3 && t.start < t.end, "Reise mit Orten und Tagesplan");
ok((await db.doc("trips/t_pruef_lissabon/priv/data").get()).data().updatedAt === tr.updatedAt, "priv/data gleich neu");
ok((await db.doc("follows/pruefkonto_apple_demo_jonas").get()).data().st === "ok" && (await db.doc("follows/demo_jonas_pruefkonto_apple").get()).exists, "Freundschaft beidseitig");
ok((await db.collection("chats/demo_jonas_pruefkonto_apple/msgs").get()).size === 3, "Chat mit 3 Nachrichten");
ok((await db.doc("trips/t_pruef_lissabon/kosten/k1").get()).data().b === 4800, "Abrechnung");
lauf("anlegen"); ok((await db.doc("srv/pruefkonto").get()).data().pw === pw, "zweimal anlegen behält Passwort");
lauf("anlegen", { NEUES_PASSWORT: "1" }); ok((await db.doc("srv/pruefkonto").get()).data().pw !== pw, "NEUES_PASSWORT=1 erneuert");
await auth.deleteUser(UID); lauf("anlegen"); ok((await auth.getUser(UID)).emailVerified, "nach Konto löschen wieder anlegbar");
lauf("entfernen");
ok(!(await db.doc(`profiles/${UID}`).get()).exists && !(await db.doc("trips/t_pruef_lissabon").get()).exists && !(await db.doc("chats/demo_jonas_pruefkonto_apple").get()).exists && !(await db.doc("srv/pruefkonto").get()).exists, "entfernt");
let weg = false; try { await auth.getUser(UID); } catch { weg = true; } ok(weg, "Anmeldung entfernt");
ok((await db.doc("profiles/echt").get()).exists && (await db.doc("trips/t_echt").get()).exists && (await db.doc("profiles/demo_jonas").get()).exists, "fremde Daten unberührt");
await auth.createUser({ uid: "jemand", email: "app-review@yovamo.com" });
let ab = false; try { lauf("anlegen"); } catch (e) { ab = /anderen Konto/.test(String(e.stderr)); }
ok(ab && !(await db.doc(`profiles/${UID}`).get()).exists, "E-Mail vergeben → Abbruch");
console.log("ALLES OK");
