import Foundation
import Testing
@testable import YovamoKern

@Suite("Gemeinsam im Profil wie pfoGemHTML")
struct ProfilGemeinsamTests {
    @Test func beideHier() throws {
        let roh = try JSONWert(jsonText: #"{"places":{"p1":{"n":"Katz's Delicatessen","la":40.7223,"lo":-73.9874},"p2":{"n":"Zimmer","la":40.7,"lo":-73.9,"of":"p1"},"p3":{"n":"MoMA"}}}"#)
        let meine = ProfilGemeinsam.orte(roh)
        #expect(meine.count == 1)
        let a = Beitrag(id: "a", von: "u", roh: .objekt(["n": .text("Katz's Deli"), "la": .zahl(40.7224), "lo": .zahl(-73.9875)]))
        let b = Beitrag(id: "b", von: "u", roh: .objekt(["n": .text("Katz's Deli"), "la": .zahl(40.73), "lo": .zahl(-73.9874)]))  // ~860 m
        let c = Beitrag(id: "c", von: "u", roh: .objekt(["n": .text("Kiosk"), "la": .zahl(40.7223), "lo": .zahl(-73.9874)]))
        #expect(ProfilGemeinsam.beideHier([a, b, c], meine: meine).map(\.id) == ["a"])
    }
}
