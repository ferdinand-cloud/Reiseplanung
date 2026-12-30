/* Probe „Konto löschen“ gegen den Firestore-Emulator (keine echten Daten):
   cd regeln && npx firebase emulators:exec --project demo-rp --only firestore "node ../functions/scripts/konto-loeschen-emulator.mjs"
   Legt zwei Personen mit gemeinsamen und fremden Inhalten an, löscht „me“ und prüft, dass nur Eigenes verändert wurde. */
import assert from "node:assert/strict";
import { initializeApp } from "firebase-admin/app";
import { getFirestore, FieldValue } from "firebase-admin/firestore";
import { abraeumen, DELN } from "../lib/konto-loeschen.js";

if (!process.env.FIRESTORE_EMULATOR_HOST) { console.error("Nur im Emulator!"); process.exit(1); }
initializeApp({ projectId: "demo-rp" });
const db = getFirestore();
const set = (p, v) => db.doc(p).set(v);
const da = async (p) => (await db.doc(p).get()).exists;
const get = async (p) => (await db.doc(p).get()).data();

await Promise.all([
  set("profiles/me", { name: "Ich", nameLower: "ich", photo: "data:x" }), set("usernames/ich", { uid: "me" }),
  set("profiles/a", { name: "Anna", nameLower: "anna" }), set("usernames/anna", { uid: "a" }),
  set("push/me", { off: {} }), set("pres/me", { t: 5, v: false }), set("pres/a", { t: 5, v: false }), set("push/me/subs/g1", { ep: "x" }), set("push/a/subs/g1", { ep: "y" }),
  // eigene Reise allein, eigene gemeinsame Reise, fremde Reise, Einladung
  set("trips/allein", { owner: "me", members: ["me"], json: "{\"x\":1}", updatedAt: 1 }), set("trips/allein/priv/data", { json: "{}" }),
  set("trips/gem", { owner: "me", members: ["me", "a"], admins: ["me"], memberEmails: { me: "ich@x.de", a: "a@x.de" }, json: "{}" }),
  set("trips/gem/comments/c1", { by: "me", email: "ich@x.de", text: "hi" }), set("trips/gem/comments/c2", { by: "a", email: "a@x.de", text: "yo" }),
  set("trips/gem/loc/me", { la: 1 }), set("trips/gem/loc/a", { la: 2 }),
  set("trips/fremd", { owner: "a", members: ["a", "me"], viewers: [], json: "{}" }),
  set("trips/einl", { owner: "a", members: ["a"], invites: ["ich@x.de", "b@x.de"], viewInvites: ["ich@x.de"] }),
  set("follows/me_a", { from: "me", to: "a", st: "ok" }), set("follows/a_me", { from: "a", to: "me", st: "ok" }), set("follows/a_b", { from: "a", to: "b", st: "ok" }),
  set("friendReqs/r1", { from: "me", to: "b" }),
  set("fl/a/von/me", { la: 1 }), set("fl/a/von/b", { la: 2 }), set("flcfg/me", { on: true }),
  set("pub/me_1", { by: "me", name: "Ich", n: "Café" }), set("pub/a_1", { by: "a", name: "Anna", n: "Bar" }),
  set("abos/me", { c: ["cr"], cnt: ["cr"] }), set("subs/cr", { n: 3, f: 1 }), set("subs/cr/by/me", { at: 1 }), set("subs/cr/by/a", { at: 1 }),
  set("users/me/plans/p1", { rcp: ["a"] }), set("planIn/a/items/me_p1", { by: "me" }), set("planIn/a/items/b_p9", { by: "b" }),
  set("planIn/me/items/a_p2", { by: "a" }), set("planTips/me/items/t1", { from: "a" }),
]);

const { zahl, fehler } = await abraeumen(db, FieldValue, "me", "ich@x.de", 42);
assert.deepEqual(fehler, []);
assert.deepEqual(zahl, { reisen: 3, uebergeben: 1, geloescht: 1, verlassen: 1 });

// Reisen
const allein = await get("trips/allein");
assert.equal(allein.deleted, true); assert.equal(allein.json, ""); assert.equal(allein.updatedAt, 42);
assert.equal(await da("trips/allein/priv/data"), false);
const gem = await get("trips/gem");
assert.equal(gem.owner, "a"); assert.deepEqual(gem.members, ["a"]); assert.deepEqual(gem.memberEmails, { a: "a@x.de" });
assert.equal(gem.json, "{}", "gemeinsame Reise bleibt erhalten");
assert.equal((await get("trips/gem/comments/c1")).email, undefined); assert.equal((await get("trips/gem/comments/c1")).text, "hi");
assert.equal((await get("trips/gem/comments/c2")).email, "a@x.de", "fremder Kommentar unverändert");
assert.equal(await da("trips/gem/loc/me"), false); assert.equal(await da("trips/gem/loc/a"), true);
const fremd = await get("trips/fremd");
assert.equal(fremd.owner, "a"); assert.deepEqual(fremd.members, ["a"]);
const einl = await get("trips/einl");
assert.deepEqual(einl.invites, ["b@x.de"]); assert.deepEqual(einl.viewInvites, []);
// Freunde, Standort, Push
assert.equal(await da("follows/me_a"), false); assert.equal(await da("follows/a_me"), false); assert.equal(await da("follows/a_b"), true);
assert.equal(await da("friendReqs/r1"), false);
assert.equal(await da("fl/a/von/me"), false); assert.equal(await da("fl/a/von/b"), true); assert.equal(await da("flcfg/me"), false);
assert.equal(await da("push/me"), false); assert.equal(await da("pres/me"), false); assert.equal(await da("pres/a"), true); assert.equal(await da("push/me/subs/g1"), false); assert.equal(await da("push/a/subs/g1"), true);
// Beiträge, Abos, Ankündigungen
assert.equal((await get("pub/me_1")).name, DELN); assert.equal((await get("pub/me_1")).n, "Café"); assert.equal((await get("pub/a_1")).name, "Anna");
assert.equal(await da("abos/me"), false); assert.equal(await da("subs/cr/by/me"), false); assert.equal(await da("subs/cr/by/a"), true);
assert.deepEqual(await get("subs/cr"), { n: 2, f: 1 }, "Freunde-Zahl f bleibt");
assert.equal(await da("users/me/plans/p1"), false); assert.equal(await da("planIn/a/items/me_p1"), false); assert.equal(await da("planIn/a/items/b_p9"), true);
assert.equal(await da("planIn/me/items/a_p2"), false); assert.equal(await da("planTips/me/items/t1"), false);
// Profil und Name
assert.deepEqual(await get("profiles/me"), { name: DELN, nameLower: DELN.toLowerCase(), deleted: true, at: 42 });
assert.equal(await da("usernames/ich"), false); assert.equal(await da("usernames/anna"), true);
assert.equal((await get("profiles/a")).name, "Anna");

// fremder Benutzername wird nie freigegeben, auch wenn mein Profil ihn nennt
await set("profiles/x", { name: "X", nameLower: "anna" });
await abraeumen(db, FieldValue, "x", "", 43);
assert.equal(await da("usernames/anna"), true);

console.log("Konto löschen im Emulator: alle Prüfungen bestanden", zahl);
