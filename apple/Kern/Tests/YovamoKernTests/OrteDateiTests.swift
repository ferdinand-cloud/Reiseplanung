import Testing
@testable import YovamoKern

@Suite("Orte aus Datei (ziParse)")
struct OrteDateiTests {
    private func orte(_ e: OrteDatei.Ergebnis) -> (String, [OrteDatei.Ort]) {
        if case .orte(let q, let o, _) = e { return (q, o) }
        return ("", [])
    }

    @Test func takeoutGeoJSON() {
        let t = #"{"type":"FeatureCollection","features":[{"type":"Feature","geometry":{"type":"Point","coordinates":[-9.2159,38.6916]},"properties":{"google_maps_url":"https://maps.google.com/?cid=1","location":{"name":"Torre de Belém","address":"Av. Brasília, Lissabon"}}},{"type":"Feature","geometry":{"type":"Point","coordinates":[0,0]},"properties":{"Title":"Ohne Lage","google_maps_url":"https://www.google.com/maps/search/38.7,-9.1"}}]}"#
        let (q, o) = orte(OrteDatei.lesen(name: "Gespeicherte Orte.json", text: t))
        #expect(q == "Google Maps · Gespeicherte Orte")
        #expect(o.count == 2)
        #expect(o[0].name == "Torre de Belém")
        #expect(o[0].adresse == "Av. Brasília, Lissabon")
        #expect(o[0].lage == Lage(breite: 38.6916, laenge: -9.2159))
        // 0,0 gilt als keine Lage → aus dem Link
        #expect(o[1].lage == Lage(breite: 38.7, laenge: -9.1))
    }

    @Test func kmlMitDokumentName() {
        let t = """
        <?xml version="1.0" encoding="UTF-8"?>
        <kml xmlns="http://www.opengis.net/kml/2.2"><Document><name>Porto Tipps</name>
        <Placemark><name>Livraria Lello</name><description><![CDATA[<b>früh</b> hin]]></description><Point><coordinates>-8.6149,41.1469,0</coordinates></Point></Placemark>
        <Placemark><name>Strecke</name><LineString><coordinates>1,2 3,4</coordinates></LineString></Placemark>
        </Document></kml>
        """
        let (q, o) = orte(OrteDatei.lesen(name: "karte.kml", text: t))
        #expect(q == "KML · Porto Tipps")
        #expect(o.count == 1)
        #expect(o[0].name == "Livraria Lello")
        #expect(o[0].notiz == "früh hin")
        #expect(o[0].lage == Lage(breite: 41.1469, laenge: -8.6149))
    }

    @Test func gpxWegpunkte() {
        let t = #"<gpx version="1.1"><wpt lat="38.71" lon="-9.13"><name>Miradouro</name><type>Aussicht</type></wpt><trk><name>Weg</name></trk></gpx>"#
        let (q, o) = orte(OrteDatei.lesen(name: "tour.gpx", text: t))
        #expect(q == "GPX · tour")
        #expect(o.count == 1)
        #expect(o[0].kategorie == "aussicht")
    }

    @Test func csvMitSemikolonUndAnfuehrung() {
        let t = "Name;Breite;Länge;Kategorie\n\"Café \"\"A Brasileira\"\"\";38,7106;-9,1424;Café & Süßes\nPasteis de Belém;;;Restaurant\n"
        let (q, o) = orte(OrteDatei.lesen(name: "liste.csv", text: t))
        #expect(q == "Tabelle · liste")
        #expect(o.count == 2)
        #expect(o[0].name == "Café \"A Brasileira\"")
        #expect(o[0].lage == Lage(breite: 38.7106, laenge: -9.1424))
        #expect(o[0].kategorie == "cafe")
        #expect(o[1].lage == nil)
        #expect(o[1].kategorie == "essen")
    }

    @Test func fehler() {
        if case .fehler(let f) = OrteDatei.lesen(name: "a.kmz", text: "PK...") { #expect(f.hasPrefix("KMZ")) } else { Issue.record("Fehler erwartet") }
        if case .fehler(let f) = OrteDatei.lesen(name: "a.csv", text: "Foo,Bar\n1,2") { #expect(f.contains("Spalte")) } else { Issue.record("Fehler erwartet") }
        if case .fehler(let f) = OrteDatei.lesen(name: "a.json", text: "") { #expect(f == "Die Datei ist leer.") } else { Issue.record("Fehler erwartet") }
    }
}
