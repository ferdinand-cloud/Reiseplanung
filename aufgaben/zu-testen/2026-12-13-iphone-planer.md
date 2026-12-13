# Planer und Tagesplan in der iPhone-App bauen

Eingang: 2026-12-13 · Quelle: Sprachchat · Thread: [Planer und Tagesplan in der iPhone-App bauen](https://claude.ai/code/project/chan_01GME3cZcV3f7wrHLAnvkHqF?thread=cmsg_01GME3cZcV3f7wrHLAnvkHqFJDczA1Kvh3jXfvLMnrgqQh)
Prüfen: iPhone-App (Xcode) › Profil › Reise antippen: Reiseseite, Planer, Tag öffnen, Weg antippen (Etappen-Menü), Platzhalter, Unterkünfte, Zahnrad · Stand FREIGABE

## ACHTUNG: diese drei Funktionen schreiben ECHT in deine Reise

1. Tagesplan › Ort antippen › unten „Abhaken“ (und „Erledigt · zurücknehmen“)
2. Tagesplan › Weg antippen › Verkehrsmittel wählen (Auto/Zu Fuß/ÖPNV/Rad)
3. Planer › Etappe zwischen zwei Zielen antippen › Verkehrsmittel wählen

Gespeichert wird nur in trips/{id}/priv/data, der Server bildet daraus die öffentliche Fassung. Bitte danach in der Web-App gegenprüfen: Haken, Verkehrsmittel und übrige Reise unverändert da, auch die Beobachter-Sicht (zweites Konto oder Freund fragen: keine Routen, nichts Privates). Schlägt Speichern fehl, kommt die Meldung „Nicht gespeichert“ und die Ansicht springt auf den Server-Stand zurück.

## Auftrag

Tagesplan (Tage, Stopps, Platzhalter mit Alternativen, Hotel, Etappen-Menü mit Routenart), Planer (Vollbildseite, Ziele/Nächte), Reiseseite und Reise-Einstellungen der nativen SwiftUI-App nach Vorbild der Web-App, eigener Ordner apple/Yovamo/Planer/. Zuerst nur lesend; Speichern erst nach dem Privatsphäre-Filter auf dem Server, abgestimmt mit dem Haupt-Thread.
