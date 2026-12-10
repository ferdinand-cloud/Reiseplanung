// Altlasten und Datenbestand NUR LESEND prüfen (Plan „Backend für native App“, Schritt 2, 10.12.2026).
//   node pruefen.mjs
// Schreibt nichts, löscht nichts. Ausgabe sind nur Zahlen, Größen und Feldnamen – keine Inhalte, Namen oder Kennungen von Personen.
// Läuft als GitHub Action „Firebase Functions“ › altlasten-pruefen (schlüssellose Anmeldung, Freigabe durch Ferdinand).
import { initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import fs from "node:fs";

const PROJ = process.env.PROJEKT || "reiseplan-849ef";
initializeApp({ projectId: PROJ });
const db = getFirestore();

// Sammlungen auf oberster Ebene laut docs/DATENMODELL.md
const BEKANNT = ["trips", "vlinks", "vreqs", "profiles", "usernames", "follows", "blocks", "abos", "subs", "pres", "friendReqs",
  "chats", "chread", "chcfg", "recs", "pub", "spots", "reports", "hls", "stidx", "stories", "planIn", "planTips",
  "flcfg", "fl", "push", "users", "config", "srv", "errors", "feedback", "fmig"];
const kb = (n) => (n / 1024).toFixed(0) + " KB";
const mb = (n) => (n / 1048576).toFixed(1) + " MB";
const len = (v) => (typeof v === "string" ? v.length : 0);
const isB64 = (v) => typeof v === "string" && v.startsWith("data:");
const out = [];
const zeile = (s) => { out.push(s); console.log(s); };

// alle Dokumente einer Abfrage seitenweise
async function* alle(q, page = 200){
  let last = null;
  for(;;){
    let qq = q.orderBy("__name__").limit(page);
    if(last) qq = qq.startAfter(last);
    const qs = await qq.get();
    if(qs.empty) return;
    last = qs.docs[qs.docs.length - 1];
    for(const d of qs.docs) yield d;
  }
}
const anzahl = async (q) => (await q.count().get()).data().count;
const unterTop = (d, top) => { const p = d.ref.parent.parent; return p && p.parent.id === top && !p.parent.parent; };

// 1) Sammlungen auf oberster Ebene
const roots = (await db.listCollections()).map((c) => c.id).sort();
zeile("## Sammlungen auf oberster Ebene");
for(const r of roots) zeile(`- ${r}: ${await anzahl(db.collection(r))} Dokumente${BEKANNT.includes(r) ? "" : " · **nicht im Datenmodell**"}`);
const fehlen = BEKANNT.filter((r) => !roots.includes(r));
if(fehlen.length) zeile(`- leer/nicht vorhanden: ${fehlen.join(", ")}`);

// 2) Bekannte Altlasten
zeile("\n## Altlasten");
zeile(`- friendReqs (alte Freundschaftsanfragen): ${roots.includes("friendReqs") ? await anzahl(db.collection("friendReqs")) : 0}`);
zeile(`- fmig (Merker der Umwandlung): ${roots.includes("fmig") ? await anzahl(db.collection("fmig")) : 0}`);
let folMig = 0, folAll = 0;
for await (const d of alle(db.collection("follows"))){ folAll++; if("mig" in (d.data() || {})) folMig++; }
zeile(`- follows mit altem Feld mig: ${folMig} von ${folAll}`);
let uTrips = 0, uTripsAktiv = 0;
for await (const d of alle(db.collectionGroup("trips"))){
  if(!unterTop(d, "users")) continue;
  uTrips++; const v = d.data() || {}; if(!v.deleted && v.json) uTripsAktiv++;
}
zeile(`- users/{uid}/trips (früherer Speicherort): ${uTrips} Dokumente, davon ${uTripsAktiv} mit Inhalt`);
const userSub = {};
for(const uref of await db.collection("users").listDocuments()){
  for(const c of await uref.listCollections()) userSub[c.id] = (userSub[c.id] || 0) + 1;
}
zeile(`- Unterordner unter users/{uid} (Anzahl Konten): ${Object.entries(userSub).map(([k, n]) => k + " " + n).join(", ") || "keine"}`);
const CHALT = ["read", "mute", "clr", "del", "hide", "look"], chAlt = {}; let chats = 0;
for await (const d of alle(db.collection("chats"))){
  chats++; const v = d.data() || {};
  for(const k of CHALT) if(k in v) chAlt[k] = (chAlt[k] || 0) + 1;
}
zeile(`- chats mit alten Feldern (von ${chats}): ${CHALT.map((k) => k + " " + (chAlt[k] || 0)).join(", ")}`);

// 3) Reisen: Größe, gelöschte, Schlüssel im json
zeile("\n## Reisen");
let tAll = 0, tDel = 0, tMax = 0, pMax = 0;
const keys = {};
for await (const d of alle(db.collection("trips"), 100)){
  tAll++; const v = d.data() || {};
  if(v.deleted) tDel++;
  tMax = Math.max(tMax, len(v.json));
  if(v.json){ try { Object.keys(JSON.parse(v.json)).forEach((k) => { keys[k] = (keys[k] || 0) + 1; }); } catch(e){ keys["(json kaputt)"] = (keys["(json kaputt)"] || 0) + 1; } }
}
for await (const d of alle(db.collectionGroup("priv"))){
  if(!unterTop(d, "trips")) continue;
  pMax = Math.max(pMax, len((d.data() || {}).json));
}
zeile(`- ${tAll} Reisen, davon ${tDel} gelöscht (leere Hülle)`);
zeile(`- größter öffentlicher Teil: ${kb(tMax)}, größte volle Fassung (priv/data): ${kb(pMax)} · Grenze 1 MB je Dokument`);
zeile(`- Schlüssel im json (in wie vielen Reisen): ${Object.entries(keys).sort((a, b) => b[1] - a[1]).map(([k, n]) => k + " " + n).join(", ")}`);

// 4) Bilder und Töne noch als Base64 in Firestore (für den späteren Umzug nach Storage)
zeile("\n## Base64 in Firestore");
const B = {};
const add = (k, n) => { B[k] = B[k] || { n: 0, b: 0 }; B[k].n++; B[k].b += n; };
for await (const d of alle(db.collectionGroup("photos"))){ if(unterTop(d, "trips") && (d.data() || {}).data) add("Reisefotos (photos.data)", len(d.data().data)); }
for await (const d of alle(db.collection("profiles"))){ const p = (d.data() || {}).photo; if(isB64(p)) add("Profilbilder (profiles.photo)", len(p)); }
for await (const d of alle(db.collectionGroup("img"))){ const v = d.data() || {}; const s = Object.values(v).filter(isB64).reduce((a, x) => a + len(x), 0); if(s) add("Stories (stories/…/img)", s); }
for await (const d of alle(db.collectionGroup("msgs"))){
  const v = d.data() || {};
  if(isB64(v.img)) add("Chat-Bilder (msgs.img)", len(v.img));
  if(typeof v.aud === "string") add("Sprachnachrichten-Teile (msgs.aud)", len(v.aud));
  for(const [k, x] of Object.entries(v)) if(k !== "img" && k !== "aud" && isB64(x)) add("Chat sonstiges (msgs." + k + ")", len(x));
}
for await (const d of alle(db.collection("pub"))){ const s = ((d.data() || {}).photos || []).filter(isB64).reduce((a, x) => a + len(x), 0); if(s) add("Empfehlungen öffentlich (pub.photos)", s); }
for await (const d of alle(db.collectionGroup("items"))){
  const top = d.ref.parent.parent && d.ref.parent.parent.parent.id;
  if(top !== "recs" && top !== "hls") continue;
  const v = d.data() || {}; let s = 0;
  const walk = (x) => { if(isB64(x)) s += len(x); else if(x && typeof x === "object") Object.values(x).forEach(walk); };
  walk(v); if(s) add(top === "recs" ? "Empfehlungen Freunde (recs)" : "Highlights (hls)", s);
}
const bk = Object.keys(B);
if(!bk.length) zeile("- nichts gefunden");
for(const k of bk) zeile(`- ${k}: ${B[k].n} Einträge, ${mb(B[k].b)}`);

// 5) Privatsphäre-Filter auf dem Server (Schritt 4, Function pubVergleich): nur Zähler und Schlüsselnamen
zeile("\n## Privatsphäre-Filter: Server-Vergleich (srv/pubvergleich)");
const pv = await db.doc("srv/pubvergleich").get();
if(!pv.exists) zeile("- noch keine Ergebnisse");
else {
  const v = pv.data() || {};
  zeile(`- gleich ${v.gleich || 0}, anders ${v.anders || 0}, übersprungen ${v.uebersprungen || 0} · zuletzt ${v.at ? new Date(v.at).toISOString().slice(0, 16).replace("T", " ") + " UTC" : "–"}`);
  if(v.gruende) zeile(`- Gründe fürs Überspringen: ${Object.entries(v.gruende).map(([k, n]) => k + " " + n).join(", ")}`);
  for(const [tid, x] of Object.entries(v.letzte || {})) zeile(`- Abweichung in einer Reise (${new Date(x.at).toISOString().slice(0, 10)}): ${(x.schluessel || []).join(", ")}`);
}

if(process.env.GITHUB_STEP_SUMMARY) fs.appendFileSync(process.env.GITHUB_STEP_SUMMARY, "# Altlasten prüfen (nur lesend)\n\n" + out.join("\n") + "\n");
console.log("\nFertig. Nichts geändert.");
