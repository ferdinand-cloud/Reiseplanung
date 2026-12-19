# Wer baut was in apple/ (parallele Threads, seit 13.12.2026)

Aktiv seit 13.12.2026 ~20:05 (höchstens vier gleichzeitig, bis das Gerüst steht): Haupt-Thread, Planer, Chat, Fotos/Profil.
Pausiert (Grundumfang fertig): Standort/Startseite, Wunschliste/Rückblick, Stories/Ankündigen. Mac-Prüfer läuft weiter.

| Bereich | Ordner/Dateien | Thread | Zweig |
|---|---|---|---|
| Gerüst, Kern, Projekt, Action | `Kern/` (bestehende Dateien), `project.yml`, `Basis.xcconfig`, `Yovamo/App/`, `Yovamo/Haupt/`, `Yovamo/Gestaltung/`, `.github/workflows/iphone-app.yml` | Native iPhone-App aufbauen (Haupt-Thread) | `iphone/haupt` |
| Karte inkl. ÖPNV | `Yovamo/Karte/`, `Kern/…/OEPNV.swift` | Haupt-Thread | `iphone/haupt` |
| Chat | `Yovamo/Chat/` (Einstieg `ChatSeite`), `Yovamo/Sicherheit/` (Melden, Blockieren, Wortfilter; von allen Bereichen genutzt); Kern `ChatFotoAnsicht.swift` (+ Tests); kleiner Eingriff `Teilen/StoryErstellen` (`startBild`, 18.12.) | Chat in der iPhone-App bauen; Fotoansicht wie WhatsApp (18.12.) | `iphone/chat` |
| Fotos, Profil | `Yovamo/Fotos/`, `Yovamo/Profil/` (Einstieg `ProfilSeite`) | Fotos und Profil in der iPhone-App bauen | `iphone/fotos-profil` |
| Planer, Tagesplan, Reise | `Yovamo/Reisen/`, `Yovamo/Planer/`; Schreibweg `ReiseSpeicher`/`ReiseAenderung` (alle Reise-Änderungen laufen hierüber) | Planer und Tagesplan in der iPhone-App bauen | `iphone/planer` |
| Standort mit Freunden, Startseite | `Yovamo/Standort/`, `Yovamo/Start/` (Einstieg auf der Karte als MapContent nach Absprache) | Standort und Startseite in der iPhone-App bauen | `iphone/standort` |
| Wunschliste, Rückblick, Nachtragen, PDF | `Yovamo/Gemerkt/`, `Yovamo/Rueckblick/` | Wunschliste und Rückblick in der iPhone-App bauen | `iphone/gemerkt` |
| Stories, Highlights, Markieren, Ankündigen | `Yovamo/Teilen/` | Stories und Ankündigen in der iPhone-App bauen | `iphone/teilen` |
| Mitverfolgen-Link, Anfragen annehmen (Beobachter) | `Yovamo/Planer/MitverfolgenSeite.swift`, `Kern/…/Mitverfolgen.swift`; kleine Eingriffe in `ReiseEinstellungen`, `ReiseModell` (vlink), `Profil/Mitteilungen` (vreq), `ReiseStory`, `TagesRueckblickSeite`/`Rueckblick` (nurErlebt), Beobachter-Weg auf der Karte (`Kern/BeobachterWeg`, `KarteSeite`, `KartenWegeModell`) (16./17.12.) | Reise mitverfolgen für Beobachter ausbauen | `iphone/beobachter` |
| Leistung (Vorladen, Bilder im Hintergrund) | `Yovamo/Leistung/`; kleine Eingriffe in `ChatMedien`/`ChatPersonen`/`GespraechModell`/`FotoLader`/`Hauptseiten` (16.12.) | Seiten der iPhone-App beim ersten Öffnen schneller | `iphone/schneller` |
| Erlaubnis Mitteilungen und Fotozugriff | `Yovamo/Profil/PushErlaubnis.swift`, `Yovamo/Fotos/MediathekZugriff.swift`; kleine Eingriffe in `GespraechAnsicht` (Abfrage beim ersten Chat), `FotoHochladen`/`FotosZuordnen`, `Einstellungen`/`GeraetEinstellungen`, `project.yml`/`Info.plist` (16.12.) | Push- und Fotozugriff in der App abfragen | `iphone/zugriff` |
| Mitteilung antippen öffnet Inhalt (18.12.) | kleine Eingriffe in `Profil/Mitteilungen.swift` (Tipp auf Zeile und auf den Hinweis oben öffnet Story, Foto mit dir, Ort/Foto, Ankündigung, Anfrage, Profil) | Mitteilung antippen öffnet Inhalt | `iphone/mitteilungen` |
| Benachrichtigung bei Chat-Reaktionen (18.12.) | Kern `ChatEreignis.swift` (+ Tests), kleine Eingriffe in `ChatDaten` (`Chat.ereignis`), `Chat/GespraechModell.reagieren`, `Chat/ChatHinweis` | Benachrichtigung bei Chat-Reaktionen | `iphone/chat-reaktion` |
| Absturz beim Start (Bezirke, 17.12.) | kleine Eingriffe in `Kern/…/Bezirke.swift`, `Karte/BezirkeEbene.swift` | iPhone-App hängt und lädt nicht mehr beheben | `iphone/absturz` |
| Kartenpunkte wie Web (Sammelkreise, Fotokreise je Ziel, Kartenflug, Intro; 18.12., Schnelllauf grün) | `Karte/KartenBilder.swift`, `Karte/KartenPunkteEbene.swift`, `Karte/KartenIntro.swift`, `Karte/SammelListe.swift`, `Kern/…/KartenBuendel.swift`; Eingriffe in `MapLibreKarte` (Punkt-Ebenen, Flug) und `KarteSeite` (Inhalt, Tipps) | iPhone-Karte an Web-App angleichen | `iphone/karte` |
| Orte-Ebene Cafés flüssig (18.12.) | kleiner Eingriff `Karte/OrteEbene.swift` (Sortwert in Stufen), Test `YovamoTests/OrteEbeneTests` | Karte mit Cafés-Ebene flüssig machen | `iphone/karte-orte` |
| Bereiche von unten hochziehen statt scrollen, Route-Knopf Ortskarte (18.12.) | kleine Eingriffe in `Gestaltung/Bausteine.swift` (`.bereich()` → `.resizes`, `bereichStufe`, `.scrolltErstHoch()`), `Planer/OrtBlatt.swift`, `Karte/OrtTrefferBlatt.swift` | Ortskarte nach oben ziehen statt scrollen | `iphone/bereich-hochziehen` (19.12.: Ziehen wieder flüssig, `stufeMelden`, `UeberBlatt` in `KarteSeite`) |
| Symbole im Tage-Menü der Karte (19.12.) | kleiner Eingriff `Karte/KartenTeile.swift` (`TagWahlMenue`: Symbole der Zeilen Teilen und Alle Tage), `Karte/ReiseMenue.swift` (Symbol „Erlebt“, Knopf „Neue Reise“ hell) | Symbole im Tage-Menü verbessern | `iphone/tage-menue` |
| TestFlight (Entitlements, Upload, 19.12.) | `Yovamo/App/Yovamo.entitlements` (nur Release: `configs › Release › CODE_SIGN_ENTITLEMENTS` in `project.yml`); `.github/workflows/testflight.yml`, `docs/TESTFLIGHT.md` | iPhone-App in TestFlight bringen | `iphone/testflight` |
| Leiste unten: Umriss-Symbole, gewählt gefüllt in Textfarbe (19.12.) | kleine Eingriffe in `Haupt/Hauptseiten.swift` (`reiter(…, gewaehlt:)`, `.tint`), `Profil/ProfilReiterBild.swift` (`ProfilReiterSymbol(gewaehlt:)`) | Leiste unten mit Umriss-Symbolen | `iphone/leiste` |

| Tagesleiste auf der Karte: Scrollen, Halten/Ziehen wie Web (19.12.) | `Karte/TagesleisteGesten.swift`, Kern `TagesleisteZiehen.swift` (+ Tests); Eingriff `Karte/KartenTeile.swift` (`KompakterPlan`), Test `KarteAblaufTests.testTagesleisteScrollenUndVerschieben` | Tagesleiste auf der iPhone-Karte reparieren | `iphone/tagesleiste` |
| Leiste nach Schließen der Kartenmenüs (19.12.) | kleine Eingriffe in `Haupt/Leiste.swift` (`ohneLeiste()` wirkt in Blättern nicht), `Gestaltung/Bausteine.swift` (Umgebung `imBlatt` in `.bereich()`), Test `KarteAblaufTests` | Leiste nach Schließen der Kartenmenüs flüssig zeigen | `iphone/leiste-kartenmenue` |
| Abrechnung je Reise (19.12.) | `Yovamo/Abrechnung/` (Einstieg `AbrechnungBlatt`), Kern `Abrechnung.swift` (+ `AbrechnungTests`); kleiner Eingriff `Reisen/ReiseSeite.swift` (Zeile „Abrechnung“ in der Insel „Reise“) | Kosten mit Mitreisenden abrechnen | `iphone/abrechnung` |
| Story-Plus wie Instagram (19.12.) | kleiner Eingriff `Profil/StoriesModell.swift` (`StoryPlus`, Lage am Bild) | Story-Plus wie bei Instagram gestalten | `iphone/story-plus` |

Regeln:
- Nur in den eigenen Ordnern ändern. Neue Kern-Logik als **neue Datei** in `Kern/Sources/YovamoKern/` mit eigenem Namen (z. B. `Chat….swift`) plus Tests in `Kern/Tests/`; bestehende Kern-Dateien, `project.yml` (z. B. neue Firebase-Produkte) und `Yovamo/Haupt/` nur nach Absprache mit dem Haupt-Thread.
- Schreiben: Reisen nur über `ReiseSpeicher` (Vertrag DATENMODELL.md „Reise schreiben ohne eigenen Filter“, Server-Filter live seit 13.12.); andere Sammlungen nach DATENMODELL.md und Regeln. Lückenliste: `LUECKEN.md`.
- Swift-6-Absturzfalle: siehe README (alles, was SwiftUI/UIKit im Hintergrund aufruft, `nonisolated`).
- Swift 6, Standard-Isolation MainActor. Swift lässt sich im Cloud-Container nicht übersetzen: Änderungen unter `apple/` nur auf den eigenen Zweig pushen (Spalte „Zweig“); die Action führt bei grün selbst in main zusammen (Ablauf: README „Zweig je Thread“). Nach jedem Push das Ergebnis für den eigenen Zweig prüfen und Fehler sofort beheben. Vor dem Push `git pull origin main` (mergen, kein Force-Push).
- Gestaltung: `Yovamo/Gestaltung/Farbe.swift` (Designsprache „Helles Glas, Pastell-Tage“), Datenmodell `docs/DATENMODELL.md`.
