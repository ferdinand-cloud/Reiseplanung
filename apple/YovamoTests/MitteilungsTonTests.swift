import Testing
import Foundation
import AudioToolbox
@testable import Yovamo

/// Eigener Mitteilungston (25.12.2026): Esel „I-A“ ist Standard, Datei liegt im Bundle und erfüllt Apples Vorgaben (< 30 s).
@Suite("Mitteilungen: eigener Ton", .serialized)
struct MitteilungsTonTests {
    @Test func eselIstStandard() {
        let alt = UserDefaults.standard.string(forKey: "rp-ton")
        defer { UserDefaults.standard.set(alt, forKey: "rp-ton") }
        UserDefaults.standard.removeObject(forKey: "rp-ton")
        #expect(MitteilungsTon.gewaehlt == .esel)
        MitteilungsTon.gewaehlt = .std
        #expect(MitteilungsTon.gewaehlt == .std)
        UserDefaults.standard.set("kaputt", forKey: "rp-ton")
        #expect(MitteilungsTon.gewaehlt == .esel)
    }

    /// Kennungen müssen zu Server (functions/lib/apns-logik.js › TOENE) und Regeln (28) passen
    @Test func kennungenWieServer() {
        #expect(MitteilungsTon.allCases.map(\.rawValue) == ["esel", "wal", "drache", "biber", "std"])
        #expect(MitteilungsTon.esel.datei == "esel.caf")
        #expect(MitteilungsTon.std.datei == nil)
        #expect(MitteilungsTon.chatName("") == "Standard")
        #expect(MitteilungsTon.chatName("wal") == "Wal")
    }

    @Test(arguments: ["esel", "wal", "drache", "biber"])
    func dateiImBundleUnter30Sekunden(_ name: String) throws {
        let url = try #require(Bundle.main.url(forResource: name, withExtension: "caf"))
        var datei: AudioFileID?
        #expect(AudioFileOpenURL(url as CFURL, .readPermission, 0, &datei) == noErr)
        let d = try #require(datei)
        defer { AudioFileClose(d) }
        var dauer: Float64 = 0
        var groesse = UInt32(MemoryLayout<Float64>.size)
        #expect(AudioFileGetProperty(d, kAudioFilePropertyEstimatedDuration, &groesse, &dauer) == noErr)
        #expect(dauer > 1 && dauer < 30)
    }
}
