import { initializeTestEnvironment, assertSucceeds, assertFails } from "@firebase/rules-unit-testing";
import fs from "fs";
import { doc, setDoc, getDoc, deleteDoc, updateDoc, addDoc, collection, getDocs, query, where, writeBatch } from "firebase/firestore";
const env = await initializeTestEnvironment({projectId:"demo-rp", firestore:{rules:fs.readFileSync(new URL("../firestore.rules", import.meta.url),"utf8"), host:"127.0.0.1", port:8085}});
const db = (u) => env.authenticatedContext(u, {email:u+"@t.de"}).firestore();
const seed = async (docs) => { await env.clearFirestore(); await env.withSecurityRulesDisabled(async c => { for(const [p, v] of Object.entries(docs)) await setDoc(doc(c.firestore(), p), v); }); };
const R = []; const chk = async (name, docs, p, ok) => { await seed(docs); try { await (ok ? assertSucceeds(p()) : assertFails(p())); R.push("✓ "+name); } catch(e){ R.push("✗ "+name+" "+e.message.slice(0,200)); } };
const F = (a, b) => [ "follows/"+a+"_"+b, {from:a, to:b, at:1, st:"ok"} ];
const o = (...l) => Object.fromEntries(l);
const P = (u, x) => ["profiles/"+u, Object.assign({name:u, nameLower:u}, x||{})];
const B = (a, b) => ["blocks/"+a+"_"+b, {by:a, to:b, at:1, name:b}];
const FR = [F("a","b"), F("b","a")];
const chat = (u) => setDoc(doc(db(u), "chats/a_b"), {members:["a","b"], at:1});
// Chat anlegen
await chk("Freunde: Chat anlegen", o(...FR, P("a"), P("b")), () => chat("a"), true);
await chk("Nicht-Freund, Ziel nur Freunde (verboten)", o(P("a"), P("b")), () => chat("a"), false);
await chk("Nicht-Freund, Ziel erlaubt Alle", o(P("a"), P("b", {pv:{msg:"a"}})), () => chat("a"), true);
await chk("Ziel hat mich blockiert (verboten, auch als Freund)", o(...FR, P("a"), P("b", {pv:{msg:"a"}}), B("b","a")), () => chat("a"), false);
await chk("Ich habe Ziel blockiert (verboten)", o(...FR, P("a"), P("b"), B("a","b")), () => chat("a"), false);
await chk("Ziel ohne Profil, Freunde", o(...FR), () => chat("a"), true);
await chk("Alte Freundschaft (friendReqs) zählt seit (14) nicht mehr: Chat anlegen (verboten)", o(P("a"), P("b"), ["friendReqs/b_a", {from:"b", to:"a", status:"accepted"}]), () => chat("a"), false);
// Nachrichten
const CH = ["chats/a_b", {members:["a","b"], at:1}];
await chk("Nachricht unter Freunden", o(...FR, CH), () => addDoc(collection(db("a"), "chats/a_b/msgs"), {from:"a", t:"hi", at:1}), true);
await chk("Nachricht an Blockierenden (verboten)", o(...FR, CH, B("b","a")), () => addDoc(collection(db("a"), "chats/a_b/msgs"), {from:"a", t:"hi", at:1}), false);
await chk("Nachricht an selbst Blockierten (verboten)", o(...FR, CH, B("a","b")), () => addDoc(collection(db("a"), "chats/a_b/msgs"), {from:"a", t:"hi", at:1}), false);
await chk("Gruppennachricht trotz Block erlaubt", o(B("b","a"), ["chats/gx1", {grp:true, admin:"a", members:["a","b","c"], at:1}]), () => addDoc(collection(db("a"), "chats/gx1/msgs"), {from:"a", t:"hi", at:1}), true);
// Gruppe: Blockierenden hinzufügen
const G = ["chats/gx1", {grp:true, admin:"a", members:["a","c","d"], at:1}];
await chk("Gruppe: Freund hinzufügen", o(...FR, G), () => updateDoc(doc(db("a"), "chats/gx1"), {members:["a","c","d","b"]}), true);
await chk("Gruppe: Freund, der mich blockiert hat (verboten)", o(...FR, G, B("b","a")), () => updateDoc(doc(db("a"), "chats/gx1"), {members:["a","c","d","b"]}), false);
// Anfragen
await chk("Anfrage stellen", o(), () => setDoc(doc(db("a"), "follows/a_b"), {from:"a", to:"b", at:1, st:"req"}), true);
await chk("Anfrage an Blockierenden (verboten)", o(B("b","a")), () => setDoc(doc(db("a"), "follows/a_b"), {from:"a", to:"b", at:1, st:"req"}), false);
// Profil
await chk("Profil lesen", o(P("b")), () => getDoc(doc(db("a"), "profiles/b")), true);
await chk("Profil lesen, blockiert (verboten)", o(P("b"), B("b","a")), () => getDoc(doc(db("a"), "profiles/b")), false);
await chk("Namenssuche (Liste) weiter möglich", o(P("b")), () => getDocs(query(collection(db("a"), "profiles"), where("nameLower", ">=", "b"))), true);
await chk("Eigenes Profil: pv und hide setzen", o(P("a")), () => setDoc(doc(db("a"), "profiles/a"), {pv:{msg:"a", inv:"f"}, hide:true}, {merge:true}), true);
await chk("Eigenes Profil: pv falscher Wert (verboten)", o(P("a")), () => setDoc(doc(db("a"), "profiles/a"), {pv:{msg:"x"}}, {merge:true}), false);
await chk("Eigenes Profil: Altbestand ohne pv weiter änderbar", o(P("a")), () => setDoc(doc(db("a"), "profiles/a"), {creator:true}, {merge:true}), true);
// blocks selbst
await chk("Blockieren + Freundschaft beenden (Batch)", o(...FR), () => { const x = db("a"); const b = writeBatch(x); b.set(doc(x, "blocks/a_b"), {by:"a", to:"b", at:1, name:"b"}); b.delete(doc(x, "follows/a_b")); b.delete(doc(x, "follows/b_a")); return b.commit(); }, true);
await chk("Im Namen anderer blockieren (verboten)", o(), () => setDoc(doc(db("a"), "blocks/b_a"), {by:"b", to:"a", at:1, name:"a"}), false);
await chk("Eigene Liste lesen", o(B("a","b")), () => getDocs(query(collection(db("a"), "blocks"), where("by", "==", "a"))), true);
await chk("Blockierter sieht, dass er blockiert ist (verboten)", o(B("a","b")), () => getDoc(doc(db("b"), "blocks/a_b")), false);
await chk("Fremde Liste abfragen (verboten)", o(B("a","b")), () => getDocs(query(collection(db("b"), "blocks"), where("by", "==", "a"))), false);
await chk("Freigeben", o(B("a","b")), () => deleteDoc(doc(db("a"), "blocks/a_b")), true);
await chk("Blockierter löscht (verboten)", o(B("a","b")), () => deleteDoc(doc(db("b"), "blocks/a_b")), false);
// Abo
const SUB = (n) => ["subs/b", {n}];
await chk("Abonnieren", o(P("b", {creator:true}), SUB(0)), () => { const x = db("a"); const b = writeBatch(x); b.set(doc(x, "subs/b/by/a"), {at:1}); b.update(doc(x, "subs/b"), {n:1}); return b.commit(); }, true);
await chk("Abonnieren, blockiert (verboten)", o(P("b", {creator:true}), SUB(0), B("b","a")), () => { const x = db("a"); const b = writeBatch(x); b.set(doc(x, "subs/b/by/a"), {at:1}); b.update(doc(x, "subs/b"), {n:1}); return b.commit(); }, false);
console.log(R.join("\n")); await env.cleanup(); process.exit(R.some(r => r.startsWith("✗")) ? 1 : 0);
