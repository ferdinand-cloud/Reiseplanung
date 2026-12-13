// Restliche Bilder und Töne aus Firestore nach Cloud Storage (Thread „Restliche Bilder in den Speicher umziehen“, Ferdinand 13.12.2026).
// Gleiches Vorgehen wie umzug.mjs (Reisefotos, 09.12.2026), Pfade wie die Web-App seit v1123 / Storage-Regeln (4):
//   Chat-Fotos   chats/{chat}/msgs/{id} = {from, img}         → chats/{chat}/img/{id}   (by = from), im Album al[i].st = 1
//   Sprache      chats/{chat}/msgs/{vo.id}[_i] = {aud, …}     → chats/{chat}/vo/{vo.id} (by = from), in der Nachricht vo.st = 1
//   Stories      stories/{uid}/items/{sid}/img/0 = {d}        → stories/{uid}/{sid} (Metadaten by, lv, exp, to, tg), Story st = 1
//   Profilbilder profiles/{uid}.photo                        → profiles/{uid}/av_{sha} , Feld photoSt = "st:…"
//   Empfehlungen recs/{uid}/items/{k}.photos[i], pub/{uid}_{k}.photos[i] (data:…) → recs/{uid}/{k}_{sha} bzw. pub/{uid}/{k}_{sha}
// Modi:
//   node bilder.mjs zaehlen      – nur lesen: Anzahl, Größe je Art, schon umgezogen. Ändert nichts.
//   node bilder.mjs kopieren     – Datei nach Storage (nie überschreiben), zurücklesen, Byte für Byte vergleichen, erst dann
//                                  Merker setzen (al[i].st, vo.st, Story st, photoSt). Base64 BLEIBT in Firestore.
//                                  Empfehlungen: nur Dateien anlegen (der Austausch im Feld photos ist schon Aufräumen).
//   node bilder.mjs aufraeumen   – NUR nach Extra-Freigabe von Ferdinand: Datei frisch lesen, nur bei exakter Gleichheit (md5)
//                                  Base64 entfernen (Bild-/Ton-Dokumente löschen, photo löschen, photos[i] → "st:…").
//   node bilder.mjs zurueckholen – Notfall: Base64 aus den Storage-Dateien wieder anlegen.
// Admin-SDK lädt ohne Download-Token hoch: es entstehen keine öffentlichen Links. Abgebrochene Läufe setzen fort.
import { initializeApp } from "firebase-admin/app";
import { getFirestore, FieldValue } from "firebase-admin/firestore";
import { getStorage } from "firebase-admin/storage";
import crypto from "node:crypto";
import fs from "node:fs";

const MODUS = process.argv[2];
if(!["zaehlen", "kopieren", "aufraeumen", "zurueckholen"].includes(MODUS)){ console.error("Aufruf: node bilder.mjs zaehlen|kopieren|aufraeumen|zurueckholen"); process.exit(2); }
const PROJ = process.env.PROJEKT || "reiseplan-849ef";
const BUCKET = process.env.BUCKET || PROJ + ".firebasestorage.app";
initializeApp({ projectId: PROJ, storageBucket: BUCKET });
const db = getFirestore(), bucket = getStorage().bucket(BUCKET);
const KOPIE = MODUS === "kopieren", AUF = MODUS === "aufraeumen", ZUR = MODUS === "zurueckholen";

const md5 = (b) => crypto.createHash("md5").update(b).digest("hex");
const sha = (b) => crypto.createHash("sha256").update(b).digest("hex").slice(0, 32);
const mb = (n) => (n / 1048576).toFixed(1) + " MB";
const clean = (s) => String(s).replace(/[^A-Za-z0-9_-]/g, "");
// data:…;base64,… → {typ, b}; Bilder nur JPEG (so speichert die App), Ton audio/* (ohne ;codecs)
function parse(data, ton){
  const m = /^data:([a-z]+\/[a-z0-9.+-]+)(;[^,]*)?;base64,([A-Za-z0-9+/=\s]+)$/i.exec(String(data || ""));
  if(!m) return null;
  const typ = m[1].toLowerCase(), b = Buffer.from(m[3], "base64");
  if(!b.length) return null;
  if(ton) return /^audio\/(mp4|aac|x-m4a|mpeg|webm|ogg|wav)$/.test(typ) ? { typ, b } : null;
  return b.length > 3 && b[0] === 0xFF && b[1] === 0xD8 ? { typ: "image/jpeg", b } : null;
}
const dataOf = (typ, b) => `data:${typ};base64,` + b.toString("base64");

const Z = {}; const fehler = [], anders = [];
const art = (k) => (Z[k] = Z[k] || { offen: 0, bytes: 0, schon: 0, kopiert: 0, vorhanden: 0, entfernt: 0, zurueck: 0 });
// Datei anlegen (nie überschreiben), zurücklesen, vergleichen. true = Datei stimmt.
async function ablegen(pfad, b, typ, meta, k){
  const f = bucket.file(pfad);
  try {
    await f.save(b, { resumable: false, contentType: typ, preconditionOpts: { ifGenerationMatch: 0 },
      metadata: { cacheControl: "private, max-age=31536000", metadata: Object.assign({ umzug: "1" }, meta || {}) } });
    art(k).kopiert++;
  } catch(e){ if(e.code !== 412) throw e; art(k).vorhanden++; }
  const [back] = await f.download();
  if(back.length !== b.length || md5(back) !== md5(b)) throw new Error("Datei in Storage weicht ab: " + pfad);
  return true;
}
async function gleich(pfad, b){ const [back] = await bucket.file(pfad).download(); return back.length === b.length && md5(back) === md5(b); }
async function laden(pfad){ const f = bucket.file(pfad); const [back] = await f.download(); const [m] = await f.getMetadata(); return { b: back, typ: m.contentType }; }
const versuch = async (wo, fn) => { try { await fn(); } catch(e){ fehler.push(wo + ": " + (e.message || e)); } };

// ---------- Chats: Fotos und Sprachnachrichten ----------
for(const c of (await db.collection("chats").get()).docs){
  const msgs = (await c.ref.collection("msgs").get()).docs, byId = new Map(msgs.map(d => [d.id, d]));
  for(const m of msgs){
    const v = m.data() || {};
    // Album-Nachricht: al = [{id, th, w, h, st?}], Bild im Dokument msgs/{id} = {from, img}
    if(Array.isArray(v.al) && v.al.length){
      let neu = v.al.map(x => Object.assign({}, x)), geaendert = false;
      for(const it of neu){
        const bd = byId.get(it.id), bv = bd ? bd.data() : null, pfad = `chats/${c.id}/img/${clean(it.id)}`;
        await versuch(m.ref.path + " Foto " + it.id, async () => {
          if(ZUR){ if(!it.st || (bv && bv.img)) return; const x = await laden(pfad);
            await c.ref.collection("msgs").doc(it.id).set({ from: v.from, img: dataOf("image/jpeg", x.b) }); art("chatfoto").zurueck++; return; }
          if(!bv || typeof bv.img !== "string"){ if(it.st) art("chatfoto").schon++; return; }
          const p = parse(bv.img, false); if(!p){ anders.push(bd.ref.path + ": kein JPEG, bleibt"); return; }
          if(AUF){ if(!it.st) return; if(!(await gleich(pfad, p.b))) throw new Error("Storage-Datei weicht ab – bleibt");
            await bd.ref.delete(); art("chatfoto").entfernt++; art("chatfoto").bytes += p.b.length; return; }
          if(it.st){ art("chatfoto").schon++; return; }
          art("chatfoto").offen++; art("chatfoto").bytes += p.b.length;
          if(!KOPIE) return;
          await ablegen(pfad, p.b, "image/jpeg", { by: String(bv.from || v.from || "") }, "chatfoto");
          it.st = 1; geaendert = true;
        });
      }
      if(geaendert) await versuch(m.ref.path + " al.st", () => m.ref.update({ al: neu }));
    }
    // Sprachnachricht: vo = {id, n, …}, Ton in Teilen msgs/{id}, {id}_1 … = {aud, i, n, mt}
    if(v.vo && v.vo.id){
      const vo = v.vo, ids = []; for(let i = 0; i < (vo.n || 1); i++) ids.push(i ? vo.id + "_" + i : vo.id);
      const pfad = `chats/${c.id}/vo/${clean(vo.id)}`;
      await versuch(m.ref.path + " Sprache", async () => {
        const teile = ids.map(id => byId.get(id)), da = teile.every(d => d && typeof (d.data() || {}).aud === "string");
        if(ZUR){ if(!vo.st || da || !vo.n) return; const x = await laden(pfad), s = dataOf(x.typ, x.b), n = vo.n, P = Math.ceil(s.length / n);
          const bt = db.batch();
          for(let i = 0; i < n; i++) bt.set(c.ref.collection("msgs").doc(ids[i]), { from: v.from, aud: s.slice(i * P, (i + 1) * P), i, n, mt: vo.mt || x.typ });
          await bt.commit(); art("sprache").zurueck++; return; }
        if(!da){ if(vo.st) art("sprache").schon++; return; }
        const p = parse(teile.map(d => d.data().aud).join(""), true); if(!p){ anders.push(m.ref.path + ": Ton nicht lesbar, bleibt"); return; }
        if(AUF){ if(!vo.st) return; if(!(await gleich(pfad, p.b))) throw new Error("Storage-Datei weicht ab – bleibt");
          const bt = db.batch(); teile.forEach(d => bt.delete(d.ref)); await bt.commit(); art("sprache").entfernt++; art("sprache").bytes += p.b.length; return; }
        if(vo.st){ art("sprache").schon++; return; }
        art("sprache").offen++; art("sprache").bytes += p.b.length;
        if(!KOPIE) return;
        await ablegen(pfad, p.b, p.typ, { by: String(v.from || "") }, "sprache");
        await m.ref.update({ "vo.st": 1 });
      });
    }
  }
}

// ---------- Stories ----------
for(const s of (await db.collectionGroup("items").get()).docs){
  const owner = s.ref.parent.parent; if(!owner || owner.parent.id !== "stories" || owner.parent.parent) continue;
  const v = s.data() || {}, pfad = `stories/${owner.id}/${clean(s.id)}`, imgRef = s.ref.collection("img").doc("0");
  await versuch(s.ref.path, async () => {
    const im = await imgRef.get(), d = im.exists ? (im.data() || {}).d : null;
    if(ZUR){ if(!v.st || d) return; const x = await laden(pfad); await imgRef.set({ d: dataOf("image/jpeg", x.b) }); art("story").zurueck++; return; }
    if(!d){ if(v.st) art("story").schon++; return; }
    const p = parse(d, false); if(!p){ anders.push(s.ref.path + ": kein JPEG, bleibt"); return; }
    if(AUF){ if(!v.st) return; if(!(await gleich(pfad, p.b))) throw new Error("Storage-Datei weicht ab – bleibt"); await imgRef.delete(); art("story").entfernt++; art("story").bytes += p.b.length; return; }
    if(v.st){ art("story").schon++; return; }
    art("story").offen++; art("story").bytes += p.b.length;
    if(!KOPIE) return;
    const exp = v.exp && v.exp.toMillis ? v.exp.toMillis() : +v.exp || 0, meta = { by: String(v.by || owner.id), lv: ["f", "a", "g"].includes(v.lv) ? v.lv : "f", exp: String(exp) };
    if(Array.isArray(v.to) && v.to.length) meta.to = v.to.join(","); if(Array.isArray(v.tg) && v.tg.length) meta.tg = v.tg.join(",");
    await ablegen(pfad, p.b, "image/jpeg", meta, "story");
    await s.ref.update({ st: 1 });
  });
}

// ---------- Profilbilder ----------
for(const pr of (await db.collection("profiles").get()).docs){
  const v = pr.data() || {};
  await versuch(pr.ref.path, async () => {
    if(ZUR){ if(!v.photoSt || v.photo || !/^st:profiles\//.test(v.photoSt)) return; const x = await laden(v.photoSt.slice(3)); await pr.ref.update({ photo: dataOf("image/jpeg", x.b) }); art("profilbild").zurueck++; return; }
    if(typeof v.photo !== "string" || !v.photo){ if(v.photoSt) art("profilbild").schon++; return; }
    const p = parse(v.photo, false); if(!p){ anders.push(pr.ref.path + ": Profilbild kein JPEG, bleibt"); return; }
    const pfad = `profiles/${pr.id}/av_${sha(p.b)}`;
    if(AUF){ if(v.photoSt !== "st:" + pfad) return; if(!(await gleich(pfad, p.b))) throw new Error("Storage-Datei weicht ab – bleibt");
      await pr.ref.update({ photo: FieldValue.delete() }); art("profilbild").entfernt++; art("profilbild").bytes += p.b.length; return; }
    if(v.photoSt === "st:" + pfad){ art("profilbild").schon++; return; }
    art("profilbild").offen++; art("profilbild").bytes += p.b.length;
    if(!KOPIE) return;
    await ablegen(pfad, p.b, "image/jpeg", {}, "profilbild");
    await pr.ref.update({ photoSt: "st:" + pfad });
  });
}

// ---------- Empfehlungen (recs = Freunde, pub = alle Angemeldeten) ----------
const empf = [];
for(const r of (await db.collectionGroup("items").get()).docs){
  const o = r.ref.parent.parent; if(o && o.parent.id === "recs" && !o.parent.parent) empf.push({ d: r, dir: `recs/${o.id}/${clean(r.id).slice(0, 80)}_` });
}
for(const p of (await db.collection("pub").get()).docs){
  const by = (p.data() || {}).by, k = by && p.id.startsWith(by + "_") ? p.id.slice(by.length + 1) : null;
  if(k) empf.push({ d: p, dir: `pub/${by}/${clean(k).slice(0, 80)}_` }); else anders.push(p.ref.path + ": ohne passenden Verfasser, bleibt");
}
for(const { d, dir } of empf){
  const v = d.data() || {}; if(!Array.isArray(v.photos)) continue;
  await versuch(d.ref.path, async () => {
    if(ZUR){ if(!v.photos.some(u => /^st:(recs|pub)\//.test(u))) return;
      const neu = []; for(const u of v.photos){ if(/^st:(recs|pub)\//.test(u)){ const x = await laden(u.slice(3)); neu.push(dataOf("image/jpeg", x.b)); } else neu.push(u); }
      await d.ref.update({ photos: neu }); art("empfehlung").zurueck++; return; }
    const neu = []; let offen = 0, ok = true;
    for(const u of v.photos){
      if(typeof u === "string" && u.startsWith("st:")){ art("empfehlung").schon++; neu.push(u); continue; }
      const p = parse(u, false); if(!p){ anders.push(d.ref.path + ": Bild kein JPEG, bleibt"); neu.push(u); ok = false; continue; }
      const pfad = dir + sha(p.b); offen++; art("empfehlung").bytes += p.b.length;
      if(KOPIE) await ablegen(pfad, p.b, "image/jpeg", {}, "empfehlung");
      if(AUF){ if(await gleich(pfad, p.b)){ neu.push("st:" + pfad); art("empfehlung").entfernt++; } else { neu.push(u); ok = false; fehler.push(d.ref.path + ": Storage-Datei fehlt/weicht ab – bleibt"); } }
    }
    art("empfehlung").offen += offen;
    if(AUF && offen && neu.some((u, i) => u !== v.photos[i])) await d.ref.update({ photos: neu });
  });
}

const NAMEN = { chatfoto: "Chat-Fotos", sprache: "Sprachnachrichten", story: "Stories", profilbild: "Profilbilder", empfehlung: "Bilder in Empfehlungen (recs/pub)" };
const zeilen = [`Modus: ${MODUS} · Speicher: ${BUCKET}`];
for(const k of Object.keys(NAMEN)){
  const a = Z[k] || art(k), n = NAMEN[k];
  if(MODUS === "zaehlen") zeilen.push(`${n}: noch umzuziehen ${a.offen} (${mb(a.bytes)}) · schon in Storage ${a.schon}`);
  else if(KOPIE) zeilen.push(`${n}: kopiert ${a.kopiert} · schon vorhanden und geprüft ${a.vorhanden} · schon umgezogen ${a.schon}`);
  else if(AUF) zeilen.push(`${n}: Base64 entfernt ${a.entfernt} (${mb(a.bytes)}, Datei vorher geprüft)`);
  else zeilen.push(`${n}: zurückgeholt ${a.zurueck}`);
}
if(MODUS === "zaehlen") zeilen.push("Nichts geändert (nur gezählt).");
zeilen.push(`Fehler: ${fehler.length}`, ...fehler.slice(0, 50).map(x => "  – " + x), ...anders.slice(0, 30).map(x => "  – " + x));
console.log(zeilen.join("\n"));
if(process.env.GITHUB_STEP_SUMMARY) fs.appendFileSync(process.env.GITHUB_STEP_SUMMARY, "### Restliche Bilder nach Storage\n\n" + zeilen.map(x => x.startsWith("  –") ? x : "- " + x).join("\n") + "\n");
process.exit(fehler.length && MODUS !== "zaehlen" ? 1 : 0);
