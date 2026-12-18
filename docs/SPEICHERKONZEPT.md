# Speicherkonzept (Ferdinand 17.12.2026)

Grafische Übersicht: `docs/speicherkonzept.html` (auch als Seite „Speicherkonzept Yovamo“). Wer am Speicher von Chat oder Reisefotos baut, hält sich an diese Datei und passt sie im selben Commit an.

## Grundsatz
- **Chat wie WhatsApp:** Nachrichten, Chat-Fotos, Sprachnachrichten dauerhaft auf den Geräten. Server = Puffer 30 Tage, danach bleibt nur eine unscharfe Vorschau (Blurhash). Gilt auch für bestehende Chats.
- **Reisen wie Instagram:** Reisefotos, Stories, Profilbilder dauerhaft zentral, drei Größen (Vorschau, mittel, groß ≤ ~2048 px, WebP), Original nicht aufheben, Web lädt mittel.

## iPhone-App
- Lokale Chats, Chat-Fotos und noch nicht hochgeladene Reisefotos liegen in **Application Support** (übersteht App-Updates, im normalen iPhone-iCloud-Backup), **nie in Caches**.
- **Postausgang:** offline Gesendetes bleibt mit kleiner Uhr in einem festen Ordner und geht automatisch raus, sobald Netz da ist, auch nach Neustart.
- Senden verkleinert Fotos, HD-Wahl; Option „Fotos automatisch in Mediathek sichern“.
- **Reisefotos später hochladen** (gebaut 17.12., `Fotos/HochladenWarteschlange.swift`, Kern `HochladenRegel`): Standard „Nur über WLAN“, „Auch mobile Daten“ in Einstellungen › Offline und Speicher; ohne WLAN beim ersten Mal einmal fragen; Pause bei Stromsparmodus und „Wenig Daten“; „Jetzt hochladen“ von Hand. Erst hochladen, dann in der Reise zuordnen; ein Fotospot entsteht sofort.
- Backup: jetzt iPhone-Backup; eigenes iCloud-Backup (täglich/wöchentlich/monatlich, CloudKit) erst mit Apple-Entwicklerkonto.

## Web-App
- Chat nur Text der letzten 30 Tage; Chat-Fotos als unscharfe Vorschau mit „In der App öffnen · 30 Tage verfügbar“; Fotos senden nur in der App. Reisefotos in mittlerer Größe.
- Stand 17.12.2026: gebaut in `src/teile/08k-chat-nurtext.js` (v1147), **noch ausgeschaltet** (`CHTXT_AN=false`) bis Ferdinand den Zeitpunkt wählt; Test „Speicherkonzept: Chat nur Text“.

## Löschen auf dem Server (Sperre)
- Alte Chats/Medien bleiben auf dem Server, bis der **Wechsel auf TestFlight** erledigt ist (Neuinstallation kann lokale Daten löschen; Ferdinand 17.12.).
- Danach: Entscheidungskarte mit Zahlen (wie viel wird gelöscht), erst dann Aufräum-Lauf und 30-Tage-Puffer (Firestore TTL, Storage-Lebenszyklus `chats/` > 30 Tage). Regeln/Functions nur über die Action mit Freigabe.

## Reihenfolge
1. Reisefotos später hochladen (iPhone) · 2. Chat dauerhaft auf dem iPhone + Postausgang + Blurhash + HD · 3. Web Chat nur Text · 4. Drei Größen per Function · 5. Backup · 6. Server-Puffer 30 Tage (gesperrt bis TestFlight).

## Offene Lücken aus dem Entscheidungsbaum (17.12.2026)
- ~~Chat-Fotos/Sprache offline gesendet: liegen nur im Arbeitsspeicher~~ → Postausgang-Ordner gebaut (Schritt 2b).
- ~~Nachrichten/Fotos/Sprache nur auf dem iPhone, wenn man den Chat geöffnet bzw. das Foto angetippt hat~~ → Abgleich aller Chats gebaut (Schritt 2d, `ChatAbgleich`, Sprachnachrichten jetzt auch dauerhaft in `ChatTonAblage`).
- „Für alle löschen“ gibt es in beiden Apps nicht (nur „Für dich löschen“ = verbergen) → keine Lücke.
- ~~Chat-Fotos: 500-MB-Grenze löscht älteste~~ → ENTSCHIEDEN 17.12. 14:49 „Nie von selbst löschen“ (wie WhatsApp), gebaut: Grenze weg, Offline und Speicher › Chats auf diesem iPhone (je Chat/alle von Hand löschen).
- Reisefotos: echtes Hochladen im Hintergrund (iOS-Hintergrundaufgabe) fehlt; Kamerafotos zusätzlich in Mediathek sichern anbieten.
