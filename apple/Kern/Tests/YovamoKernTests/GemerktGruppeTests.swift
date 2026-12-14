import Testing
@testable import YovamoKern

@Suite("Gemerkt nach Gruppe ordnen (gmsort Gruppe)")
struct GemerktGruppeTests {
    @Test func abschnitteJeGruppe() throws {
        let roh = try JSONWert(jsonText: #"{"places":{"a":{"n":"Brücke","g":["g0","g1"]},"b":{"n":"Café","g":"g1"},"c":{"n":"Turm"}},"groups":{"g0":{"n":"Altstadt"},"g1":{"n":"Brooklyn"}}}"#)
        let r = Reise(id: "t", roh: roh)
        let orte = ["a", "b", "c"].compactMap { r.orte[$0] }
        let ab = r.gemerktAbschnitte(orte, ordnung: .gruppe, tag: nil)
        #expect(ab.map(\.titel) == ["Altstadt", "Brooklyn", "Ohne Gruppe"])
        #expect(ab[0].orte.map(\.id) == ["a"])
        #expect(Set(ab[1].orte.map(\.id)) == ["a", "b"])
        #expect(ab[2].orte.map(\.id) == ["c"])
    }
}
