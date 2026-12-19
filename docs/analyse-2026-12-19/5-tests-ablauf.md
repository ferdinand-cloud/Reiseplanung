# Teil 5 – Tests und Arbeitsablauf

Zurück zum [Gesamtbericht](0-gesamtbericht.md).

Bestand: `tests/smoke.mjs` mit **557 Klicktests** in einer Datei (18.803 Zeilen), verteilt auf 4 Rechner. Dazu 19 Regel-Testdateien (Emulator), 7 Function-Testdateien, Swift-Tests im `Kern/` und Oberflächentests der iPhone-App, Bau-Prüfung (`bauen.mjs --pruefen`, TypeScript).

---

### T1 – Der Volllauf ist meistens rot · P1 · Aufwand mittel
- **Fundstelle:** Action „Klicktests“, letzte 100 Läufe (Stand 19.12.2026 ~09:30 UTC): **28 grün, 43 rot, 27 abgebrochen**, 2 liefen noch. In den drei jüngsten roten Läufen fiel jeweils **ein** Test von 139 auf einem Rechner (z. B. „Chat-Info: Name antippen öffnet Seite von rechts …“, „Platzhalter und erledigte Stopps: Wischen nach links …“, „Bewegung: Wischen unter den Reitern …“), oft mit Zeitüberschreitung beim Warten auf ein Element.
- **Was das heißt:** Wenn rot der Normalfall ist, fällt ein echter Fehler nicht mehr auf. Threads verbringen Zeit damit, zu prüfen, ob „ihr“ Rot echt ist.
- **Regelquelle:** Martin Fowler „Eradicating Non-Determinism in Tests“ (wackelige Tests sofort in Quarantäne und reparieren, sonst verliert die ganze Suite ihren Wert).
- **Nutzen:** Grün heißt wieder „in Ordnung“, rot heißt „echter Fehler“. Weniger Nacharbeit je Thread.
- **Vorschlag:** Liste der Tests, die in den letzten 30 Läufen rot waren oder „erst im 2. Versuch“ bestanden, automatisch aus den Protokollen ziehen und gezielt stabilisieren (siehe T2). Ein Test, der dreimal hintereinander wackelt, wird repariert, bevor neue Funktionen dazukommen. Tests werden dabei nicht abgeschaltet.

### T2 – 3.029 feste Wartezeiten · P1 · Aufwand mittel–groß
- **Fundstelle:** `tests/smoke.mjs`: 3.029× `waitForTimeout(…)`, zusammen **1.053 Sekunden (~17,5 Minuten)** reine Wartezeit über die ganze Suite.
- **Was das heißt:** Ein Test wartet z. B. fest 400 ms auf eine Animation. Ist der Rechner einmal langsamer, reicht das nicht (Test wackelt); ist er schneller, wird Zeit verschenkt. Die Arbeitsregel in `CLAUDE.md` sagt schon „gezielt auf Zustände warten statt feste Wartezeiten“.
- **Regelquelle:** Playwright-Doku: `waitForTimeout` nur zum Debuggen, Tests, die auf Zeit warten, sind von Natur aus wackelig; stattdessen auf Zustände warten (`waitForSelector`, `waitForFunction`, automatische Wartelogik).
- **Nutzen:** Stabilere und deutlich schnellere Tests (Rechnerzeit und Wartezeit für Threads).
- **Vorschlag:** Kleine Hilfsfunktionen („warte, bis Bereich offen und Animation fertig“, z. B. über ein Attribut, das die App nach Ende der Bewegung setzt) und dann die Wartezeiten der wackeligen Tests zuerst ersetzen.

### T3 – Eine Testdatei mit 18.803 Zeilen · P3 · Aufwand mittel
- **Fundstelle:** `tests/smoke.mjs`.
- **Was das heißt:** Schwer zu überblicken. Parallel arbeitende Threads ändern dieselbe Datei (Konflikte beim Mergen).
- **Vorschlag:** Nach Bereichen aufteilen (`tests/klick/chat.mjs`, `karte.mjs` …) mit gemeinsamer Hilfsdatei. Der Aufruf `node smoke.mjs "Stichwort"` bleibt gleich.

### T4 – Viele abgebrochene Läufe · P3 · Aufwand klein
- **Fundstelle:** 27 von 100 Läufen abgebrochen, weil kurz danach der nächste Push kam.
- **Was das heißt:** Das ist so gewollt (nur der neueste Stand zählt) und spart Zeit. Es führt aber dazu, dass manche Commits nie vollständig geprüft werden. Unkritisch, solange der jeweils letzte Lauf grün wird (siehe T1).

## Gut gelöst
- Vor dem Push nur betroffene Tests, Volllauf danach verteilt auf 4 Rechner (je ~11–17 min).
- Fehlgeschlagene Tests laufen einmal neu und werden als „erst im 2. Versuch“ markiert. Das macht Wackler sichtbar.
- Regeln werden vor dem Veröffentlichen mit dem Emulator getestet; reine `aufgaben/`-Commits starten keine Klicktests.
- Für jeden behobenen Fehler gibt es einen Test, dazu `docs/FALLEN.md` gegen Rückfälle.
