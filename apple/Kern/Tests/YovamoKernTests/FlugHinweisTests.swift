import Testing
@testable import YovamoKern

@Suite struct FlugHinweisTests {
    private func reise(_ flug: [String: JSONWert]) -> (Reise, Flug) {
        let roh = JSONWert.objekt([
            "id": .text("t"), "name": .text("Portugal"), "start": .text("2026-05-01"), "end": .text("2026-05-06"),
            "orte": .liste([
                .objekt(["id": .text("o1"), "n": .text("Lissabon"), "la": .zahl(38.72), "lo": .zahl(-9.14), "from": .text("2026-05-01"), "to": .text("2026-05-04")]),
                .objekt(["id": .text("o2"), "n": .text("Porto"), "la": .zahl(41.16), "lo": .zahl(-8.63), "from": .text("2026-05-04"), "to": .text("2026-05-06")])
            ]),
            "flights": .liste([.objekt(flug)])
        ])
        let r = Reise(id: "t", roh: roh)
        return (r, Flug(roh: .objekt(flug)))
    }
    private let muc: JSONWert = .objekt(["c": .text("MUC"), "la": .zahl(48.35), "lo": .zahl(11.79)])
    private let lis: JSONWert = .objekt(["c": .text("LIS"), "la": .zahl(38.78), "lo": .zahl(-9.14)])
    private let opo: JSONWert = .objekt(["c": .text("OPO"), "la": .zahl(41.24), "lo": .zahl(-8.68)])

    @Test func passenderHinflugOhneHinweis() {
        let (r, f) = reise(["id": .text("f1"), "a": muc, "b": lis, "dd": .text("2026-05-01"), "ad": .text("2026-05-01")])
        #expect(r.flugHinweis(f) == nil)
    }

    @Test func rueckflugVomFalschenFlughafen() {
        // am 06.05. ist man in Porto, nicht in Lissabon
        let (r, f) = reise(["id": .text("f2"), "a": lis, "b": muc, "dd": .text("2026-05-06"), "ad": .text("2026-05-06")])
        #expect(r.flugHinweis(f) == "Abflug passt nicht zur Reihenfolge der Ziele")
    }

    @Test func ankunftAmFalschenTag() {
        let (r, f) = reise(["id": .text("f3"), "a": muc, "b": opo, "dd": .text("2026-05-01"), "ad": .text("2026-05-01")])
        #expect(r.flugHinweis(f) == "Ankunft passt nicht zur Reihenfolge der Ziele")
    }
}
