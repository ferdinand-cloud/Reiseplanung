# Apple-Watch-App Yovamo – Funktionsumfang

Stand 13.12.2026 · Thread „Funktionen der Apple-Watch-App festlegen“ · Umfang freigegeben, noch nichts gebaut.
Recherche: Projektdatei `watch-app/recherche.md` · Entwurfsbilder: `watch-app/entwurf/` (uebersicht.png, 01–09, Quelle in `quelle/`).

## Grundsatz
- Auf der Uhr steht nur das Nächste und das Jetzt. Geplant wird auf dem iPhone. Fotos, Entdecken, Stories, Profil und der volle Chat bleiben auf dem iPhone.
- Daten kommen vom iPhone (WatchConnectivity, nur der heutige Tag als kleines Paket). Firebase läuft auf watchOS nur mit Community-Support, deshalb nicht direkt auf der Uhr.
- Design: watchOS-Liquid-Glass, dunkel. Tagesfarbe als einzige Bedeutungsfarbe, Kategorien grau, Akzent Blau (wie `designsprache`).

## Entscheidungen
- 13.12.2026 20:20 (Ferdinand): Erst Smart Stack (Live Activity und Mitteilungen vom iPhone), danach die kleine Uhr-App.
- 13.12.2026 20:21 (Ferdinand: „mach mal eine fertig und frag mich vorher nicht“): Den übrigen Umfang hat Claude nach seinen Empfehlungen festgelegt (siehe unten). FREIGEGEBEN von Ferdinand am 13.12.2026 21:30.

## Stufe 1 – ohne eigene Uhr-App (gehört zur iPhone-App, erscheint automatisch auf der Uhr)
1. **Live Activity „Nächster Stopp“** (Bild 01): Reise und Tag, nächster Ort, Uhrzeit, Wegzeit, Fortschritt „2 von 6“ in der Tagesfarbe. Erscheint auch auf dem iPhone-Sperrbildschirm und in der Dynamic Island. Wegen Apples 8-Stunden-Grenze wird sie an langen Tagen still neu gestartet.
2. **Mitteilung „Zeit zu gehen“** (02) mit „Route starten“ und „Später“.
3. **Chat-Mitteilung mit Schnellantwort** (03): Vorschläge der Uhr-KI (watchOS 27), Diktieren, Antworten.
4. **Mitteilung „Angekommen“** (04) mit „Abhaken“, „Bewerten“ und „Ankunft teilen“.

## Stufe 2 – kleine Uhr-App (Begleiter zum iPhone)
5. **Heute-Liste** (05): Stopps des Tages, erledigte blasser mit Haken, der nächste hervorgehoben.
6. **Ort-Detail** (06): Öffnungszeit laut OSM, Entfernung, Fußweg (keine Luftlinie), Route, Abhaken, Bewerten.
7. **Schnell bewerten** (07): 7 Stufen mit der Krone wählen, Highlight, Fertig.
8. **Ankunft teilen** (08) in den Reisechat oder an Freunde.
9. **Komplikationen** (09): nächster Stopp (groß), Ring „2/6“, „Tag 2“. Dazu ein relevantes Widget für den Smart Stack.

## Später (nicht entschieden)
- Gemerkte Orte in der Nähe als relevantes Widget (RelevanceKit nach Ort).
- Freunde in der Nähe (Standort mit Freunden).
- Uhr ohne iPhone (LTE) über Firestore-REST, Offline-Paket des Tages.
- KI-Kurzfassung des Tages (Foundation Models, watchOS 27).

## Voraussetzungen
- Bezahltes Apple-Konto (Push, App Groups, Test auf der echten Uhr). Simulator und Übersetzen gehen auch ohne.
- Push-Weg für Live Activities (APNs, Function) und App Group zwischen App, Widget und Uhr.
