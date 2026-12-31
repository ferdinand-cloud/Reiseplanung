import Testing
@testable import YovamoKern

@Suite struct PassSiegelTests {
    @Test func jeReiseEinSiegelNeuesteZuerst() {
        let st = [PassSiegel.Stelle(reise: "lis", name: "Lissabon", breite: 38.7, laenge: -9.1),
                  PassSiegel.Stelle(reise: "lis", name: "Porto", breite: 41.1, laenge: -8.6),
                  PassSiegel.Stelle(reise: "kyo", name: "Kyoto", breite: 35, laenge: 135.8),
                  PassSiegel.Stelle(reise: "alg", name: "Faro", breite: 37, laenge: -7.9)]
        let l = PassSiegel.aus(st, zeitJe: ["lis": "2026-09-02", "kyo": "2025-04-01", "alg": "2021-08"]) { la, _ in la > 36 && la < 42 ? "PT" : la < 36 ? "JP" : nil }
        #expect(l.map(\.ort) == ["Lissabon", "Kyoto", "Faro"])
        #expect(l.map(\.monatJahr) == ["Sep 2026", "Apr 2025", "Aug 2021"])
        #expect(PassSiegel.laender(l) == 2)
    }

    /// Rundreise: alle Ziele zählen als Land, nicht nur das erste (sonst andere Zahl als im Profilkopf)
    @Test func rundreiseZaehltAlleLaender() {
        let st = [PassSiegel.Stelle(reise: "r", name: "Wien", breite: 1, laenge: 0), PassSiegel.Stelle(reise: "r", name: "Budapest", breite: 2, laenge: 0),
                  PassSiegel.Stelle(reise: "r", name: "Auf See", breite: 9, laenge: 0)]
        let l = PassSiegel.aus(st, zeitJe: [:]) { la, _ in la == 1 ? "AT" : la == 2 ? "HU" : nil }
        #expect(l.count == 1 && l.first?.cc == "AT")
        #expect(PassSiegel.laender(l) == 2)
        #expect(PassSiegel.bereist(l) == ["AT", "HU"])
    }

    @Test func monatJahrWieWeb() {
        #expect(PassSiegel.monatJahr("2026-03-01") == "März 2026")
        #expect(PassSiegel.monatJahr("2026-07") == "Juli 2026")
        #expect(PassSiegel.monatJahr("2015") == "2015")
        #expect(PassSiegel.monatJahr("") == "")
    }

    @Test func kuerzesterWeg() {
        #expect(PassSiegel.kuerzester(von: 170, nach: -170) == 20)
        #expect(PassSiegel.kuerzester(von: -40, nach: 135) == 175)
        #expect(PassSiegel.kuerzester(von: 9, nach: -136) == -145)
        #expect(PassSiegel.drehung(breite: 70, laenge: 10).breite == 60)
    }
}
