import Testing
import Foundation
@testable import Yovamo

/// Ohne eingerichtetes Firebase (GitHub baut ohne `GoogleService-Info.plist`) stürzen `Auth.auth()`, `Firestore.firestore()`
/// und `Storage.storage()` ab. Nachtlauf 25.12.2026: Story anlegen und Einladen stürzten so im Rundgang ab.
@Suite("Ansichten laufen ohne Firebase")
@MainActor struct FirebaseZugriffTests {
    @Test func suchtRichtig() {
        let falsch = """
        struct A: View {
            private var ich: String { Auth.auth().currentUser?.uid ?? "" }
            var body: some View {
                Text(ich)
                    .task { await laden() }
                    .onAppear { zeigen() }
            }

            private func laden() async {
                _ = try? await Firestore.firestore().collection("x").getDocuments()
            }

            private func zeigen() {
                guard FirebaseStart.an else { return }
                _ = Storage.storage()
            }
        }
        """
        #expect(FirebaseZugriff.ungeschuetzt(falsch) == [2, 10])
    }

    /// `body`, berechnete Werte und alles, was beim Erscheinen lädt, prüft vorher `FirebaseStart.an`
    /// (oder liest das Konto über `AngemeldetesKonto`)
    @Test func ansichtenPruefenVorher() throws {
        let ordner = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Yovamo")
        let dateien = FileManager.default.enumerator(at: ordner, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
        try #require(dateien.count > 50)
        var offen: [String] = []
        for u in dateien where u.pathExtension == "swift" && u.lastPathComponent != "FirebaseStart.swift" {
            offen += FirebaseZugriff.ungeschuetzt(try String(contentsOf: u, encoding: .utf8)).map { "\(u.lastPathComponent):\($0)" }
        }
        #expect(offen.isEmpty, "Firebase-Zugriff ohne Prüfung: \(offen.joined(separator: ", "))")
    }

    /// Lesen geht mit und ohne Firebase, ohne Absturz
    @Test func kontoLesenStuerztNieAb() {
        if !FirebaseStart.bereit {
            #expect(AngemeldetesKonto.uid == nil)
            #expect(AngemeldetesKonto.mail == nil)
        } else {
            _ = AngemeldetesKonto.uid
        }
    }
}

enum FirebaseZugriff {
    /// Zeilennummern der Zugriffe ohne vorherige Prüfung
    static func ungeschuetzt(_ quelltext: String) -> [Int] {
        let zeilen = quelltext.components(separatedBy: "\n")
        let zugriff = ["Auth.auth()", "Firestore.firestore()", "Storage.storage()"]
        // Mitglieder eines Typs: höchstens vier Leerzeichen eingerückt
        let mitglied = /^ {0,4}(@\w+(\([^)]*\))?\s+)*((nonisolated|private|fileprivate|static|override|public|final)\s+)*(func|init|var)\b/
        let beimErscheinen = Set(quelltext.matches(of: /\.(?:task|onAppear)(?:\([^{\n]*\))? \{\s*(?:_ = )?(?:await )?(\w+)\(/).map { String($0.1) })
        var offen: [Int] = []
        for (i, z) in zeilen.enumerated() where zugriff.contains(where: z.contains) && !z.trimmingCharacters(in: .whitespaces).hasPrefix("//") {
            guard let start = zeilen[...i].lastIndex(where: { $0.firstMatch(of: mitglied) != nil }) else { continue }
            let kopf = zeilen[start]
            // Verweise auf eine Sammlung (`var db`, `var msgs`) sind erst beim Benutzen ein Zugriff
            if kopf.contains("Firestore {") || kopf.contains("Reference {") { continue }
            let wert = kopf.contains("var "), ansicht = kopf.contains("some View")
            let laedt = kopf.firstMatch(of: /func (\w+)/).map { beimErscheinen.contains(String($0.1)) } ?? false
            guard wert || ansicht || laedt else { continue }
            if !zeilen[start...i].joined(separator: "\n").contains("FirebaseStart.an") { offen.append(i + 1) }
        }
        return offen
    }
}
