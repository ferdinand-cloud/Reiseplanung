import Foundation
import Testing
@testable import YovamoKern

@Suite("Unterkunft je Ziel: Nacht für Nacht")
struct UnterkunftNaechteTests {
    /// San Francisco 5 Nächte (1.–6.5.), danach Los Angeles 2 Nächte; Kandidaten „Hotel Zephyr“ und „Inn at the Presidio“
    static func reise() throws -> JSONWert {
        try JSONWert(jsonText: #"""
        {"start":"2027-05-01","end":"2027-05-08","lists":[{"id":"l1"}],
         "orte":[{"id":"o1","n":"San Francisco","la":37.77,"lo":-122.42,"from":"2027-05-01","to":"2027-05-06"},
                 {"id":"o2","n":"Los Angeles","la":34.05,"lo":-118.24,"from":"2027-05-06","to":"2027-05-08"}],
         "places":{"k1":{"id":"k1","n":"Hotel Zephyr","c":"hotel","la":37.80,"lo":-122.41,"addr":"Beach St"},
                   "k2":{"id":"k2","n":"Inn at the Presidio","c":"hotel","la":37.79,"lo":-122.45},
                   "k3":{"id":"k3","n":"Ohne Lage","c":"hotel"}},
         "hotels":[],"flights":[]}
        """#)
    }

    @Test func naechteAufZweiUnterkuenfteVerteilen() throws {
        let r = try Self.reise()
        let a = ReiseAenderung.naechteBelegen(naechte: ["2027-05-01", "2027-05-02"], belegung: .kandidat(ort: "k1"), ziel: "o1", idStamm: "x").anwenden(auf: r)
        let b = ReiseAenderung.naechteBelegen(naechte: ["2027-05-03", "2027-05-04", "2027-05-05"], belegung: .kandidat(ort: "k2"), ziel: "o1", idStamm: "y").anwenden(auf: a)
        let reise = Reise(id: "t", roh: b)
        #expect(reise.hotels.map(\.name) == ["Hotel Zephyr", "Inn at the Presidio"])
        #expect(reise.hotels.map(\.von) == ["2027-05-01", "2027-05-03"])
        #expect(reise.hotels.map(\.bis) == ["2027-05-03", "2027-05-06"])
        #expect(reise.hotels[0].roh["src"]?.text == "k1")
        #expect(reise.orte["k1"]?.roh["zo"]?.text == "o1")
        let z = reise.planZiele[0]
        #expect(reise.zielNaechte(z).count == 5)
        #expect(reise.zielNaechte(z).allSatisfy { !$0.offen })
        #expect(reise.zielNachtAbschnitte(z).map { $0.abschnitt.naechte } == [2, 3])
        #expect(reise.unterkunftKandidaten(fuer: z).map(\.ort.id) == ["k3"])
        #expect(reise.zielNaechte(z)[0].zeitText == "Sa 1. → So 2.")
    }

    /// Eine Nacht mitten aus einer Unterkunft nehmen: sie wird in zwei Einträge geteilt (gleicher Quell-Ort), Preis und Zeiten bleiben am größeren Teil
    @Test func mittlereNachtTeiltDieUnterkunft() throws {
        var r = ReiseAenderung.naechteBelegen(naechte: ["2027-05-01", "2027-05-02", "2027-05-03", "2027-05-04", "2027-05-05"],
                                              belegung: .kandidat(ort: "k1"), ziel: "o1", idStamm: "x").anwenden(auf: try Self.reise())
        var e = UnterkunftEntwurf(hotel: Reise(id: "t", roh: r).hotels[0], buchung: nil)
        e.checkIn = "15:00"; e.checkOut = "11:00"; e.preis = "200 €"
        r = ReiseAenderung.unterkunftSpeichern(e).anwenden(auf: r)
        let n = ReiseAenderung.naechteBelegen(naechte: ["2027-05-04"], belegung: .kandidat(ort: "k2"), ziel: "o1", idStamm: "y").anwenden(auf: r)
        let reise = Reise(id: "t", roh: n)
        #expect(reise.hotels.map(\.name) == ["Hotel Zephyr", "Inn at the Presidio", "Hotel Zephyr"])
        #expect(reise.hotels.map(\.von) == ["2027-05-01", "2027-05-04", "2027-05-05"])
        #expect(reise.hotels[0].id == "hx1")
        #expect(reise.hotels[0].checkIn == "15:00")
        #expect(reise.hotels[0].checkOut == nil)          // Check-out-Tag hat sich geändert
        #expect(reise.hotels[2].roh["src"]?.text == "k1")
        #expect(reise.unterkunftBuchung(reise.hotels[2].id)?["pr"]?.text == "200 €")
        #expect(Set(reise.unterkuenfte(an: reise.planZiele[0]).map(Reise.unterkunftKennung)) == ["p:k1", "p:k2"])
        // dieselbe Unterkunft wieder für die Nacht dazwischen: ein Eintrag über alle fünf Nächte
        let w = ReiseAenderung.naechteBelegen(naechte: ["2027-05-04"], belegung: .unterkunft(id: reise.hotels[0].id), ziel: "o1", idStamm: "z").anwenden(auf: n)
        let wieder = Reise(id: "t", roh: w)
        #expect(wieder.hotels.count == 1)
        #expect(wieder.hotels[0].von == "2027-05-01" && wieder.hotels[0].bis == "2027-05-06")
        #expect(wieder.unterkunftKandidaten.map(\.id).contains("k2"))
    }

    @Test func unterwegsVonHandUndWiederOffen() throws {
        let r = try Self.reise()
        let u = ReiseAenderung.naechteBelegen(naechte: ["2027-05-05"], belegung: .unterwegs, ziel: "o1", idStamm: "x").anwenden(auf: r)
        var reise = Reise(id: "t", roh: u)
        let z = reise.planZiele[0]
        #expect(reise.nachtUnterwegs("2027-05-05"))
        #expect(reise.zielNaechte(z).last?.zustandText == "Unterwegs")
        #expect(reise.zielNachtAbschnitte(z).map(\.unterwegs) == [false, true])
        #expect(reise.zielNachtAbschnitte(z).map(\.offen) == [true, false])
        #expect(reise.offeneNachtAbschnitte.map(\.von) == ["2027-05-01", "2027-05-06"])
        // Unterkunft für dieselbe Nacht hebt „Unterwegs“ auf
        let h = ReiseAenderung.naechteBelegen(naechte: ["2027-05-05"], belegung: .kandidat(ort: "k1"), ziel: "o1", idStamm: "y").anwenden(auf: u)
        #expect(h["stayU"]?["2027-05-05"] == nil)
        // wieder offen: Unterkunft ohne Nächte bleibt Kandidat (Quell-Ort ist noch da)
        let o = ReiseAenderung.naechteBelegen(naechte: ["2027-05-05"], belegung: .offen, ziel: "o1", idStamm: "z").anwenden(auf: h)
        reise = Reise(id: "t", roh: o)
        #expect(reise.hotels.isEmpty)
        #expect(reise.unterkunftKandidaten.map(\.id).contains("k1"))
        #expect(reise.zielNaechte(z).allSatisfy { $0.offen })
    }

    /// Nachtflug: Abflug am 5., Ankunft am 6. → die Nacht vom 5. auf den 6. braucht keine Unterkunft
    @Test func nachtflugZaehltAlsUnterwegs() throws {
        guard case .objekt(var o) = try Self.reise() else { return }
        o["flights"] = try JSONWert(jsonText: #"[{"id":"f1","a":{"c":"SFO"},"b":{"c":"JFK"},"dd":"2027-05-05","ad":"2027-05-06","dt":"22:10","at":"06:40"}]"#)
        let reise = Reise(id: "t", roh: .objekt(o))
        let n = reise.zielNaechte(reise.planZiele[0])
        #expect(n.last?.unterwegs == true)
        #expect(n.last?.zustandText == "Unterwegs · Flug SFO → JFK")
        #expect(n.first?.offen == true)
        #expect(reise.nachtFlug("2027-05-04") == nil)
    }

    /// Unterkunft ohne Quell-Ort, die alle Nächte verliert, wird ein gemerkter Ort am Ziel
    @Test func ohneQuellOrtWirdKandidat() throws {
        guard case .objekt(var o) = try Self.reise() else { return }
        o["hotels"] = try JSONWert(jsonText: #"[{"id":"h9","n":"Altbau","la":37.7,"lo":-122.4,"from":"2027-05-01","to":"2027-05-03"}]"#)
        o["stayB"] = try JSONWert(jsonText: #"{"h9":{"pr":"90 €","nr":"ABC"}}"#)
        let n = ReiseAenderung.naechteBelegen(naechte: ["2027-05-01", "2027-05-02"], belegung: .offen, ziel: "o1", idStamm: "q").anwenden(auf: .objekt(o))
        let reise = Reise(id: "t", roh: n)
        #expect(reise.hotels.isEmpty)
        #expect(reise.orte["pq1"]?.name == "Altbau")
        #expect(reise.orte["pq1"]?.roh["zo"]?.text == "o1")
        #expect(reise.unterkunftBuchung("pq1")?["pr"]?.text == "90 €")
        #expect(reise.unterkunftBuchung("h9") == nil)
    }

    @Test func kandidatOhneLageWirdAbgelehnt() throws {
        let r = try Self.reise()
        let a = ReiseAenderung.naechteBelegen(naechte: ["2027-05-01"], belegung: .kandidat(ort: "k3"), ziel: "o1", idStamm: "x")
        #expect(ReiseBearbeiten.fehler(a, in: r) == "Für diese Unterkunft fehlt die Lage auf der Karte.")
        #expect(a.anwenden(auf: r) == r)
        #expect(ReiseAbgleich.jeEintrag.contains("stayU"))
    }
}
