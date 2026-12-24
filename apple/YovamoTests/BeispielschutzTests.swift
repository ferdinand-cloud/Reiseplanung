import Testing
import Foundation
import UIKit
import YovamoKern
@testable import Yovamo

/// Beispielreise im Rundgang: „nichts wird gespeichert“ (24.12.2026, Rundgang/Beispielschutz.swift)
@Suite("Beispielreise speichert nichts", .serialized)
@MainActor struct BeispielschutzTests {
    private func imSchutz(_ f: () async throws -> Void) async rethrows {
        Beispielschutz.setzen(true)
        defer { Beispielschutz.setzen(false) }
        try await f()
    }

    @Test func schalterSperrtFirebase() async {
        await imSchutz {
            #expect(!FirebaseStart.an)
            #expect(throws: Beispielschutz.Fehler.self) { try Beispielschutz.pruefen() }
        }
        #expect(!Beispielschutz.an)
    }

    /// Ein schon laufendes Hochladen echter Fotos bleibt beim echten Konto
    @Test func laufendesHochladenBleibtEcht() async {
        await imSchutz {
            Beispielschutz.$echtesKonto.withValue(true) { #expect(!Beispielschutz.an) }
            #expect(Beispielschutz.an)
        }
    }

    @Test func schreibwegeBrechenAb() async {
        await imSchutz {
            await #expect(throws: Beispielschutz.Fehler.self) {
                _ = try await ReiseSpeicher.anlegen(.objekt(["id": .text("x")]), uid: "u", mail: "", heute: "2026-12-24", minutenOst: 60)
            }
            await #expect(throws: Beispielschutz.Fehler.self) {
                try await FotoHochladen.hochladen(reise: "t", foto: "p", jpeg: Data(), ort: "o", ich: "u", privat: false)
            }
        }
    }

    /// Modelle mit Kontodaten haben im Beispiel eine eigene Fassung
    @Test func modelleSindGetrennt() async {
        let chat = ChatModell.shared, freunde = FreundeModell.shared, entdecken = EntdeckenModell.shared
        await imSchutz {
            #expect(ChatModell.shared !== chat)
            #expect(FreundeModell.shared !== freunde)
            #expect(EntdeckenModell.shared !== entdecken)
            #expect(eigeneUid() == BeispielNewYork.ich)
        }
        #expect(ChatModell.shared === chat)
    }

    /// Nach dem Rundgang darf nichts vom Beispiel übrig sein
    @Test func aufraeumenNimmtBeispielZurueck() async {
        await imSchutz {
            BeispielDaten.einrichten(beobachter: false)
            #expect(EntdeckenModell.vorschau != nil)
            #expect(GespraechModell.vorschau[BeispielDaten.chatId] != nil)
            BeispielDaten.aufraeumen()
        }
        #expect(EntdeckenModell.vorschau == nil)
        #expect(TeilenVorschau.reisen == nil)
        #expect(TeilenVorschau.story == nil)
        #expect(GespraechModell.vorschau[BeispielDaten.chatId] == nil)
    }

    /// Aufnahme je Karte und Fotos der Beispielreise sind im App-Paket (sonst zeigte die Karte nur ihr Symbol)
    @Test func bilderSindDabei() {
        for k in Rundgang.karten where k.ziel != nil { #expect(UIImage(named: k.bild) != nil, "\(k.bild) fehlt") }
        for f in BeispielNewYork.fotos { #expect(UIImage(named: "beispiel-" + f) != nil, "beispiel-\(f) fehlt") }
    }

    @Test func rolleDerBeispielreise() {
        let eigene = BeispielDaten.kopf(beobachter: false), fremde = BeispielDaten.kopf(beobachter: true)
        #expect(!eigene.istBeobachter(BeispielDaten.ich) && eigene.besitzer == BeispielDaten.ich)
        #expect(fremde.istBeobachter(BeispielDaten.ich) && fremde.besitzer == BeispielNewYork.hannah)
    }

    /// Jeder Schreibzugriff im Quelltext steht in einer Funktion, die die Beispielreise vorher ausschließt.
    /// Wer einen neuen Schreibweg baut: als erste Zeile `try Beispielschutz.pruefen()` bzw. `guard !Beispielschutz.an else { … }`.
    @Test func schreibwegeImQuelltextGeschuetzt() throws {
        let ordner = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Yovamo")
        let schreibt = try Regex(#"\.(setData|updateData|commit|putDataAsync|putData|runTransaction)\(|\.delete\(\)"#)
        let funktion = try Regex(#"^\s*(@\w+\s+)*(nonisolated |private |fileprivate |static |override |public )*(func|init)\b"#)
        var offen: [String] = []
        let dateien = FileManager.default.enumerator(at: ordner, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
        try #require(dateien.count > 50)
        for u in dateien where u.pathExtension == "swift" && u.lastPathComponent != "Beispielschutz.swift" {
            let zeilen = try String(contentsOf: u, encoding: .utf8).components(separatedBy: "\n")
            for (i, z) in zeilen.enumerated() where z.contains(schreibt) && !z.trimmingCharacters(in: .whitespaces).hasPrefix("//") {
                let start = zeilen[...i].lastIndex { $0.contains(funktion) } ?? 0
                let rumpf = zeilen[start...i].joined(separator: "\n")
                if !rumpf.contains("Beispielschutz.") && !rumpf.contains("FirebaseStart.an") && !rumpf.contains("sammlung else") {
                    offen.append("\(u.lastPathComponent):\(i + 1)")
                }
            }
        }
        #expect(offen.isEmpty, "Schreibwege ohne Beispielschutz: \(offen.joined(separator: ", "))")
    }
}
