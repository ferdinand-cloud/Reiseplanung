// (6) Titelbild aus der Mediathek: trips/{reise}/titel/{datei} (nur Titelbild, kein Foto der Reise)
import { initializeTestEnvironment, assertSucceeds, assertFails } from "@firebase/rules-unit-testing";
import fs from "fs";
import { doc, setDoc } from "firebase/firestore";
import { ref, uploadBytes, getBytes, deleteObject } from "firebase/storage";
const env = await initializeTestEnvironment({projectId:"demo-rp",
  firestore:{rules:fs.readFileSync(new URL("../firestore.rules", import.meta.url),"utf8"), host:"127.0.0.1", port:8085},
  storage:{rules:fs.readFileSync(new URL("../storage.rules", import.meta.url),"utf8"), host:"127.0.0.1", port:9199}});
const st = (u) => (u ? env.authenticatedContext(u, {email:u+"@t.de", email_verified:true}) : env.unauthenticatedContext()).storage();
const JPG = new Uint8Array([0xFF,0xD8,0xFF,0xE0,1,2,3,4,0xFF,0xD9]);
const M = (by) => ({contentType:"image/jpeg", customMetadata:{by}});
const P = "trips/t1/titel/0123456789abcdef0123456789abcdef";
const seed = async (file) => { await env.clearFirestore(); await env.clearStorage();
  await env.withSecurityRulesDisabled(async c => { await setDoc(doc(c.firestore(), "trips/t1"), {owner:"own", members:["own","ed","vw"], viewers:["vw"], json:"{}"});
    if(file) await uploadBytes(ref(c.storage(), P), JPG, M("ed")); }); };
const R = []; const chk = async (name, file, p, ok) => { await seed(file); try { await (ok ? assertSucceeds(p()) : assertFails(p())); R.push("✓ "+name); } catch(e){ R.push("✗ "+name+" "+String(e.message).slice(0,200)); } };
await chk("Mitreisende/r lädt Titelbild hoch", false, () => uploadBytes(ref(st("ed"), P), JPG, M("ed")), true);
await chk("Titelbild mit fremdem by (verboten)", false, () => uploadBytes(ref(st("ed"), P), JPG, M("own")), false);
await chk("Beobachter lädt hoch (verboten)", false, () => uploadBytes(ref(st("vw"), P), JPG, M("vw")), false);
await chk("PNG (verboten)", false, () => uploadBytes(ref(st("ed"), P), JPG, {contentType:"image/png", customMetadata:{by:"ed"}}), false);
await chk("Überschreiben (verboten)", true, () => uploadBytes(ref(st("own"), P), JPG, M("own")), false);
await chk("Mitreisende/r liest", true, () => getBytes(ref(st("own"), P)), true);
await chk("Beobachter liest (sieht das Titelbild)", true, () => getBytes(ref(st("vw"), P)), true);
await chk("Fremde/r liest (verboten)", true, () => getBytes(ref(st("x"), P)), false);
await chk("Mitreisende/r löscht", true, () => deleteObject(ref(st("own"), P)), true);
await chk("Beobachter löscht (verboten)", true, () => deleteObject(ref(st("vw"), P)), false);
await chk("Fremde/r lädt hoch (verboten)", false, () => uploadBytes(ref(st("x"), P), JPG, M("x")), false);
await chk("Fremde/r löscht (verboten)", true, () => deleteObject(ref(st("x"), P)), false);
console.log(R.join("\n")); await env.cleanup();
