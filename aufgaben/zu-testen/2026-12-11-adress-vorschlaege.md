# Adress-Vorschläge beim Tippen zeigen

Eingang: 2026-12-11 · Quelle: Projektchat · Thread: https://claude.ai/code/project/chan_01GME3cZcV3f7wrHLAnvkHqF?thread=cmsg_01GME3cZcV3f7wrHLAnvkHqFR3uwXXf8a3WaGbvQVxSUGD

Entschieden: 2026-12-11 – A Photon richtig nutzen, Logik so nah wie möglich an Apple Karten (Grenzen: docs/ADRESSSUCHE.md)
Nicht ok: 2026-12-11 – Vorschläge beim zügigen Tippen unter „Adressen“, „Lage ungefähr“ bei fehlender Hausnummer und Vorschläge im Feld Adresse (Ort merken) funktionieren. Aber: Mit eingestelltem Umkreis 5 km erscheinen Adressen außerhalb des Umkreises nicht – sie sollten laut Entscheidung A nur weiter unten stehen. Ferdinand vermutete, die Suche lief evtl. noch; bitte prüfen.
Prüfen: Umkreis 5 km einstellen, eine Adresse in einer anderen Stadt tippen – sie erscheint unter „Adressen“ unterhalb der nahen Treffer · v1115

## Ursache (Code, Stand 11.12.2026)

Kartensuche `srchWeb` (src/teile/10-karte.js) und Eingabe (18-aktionen.js, `srchIn`):
1. Jeder Tastendruck leert die Web-Treffer (`srch.web = []`) und startet den 350-ms-Wecker neu. Antworten von Photon werden verworfen, sobald sich der Text geändert hat. Beim zügigen Tippen kommt also nie ein Ergebnis an – erst wenn man aufhört, also bei der fertigen Adresse.
2. Harte Grenze: `bbox` + `srInRad` (Standard 10 km um Kartenmitte) – Adressen außerhalb fallen weg, statt nur weiter unten zu stehen.
3. Photon ergänzt Hausnummern nicht als Anfang („Torstraße 1“ findet nicht „Torstraße 12“) und findet Hausnummern, die in OSM fehlen, gar nicht (Photon-Issue #433, behoben erst in Photon 1.0).
4. Adressen erscheinen mit Kategorie-Symbol „Sehenswert“ unter „Weitere Orte“ – nicht als Adresse erkennbar.
5. Das Feld „Adresse“ im Ort-Formular (`wAddr`, 17-wunschliste-reise.js) hat gar keine Vorschläge.

## Wie Apple Karten / Google Maps es machen

- Vorschläge ab dem 1.–2. Zeichen, Liste wird beim Tippen laufend ersetzt, nie geleert.
- Gemischte Liste: Orte, Adressen, Straßen, Suchbegriffe („Cafés“) – Adressen mit Nadel-Symbol und Ort darunter.
- Nähe zum sichtbaren Kartenausschnitt und Standort zählt als Vorrang (Bias), nicht als Grenze (MapKit `region` + `regionPriority`, Google `locationBias`).
- Straße zuerst, dann Hausnummer: „Torstr 1“ → „Torstraße 1, 10, 12 …“; fehlt die Nummer in den Daten, wird sie auf der Straße geschätzt.
- Erst beim Antippen wird der genaue Punkt geholt (Google: Sitzung aus Vorschlägen + Details).

## Vorschläge

A (empfohlen, 0 €): Photon richtig nutzen – alte Treffer stehen lassen bis neue da sind, 150 ms statt 350 ms, ältere Anfrage abbrechen statt Ergebnis wegwerfen; Kartenmitte nur als Vorrang (lat/lon + zoom) statt 10-km-Grenze für Adressen; Adressen eigene Gruppe „Adressen“ mit Nadel; Hausnummer-Ergänzung: Straße + getippte Nummer als Vorschlag, fehlt die Nummer, Punkt auf der Straße („ungefähr“); dieselbe Suche auch im Feld „Adresse“ und bei „Anderen Ort suchen“. Grenze: Photon-Demoserver nur „in vernünftigem Maß“, ohne Garantie; später eigener Photon-Server möglich.
B: Apple MapKit JS Autocomplete (Qualität wie Apple Karten, 25 000 Dienstabrufe/Tag frei) – braucht Apple-Developer-Konto (noch offen).
C: Google Places Autocomplete – beste Adressen, aber kostenpflichtig je Anfrage und EWR-Regeln (Places-Inhalte nicht mit Karte) – nicht empfohlen.
Nominatim scheidet aus: Autovervollständigung laut Nutzungsregeln verboten.
