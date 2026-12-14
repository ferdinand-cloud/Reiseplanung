# iPhone-Karte genau wie die Web-App (MapLibre)

Eingang: 2026-12-13 · Quelle: Projektchat (Entscheidung 18:39) · Thread: [Native iPhone-App aufbauen](https://claude.ai/code/project/chan_01GME3cZcV3f7wrHLAnvkHqF?thread=cmsg_01GME3cZcV3f7wrHLAnvkHqF989DzAEc1ZsqAXmiKKZXvd)

Prüfen: iPhone-Karte nach `git pull && xcodegen` · Navigation (Route an Stopp/Ortskarte → Vorschau mit Zu Fuß/ÖPNV/Rad/Auto, Los, Ansagen, Ankunft teilen), Standort mit Mitreisenden (Hinweis, Privatsphäre im Kartenmenü), Tag-Menü an der Kapsel, Plus-Menü, Suchkategorien, Bezirke, Haltestellen, Leihrad · main 61413034

## Auftrag

Kartenseite der iPhone-App auf MapLibre Native iOS statt Apple Karten: gleicher Stil (OpenFreeMap Positron), OSM-Orte, Sammelkreise, ÖPNV-Linien, Globus. Alle Menüs/Bereiche der Karte wie in der Web-App nachbauen; je Stufe Vergleichsbilder Simulator vs. Web.

## Recherche

- Paket: `maplibre-gl-native-distribution`, stabil 7.1.0 ohne Globus. Globus nur in den MapLibre-Builds `2026.11.2-globe` (Stil-Feld `"projection": {"type": "globe"}`), genau angepinnt.
- Eigenes `UIViewRepresentable` um `MLNMapView` statt swiftui-dsl (das pinnt eine eigene MapLibre-Version).

## Vorschläge zum Aufbau (sammeln, gebündelt mit Bildern vorlegen)
- Tag wählen: Apple-Menü direkt an der Tageskapsel statt Blatt (eine Geste weniger).
- Plus: natives Menü am Plus statt Fächer mit Schleier (verdeckt nichts, Apple-üblich).
- Suche: Kategorien als Vorschläge im Suchfeld (searchSuggestions) statt eigener Reihe.
- Kartenmenü: oben „3D/Tagesroute/Privatsphäre/Freunde“ als Umschalter-Zeile wie Apple Karten „Kartenmodi“.
