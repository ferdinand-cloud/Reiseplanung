// Regeln (30) Firestore / (7) Storage, 25.12.2026: Fotos zur Einmalansicht im Chat (wie WhatsApp „Einmal ansehen“).
// Datei chats/{chat}/eo/{nachricht}; Nachricht {from, at, eo:{id,w,h,st}}; Empfänger setzen ev.{uid} genau einmal.
// Start: über alle-tests.mjs im Emulator (npm test).
import { initializeTestEnvironment, assertSucceeds, assertFails } from "@firebase/rules-unit-testing";
import fs from "fs";
import { doc, setDoc, updateDoc, deleteField } from "firebase/firestore";
import { ref, uploadBytes, getBytes, deleteObject, listAll } from "firebase/storage";
const env = await initializeTestEnvironment({projectId:"demo-rp",
  firestore:{rules:fs.readFileSync(new URL("../firestore.rules", import.meta.url),"utf8"), host:"127.0.0.1", port:8085},
  storage:{rules:fs.readFileSync(new URL("../storage.rules", import.meta.url),"utf8"), host:"127.0.0.1", port:9199}});
const ctx = (u) => env.authenticatedContext(u, {email:u+"@t.de", email_verified:true});
const st = (u) => ctx(u).storage(), fs_ = (u) => ctx(u).firestore();
const JPG = new Uint8Array([0xFF,0xD8,0xFF,0xE0,1,2,3,4,0xFF,0xD9]);
const J = (by) => ({contentType:"image/jpeg", customMetadata:by ? {by} : {}});
const R = []; let bad = 0, n = 0;
const chk = async (name, docs, files, p, ok) => {
  await env.clearFirestore(); await env.clearStorage();
  await env.withSecurityRulesDisabled(async c => { for(const [q, v] of docs) await setDoc(doc(c.firestore(), q), v);
    for(const [q, b, m] of files) await uploadBytes(ref(c.storage(), q), b, m); });
  try { await (ok ? assertSucceeds(p()) : assertFails(p())); R.push("✓ "+name); } catch(e){ bad++; R.push("✗ "+name+" "+String(e && e.message || e).slice(0, 160)); }
};
const M = (id, ev) => ({from:"aa", at:1, eo:{id, w:10, h:10, st:1}, ...(ev ? {ev} : {})});
// eigener Pfad je Erfolgs-Upload (clearStorage im Emulator unzuverlässig)
const P = () => "e" + (++n);
const F2 = (id) => "chats/aa_bb/eo/" + id, FG = (id) => "chats/gabc/eo/" + id;
const GRP = ["chats/gabc", {members:["aa", "bb", "cc"], grp:true}];
// ---------- Storage: hochladen ----------
{ const id = P(); await chk("Einmal: Mitglied lädt JPEG hoch", [], [], () => uploadBytes(ref(st("aa"), F2(id)), JPG, J("aa")), true); }
await chk("Einmal: Fremder lädt hoch (verboten)", [], [], () => uploadBytes(ref(st("x"), F2("f1")), JPG, J("x")), false);
await chk("Einmal: fremdes by (verboten)", [], [], () => uploadBytes(ref(st("aa"), F2("f2")), JPG, J("bb")), false);
await chk("Einmal: PNG (verboten)", [], [], () => uploadBytes(ref(st("aa"), F2("f3")), JPG, {contentType:"image/png", customMetadata:{by:"aa"}}), false);
await chk("Einmal: blockiert (verboten)", [["blocks/bb_aa", {by:"bb", to:"aa", at:1, name:"x"}]], [], () => uploadBytes(ref(st("aa"), F2("f4")), JPG, J("aa")), false);
await chk("Einmal: überschreiben (verboten)", [], [[F2("f5"), JPG, J("aa")]], () => uploadBytes(ref(st("aa"), F2("f5")), JPG, J("aa")), false);
// ---------- Storage: laden ----------
await chk("Einmal: Empfänger lädt ungeöffnet", [["chats/aa_bb/msgs/m1", M("m1")]], [[F2("m1"), JPG, J("aa")]], () => getBytes(ref(st("bb"), F2("m1"))), true);
await chk("Einmal: Empfänger lädt nach dem Öffnen (verboten)", [["chats/aa_bb/msgs/m1", M("m1", {bb:5})]], [[F2("m1"), JPG, J("aa")]], () => getBytes(ref(st("bb"), F2("m1"))), false);
await chk("Einmal: Absender lädt eigenes (verboten)", [["chats/aa_bb/msgs/m1", M("m1")]], [[F2("m1"), JPG, J("aa")]], () => getBytes(ref(st("aa"), F2("m1"))), false);
await chk("Einmal: Fremder lädt (verboten)", [["chats/aa_bb/msgs/m1", M("m1")]], [[F2("m1"), JPG, J("aa")]], () => getBytes(ref(st("x"), F2("m1"))), false);
await chk("Einmal: ohne Nachricht (verboten)", [], [[F2("m1"), JPG, J("aa")]], () => getBytes(ref(st("bb"), F2("m1"))), false);
await chk("Einmal: Nachricht ohne eo (verboten)", [["chats/aa_bb/msgs/m1", {from:"aa", at:1, t:"x"}]], [[F2("m1"), JPG, J("aa")]], () => getBytes(ref(st("bb"), F2("m1"))), false);
await chk("Einmal: auflisten (verboten)", [], [[F2("m1"), JPG, J("aa")]], () => listAll(ref(st("bb"), "chats/aa_bb/eo")), false);
await chk("Einmal: Gruppe – Mitglied lädt", [GRP, ["chats/gabc/msgs/m1", M("m1", {cc:3})]], [[FG("m1"), JPG, J("aa")]], () => getBytes(ref(st("bb"), FG("m1"))), true);
await chk("Einmal: Gruppe – geöffnet (verboten)", [GRP, ["chats/gabc/msgs/m1", M("m1", {cc:3})]], [[FG("m1"), JPG, J("aa")]], () => getBytes(ref(st("cc"), FG("m1"))), false);
await chk("Einmal: Gruppe – Nicht-Mitglied (verboten)", [GRP, ["chats/gabc/msgs/m1", M("m1")]], [[FG("m1"), JPG, J("aa")]], () => getBytes(ref(st("x"), FG("m1"))), false);
// ---------- Storage: löschen ----------
await chk("Einmal: Absender löscht", [["chats/aa_bb/msgs/m1", M("m1")]], [[F2("m1"), JPG, J("aa")]], () => deleteObject(ref(st("aa"), F2("m1"))), true);
await chk("Einmal: Empfänger löscht nach dem Öffnen", [["chats/aa_bb/msgs/m1", M("m1", {bb:5})]], [[F2("m1"), JPG, J("aa")]], () => deleteObject(ref(st("bb"), F2("m1"))), true);
await chk("Einmal: Empfänger löscht ungeöffnet (verboten)", [["chats/aa_bb/msgs/m1", M("m1")]], [[F2("m1"), JPG, J("aa")]], () => deleteObject(ref(st("bb"), F2("m1"))), false);
await chk("Einmal: Gruppe – löscht, solange andere noch nicht geöffnet (verboten)", [GRP, ["chats/gabc/msgs/m1", M("m1", {cc:3})]], [[FG("m1"), JPG, J("aa")]], () => deleteObject(ref(st("cc"), FG("m1"))), false);
await chk("Einmal: Gruppe – Letzter löscht", [GRP, ["chats/gabc/msgs/m1", M("m1", {cc:3, bb:4})]], [[FG("m1"), JPG, J("aa")]], () => deleteObject(ref(st("bb"), FG("m1"))), true);
// ---------- Firestore: geöffnet eintragen ----------
const D = "chats/aa_bb/msgs/m1";
await chk("ev: Empfänger trägt sich ein", [[D, M("m1")]], [], () => updateDoc(doc(fs_("bb"), D), {"ev.bb": 7}), true);
await chk("ev: zweites Mal (verboten)", [[D, M("m1", {bb:5})]], [], () => updateDoc(doc(fs_("bb"), D), {"ev.bb": 9}), false);
await chk("ev: eigenen Eintrag entfernen (verboten)", [[D, M("m1", {bb:5})]], [], () => updateDoc(doc(fs_("bb"), D), {"ev.bb": deleteField()}), false);
await chk("ev: für andere eintragen (verboten)", [["chats/gabc", GRP[1]], ["chats/gabc/msgs/m1", M("m1")]], [], () => updateDoc(doc(fs_("bb"), "chats/gabc/msgs/m1"), {"ev.cc": 7}), false);
await chk("ev: kein Zeitpunkt (verboten)", [[D, M("m1")]], [], () => updateDoc(doc(fs_("bb"), D), {"ev.bb": true}), false);
await chk("ev: an Nachricht ohne eo (verboten)", [[D, {from:"aa", at:1, t:"x"}]], [], () => updateDoc(doc(fs_("bb"), D), {"ev.bb": 7}), false);
await chk("ev: zusammen mit anderem Feld (verboten)", [[D, M("m1")]], [], () => updateDoc(doc(fs_("bb"), D), {"ev.bb": 7, t:"x"}), false);
await chk("ev: Fremder (verboten)", [[D, M("m1")]], [], () => updateDoc(doc(fs_("x"), D), {"ev.x": 7}), false);
await chk("ev: Reaktion bleibt erlaubt", [[D, M("m1", {bb:5})]], [], () => updateDoc(doc(fs_("bb"), D), {"rx.bb": "❤️"}), true);
console.log(R.join("\n")); console.log(bad ? bad+" Fehler" : "alle bestanden");
await env.cleanup(); process.exit(bad ? 1 : 0);
