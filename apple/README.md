# Yovamo – native iPhone-App (SwiftUI)

Das **Produkt**. Die Web-App (`index.html`, `src/`) bleibt Prototyp. Beide nutzen dasselbe Firebase (`reiseplan-849ef`)
und halten sich an den Vertrag `docs/DATENMODELL.md`. Das alte Capacitor-Gerüst in `native/` ist davon unabhängig.

## Aufbau

| Pfad | Inhalt |
|---|---|
| `project.yml` | Xcode-Projekt als Text (XcodeGen). Das `.xcodeproj` wird daraus erzeugt und nicht eingecheckt. |
| `Kern/` | Swift-Paket `YovamoKern`: Datenmodelle und Logik ohne Firebase/Oberfläche, Tests mit `swift test`. |
| `Yovamo/` | App: `App/` Start, `Konto/` Anmeldung, `Reisen/` Reisen, `Gestaltung/` Farben der Designsprache. |
| `YovamoTests/` | Tests der App (Simulator). |

Rahmen: iOS 26 (Liquid Glass von iOS), Swift 6, nur Hochformat, Firebase iOS SDK 13 per Swift Package Manager.

## Prüfen ohne Mac

Action **„iPhone-App“** (`.github/workflows/iphone-app.yml`) läuft bei jeder Änderung unter `apple/` auf einem Mac von GitHub:
`swift test` im Kern, App bauen + Tests im Simulator, Bildschirmfoto als Artefakt `iphone-app`.

## Auf dem eigenen iPhone (Mac mit Xcode)

Einmalig:
1. `brew install xcodegen`
2. Firebase-Konsole › Projekt `reiseplan-849ef` › Projekteinstellungen › „App hinzufügen“ › iOS:
   Bundle-ID `com.yovamo.app`, Spitzname „Yovamo iPhone“. Datei **`GoogleService-Info.plist`** herunterladen
   und nach `apple/Yovamo/App/` legen. Sie wird **nicht eingecheckt** (`.gitignore`): laut Firebase kein Geheimnis,
   aber für die Action unnötig, und so meldet GitHub keinen „offenen Google-Schlüssel“. Angelegt am 13.12.2026.
3. iPhone: Einstellungen › Datenschutz & Sicherheit › Entwicklermodus an (erscheint nach dem ersten Verbinden mit Xcode).

Jedes Mal:
```bash
cd ~/Projekte/Reiseplanung && git pull
cd apple && xcodegen generate && open Yovamo.xcodeproj
```
Team einmalig festlegen, damit es nach `xcodegen generate` erhalten bleibt: Datei `apple/Lokal.xcconfig` mit
`DEVELOPMENT_TEAM = <deine Team-ID>` anlegen (nicht eingecheckt). Team-ID: Xcode › Settings › Accounts › Team, oder in
Xcode einmal unter *Signing & Capabilities* das Team wählen und die ID aus der Fehlermeldung/Build-Einstellung „Development Team“ ablesen.
Dann iPhone oben auswählen, ▶︎.
Ohne bezahltes Apple-Konto läuft die App 7 Tage, danach erneut ▶︎. Kein Push, kein TestFlight.

Wer welchen Ordner baut: `ZUSTAENDIGKEIT.md`.

## Regeln für diese App

- **Schreiben** von Reisen nur nach docs/DATENMODELL.md „Reise schreiben ohne eigenen Filter“ (nur `priv/data`, Server-Filter pubSchreiben ist seit 13.12.2026 live).
- Reise-JSON: unbekannte Schlüssel nie weglassen (siehe DATENMODELL.md).
- Bilder nie per `downloadURL`, sondern `Reference.data` (Regeln).
- **App Check:** Wird es erzwungen, braucht die iPhone-App App Attest (bezahltes Konto) oder einen Debug-Token aus der Konsole – vorher prüfen, sonst ist die App ausgesperrt.
- Gestaltung: „Helles Glas, Pastell-Tage“ (`Gestaltung/Farbe.swift`), × rechts, Hauptaktion unten volle Breite. Bewegungen: iOS-eigene (System-Sheets, Wischen zurück), Ziele aus `docs/BEWEGUNG.md` gelten sinngemäß.
- **Swift 6 / MainActor-Standard – Absturzfalle:** Alles, was UIKit oder SwiftUI im Hintergrund aufruft, muss `nonisolated` sein: dynamische Farben (`UIColor { … }`), `Shape.path`, Layouts, Werte-Typen in `ForEach`/`Map`, `scrollTransition`/`visualEffect`-Closures, `TimelineView`-Inhalte. Sonst EXC_BREAKPOINT in `_dispatch_assert_queue_fail` auf `com.apple.SwiftUI.AsyncRenderer` (13.12.2026, Ursache war `Farbe.dyn`). Der Simulator-Test der Action findet das nicht immer.
