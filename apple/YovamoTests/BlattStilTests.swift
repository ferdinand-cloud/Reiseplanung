import Testing
import Foundation
@testable import Yovamo

/// Jeder Bereich von unten im ÖPNV-Stil (Ferdinand 20.12.2026 „Wirklich alles ÖPNV-Stil“; 21.12.2026 rutschte das
/// Kommentare-Blatt am Foto noch als Glas durch, IMG_3604). Prüft in den Quellen: jedes `.sheet(…) { … }` bekommt seinen
/// Grund – im Block selbst (`.bereich(`, `.blattGrund()`, `.presentationBackground`) oder in der gezeigten Ansicht
/// (ein `struct`, dessen Rumpf einen davon trägt, auch über eine Hilfs-Eigenschaft `var x: some View` derselben Datei).
/// Neues Blatt ohne Grund → hier rot. Lösung: `.bereich()` (feste Höhen) oder `.blattGrund()` (eigene Höhen).
/// `fullScreenCover` (Vollbild, Foto/Story, Seiten von rechts) zählt nicht.
@Suite("Gestaltung: jedes Blatt im ÖPNV-Stil")
struct BlattStilTests {
    private static let grund = try! NSRegularExpression(pattern: #"\.bereich\(|\.blattGrund\(\)|presentationBackground"#)

    @Test func jedesBlattHatDenGrund() throws {
        let wurzel = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Yovamo")
        guard let dateien = FileManager.default.enumerator(at: wurzel, includingPropertiesForKeys: nil) else {
            Issue.record("Quellen nicht gefunden: \(wurzel.path)")
            return
        }
        var quellen: [String: String] = [:]
        for case let url as URL in dateien where url.pathExtension == "swift" {
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { continue }
            // Kommentarzeilen zählen nicht (Einbau-Beispiele in Dokukommentaren)
            let code = text.split(separator: "\n", omittingEmptySubsequences: false)
                .filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
                .joined(separator: "\n")
            quellen[url.path] = code
        }

        // Ansichten (struct), deren Rumpf den Grund trägt; Hilfs-Eigenschaften je Datei
        var mitGrund: Set<String> = []
        var hilfen: [String: [String: String]] = [:]
        let structRe = try NSRegularExpression(pattern: #"\bstruct\s+(\w+)[^{]*\{"#)
        let hilfeRe = try NSRegularExpression(pattern: #"\b(?:var|func)\s+(\w+)[^{=]*?some View\s*\{"#)
        for (datei, z) in quellen {
            let s = z
            for (name, rumpf) in Self.bloecke(structRe, in: s) where Self.hatGrund(rumpf) { mitGrund.insert(name) }
            for (name, rumpf) in Self.bloecke(hilfeRe, in: s) { hilfen[datei, default: [:]][name] = rumpf }
        }

        let sheetRe = try NSRegularExpression(pattern: #"\.sheet\("#)
        let typRe = try NSRegularExpression(pattern: #"\b([A-Z]\w+)\s*[\(\{\.]"#)
        let wortRe = try NSRegularExpression(pattern: #"\b([a-z]\w+)\b"#)
        var geprueft = 0
        var fehlt: [String] = []
        for (datei, z) in quellen where !datei.contains("Vorschau") {
            let s = z
            let ns = s as NSString
            for m in sheetRe.matches(in: s, range: NSRange(location: 0, length: ns.length)) {
                // Klammer von .sheet( schließen, dann den Inhaltsblock { … } lesen
                let start = s.utf16.index(s.startIndex, offsetBy: m.range.location + m.range.length - 1)
                guard let zuKlammer = Self.ende(s, ab: start, auf: "(", zu: ")") else { continue }
                var i = s.index(after: zuKlammer)
                while i < s.endIndex, s[i].isWhitespace { i = s.index(after: i) }
                guard i < s.endIndex, s[i] == "{", let zu = Self.ende(s, ab: i, auf: "{", zu: "}") else { continue }
                let block = String(s[i...zu])
                geprueft += 1
                func ok(_ b: String, tiefe: Int) -> Bool {
                    if Self.hatGrund(b) { return true }
                    let nb = b as NSString
                    for t in typRe.matches(in: b, range: NSRange(location: 0, length: nb.length))
                        where mitGrund.contains(nb.substring(with: t.range(at: 1))) { return true }
                    guard tiefe < 2 else { return false }
                    for w in wortRe.matches(in: b, range: NSRange(location: 0, length: nb.length)) {
                        if let h = hilfen[datei]?[nb.substring(with: w.range(at: 1))], ok(h, tiefe: tiefe + 1) { return true }
                    }
                    return false
                }
                if !ok(block, tiefe: 0) {
                    let zeile = s[..<i].filter { $0 == "\n" }.count + 1
                    fehlt.append("\((datei as NSString).lastPathComponent):\(zeile)")
                }
            }
        }
        #expect(fehlt.isEmpty, "Blatt ohne ÖPNV-Grund (wird sonst Glas, Foto scheint durch): \(fehlt.sorted().joined(separator: ", ")) – `.bereich()` oder `.blattGrund()` ergänzen")
        #expect(geprueft > 100, "nur \(geprueft) Blätter gefunden – Quellpfad falsch?")
    }

    private static func hatGrund(_ s: String) -> Bool {
        grund.firstMatch(in: s, range: NSRange(location: 0, length: (s as NSString).length)) != nil
    }

    /// Name und Rumpf jedes Treffers, dessen Muster mit `{` endet
    private static func bloecke(_ re: NSRegularExpression, in s: String) -> [(String, String)] {
        let ns = s as NSString
        return re.matches(in: s, range: NSRange(location: 0, length: ns.length)).compactMap { m in
            let auf = s.utf16.index(s.startIndex, offsetBy: m.range.location + m.range.length - 1)
            guard let zu = ende(s, ab: auf, auf: "{", zu: "}") else { return nil }
            return (ns.substring(with: m.range(at: 1)), String(s[auf...zu]))
        }
    }

    /// passende schließende Klammer zu der bei `ab`
    private static func ende(_ s: String, ab: String.Index, auf: Character, zu: Character) -> String.Index? {
        var tiefe = 0
        var i = ab
        while i < s.endIndex {
            if s[i] == auf { tiefe += 1 } else if s[i] == zu { tiefe -= 1; if tiefe == 0 { return i } }
            i = s.index(after: i)
        }
        return nil
    }
}
