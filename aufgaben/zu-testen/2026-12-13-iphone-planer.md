# Planer und Tagesplan in der iPhone-App bauen

Eingang: 2026-12-13 · Quelle: Sprachchat · Thread: [Planer und Tagesplan in der iPhone-App bauen](https://claude.ai/code/project/chan_01GME3cZcV3f7wrHLAnvkHqF?thread=cmsg_01GME3cZcV3f7wrHLAnvkHqFJDczA1Kvh3jXfvLMnrgqQh)
Prüfen: iPhone-App (Xcode) › Profil › + (Neue Reise / Reise nachtragen), Reise antippen: Reiseseite, Planer (Nächte −/+, Ziel gedrückt halten), Tag öffnen (Stopp gedrückt halten, Gemerkt/Ort suchen/Tagebuch, ▶ Rückblick), Ort antippen (Bewertung, Uhrzeit, Notiz, Teilen), Platzhalter wählen, Zahnrad (Name, Zeitraum, Status, Einladen, Rollen, Verlassen) · Stand 66d34b2d

## ACHTUNG: Ändern schreibt ECHT in deine Reise

Alles Bearbeiten speichert sofort (wie in der Web-App): Abhaken, Verkehrsmittel, Name/Zeitraum/Nächte/Reihenfolge der Ziele (fragt vorher, wenn Tagespläne oder Unterkünfte verschoben würden), Orte einplanen/verschieben/entfernen, Uhrzeit, Notiz, Bewertung, Tagebuch, Platzhalter wählen, Status, Was Beobachter sehen, Einladen/Rollen/Entfernen/Verlassen. Neu anlegen: Neue Reise und Reise nachtragen (erst nur für dich sichtbar). Zum Ausprobieren am besten eine neue Testreise anlegen.

Gespeichert wird nur in trips/{id}/priv/data, der Server bildet daraus die öffentliche Fassung. Bitte danach in der Web-App gegenprüfen: Haken, Verkehrsmittel und übrige Reise unverändert da, auch die Beobachter-Sicht (zweites Konto oder Freund fragen: keine Routen, nichts Privates). Schlägt Speichern fehl, kommt die Meldung „Nicht gespeichert“ und die Ansicht springt auf den Server-Stand zurück.

## Auftrag

Tagesplan (Tage, Stopps, Platzhalter mit Alternativen, Hotel, Etappen-Menü mit Routenart), Planer (Vollbildseite, Ziele/Nächte), Reiseseite und Reise-Einstellungen der nativen SwiftUI-App nach Vorbild der Web-App, eigener Ordner apple/Yovamo/Planer/. Zuerst nur lesend; Speichern erst nach dem Privatsphäre-Filter auf dem Server, abgestimmt mit dem Haupt-Thread.
