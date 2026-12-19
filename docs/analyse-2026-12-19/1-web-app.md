# Teil 1 – Web-App: Leistung und Codequalität

Zurück zum [Gesamtbericht](0-gesamtbericht.md).

## Messung (19.12.2026, lokal, iPhone-Format, Anmeldeseite ohne Konto)

| | normales Tempo | 4× gedrosselt (älteres Handy) | Maßstab |
|---|---|---|---|
| Größtes Element sichtbar (LCP) | 0,77 s | 2,34 s | gut ≤ 2,5 s |
| Seite fertig geladen | 0,79 s | 2,51 s | – |
| Lange Rechenblöcke (> 50 ms) | 2, längster 0,43 s | 6, längster **1,52 s** | jeder Block > 50 ms verzögert Eingaben |
| Skript-Zeit | 0,28 s | 0,77 s | – |
| **Gestaltung berechnen (Style)** | 0,22 s | **0,97 s** | – |
| Speicher (JS-Heap) | 9 MB | 11 MB | – |

Hinweis: Lokal ohne Netz gemessen. Über Mobilfunk kommen die Ladezeiten der 1,3 MB gepackten Hauptdatei dazu. Mit Konto, Karte und Reisen ist die Last deutlich höher.

Dateigrößen:

| Datei | ungepackt | gepackt (gzip) | wann geladen |
|---|---|---|---|
| `index.html` (Programm + Gestaltung) | 4.357 KB | 1.282 KB | immer |
| davon Programm (`src/teile/*.js`) | 3.370 KB | 1.072 KB | |
| davon Gestaltung (`src/app.css`) | 962 KB | 203 KB | |
| `maplibre-gl.js` (Karte) | 946 KB | 249 KB | immer, blockierend |
| `firebase.js` | 766 KB | 226 KB | nach Start, bei Bedarf |
| `airports.json`, `laender.json` | 458 KB | 165 KB | vorab im Service Worker |

---

### W1 – Die Web-App wird nicht verkleinert ausgeliefert · P1 · Aufwand mittel
- **Fundstelle:** `index.html` (4,36 MB) wird von GitHub Pages direkt aus `src/` zusammengesetzt (`tools/bauen.mjs`), ohne Verkleinerung. Der Vite-Bau (`npm run bauen`) läuft nur für die iPhone-Hülle (`native/www`).
- **Was das heißt:** Kommentare, lange Namen und Leerzeichen gehen mit ans Handy. Probeweise verkleinert (esbuild): Programm 1.072 → 796 KB gepackt (−26 %), Gestaltung 203 → 154 KB (−24 %). Zusammen rund 325 KB weniger je erstem Laden und je neuer Version.
- **Regelquelle:** Lighthouse empfiehlt unter 1.600 KiB Gesamtgröße und Verkleinern/Komprimieren; web.dev „JavaScript start-up optimization“ (weniger Code = weniger Laden, Parsen, Ausführen).
- **Nutzen:** Schnellerer Start, weniger Datenvolumen unterwegs, kürzere Parse-Zeit auf älteren iPhones.
- **Vorschlag:** Live-Seite aus einem verkleinerten Bau ausliefern (z. B. Vite-Bau auch für GitHub Pages bzw. später Strato). Die Klicktests müssten dann gegen den Bau laufen.

### W2 – Gestaltung (CSS) ist sehr groß und vielfach überschrieben · P1 · Aufwand groß (in Stufen)
- **Fundstelle:** `src/app.css`: 9.741 Zeilen, 9.324 Regeln, **450 Selektoren mehrfach definiert**, **947× `!important`**, 143× `:has(`, 392× `backdrop-filter` (Glas-Unschärfe), 124 Animationen.
- **Was das heißt:** Über die vielen Design-Runden wurden neue Regeln oben drauf gelegt, statt alte zu ersetzen. Der Browser muss bei jeder Änderung am Bildschirm prüfen, welche der vielen Regeln gilt. `:has()` und viele Unschärfe-Flächen sind dabei besonders teuer.
- **Messung:** Schon auf der Anmeldeseite kostet die Stilberechnung bei gedrosselter Leistung **0,97 s** – mehr als das ganze Programm (0,77 s).
- **Regelquelle:** web.dev „Reduce the scope and complexity of style calculations“ (weniger und einfachere Selektoren, weniger betroffene Elemente); Glas-Effekte (`backdrop-filter`) sind laut MDN/WebKit rechenintensiv und sollten sparsam eingesetzt werden.
- **Nutzen:** Flüssigeres Wischen und Tippen (INP), schnellerer Start, weniger Akku.
- **Vorschlag in Stufen:** (1) doppelte Regeln zusammenführen und tote Klassen entfernen (frühere Analyse fand ~137 ungenutzte Klassen), (2) `!important` abbauen, (3) `:has()` dort ersetzen, wo eine Klasse am Elternteil reicht, (4) gleichzeitig sichtbare Glas-Flächen zählen und begrenzen. Jede Stufe mit Bildvergleich, damit sich nichts sichtbar ändert. Regeln in `docs/BEWEGUNG.md`/`docs/FALLEN.md` beachten.

### W3 – Kartenprogramm blockiert den ersten Bildaufbau · P2 · Aufwand klein–mittel
- **Fundstelle:** `src/huelle.html` Zeile 18–19: `<script src="maplibre-gl.js">` und `pmtiles.js` stehen im Kopf ohne `defer`.
- **Was das heißt:** Bevor irgendetwas erscheint – auch die Anmeldeseite, die keine Karte braucht – muss der Browser 946 KB Kartenprogramm laden und ausführen.
- **Regelquelle:** Lighthouse „Eliminate render-blocking resources“.
- **Nutzen:** Anmeldeseite und Startbild erscheinen früher.
- **Vorschlag:** MapLibre mit `defer` oder erst beim Aufbau der Karte laden (wie schon bei Firebase und PDF.js gelöst).

### W4 – Lange Rechenblöcke beim Start · P1 · Folge von W1–W3
- **Fundstelle:** Messung oben: bis 1,52 s am Stück, in denen die App nicht auf Tippen reagiert.
- **Regelquelle:** web.dev „Optimize INP“: Aufgaben über 50 ms aufteilen; gute Reaktionszeit ≤ 200 ms.
- **Nutzen:** Die App ist nach dem Öffnen sofort bedienbar.
- **Vorschlag:** Nach W1–W3 erneut messen (Messskript liegt in diesem Bericht beschrieben). Den Start in Etappen aufteilen (erst sichtbarer Teil, dann der Rest mit `requestIdleCallback`/`setTimeout`).

### W5 – Jede Änderung speichert alle Reisen auf einmal im Browser · P2 · Aufwand mittel
- **Fundstelle:** `src/teile/03-kategorien-zustand.js:162` `save()`: `JSON.stringify(S)` des ganzen Zustands (alle Reisen) und `localStorage` – bei jeder Änderung, aufgerufen an **159 Stellen**.
- **Was das heißt:** `localStorage` arbeitet synchron auf dem Haupt-Thread. Je mehr Reisen jemand hat, desto länger hakt jede kleine Änderung (Ort verschieben, Bewertung …). Zusätzlich ist der Speicher im Browser auf ca. 5 MB begrenzt (Ausweichlogik ist vorhanden).
- **Regelquelle:** MDN Web Storage (synchron, blockiert); web.dev „Optimize INP“.
- **Nutzen:** Flüssiger bei vielen oder großen Reisen.
- **Vorschlag:** Nur die geänderte Reise speichern (je Reise ein Schlüssel oder IndexedDB, das ohnehin schon für Fotos benutzt wird) und das Speichern kurz bündeln.

### W6 – Bereiche werden komplett neu gezeichnet · P3 · Aufwand groß
- **Fundstelle:** 442× `innerHTML`, `renderAll()` wird an 129 Stellen aufgerufen.
- **Was das heißt:** Für eine kleine Änderung wird oft ein ganzer Bereich als Text neu gebaut und ersetzt. Das kostet Rechenzeit und ist eine häufige Ursache für Springen, verlorenen Scrollstand und Fokus (vieles davon ist in `docs/FALLEN.md` schon einzeln abgefangen).
- **Regelquelle:** MDN „JavaScript performance“ (DOM-Änderungen minimieren, gezielt aktualisieren).
- **Vorschlag:** Kein Großumbau jetzt. Bei Neubauten gezielt nur die geänderten Elemente aktualisieren; heiße Stellen (Tagesplan, Chat-Liste) zuerst.

### W7 – Ein Skript, ein gemeinsamer Bereich · P3 · Aufwand groß
- **Fundstelle:** 60 Teile in `src/teile/` werden zu **einer** Funktion (IIFE) zusammengesetzt: 30.003 Zeilen, 10.810 `var`, 11.284 Funktionen, alle sehen sich gegenseitig über globale Namen.
- **Was das heißt:** Eine Änderung in einem Teil kann unbemerkt einen anderen Teil treffen. Das erklärt einen Teil der wackeligen Tests und Rückfälle.
- **Regelquelle:** MDN „JavaScript modules“ (klare Ein- und Ausgänge je Modul).
- **Vorschlag:** Schrittweise echte Module (Vite kann das schon), beginnend mit gut abgegrenzten Teilen (z. B. Push, Online-Status, Weltkarte). Vorher Ferdinands Entscheidung, da es den Umbau aus 3b fortsetzt.

### W8 – New-York-Daten für alle im Programm · P2 · Aufwand klein–mittel
- **Fundstelle:** `src/teile/02-nyc-daten.js` (134 KB) ist fest in `index.html` eingebaut. `bus.json`/`nyc-sched.json` werden dagegen schon nur bei Bedarf geladen (gut).
- **Regelquelle:** web.dev PRPL-Muster / Lighthouse „Defer requests“.
- **Nutzen:** ~130 KB weniger beim Start für alle, die nicht nach New York reisen.
- **Vorschlag:** Wie `bus.json` als eigene Datei bei Bedarf laden.

### W9 – Neue Version fragt alle Grunddateien neu an · P3 · Aufwand mittel
- **Fundstelle:** `sw.js:11` `caches.open(VERSION).then(c => c.addAll(SHELL))` – bei jeder neuen Version (aktuell v1157) werden alle 21 Grunddateien neu angefragt, auch wenn sich nur `index.html` geändert hat. Meist antwortet der Server „unverändert“, die Anfragen selbst bleiben.
- **Regelquelle:** Workbox Precaching: Dateien mit Inhaltsprüfsumme, nur Geändertes neu laden.
- **Vorschlag:** Unveränderte Dateien aus dem alten Zwischenspeicher übernehmen oder Dateinamen mit Prüfsumme (macht der Vite-Bau aus W1 automatisch).

## Gut gelöst
- Fehlerfänger für Skriptfehler und abgelehnte Promises (`01-grund.js:34–36`).
- Firebase (766 KB) wird erst nach dem Start nachgeladen, PDF.js erst beim Öffnen eines PDFs.
- Service Worker: Kartenkacheln mit Obergrenze (3.000) und gebündeltem Aufräumen, NYC-Daten erst bei Bedarf, Push-Ablauf mit Zeitgrenzen gegen iOS-Fallen.
- Wiederkehrende Timer prüfen fast alle, ob die App sichtbar ist (23 Prüfungen).
- Nutzertexte werden vor dem Einsetzen maskiert (`esc()`), auch in Meldungen und Rückfragen (Stichprobe `toast`, `askConfirm`, `zChoose`).

## Messskript
Lokaler Server im Repo (`python3 -m http.server`), Playwright im Gerät „iPhone 13“, Firebase/Google/Kacheln gesperrt, CDP `Emulation.setCPUThrottlingRate` 1 und 4, `PerformanceObserver` für `longtask` und `largest-contentful-paint`, `Performance.getMetrics` für Skript-/Stil-/Layout-Zeit.
