// Regeln (13): Chat-Einstellungen privat (chcfg), alte Felder im Chat-Dokument nur eigenes Löschen, Admin-Nachfolge in Gruppen
import { initializeTestEnvironment, assertSucceeds, assertFails } from "@firebase/rules-unit-testing";
import fs from "fs";
import { doc, setDoc, getDoc, updateDoc, deleteField, collection, getDocs } from "firebase/firestore";
const env = await initializeTestEnvironment({projectId:"demo-rp", firestore:{rules:fs.readFileSync(new URL("../firestore.rules", import.meta.url),"utf8"), host:"127.0.0.1", port:8085}});
const db = (u) => env.authenticatedContext(u, {email:u+"@t.de", email_verified:true}).firestore();
const seed = async (docs) => { await env.clearFirestore(); await env.withSecurityRulesDisabled(async c => { for(const [p, v] of Object.entries(docs)) await setDoc(doc(c.firestore(), p), v); }); };
const R = []; const chk = async (name, docs, p, ok) => { await seed(docs); try { await (ok ? assertSucceeds(p()) : assertFails(p())); R.push("✓ "+name); } catch(e){ R.push("✗ "+name+" "+e.message.slice(0,200)); } };
const o = (...l) => Object.fromEntries(l);
const F = (a, b) => [ "follows/"+a+"_"+b, {from:a, to:b, at:1, st:"ok"} ];
const FR = [F("a","b"), F("b","a")];
const CH = ["chats/a_b", {members:["a","b"], at:1, mute:{a:true, b:true}, clr:{a:5, b:6}, del:{a:7}, hide:{a:{m1:true}, b:{m2:true}}, look:{a:{bg:"meer"}}}];
const G = ["chats/gx1", {grp:true, admin:"a", members:["a","b","c"], at:1}];
const GO = ["chats/gx2", {grp:true, admin:"z", members:["b","c","d"], at:1}];
// privat: chcfg
await chk("chcfg: eigenes schreiben", o(), () => setDoc(doc(db("a"), "chcfg/a/c/a_b"), {mute:true, hide:{m1:true}}, {merge:true}), true);
await chk("chcfg: eigenes lesen", o(["chcfg/a/c/a_b", {mute:true}]), () => getDoc(doc(db("a"), "chcfg/a/c/a_b")), true);
await chk("chcfg: eigene Liste", o(["chcfg/a/c/a_b", {mute:true}]), () => getDocs(collection(db("a"), "chcfg/a/c")), true);
await chk("chcfg: fremdes lesen (verboten)", o(["chcfg/a/c/a_b", {mute:true}]), () => getDoc(doc(db("b"), "chcfg/a/c/a_b")), false);
await chk("chcfg: fremde Liste (verboten)", o(["chcfg/a/c/a_b", {mute:true}]), () => getDocs(collection(db("b"), "chcfg/a/c")), false);
await chk("chcfg: fremdes schreiben (verboten)", o(), () => setDoc(doc(db("b"), "chcfg/a/c/a_b"), {mute:true}), false);
await chk("chcfg: abgemeldet lesen (verboten)", o(["chcfg/a/c/a_b", {mute:true}]), () => getDoc(doc(env.unauthenticatedContext().firestore(), "chcfg/a/c/a_b")), false);
// alte Felder im Chat-Dokument: nur eigenes Löschen
await chk("Übernahme: eigene mute/clr/del/hide/look löschen", o(CH), () => updateDoc(doc(db("a"), "chats/a_b"), {"mute.a":deleteField(), "clr.a":deleteField(), "del.a":deleteField(), "hide.a":deleteField(), "look.a":deleteField()}), true);
await chk("mute.a setzen (verboten)", o(CH), () => updateDoc(doc(db("a"), "chats/a_b"), {"mute.a":false}), false);
await chk("mute.c neu (verboten)", o(CH), () => updateDoc(doc(db("a"), "chats/a_b"), {"mute.c":true}), false);
await chk("hide.a.m9 ergänzen (verboten)", o(CH), () => updateDoc(doc(db("a"), "chats/a_b"), {"hide.a.m9":true}), false);
await chk("look.a ändern (verboten)", o(CH), () => updateDoc(doc(db("a"), "chats/a_b"), {"look.a":{bg:"wald"}}), false);
await chk("fremdes mute.b löschen (verboten)", o(CH), () => updateDoc(doc(db("a"), "chats/a_b"), {"mute.b":deleteField()}), false);
await chk("fremdes hide.b löschen (verboten)", o(CH), () => updateDoc(doc(db("a"), "chats/a_b"), {"hide.b":deleteField()}), false);
await chk("Chat ohne mute: mute.a anlegen (verboten)", o(["chats/a_b", {members:["a","b"], at:1}]), () => updateDoc(doc(db("a"), "chats/a_b"), {"mute.a":true}), false);
await chk("Neuer Chat mit mute (verboten)", o(...FR), () => setDoc(doc(db("a"), "chats/a_b"), {members:["a","b"], at:1, mute:{a:true}}), false);
await chk("Neuer Chat ohne (Freunde)", o(...FR), () => setDoc(doc(db("a"), "chats/a_b"), {members:["a","b"], at:1}), true);
// gewöhnliche Änderungen gehen weiter
await chk("Senden (last/at/typ) trotz alter Felder", o(CH), () => setDoc(doc(db("a"), "chats/a_b"), {at:2, last:{t:"hi", from:"a", at:2}, typ:{a:0}}, {merge:true}), true);
await chk("Fixieren pin", o(CH), () => updateDoc(doc(db("a"), "chats/a_b"), {pin:null}), true);
await chk("zugestellt dl.a", o(CH), () => updateDoc(doc(db("a"), "chats/a_b"), {"dl.a":3}), true);
await chk("read.a setzen weiter verboten", o(CH), () => updateDoc(doc(db("a"), "chats/a_b"), {"read.a":3}), false);
// Gruppen: Admin-Nachfolge
await chk("Admin a verlässt, b wird Admin", o(G), () => updateDoc(doc(db("a"), "chats/gx1"), {members:["b","c"], admin:"b"}), true);
await chk("Admin a verlässt, macht Fremden x zum Admin (verboten)", o(G), () => updateDoc(doc(db("a"), "chats/gx1"), {members:["b","c"], admin:"x"}), false);
await chk("Admin a verlässt ohne Weitergabe (wie bisher erlaubt; ein Mitglied übernimmt danach)", o(G), () => updateDoc(doc(db("a"), "chats/gx1"), {members:["b","c"], admin:"a"}), true);
await chk("Mitglied b verlässt und macht sich zum Admin (verboten)", o(G), () => updateDoc(doc(db("b"), "chats/gx1"), {members:["a","c"], admin:"c"}), false);
await chk("Mitglied b verlässt (wie bisher)", o(G), () => updateDoc(doc(db("b"), "chats/gx1"), {members:["a","c"]}), true);
await chk("Mitglied b übernimmt Admin, obwohl a noch da (verboten)", o(G), () => updateDoc(doc(db("b"), "chats/gx1"), {admin:"b"}), false);
await chk("Verwaiste Gruppe: Mitglied b übernimmt", o(GO), () => updateDoc(doc(db("b"), "chats/gx2"), {admin:"b"}), true);
await chk("Verwaiste Gruppe: b setzt c als Admin (verboten)", o(GO), () => updateDoc(doc(db("b"), "chats/gx2"), {admin:"c"}), false);
await chk("Verwaiste Gruppe: Nichtmitglied x übernimmt (verboten)", o(GO), () => updateDoc(doc(db("x"), "chats/gx2"), {admin:"x"}), false);
await chk("Reisechat: admin ändern (verboten)", o(["trips/t1", {members:["a","b"], owner:"a"}], ["chats/gtt1", {grp:true, trip:"t1", admin:"z", members:["a","b"], at:1}]), () => updateDoc(doc(db("a"), "chats/gtt1"), {admin:"a"}), false);
await chk("Admin entfernt Mitglied (wie bisher)", o(G), () => updateDoc(doc(db("a"), "chats/gx1"), {members:["a","b"]}), true);
await chk("Gruppe umbenennen (wie bisher)", o(G), () => updateDoc(doc(db("c"), "chats/gx1"), {name:"Neu"}), true);
console.log(R.join("\n")); console.log(R.filter(x => x[0]==="✓").length+"/"+R.length);
await env.cleanup();
