// Storage-Regeln (4), 13.12.2026: Chat-Fotos, Sprachnachrichten, Stories, Empfehlungen (recs/pub), Profilbilder.
// Start: über alle-tests.mjs im Emulator (npm test).
import { initializeTestEnvironment, assertSucceeds, assertFails } from "@firebase/rules-unit-testing";
import fs from "fs";
import { doc, setDoc } from "firebase/firestore";
import { ref, uploadBytes, getBytes, deleteObject, listAll, getDownloadURL, updateMetadata } from "firebase/storage";
// Achtung: clearStorage entfernt im Emulator nicht zuverlässig, was ein Test hochgeladen hat → Erfolgs-Uploads je eigener Pfad.
const env = await initializeTestEnvironment({projectId:"demo-rp",
  firestore:{rules:fs.readFileSync(new URL("../firestore.rules", import.meta.url),"utf8"), host:"127.0.0.1", port:8085},
  storage:{rules:fs.readFileSync(new URL("../storage.rules", import.meta.url),"utf8"), host:"127.0.0.1", port:9199}});
const st = (u) => (u ? env.authenticatedContext(u, {email:u+"@t.de", email_verified:true}) : env.unauthenticatedContext()).storage();
const JPG = new Uint8Array([0xFF,0xD8,0xFF,0xE0,1,2,3,4,0xFF,0xD9]), AUD = new Uint8Array([0,0,0,0x18,0x66,0x74,0x79,0x70,1,2]);
const WEBM = new Uint8Array([0x1A,0x45,0xDF,0xA3,1,2,3,4]);
const J = (by, extra) => ({contentType:"image/jpeg", customMetadata:Object.assign(by ? {by} : {}, extra || {})});
const A = (by, t) => ({contentType:t || "audio/mp4", customMetadata:{by}});
const R = []; let bad = 0;
// docs: Firestore-Dokumente; files: [pfad, bytes, meta]
const chk = async (name, docs, files, p, ok) => {
  await env.clearFirestore(); await env.clearStorage();
  await env.withSecurityRulesDisabled(async c => { for(const [q, v] of docs) await setDoc(doc(c.firestore(), q), v);
    for(const [q, b, m] of files) await uploadBytes(ref(c.storage(), q), b, m); });
  try { await (ok ? assertSucceeds(p()) : assertFails(p())); R.push("✓ "+name); } catch(e){ bad++; R.push("✗ "+name+" "+String(e && e.message || e).slice(0, 160)); }
};
const FR = [["follows/aa_bb", {from:"aa", to:"bb", at:1}], ["follows/bb_aa", {from:"bb", to:"aa", at:1}]];
// ---------- Chat-Fotos ----------
const I2 = "chats/aa_bb/img/i1", IG = "chats/gabc/img/i1", GRP = ["chats/gabc", {members:["aa","cc"], grp:true}];
await chk("Chatfoto: Mitglied lädt JPEG hoch", [], [], () => uploadBytes(ref(st("aa"), I2), JPG, J("aa")), true);
await chk("Chatfoto: Fremder lädt hoch (verboten)", [], [], () => uploadBytes(ref(st("x"), I2), JPG, J("x")), false);
await chk("Chatfoto: ohne by (verboten)", [], [], () => uploadBytes(ref(st("aa"), I2), JPG, J(null)), false);
await chk("Chatfoto: fremdes by (verboten)", [], [], () => uploadBytes(ref(st("aa"), I2), JPG, J("bb")), false);
await chk("Chatfoto: PNG (verboten)", [], [], () => uploadBytes(ref(st("aa"), I2), JPG, {contentType:"image/png", customMetadata:{by:"aa"}}), false);
await chk("Chatfoto: über 2 MB (verboten)", [], [], () => uploadBytes(ref(st("aa"), I2), new Uint8Array(2*1024*1024+1), J("aa")), false);
await chk("Chatfoto: Ton im Bilderordner (verboten)", [], [], () => uploadBytes(ref(st("aa"), I2), AUD, A("aa")), false);
await chk("Chatfoto: blockiert (verboten)", [["blocks/bb_aa", {by:"bb", to:"aa", at:1, name:"x"}]], [], () => uploadBytes(ref(st("aa"), I2), JPG, J("aa")), false);
await chk("Chatfoto: selbst blockiert (verboten)", [["blocks/aa_bb", {by:"aa", to:"bb", at:1, name:"x"}]], [], () => uploadBytes(ref(st("aa"), I2), JPG, J("aa")), false);
await chk("Chatfoto: überschreiben (verboten)", [], [[I2, JPG, J("aa")]], () => uploadBytes(ref(st("aa"), I2), JPG, J("aa")), false);
await chk("Chatfoto: anderes Mitglied liest", [], [[I2, JPG, J("aa")]], () => getBytes(ref(st("bb"), I2)), true);
await chk("Chatfoto: Fremder liest (verboten)", [], [[I2, JPG, J("aa")]], () => getBytes(ref(st("x"), I2)), false);
await chk("Chatfoto: ohne Anmeldung (verboten)", [], [[I2, JPG, J("aa")]], () => getBytes(ref(st(null), I2)), false);
await chk("Chatfoto: Download-Link Fremder (verboten)", [], [[I2, JPG, J("aa")]], () => getDownloadURL(ref(st("x"), I2)), false);
await chk("Chatfoto: auflisten (verboten)", [], [[I2, JPG, J("aa")]], () => listAll(ref(st("aa"), "chats/aa_bb/img")), false);
await chk("Chatfoto: eigenes löschen", [], [[I2, JPG, J("aa")]], () => deleteObject(ref(st("aa"), I2)), true);
await chk("Chatfoto: fremdes löschen (verboten)", [], [[I2, JPG, J("aa")]], () => deleteObject(ref(st("bb"), I2)), false);
await chk("Chatfoto: Gruppe Mitglied lädt hoch", [GRP], [], () => uploadBytes(ref(st("cc"), IG), JPG, J("cc")), true);
await chk("Chatfoto: Gruppe Nicht-Mitglied (verboten)", [GRP], [], () => uploadBytes(ref(st("bb"), IG), JPG, J("bb")), false);
await chk("Chatfoto: Gruppe Mitglied liest", [GRP], [[IG, JPG, J("cc")]], () => getBytes(ref(st("aa"), IG)), true);
await chk("Chatfoto: Gruppe Nicht-Mitglied liest (verboten)", [GRP], [[IG, JPG, J("cc")]], () => getBytes(ref(st("bb"), IG)), false);
await chk("Chat: unbekannter Ordner (verboten)", [], [], () => uploadBytes(ref(st("aa"), "chats/aa_bb/x/i1"), JPG, J("aa")), false);
// ---------- Sprachnachrichten ----------
const V2 = "chats/aa_bb/vo/v1";
await chk("Sprache: audio/mp4 hochladen", [], [], () => uploadBytes(ref(st("aa"), V2), AUD, A("aa")), true);
await chk("Sprache: audio/webm hochladen (App lässt ;codecs weg)", [], [], () => uploadBytes(ref(st("aa"), "chats/aa_bb/vo/v2"), WEBM, A("aa", "audio/webm")), true);
await chk("Sprache: text/html (verboten)", [], [], () => uploadBytes(ref(st("aa"), V2), AUD, A("aa", "text/html")), false);
await chk("Sprache: über 6 MB (verboten)", [], [], () => uploadBytes(ref(st("aa"), V2), new Uint8Array(6*1024*1024+1), A("aa")), false);
await chk("Sprache: Fremder (verboten)", [], [], () => uploadBytes(ref(st("x"), V2), AUD, A("x")), false);
await chk("Sprache: Mitglied liest", [], [[V2, AUD, A("aa")]], () => getBytes(ref(st("bb"), V2)), true);
await chk("Sprache: Fremder liest (verboten)", [], [[V2, AUD, A("aa")]], () => getBytes(ref(st("x"), V2)), false);
await chk("Sprache: Bild im Tonordner (verboten)", [], [], () => uploadBytes(ref(st("aa"), V2), JPG, J("aa")), false);
// ---------- Stories ----------
const S = "stories/aa/s1", fut = () => String(Date.now() + 3600000), past = () => String(Date.now() - 1000);
const SM = (lv, exp, x) => J("aa", Object.assign({lv, exp}, x || {}));
await chk("Story: Besitzer lädt hoch", [], [], () => uploadBytes(ref(st("aa"), S), JPG, SM("f", fut())), true);
await chk("Story: fremder Ordner (verboten)", [], [], () => uploadBytes(ref(st("bb"), S), JPG, J("bb", {lv:"f", exp:fut()})), false);
await chk("Story: Ablauf über 49 h (verboten)", [], [], () => uploadBytes(ref(st("aa"), S), JPG, SM("f", String(Date.now() + 50*3600000))), false);
await chk("Story: falsche Stufe (verboten)", [], [], () => uploadBytes(ref(st("aa"), S), JPG, SM("x", fut())), false);
await chk("Story: ohne Ablauf (verboten)", [], [], () => uploadBytes(ref(st("aa"), S), JPG, J("aa", {lv:"f"})), false);
await chk("Story: Freund liest (f)", FR, [[S, JPG, SM("f", fut())]], () => getBytes(ref(st("bb"), S)), true);
await chk("Story: nur einseitig gefolgt liest f (verboten)", [FR[0]], [[S, JPG, SM("f", fut())]], () => getBytes(ref(st("bb"), S)), false);
await chk("Story: Anfrage offen liest f (verboten)", [["follows/aa_bb", {from:"aa", to:"bb", at:1, st:"req"}], ["follows/bb_aa", {from:"bb", to:"aa", at:1}]], [[S, JPG, SM("f", fut())]], () => getBytes(ref(st("bb"), S)), false);
await chk("Story: Fremder liest (verboten)", [], [[S, JPG, SM("f", fut())]], () => getBytes(ref(st("x"), S)), false);
await chk("Story: abgelaufen, Freund (verboten)", FR, [[S, JPG, SM("f", past())]], () => getBytes(ref(st("bb"), S)), false);
await chk("Story: abgelaufen, Besitzer liest", [], [[S, JPG, SM("f", past())]], () => getBytes(ref(st("aa"), S)), true);
await chk("Story: Abonnent liest (a)", [["subs/aa/by/x", {at:1}]], [[S, JPG, SM("a", fut())]], () => getBytes(ref(st("x"), S)), true);
await chk("Story: Freund liest (a)", FR, [[S, JPG, SM("a", fut())]], () => getBytes(ref(st("bb"), S)), true);
await chk("Story: Abonnent liest f (verboten)", [["subs/aa/by/x", {at:1}]], [[S, JPG, SM("f", fut())]], () => getBytes(ref(st("x"), S)), false);
await chk("Story: Gruppe – Empfänger liest", [], [[S, JPG, SM("g", fut(), {to:"bb,cc"})]], () => getBytes(ref(st("cc"), S)), true);
await chk("Story: Gruppe – andere (verboten)", FR, [[S, JPG, SM("g", fut(), {to:"cc"})]], () => getBytes(ref(st("bb"), S)), false);
await chk("Story: Markierter liest", [], [[S, JPG, SM("f", fut(), {tg:"x,y"})]], () => getBytes(ref(st("y"), S)), true);
await chk("Story: Markierter nach Ablauf (verboten)", [], [[S, JPG, SM("f", past(), {tg:"y"})]], () => getBytes(ref(st("y"), S)), false);
await chk("Story: Teilname zählt nicht (verboten)", [], [[S, JPG, SM("g", fut(), {to:"abc"})]], () => getBytes(ref(st("ab"), S)), false);
await chk("Story: ohne Anmeldung (verboten)", [], [[S, JPG, SM("a", fut())]], () => getBytes(ref(st(null), S)), false);
await chk("Story: Besitzer ändert Metadaten", [], [[S, JPG, SM("f", fut())]], () => updateMetadata(ref(st("aa"), S), {customMetadata:{by:"aa", lv:"f", exp:fut(), tg:""}}), true);
await chk("Story: Freund ändert Metadaten (verboten)", FR, [[S, JPG, SM("f", fut())]], () => updateMetadata(ref(st("bb"), S), {customMetadata:{tg:"bb"}}), false);
await chk("Story: Besitzer löscht", [], [[S, JPG, SM("f", fut())]], () => deleteObject(ref(st("aa"), S)), true);
await chk("Story: Freund löscht (verboten)", FR, [[S, JPG, SM("f", fut())]], () => deleteObject(ref(st("bb"), S)), false);
await chk("Story: auflisten (verboten)", [], [[S, JPG, SM("f", fut())]], () => listAll(ref(st("aa"), "stories/aa")), false);
// ---------- Empfehlungen ----------
const RC = "recs/aa/k1_abc", PB = "pub/aa/k1_abc";
await chk("Empfehlung: Besitzer lädt hoch", [], [], () => uploadBytes(ref(st("aa"), RC), JPG, J()), true);
await chk("Empfehlung: anderer Ordner (verboten)", [], [], () => uploadBytes(ref(st("bb"), RC), JPG, J()), false);
await chk("Empfehlung: PNG (verboten)", [], [], () => uploadBytes(ref(st("aa"), RC), JPG, {contentType:"image/png"}), false);
await chk("Empfehlung: Freund liest", FR, [[RC, JPG, J()]], () => getBytes(ref(st("bb"), RC)), true);
await chk("Empfehlung: einseitig (verboten)", [FR[1]], [[RC, JPG, J()]], () => getBytes(ref(st("bb"), RC)), false);
await chk("Empfehlung: Fremder (verboten)", [], [[RC, JPG, J()]], () => getBytes(ref(st("x"), RC)), false);
await chk("Empfehlung: Freund löscht (verboten)", FR, [[RC, JPG, J()]], () => deleteObject(ref(st("bb"), RC)), false);
await chk("Öffentlich: Angemeldeter liest", [], [[PB, JPG, J()]], () => getBytes(ref(st("x"), PB)), true);
await chk("Öffentlich: ohne Anmeldung (verboten)", [], [[PB, JPG, J()]], () => getBytes(ref(st(null), PB)), false);
await chk("Öffentlich: Fremder schreibt (verboten)", [], [], () => uploadBytes(ref(st("x"), PB), JPG, J()), false);
await chk("Öffentlich: Besitzer löscht", [], [[PB, JPG, J()]], () => deleteObject(ref(st("aa"), PB)), true);
// ---------- Profilbilder ----------
const AV = "profiles/aa/av_1";
await chk("Profilbild: eigenes hochladen", [], [], () => uploadBytes(ref(st("aa"), AV), JPG, J()), true);
await chk("Profilbild: fremdes hochladen (verboten)", [], [], () => uploadBytes(ref(st("bb"), AV), JPG, J()), false);
await chk("Profilbild: Angemeldeter liest", [], [[AV, JPG, J()]], () => getBytes(ref(st("x"), AV)), true);
await chk("Profilbild: Blockierter liest (verboten)", [["blocks/aa_x", {by:"aa", to:"x", at:1, name:"x"}]], [[AV, JPG, J()]], () => getBytes(ref(st("x"), AV)), false);
await chk("Profilbild: ohne Anmeldung (verboten)", [], [[AV, JPG, J()]], () => getBytes(ref(st(null), AV)), false);
await chk("Profilbild: eigenes löschen", [], [[AV, JPG, J()]], () => deleteObject(ref(st("aa"), AV)), true);
await chk("Profilbild: fremdes löschen (verboten)", [], [[AV, JPG, J()]], () => deleteObject(ref(st("x"), AV)), false);
await chk("Sonstiger Ordner (verboten)", [], [], () => uploadBytes(ref(st("aa"), "users/aa/x"), JPG, J()), false);
console.log(R.join("\n")); console.log(bad ? bad+" FEHLER" : "Alle "+R.length+" bestanden");
await env.cleanup(); process.exit(bad ? 1 : 0);
