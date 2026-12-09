# Regeln für Firestore und Storage

Gemeinsamer Vertrag für Web-App und iPhone-App (Plan „Backend für Web-App und native iPhone-App“, 09.12.2026).

- `firestore.rules`, `storage.rules`: die gültigen Regeln. Einzige Quelle – nicht mehr die Projektdatei.
- `tests/regeln-test-*.mjs`: Regeltests im Emulator (`npm ci && npm test`, braucht Java).
- Bei jeder Änderung hier testet die Action „Regeln“ automatisch.
- **Veröffentlichen:** Action „Firebase Functions“ › „Run workflow“ › Aufgabe `regeln-veroeffentlichen`.
  Läuft erst nach Ferdinands Freigabe (Umgebung „produktion“), testet vorher erneut und veröffentlicht nur bei Erfolg.
- Neue Regel = Änderung in `*.rules` + passender Test in `tests/` im selben Commit; Kopfkommentar „Stand (n)“ hochzählen.
- Storage: Fotos nur über `getBlob` laden, nie `getDownloadURL` (öffentliche Dauer-Links).
