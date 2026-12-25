import Testing
import Foundation

/// Runde Symbol-Knöpfe sind auf der ganzen Fläche antippbar (docs/FALLEN.md 4, Ferdinand 25.12.2026).
/// Bei `.buttonStyle(.plain)` zählt nur das Gezeichnete: ein Symbol in einem Rahmen fester Größe reagiert dann nur auf den
/// dünnen Strichen; auch Glas im Etikett hilft nicht. Prüft in den Quellen jeden solchen Knopf.
/// Rot → `.buttonStyle(FlaechenStil())`, bei `Menu` und Knöpfen mit `.disabled` `.contentShape(…)` ans Etikett.
@Suite("Gestaltung: Symbol-Knöpfe ganz antippbar")
struct KnopfFlaecheTests {
    private static func einzug(_ z: String) -> Int { z.prefix { $0 == " " }.count }
    private static func hat(_ muster: String, _ s: String) -> Bool { s.range(of: muster, options: .regularExpression) != nil }

    @Test func symbolKnoepfeHabenEineFlaeche() throws {
        let wurzel = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Yovamo")
        guard let dateien = FileManager.default.enumerator(at: wurzel, includingPropertiesForKeys: nil) else {
            Issue.record("Quellen nicht gefunden: \(wurzel.path)")
            return
        }
        var geprueft = 0
        var fehlt: [String] = []
        for case let url as URL in dateien where url.pathExtension == "swift" {
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { continue }
            let zeilen = text.components(separatedBy: "\n")
            for (i, z) in zeilen.enumerated() where z.trimmingCharacters(in: .whitespaces).hasPrefix(".buttonStyle(.plain)") {
                geprueft += 1
                // zurück bis zum Anfang des Knopfs (gleicher oder kleinerer Einzug)
                var j = i - 1
                while j > 0, !(Self.einzug(zeilen[j]) <= Self.einzug(z) && Self.hat(#"\b(Button|Menu|NavigationLink)\b"#, zeilen[j])) { j -= 1 }
                let knopf = zeilen[max(0, j)..<i].joined(separator: "\n")
                guard Self.hat(#"Image\(systemName:"#, knopf), Self.hat(#"\.frame\(width: [^,()]+, height:"#, knopf) else { continue }
                if !Self.hat(#"contentShape|\.background|akzentWahl|akzentFlaeche|InselZeile|\.fill\(|Spacer"#, knopf) {
                    fehlt.append("\(url.lastPathComponent):\(i + 1)")
                }
            }
        }
        #expect(geprueft > 100, "Suche findet die Knöpfe nicht mehr")
        #expect(fehlt.isEmpty, "Nur das Symbol ist antippbar: \(fehlt.joined(separator: ", "))")
    }
}
