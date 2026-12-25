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
///   Signiert bauen (CODE_SIGN_IDENTITY=-, mit keychain-access-groups), sonst scheitert die Anmeldung am Schlüsselbund (17995).
@Suite("Story teilen am Emulator", .serialized, .enabled(if: ProcessInfo.processInfo.environment["YOVAMO_EMULATOR"] == "1"))
struct StoryEmulatorTests {
    private static let jpeg: Data = UIGraphicsImageRenderer(size: CGSize(width: 40, height: 60)).jpegData(withCompressionQuality: 0.8) { c in
        UIColor.orange.setFill()
        c.fill(CGRect(x: 0, y: 0, width: 40, height: 60))
    }

    // Alle Firebase-Aufrufe nonisolated mit lokal angelegten Referenzen (Swift 6: Firebase-Objekte sind nicht Sendable) und nur
    // mit einfachen Werten als Ergebnis. Standard-Instanzen, die `FirebaseStart.emulatorEinrichten` auf den Emulator stellt.

    /// Sicherung: nie gegen ein echtes Projekt
    nonisolated private static func neuesKonto() async throws -> String {
        try #require(FirebaseApp.app()?.options.projectID == "demo-rp", "Emulator nicht eingerichtet")
        return try await Auth.auth().createUser(withEmail: "t\(UUID().uuidString.prefix(8))@example.com", password: "geheim123").user.uid
    }

    nonisolated private static func stories(_ ich: String) async throws -> [String] {
        let ref = FirebaseFirestore.Firestore.firestore().collection("stories").document(ich).collection("items")
        return try await ref.getDocuments(source: .server).documents.map(\.documentID)
    }

    nonisolated private static func verzeichnis(_ ich: String) async throws -> [String] {
        let ref = FirebaseFirestore.Firestore.firestore().collection("stidx").document(ich)
        let d = try await ref.getDocument(source: .server).data()
        return (d?["l"] as? [[String: Any]] ?? []).compactMap { $0["s"] as? String }
    }

    nonisolated private static func dateiLaden(_ ich: String, _ sid: String) async throws -> Data {
        let ref = FirebaseStorage.Storage.storage().reference(withPath: "stories/\(ich)/\(sid)")
        return try await ref.data(maxSize: 1_000_000)
    }

    private func auftrag(_ ich: String) -> StoryAuftrag {
        var a = StoryAuftrag(ich: ich, um: Date().timeIntervalSince1970 * 1000)
        a.name = "Test"
        a.text = "Abendlicht"
        a.ort = .init(name: "Brooklyn Bridge", kategorie: "sight", breite: 40.7, laenge: -73.9, adresse: "")
        a.vorschau = "data:image/jpeg;base64,AA"
        return a
    }

    /// genau diese eine Story, auch im Verzeichnis
    private func nurDiese(_ a: StoryAuftrag) async throws {
        let da = try await Self.stories(a.ich), verz = try await Self.verzeichnis(a.ich)
        #expect(da == [a.id])
        #expect(verz == [a.id])
    }

    @Test func teilenUndZweiterVersuch() async throws {
        let ich = try await Self.neuesKonto()
        let a = auftrag(ich), jpeg = Self.jpeg
        try await StorySenden.senden(a, jpeg: jpeg) { _ in }
        try await nurDiese(a)
        let geladen = try await Self.dateiLaden(ich, a.id)
        #expect(geladen == jpeg)
        // Antwort ging verloren: noch einmal mit derselben Kennung
        try await StorySenden.senden(a, jpeg: jpeg) { _ in }
        try await nurDiese(a)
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
        let ich = try await Self.neuesKonto()
        let a = auftrag(ich)
        let jpeg = Self.jpeg
        try await Self.dateiHochladen(a, jpeg)
        async let eins: Void = StorySenden.senden(a, jpeg: jpeg) { _ in }
        async let zwei: Void = StorySenden.senden(a, jpeg: jpeg) { _ in }
        _ = try await (eins, zwei)
        try await nurDiese(a)
    }

    @Test func gruppeUndMarkierte() async throws {
        let ich = try await Self.neuesKonto()
        var a = auftrag(ich)
        a.stufe = "g"; a.an = ["freund"]; a.engeFreunde = true; a.teilbar = false; a.markiert = [ich, "freund"]
        try await StorySenden.senden(a, jpeg: Self.jpeg) { _ in }
        try await nurDiese(a)
    }

    /// ganzer Weg wie in der App: Auftrag, Hochladen, „Geteilt“
    @Test func hochladenBisGeteilt() async throws {
        let ich = try await Self.neuesKonto()
        let h = StoryHochladen(ordner: nil, weg: { try await StorySenden.senden($0, jpeg: $1, fortschritt: $2) })
        let a = auftrag(ich)
        #expect(h.teilen(a, jpeg: Self.jpeg, melden: false))
        for _ in 0..<150 where h.liste[a.id]?.zustand == .laeuft { try await Task.sleep(for: .milliseconds(100)) }
        #expect(h.liste[a.id]?.zustand == .fertig)
        try await nurDiese(a)
    }

    @Test func fremderOrdnerWirdAbgelehnt() async throws {
        _ = try await Self.neuesKonto()
        var abgelehnt = false
        do { try await StorySenden.senden(auftrag("jemand-anders"), jpeg: Self.jpeg) { _ in } } catch { abgelehnt = StorySenden.abgelehnt(error) }
        #expect(abgelehnt)
    }
}
