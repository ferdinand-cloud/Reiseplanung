import Testing
import Foundation
@testable import Yovamo

/// Erlaubnis Mitteilungen und Fotozugriff (16.12.2026): Grund steht in der Info.plist (sonst beendet iOS die App),
/// keine automatische iOS-Rückfrage bei eingeschränktem Zugriff, Ortsdaten aus der Datei haben Vorrang.
@Suite("Zugriff: Mitteilungen und Fotos")
@MainActor
struct ZugriffTests {
    @Test func grundFuerFotozugriffInInfoPlist() {
        #expect(MediathekZugriff.moeglich)
        #expect(Bundle.main.object(forInfoDictionaryKey: "PHPhotoLibraryPreventAutomaticLimitedAccessAlert") as? Bool == true)
    }

    @Test func ortsdatenAusDateiBleiben() {
        let d = FotoDatei(jpeg: Data([1]), breite: 52.5, laenge: 13.4, wann: Date(timeIntervalSince1970: 1))
        let e = d.ergaenzt("gibt-es-nicht")
        #expect(e.breite == 52.5 && e.laenge == 13.4 && e.wann == Date(timeIntervalSince1970: 1))
    }

    @Test func ohneKennungUnveraendert() {
        let d = FotoDatei(jpeg: Data([1]), breite: nil, laenge: nil, wann: nil)
        #expect(d.ergaenzt(nil).breite == nil)
    }

    @Test func pushStandText() async {
        await PushErlaubnis.shared.pruefen()
        #expect(["Erlaubt", "Nicht erlaubt", "Noch nicht gefragt"].contains(PushErlaubnis.shared.text))
    }
}
