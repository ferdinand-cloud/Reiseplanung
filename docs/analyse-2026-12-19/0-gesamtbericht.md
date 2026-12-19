# Code-Analyse 19.12.2026 – Gesamtbericht

Stand: main `460949c`, App-Version v1157. Nur Analyse: Am App-Code, an den Regeln und an den Daten wurde nichts geändert.
Geprüft wurden die Web-App (`src/`, `sw.js`), die iPhone-App (`apple/`), die Firestore- und Storage-Regeln (`regeln/`), die Functions (`functions/`) und die Tests (`tests/`, GitHub Actions).

## Wie man diesen Bericht liest

Jeder Fund hat eine Kennung (z. B. **W1** = Web, **D2** = Daten/Kosten, **S1** = Sicherheit, **I1** = iPhone, **T1** = Tests) und fünf Angaben:

- **Fundstelle:** Datei und Zeile, damit ein Thread sofort weiß, wo er anfangen muss.
- **Regelquelle:** Welcher anerkannte Maßstab das so empfiehlt (Google/web.dev, MDN, Firebase, Apple, OWASP …). Links stehen unten unter „Quellen“.
- **Nutzen:** Was du als Nutzer oder als Betreiber davon merkst.
- **Aufwand:** **klein** (ein Thread, unter einem Tag), **mittel** (ein Thread, mehrere Tage), **groß** (Umbau in Stufen).
- **Priorität:** **P1** = bald angehen (hoher Nutzen oder Risiko), **P2** = einplanen, **P3** = bei Gelegenheit.

Teilberichte:
1. [Web-App: Leistung und Codequalität](1-web-app.md)
2. [Daten und Kosten (Firestore, Functions)](2-daten-kosten.md)
3. [Sicherheit](3-sicherheit.md)
4. [iPhone-App](4-iphone-app.md)
5. [Tests und Arbeitsablauf](5-tests-ablauf.md)

## Das Wichtigste in fünf Sätzen

1. Die App funktioniert und ist an vielen Stellen sorgfältig gebaut (Regeln mit Tests, Fehlerfänger, Notbremse für Kosten, saubere Swift-6-Basis in der iPhone-App).
2. Die Web-App ist **zu schwer**: eine einzige Datei mit 4,4 MB (1,3 MB gepackt), davon fast 1 MB Gestaltung (CSS). Schon die Anmeldeseite braucht auf einem langsameren Handy gemessen rund eine Sekunde nur für das Berechnen der Gestaltung.
3. Bei den **Kosten** gibt es zwei schnelle Hebel: Jede Reise-Speicherung löst drei Server-Funktionen aus, eine davon (Vergleichsprüfung) schreibt jedes Mal in dasselbe Dokument. Und der Online-Status schreibt jede Minute je aktiver Person.
4. Bei der **Sicherheit** gibt es kein offenes Loch, das ich gefunden habe. Die größte Lücke ist, dass App Check noch nicht erzwungen ist. Dadurch kann z. B. ein Fremder die Tagesgrenze der Passwort-Mails ausschöpfen.
5. Die **Klicktests sind meistens rot** (von den letzten 100 Läufen 28 grün, 43 rot, 27 abgebrochen), fast immer wegen einzelner wackeliger Tests. Damit verliert „rot“ seine Warnwirkung.

## Alle Funde nach Priorität

| Kennung | Fund (kurz) | Nutzen | Aufwand | Prio |
|---|---|---|---|---|
| S1 | App Check erzwingen, Functions mit `enforceAppCheck` | Schutz vor Missbrauch von Datenbank und Mail-Funktion | klein (Ferdinand-Schritt + Thread) | P1 |
| T1 | Klicktests fast immer rot durch einzelne wackelige Tests | Rot heißt wieder „echter Fehler“ | mittel | P1 |
| T2 | 3.029 feste Wartezeiten in den Tests (zusammen ~17,5 min) | Schnellere, stabilere Tests | mittel–groß | P1 |
| D2 | Jede Reise-Speicherung = 3 Server-Funktionen, `pubVergleich` schreibt immer in dasselbe Dokument | Weniger Kosten, kein Stau bei vielen Nutzern | klein | P1 |
| D1 | Reise als ein Dokument ohne Größenschutz (Grenze 1 MB) | Kein plötzliches „Speichern geht nicht“ bei großen Reisen | klein (Warnung) / groß (Umbau) | P1 |
| W1 | Web-App 4,4 MB ungepackt, nicht verkleinert (minifiziert) | Schnellerer Start, weniger Datenvolumen | mittel | P1 |
| W2 | Gestaltung (CSS) 962 KB, 9.324 Regeln, 947× `!important` | Flüssigeres Bedienen, schnellerer Start | groß (in Stufen) | P1 |
| W4 | Lange Rechenblöcke beim Start (bis 1,5 s bei langsamem Handy) | Schnell bedienbar nach dem Öffnen | Folge von W1–W3 | P1 |
| D5 | Online-Status schreibt jede Minute je Person | Bei Wachstum deutlich weniger Schreibkosten | mittel | P2 |
| D3 | Kommentare einer Reise ohne Obergrenze geladen | Weniger Lesekosten bei aktiven Reisen | klein | P2 |
| D4 | Je Reise eigene Dauer-Abfragen für Mitteilungen (Web und iPhone) | Weniger Verbindungen und Lesekosten | mittel | P2 |
| D6 | Reisefotos noch als Text (Base64) in der Datenbank | Günstiger und schneller (schon geplant) | mittel | P2 |
| W3 | Kartenprogramm (945 KB) blockiert den ersten Bildaufbau | Anmeldeseite erscheint früher | klein–mittel | P2 |
| W5 | Jede Änderung speichert alle Reisen auf einmal im Browser | Flüssiger bei vielen Reisen | mittel | P2 |
| W8 | New-York-Daten (134 KB) für alle im Programm | Kleinerer Start | klein–mittel | P2 |
| S2 | Keine Content-Security-Policy als zweite Schutzschicht | Schadcode hätte es schwerer | mittel | P2 |
| S4 | Schlüssel in `config/` für jeden Angemeldeten lesbar | Fremdnutzung der Kartendienst-Schlüssel erschwert | klein–mittel | P2 |
| S5 | Alle Profile auflistbar | Nutzerliste nicht mehr komplett abgreifbar | klein | P2 |
| I1 | `AnyView` bei Kartenmarken der iPhone-App | Flüssigere Karte | klein | P2 |
| W6 | Bereiche werden komplett neu gezeichnet (442 Stellen) | Flüssiger, weniger Springen | groß | P3 |
| W7 | Ein Skript mit 30.000 Zeilen in einem gemeinsamen Bereich | Leichter änderbar, weniger Seiteneffekte | groß | P3 |
| W9 | Jede neue Version fragt alle Grunddateien neu an | Weniger Anfragen bei Updates | mittel | P3 |
| S3 | Testzugang `?rptest` mit `eval` im Live-Code | Kleinere Angriffsfläche | klein | P3 |
| S6 | Mail-Schlüssel in Firestore statt Secret Manager | Empfohlene Ablage für Geheimnisse | klein | P3 |
| S7 | Drei Actions ohne eingeschränkte Rechte | Geringstes Recht | klein | P3 |
| I2 | Sehr große Ansichtsdateien in der iPhone-App | Weniger unnötiges Neuzeichnen | mittel | P3 |
| I3 | Lange Listen ohne „Lazy“-Bauweise prüfen | Flüssiges Scrollen bei vielen Einträgen | klein | P3 |
| I4 | Doppelte Logik Web und iPhone | Weniger Abweichungen | groß | P3 |
| T3 | Eine Testdatei mit 18.803 Zeilen | Leichter wartbar | mittel | P3 |

## Vorschlag für die Reihenfolge

- **Paket 1 „Schnell und billig“ (je klein):** S1 (sobald du App Check freigibst), D2, D1-Warnung, D3, S5, S7.
- **Paket 2 „Tests wieder verlässlich“:** T1 + T2, zuerst die Tests, die in den letzten Läufen rot waren.
- **Paket 3 „Web-App leichter“:** W1 (Live-Seite aus dem Vite-Bau verkleinert ausliefern), W3, W8, danach W2 in Stufen (doppelte Regeln und `!important` abbauen, teure Glas-Effekte zählen).
- **Paket 4 „Kosten bei Wachstum“:** D5, D4, D6 (Fotos, schon im Speicherkonzept).
- Langfristig: W6/W7 (Aufteilen in Module), I2.

## Was schon gut ist (bitte so lassen)

- **Regeln:** 802 Zeilen Firestore- und 122 Zeilen Storage-Regeln, standardmäßig verboten, mit 19 Emulator-Testdateien; Storage prüft Dateityp und Größe.
- **Kostenschutz:** Notbremse über das Budget, wenige Server-Instanzen (`maxInstances`), keine automatischen Wiederholungen.
- **Web:** Fehlerfänger (`error`, `unhandledrejection`), Firebase wird erst bei Bedarf geladen, Kartenkacheln mit Obergrenze, Hintergrund-Timer pausieren bei verdeckter App, Chat lädt nur die letzten Nachrichten.
- **Daten:** Entdecken, Stories, Markierungen und Chats haben Obergrenzen (`limit`), der Gerätespeicher von Firestore ist an.
- **iPhone-App:** Swift 6 mit strenger Prüfung der Nebenläufigkeit, `@Observable` (Apples aktuelle Empfehlung), keine erzwungenen Entpackungen (`try!`/`as!`), Bilder werden per ImageIO verkleinert, Logik als eigenes Paket mit Tests.
- **Abhängigkeiten:** `npm audit` meldet in allen vier Paketen 0 bekannte Lücken; keine Geheimnisse im Repo gefunden (der Firebase-Web-Schlüssel ist laut Firebase öffentlich vorgesehen).

## Methode

- Recherche der Maßstäbe (Quellen unten), dann Durchsicht des Codes mit Zählungen (`grep`), gezielten Stichproben und einer Messung: Web-App lokal im iPhone-Format (Chromium, Firebase gesperrt, Anmeldeseite), einmal normale und einmal vierfach gedrosselte Rechenleistung (entspricht grob einem älteren Mittelklasse-Handy).
- Klicktest-Ergebnisse der letzten 100 Läufe über die GitHub-Schnittstelle.
- Grenzen: Keine Messung mit echten Konten und echten Daten (Daten bestehender Konten werden nicht angefasst). Die iPhone-App konnte hier nicht übersetzt oder mit Instruments gemessen werden; die iPhone-Funde stammen aus dem Code.

## Quellen

- Google web.dev, Core Web Vitals (LCP ≤ 2,5 s, INP ≤ 200 ms, CLS ≤ 0,1): https://web.dev/articles/defining-core-web-vitals-thresholds
- Lighthouse „Avoid enormous network payloads“ (Ziel unter 1.600 KiB): https://developer.chrome.com/docs/lighthouse/performance/total-byte-weight
- web.dev, JavaScript-Start optimieren: https://web.dev/articles/optimizing-content-efficiency-javascript-startup-optimization
- web.dev, INP optimieren / lange Aufgaben: https://web.dev/articles/optimize-inp
- web.dev, Stilberechnung vereinfachen: https://web.dev/articles/reduce-the-scope-and-complexity-of-style-calculations
- Lighthouse, Render-blockierende Ressourcen: https://developer.chrome.com/docs/lighthouse/performance/render-blocking-resources
- MDN, JavaScript-Leistung: https://developer.mozilla.org/en-US/docs/Learn_web_development/Extensions/Performance/JavaScript
- MDN, Content Security Policy: https://developer.mozilla.org/en-US/docs/Web/HTTP/CSP
- Workbox Precaching (nur geänderte Dateien neu laden): https://developer.chrome.com/docs/workbox/modules/workbox-precaching
- Firebase, Firestore-Abrechnung: https://firebase.google.com/docs/firestore/pricing
- Firebase, Echtzeit-Abfragen im großen Maßstab: https://firebase.google.com/docs/firestore/real-time_queries_at_scale
- Firebase, Firestore Best Practices: https://firebase.google.com/docs/firestore/best-practices
- Firebase, Firestore-Grenzen (1 MiB je Dokument): https://firebase.google.com/docs/firestore/quotas
- Firebase, Online-Status (Presence): https://firebase.google.com/docs/firestore/solutions/presence
- Firebase Security Checklist: https://firebase.google.com/support/guides/security-checklist
- Firebase, Unsichere Regeln vermeiden: https://firebase.google.com/docs/rules/insecure-rules
- Firebase, Regeln und Abfragen (`request.query.limit`): https://firebase.google.com/docs/firestore/security/rules-query
- OWASP, DOM-based XSS Prevention: https://cheatsheetseries.owasp.org/cheatsheets/DOM_based_XSS_Prevention_Cheat_Sheet.html
- Apple WWDC23, Demystify SwiftUI performance: https://developer.apple.com/videos/play/wwdc2023/10160/
- Apple WWDC25, Optimize SwiftUI performance with Instruments: https://developer.apple.com/videos/play/wwdc2025/306/
- Apple WWDC21, Demystify SwiftUI (`AnyView`): https://developer.apple.com/videos/play/wwdc2021/10022/
- Apple WWDC23, Discover Observation in SwiftUI: https://developer.apple.com/videos/play/wwdc2023/10149
- Playwright, `waitForTimeout` (nur zum Debuggen): https://playwright.dev/docs/api/class-page#page-wait-for-timeout
- Martin Fowler, Eradicating Non-Determinism in Tests: https://martinfowler.com/articles/nonDeterminism.html
- GitHub, Rechte des `GITHUB_TOKEN`: https://docs.github.com/en/actions/security-for-github-actions/security-guides/automatic-token-authentication
