import Testing
@testable import YovamoKern

@Suite struct OrtEmpfehlungenTests {
    func b(_ id: String, _ n: String, _ la: Double, _ lo: Double, _ r: Int? = nil) -> Beitrag {
        var o: [String: Any] = ["n": n, "la": la, "lo": lo]
        if let r { o["rating"] = r }
        return Beitrag(id: id, von: "u", roh: JSONWert(beliebig: o))
    }

    @Test func passendNachNaeheUndName() {
        let alle = [b("a", "Castelo de São Jorge", 38.71390, -9.13340, 6),
                    b("b", "Castelo Bar", 38.71480, -9.13340),          // ~100 m, gleicher Namensanfang
                    b("c", "Café Nicola", 38.71480, -9.13340),          // ~100 m, anderer Name
                    b("d", "Castelo weit", 38.7300, -9.1334)]           // weit
        let p = OrtEmpfehlungen.passend(name: "Castelo de São Jorge", breite: 38.71392, laenge: -9.13342, in: alle)
        #expect(p.map(\.id) == ["a", "b"])
    }

    @Test func texte() {
        #expect(OrtEmpfehlungen.freundeText([]) == "Freunde: keine")
        #expect(OrtEmpfehlungen.oeffentlichText([]) == "Öffentlich: bald")
        let l = [b("a", "X", 0, 0, 3), b("b", "X", 0, 0, 1), b("c", "X", 0, 0)]
        #expect(OrtEmpfehlungen.beste(l) == 1)
        #expect(OrtEmpfehlungen.freundeText(l) == "3 · Outstanding")
        #expect(OrtEmpfehlungen.freundeText([b("c", "X", 0, 0)]) == "1 Empfehlung")
    }
}
