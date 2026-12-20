import Testing
import Foundation
@testable import Yovamo

/// Bereiche von unten: ein Grund, keine harte Kante (Ferdinand 20.12.2026, IMG_3581–3583).
/// `BlattGrund` setzt `.scrollContentBackground(.visible)` für Listen; eine einfache `ScrollView` malt damit einen eigenen
/// weißen Grund über das Grau (Kopf grau, Inhalt weiß). Darum braucht jede `ScrollView` `.scrollGrundAus()` oder `.weicheKante()`.
@Suite("Gestaltung: Scrollflächen ohne eigenen Grund")
struct BlattGrundTests {
    @Test func jedeScrollViewOhneEigenenGrund() throws {
        let wurzel = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Yovamo")
        guard let dateien = FileManager.default.enumerator(at: wurzel, includingPropertiesForKeys: nil) else {
            Issue.record("Quellen nicht gefunden: \(wurzel.path)")
            return
        }
        let auf = try NSRegularExpression(pattern: #"(?<![A-Za-z_.])ScrollView\s*(\([^)]*\))?\s*\{"#)
        let zu = try NSRegularExpression(pattern: #"\.scrollGrundAus\(\)|\.weicheKante\(|\.scrollContentBackground\(\.hidden\)"#)
        var geprueft = 0
        for case let url as URL in dateien where url.pathExtension == "swift" {
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { continue }
            // Kommentarzeilen zählen nicht
            let code = text.split(separator: "\n", omittingEmptySubsequences: false)
                .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
                .joined(separator: "\n")
            let bereich = NSRange(code.startIndex..., in: code)
            let n = auf.numberOfMatches(in: code, range: bereich)
            guard n > 0 else { continue }
            geprueft += n
            let m = zu.numberOfMatches(in: code, range: bereich)
            #expect(m >= n, "\(url.lastPathComponent): \(n) ScrollView, aber nur \(m)× .scrollGrundAus()/.weicheKante() – in Bereichen von unten malt die ScrollView sonst weiß über den grauen Grund")
        }
        // Läuft der Test ohne Quellen (anderer Rechner als der Bau), prüft er nichts – dann nicht als bestanden werten
        #expect(geprueft > 50, "nur \(geprueft) ScrollViews gefunden – Quellpfad falsch?")
    }
}
