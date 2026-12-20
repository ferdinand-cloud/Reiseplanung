/* Umbau Schritt 3 (Vite + TypeScript), Etappe 3a: nur Werkzeug.
   GitHub Pages liefert weiterhin die Dateien aus dem Hauptordner direkt aus (kein Bau nötig).
   `npm run bauen` erzeugt native/www für die iPhone-App (Capacitor): index.html über Vite, dazu die Dateien,
   die die App zur Laufzeit selbst nachlädt (Service Worker, Daten, Bibliotheken, Symbole).
   Spätere Etappen ziehen Bereiche aus index.html in src/ (TypeScript/Module); dann bündelt Vite sie hier. */
import { defineConfig } from "vite";
import { cpSync, existsSync } from "node:fs";
import { join } from "node:path";

// zur Laufzeit per fetch/<script src>/Service Worker geladen: unverändert mitkopieren
export const STATIC = ["sw.js", "manifest.webmanifest", "firebase.js", "pmtiles.js", "maplibre-gl.js", "maplibre-gl.css",
  "maplibre-LICENSE.txt", "beispiel", "bus.json", "nyc-sched.json", "airports.json", "laender.json", "icons", "fonts", "pdfjs", "tz-lookup.js", "bilder"];

function statisch() {
  let out = "";
  return {
    name: "reiseplan-statisch",
    configResolved(c) { out = c.build.outDir; },
    closeBundle() {
      for (const f of STATIC) {
        if (!existsSync(f)) throw new Error("fehlt: " + f);
        cpSync(f, join(out, f), { recursive: true });
      }
    }
  };
}

export default defineConfig({
  base: "./",
  publicDir: false,
  plugins: [statisch()],
  build: {
    outDir: "native/www",
    emptyOutDir: true,
    target: "es2019",
    minify: false,          // erst einmal 1:1, damit Fehlermeldungen lesbar bleiben
    cssMinify: false,
    assetsInlineLimit: 0,
    rollupOptions: { input: "index.html" }
  }
});
