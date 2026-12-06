# src/ – Quelle der App (seit Umbau Schritt 3b)

- `huelle.html` – HTML-Gerüst mit den Markierungen `/*@@ pfad @@*/`, an denen die Teile eingesetzt werden
- `app.css` – Gestaltung (steht im `<style>` von index.html)
- `teile/NN-bereich.js` – Programm: Teile einer gemeinsamen IIFE, in Reihenfolge der Dateinamen
- `etappe.ts` – Platzhalter für die TypeScript-Prüfung

Nach Änderungen: `node tools/bauen.mjs` (schreibt index.html). Details: CLAUDE.md.
