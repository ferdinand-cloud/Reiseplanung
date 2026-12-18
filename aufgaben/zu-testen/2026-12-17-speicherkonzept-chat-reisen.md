# Chats lokal speichern, Reisefotos zentral

Eingang: 2026-12-17 · Quelle: Sprachchat · Thread: Chats lokal speichern, Reisefotos zentral

Prüfen: iPhone (main 68b89f60) – Reisefoto ohne WLAN → „wartet auf WLAN“, einmalige Frage mobile Daten; Chat offline senden → Uhr, nach Netz automatisch raus (auch nach Neustart); HD-Schalter beim Foto-Senden; Offline und Speicher › Chats auf diesem iPhone · Web v1147 (Chat nur Text, noch aus bis TestFlight)

Offen danach: Schritt 4 drei Bildgrößen (Freigabe Functions), 5 eigenes iCloud-Backup (Apple-Konto), 6 Server-Löschung nach TestFlight + Karte mit Zahlen. Übersicht: docs/speicherkonzept.html

## Auftrag

Speicherkonzept (Ferdinand 17.12.2026, „Ja, auch für bestehende Chats“):
- Chat wie WhatsApp: Nachrichten, Chat-Fotos, Sprache dauerhaft auf den Geräten; Server nur 30 Tage Puffer, danach löschen (kleine Vorschau/Blurhash bleibt). iCloud-Backup täglich/wöchentlich/monatlich, Option „Fotos in Mediathek sichern“, beim Senden verkleinern mit HD-Wahl.
- Web-App: Chat nur Text (letzte 30 Tage), Chat-Fotos als Blurhash mit „In der App öffnen · 30 Tage verfügbar“, Fotos senden nur in der App.
- Reisen wie Instagram: Reisefotos/Stories/Profil zentral in drei Größen (Vorschau, mittel, groß bis ~2048 px), Original nicht aufheben, Web bekommt mittlere Größe.
- Unterwegs aufgenommene Reisefotos zunächst nur auf dem Handy, später hochladen: Standard „Nur über WLAN“, „Auch mobile Daten“ einschaltbar, Pause bei Stromsparmodus/wenig Daten; beim ersten Mal ohne WLAN einmal fragen (Stil wie Fotozugriff/Push).
- Endgültiges Löschen alter Server-Daten erst nach letzter Freigabe per Karte mit Zahlen und erst, wenn Backup/lokale Speicherung live ist.
