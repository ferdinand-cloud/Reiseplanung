# Adresssuche – Ziel: Logik wie Apple Karten

Ferdinand 11.12.2026: „Zukünftig soll es sein wie bei Apple Karten von der Logik her.“ Umgesetzt ist Weg A (Photon, kostenlos). Wer an der Suche arbeitet, richtet sich nach dieser Liste.

## Apple-Logik → Stand in der App

| Apple Karten | App (Photon) |
|---|---|
| Vorschläge laufend beim Tippen, Liste wird ersetzt, nie geleert | ✓ Treffer bleiben stehen, bis neue da sind; 180 ms Wartezeit, alte Anfrage wird abgebrochen (`srchWeb`, `SRAC`) |
| Kartenausschnitt/Standort = Vorrang, keine harte Grenze | ✓ für Adressen: je eine Anfrage mit Suchort (`lat/lon`, `zoom=14`, `location_bias_scale=0.2`) und eine ohne (nach Bekanntheit) – nur mit Suchort verdrängen ähnliche Treffer in der Nähe die gesuchte Adresse weiter weg ganz (12.12.2026). Innerhalb des Umkreises oben, außerhalb darunter (`srAdrMerge`). Orte (POIs) bleiben im gewählten Umkreis (eigene Einstellung) |
| Straße zuerst, dann Hausnummer; Nummer als Anfang („1“ → 1, 10, 12) | ◐ Sortierung: genaue Nummer, dann passende Anfänge – aber nur unter den Häusern, die Photon liefert (Photon ergänzt Nummern nicht) |
| Fehlende Hausnummer wird auf der Straße geschätzt | ◐ „Straße + Nummer · Lage ungefähr“ = Punkt der Straße (keine echte Interpolation) |
| Adressen mit Nadel-Symbol, Ort darunter | ✓ Gruppe „Adressen“ (`kind:"adr"`, `.sr-adr`); mit Ziffer im Suchtext direkt unter „Dein Plan & Gemerkt“ |
| Vorschläge ab 1. Zeichen | ✗ erst ab 3 Zeichen (Photon-Demoserver schonen, bei 1–2 Zeichen kaum brauchbar) |
| Suchbegriff-Vorschläge („Cafés in der Nähe“) | ✗ Photon kennt keine Suchbegriffe; die App hat dafür die Arten-Knöpfe |
| Ein gemischtes, nach Relevanz sortiertes Ergebnis | ✗ App gruppiert nach Herkunft (Plan, Adressen, Karte, Weitere) – bewusst wegen Plan/Gemerkt |
| Tippfehler, Abkürzungen („Str.“), andere Schreibweisen | ◐ Photon toleriert Tippfehler und Wortanfänge, „Str.“ nur als Anfang von „Straße“ |
| Vollständige Hausnummern (kommerzielle Daten) | ✗ nur, was in OpenStreetMap steht |

Gleiche Logik im Feld „Adresse“ des Formulars „Ort merken“ (`wAdrSearch`).

## Grenzen von Photon (Grund für späteren Wechsel auf MapKit JS)

- Öffentlicher Server photon.komoot.io: nur „in vernünftigem Maß“, ohne Garantie, Drosselung möglich. Darum Zwischenspeicher (`SRWC`) und ab 3 Zeichen.
- Hausnummern nur aus OSM; Photon-Issue #433 (unbekannte Teile ignorieren) erst in Photon 1.0.
- Nominatim ist kein Ersatz: Autovervollständigung laut Nutzungsregeln verboten.

## Später: MapKit JS (`mapkit.Search.autocomplete`)

Optionen `region` + `regionPriority`, `includeAddresses`, `includeQueries`, `includePointsOfInterest` – deckt alle ✗/◐ oben. Braucht Apple-Developer-Konto (Schlüssel/Token), 25 000 Dienstabrufe am Tag frei. Austauschpunkt in der App: `srchWeb` (Adress-Teil) und `wAdrSearch` liefern Einträge im Format von `srAdrOf` (`kind:"adr", n, sub, addr, la, lo, house, hn, approx`).
