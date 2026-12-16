// Abgleich (acctPush): neue Reise mit privaten Teilen – Reise + priv/data in EINER Transaktion (11.12.2026, „Abgleich fehlgeschlagen“)
import { initializeTestEnvironment, assertSucceeds, assertFails } from "@firebase/rules-unit-testing";
import fs from "fs";
import { doc, setDoc, getDoc, runTransaction } from "firebase/firestore";
const env = await initializeTestEnvironment({projectId:"demo-rp", firestore:{rules:fs.readFileSync(new URL("../firestore.rules", import.meta.url),"utf8"), host:"127.0.0.1", port:8085}});
const db = (u) => env.authenticatedContext(u, {email:u+"@t.de", email_verified:true}).firestore();
const R = []; const chk = async (name, p, ok) => { try { await (ok ? assertSucceeds(p()) : assertFails(p())); R.push("✓ "+name); } catch(e){ R.push("✗ "+name+" "+e.message.slice(0,160)); } };
const neu = (id) => ({json:"{}", deleted:false, updatedAt:1, name:"N", owner:"a", members:["a"], memberEmails:{a:"a@t.de"}, invites:[]});
// so lehnen die Regeln ab – deshalb legt acctPush eine neue Reise erst ohne priv/data an (Fehlerprotokoll 11.12.2026)
await chk("priv/data einer noch nicht angelegten Reise lesen (abgelehnt)", () => getDoc(doc(db("a"), "trips/n1/priv/data")), false);
await chk("neue Reise + priv/data in einer Transaktion (abgelehnt)", () => { const d = db("a"); return runTransaction(d, async tx => {
  const r = doc(d, "trips/n2"), p = doc(d, "trips/n2/priv/data");
  await tx.get(r); tx.set(r, neu(), {merge:true}); tx.set(p, {json:"{}", updatedAt:1}); }); }, false);
await chk("zwei Schritte: erst Reise anlegen, dann priv/data lesen und schreiben", async () => { const d = db("a"), r = doc(d, "trips/n4"), p = doc(d, "trips/n4/priv/data");
  await runTransaction(d, async tx => { await tx.get(r); tx.set(r, neu(), {merge:true}); });
  return runTransaction(d, async tx => { await tx.get(r); await tx.get(p); tx.set(p, {json:"{}", updatedAt:2}); }); }, true);
await chk("Fremde/r liest priv/data einer fremden Reise (verboten)", async () => { await env.withSecurityRulesDisabled(async c => { await setDoc(doc(c.firestore(), "trips/n3"), neu()); }); return getDoc(doc(db("b"), "trips/n3/priv/data")); }, false);
console.log(R.join("\n")); await env.cleanup();
