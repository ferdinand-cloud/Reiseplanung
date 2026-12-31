// (32) Härtung 31.12.2026: Einladungen, Rollen, Kommentare, Chat-Nachrichten, Stories, Namen, Push-Adressen
import { initializeTestEnvironment, assertSucceeds, assertFails } from "@firebase/rules-unit-testing";
import fs from "fs";
import { doc, setDoc, getDoc, updateDoc, deleteDoc, deleteField, arrayUnion, arrayRemove, runTransaction, writeBatch, collection, query, where, getDocs, orderBy, Timestamp } from "firebase/firestore";
const env = await initializeTestEnvironment({projectId:"demo-rp", firestore:{rules:fs.readFileSync(new URL("../firestore.rules", import.meta.url),"utf8"), host:"127.0.0.1", port:8085}});
const db = (u) => env.authenticatedContext(u, {email:u+"@t.de", email_verified:true}).firestore();
const R = []; const chk = async (name, d, p, ok) => { await env.clearFirestore(); await env.withSecurityRulesDisabled(async c => { for(const [k, v] of Object.entries(d)) await setDoc(doc(c.firestore(), k), v); });
  try { await (ok ? assertSucceeds(p()) : assertFails(p())); R.push("✓ "+name); } catch(e){ R.push("✗ "+name+" "+String(e.message).slice(0,150)); } };
const fr = (a, b) => ({["follows/"+a+"_"+b]:{from:a, to:b, at:1, st:"ok"}, ["follows/"+b+"_"+a]:{from:b, to:a, at:1, st:"ok"}});
const T = (x = {}) => ({"trips/t1":{owner:"o", members:["o","m","v"], viewers:["v"], admins:[], invites:["x@t.de","y@t.de"], viewInvites:["x@t.de"], memberEmails:{o:"o@t.de", m:"m@t.de", v:"v@t.de"}, json:"{}", name:"R", updatedAt:1, ...x}});
const t = u => doc(db(u), "trips/t1");
// Einladungen annehmen/ablehnen, wie Web (invAccept/invDecline) und iPhone (ReiseEinladung)
await chk("Beobachter-Einladung annehmen", T(), () => updateDoc(t("x"), {members:arrayUnion("x"), viewers:arrayUnion("x"), invites:arrayRemove("x@t.de"), viewInvites:arrayRemove("x@t.de"), "memberEmails.x":"x@t.de"}), true);
await chk("Mitreisenden-Einladung annehmen", T(), () => updateDoc(t("y"), {members:arrayUnion("y"), invites:arrayRemove("y@t.de"), "memberEmails.y":"y@t.de"}), true);
await chk("Einladung ablehnen", T(), () => updateDoc(t("y"), {invites:arrayRemove("y@t.de")}), true);
await chk("Beobachter-Einladung ablehnen (beide Listen)", T(), () => updateDoc(t("x"), {invites:arrayRemove("x@t.de"), viewInvites:arrayRemove("x@t.de")}), true);
await chk("alte Reise ohne viewInvites: annehmen", {"trips/t1":{owner:"o", members:["o"], invites:["y@t.de"], json:"{}"}}, () => updateDoc(t("y"), {members:arrayUnion("y"), invites:arrayRemove("y@t.de"), "memberEmails.y":"y@t.de"}), true);
await chk("nur aus viewInvites austragen (verboten)", T(), () => updateDoc(t("x"), {viewInvites:arrayRemove("x@t.de")}), false);
await chk("beim Annehmen andere einladen (verboten)", T(), () => updateDoc(t("y"), {members:arrayUnion("y"), invites:["x@t.de","z@t.de"]}), false);
await chk("beim Ablehnen andere einladen (verboten)", T(), () => updateDoc(t("y"), {invites:["x@t.de","z@t.de"]}), false);
await chk("beim Annehmen fremde memberEmails ändern (verboten)", T(), () => updateDoc(t("y"), {members:arrayUnion("y"), invites:arrayRemove("y@t.de"), "memberEmails.o":"z@t.de"}), false);
await chk("verlassen", T(), () => updateDoc(t("v"), {members:arrayRemove("v"), viewers:arrayRemove("v"), "memberEmails.v":deleteField()}), true);
await chk("verlassen und fremde memberEmails ändern (verboten)", T(), () => updateDoc(t("v"), {members:arrayRemove("v"), viewers:arrayRemove("v"), "memberEmails.o":"z"}), false);
// Reise anlegen, Personen aufnehmen
await chk("Reise nur mit mir anlegen", {}, () => setDoc(doc(db("o"), "trips/neu"), {owner:"o", members:["o"], viewers:[], invites:["y@t.de"], json:"{}"}), true);
await chk("Reise mit fremder Person anlegen (verboten)", {}, () => setDoc(doc(db("o"), "trips/neu"), {owner:"o", members:["o","z"], json:"{}"}), false);
await chk("Besitzer nimmt Anfrage an (Beobachter)", {...T(), "vreqs/t1_z":{trip:"t1", owner:"o", from:"z"}}, () => updateDoc(t("o"), {members:arrayUnion("z"), viewers:arrayUnion("z"), "memberEmails.z":"z@t.de"}), true);
await chk("Besitzer nimmt ohne Anfrage auf (verboten)", T(), () => updateDoc(t("o"), {members:arrayUnion("z"), viewers:arrayUnion("z")}), false);
await chk("Besitzer nimmt Anfrage als Mitreisende/n an (verboten)", {...T(), "vreqs/t1_z":{trip:"t1", owner:"o", from:"z"}}, () => updateDoc(t("o"), {members:arrayUnion("z")}), false);
await chk("Besitzer entfernt, macht zum Admin, lädt ein, löscht", T(), async () => { await updateDoc(t("o"), {members:arrayRemove("v"), viewers:arrayRemove("v"), admins:["m"], invites:arrayUnion("q@t.de"), json:"x"}); await updateDoc(t("o"), {deleted:true, json:""}); await deleteDoc(t("o")); }, true);
await chk("Besitzer macht Beobachter zu Mitreisenden", T(), () => updateDoc(t("o"), {viewers:arrayRemove("v")}), true);
// Kommentare
const K = {"trips/t1/comments/c":{by:"o", text:"a", pid:"p", at:1}, "trips/t1/pcomments/d":{by:"o", text:"b", pid:"p", at:1}};
const c = (u, k) => doc(db(u), "trips/t1/"+k);
await chk("Beobachter kommentiert, ändert share, löscht eigenen", T(), async () => { await setDoc(c("v","comments/n"), {by:"v", text:"x", pid:"p", at:1}); await updateDoc(c("v","comments/n"), {share:true}); await deleteDoc(c("v","comments/n")); }, true);
await chk("Kommentar unter fremdem Namen (verboten)", T(), () => setDoc(c("v","comments/n"), {by:"o", text:"x", pid:"p", at:1}), false);
await chk("Mitreisender: Kommentar unter fremdem Namen (verboten)", T(), () => setDoc(c("m","pcomments/n"), {by:"o", text:"x", pid:"p", at:1}), false);
await chk("Beobachter löscht fremden Kommentar (verboten)", {...T(), ...K}, () => deleteDoc(c("v","comments/c")), false);
await chk("fremden Kommentar ändern (verboten)", {...T(), ...K}, () => updateDoc(c("m","comments/c"), {text:"böse"}), false);
await chk("eigenen Kommentar anderen zuschreiben (verboten)", {...T(), ...K}, () => updateDoc(c("o","comments/c"), {by:"m"}), false);
await chk("Mitreisender verschiebt fremden Kommentar ins Private und zurück", {...T(), ...K}, async () => { await setDoc(c("m","pcomments/c"), {by:"o", text:"a", pid:"p", at:1, email:""}); await deleteDoc(c("m","comments/c")); await setDoc(c("m","comments/c"), {by:"o", text:"a", pid:"p", at:1}); await deleteDoc(c("m","pcomments/c")); }, true);
await chk("Verschieben mit geändertem Text (verboten)", {...T(), ...K}, () => setDoc(c("m","pcomments/c"), {by:"o", text:"böse", pid:"p", at:1}), false);
await chk("Konto löschen: E-Mail aus eigenen Kommentaren", {...T(), "trips/t1/comments/e":{by:"v", text:"a", email:"v@t.de"}}, () => updateDoc(c("v","comments/e"), {email:deleteField()}), true);
await chk("Besitzer räumt beim endgültigen Löschen alle Kommentare weg", {...T(), ...K, "trips/t1/comments/e":{by:"v", text:"a"}}, async () => { await deleteDoc(c("o","comments/e")); await deleteDoc(c("o","pcomments/d")); }, true);
await chk("Kennung mit Anführungszeichen (verboten)", T(), () => setDoc(doc(db("v"), "trips", "t1", "comments", "a\" b"), {by:"v", text:"x"}), false);
await chk("Foto mit 21 Markierten anlegen (verboten)", T(), () => setDoc(c("m","photos/f"), {by:"m", st:1, tg:Array.from({length:21}, (_, i) => "u"+i)}), false);
// Chat
const C = (x = {}) => ({"chats/a_b":{members:["a","b"], at:1}, "chats/a_b/msgs/1":{from:"a", at:1, t:"x"}, "chats/a_b/msgs/2":{from:"b", at:2, t:"y"}, ...x});
const m = (u, k) => doc(db(u), "chats/"+k), B = {"blocks/b_a":{by:"b", to:"a", at:1}};
await chk("Absender ändern (verboten)", C(), () => updateDoc(m("a","a_b/msgs/1"), {from:"b"}), false);
await chk("eigene Nachricht: Abstimmung beenden, für alle löschen", C({"chats/a_b/msgs/3":{from:"a", at:3, poll:{q:"?", o:["1"]}}}), async () => { await updateDoc(m("a","a_b/msgs/3"), {"poll.end":true}); await setDoc(m("a","a_b/msgs/1"), {from:"a", at:1, del:true}); }, true);
await chk("reagieren und abstimmen", C(), async () => { await updateDoc(m("a","a_b/msgs/2"), {"rx.a":"❤️"}); await updateDoc(m("a","a_b/msgs/2"), {"pv.a":[0]}); }, true);
await chk("Blockade: alte Nachricht umschreiben (verboten)", C(B), () => updateDoc(m("a","a_b/msgs/1"), {t:"z"}), false);
await chk("Blockade: reagieren (verboten)", C(B), () => updateDoc(m("a","a_b/msgs/2"), {"rx.a":"x"}), false);
await chk("Blockade: eigene Nachricht für alle löschen", C(B), () => setDoc(m("a","a_b/msgs/1"), {from:"a", at:1, del:true}), true);
await chk("Blockade: Einmal-Foto als geöffnet eintragen", C({...B, "chats/a_b/msgs/4":{from:"b", at:1, eo:{id:"4"}}}), () => updateDoc(m("a","a_b/msgs/4"), {"ev.a":5}), true);
const G = {"chats/gx":{grp:true, members:["b","c"], admin:"b", at:1}, "chats/gx/msgs/1":{from:"a", at:1, t:"x"}};
await chk("Gruppe verlassen: alte Nachricht umschreiben (verboten)", G, () => updateDoc(m("a","gx/msgs/1"), {t:"z"}), false);
await chk("Gruppe verlassen: alte Nachricht löschen", G, async () => { await setDoc(m("a","gx/msgs/1"), {from:"a", at:1, del:true}); await deleteDoc(m("a","gx/msgs/1")); }, true);
// Stories, Highlights
const st = {by:"o", lv:"a", exp:Timestamp.fromMillis(Date.now()+3600e3)}, S = {"subs/o/by/x":{at:1}, "stories/o/items/s":st, "stidx/o":{l:[]}, "hls/o/items/1_a":{by:"o", lv:"a"}}, BX = {"blocks/o_x":{by:"o", to:"x", at:1}};
await chk("Abonnent sieht Story, Verzeichnis, Highlights", S, async () => { await getDoc(doc(db("x"),"stories/o/items/s")); await getDoc(doc(db("x"),"stidx/o")); await getDocs(query(collection(db("x"),"hls/o/items"), where("lv","==","a"))); }, true);
await chk("Blockierte: Story (verboten)", {...S, ...BX}, () => getDoc(doc(db("x"),"stories/o/items/s")), false);
await chk("Blockierte: Verzeichnis (verboten)", {...S, ...BX}, () => getDoc(doc(db("x"),"stidx/o")), false);
await chk("Blockierte: Highlights (verboten)", {...S, ...BX}, () => getDocs(query(collection(db("x"),"hls/o/items"), where("lv","==","a"))), false);
await chk("Blockierte: markiert in Story (verboten)", {...BX, "stories/o/items/s":{...st, lv:"f", tg:["x"]}}, () => getDoc(doc(db("x"),"stories/o/items/s")), false);
// Namen
const claim = (u, n, old, d = db(u)) => runTransaction(d, async tx => { const low = n.toLowerCase(), r = doc(d, "usernames/"+low), s = await tx.get(r); if(s.exists() && s.data().uid!==u) throw new Error("taken"); if(!s.exists()) tx.set(r, {uid:u}); if(old && old!==low) tx.delete(doc(d, "usernames/"+old)); tx.set(doc(d, "profiles/"+u), {name:n, nameLower:low}, {merge:true}); });
await chk("Name belegen und wechseln (wie nameClaim)", {}, async () => { await claim("a", "Anna_1"); await claim("a", "Anna.2", "anna_1"); await claim("a", "anna.2", "anna.2"); }, true);
await chk("Profil ändern ohne Name", {"profiles/a":{name:"Alt", nameLower:"alt"}}, async () => { await setDoc(doc(db("a"),"profiles/a"), {creator:true}, {merge:true}); await setDoc(doc(db("a"),"profiles/a"), {pv:{msg:"a"}}, {merge:true}); }, true);
await chk("neues Profil ohne Name (Zustimmung)", {}, () => setDoc(doc(db("a"),"profiles/a"), {tos:"1", tosAt:1}, {merge:true}), true);
await chk("Konto löschen: „Gelöschter Nutzer“", {"profiles/a":{name:"Anna", nameLower:"anna"}, "usernames/anna":{uid:"a"}}, async () => { await deleteDoc(doc(db("a"),"usernames/anna")); await setDoc(doc(db("a"),"profiles/a"), {name:"Gelöschter Nutzer", nameLower:"gelöschter nutzer", deleted:true, at:1}); }, true);
await chk("fremder Name im Profil (verboten)", {"usernames/anna":{uid:"a"}}, () => setDoc(doc(db("x"),"profiles/x"), {name:"Anna", nameLower:"anna"}), false);
await chk("Name ohne Beleg (verboten)", {}, () => setDoc(doc(db("x"),"profiles/x"), {name:"Frei", nameLower:"frei"}), false);
await chk("„Offiziell“ selbst setzen (verboten)", {}, () => setDoc(doc(db("x"),"profiles/x"), {off:true}), false);
await chk("„Beispielkonto“ selbst setzen (verboten)", {}, () => setDoc(doc(db("x"),"profiles/x"), {demo:true}), false);
await chk("Name nur horten, ohne Profil (verboten)", {}, () => setDoc(doc(db("x"),"usernames/frei"), {uid:"x"}), false);
await chk("Verwalter-Name freigeben (verboten)", {"usernames/ferdinand":{uid:"a"}}, () => deleteDoc(doc(db("a"),"usernames/ferdinand")), false);
await chk("Funktionsname belegen (verboten)", {}, () => claim("x", "Support"), false);
// Rest
await chk("Folgen mit eigener E-Mail", {}, () => setDoc(doc(db("a"),"follows/a_b"), {from:"a", to:"b", at:1, st:"req", fromEmail:"a@t.de"}), true);
await chk("Folgen mit fremder E-Mail (verboten)", {}, () => setDoc(doc(db("a"),"follows/a_b"), {from:"a", to:"b", at:1, st:"req", fromEmail:"z@t.de"}), false);
await chk("E-Mail am Folgen nachtragen und wieder löschen", fr("a","b"), async () => { await updateDoc(doc(db("a"),"follows/a_b"), {fromEmail:"a@t.de"}); await updateDoc(doc(db("a"),"follows/a_b"), {fromEmail:deleteField()}); }, true);
await chk("annehmen, obwohl die andere Person ihre E-Mail eingetragen hat", {"follows/a_b":{from:"a", to:"b", at:1, st:"req", fromEmail:"a@t.de"}}, async () => { const d = db("b"), b = writeBatch(d); b.update(doc(d,"follows/a_b"), {st:"ok"}); b.set(doc(d,"follows/b_a"), {from:"b", to:"a", at:1, st:"ok"}); await b.commit(); }, true);
const sub = ep => ({ep, k:{p256dh:"a", auth:"b"}, at:1});
for(const ep of ["https://web.push.apple.com/Qx", "https://fcm.googleapis.com/fcm/send/a:b", "https://updates.push.services.mozilla.com/wpush/v2/g", "https://wns2-par02p.notify.windows.com/w/?token=x"])
  await chk("Push-Adresse "+ep.split("/")[2], {}, () => setDoc(doc(db("a"),"push/a/subs/d"), sub(ep)), true);
for(const ep of ["https://boese.example/x", "https://boese.example/push.apple.com/x", "https://boesepush.apple.com.example/x", "https://push.apple.com@boese.example/x"])
  await chk("Push-Adresse "+ep+" (verboten)", {}, () => setDoc(doc(db("a"),"push/a/subs/d"), sub(ep)), false);
await chk("Ankündigung mit überlangem Namen (verboten)", fr("a","b"), () => setDoc(doc(db("a"),"planIn/b/items/a_p"), {by:"a", byn:"x".repeat(81), pid:"p", z:"y", at:1}), false);
console.log(R.join("\n")); await env.cleanup(); process.exit(R.some(r => r[0]==="✗") ? 1 : 0);
