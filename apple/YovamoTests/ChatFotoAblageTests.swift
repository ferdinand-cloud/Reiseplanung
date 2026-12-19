import Testing
import Foundation
import UIKit
@testable import Yovamo

/// Chat-Fotos auf dem Gerät (Ferdinand 17.12.2026): ablegen, wieder lesen, je Chat oder alle von Hand löschen, nie von selbst.
@Suite("Chat: Fotos auf dem Gerät", .serialized)
struct ChatFotoAblageTests {
    @Test func ablegenUndLesen() {
        ChatFotoAblage.leeren()
        ChatFotoAblage.ablegen(cid: "u1_u2", foto: "al_a", Data(repeating: 7, count: 1000))
        #expect(ChatFotoAblage.lesen(cid: "u1_u2", foto: "al_a")?.count == 1000)
        #expect(ChatFotoAblage.lesen(cid: "u1_u2", foto: "gibt-es-nicht") == nil)
        #expect(ChatFotoAblage.groesse() > 0)
        ChatFotoAblage.leeren()
        #expect(ChatFotoAblage.groesse() == 0)
    }

    @Test func jeChatLoeschen() {
        ChatFotoAblage.leeren()
        ChatFotoAblage.ablegen(cid: "a_b", foto: "x", Data(repeating: 1, count: 5000))
        ChatFotoAblage.ablegen(cid: "c_d", foto: "y", Data(repeating: 1, count: 5000))
        #expect(ChatFotoAblage.groesse(cid: "a_b") > 0)
        ChatFotoAblage.leeren(cid: "a_b")
        #expect(ChatFotoAblage.lesen(cid: "a_b", foto: "x") == nil)
        #expect(ChatFotoAblage.lesen(cid: "c_d", foto: "y") != nil)
        ChatFotoAblage.leeren()
    }

    /// Keine Obergrenze mehr (Ferdinand 17.12.2026 „Nie von selbst löschen“): viele Fotos bleiben alle liegen
    @Test func nieVonSelbstLoeschen() {
        ChatFotoAblage.leeren()
        for i in 0..<20 { ChatFotoAblage.ablegen(cid: "c", foto: "f\(i)", Data(repeating: 2, count: 50_000)) }
        #expect((0..<20).allSatisfy { ChatFotoAblage.lesen(cid: "c", foto: "f\($0)") != nil })
        ChatFotoAblage.leeren()
    }

    /// Verlauf zeigt das große Foto vom Gerät statt der 260-px-Vorschau (Fehler 19.12.2026, IMG_3509), verkleinert auf 720 px
    @MainActor @Test func kachelScharfVomGeraet() async {
        ChatFotoAblage.leeren()
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        let bild = UIGraphicsImageRenderer(size: CGSize(width: 1600, height: 1200), format: f).image { k in
            UIColor.systemTeal.setFill(); k.fill(CGRect(x: 0, y: 0, width: 1600, height: 1200))
        }
        ChatFotoAblage.ablegen(cid: "t_k", foto: "scharf1", bild.jpegData(compressionQuality: 0.8)!)
        let k = await ChatBilder.shared.kachel(cid: "t_k", foto: "scharf1", imSpeicher: true)
        #expect(k != nil)
        if let k { #expect(max(k.size.width * k.scale, k.size.height * k.scale) == ChatBilder.kachelKante) }
        #expect(ChatBilder.shared.bereitKachel(cid: "t_k", foto: "scharf1") != nil)
        ChatFotoAblage.leeren()
    }
}
