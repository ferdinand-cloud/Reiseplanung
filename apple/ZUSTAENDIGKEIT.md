# Wer baut was in apple/ (parallele Threads, seit 13.12.2026)

| Bereich | Ordner/Dateien | Thread |
|---|---|---|
| Gerüst, Kern, Projekt, Action | `Kern/` (bestehende Dateien), `project.yml`, `Basis.xcconfig`, `Yovamo/App/`, `Yovamo/Haupt/`, `Yovamo/Gestaltung/`, `.github/workflows/iphone-app.yml` | Native iPhone-App aufbauen (Haupt-Thread) |
| Karte inkl. ÖPNV | `Yovamo/Karte/`, `Kern/…/OEPNV.swift` | Haupt-Thread |
| Chat | `Yovamo/Chat/` (Einstieg `ChatSeite`), `Yovamo/Sicherheit/` (Melden, Blockieren, Wortfilter; von allen Bereichen genutzt) | Chat in der iPhone-App bauen |
| Fotos, Profil | `Yovamo/Fotos/`, `Yovamo/Profil/` (Einstieg `ProfilSeite`) | Fotos und Profil in der iPhone-App bauen |
| Planer, Tagesplan, Reise | `Yovamo/Reisen/`, `Yovamo/Planer/` | Planer und Tagesplan in der iPhone-App bauen |

Regeln:
- Nur in den eigenen Ordnern ändern. Neue Kern-Logik als **neue Datei** in `Kern/Sources/YovamoKern/` mit eigenem Namen (z. B. `Chat….swift`) plus Tests in `Kern/Tests/`; bestehende Kern-Dateien, `project.yml` (z. B. neue Firebase-Produkte) und `Yovamo/Haupt/` nur nach Absprache mit dem Haupt-Thread.
- **Nur lesen**, bis der Privatsphäre-Filter auf dem Server läuft (Backend-Plan Schritt 4, Phase 2). Kein Schreiben in Firestore/Storage aus der App ohne Freigabe.
- Swift 6, Standard-Isolation MainActor. Swift lässt sich im Cloud-Container nicht übersetzen: nach jedem Push das Ergebnis der Action „iPhone-App“ prüfen und Fehler sofort beheben. Vor dem Push `git pull` (mergen, kein Force-Push).
- Gestaltung: `Yovamo/Gestaltung/Farbe.swift` (Designsprache „Helles Glas, Pastell-Tage“), Datenmodell `docs/DATENMODELL.md`.
