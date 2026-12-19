import { initializeTestEnvironment, assertSucceeds, assertFails } from "@firebase/rules-unit-testing";
import fs from "fs";
import { doc, setDoc, getDoc, updateDoc, deleteField, collection, getDocs } from "firebase/firestore";
const env = await initializeTestEnvironment({projectId:"demo-rp", firestore:{rules:fs.readFileSync(new URL("../firestore.rules", import.meta.url),"utf8"), host:"127.0.0.1", port:8085}});
const db = (u) => env.authenticatedContext(u, {email:u+"@t.de", email_verified:true}).firestore();
const seed = async (docs) => { await env.clearFirestore(); await env.withSecurityRulesDisabled(async c => { for(const [p, v] of Object.entries(docs)) await setDoc(doc(c.firestore(), p), v); }); };
const R = []; const chk = async (name, docs, p, ok) => { await seed(docs); try { await (ok ? assertSucceeds(p()) : assertFails(p())); R.push("✓ "+name); } catch(e){ R.push("✗ "+name+" "+e.message.slice(0,200)); } };
const o = (...l) => Object.fromEntries(l);
const P = (u, x) => ["profiles/"+u, Object.assign({name:u, nameLower:u}, x||{})];
const F = (a, b) => [ "follows/"+a+"_"+b, {from:a, to:b, at:1, st:"ok"} ];
const FR = [F("a","b"), F("b","a")];
const CH = ["chats/a_b", {members:["a","b"], at:1, read:{a:5, b:6}}];
const RD = (u, r) => ["chats/a_b/rd/"+u, {r}];
const G = ["chats/gx1", {grp:true, admin:"a", members:["a","b","c"], at:1}];
// gelesene Stelle lesen
await chk("Beide an (ohne pv): b liest rd/a", o(CH, P("a"), P("b"), RD("a", 9)), () => getDoc(doc(db("b"), "chats/a_b/rd/a")), true);
await chk("Beide ohne Profil: b liest rd/a", o(CH, RD("a", 9)), () => getDoc(doc(db("b"), "chats/a_b/rd/a")), true);
await chk("a hat aus: b liest rd/a (verboten)", o(CH, P("a", {pv:{rd:false}}), P("b"), RD("a", 9)), () => getDoc(doc(db("b"), "chats/a_b/rd/a")), false);
await chk("b hat aus: b liest rd/a (verboten, gegenseitig)", o(CH, P("a"), P("b", {pv:{rd:false}}), RD("a", 9)), () => getDoc(doc(db("b"), "chats/a_b/rd/a")), false);
await chk("a hat aus: a liest eigene rd/a", o(CH, P("a", {pv:{rd:false}}), RD("a", 9)), () => getDoc(doc(db("a"), "chats/a_b/rd/a")), true);
await chk("pv.rd true ausdrücklich: b liest", o(CH, P("a", {pv:{rd:true}}), P("b", {pv:{rd:true, msg:"a"}}), RD("a", 9)), () => getDoc(doc(db("b"), "chats/a_b/rd/a")), true);
await chk("Fremder c liest rd/a (verboten)", o(CH, RD("a", 9)), () => getDoc(doc(db("c"), "chats/a_b/rd/a")), false);
await chk("Sammlung rd auflisten (verboten)", o(CH, RD("a", 9)), () => getDocs(collection(db("b"), "chats/a_b/rd")), false);
await chk("Gruppe: Mitglied c liest rd/a", o(G, ["chats/gx1/rd/a", {r:3}]), () => getDoc(doc(db("c"), "chats/gx1/rd/a")), true);
await chk("Gruppe: Nichtmitglied d liest rd/a (verboten)", o(G, ["chats/gx1/rd/a", {r:3}]), () => getDoc(doc(db("d"), "chats/gx1/rd/a")), false);
await chk("Gruppe: c hat aus, liest rd/a (verboten)", o(G, P("c", {pv:{rd:false}}), ["chats/gx1/rd/a", {r:3}]), () => getDoc(doc(db("c"), "chats/gx1/rd/a")), false);
// schreiben
await chk("a schreibt eigene rd/a", o(CH), () => setDoc(doc(db("a"), "chats/a_b/rd/a"), {r:10}), true);
await chk("a schreibt rd/b (verboten)", o(CH), () => setDoc(doc(db("a"), "chats/a_b/rd/b"), {r:10}), false);
await chk("a schreibt rd/a mit Zusatzfeld (verboten)", o(CH), () => setDoc(doc(db("a"), "chats/a_b/rd/a"), {r:10, x:1}), false);
await chk("a schreibt rd/a als Text (verboten)", o(CH), () => setDoc(doc(db("a"), "chats/a_b/rd/a"), {r:"10"}), false);
await chk("Fremder c schreibt rd/c in a_b (verboten)", o(CH), () => setDoc(doc(db("c"), "chats/a_b/rd/c"), {r:10}), false);
await chk("Gruppe: Mitglied b schreibt rd/b", o(G), () => setDoc(doc(db("b"), "chats/gx1/rd/b"), {r:10}), true);
// Lesezeiten (25): h = Liste der Lesezeitpunkte
await chk("a schreibt rd/a mit Lesezeiten h", o(CH), () => setDoc(doc(db("a"), "chats/a_b/rd/a"), {r:10, h:[4, 10]}), true);
await chk("a schreibt rd/a mit h als Zahl (verboten)", o(CH), () => setDoc(doc(db("a"), "chats/a_b/rd/a"), {r:10, h:10}), false);
await chk("a schreibt rd/a mit 61 Lesezeiten (verboten)", o(CH), () => setDoc(doc(db("a"), "chats/a_b/rd/a"), {r:99, h:Array.from({length:61}, (_, i) => i)}), false);
await chk("a schreibt rd/a mit 60 Lesezeiten", o(CH), () => setDoc(doc(db("a"), "chats/a_b/rd/a"), {r:99, h:Array.from({length:60}, (_, i) => i)}), true);
await chk("a schreibt rd/b mit h (verboten)", o(CH), () => setDoc(doc(db("a"), "chats/a_b/rd/b"), {r:10, h:[10]}), false);
await chk("b hat aus: b liest rd/a mit h (verboten, gegenseitig)", o(CH, P("a"), P("b", {pv:{rd:false}}), ["chats/a_b/rd/a", {r:9, h:[9]}]), () => getDoc(doc(db("b"), "chats/a_b/rd/a")), false);
// read.* im Chat-Dokument: nur löschen
await chk("read.a löschen", o(CH), () => updateDoc(doc(db("a"), "chats/a_b"), {"read.a":deleteField()}), true);
await chk("read.a setzen (verboten)", o(CH), () => updateDoc(doc(db("a"), "chats/a_b"), {"read.a":99}), false);
await chk("read.c neu anlegen (verboten)", o(CH), () => updateDoc(doc(db("a"), "chats/a_b"), {"read.c":1}), false);
await chk("Chat ohne read: read neu anlegen (verboten)", o(["chats/a_b", {members:["a","b"], at:1}]), () => updateDoc(doc(db("a"), "chats/a_b"), {"read.a":1}), false);
await chk("Senden ohne read (last/at/typ)", o(CH), () => setDoc(doc(db("a"), "chats/a_b"), {at:2, last:{t:"hi", from:"a", at:2}, typ:{a:0}}, {merge:true}), true);
await chk("Senden mit read (verboten)", o(CH), () => setDoc(doc(db("a"), "chats/a_b"), {at:2, read:{a:2}}, {merge:true}), false);
await chk("zugestellt dl.a setzen", o(CH), () => updateDoc(doc(db("a"), "chats/a_b"), {"dl.a":2}), true);
await chk("Gruppe: dl.b setzen", o(G), () => updateDoc(doc(db("b"), "chats/gx1"), {"dl.b":2}), true);
await chk("Gruppe: read.b setzen (verboten)", o(G), () => updateDoc(doc(db("b"), "chats/gx1"), {"read.b":2}), false);
await chk("Neuer Chat ohne read (Freunde)", o(...FR, P("a"), P("b")), () => setDoc(doc(db("a"), "chats/a_b"), {members:["a","b"], at:1}), true);
await chk("Neuer Chat mit read (verboten)", o(...FR, P("a"), P("b")), () => setDoc(doc(db("a"), "chats/a_b"), {members:["a","b"], at:1, read:{a:1}}), false);
await chk("Neue Gruppe ohne read", o(...FR, ["follows/a_c", {from:"a", to:"c", at:1, st:"ok"}], ["follows/c_a", {from:"c", to:"a", at:1, st:"ok"}]), () => setDoc(doc(db("a"), "chats/gx2"), {grp:true, admin:"a", members:["a","b","c"], at:1}), true);
// eigene Stelle privat
await chk("chread: eigenes schreiben", o(), () => setDoc(doc(db("a"), "chread/a"), {m:{a_b:5}}, {merge:true}), true);
await chk("chread: fremdes lesen (verboten)", o(["chread/a", {m:{a_b:5}}]), () => getDoc(doc(db("b"), "chread/a")), false);
// Profil-Schalter
await chk("Profil: pv.rd false setzen", o(P("a")), () => setDoc(doc(db("a"), "profiles/a"), {pv:{rd:false, msg:"f"}}, {merge:true}), true);
await chk("Profil: pv.rd als Text (verboten)", o(P("a")), () => setDoc(doc(db("a"), "profiles/a"), {pv:{rd:"aus"}}, {merge:true}), false);
await chk("Profil: msg/inv weiter möglich", o(P("a")), () => setDoc(doc(db("a"), "profiles/a"), {pv:{msg:"a", inv:"f"}}, {merge:true}), true);
// Nachrichten (unverändert)
await chk("Nachricht unter Freunden weiter möglich", o(...FR, CH), () => setDoc(doc(db("a"), "chats/a_b/msgs/m1"), {from:"a", t:"hi", at:1}), true);
console.log(R.join("\n")); console.log(R.filter(x => x[0]==="✓").length+"/"+R.length);
await env.cleanup();
