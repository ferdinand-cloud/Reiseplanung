import Testing
import Foundation
import UIKit
import FirebaseCore
import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage
import YovamoKern
@testable import Yovamo

/// Story teilen mit dem echten Schreibweg der App (`StorySenden`) gegen die Firebase-Emulatoren und die Regeln aus `regeln/`.
/// Läuft nur auf Wunsch, sonst übersprungen:
///   cd regeln && npm ci && npx firebase emulators:start --project demo-rp --only auth,firestore,storage   (Java 21)
///   TEST_RUNNER_YOVAMO_EMULATOR=1 xcodebuild test … -only-testing:YovamoTests/StoryEmulatorTests
@Suite("Story teilen am Emulator", .serialized, .enabled(if: ProcessInfo.processInfo.environment["YOVAMO_EMULATOR"] == "1"))
struct StoryEmulatorTests {
    private static let jpeg: Data = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 60)).jpegData(withCompressionQuality: 0.8) { c in
        UIColor.orange.setFill()
        c.fill(CGRect(x: 0, y: 0, width: 40, height: 60))
    }
    private var db: FirebaseFirestore.Firestore { FirebaseFirestore.Firestore.firestore() }
    private var datei: FirebaseStorage.Storage { FirebaseStorage.Storage.storage() }

    /// Sicherung: nie gegen ein echtes Projekt
    private func neuesKonto() async throws -> String {
        try #require(FirebaseApp.app()?.options.projectID == "demo-rp", "Emulator nicht eingerichtet")
        return try await Auth.auth().createUser(withEmail: "t\(UUID().uuidString.prefix(8))@example.com", password: "geheim123").user.uid
    }

    private func auftrag(_ ich: String) -> StoryAuftrag {
        var a = StoryAuftrag(ich: ich, um: Date().timeIntervalSince1970 * 1000)
        a.name = "Test"
        a.text = "Abendlicht"
        a.ort = .init(name: "Brooklyn Bridge", kategorie: "sight", breite: 40.7, laenge: -73.9, adresse: "")
        a.vorschau = "data:image/jpeg;base64,AA"
        return a
    }

    private func stories(_ ich: String) async throws -> [String] {
        try await db.collection("stories").document(ich).collection("items").getDocuments(source: .server).documents.map(\.documentID)
    }

    private func verzeichnis(_ ich: String) async throws -> [String] {
        let d = try await db.collection("stidx").document(ich).getDocument(source: .server).data()
        return (d?["l"] as? [[String: Any]] ?? []).compactMap { $0["s"] as? String }
    }

    @Test func teilenUndZweiterVersuch() async throws {
        let ich = try await neuesKonto()
        let a = auftrag(ich)
        try await StorySenden.senden(a, jpeg: Self.jpeg) { _ in }
        #expect(try await stories(ich) == [a.id])
        #expect(try await verzeichnis(ich) == [a.id])
        #expect(try await datei.reference(withPath: "stories/\(ich)/\(a.id)").data(maxSize: 1_000_000) == Self.jpeg)
        // Antwort ging verloren: noch einmal mit derselben Kennung
        try await StorySenden.senden(a, jpeg: Self.jpeg) { _ in }
        #expect(try await stories(ich) == [a.id])
        #expect(try await verzeichnis(ich) == [a.id])
    }

    /// nur die Datei, wie ein Versuch, der danach abbrach. nonisolated wie `StorySenden`; dieselbe Standard-Instanz, die
    /// `FirebaseStart.emulatorEinrichten` auf den Emulator gestellt hat
    nonisolated private static func dateiHochladen(_ a: StoryAuftrag, _ jpeg: Data) async throws {
        let m = StorageMetadata()
        m.contentType = "image/jpeg"
        m.customMetadata = ["by": a.ich, "lv": a.stufe, "exp": String(Int64(a.ablauf))]
        let ref = FirebaseStorage.Storage.storage().reference(withPath: "stories/\(a.ich)/\(a.id)")
        _ = try await ref.putDataAsync(jpeg, metadata: m)
    }

    @Test func dateiSchonObenUndGleichzeitig() async throws {
        let ich = try await neuesKonto()
        let a = auftrag(ich)
        try await Self.dateiHochladen(a, Self.jpeg)
        async let eins: Void = StorySenden.senden(a, jpeg: Self.jpeg) { _ in }
        async let zwei: Void = StorySenden.senden(a, jpeg: Self.jpeg) { _ in }
        _ = try await (eins, zwei)
        #expect(try await stories(ich) == [a.id])
        #expect(try await verzeichnis(ich) == [a.id])
    }

    @Test func gruppeUndMarkierte() async throws {
        let ich = try await neuesKonto()
        var a = auftrag(ich)
        a.stufe = "g"; a.an = ["freund"]; a.engeFreunde = true; a.teilbar = false; a.markiert = [ich, "freund"]
        try await StorySenden.senden(a, jpeg: Self.jpeg) { _ in }
        #expect(try await stories(ich) == [a.id])
    }

    /// ganzer Weg wie in der App: Auftrag, Hochladen, „Geteilt“
    @Test func hochladenBisGeteilt() async throws {
        let ich = try await neuesKonto()
        let h = StoryHochladen(ordner: nil, weg: { try await StorySenden.senden($0, jpeg: $1, fortschritt: $2) })
        let a = auftrag(ich)
        #expect(h.teilen(a, jpeg: Self.jpeg, melden: false))
        for _ in 0..<150 where h.liste[a.id]?.zustand == .laeuft { try await Task.sleep(for: .milliseconds(100)) }
        #expect(h.liste[a.id]?.zustand == .fertig)
        #expect(try await stories(ich) == [a.id])
    }

    @Test func fremderOrdnerWirdAbgelehnt() async throws {
        _ = try await neuesKonto()
        var abgelehnt = false
        do { try await StorySenden.senden(auftrag("jemand-anders"), jpeg: Self.jpeg) { _ in } } catch { abgelehnt = StorySenden.abgelehnt(error) }
        #expect(abgelehnt)
    }
}
