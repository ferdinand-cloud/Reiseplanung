import Testing
@testable import YovamoKern

struct LeihradTests {
    private func j(_ s: String) throws -> JSONWert { try JSONWert(jsonText: s) }

    static let csv = """
    Country Code,Name,Location,System ID,URL,Auto-Discovery URL,Authentication Type
    DE,nextbike Berlin,"Berlin, DE",nextbike_bn,https://www.nextbike.de,https://gbfs.nextbike.net/maps/gbfs/v2/nextbike_bn/gbfs.json,
    DE,Call a Bike,Germany,callabike,https://www.callabike.de,https://api.example/gbfs.json,
    DE,Miles Berlin,Berlin,miles,https://miles.de,https://api.miles/gbfs.json,
    DE,Geheim,Berlin,x,https://x.de,https://x.de/gbfs.json,api_key
    FR,Vélib' Métropole,Paris,velib,https://velib.fr,https://velib.fr/gbfs.json,
    DE,Ohne https,Berlin,y,http://y.de,http://y.de/gbfs.json,
    """

    @Test func katalogNurOffeneHttps() {
        let k = Leihrad.katalogLesen(Self.csv)
        #expect(k.map(\.name) == ["nextbike Berlin", "Call a Bike", "Miles Berlin", "Vélib' Métropole"])
        #expect(k[0].ort == "Berlin, DE")
    }

    @Test func kandidatenStadtUndLand() {
        let k = Leihrad.katalogLesen(Self.csv)
        let p = Leihrad.Platz(namen: ["Berlin"], land: "de", landNamen: ["Germany", "Deutschland"])
        // Miles (Carsharing) raus, Vélib falsches Land, Call a Bike landesweit dazu
        #expect(Leihrad.kandidaten(k, platz: p).map(\.name) == ["nextbike Berlin", "Call a Bike"])
    }

    @Test func feedsJeSprache() throws {
        let v2 = try j(#"{"data":{"en":{"feeds":[{"name":"station_information","url":"https://a/si"},{"name":"station_status","url":"https://a/ss"}]}}}"#)
        #expect(Leihrad.feeds(v2)["station_status"] == "https://a/ss")
        let v3 = try j(#"{"data":{"feeds":[{"name":"station_information","url":"https://b/si"}]}}"#)
        #expect(Leihrad.feeds(v3)["station_information"] == "https://b/si")
    }

    @Test func stationenUndStatus() throws {
        let info = try j("""
        {"data":{"stations":[
          {"station_id":"1","name":"Alexanderplatz","lat":52.5219,"lon":13.4132,"capacity":20},
          {"station_id":2,"name":[{"language":"en","text":"Zoo"},{"language":"de","text":"Zoologischer Garten"}],"lat":"52.5070","lon":"13.3320"},
          {"station_id":"3","name":"Hamburg","lat":53.55,"lon":10.0}
        ]}}
        """)
        var st = Leihrad.stationen(info, system: 0, la: 52.52, lo: 13.40, radius: 10_000)
        #expect(st.map(\.name) == ["Alexanderplatz", "Zoologischer Garten"])
        #expect(st[0].plaetzeGesamt == 20)
        let status = try j("""
        {"data":{"stations":[
          {"station_id":"1","num_bikes_available":7,"num_ebikes_available":2,"num_docks_available":11,"is_renting":1},
          {"station_id":"2","num_vehicles_available":0,"is_renting":false}
        ]}}
        """)
        Leihrad.statusAnwenden(status, system: 0, auf: &st)
        #expect(st[0].raeder == 5 && st[0].ebikes == 2 && st[0].plaetze == 11 && st[0].inBetrieb && st[0].bekannt)
        #expect(!st[1].inBetrieb && st[1].plaetze == -1)
    }

    @Test func fahrzeugtypenNurRoller() throws {
        #expect(!Leihrad.hatRaeder(try j(#"{"data":{"vehicle_types":[{"form_factor":"scooter_standing"}]}}"#)))
        #expect(Leihrad.hatRaeder(try j(#"{"data":{"vehicle_types":[{"form_factor":"bicycle"}]}}"#)))
        #expect(Leihrad.hatRaeder(nil))
    }

    @Test func kurzname() {
        #expect(Leihrad.kurzname("Citi Bike Bikeshare") == "Citi Bike")
        #expect(Leihrad.kurzname("nextbike Berlin") == "nextbike")
    }
}

@Suite("Rad-Etappe mit Leihrad (Web bikeRoute)")
struct LeihradEtappeTests {
    func station(_ id: String, _ la: Double, _ lo: Double, raeder: Int, plaetze: Int, bekannt: Bool = true) -> Leihrad.Station {
        var s = Leihrad.Station(id: id, name: id, breite: la, laenge: lo, plaetzeGesamt: 10, system: 0)
        s.raeder = raeder; s.plaetze = plaetze; s.bekannt = bekannt
        return s
    }

    @Test func paarNimmtNaechsteMitRadUndPlatz() throws {
        let st = [station("leer", 52.5001, 13.4, raeder: 0, plaetze: 5),
                  station("a", 52.501, 13.4, raeder: 3, plaetze: 2),
                  station("voll", 52.5201, 13.4, raeder: 9, plaetze: 0),
                  station("b", 52.521, 13.4, raeder: 0, plaetze: 4)]
        let p = try #require(Leihrad.paar(st, von: (52.5, 13.4), nach: (52.52, 13.4)))
        #expect(p.holen.id == "a" && p.abgeben.id == "b")
        #expect(abs(p.hin - 111) < 2 && abs(p.weg - 111) < 2)
        // Dauer wie Web: Wege zu Fuß + 90 s + Fahrt + 60 s
        #expect(abs(Leihrad.dauer(p, fahrt: 2100) - (p.hin / Leihrad.gehen + 150 + 500 + p.weg / Leihrad.gehen)) < 0.01)
        #expect(Leihrad.verfuegbar(p.holen) == "3 Räder · 2 freie Plätze")
        #expect(Leihrad.verfuegbar(station("x", 0, 0, raeder: 0, plaetze: 0, bekannt: false)) == "Verfügbarkeit wird geladen …")
    }

    @Test func ohnePassendeStationKeinPaar() {
        let st = [station("a", 52.501, 13.4, raeder: 3, plaetze: 2)]
        #expect(Leihrad.paar(st, von: (52.5, 13.4), nach: (52.5, 13.4005)) == nil)   // dieselbe Station
        #expect(Leihrad.paar(st, von: (52.5, 13.4), nach: (53.0, 13.4)) == nil)      // am Ziel nichts in 900 m
    }
}
