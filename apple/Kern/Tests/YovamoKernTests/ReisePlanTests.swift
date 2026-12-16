import Foundation
import Testing
@testable import YovamoKern

@Suite("Planer und Tagesplan")
struct ReisePlanTests {
    /// Roadtrip: Lissabon (2 Nächte) → Porto (2 Nächte), Flug hin/zurück, Platzhalter mit Alternativen
    static let json = #"""
    {"id":"t2","name":"Portugal","start":"2027-05-01","end":"2027-05-05",
     "orte":[{"id":"z1","n":"Lissabon","la":38.72,"lo":-9.14,"from":"2027-05-01","to":"2027-05-03"},
             {"id":"z2","n":"Porto","la":41.15,"lo":-8.61,"from":"2027-05-03","to":"2027-05-05","v":"train"}],
     "hotels":[{"id":"h1","n":"Casa Lisboa","from":"2027-05-01","to":"2027-05-03","la":38.71,"lo":-9.13,"ci":"15:00","co":"11:00","src":"c1"},
               {"id":"h2","n":"Porto Inn","from":"2027-05-04","to":"2027-05-05","la":41.14,"lo":-8.61}],
     "flights":[{"id":"f2","a":{"c":"OPO","n":"Porto","la":41.24,"lo":-8.68},"b":{"c":"MUC","n":"München"},"dd":"2027-05-05","dt":"18:00","ad":"2027-05-05","at":"21:30","no":"LH 1177"},
                {"id":"f1","a":{"c":"MUC","n":"München"},"b":{"c":"LIS","n":"Lissabon","la":38.77,"lo":-9.13},"dd":"2027-05-01","dt":"07:00","ad":"2027-05-01","at":"09:10"}],
     "places":{"p1":{"n":"Torre de Belém","la":38.6916,"lo":-9.2160,"c":"sight"},
               "p2":{"n":"Mittagessen","k":"slot","st":"mi","alt":["w1","w2","weg"]},
               "p3":{"n":"Mosteiro","la":38.6979,"lo":-9.2065,"c":"sight"},
               "w1":{"n":"Pastéis","la":38.6975,"lo":-9.2030,"c":"cafe"},
               "w2":{"n":"Time Out Market","la":38.7069,"lo":-9.1457,"c":"essen"},
               "w3":{"n":"Livraria Lello","la":41.1469,"lo":-8.6149,"c":"shop"},
               "v1":{"n":"Pastéis","of":"w1","phx":"p4","la":38.6975,"lo":-9.2030,"c":"cafe"},
               "p4":{"n":"Kaffee","k":"slot","alt":["w1"],"pick":"v1"},
               "c1":{"n":"Casa Lisboa","c":"hotel","la":38.71,"lo":-9.13},
               "c2":{"n":"Hostel Porto","c":"hotel","la":41.15,"lo":-8.6}},
     "order":{"2027-05-02":["p1","p2","p3"],"2027-05-03":["v1"]},
     "legMode":{"2027-05-02|>p3":"walk","2027-05-02|p1>p3":"car"},
     "done":{},"updatedAt":1}
    """#

    static func reise() throws -> Reise { try Reise(id: "t2", jsonText: json) }

    @Test func zieleUndNaechte() throws {
        let r = try Self.reise()
        #expect(r.istKette)
        #expect(r.planZiele.map(\.name) == ["Lissabon", "Porto"])
        #expect(r.planZiele.map { r.naechte($0) } == [2, 2])
        #expect(r.naechteGesamt == 4)
        #expect(r.naechteVerteilt == 4)
    }

    @Test func tageGehoerenZumZiel() throws {
        let r = try Self.reise()
        let z = r.planZiele
        #expect(r.tage(von: z[0]).map(\.schluessel) == ["2027-05-01", "2027-05-02"])
        // Abreisetag gehört dem letzten Ziel
        #expect(r.tage(von: z[1]).map(\.schluessel) == ["2027-05-03", "2027-05-04", "2027-05-05"])
        #expect(r.tageOhneZiel.isEmpty)
    }

    @Test func etappeZwischenZielen() throws {
        let r = try Self.reise()
        let e = try #require(r.etappe(zu: 1))
        #expect(e.verkehr == .zug)
        #expect(e.gewaehlt)
        #expect(e.dauer.hasSuffix(" h"))
        #expect(r.etappe(zu: 0) == nil)
        #expect(r.etappe(zu: 2) == nil)
    }

    @Test func dauerSchaetzung() {
        #expect(Reise.dauer(30_000, .auto) == "40 min")
        #expect(Reise.dauer(1_500_000, .flug) == "3,5 h")
        #expect(Reise.dauer(330_000, .zug) == "3,5 h")
    }

    @Test func fluegeEinordnen() throws {
        let r = try Self.reise()
        #expect(r.fluege.map(\.id) == ["f1", "f2"])
        let e = r.flugEinordnung
        #expect(e.oben.map(\.id) == ["f1"])
        #expect(e.unten.map(\.id) == ["f2"])
        #expect(e.etappe.isEmpty)
        #expect(r.fluege[1].titel == "OPO → MUC · LH 1177")
    }

    @Test func naechteNachUnterkunft() throws {
        let r = try Self.reise()
        let a = r.nachtAbschnitte(r.planZiele[1])
        #expect(a.count == 2)
        #expect(a[0].unterkunft == nil)
        #expect(a[0].nachtText == "Nacht 3")
        #expect(a[1].unterkunft?.name == "Porto Inn")
        #expect(r.naechteGebucht == 3)
        #expect(r.unterkunftKandidaten.map(\.id) == ["c2"])
    }

    @Test func unterkunftAmTag() throws {
        let r = try Self.reise()
        // Anreisetag: kein Start im Hotel, Ende im Hotel
        #expect(r.tagesStart("2027-05-01") == nil)
        #expect(r.tagesEnde("2027-05-01")?.id == "h1")
        #expect(r.tagesStart("2027-05-02")?.id == "h1")
        // Wechseltag: Start Lissabon, Ende Porto (h2 erst ab 04., also Check-out-Tag h1)
        #expect(r.tagesStart("2027-05-03")?.id == "h1")
        #expect(r.hotels.first?.checkIn == "15:00")
    }

    @Test func gemerktJeZiel() throws {
        let r = try Self.reise()
        #expect(Set(r.gemerkt.map(\.id)) == ["w1", "w2", "w3"])
        #expect(r.gemerkt(bei: r.planZiele[0]).map(\.id).sorted() == ["w1", "w2"])
        #expect(r.gemerkt(bei: r.planZiele[1]).map(\.id) == ["w3"])
    }

    @Test func platzhalter() throws {
        let r = try Self.reise()
        #expect(r.alternativen("p2").map(\.id) == ["w1", "w2"])
        #expect(r.platzhalter(fuer: "v1")?.id == "p4")
        #expect(r.platzhalter(fuer: "p1") == nil)
    }

    @Test func wegartNeuerUndAlterSchluessel() throws {
        let r = try Self.reise()
        #expect(r.wegart(tag: "2027-05-02", nach: "p3") == .fuss)
        #expect(r.wegart(tag: "2027-05-02", nach: "p1") == nil)
        #expect(Reise.wegVorschlag(500) == .fuss)
        #expect(Reise.wegVorschlag(5_000) == .oepnv)
        #expect(Reise.wegVorschlag(60_000) == .auto)
    }

    @Test func tagesplanZeilen() throws {
        let r = try Self.reise()
        let z = r.planZeilen("2027-05-02")
        let art = z.map { zeile -> String in
            switch zeile {
            case .flug: return "flug"
            case .unterkunftStart: return "start"
            case .unterkunftEnde: return "ende"
            case .weg(_, _, let a, _, _, let h): return h ? "heim:\(a.rawValue)" : "weg:\(a.rawValue)"
            case .stopp(let o, let n): return "\(n):\(o.id)"
            case .platzhalter(let o, let n): return "ph:\(o.id):\(n)"
            }
        }
        #expect(art == ["start", "weg:oepnv", "1:p1", "ph:p2:2", "weg:walk", "2:p3", "heim:oepnv", "ende"])
        // Beobachter: keine Platzhalter, keine Wege
        let b = r.planZeilen("2027-05-02", beobachter: true)
        #expect(b.count == 4)
        // Anreisetag: Flug oben, kein Start im Hotel, Hotel einmal als Ziel
        let a = r.planZeilen("2027-05-01")
        if case .flug(let f) = a.first { #expect(f.id == "f1") } else { Issue.record("Flug fehlt oben") }
        #expect(a.count == 2)
    }

    /// Web `dayLegs`: erledigte Stopps bekommen keinen Weg, der nächste offene Stopp schon (vom erledigten aus);
    /// liegt ein erledigter zwischen zwei offenen, geht der Weg vom vorigen offenen Stopp
    @Test func wegeMitErledigten() throws {
        func zeilen(_ done: [String]) throws -> [String] {
            let j = Self.json.replacingOccurrences(of: #""done":{}"#, with: #""done":{"# + done.map { #""\#($0)":1"# }.joined(separator: ",") + "}")
            return try Reise(id: "t2", jsonText: j).planZeilen("2027-05-02").map { z in
                switch z {
                case .weg(let a, let b, _, _, _, let h): return (h ? "heim:" : "weg:") + a.id + ">" + b.id
                case .stopp(let o, _): return o.id
                case .platzhalter(let o, _): return o.id
                case .unterkunftStart: return "start"
                case .unterkunftEnde: return "ende"
                case .flug: return "flug"
                }
            }
        }
        let a = try zeilen(["p1"])
        #expect(a.filter { $0.hasPrefix("weg:") } == ["weg:p1>p3"])
        let b = try zeilen(["p3"])
        #expect(b.filter { $0.contains(">") }.map { String($0.split(separator: ">")[0]) }.last == "heim:p1")
        #expect(!b.contains { $0.hasSuffix(">p3") })
    }

    @Test func datum() {
        #expect(Datum.plus("2026-12-31", 1) == "2027-01-01")
        #expect(Datum.naechte("2027-05-01", "2027-05-05") == 4)
        #expect(Datum.kurz("2027-05-03") == "Mo 3.5.")
        #expect(Datum.tagMonat("2027-05-03") == "3. Mai")
        #expect(Geo.text(840) == "840 m")
        #expect(Geo.text(1234) == "1,2 km")
    }
}
