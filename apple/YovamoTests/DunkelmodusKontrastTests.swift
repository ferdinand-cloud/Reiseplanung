import Testing
import Foundation
@testable import Yovamo

/// Im Dunkelmodus werden `Farbe.akzent` und `Farbe.text` hell. Festes Weiß darauf ist kaum (2,2:1) bzw. gar nicht zu sehen,
/// z. B. der Umschalter Planen/Unterwegs (Analyse 31.12.2026). Schrift und Symbole auf Akzent: `Farbe.aufAkzent`.
@Suite("Dunkelmodus: kein festes Weiß auf hellen Flächen")
@MainActor struct DunkelmodusKontrastTests {
    /// Zeilen, die einen Wechsel „gewählt → Weiß“ auf einer Akzentfläche haben
    static func funde(_ text: String) -> [Int] {
        let zeilen = text.components(separatedBy: "\n")
        return zeilen.indices.filter { i in
            guard zeilen[i].contains("? AnyShapeStyle(Farbe.akzent)") else { return false }
            return zeilen[max(0, i - 5)...i].contains { $0.contains("foregroundStyle(") && ($0.contains("? .white :") || $0.contains("? Color.white :")) }
        }.map { $0 + 1 }
    }

    @Test func suchtRichtig() {
        let zeile = ".background(an ? AnyShapeStyle(Farbe.akzent) : AnyShapeStyle(Farbe.feld), in: Circle())"
        #expect(Self.funde(".foregroundStyle(an ? .white : Farbe.text)\n" + zeile) == [2])
        #expect(Self.funde(".foregroundStyle(an ? Farbe.aufAkzent : Farbe.text)\n" + zeile) == [])
    }

    @Test func keineFunde() throws {
        let ordner = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Yovamo")
        let dateien = FileManager.default.enumerator(at: ordner, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
        try #require(dateien.count > 50)
        var offen: [String] = []
        for u in dateien where u.pathExtension == "swift" {
            offen += Self.funde(try String(contentsOf: u, encoding: .utf8)).map { "\(u.lastPathComponent):\($0)" }
        }
        #expect(offen == [])
    }
}
