// (26) Abrechnung je Reise: trips/{reise}/kosten/{id} und kosten/_cfg
import { initializeTestEnvironment, assertSucceeds, assertFails } from "@firebase/rules-unit-testing";
import fs from "fs";
import { doc, setDoc, updateDoc, getDoc, deleteDoc, deleteField, getDocs, collection } from "firebase/firestore";
const env = await initializeTestEnvironment({projectId:"demo-rp", firestore:{rules:fs.readFileSync(new URL("../firestore.rules", import.meta.url),"utf8"), host:"127.0.0.1", port:8085}});
const trip = {owner:"own", members:["own","adm","mem","mem2","vw"], viewers:["vw"], admins:["adm"], memberEmails:{}, invites:[], json:"{}"};
const A = {art:"a", t:"Abendessen", b:8400, w:"USD", p:"mem", s:{mem:2700, own:3000, mem2:2700}, m:"b", v:{own:3000}, d:1, tag:3, cat:"essen", cr:"mem", at:1};
const Z = {art:"z", b:9610, w:"EUR", p:"mem2", an:"own", d:2, cr:"mem2", at:2};
const CFG = {kw:"EUR", ku:{USD:0.9208}, g:{g_tom:{n:"Tom"}}, pp:{own:"ferdi"}};
const reset = async (o={}) => { await env.clearFirestore(); await env.withSecurityRulesDisabled(async c => {
  const f = c.firestore(); await setDoc(doc(f, "trips/t1"), trip);
  await setDoc(doc(f, "trips/t1/kosten/k1"), A); await setDoc(doc(f, "trips/t1/kosten/z1"), Z);
  await setDoc(doc(f, "trips/t1/kosten/_cfg"), Object.assign({}, CFG, o.zu ? {zu:true, zuBy:"adm", zuAt:5} : {}));
}); };
const db = (u) => env.authenticatedContext(u, {email:u+"@t.de", email_verified:true}).firestore();
const K = (u, id) => doc(db(u), "trips/t1/kosten/"+id);
const R = []; const chk = async (name, o, p, ok) => { await reset(o); try { await (ok ? assertSucceeds(p()) : assertFails(p())); R.push("✓ "+name); } catch(e){ R.push("✗ "+name+" "+e.message.slice(0,160)); } };
const neu = (cr, x={}) => Object.assign({}, A, {cr}, x);

// Lesen
await chk("Mitreisende/r liest Ausgabe", {}, () => getDoc(K("mem2","k1")), true);
await chk("Mitreisende/r listet Abrechnung", {}, () => getDocs(collection(db("mem2"), "trips/t1/kosten")), true);
await chk("Beobachter liest (verboten)", {}, () => getDoc(K("vw","k1")), false);
await chk("Beobachter listet (verboten)", {}, () => getDocs(collection(db("vw"), "trips/t1/kosten")), false);
await chk("Fremde/r liest (verboten)", {}, () => getDoc(K("x","k1")), false);
// Anlegen
await chk("Ausgabe anlegen", {}, () => setDoc(K("mem2","k2"), neu("mem2")), true);
await chk("Ausgabe mit Gast als Zahler", {}, () => setDoc(K("mem2","k2"), neu("mem2", {p:"g_tom", s:{g_tom:4200, mem2:4200}})), true);
await chk("Zahlung anlegen", {}, () => setDoc(K("mem","z2"), Object.assign({}, Z, {cr:"mem"})), true);
await chk("fremder Ersteller (verboten)", {}, () => setDoc(K("mem2","k2"), neu("mem")), false);
await chk("Beobachter legt an (verboten)", {}, () => setDoc(K("vw","k2"), neu("vw")), false);
await chk("Betrag in Euro statt Cent (verboten)", {}, () => setDoc(K("mem","k2"), neu("mem", {b:84.5})), false);
await chk("Betrag 0 (verboten)", {}, () => setDoc(K("mem","k2"), neu("mem", {b:0})), false);
await chk("Währung falsch (verboten)", {}, () => setDoc(K("mem","k2"), neu("mem", {w:"usd"})), false);
await chk("unbekannte Art der Aufteilung (verboten)", {}, () => setDoc(K("mem","k2"), neu("mem", {m:"x"})), false);
await chk("fremdes Feld (verboten)", {}, () => setDoc(K("mem","k2"), neu("mem", {hack:1})), false);
await chk("ohne Anteile (verboten)", {}, () => setDoc(K("mem","k2"), neu("mem", {s:{}})), false);
await chk("6 Belege (verboten)", {}, () => setDoc(K("mem","k2"), neu("mem", {bel:["a","b","c","d","e","f"]})), false);
await chk("Zahlung an sich selbst (verboten)", {}, () => setDoc(K("mem","z2"), Object.assign({}, Z, {cr:"mem", an:"mem2"}) && Object.assign({}, Z, {cr:"mem", p:"own", an:"own"})), false);
// Ändern / Löschen
await chk("Ersteller ändert", {}, () => updateDoc(K("mem","k1"), {t:"Katz's Deli", ed:3, edBy:"mem"}), true);
await chk("Admin ändert fremde Ausgabe", {}, () => updateDoc(K("adm","k1"), {b:9000, ed:3, edBy:"adm"}), true);
await chk("Besitzer ändert fremde Ausgabe", {}, () => updateDoc(K("own","k1"), {b:9000}), true);
await chk("andere/r Mitreisende/r ändert (verboten)", {}, () => updateDoc(K("mem2","k1"), {b:1}), false);
await chk("Ersteller umschreiben (verboten)", {}, () => updateDoc(K("adm","k1"), {cr:"adm"}), false);
await chk("Ersteller löscht", {}, () => deleteDoc(K("mem","k1")), true);
await chk("Admin löscht fremde", {}, () => deleteDoc(K("adm","k1")), true);
await chk("andere/r Mitreisende/r löscht (verboten)", {}, () => deleteDoc(K("mem2","k1")), false);
await chk("Ersteller löscht eigene Zahlung", {}, () => deleteDoc(K("mem2","z1")), true);
// Einstellungen
await chk("Reisewährung und Kurs setzen", {}, () => updateDoc(K("mem","_cfg"), {ku:{USD:0.93, GBP:1.17}}), true);
await chk("Gast anlegen", {}, () => updateDoc(K("mem","_cfg"), {"g.g_ana":{n:"Ana"}}), true);
await chk("eigenen PayPal-Namen setzen", {}, () => updateDoc(K("mem","_cfg"), {"pp.mem":"jonas"}), true);
await chk("fremden PayPal-Namen setzen (verboten)", {}, () => updateDoc(K("mem","_cfg"), {"pp.own":"hack"}), false);
await chk("Admin setzt fremden PayPal-Namen (verboten)", {}, () => updateDoc(K("adm","_cfg"), {"pp.own":"hack"}), false);
await chk("Mitreisende/r schließt ab (verboten)", {}, () => updateDoc(K("mem","_cfg"), {zu:true, zuBy:"mem", zuAt:9}), false);
await chk("Admin schließt ab", {}, () => updateDoc(K("adm","_cfg"), {zu:true, zuBy:"adm", zuAt:9}), true);
await chk("Besitzer schließt ab", {}, () => updateDoc(K("own","_cfg"), {zu:true, zuBy:"own", zuAt:9}), true);
await chk("Beobachter ändert Einstellungen (verboten)", {}, () => updateDoc(K("vw","_cfg"), {kw:"USD"}), false);
await chk("Einstellungen anlegen", {}, async () => { await env.withSecurityRulesDisabled(c => deleteDoc(doc(c.firestore(), "trips/t1/kosten/_cfg"))); return setDoc(K("mem","_cfg"), {kw:"EUR", ku:{}, pp:{mem:"j"}}); }, true);
await chk("Einstellungen gleich abgeschlossen anlegen (verboten)", {}, async () => { await env.withSecurityRulesDisabled(c => deleteDoc(doc(c.firestore(), "trips/t1/kosten/_cfg"))); return setDoc(K("mem","_cfg"), {kw:"EUR", zu:true}); }, false);
// Abgeschlossen
await chk("abgeschlossen: neue Ausgabe (verboten)", {zu:true}, () => setDoc(K("mem","k2"), neu("mem")), false);
await chk("abgeschlossen: ändern (verboten)", {zu:true}, () => updateDoc(K("mem","k1"), {t:"x"}), false);
await chk("abgeschlossen: Admin ändert Ausgabe (verboten)", {zu:true}, () => updateDoc(K("adm","k1"), {t:"x"}), false);
await chk("abgeschlossen: löschen (verboten)", {zu:true}, () => deleteDoc(K("mem","k1")), false);
await chk("abgeschlossen: Kurs ändern (verboten)", {zu:true}, () => updateDoc(K("mem","_cfg"), {ku:{USD:1}}), false);
await chk("abgeschlossen: eigener PayPal-Name geht", {zu:true}, () => updateDoc(K("mem","_cfg"), {"pp.mem":"jonas"}), true);
await chk("abgeschlossen: Admin öffnet wieder", {zu:true}, () => updateDoc(K("adm","_cfg"), {zu:false, zuBy:deleteField(), zuAt:deleteField()}), true);
await chk("abgeschlossen: Mitreisende/r öffnet (verboten)", {zu:true}, () => updateDoc(K("mem","_cfg"), {zu:false}), false);
await chk("abgeschlossen: Besitzer räumt beim Reise-Löschen auf", {zu:true}, () => deleteDoc(K("own","k1")), true);
console.log(R.join("\n")); await env.cleanup();
