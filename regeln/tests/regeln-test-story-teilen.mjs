// Story teilen (25.12.2026): derselbe Ablauf wie stPost (Web) und StorySenden (iPhone), Schritt für Schritt gegen beide Regeln.
// Kennung steht vor dem Hochladen fest; ein zweiter Versuch mit derselben Kennung ist erlaubt und legt nichts doppelt an.
import { initializeTestEnvironment } from "@firebase/rules-unit-testing";
import fs from "fs";
import { doc, setDoc, getDoc, getDocFromServer, getDocs, collection, runTransaction, Timestamp } from "firebase/firestore";
import { ref, uploadBytes, getBytes, getMetadata } from "firebase/storage";
const env = await initializeTestEnvironment({projectId:"demo-rp",
  firestore:{rules:fs.readFileSync(new URL("../firestore.rules", import.meta.url),"utf8"), host:"127.0.0.1", port:8085},
  storage:{rules:fs.readFileSync(new URL("../storage.rules", import.meta.url),"utf8"), host:"127.0.0.1", port:9199}});
const ctx = {}, C = u => ctx[u] || (ctx[u] = env.authenticatedContext(u)), db = u => C(u).firestore(), st = u => C(u).storage();
const JPG = new Uint8Array([0xFF,0xD8,0xFF,0xE0,1,2,3,4,0xFF,0xD9]);
const R = []; let bad = 0;
const t = async (name, fn) => { try { const v = await fn(); if(v === false) throw new Error("Ergebnis falsch"); R.push("✓ "+name); } catch(e){ bad++; R.push("✗ "+name+" "+String(e && (e.code || e.message) || e).slice(0, 200)); } };
const nein = async p => { try { await p; } catch(e){ return /denied|unauthorized/i.test(String(e.code)); } return false; };

// ein Versuch wie in der App; bis = "datei" bricht nach dem Hochladen der Datei ab (Funkloch)
const teilen = async (ich, a, bis) => {
  const s = doc(db(ich), "stories", ich, "items", a.sid), idx = doc(db(ich), "stidx", ich), exp = a.um + 48*3600000;
  if((await getDocFromServer(s)).exists()) return "schon da";
  const m = {by:ich, lv:a.lv, exp:String(exp)}; if(a.to) m.to = a.to.join(","); if(a.tg) m.tg = a.tg.join(",");
  await uploadBytes(ref(st(ich), "stories/"+ich+"/"+a.sid), JPG, {contentType:"image/jpeg", customMetadata:m});
  if(bis==="datei") return "abgebrochen";
  await runTransaction(db(ich), async tx => {
    if((await tx.get(s)).exists()) return;
    const l = (((await tx.get(idx)).data() || {}).l || []).filter(e => e.exp.toMillis() > a.um && e.s !== a.sid);
    const d = {by:ich, lv:a.lv, at:a.um, tx:"Abendlicht", exp:Timestamp.fromMillis(exp), th:"data:image/jpeg;base64,AA", tr:"Testreise", name:"Aa", st:1,
      pl:{n:"Brooklyn Bridge", c:"sight", la:40.7, lo:-73.9, addr:""}};
    if(a.to) d.to = a.to; if(a.tg) d.tg = a.tg; if(a.fw===false) d.fw = false; if(a.cf) d.cf = true; if(a.rp) d.rp = a.rp;
    tx.set(s, d); tx.set(idx, {l:l.concat([{s:a.sid, exp:Timestamp.fromMillis(exp), lv:a.lv}])});
  });
  for(const u of a.tg || []) await setDoc(doc(db(ich), "tagIn", u, "items", "s_"+ich+"_"+a.sid), {k:"s", t:ich, p:a.sid, by:ich, byn:"Aa", pl:"Brooklyn Bridge", at:a.um, sh:false});
  return "geteilt";
};
const sid = () => { const z = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"; return Array.from({length:20}, () => z[Math.floor(Math.random()*z.length)]).join(""); };
const F = Array.from({length:20}, (_, i) => "f"+i);
await env.clearFirestore();
await env.withSecurityRulesDisabled(async c => { for(const u of ["bb"].concat(F)){ await setDoc(doc(c.firestore(), "follows/aa_"+u), {from:"aa", to:u, at:1}); await setDoc(doc(c.firestore(), "follows/"+u+"_aa"), {from:u, to:"aa", at:1}); } });
const zahl = async () => (await getDocs(collection(db("aa"), "stories/aa/items"))).size, verz = async () => (await getDoc(doc(db("aa"), "stidx/aa"))).data().l.map(e => e.s);

const A = {sid:sid(), um:Date.now(), lv:"f"};
await t("Story teilen: Kennung vorab prüfen, Datei, Transaktion", async () => await teilen("aa", A)==="geteilt");
await t("Freund lädt Story und Bild", async () => (await getDoc(doc(db("bb"), "stories/aa/items/"+A.sid))).exists() && (await getBytes(ref(st("bb"), "stories/aa/"+A.sid))).byteLength===JPG.length);
await t("Fremder sieht weder Story noch Bild", async () => await nein(getDoc(doc(db("x"), "stories/aa/items/"+A.sid))) && await nein(getBytes(ref(st("x"), "stories/aa/"+A.sid))));
await t("zweiter Versuch nach verlorener Antwort: keine zweite Story", async () => await teilen("aa", A)==="schon da" && await zahl()===1 && (await verz()).join()===A.sid);
const B = {sid:sid(), um:Date.now(), lv:"f"};
await t("Funkloch nach der Datei, erneuter Versuch überschreibt sie (neue Laufzeit)", async () => { if(await teilen("aa", B, "datei")!=="abgebrochen") return false; B.um += 5000; if(await teilen("aa", B)!=="geteilt") return false;
  return (await getMetadata(ref(st("aa"), "stories/aa/"+B.sid))).customMetadata.exp===String(B.um + 48*3600000) && await zahl()===2 && (await verz()).join()===[A.sid, B.sid].join(); });
const D = {sid:sid(), um:Date.now(), lv:"f"};
await t("zwei Versuche gleichzeitig: genau eine Story, ein Eintrag im Verzeichnis", async () => { await Promise.all([teilen("aa", D), teilen("aa", D)]); return await zahl()===3 && (await verz()).filter(x => x===D.sid).length===1; });
await t("Gruppe (enge Freunde), Teilen aus", async () => await teilen("aa", {sid:sid(), um:Date.now(), lv:"g", to:["bb"], cf:true, fw:false})==="geteilt");
await t("Freunde und Abonnenten", async () => await teilen("aa", {sid:sid(), um:Date.now(), lv:"a"})==="geteilt");
await t("20 Personen markiert", async () => await teilen("aa", {sid:sid(), um:Date.now(), lv:"f", tg:F})==="geteilt");
await t("Story von aa in eigener Story teilen (rp)", async () => await teilen("bb", {sid:sid(), um:Date.now(), lv:"f", fw:false, rp:{o:"aa", s:A.sid, n:"Aa"}})==="geteilt");
await t("fremder Ordner bleibt gesperrt", async () => await nein(uploadBytes(ref(st("x"), "stories/aa/"+A.sid), JPG, {contentType:"image/jpeg", customMetadata:{by:"x", lv:"f", exp:String(Date.now()+1000)}})));
console.log(R.join("\n")); console.log(bad ? bad+" FEHLER" : "Alle "+R.length+" Tests bestanden");
await env.cleanup(); process.exit(bad ? 1 : 0);
