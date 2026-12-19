# Funktionen je Seite (Web-App und iPhone-App)

Verbindliche Beschreibung, **wie jede Seite, jeder Bereich von unten, jedes Menü und jedes Pop-up funktioniert** – für die Web-App
(`index.html`, Quelle `src/`) und die iPhone-App (`apple/Yovamo`), später auch Android. Ferdinand 13.12.2026: „Das muss sehr detailliert
aufgeschrieben werden … Wenn wir was verändern, muss es in der Dokumentation auch angepasst werden.“

## Pflicht (wie bei `docs/BEWEGUNG.md`)

- Wer eine Funktion, Geste, ein Menü, einen Menüeintrag, eine Rückfrage oder einen Zustand **in der Web-App oder der iPhone-App** ändert, neu baut oder entfernt,
  passt die betroffene Zeile hier bzw. in `docs/funktionen/` **im selben Commit** an (Spalte Web und/oder iPhone).
- Neue Seite / neuer Bereich: eigener Abschnitt nach dem Muster unten.
- Baut ein iPhone-Thread eine Zeile nach, setzt er die Spalte iPhone auf ✅ (mit Datei) und streicht den Punkt in der Fehlliste.
- Grundlage ist immer der Code, nicht die Erinnerung.

## Legende

Jeder Abschnitt hat: **Herkunft** (wie man hinkommt) · **Aufbau** (was wo liegt) · Tabelle der Bedienelemente und Gesten ·
**Menüs** mit allen Einträgen · **Zustände** (leer, laden, Fehler, Rolle, Ansicht/Bearbeiten, eigen/fremd) · **Speichern** (Firestore, Verweis `docs/DATENMODELL.md`) ·
**Zurück** (wohin Schließen, Zurück, Wischen führen).

Spalten der Tabellen:

| Spalte | Bedeutung |
| --- | --- |
| Element / Geste | Knopf, Zeile, Geste (Tippen, Halten, Ziehen, Wischen ←→↑↓, Pinch, erneut antippen) |
| Ort · Symbol | Position auf der Seite und Symbol bzw. Beschriftung |
| Wirkung | was passiert, inkl. Rückfrage und was gespeichert wird |
| Web | Quelle im Code (`datei.js` · Funktion/Aktion) · **G** = im iPhone-Format live/im Testbrowser durchgeklickt, **C** = nur aus dem Code gelesen, **T** = von einem Klicktest in `tests/smoke.mjs` abgedeckt (Testname in Klammern) |
| iPhone | ✅ vorhanden (Datei) · ❌ fehlt · ⚠️ abweichend (wie) · ➖ entfällt bewusst (Entscheidung) |

Die iPhone-Spalte beschreibt die **Funktion**, nicht das Aussehen: Nach Ferdinands Formel (13.12.2026) gilt **Aufbau = Web-App; Glas, Farben,
Tempo und Gesten = Apple**. Eine Web-Geste (z. B. eigenes Wegwischen) gilt am iPhone als vorhanden, wenn die passende Apple-Geste dasselbe bewirkt.

## Inhalt

| Datei | Bereich |
| --- | --- |
| [funktionen/01-grundgeruest.md](funktionen/01-grundgeruest.md) | Start, Anmeldung, Leiste unten, Seitenwechsel, Zurück/Verlauf, Wegwischen, Zurückwischen, Meldungen, Rückfragen |
| [funktionen/02-karte.md](funktionen/02-karte.md) | Kartenseite, Kartenknöpfe, Reise-Menü, Ebenen, Kartenpunkte, Ortskarte, Ort-Detail, Etappen, ÖPNV, Navigation |
| [funktionen/03-tagesplan.md](funktionen/03-tagesplan.md) | Tagesplan-Bereich, Tag wählen, Stopps (Halten + Verschieben), Gemerkt, Unterkünfte, Platzhalter, Gruppen, Tagebuch, Einplanen |
| [funktionen/04-reisen-planer.md](funktionen/04-reisen-planer.md) | Reisen-Liste, Reiseseite, Planer, Reise anlegen/bearbeiten, Einstellungen/Rollen, Flüge, Nachtragen, Rückblick, PDF, Abrechnung |
| [funktionen/05-chat.md](funktionen/05-chat.md) | Chat-Übersicht, Gespräch, Plus-Menü, Chat-Info, Gruppen, Reisechat, Abstimmungen, Hinweise |
| [funktionen/06-profil-konto.md](funktionen/06-profil-konto.md) | Eigenes/fremdes Profil, Freunde/Follower, Mitteilungen, Konto-Seite, Highlights, Stories, Ankündigen, Markieren, Melden |
| [funktionen/07-entdecken-suche-besucht.md](funktionen/07-entdecken-suche-besucht.md) | Entdecken, Suche (Leiste), Besucht-Liste, Fotos, Kommentare, Veröffentlichen |
| [funktionen/08-standort-tavi-sonstiges.md](funktionen/08-standort-tavi-sonstiges.md) | Standort mit Freunden, Beobachter-Start, Tavi, Offline, Export |

## Fehlliste für die iPhone-App

Gesammelt nach Bereich und zuständigem Thread. Einzelheiten und Abschnittsnummern stehen in der jeweiligen Datei. Wer einen Punkt baut, streicht ihn hier und dort.

### Wichtigste Lücken (zuerst)

1. **Halten und Ziehen**: ~~kompakter Plan~~, ~~Plan-Bereich~~, ~~Ort auf der Karte verschieben~~ gebaut (13.12.); ~~Kartenpunkt in die Tageslinie ziehen~~ gebaut; offen: Hotel im Plan ziehen, auf Platzhalter ziehen (03 Nr. 3–4)
2. **Wischen an Stopp-Zeilen** (links→rechts Gemerkt, rechts→links Löschen) und Menü „Aus Tag n entfernen“ (03 Nr. 2, 5)
3. **Meldungen mit Rückgängig** nach Löschen/Verschieben/Einplanen (01 Nr. 4, 03 Nr. 6, 06 Nr. 1)
4. **Eigene Navigation** statt Übergabe an Apple Karten (02 Nr. 3, 03 Nr. 8, 05 Nr. 6), Entscheidung nötig
5. ~~**Halten auf leerer Karte** = „Markierter Punkt“ (02 Nr. 2)~~ gebaut, Wegpunkt offen

### Karte/ÖPNV → Haupt-Thread

[02 Karte](funktionen/02-karte.md#fehlliste-iphone-karteöpnv--haupt-thread) Nr. 1–10 · [03 Tagesplan](funktionen/03-tagesplan.md) Nr. 1–3, 10, 15 (Tageslinie, kompakter Plan) · [01 Grundgerüst](funktionen/01-grundgeruest.md) Nr. 4–8 · [08](funktionen/08-standort-tavi-sonstiges.md) Nr. 1, 3

### Planer/Tagesplan → Thread „Planer und Tagesplan“

[03 Tagesplan](funktionen/03-tagesplan.md) Nr. 4–9, 11–14, 16 · [04 Reisen/Planer](funktionen/04-reisen-planer.md) Nr. 2, 3, 4, 5, 7 · Offline-Paket [04](funktionen/04-reisen-planer.md) Nr. 1

### Chat → Thread „Chat in der iPhone-App“

[05 Chat](funktionen/05-chat.md) Nr. 1–7 (vor allem Ziehen = Antworten, Banner in der App, ungelesene Zahl am Reiter)

### Fotos/Profil/Entdecken → Thread „Fotos und Profil“

[06 Profil/Konto](funktionen/06-profil-konto.md) Nr. 1–6 · [07 Entdecken/Suche/Besucht](funktionen/07-entdecken-suche-besucht.md) Nr. 1, 2, 4, 5 · [01](funktionen/01-grundgeruest.md) Nr. 1–3, 9 (Konto erstellen, Passwort vergessen, Profil-Reiter)

### Standort (pausiert)

[08](funktionen/08-standort-tavi-sonstiges.md) Nr. 2, 5 (Teilen mit Mitreisenden, Privatsphäre-Modus, ausblenden)

### Stories/Teilen (pausiert)

[07](funktionen/07-entdecken-suche-besucht.md) Nr. 4 · [06](funktionen/06-profil-konto.md) Nr. 5 · Listen-Link empfangen [08](funktionen/08-standort-tavi-sonstiges.md) 8.4

### Gemerkt/Rückblick → Thread „Wunschliste und Rückblick“

[03](funktionen/03-tagesplan.md) Nr. 12 (Gemerkt ordnen/filtern) · [07](funktionen/07-entdecken-suche-besucht.md) Nr. 3 (Ziele) · Sicherung/Export [08](funktionen/08-standort-tavi-sonstiges.md) Nr. 4
