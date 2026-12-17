import Testing
@testable import YovamoKern

struct BezirkeTests {
    private func j(_ s: String) throws -> JSONWert { try JSONWert(jsonText: s) }

    @Test func kandidatenFeinsteZuerst() throws {
        let a = try j("""
        {"elements":[
          {"id":1,"tags":{"admin_level":"4","name":"Land"},"bounds":{"minlat":38,"minlon":-10,"maxlat":40,"maxlon":-8}},
          {"id":2,"tags":{"admin_level":"8","name":"Lissabon"},"bounds":{"minlat":38.69,"minlon":-9.23,"maxlat":38.80,"maxlon":-9.08}},
          {"id":3,"tags":{"admin_level":"2","name":"Staat"},"bounds":{"minlat":30,"minlon":-20,"maxlat":45,"maxlon":0}},
          {"id":4,"tags":{"admin_level":"10","name":"Klein"},"bounds":{"minlat":38.710,"minlon":-9.140,"maxlat":38.712,"maxlon":-9.138}}
        ]}
        """)
        let k = Bezirke.kandidaten(a, la: 38.711, lo: -9.139)
        #expect(k.map(\.id) == [2, 1])   // Stufe 2 zu grob, Stufe 10 zu klein (< 4 km)
    }

    /// Absturz beim Start 17.12.2026: Ziel liegt in einer großen Grenze der Stufe 10 → `stufe + 1...10` ungültig
    @Test func stufeZehnKeinKandidatUndKeineAbfrage() throws {
        let a = try j("""
        {"elements":[
          {"id":5,"tags":{"admin_level":"10","name":"Gross"},"bounds":{"minlat":38.6,"minlon":-9.3,"maxlat":38.8,"maxlon":-9.0}},
          {"id":2,"tags":{"admin_level":"8","name":"Lissabon"},"bounds":{"minlat":38.69,"minlon":-9.23,"maxlat":38.80,"maxlon":-9.08}}
        ]}
        """)
        #expect(Bezirke.kandidaten(a, la: 38.711, lo: -9.139).map(\.id) == [2])
        for stufe in [10, 11, 12] {
            let c = Bezirke.Grenze(id: 5, stufe: stufe, name: "Gross", minB: 38.6, minL: -9.3, maxB: 38.8, maxL: -9.0)
            #expect(Bezirke.abfrageUnter(c, la: 38.711, lo: -9.139, radius: 5000) == nil)
        }
        let neun = Bezirke.Grenze(id: 6, stufe: 9, name: "Bezirk", minB: 38.6, minL: -9.3, maxB: 38.8, maxL: -9.0)
        #expect(Bezirke.abfrageUnter(neun, la: 38.711, lo: -9.139, radius: 5000)?.contains("^(10)$") == true)
        let acht = Bezirke.Grenze(id: 2, stufe: 8, name: "Stadt", minB: 38.6, minL: -9.3, maxB: 38.8, maxL: -9.0)
        #expect(Bezirke.abfrageUnter(acht, la: 38.711, lo: -9.139, radius: 5000)?.contains("^(9|10)$") == true)
    }

    @Test func unterStufeGroebsteMitDreiBis120() throws {
        let c = Bezirke.Grenze(id: 2, stufe: 8, name: "Stadt", minB: 0, minL: 0, maxB: 1, maxL: 1)
        let a = try j("""
        {"elements":[
          {"id":10,"tags":{"admin_level":"9"},"bounds":{"minlat":0.1,"minlon":0.1,"maxlat":0.2,"maxlon":0.2}},
          {"id":11,"tags":{"admin_level":"9"},"bounds":{"minlat":0.3,"minlon":0.3,"maxlat":0.4,"maxlon":0.4}},
          {"id":20,"tags":{"admin_level":"10"},"bounds":{"minlat":0.1,"minlon":0.1,"maxlat":0.15,"maxlon":0.15}},
          {"id":21,"tags":{"admin_level":"10"},"bounds":{"minlat":0.2,"minlon":0.2,"maxlat":0.25,"maxlon":0.25}},
          {"id":22,"tags":{"admin_level":"10"},"bounds":{"minlat":0.3,"minlon":0.3,"maxlat":0.35,"maxlon":0.35}},
          {"id":30,"tags":{"admin_level":"10"},"bounds":{"minlat":0.5,"minlon":0.5,"maxlat":1.5,"maxlon":1.5}}
        ]}
        """)
        #expect(Bezirke.unterStufe(a, in: c) == [20, 21, 22])   // Stufe 9 hat nur 2, 30 ragt hinaus
    }

    @Test func ringeAusZweiWegen() throws {
        let a = try j("""
        {"elements":[{"type":"relation","tags":{"name":"Alfama"},"members":[
          {"type":"way","role":"outer","geometry":[{"lat":0,"lon":0},{"lat":0,"lon":1},{"lat":1,"lon":1}]},
          {"type":"way","role":"outer","geometry":[{"lat":0,"lon":0},{"lat":1,"lon":0},{"lat":1,"lon":1}]},
          {"type":"way","role":"inner","geometry":[{"lat":0.4,"lon":0.4},{"lat":0.5,"lon":0.5}]}
        ]},{"type":"relation","tags":{"name":"Baixa"},"members":[]}]}
        """)
        let b = Bezirke.auswerten(a)
        #expect(b.count == 1)
        #expect(b.first?.name == "Alfama")
        #expect(b.first?.ringe.first?.count == 4)   // geschlossener Ring mit 5 Punkten, Schlusspunkt weg
    }

    @Test func punktImBezirk() {
        let b = Bezirke.Bezirk(name: "Quadrat", ringe: [[[0, 0], [2, 0], [2, 2], [0, 2]]])
        #expect(Bezirke.enthaelt(b, la: 1, lo: 1))
        #expect(!Bezirke.enthaelt(b, la: 3, lo: 1))
        #expect(!Bezirke.enthaelt(b, la: 1, lo: -0.5))
    }
}
