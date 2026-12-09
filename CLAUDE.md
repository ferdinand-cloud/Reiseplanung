# Arbeitsregeln für dieses Repository

- **Bewegung & Effekte: Pflicht `docs/BEWEGUNG.md`.** Vor jeder Arbeit an Animationen, Effekten, Übergängen, Wischen, Scrollen, Tastatur oder Bereichen/Pop-ups (Erscheinen/Verschwinden) diese Datei lesen und einhalten. Wer dort etwas ändert (Tempo, Kurve, Verhalten, neuer Bereich/neue Seite), passt die Regel in `docs/BEWEGUNG.md` **im selben Commit** an; neue Entscheidungen von Ferdinand mit Datum. Widerspricht ein Wunsch einer Regel: Ferdinand zuerst per Entscheidungskarte fragen, dann Regel ändern – nie still umgehen. Erledigte Punkte unter „Offen“ dort streichen.
- **Behobene Fehler: Pflicht `docs/FALLEN.md`.** Vor dem Bauen an Bewegung, Effekten oder Darstellung den Abschnitt zum Thema lesen (gleiche Nummern wie `BEWEGUNG.md`) und die dort genannte falsche Lösung nie wieder einbauen. Wer einen solchen Fehler behebt, trägt ihn dort im selben Commit in einer Zeile ein (Symptom · falsch · richtig · Test · Version). Das Fehlerprotokoll bleibt das zeitliche Log.
- Die App ist `index.html` (ein Skript in einer IIFE, `"use strict"`), erzeugt aus `src/` (siehe unten). Nach jeder Änderung an der App `sw.js` → `VERSION` hochzählen.
- **Klicktests blockieren die Arbeit nicht – erst live, dann Volltest:**
  1. Vor dem Push nur die betroffenen Tests (Sekunden): `cd tests && npm install && node smoke.mjs "Stichwort"` (Teil des Testnamens, z. B. `"Rückblick"`, `"Ziele"`). Bei Fehlern dort: erst beheben.
  2. Sofort auf `main` pushen (vorher mit Serverstand mergen).
  3. Der Volllauf startet danach automatisch als GitHub Action „Klicktests“ (`.github/workflows/klicktests.yml`). Ergebnis prüfen (GitHub-Tools `actions_list`/`get_job_logs`) oder den Volllauf parallel im Hintergrund laufen lassen (`node smoke.mjs`, ca. 3–4 min). Fehler mit einem Folge-Commit beheben, bevor die Aufgabe als fertig gemeldet wird.
  - Der Volllauf verteilt die Tests auf mehrere Prozesse (`JOBS=n`, Standard: je CPU-Kern, höchstens 4; `JOBS=1` = nacheinander). Ein fehlgeschlagener Test läuft einmal neu; „erst im 2. Versuch bestanden“ heißt wackeliger Test → bei Gelegenheit stabilisieren (gezielt auf Zustände warten statt feste Wartezeiten).
  - Screenshots: `SHOTS=shots node smoke.mjs`. Fortschritt: `VERBOSE=1`.
- Für jede neue Funktion oder jeden behobenen Fehler einen passenden Test in `tests/smoke.mjs` ergänzen.
- Testzugang: Mit `?rptest` in der Adresse stellt die App `window.__rp(code)` bereit (Code läuft im App-Scope). Nur für Tests verwenden.
- Die Tests laufen in einem Chromium im iPhone-Format. iOS-Safari-Eigenheiten (Gesten, Speichergrenzen) bilden sie nicht vollständig ab – solche Änderungen besonders sparsam halten (z. B. wenige große Bilder gleichzeitig im DOM).
- **Quelle der App ist `src/` (seit Umbau 3b), nicht `index.html`:** `src/huelle.html` (HTML-Gerüst), `src/app.css` (Gestaltung), `src/teile/NN-bereich.js` (Programm, Teile einer gemeinsamen IIFE in Dateireihenfolge, z. B. `08-chat.js`, `16-tagesplan-planer-fotos.js`, `18-aktionen.js`). Bereich mit `grep -n "Suchbegriff" src/teile/*.js` finden.
  - Nach jeder Änderung in `src/`: `node tools/bauen.mjs` → schreibt `index.html` neu. `index.html` und `src/` gemeinsam committen (die Klicktests und GitHub Pages nutzen `index.html`).
  - `index.html` nie direkt bearbeiten. Falls doch geschehen (oder beim Mergen nur `index.html` geändert): `node tools/bauen.mjs --zurueck` übernimmt sie nach `src/`. Die Zeilen `/*@@ … @@*/` in `index.html` sind die Grenzen der Teile – nicht entfernen.
  - Merge-Konflikte: in `src/` lösen, dann `node tools/bauen.mjs --erzwingen` (index.html immer neu erzeugen, nie von Hand mergen).
  - GitHub Action „Bauen“ prüft `node tools/bauen.mjs --pruefen` (index.html = Bau aus src/), TypeScript (`npm run pruefen`) und den Vite-Bau für die iPhone-App (`npm run bauen` → `native/www`).
  - Neue Dateien, die die App zur Laufzeit nachlädt, in `vite.config.mjs` → `STATIC` eintragen.
