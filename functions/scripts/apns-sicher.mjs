/* Übernimmt den Apple-Push-Schlüssel (APNs, .p8) aus den GitHub-Secrets nach srv/apns (nur der Server liest srv/*).
   Secrets: APNS_KEY_ID (10 Zeichen), APNS_KEY_P8 (Inhalt der Datei AuthKey_XXXX.p8), APPLE_TEAM_ID (schon für TestFlight da).
   Optional eigener Schlüssel nur für die Entwicklung (Sandbox): APNS_KEY_ID_DEV, APNS_KEY_P8_DEV.
   Fehlen die Secrets, bleibt srv/apns unverändert (Push an iPhones ist dann aus, Web-Push läuft weiter).
   Der Schlüssel wird vor dem Speichern geprüft (Signatur), damit kein kaputter Wert den Versand stört. Nie im Log ausgeben. */
import { initializeApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import { jwt, zugang } from "../lib/apns-logik.js";

const e = process.env;
const neu = { team: (e.APPLE_TEAM_ID || "").trim(), kid: (e.APNS_KEY_ID || "").trim(), p8: (e.APNS_KEY_P8 || "").trim() };
if (e.APNS_KEY_ID_DEV && e.APNS_KEY_P8_DEV) { neu.kidDev = e.APNS_KEY_ID_DEV.trim(); neu.p8Dev = e.APNS_KEY_P8_DEV.trim(); }
if (!neu.kid || !neu.p8) { console.log("APNs: keine Secrets APNS_KEY_ID/APNS_KEY_P8 – srv/apns bleibt, wie es ist"); process.exit(0); }
for (const env of ["prod", "dev"]) {
  const z = zugang(neu, env);
  if (!z) { console.log("::error::APNs-Secrets unvollständig (Team-ID/Key-ID je 10 Zeichen, .p8-Inhalt)"); process.exit(1); }
  try { jwt(z.team, z.kid, z.p8); } catch (x) { console.log("::error::APNS_KEY_P8 ist kein gültiger Schlüssel"); process.exit(1); }
}
initializeApp({ projectId: e.PROJEKT || "reiseplan-849ef" });
const db = getFirestore();
const ref = db.doc("srv/apns");
const d = await ref.get();
const alt = d.exists ? d.data() : {};
if (alt.team === neu.team && alt.kid === neu.kid && alt.p8 === neu.p8 && (alt.kidDev || "") === (neu.kidDev || "")) { console.log("APNs-Schlüssel vorhanden (Key-ID " + neu.kid + ")"); process.exit(0); }
await ref.set(Object.assign({ at: Date.now() }, neu));
console.log("APNs-Schlüssel übernommen (Key-ID " + neu.kid + (neu.kidDev ? ", Entwicklung " + neu.kidDev : "") + ")");
