import XCTest
@testable import YovamoKern

final class ChatEinmalTests: XCTestCase {
    private func nachricht(_ ev: [String: Any]? = nil, von: String = "aa") -> ChatNachricht {
        var d: [String: Any] = ["from": von, "at": 1, "eo": ["id": "m1", "w": 1200, "h": 900, "st": 1]]
        if let ev { d["ev"] = ev }
        return ChatNachricht(id: "m1", felder: d)
    }

    func testLesen() throws {
        let m = nachricht(["bb": 5])
        let e = try XCTUnwrap(m.einmal)
        XCTAssertEqual(e.id, "m1")
        XCTAssertEqual(e.breite, 1200)
        XCTAssertTrue(e.geoeffnet(von: "bb"))
        XCTAssertFalse(e.geoeffnet(von: "cc"))
        XCTAssertTrue(m.album.isEmpty)
        XCTAssertEqual(m.kurztext, EinmalFoto.kurztext)
        XCTAssertEqual(ChatSenden.zitatText(m), EinmalFoto.kurztext)
        XCTAssertNil(ChatNachricht(id: "x", felder: ["from": "aa", "eo": ["w": 1]]).einmal)
    }

    func testNichtWeiterleitbarUndEigeneKarte() {
        let m = nachricht()
        XCTAssertFalse(ChatLoeschen.weiterleitbar(m))
        XCTAssertFalse(ChatLogik.eineBlase(m))
        XCTAssertEqual(ChatLoeschen.dateien(m, cid: "aa_bb"), ["chats/aa_bb/eo/m1"])
    }

    func testSendenOhneVorschau() {
        let f = ChatEinmal.nachricht(von: "aa", id: "m1", breite: 10, hoehe: 20, at: 7)
        let eo = f["eo"] as? [String: Any]
        XCTAssertEqual(eo?["id"] as? String, "m1")
        XCTAssertNil(eo?["th"])
        XCTAssertNil(f["t"])
        XCTAssertNil(f["al"])
        XCTAssertEqual(ChatEinmal.geoeffnetFeld(ich: "bb", at: 9)["ev.bb"] as? Int64, 9)
        XCTAssertEqual(ChatEinmal.pfad(cid: "aa_bb", id: "m1"), "chats/aa_bb/eo/m1")
    }

    func testZustand() throws {
        let zwei = ["aa", "bb"], drei = ["aa", "bb", "cc"]
        let neu = try XCTUnwrap(nachricht().einmal), bb = try XCTUnwrap(nachricht(["bb": 5]).einmal)
        let alle = try XCTUnwrap(nachricht(["bb": 5, "cc": 6]).einmal)
        XCTAssertEqual(ChatEinmal.zustand(neu, von: "aa", ich: "bb", mitglieder: zwei), .oeffnen)
        XCTAssertEqual(ChatEinmal.zustand(bb, von: "aa", ich: "bb", mitglieder: zwei), .geoeffnet)
        XCTAssertEqual(ChatEinmal.zustand(neu, von: "aa", ich: "aa", mitglieder: zwei), .gesendet)
        XCTAssertEqual(ChatEinmal.zustand(bb, von: "aa", ich: "aa", mitglieder: zwei), .vonAllenGeoeffnet)
        XCTAssertEqual(ChatEinmal.zustand(bb, von: "aa", ich: "aa", mitglieder: drei), .teilweise(1, 2))
        XCTAssertEqual(ChatEinmal.zustand(alle, von: "aa", ich: "aa", mitglieder: drei), .vonAllenGeoeffnet)
        XCTAssertEqual(ChatEinmal.blasenText(.teilweise(1, 2)), "Von 1 von 2 geöffnet")
    }

    func testLoeschen() throws {
        let drei = ["aa", "bb", "cc"]
        let neu = try XCTUnwrap(nachricht().einmal), cc = try XCTUnwrap(nachricht(["cc": 6]).einmal)
        XCTAssertTrue(ChatEinmal.darfLoeschen(neu, von: "aa", ich: "bb", mitglieder: ["aa", "bb"], gruppe: false))
        XCTAssertFalse(ChatEinmal.darfLoeschen(neu, von: "aa", ich: "bb", mitglieder: drei, gruppe: true))
        XCTAssertTrue(ChatEinmal.darfLoeschen(cc, von: "aa", ich: "bb", mitglieder: drei, gruppe: true))
        XCTAssertTrue(ChatEinmal.darfLoeschen(neu, von: "aa", ich: "aa", mitglieder: drei, gruppe: true))
    }
}
