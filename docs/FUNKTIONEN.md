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
| [funktionen/04-reisen-planer.md](funktionen/04-reisen-planer.md) | Reisen-Liste, Reiseseite, Planer, Reise anlegen/bearbeiten, Einstellungen/Rollen, Flüge, Nachtragen, Rückblick, PDF |
| [funktionen/05-chat.md](funktionen/05-chat.md) | Chat-Übersicht, Gespräch, Plus-Menü, Chat-Info, Gruppen, Reisechat, Abstimmungen, Hinweise |
| [funktionen/06-profil-konto.md](funktionen/06-profil-konto.md) | Eigenes/fremdes Profil, Freunde/Follower, Mitteilungen, Konto-Seite, Highlights, Stories, Ankündigen, Markieren, Melden |
| [funktionen/07-entdecken-suche-besucht.md](funktionen/07-entdecken-suche-besucht.md) | Entdecken, Suche (Leiste), Besucht-Liste, Fotos, Kommentare, Veröffentlichen |
| [funktionen/08-standort-tavi-sonstiges.md](funktionen/08-standort-tavi-sonstiges.md) | Standort mit Freunden, Beobachter-Start, Tavi, Offline, Export |

## Fehlliste für die iPhone-App

Steht am Ende jeder Bereichsdatei und gesammelt hier (wird mit dem Dokument fertiggestellt).
