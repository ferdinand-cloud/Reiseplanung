// VORSCHLAG (31) Blockiert: gemeinsames Zweier-Chat-Dokument nicht mehr änderbar (letzte Nachricht, Fixierung)
import { initializeTestEnvironment, assertSucceeds, assertFails } from "@firebase/rules-unit-testing";
import fs from "fs";
import { doc, setDoc, updateDoc, writeBatch, collection, deleteField } from "firebase/firestore";
const env = await initializeTestEnvironment({projectId:"demo-rp", firestore:{rules:fs.readFileSync(new URL("../firestore.rules", import.meta.url),"utf8"), host:"127.0.0.1", port:8085}});
const db = (u) => env.authenticatedContext(u, {email:u+"@t.de", email_verified:true}).firestore();
const seed = async (docs) => { await env.clearFirestore(); await env.withSecurityRulesDisabled(async c => { for(const [p, v] of docs) await setDoc(doc(c.firestore(), p), v); }); };
const R = []; const chk = async (name, docs, p, ok) => { await seed(docs); try { await (ok ? assertSucceeds(p()) : assertFails(p())); R.push("✓ "+name); } catch(e){ R.push("✗ "+name+" "+String(e.message).slice(0,200)); } };
const CH = (x) => ["chats/a_b", Object.assign({members:["a","b"], names:{a:"A", b:"B"}, at:1, last:{t:"hi", from:"a", at:1}}, x||{})];
const BL = ["blocks/a_b", {at:1}];   // a hat b blockiert
const last = (u) => ({last:{t:"neu", from:u, at:2}, at:2});
const GR = ["chats/gabc123", {grp:true, name:"G", admin:"a", members:["a","b","c"], at:1}];
const senden = (u, c) => { const d = db(u), b = writeBatch(d); b.set(doc(d, "chats/"+c), last(u), {merge:true}); b.set(doc(collection(d, "chats/"+c+"/msgs")), {from:u, t:"neu", at:2}); return b.commit(); };
await chk("Ohne Blockierung: letzte Nachricht ändern", [CH()], () => updateDoc(doc(db("b"), "chats/a_b"), last("b")), true);
await chk("Ohne Blockierung: Nachricht senden", [CH()], () => senden("b", "a_b"), true);
await chk("Ohne Blockierung: fixieren", [CH()], () => updateDoc(doc(db("b"), "chats/a_b"), {pin:{id:"m1", by:"b", at:2}}), true);
await chk("Blockierter ändert letzte Nachricht (verboten)", [CH(), BL], () => updateDoc(doc(db("b"), "chats/a_b"), last("b")), false);
await chk("Blockierter fixiert (verboten)", [CH(), BL], () => updateDoc(doc(db("b"), "chats/a_b"), {pin:{id:"m1", by:"b", at:2}}), false);
await chk("Blockierter ändert Namen (verboten)", [CH(), BL], () => updateDoc(doc(db("b"), "chats/a_b"), {"names.b":"Böse"}), false);
await chk("Blockierter sendet (verboten)", [CH(), BL], () => senden("b", "a_b"), false);
await chk("Blockierender sendet (verboten)", [CH(), BL], () => senden("a", "a_b"), false);
await chk("Blockierter setzt „tippt“ (frei, kostet sonst Nachschlagungen)", [CH(), BL], () => updateDoc(doc(db("b"), "chats/a_b"), {"typ.b":2}), true);
await chk("Blockiert: eigene alte Stummschaltung löschen", [CH({mute:{a:1}}), BL], () => updateDoc(doc(db("a"), "chats/a_b"), {"mute.a":deleteField()}), true);
await chk("Blockiert: Anfrage-Merkmal entfernt der Empfänger", [CH({rq:{by:"b", p:"p1"}}), BL], () => updateDoc(doc(db("a"), "chats/a_b"), {rq:deleteField()}), true);
await chk("Gruppe: Blockierter ändert letzte Nachricht weiter", [GR, BL], () => updateDoc(doc(db("b"), "chats/gabc123"), last("b")), true);
console.log(R.join("\n")); console.log(R.filter(x => x[0]==="✓").length+" von "+R.length);
await env.cleanup(); process.exit(R.every(x => x[0]==="✓") ? 0 : 1);
