// Emulator-Test der Regeln für „Reise ankündigen, Tipps sammeln“ (07.12.2026). Aufruf wie die anderen regeln-test-*.mjs:
// firestore.rules = firestore-regeln.txt, Emulator auf 127.0.0.1:8085.
import { initializeTestEnvironment, assertSucceeds, assertFails } from "@firebase/rules-unit-testing";
import fs from "fs";
import { doc, setDoc, updateDoc, getDoc, getDocs, deleteDoc, writeBatch, collection, query, where } from "firebase/firestore";
const env = await initializeTestEnvironment({projectId:"demo-rp", firestore:{rules:fs.readFileSync(new URL("../firestore.rules", import.meta.url),"utf8"), host:"127.0.0.1", port:8085}});
const db = (u) => env.authenticatedContext(u, {email:u+"@t.de"}).firestore();
const seed = async (docs) => { await env.clearFirestore(); await env.withSecurityRulesDisabled(async c => { for(const [p, v] of Object.entries(docs)) await setDoc(doc(c.firestore(), p), v); }); };
const R = []; const chk = async (name, docs, p, ok) => { await seed(docs); try { await (ok ? assertSucceeds(p()) : assertFails(p())); R.push("✓ "+name); } catch(e){ R.push("✗ "+name+" "+e.message.slice(0,200)); } };
const o = (...l) => Object.fromEntries(l);
const FR = (a, b) => [["follows/"+a+"_"+b, {from:a, to:b, at:1, st:"ok"}], ["follows/"+b+"_"+a, {from:b, to:a, at:1, st:"ok"}]];
const fr = o(...FR("me", "a"));
const IN = (by, pid, extra) => Object.assign({by, byn:by, pid, z:"Lissabon", o:[{n:"Lissabon", la:38.7, lo:-9.1, r:30000}], from:"2027-03-12", to:"2027-03-19", msg:"Tipps?", until:"2027-03-19", at:1}, extra||{});
const TIP = (from, extra) => Object.assign({from, fromN:from, pid:"an1", kind:"p", n:"Café", c:"cafe", la:38.7, lo:-9.1, addr:"", rate:"", note:"lecker", at:1, st:""}, extra||{});

// planIn
await chk("planIn: an Freund anlegen", fr, () => setDoc(doc(db("me"), "planIn/a/items/me_an1"), IN("me", "an1")), true);
await chk("planIn: ohne Mitteilung (nt false, Regeln 12)", fr, () => setDoc(doc(db("me"), "planIn/a/items/me_an1"), IN("me", "an1", {nt:false})), true);
await chk("planIn: nt kein Wahrheitswert (verboten)", fr, () => setDoc(doc(db("me"), "planIn/a/items/me_an1"), IN("me", "an1", {nt:"nein"})), false);
await chk("planIn: an Nicht-Freund (verboten)", {}, () => setDoc(doc(db("me"), "planIn/x/items/me_an1"), IN("me", "an1")), false);
await chk("planIn: an eigenen Abonnenten (Creator)", o(["subs/me/by/x", {at:1}]), () => setDoc(doc(db("me"), "planIn/x/items/me_an1"), IN("me", "an1")), true);
await chk("planIn: im Namen anderer (verboten)", fr, () => setDoc(doc(db("me"), "planIn/a/items/b_an1"), IN("b", "an1")), false);
await chk("planIn: falsches Feld (verboten)", fr, () => setDoc(doc(db("me"), "planIn/a/items/me_an1"), IN("me", "an1", {rcp:["a","b"]})), false);
await chk("planIn: Kennung passt nicht zu pid (verboten)", fr, () => setDoc(doc(db("me"), "planIn/a/items/me_an2"), IN("me", "an1")), false);
await chk("planIn: Empfänger liest eigenen Eingang", o(["planIn/a/items/me_an1", IN("me", "an1")]), () => getDocs(collection(db("a"), "planIn/a/items")), true);
await chk("planIn: Dritte lesen (verboten)", o(["planIn/a/items/me_an1", IN("me", "an1")]), () => getDocs(collection(db("b"), "planIn/a/items")), false);
await chk("planIn: Reisender liest Kopie", o(["planIn/a/items/me_an1", IN("me", "an1")]), () => getDoc(doc(db("me"), "planIn/a/items/me_an1")), true);
await chk("planIn: Reisender löscht (auch ohne Freundschaft)", o(["planIn/a/items/me_an1", IN("me", "an1")]), () => deleteDoc(doc(db("me"), "planIn/a/items/me_an1")), true);
await chk("planIn: Reisender löscht nicht vorhandene", {}, () => { const D = db("me"), b = writeBatch(D); b.delete(doc(D, "planIn/a/items/me_an1")); return b.commit(); }, true);
await chk("planIn: Empfänger blendet aus (löscht)", o(["planIn/a/items/me_an1", IN("me", "an1")]), () => deleteDoc(doc(db("a"), "planIn/a/items/me_an1")), true);
await chk("planIn: Dritte löschen (verboten)", o(["planIn/a/items/me_an1", IN("me", "an1")]), () => deleteDoc(doc(db("b"), "planIn/a/items/me_an1")), false);
// planTips
const got = o(["planIn/a/items/me_an1", IN("me", "an1")]);
await chk("planTips: Empfänger schickt Tipp", got, () => setDoc(doc(db("a"), "planTips/me/items/t1"), TIP("a")), true);
await chk("planTips: Text-Tipp", got, () => setDoc(doc(db("a"), "planTips/me/items/t1"), {from:"a", fromN:"a", pid:"an1", kind:"t", note:"Nachtzug nehmen", at:1, st:""}), true);
await chk("planTips: ohne Ankündigung (verboten)", {}, () => setDoc(doc(db("a"), "planTips/me/items/t1"), TIP("a")), false);
await chk("planTips: für andere Ankündigung (verboten)", got, () => setDoc(doc(db("a"), "planTips/me/items/t1"), TIP("a", {pid:"an2"})), false);
await chk("planTips: im Namen anderer (verboten)", got, () => setDoc(doc(db("a"), "planTips/me/items/t1"), TIP("b")), false);
await chk("planTips: schon gemerkt anlegen (verboten)", got, () => setDoc(doc(db("a"), "planTips/me/items/t1"), TIP("a", {st:"m"})), false);
const tips = o(["planTips/me/items/t1", TIP("a")], ["planTips/me/items/t2", TIP("b")]);
await chk("planTips: Reisender liest alle", tips, () => getDocs(collection(db("me"), "planTips/me/items")), true);
await chk("planTips: Absender liest eigene (Abfrage)", tips, () => getDocs(query(collection(db("a"), "planTips/me/items"), where("from", "==", "a"), where("pid", "==", "an1"))), true);
await chk("planTips: Absender liest fremden Tipp (verboten)", tips, () => getDoc(doc(db("a"), "planTips/me/items/t2")), false);
await chk("planTips: Absender liest alle (verboten)", tips, () => getDocs(collection(db("a"), "planTips/me/items")), false);
await chk("planTips: Reisender merkt (st)", tips, () => updateDoc(doc(db("me"), "planTips/me/items/t1"), {st:"m"}), true);
await chk("planTips: Reisender ändert Text (verboten)", tips, () => updateDoc(doc(db("me"), "planTips/me/items/t1"), {note:"x"}), false);
await chk("planTips: Absender ändert st (verboten)", tips, () => updateDoc(doc(db("a"), "planTips/me/items/t1"), {st:"m"}), false);
await chk("planTips: Absender löscht eigenen", tips, () => deleteDoc(doc(db("a"), "planTips/me/items/t1")), true);
await chk("planTips: Dritte löschen (verboten)", tips, () => deleteDoc(doc(db("b"), "planTips/me/items/t1")), false);
// eigene Ankündigung privat
await chk("users/plans: eigene schreiben", {}, () => setDoc(doc(db("me"), "users/me/plans/an1"), {z:"Lissabon", rcp:["a"]}), true);
await chk("users/plans: fremde lesen (verboten)", o(["users/me/plans/an1", {z:"x", rcp:["a"]}]), () => getDoc(doc(db("a"), "users/me/plans/an1")), false);
console.log(R.join("\n")); console.log(R.filter(r => r[0]==="✓").length+" / "+R.length);
await env.cleanup(); process.exit(R.some(r => r[0]==="✗") ? 1 : 0);
