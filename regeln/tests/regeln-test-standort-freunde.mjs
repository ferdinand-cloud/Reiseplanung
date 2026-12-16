// Regeln (16): Standort mit Freunden teilen – fl/{empfänger}/von/{absender}, flcfg/{uid}
import { initializeTestEnvironment, assertSucceeds, assertFails } from "@firebase/rules-unit-testing";
import fs from "fs";
import { doc, setDoc, getDoc, deleteDoc, collection, getDocs, serverTimestamp, Timestamp } from "firebase/firestore";
const env = await initializeTestEnvironment({projectId:"demo-rp", firestore:{rules:fs.readFileSync(new URL("../firestore.rules", import.meta.url),"utf8"), host:"127.0.0.1", port:8085}});
const db = (u) => env.authenticatedContext(u, {email:u+"@t.de", email_verified:true}).firestore();
const seed = async (docs) => { await env.clearFirestore(); await env.withSecurityRulesDisabled(async c => { for(const [p, v] of Object.entries(docs)) await setDoc(doc(c.firestore(), p), v); }); };
const R = []; const chk = async (name, docs, p, ok) => { await seed(docs); try { await (ok ? assertSucceeds(p()) : assertFails(p())); R.push("✓ "+name); } catch(e){ R.push("✗ "+name+" "+e.message.slice(0,200)); } };
const o = (...l) => Object.fromEntries(l);
const FR = [["follows/a_b", {from:"a", to:"b", st:"ok"}], ["follows/b_a", {from:"b", to:"a", st:"ok"}]];   // a und b befreundet
const ON = (u) => ["flcfg/"+u, {on:true, bis:null}];
const POS = () => ({la:52.52012, lo:13.40495, g:"e", city:"Berlin, Mitte", at:serverTimestamp(), ex:Timestamp.fromMillis(Date.now() + 864e5)});
const CITY = () => ({la:52.5, lo:13.4, g:"c", city:"Berlin", at:serverTimestamp(), ex:Timestamp.fromMillis(Date.now() + 864e5)});
const STORED = {la:52.52, lo:13.4, g:"e", city:"Berlin", at:Timestamp.now(), ex:Timestamp.fromMillis(Date.now() + 864e5)};
// flcfg
await chk("flcfg: eigene schreiben", o(), () => setDoc(doc(db("a"), "flcfg/a"), {on:true, dur:"immer", bis:null, nf:"off", je:{b:"e"}, show:true, hid:{}, at:1}, {merge:true}), true);
await chk("flcfg: eigene lesen", o(ON("a")), () => getDoc(doc(db("a"), "flcfg/a")), true);
await chk("flcfg: fremde lesen (verboten)", o(ON("a")), () => getDoc(doc(db("b"), "flcfg/a")), false);
await chk("flcfg: fremde schreiben (verboten)", o(), () => setDoc(doc(db("b"), "flcfg/a"), {on:true}), false);
await chk("flcfg: unbekanntes Feld (verboten)", o(), () => setDoc(doc(db("a"), "flcfg/a"), {on:true, x:1}), false);
await chk("flcfg: on kein bool (verboten)", o(), () => setDoc(doc(db("a"), "flcfg/a"), {on:"ja"}), false);
// Schreiben in den Briefkasten des Freundes
await chk("fl: Freund schreibt genau (teilt selbst)", o(...FR, ON("a")), () => setDoc(doc(db("a"), "fl/b/von/a"), POS()), true);
await chk("fl: Freund schreibt Stadt gerundet", o(...FR, ON("a")), () => setDoc(doc(db("a"), "fl/b/von/a"), CITY()), true);
await chk("fl: Stadt mit genauen Koordinaten (verboten)", o(...FR, ON("a")), () => setDoc(doc(db("a"), "fl/b/von/a"), {...CITY(), la:52.52012}), false);
await chk("fl: schreiben ohne selbst zu teilen (verboten)", o(...FR), () => setDoc(doc(db("a"), "fl/b/von/a"), POS()), false);
await chk("fl: schreiben mit abgelaufener Dauer (verboten)", o(...FR, ["flcfg/a", {on:true, bis:Timestamp.fromMillis(Date.now() - 1000)}]), () => setDoc(doc(db("a"), "fl/b/von/a"), POS()), false);
await chk("fl: an Nicht-Freund (verboten)", o(ON("a")), () => setDoc(doc(db("a"), "fl/c/von/a"), POS()), false);
await chk("fl: an Abonnent/einseitig (verboten)", o(ON("a"), ["follows/a_c", {from:"a", to:"c", st:"ok"}], ["abos/c", {c:["a"]}]), () => setDoc(doc(db("a"), "fl/c/von/a"), POS()), false);
await chk("fl: Anfrage offen (verboten)", o(ON("a"), ["follows/a_b", {from:"a", to:"b", st:"req"}], ["follows/b_a", {from:"b", to:"a", st:"ok"}]), () => setDoc(doc(db("a"), "fl/b/von/a"), POS()), false);
await chk("fl: blockiert (verboten)", o(...FR, ON("a"), ["blocks/b_a", {at:1}]), () => setDoc(doc(db("a"), "fl/b/von/a"), POS()), false);
await chk("fl: im Namen eines anderen (verboten)", o(...FR, ON("a"), ON("c")), () => setDoc(doc(db("c"), "fl/b/von/a"), POS()), false);
await chk("fl: an sich selbst (verboten)", o(ON("a")), () => setDoc(doc(db("a"), "fl/a/von/a"), POS()), false);
await chk("fl: Zeit gefälscht (verboten)", o(...FR, ON("a")), () => setDoc(doc(db("a"), "fl/b/von/a"), {...POS(), at:Timestamp.fromMillis(Date.now() + 36e5)}), false);
await chk("fl: Ablauf zu lang (verboten)", o(...FR, ON("a")), () => setDoc(doc(db("a"), "fl/b/von/a"), {...POS(), ex:Timestamp.fromMillis(Date.now() + 30*36e5)}), false);
await chk("fl: Zusatzfeld (verboten)", o(...FR, ON("a")), () => setDoc(doc(db("a"), "fl/b/von/a"), {...POS(), hist:[1]}), false);
await chk("fl: g falsch (verboten)", o(...FR, ON("a")), () => setDoc(doc(db("a"), "fl/b/von/a"), {...POS(), g:"x"}), false);
// Lesen: nur Empfänger und nur, wenn er selbst teilt
await chk("fl: Empfänger liest (teilt selbst)", o(...FR, ON("b"), ["fl/b/von/a", STORED]), () => getDoc(doc(db("b"), "fl/b/von/a")), true);
await chk("fl: Empfänger Liste (teilt selbst)", o(...FR, ON("b"), ["fl/b/von/a", STORED]), () => getDocs(collection(db("b"), "fl/b/von")), true);
await chk("fl: Empfänger teilt nicht (verboten)", o(...FR, ["fl/b/von/a", STORED]), () => getDocs(collection(db("b"), "fl/b/von")), false);
await chk("fl: Empfänger teilt aus (on false, verboten)", o(...FR, ["flcfg/b", {on:false}], ["fl/b/von/a", STORED]), () => getDoc(doc(db("b"), "fl/b/von/a")), false);
await chk("fl: Dritter liest (verboten)", o(...FR, ON("c"), ["fl/b/von/a", STORED]), () => getDoc(doc(db("c"), "fl/b/von/a")), false);
await chk("fl: Absender liest Kopie nicht (verboten)", o(...FR, ON("a"), ["fl/b/von/a", STORED]), () => getDoc(doc(db("a"), "fl/b/von/a")), false);
await chk("fl: abgemeldet (verboten)", o(ON("b"), ["fl/b/von/a", STORED]), () => getDoc(doc(env.unauthenticatedContext().firestore(), "fl/b/von/a")), false);
// Löschen
await chk("fl: Absender löscht (auch ohne Freundschaft)", o(["fl/b/von/a", STORED]), () => deleteDoc(doc(db("a"), "fl/b/von/a")), true);
await chk("fl: Empfänger löscht", o(["fl/b/von/a", STORED]), () => deleteDoc(doc(db("b"), "fl/b/von/a")), true);
await chk("fl: Dritter löscht (verboten)", o(["fl/b/von/a", STORED]), () => deleteDoc(doc(db("c"), "fl/b/von/a")), false);
console.log(R.join("\n")); console.log(R.filter(x=>x[0]==="✓").length+"/"+R.length);
await env.cleanup(); process.exit(R.some(x=>x[0]==="✗") ? 1 : 0);
