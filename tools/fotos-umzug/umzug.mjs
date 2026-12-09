// Fotos aus Firestore nach Cloud Storage umziehen (Plan „Fotos nach Storage“, Ferdinand 09.12.2026).
//   node umzug.mjs zaehlen   – nur lesen: Anzahl, Größe, Reisen, schon umgezogen. Ändert nichts.
//   node umzug.mjs kopieren  – je Foto: Datei nach Storage (nie überschreiben), zurücklesen und Byte für Byte
//                              vergleichen, erst dann im Foto-Dokument st:1 setzen. Das Bild (data) BLEIBT im Dokument.
// Gelöscht wird hier nichts. Aufräumen (data entfernen) ist ein eigener Schritt mit eigener Freigabe.
// Abgebrochene Läufe setzen einfach fort (Fotos mit st werden übersprungen, vorhandene gleiche Dateien anerkannt).
// Admin-SDK lädt ohne Download-Token hoch: es entstehen keine öffentlichen Links.
import { initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import { getStorage } from "firebase-admin/storage";
import crypto from "node:crypto";
import fs from "node:fs";

const MODUS = process.argv[2];
if(!["zaehlen", "kopieren"].includes(MODUS)){ console.error("Aufruf: node umzug.mjs zaehlen|kopieren"); process.exit(2); }
const PROJ = process.env.PROJEKT || "reiseplan-849ef";
const BUCKET = process.env.BUCKET || PROJ + ".firebasestorage.app";
initializeApp({ projectId: PROJ, storageBucket: BUCKET });
const db = getFirestore(), bucket = getStorage().bucket(BUCKET);

const md5 = (b) => crypto.createHash("md5").update(b).digest("hex");
const mb = (n) => (n / 1048576).toFixed(1) + " MB";
// data:image/jpeg;base64,… → Bytes; nur JPEG (so speichert die App seit jeher), alles andere wird gemeldet und bleibt
function bytesOf(data){
  const m = /^data:image\/jpe?g;base64,([A-Za-z0-9+/=\s]+)$/.exec(String(data || ""));
  if(!m) return null;
  const b = Buffer.from(m[1], "base64");
  return b.length > 3 && b[0] === 0xFF && b[1] === 0xD8 ? b : null;
}

const Z = { dokumente: 0, mitBild: 0, schonUmgezogen: 0, ohneBild: 0, keinJpeg: 0, bytes: 0, reisen: new Set(), kopiert: 0, vorhanden: 0, fehler: [], anders: [] };
const PAGE = 50;
let last = null;
for(;;){
  // nur Reisefotos: collectionGroup „photos“, Elternpfad trips/{reise}
  let q = db.collectionGroup("photos").orderBy("__name__").limit(PAGE);
  if(last) q = q.startAfter(last);
  const qs = await q.get();
  if(qs.empty) break;
  last = qs.docs[qs.docs.length - 1];
  for(const d of qs.docs){
    const trip = d.ref.parent.parent;
    if(!trip || trip.parent.id !== "trips" || trip.parent.parent) continue;
    Z.dokumente++;
    const v = d.data() || {};
    if(v.st){ Z.schonUmgezogen++; continue; }
    if(!v.data){ Z.ohneBild++; continue; }
    const b = bytesOf(v.data);
    if(!b){ Z.keinJpeg++; Z.anders.push(d.ref.path + ": kein JPEG, bleibt in Firestore"); continue; }
    Z.mitBild++; Z.bytes += b.length; Z.reisen.add(trip.id);
    if(MODUS !== "kopieren") continue;
    const file = bucket.file(`trips/${trip.id}/fotos/${d.id}`);
    try {
      try {
        await file.save(b, { resumable: false, contentType: "image/jpeg", preconditionOpts: { ifGenerationMatch: 0 },
          metadata: { cacheControl: "private, max-age=31536000", metadata: { umzug: "1" } } });
        Z.kopiert++;
      } catch(e){
        if(e.code !== 412) throw e; // 412 = Datei gibt es schon (früherer Lauf) → nur prüfen, nie überschreiben
        Z.vorhanden++;
      }
      const [back] = await file.download();
      if(back.length !== b.length || md5(back) !== md5(b)) throw new Error("Datei in Storage weicht ab");
      // nur st setzen; Bild bleibt, Rest des Dokuments unverändert
      await d.ref.update({ st: 1 });
    } catch(e){
      Z.fehler.push(d.ref.path + ": " + (e.message || e));
    }
  }
}

const zeilen = [
  `Modus: ${MODUS} · Speicher: ${BUCKET}`,
  `Foto-Dokumente: ${Z.dokumente} · davon schon in Storage: ${Z.schonUmgezogen} · ohne Bild: ${Z.ohneBild}`,
  `Noch umzuziehen: ${Z.mitBild} Fotos, ${mb(Z.bytes)}, in ${Z.reisen.size} Reisen`,
  MODUS === "kopieren" ? `Kopiert: ${Z.kopiert} · schon vorhanden und geprüft: ${Z.vorhanden}` : "Nichts geändert (nur gezählt).",
  `Nicht umziehbar (kein JPEG): ${Z.keinJpeg} · Fehler: ${Z.fehler.length}`,
  ...Z.fehler.slice(0, 50).map(x => "  – " + x),
  ...Z.anders.slice(0, 20).map(x => "  – " + x)
];
console.log(zeilen.join("\n"));
if(process.env.GITHUB_STEP_SUMMARY) fs.appendFileSync(process.env.GITHUB_STEP_SUMMARY, "### Fotos nach Storage\n\n" + zeilen.map(x => x.startsWith("  –") ? x : "- " + x).join("\n") + "\n");
process.exit(Z.fehler.length && MODUS === "kopieren" ? 1 : 0);
