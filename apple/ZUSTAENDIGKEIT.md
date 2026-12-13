# Wer baut was in apple/ (parallele Threads, seit 13.12.2026)

| Bereich | Ordner/Dateien | Thread |
|---|---|---|
| Gerüst, Kern, Projekt, Action | `Kern/` (bestehende Dateien), `project.yml`, `Basis.xcconfig`, `Yovamo/App/`, `Yovamo/Haupt/`, `Yovamo/Gestaltung/`, `.github/workflows/iphone-app.yml` | Native iPhone-App aufbauen (Haupt-Thread) |
| Karte inkl. ÖPNV | `Yovamo/Karte/`, `Kern/…/OEPNV.swift` | Haupt-Thread |
| Chat | `Yovamo/Chat/` (Einstieg `ChatSeite`), `Yovamo/Sicherheit/` (Melden, Blockieren, Wortfilter; von allen Bereichen genutzt) | Chat in der iPhone-App bauen |
| Fotos, Profil | `Yovamo/Fotos/`, `Yovamo/Profil/` (Einstieg `ProfilSeite`) | Fotos und Profil in der iPhone-App bauen |
| Planer, Tagesplan, Reise | `Yovamo/Reisen/`, `Yovamo/Planer/`; Schreibweg `ReiseSpeicher`/`ReiseAenderung` (alle Reise-Änderungen laufen hierüber) | Planer und Tagesplan in der iPhone-App bauen |
| Standort mit Freunden, Startseite | `Yovamo/Standort/`, `Yovamo/Start/` (Einstieg auf der Karte als MapContent nach Absprache) | Standort und Startseite in der iPhone-App bauen |
| Wunschliste, Rückblick, Nachtragen, PDF | `Yovamo/Gemerkt/`, `Yovamo/Rueckblick/` | Wunschliste und Rückblick in der iPhone-App bauen |
| Stories, Highlights, Markieren, Ankündigen | `Yovamo/Teilen/` | Stories und Ankündigen in der iPhone-App bauen |

Regeln:
- Nur in den eigenen Ordnern ändern. Neue Kern-Logik als **neue Datei** in `Kern/Sources/YovamoKern/` mit eigenem Namen (z. B. `Chat….swift`) plus Tests in `Kern/Tests/`; bestehende Kern-Dateien, `project.yml` (z. B. neue Firebase-Produkte) und `Yovamo/Haupt/` nur nach Absprache mit dem Haupt-Thread.
- Schreiben: Reisen nur über `ReiseSpeicher` (Vertrag DATENMODELL.md „Reise schreiben ohne eigenen Filter“, Server-Filter live seit 13.12.); andere Sammlungen nach DATENMODELL.md und Regeln. Lückenliste: `LUECKEN.md`.
- Swift-6-Absturzfalle: siehe README (alles, was SwiftUI/UIKit im Hintergrund aufruft, `nonisolated`).
- Swift 6, Standard-Isolation MainActor. Swift lässt sich im Cloud-Container nicht übersetzen: nach jedem Push das Ergebnis der Action „iPhone-App“ prüfen und Fehler sofort beheben. Vor dem Push `git pull` (mergen, kein Force-Push).
- Gestaltung: `Yovamo/Gestaltung/Farbe.swift` (Designsprache „Helles Glas, Pastell-Tage“), Datenmodell `docs/DATENMODELL.md`.
