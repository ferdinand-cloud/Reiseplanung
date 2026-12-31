import Foundation
import Testing
@testable import Yovamo
import YovamoKern

/// Nach dem Abmelden stirbt jeder Firestore-Horcher; ein Modell, das sich sein Konto merkt, startete beim Anmelden mit demselben Konto
/// nicht neu (Freunde, Stories, Mitteilungen … standen bis zum Neustart der App; Analyse 31.12.2026).
@Suite("Abmelden räumt alle Live-Daten auf")
@MainActor
struct KontoAufraeumenTests {
    @Test func freundeUndStandortSindLeer() {
        FreundeModell.shared.vorschau(ich: "a", freunde: ["b", "c"])
        FreundeStandort.shared.vorschau(uid: "a", einstellung: StandortEinstellung(), liste: [], ich: nil)
        ProfilLader.shared.vorschau("b", Profil(felder: ["name": "B"]))
        #expect(FreundeModell.shared.kreis.freunde.count == 2)
        KontoAufraeumen.alles()
        #expect(FreundeModell.shared.uid == nil)
        #expect(FreundeModell.shared.kreis.freunde.isEmpty)
        #expect(FreundeStandort.shared.uid == nil)
        #expect(MitreisendeStandort.shared.uid == nil)
        #expect(ProfilLader.shared.profile.isEmpty)
    }

    /// Suchverlauf, Entwürfe und Tavi-Chats gehören nicht zum nächsten Konto; Einstellungen des Geräts bleiben
    @Test func persoenlichesAufDemGeraetGehtBeimAbmelden() throws {
        let d = try #require(UserDefaults(suiteName: "konto-aufraeumen-test"))
        for k in KontoAufraeumen.persoenlich { d.set("x", forKey: k) }
        d.set("1", forKey: "rp-upcell")
        KontoAufraeumen.geraetLeeren(d)
        #expect(KontoAufraeumen.persoenlich.allSatisfy { d.object(forKey: $0) == nil })
        #expect(d.string(forKey: "rp-upcell") == "1")
        d.removePersistentDomain(forName: "konto-aufraeumen-test")
    }

    /// Jedes gemeinsame Modell mit Horcher UND gemerktem Konto steht in `KontoAufraeumen` (oder begründet hier)
    @Test func jedesModellMitHorcherIstEingetragen() throws {
        let ordner = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Yovamo")
        let dateien = FileManager.default.enumerator(at: ordner, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
        try #require(dateien.count > 50)
        // räumt ein anderer auf: AboModell ← FreundeModell, Online/UebersichtLesen ← ChatModell; LaenderDienst: nur Länderumrisse, kein Konto
        let ueberAndere: Set<String> = ["AboModell", "Online", "UebersichtLesen", "LaenderDienst"]
        let liste = try String(contentsOf: ordner.appendingPathComponent("Konto/KontoAufraeumen.swift"), encoding: .utf8)
        let muster = try NSRegularExpression(pattern: #"static let (?:shared|echt) = (\w+)\("#)
        var fehlt: [String] = []
        for u in dateien where u.pathExtension == "swift" {
            let t = try String(contentsOf: u, encoding: .utf8)
            guard t.contains("ListenerRegistration") else { continue }
            for m in muster.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
                guard let r = Range(m.range(at: 1), in: t) else { continue }
                let name = String(t[r])
                if !ueberAndere.contains(name), !liste.contains(name + ".shared.") { fehlt.append(name) }
            }
        }
        #expect(fehlt.isEmpty, "Horcher ohne Aufräumen beim Abmelden: \(fehlt.joined(separator: ", "))")
    }
}
