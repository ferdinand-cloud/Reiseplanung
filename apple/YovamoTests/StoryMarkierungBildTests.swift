import Testing
import UIKit
@testable import Yovamo

/// @Sticker auf dem Foto = Markierung (Ferdinand 25.12.2026)
@Suite("Neue Story: @Sticker und Markierung")
struct StoryMarkierungBildTests {
    private var entwurf: StoryEntwurf {
        var e = StoryEntwurf()
        e.ebenen = [StoryEbene(art: .sticker(.person(uid: "u_ludwig", name: "Ludwig")), mitte: CGPoint(x: 0.5, y: 0.2)),
                    StoryEbene(art: .sticker(.zeit("11:14")), mitte: CGPoint(x: 0.5, y: 0.5)),
                    StoryEbene(art: .text("@Ludwig"), mitte: CGPoint(x: 0.5, y: 0.8))]
        return e
    }

    @Test func stickerKenntDiePerson() {
        #expect(entwurf.personen == ["u_ludwig"])
    }

    @Test func abwaehlenNimmtNurDenPersonenSticker() {
        let ohne = entwurf.ohne(["u_ludwig"])
        #expect(ohne.personen.isEmpty)
        #expect(ohne.ebenen.count == 2)
        #expect(entwurf.ohne(["u_anna"]).ebenen.count == 3)
    }

    @Test func bildOhneStickerWirdNeuGerechnet() async throws {
        let foto = UIGraphicsImageRenderer(size: CGSize(width: 90, height: 160)).image { c in
            UIColor.blue.setFill(); c.fill(CGRect(x: 0, y: 0, width: 90, height: 160))
        }
        let mit = try #require(await StoryBearbeiten.rechnen(original: foto, entwurf: entwurf))
        let ohne = try #require(await StoryBearbeiten.rechnen(original: foto, entwurf: entwurf.ohne(["u_ludwig"])))
        #expect(mit.size.width * mit.scale == 1080)
        #expect(mit.pngData() != ohne.pngData())
    }

    @Test func ohneBearbeitungBleibtDasOriginal() async {
        let foto = UIImage()
        let b = await StoryBearbeiten.rechnen(original: foto, entwurf: StoryEntwurf())
        #expect(b === foto)
    }
}
