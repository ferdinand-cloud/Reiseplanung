import Foundation
import Testing
@testable import YovamoKern

@Suite("Live-Anzeige „Nächster Stopp“ und Widget")
struct UnterwegsTests {
    private func reise(_ done: String = "", mehr: Int = 0) throws -> Reise {
        var orte = #""a":{"n":"Castelo","c":"sight","la":38.7139,"lo":-9.1335},"b":{"n":"Markt","c":"essen","la":38.7100,"lo":-9.1340},"c":{"n":"Miradouro da Graça","c":"sight","la":38.7130,"lo":-9.1312},"s":{"n":"Mittagessen","k":"slot","c":"essen"},"h":{"n":"Hotel","k":"hotel","la":38.7,"lo":-9.1},"e":{"n":"Museum","c":"kultur","la":38.72,"lo":-9.13}"#
        var folge = #""h","a","b","c","s","e""#
        for i in 0..<mehr { orte += #","m\#(i)":{"n":"M\#(i)","c":"sight"}"#; folge += #","m\#(i)""# }
        return try Reise(id: "t", jsonText: #"{"name":"Lissabon","start":"2026-12-19","end":"2026-12-24","places":{\#(orte)},"order":{"2026-12-21":[\#(folge)]},"done":{\#(done)},"times":{"s":"13:00"}}"#)
    }

    @Test func zeitleiste() throws {
        let a = try #require(UnterwegsAnzeige.von(try reise(#""a":1,"b":1"#), tag: "2026-12-21"))
        #expect(a.naechster == "Miradouro da Graça")
        #expect(a.stand == "Stopp 3 von 4")
        #expect(a.punkte.map(\.art) == [.erledigt, .erledigt, .naechster, .offen, .offen])
        #expect(a.punkte.map(\.nummer) == [1, 2, 3, nil, 4])
        #expect(a.weg == "walk")
        #expect((3...9).contains(a.wegMin ?? 0))
        #expect(a.danach == "Mittagessen" && a.danachZeit == "13:00")
    }

    @Test func raender() throws {
        let erster = try #require(UnterwegsAnzeige.von(try reise(), tag: "2026-12-21"))
        #expect(erster.wegMin == nil && erster.stand == "Stopp 1 von 4")
        let platz = try #require(UnterwegsAnzeige.von(try reise(#""a":1,"b":1,"c":1"#), tag: "2026-12-21"))
        #expect(platz.stand == "Als Nächstes" && platz.zeit == "13:00" && platz.wegMin == nil)
        #expect(UnterwegsAnzeige.von(try reise(#""a":1,"b":1,"c":1,"s":1,"e":1"#), tag: "2026-12-21") == nil)
        #expect(UnterwegsAnzeige.von(try reise(), tag: "2026-12-22") == nil)
        // ausgelassener Stopp hält die Anzeige nicht auf
        #expect(UnterwegsAnzeige.von(try reise(#""b":1"#), tag: "2026-12-21")?.naechster == "Miradouro da Graça")
        // letzter abgehakt, einer davor offen → der offene
        #expect(UnterwegsAnzeige.von(try reise(#""b":1,"c":1,"s":1,"e":1"#), tag: "2026-12-21")?.naechster == "Castelo")
    }

    @Test func langerTagGekuerzt() throws {
        let a = try #require(UnterwegsAnzeige.von(try reise(#""a":1,"b":1,"c":1,"s":1"#, mehr: 9), tag: "2026-12-21"))
        #expect(a.punkte.count == 7)
        #expect(a.punkte[2].art == .naechster)
        #expect(try JSONEncoder().encode(a).count < 3000)   // iOS erlaubt höchstens 4 KB
    }

    @Test func wegwischenRespektieren() {
        #expect(UnterwegsAnzeige.darfStarten(schluessel: "t|2026-12-21", zuletzt: nil, gestartet: nil, jetzt: 0))
        #expect(!UnterwegsAnzeige.darfStarten(schluessel: "t|2026-12-21", zuletzt: "t|2026-12-21", gestartet: 100, jetzt: 3700))
        #expect(UnterwegsAnzeige.darfStarten(schluessel: "t|2026-12-21", zuletzt: "t|2026-12-21", gestartet: 100, jetzt: 100 + 8 * 3600))
        #expect(UnterwegsAnzeige.darfStarten(schluessel: "t|2026-12-22", zuletzt: "t|2026-12-21", gestartet: 100, jetzt: 200))
    }

    @Test func widget() {
        func k(_ id: String, _ j: String, viewers: [String] = []) -> ReiseKopf { ReiseKopf(id: id, felder: ["json": j, "members": ["ich"], "viewers": viewers]) }
        let l = WidgetReise.naechste([
            k("rom", #"{"name":"Rom","start":"2027-04-02","end":"2027-04-06"}"#),
            k("ny", #"{"name":"New York","start":"2026-12-26","end":"2026-12-31"}"#),
            k("alt", #"{"name":"Alt","start":"2026-01-02","end":"2026-01-06"}"#),
            k("ziel", #"{"name":"Bali","ziel":1,"start":"2026-12-25","end":"2026-12-26"}"#),
            k("obs", #"{"name":"Fremd","start":"2026-12-22","end":"2026-12-25"}"#, viewers: ["ich"]),
        ], ich: "ich", heute: "2026-12-21")
        #expect(l.map(\.id) == ["ny", "rom"])
        let n = l[0]
        #expect(n.istMotiv && n.titelbild == "mo:newyork")
        #expect(n.text(heute: "2026-12-21") == ("Noch 5 Tage", "bis New York"))
        #expect(n.text(heute: "2026-12-25").gross == "Morgen")
        #expect(n.text(heute: "2026-12-28") == ("Tag 3 von 6", "New York"))
        #expect(n.geplantText == "0 von 6 Tagen geplant")
        #expect(WidgetReise.gezeigt(l, heute: "2026-12-31")?.id == "ny")
        #expect(WidgetReise.gezeigt(l, heute: "2027-01-01")?.id == "rom")
        #expect(WidgetReise.gezeigt(l, heute: "2027-05-01") == nil)
    }
}
