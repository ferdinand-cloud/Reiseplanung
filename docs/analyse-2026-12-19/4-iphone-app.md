# Teil 4 – iPhone-App (`apple/`)

Zurück zum [Gesamtbericht](0-gesamtbericht.md).

Umfang: 372 Swift-Dateien, rund 72.600 Zeilen App-Code (davon 19.100 im Logik-Paket `Kern/`) und 7.300 Zeilen Tests.
Maßstab: Apple WWDC21 „Demystify SwiftUI“, WWDC23 „Demystify SwiftUI performance“ und „Discover Observation“, WWDC25 „Optimize SwiftUI performance with Instruments“.
Grenze: Hier konnte die App nicht übersetzt und nicht mit Instruments gemessen werden. Die Funde stammen aus dem Code und sollten am Mac mit Instruments (SwiftUI-Vorlage) bestätigt werden.

**Gesamteindruck: solide Basis.** Swift 6 mit strenger Prüfung der Nebenläufigkeit (`project.yml`: `SWIFT_VERSION 6.0`), 62× `@Observable` und kein einziges altes `ObservableObject` (Apples aktuelle Empfehlung, weil Ansichten dann nur bei tatsächlich gelesenen Werten neu zeichnen), keine `try!`/`as!`, keine `print`-Ausgaben, Bilder werden mit ImageIO verkleinert (`Fotos/FotoLader.swift`, `FotoHochladen.swift`), Chat lädt seitenweise (`GespraechModell.swift:79`, `limit(toLast:)`), Firestore-Gerätespeicher 512 MB (`App/FirebaseStart.swift:37`).

---

### I1 – `AnyView` bei den Kartenmarken · P2 · Aufwand klein
- **Fundstelle:** `apple/Yovamo/Karte/KarteSeite.swift:650 ff.` `markenAnsicht(_:) -> AnyView` (mehrere `return AnyView(...)`).
- **Was das heißt:** `AnyView` versteckt vor SwiftUI, welche Art Ansicht dahinter steckt. SwiftUI kann dann schlechter erkennen, was gleich geblieben ist, und baut eher neu. Kartenmarken werden beim Verschieben und Zoomen sehr oft gezeichnet.
- **Regelquelle:** Apple WWDC21 „Demystify SwiftUI“ (`AnyView` vermeiden, stattdessen `@ViewBuilder` mit `if`/`switch`).
- **Nutzen:** Flüssigere Karte, weniger Akku.
- **Vorschlag:** Funktion als `@ViewBuilder` schreiben. Die übrigen ~110 `AnyView` liegen fast alle in Vorschau-Dateien (`*Vorschau.swift`) und sind unkritisch.

### I2 – Sehr große Ansichten · P3 · Aufwand mittel
- **Fundstelle:** `Karte/KarteSeite.swift` (1.966 Zeilen), `Chat/GespraechAnsicht.swift` (1.360), `Karte/KartenTeile.swift` (1.334), `Planer/TagesplanSeite.swift` (1.181), `Chat/NachrichtAnsicht.swift` (1.119).
- **Was das heißt:** Je mehr Zustand eine einzelne Ansicht liest, desto öfter wird ihr ganzer `body` neu berechnet, auch wenn sich nur ein kleiner Teil ändert.
- **Regelquelle:** Apple WWDC23 „Demystify SwiftUI performance“ (kleine Ansichten mit wenigen Abhängigkeiten, `body` billig halten); WWDC25 (Instruments zeigt, welche Ansichten zu oft neu berechnet werden).
- **Vorschlag:** Am Mac einmal mit Instruments › SwiftUI messen (Karte bewegen, Chat scrollen, Tagesplan umsortieren). Nur die Ansichten aufteilen, die dort auffallen.

### I3 – Lange Listen ohne „Lazy“-Bauweise prüfen · P3 · Aufwand klein
- **Fundstelle:** 126× `ScrollView`, nur 12× `LazyVStack` (dazu 29 `LazyVGrid` und mehrere `List`). Dateien mit mehreren `ForEach` in einer `ScrollView` ohne Lazy-Bauweise: z. B. `Planer/PlanerSeite.swift`, `Planer/TagesRueckblickSeite.swift`, `Planer/UnterkuenfteSeite.swift`, `Entdecken/EntdeckenTeile.swift`, `Chat/OrtKommentare.swift`.
- **Was das heißt:** In einer normalen `VStack` baut SwiftUI alle Einträge sofort, auch die unsichtbaren. Bei kurzen Listen ist das egal, bei langen (viele Orte, viele Kommentare) kostet es spürbar Zeit beim Öffnen.
- **Regelquelle:** Apple „Creating performant scrollable stacks“ (SwiftUI-Doku) / WWDC23.
- **Vorschlag:** Nur dort auf `LazyVStack` umstellen, wo die Liste unbegrenzt wachsen kann.

### I4 – Doppelte Logik in Web und iPhone · P3 · Aufwand groß
- **Fundstelle:** Gleiche Regeln sind zweimal programmiert, z. B. Privatsphäre-Filter und Freigaben (`Kern/Sources/YovamoKern/ReiseQuelle.swift`, `Freigabe.swift` und Web `pubOf`/`privSet`), Mitteilungs-Abfragen (`Profil/Mitteilungen.swift` und Web `06-kommentare-entdecken.js`).
- **Was das heißt:** Jede Änderung muss zweimal gleich gemacht werden; Abweichungen fallen erst spät auf. Der Server-Filter (`pubSchreiben`, 13.12.) und `docs/DATENMODELL.md` mildern das schon.
- **Vorschlag:** Regeln, die über Rechte und Privatsphäre entscheiden, nach und nach in den Server verlagern (wie `pubOf`). Gemeinsame Testfälle (gleiche Eingabe, gleiches Ergebnis in Web und Swift) als Vertrag.

### I5 – Gleiche Kostenmuster wie im Web
- Kommentar-Abfragen je Reise für Mitteilungen und `planIn`/`planTips` ohne `limit` (`Profil/Mitteilungen.swift:74, 84, 151–155`): siehe D4 in [Teil 2](2-daten-kosten.md).
- App Check fehlt in der iPhone-App noch: siehe S1 in [Teil 3](3-sicherheit.md).

## Gut gelöst
- `@Observable` überall, `@MainActor` für Modelle (111×), Hintergrundarbeit in `Task.detached` (39×).
- Logik im Paket `Kern/` mit eigenen Tests, dazu `LeistungTests.swift` und Oberflächentests (`YovamoUITests`).
- Speicherkonzept: lokale Chats in Application Support, Postausgang, Hochladen nur über WLAN (`docs/SPEICHERKONZEPT.md`).
