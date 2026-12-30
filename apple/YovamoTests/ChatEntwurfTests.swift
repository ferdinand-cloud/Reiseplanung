import Testing
import Foundation
@testable import Yovamo
import YovamoKern

/// Hänger beim ersten Tippen im Chat (Fehlerprotokoll 19.12.2026): Während des Tippens wird der Entwurf nur auf dem Gerät
/// gesichert; der beobachtete Wert `entwuerfe` (die Chat-Übersicht hinter dem Chat liest ihn) ändert sich erst beim Verlassen.
@Suite("Chat: Entwurf beim Tippen ohne Neuaufbau der Übersicht")
@MainActor
struct ChatEntwurfTests {
    @Test func tippenSichertOhneUebersichtZuAendern() {
        let ich = "test-entwurf-\(UUID().uuidString)"
        let m = ChatModell()
        m.vorschauFuellen(ich: ich, chats: [], gelesen: [:])
        m.entwuerfe = [:]

        m.entwurfSichern("c1", text: "Hallo", antwort: nil)
        #expect(m.entwuerfe["c1"] == nil)                       // Übersicht bleibt unberührt
        #expect(ChatEntwurf.alle(ich: ich)["c1"]?.t == "Hallo") // aber auf dem Gerät gesichert

        m.entwurf("c1", text: "Hallo du", antwort: nil)         // Verlassen des Chats
        #expect(m.entwuerfe["c1"]?.t == "Hallo du")
        #expect(ChatEntwurf.alle(ich: ich)["c1"]?.t == "Hallo du")

        m.entwurfSichern("c1", text: "  ", antwort: nil)       // leer getippt: Entwurf auf dem Gerät weg
        #expect(ChatEntwurf.alle(ich: ich)["c1"] == nil)
        m.entwurf("c1", text: "", antwort: nil)
        #expect(m.entwuerfe["c1"] == nil)
        ChatEntwurf.speichern([:], ich: ich)
    }

    @Test func unveraendertGibtNil() {
        let e = ["c1": ChatEntwurf(t: "a", re: nil, at: 1)]
        #expect(ChatEntwurf.mit(e, cid: "c1", text: "a", antwort: nil) == nil)
        #expect(ChatEntwurf.mit(e, cid: "c2", text: "", antwort: nil) == nil)
        #expect(ChatEntwurf.mit(e, cid: "c1", text: "b", antwort: nil)?["c1"]?.t == "b")
    }

    /// Text getippt (nur auf dem Gerät gesichert), gesendet und gleich zurück: der Entwurf darf nach einem Neustart nicht wiederkommen
    @Test func gesendeterTextBleibtNichtAlsEntwurf() {
        let ich = "test-" + UUID().uuidString
        let m = ChatModell()
        m.vorschauFuellen(ich: ich, chats: [], gelesen: [:])
        m.entwurfSichern("c1", text: "Schon gesendet", antwort: nil)
        #expect(ChatEntwurf.alle(ich: ich)["c1"] != nil)
        m.entwurf("c1", text: "", antwort: nil)
        #expect(ChatEntwurf.alle(ich: ich)["c1"] == nil)
        ChatEntwurf.speichern([:], ich: ich)
    }
}
