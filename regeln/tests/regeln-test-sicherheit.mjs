// Regeln (24): Sicherheit – Gruppenchat nur mit eigenen Freunden anlegen (kein Blockieren), Reise-Einladung nur mit bestätigter E-Mail
import { initializeTestEnvironment, assertSucceeds, assertFails } from "@firebase/rules-unit-testing";
import fs from "fs";
import { doc, setDoc, getDoc, updateDoc, collection, getDocs, query, where, arrayUnion, arrayRemove } from "firebase/firestore";
const env = await initializeTestEnvironment({projectId:"demo-rp", firestore:{rules:fs.readFileSync(new URL("../firestore.rules", import.meta.url),"utf8"), host:"127.0.0.1", port:8085}});
const db = (u, ok = true) => env.authenticatedContext(u, {email:u+"@t.de", email_verified:ok}).firestore();
const dbOhne = (u) => env.authenticatedContext(u, {email:u+"@t.de"}).firestore(); // Token ganz ohne email_verified
const seed = async (docs) => { await env.clearFirestore(); await env.withSecurityRulesDisabled(async c => { for(const [p, v] of Object.entries(docs)) await setDoc(doc(c.firestore(), p), v); }); };
const R = []; const chk = async (name, docs, p, ok) => { await seed(docs); try { await (ok ? assertSucceeds(p()) : assertFails(p())); R.push("✓ "+name); } catch(e){ R.push("✗ "+name+" "+e.message.slice(0,200)); } };
const o = (...l) => Object.fromEntries(l);
const F1 = (a, b, st = "ok") => [ "follows/"+a+"_"+b, {from:a, to:b, at:1, st} ];
const FF = (a, b) => [F1(a, b), F1(b, a)];
const BL = (a, b) => [ "blocks/"+a+"_"+b, {at:1} ];
// a ist mit b, c, d, e befreundet; x ist fremd
const FREUNDE = [...FF("a","b"), ...FF("a","c"), ...FF("a","d"), ...FF("a","e")];
const grp = (m, extra = {}) => Object.assign({grp:true, name:"", admin:"a", members:m, names:{}, at:1, last:{t:"Gruppe erstellt", from:"a", at:1, place:"", ph:false}}, extra);
const G3 = ["chats/gx1", grp(["a","b","c"])];

// ---------- Gruppe anlegen ----------
await chk("Gruppe mit 2 Freunden anlegen", o(...FREUNDE), () => setDoc(doc(db("a"), "chats/gx1"), grp(["a","b","c"])), true);
await chk("Reihenfolge egal (ich nicht vorne)", o(...FREUNDE), () => setDoc(doc(db("a"), "chats/gx1"), grp(["b","a","c"])), true);
await chk("Gruppe mit Fremdem x (verboten)", o(...FREUNDE), () => setDoc(doc(db("a"), "chats/gx1"), grp(["a","b","x"])), false);
await chk("Gruppe nur mit Fremden (verboten)", o(), () => setDoc(doc(db("a"), "chats/gx1"), grp(["a","x","y"])), false);
await chk("Nur ich folge b, b nicht mir (verboten)", o(...FF("a","c"), F1("a","b")), () => setDoc(doc(db("a"), "chats/gx1"), grp(["a","b","c"])), false);
await chk("Offene Anfrage an b zählt nicht (verboten)", o(...FF("a","c"), F1("a","b","req"), F1("b","a")), () => setDoc(doc(db("a"), "chats/gx1"), grp(["a","b","c"])), false);
await chk("Freund b hat mich blockiert (verboten)", o(...FREUNDE, BL("b","a")), () => setDoc(doc(db("a"), "chats/gx1"), grp(["a","b","c"])), false);
await chk("Ich habe Freund c blockiert (verboten)", o(...FREUNDE, BL("a","c")), () => setDoc(doc(db("a"), "chats/gx1"), grp(["a","b","c"])), false);
await chk("Gleich 4 Freunde auf einmal (verboten, einzeln hinzufügen)", o(...FREUNDE), () => setDoc(doc(db("a"), "chats/gx1"), grp(["a","b","c","d"])), false);
await chk("Doppelter Eintrag [a,b,b] (verboten)", o(...FREUNDE), () => setDoc(doc(db("a"), "chats/gx1"), grp(["a","b","b"])), false);
await chk("Nur 1 Freund (verboten)", o(...FREUNDE), () => setDoc(doc(db("a"), "chats/gx1"), grp(["a","b"])), false);
await chk("Ohne mich (verboten)", o(...FREUNDE, ...FF("b","c"), ...FF("b","d")), () => setDoc(doc(db("a"), "chats/gx1"), grp(["b","c","d"])), false);
await chk("Für andere als Admin (verboten)", o(...FREUNDE), () => setDoc(doc(db("a"), "chats/gx1"), grp(["a","b","c"], {admin:"b"})), false);
await chk("Reisechat-Kennung gt… gilt nicht als Gruppe (verboten ohne Reise)", o(...FREUNDE), () => setDoc(doc(db("a"), "chats/gtx1"), grp(["a","b","c"])), false);

// ---------- weitere Freunde einzeln hinzufügen (wie Web-App chGrpCreate / chGrpAddU) ----------
await chk("Admin fügt Freund d hinzu", o(...FREUNDE, G3), () => updateDoc(doc(db("a"), "chats/gx1"), {members:["a","b","c","d"], "names.d":"D"}), true);
await chk("Admin fügt Freund d per arrayUnion hinzu", o(...FREUNDE, G3), () => updateDoc(doc(db("a"), "chats/gx1"), {members:arrayUnion("d")}), true);
await chk("Admin fügt Fremden x hinzu (verboten)", o(...FREUNDE, G3), () => updateDoc(doc(db("a"), "chats/gx1"), {members:["a","b","c","x"]}), false);
await chk("Admin fügt Freund d hinzu, der ihn blockiert hat (verboten)", o(...FREUNDE, G3, BL("d","a")), () => updateDoc(doc(db("a"), "chats/gx1"), {members:["a","b","c","d"]}), false);
await chk("Admin fügt Freund d hinzu, den er blockiert hat (verboten)", o(...FREUNDE, G3, BL("a","d")), () => updateDoc(doc(db("a"), "chats/gx1"), {members:["a","b","c","d"]}), false);
await chk("Admin fügt 2 auf einmal hinzu (verboten)", o(...FREUNDE, G3), () => updateDoc(doc(db("a"), "chats/gx1"), {members:["a","b","c","d","e"]}), false);
await chk("Mitglied b (nicht Admin) fügt hinzu (verboten)", o(...FREUNDE, ...FF("b","d"), G3), () => updateDoc(doc(db("b"), "chats/gx1"), {members:["a","b","c","d"]}), false);
// ganzer Ablauf: Gruppe mit 4 Freunden = anlegen mit 2, dann 2 einzeln
await seed(o(...FREUNDE));
try {
  const a = db("a"), r = doc(a, "chats/gx9");
  await assertSucceeds(setDoc(r, grp(["a","b","c"], {names:{a:"A", b:"B", c:"C"}})));
  await assertSucceeds(updateDoc(r, {members:["a","b","c","d"], "names.d":"D"}));
  await assertSucceeds(updateDoc(r, {members:["a","b","c","d","e"], "names.e":"E"}));
  await assertSucceeds(setDoc(doc(a, "chats/gx9/msgs/m1"), {from:"a", t:"", at:1, sys:{k:"new", n:"Gruppe"}}));
  const d = (await getDoc(r)).data(); if(d.members.length !== 5) throw new Error("members "+d.members.length);
  R.push("✓ Ablauf: Gruppe mit 4 Freunden (anlegen mit 2, dann einzeln)");
} catch(e){ R.push("✗ Ablauf: Gruppe mit 4 Freunden "+e.message.slice(0,200)); }

// ---------- Reise-Einladung nur mit bestätigter E-Mail ----------
const TRIP = ["trips/t1", {owner:"o", members:["o"], invites:["x@t.de"], viewInvites:[], memberEmails:{o:"o@t.de"}, json:"{}"}];
const annehmen = (d) => updateDoc(doc(d, "trips/t1"), {members:arrayUnion("x"), invites:arrayRemove("x@t.de"), "memberEmails.x":"x@t.de"});
await chk("Einladung lesen, E-Mail bestätigt", o(TRIP), () => getDoc(doc(db("x"), "trips/t1")), true);
await chk("Einladung lesen, E-Mail unbestätigt (verboten)", o(TRIP), () => getDoc(doc(db("x", false), "trips/t1")), false);
await chk("Einladung lesen, Token ohne email_verified (verboten)", o(TRIP), () => getDoc(doc(dbOhne("x"), "trips/t1")), false);
await chk("Einladungen abfragen, bestätigt", o(TRIP), () => getDocs(query(collection(db("x"), "trips"), where("invites", "array-contains", "x@t.de"))), true);
await chk("Einladungen abfragen, unbestätigt (verboten)", o(TRIP), () => getDocs(query(collection(db("x", false), "trips"), where("invites", "array-contains", "x@t.de"))), false);
await chk("Einladung annehmen, bestätigt", o(TRIP), () => annehmen(db("x")), true);
await chk("Einladung annehmen, unbestätigt (verboten)", o(TRIP), () => annehmen(db("x", false)), false);
await chk("Einladung annehmen, Token ohne email_verified (verboten)", o(TRIP), () => annehmen(dbOhne("x")), false);
await chk("Einladung ablehnen, bestätigt", o(TRIP), () => updateDoc(doc(db("x"), "trips/t1"), {invites:arrayRemove("x@t.de")}), true);
await chk("Einladung ablehnen, unbestätigt (verboten)", o(TRIP), () => updateDoc(doc(db("x", false), "trips/t1"), {invites:arrayRemove("x@t.de")}), false);
await chk("Mitglied liest Reise weiter ohne email_verified", o(TRIP), () => getDoc(doc(dbOhne("o"), "trips/t1")), true);

console.log(R.join("\n")); console.log(R.filter(x => x[0]==="✓").length+"/"+R.length);
await env.cleanup();
