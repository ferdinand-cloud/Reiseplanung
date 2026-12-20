import Foundation
import Testing
@testable import YovamoKern

/// Chat-Filter Favoriten / Freundesgruppen (Ferdinand 19.12.2026), gleich wie Web 08p-chat-filter.js
@Suite("Chat-Filter: Favoriten nur am Chat, Freundesgruppen zeigen Zweier-Chats")
struct ChatFilterListeTests {
    let einzel = Chat(id: "u1_me", felder: ["members": ["u1", "me"]], ich: "me")
    let gruppe = Chat(id: "g1", felder: ["members": ["u1", "u2", "me"], "grp": true], ich: "me")
    func m(_ g: String) -> Set<String> { g == "enge" ? ["u1"] : ["u2"] }

    @Test func favoriten() {
        #expect(ChatFilterListe.favoriten.passt(einzel, ich: "me", favorit: true, mitglieder: m))
        #expect(!ChatFilterListe.favoriten.passt(einzel, ich: "me", favorit: false, mitglieder: m))
        #expect(ChatFilterListe.favoriten.passt(gruppe, ich: "me", favorit: true, mitglieder: m))
    }

    @Test func freundesgruppenNurZweierChats() {
        #expect(ChatFilterListe.gruppe("enge").passt(einzel, ich: "me", favorit: false, mitglieder: m))
        #expect(!ChatFilterListe.gruppe("fam").passt(einzel, ich: "me", favorit: false, mitglieder: m))
        #expect(!ChatFilterListe.gruppe("enge").passt(gruppe, ich: "me", favorit: false, mitglieder: m))
        #expect(ChatFilterListe.keine.passt(gruppe, ich: "me", favorit: false, mitglieder: m))
    }

    @Test func engeFreundeZuerst() {
        let r = ChatFilterListe.reihenfolge([(id: "b", name: "Uni"), (id: "a", name: "Familie"), (id: "enge", name: "x")])
        #expect(r.map(\.id) == ["enge", "a", "b"])
        #expect(r[0].name == "Enge Freunde")
    }

    @Test func favoritFeld() {
        #expect(ChatEinstellung(felder: ["fav": true]).favorit)
        #expect(!ChatEinstellung(felder: [:]).favorit)
        #expect(ChatEinstellen.favorit(true)["fav"] as? Bool == true)
        #expect(ChatEinstellen.favorit(false).keys.contains("fav"))
    }
}
