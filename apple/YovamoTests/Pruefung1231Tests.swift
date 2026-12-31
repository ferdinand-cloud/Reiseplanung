import Foundation
import Testing
@testable import Yovamo

/// Fehler aus der Gesamtanalyse vom 31.12.2026 (docs/FEHLERPROTOKOLL.md, Punkte ab 20), soweit ohne Oberfläche prüfbar.
struct Pruefung1231Tests {
    private static let app = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appending(path: "Yovamo")

    private static func quelle(_ pfad: String) throws -> String {
        try String(contentsOf: app.appending(path: pfad), encoding: .utf8)
    }

    /// Langes Tagebuch wurde im PDF an der Seitenhöhe abgeschnitten: Die Stücke müssen zusammen den ganzen Text ergeben.
    @Test func pdfTextGehtNichtVerloren() {
        let text = (1...900).map { "Wort\($0)" }.joined(separator: " ")
        let teile = ReisePDF.stuecke(text, breite: 400, zeilen: 30)
        #expect(teile.count > 1)
        let ohne = { (s: String) in s.filter { !$0.isWhitespace } }
        #expect(ohne(teile.joined()) == ohne(text))
    }

    /// Beim Öffnen einer Ausgabe setzt das Laden Art und Zahler. Ein `onChange` darauf überschrieb die gespeicherte Aufteilung.
    @Test func ausgabeBehaeltAufteilung() throws {
        let q = try Self.quelle("Abrechnung/AusgabeBlatt.swift")
        #expect(!q.contains(".onChange(of: art)"))
        #expect(!q.contains(".onChange(of: zahler)"))
    }

    /// Fotogalerie immer als Vollbild: im Blatt griff das Wegwischen des Blatts vor dem der Galerie.
    @Test func galerieImmerVollbild() throws {
        let q = try Self.quelle("Start/BeobachterKarte.swift")
        #expect(q.contains(".fullScreenCover"))
    }

    /// Gemeinsame Reise im fremden Profil: Das Ziel muss dort angemeldet sein, wo das Profil geöffnet wird (Chat, Entdecken …).
    @Test func gemeinsameReiseHatEinZiel() throws {
        #expect(try Self.quelle("Profil/Gemeinsam.swift").contains("NavigationLink(value: GemeinsameReiseZiel("))
        #expect(try Self.quelle("Profil/FremdesProfil.swift").contains(".navigationDestination(for: GemeinsameReiseZiel.self)"))
        // Chat aus dem Hinweis-Banner: eigener Stapel, braucht dieselben Ziele (Kontaktkarte, Mitglieder)
        #expect(try Self.quelle("Chat/ChatHinweis.swift").contains(".profilZiele("))
    }

    /// Die App schreibt seit Dezember selbst: Kein Text verweist fürs Ändern auf die Web-App.
    @Test func keinVerweisAufWebAppFuersAendern() throws {
        for f in ["Reisen/ReiseSpeicher.swift", "Fotos/FotoHochladen.swift", "Planer/EtappenMenue.swift", "Planer/PlanerSeite.swift", "Planer/PlanerBausteine.swift"] {
            #expect(!(try Self.quelle(f)).contains("vorerst in der Web-App"), "\(f)")
        }
    }

    /// Begleichen: Auswahl nach Inhalt statt Platz in der Liste, sonst trifft „bezahlt“ nach einer fremden Änderung eine andere Zahlung.
    @Test func begleichenWaehltNachInhalt() throws {
        #expect(!(try Self.quelle("Abrechnung/BegleichenBlatt.swift")).contains("gewaehlt.contains($0.offset)"))
    }

    /// Meldungen sagen, was wirklich geschah: Fehler beim Weiterleiten ist nicht „hatten sie schon“.
    @Test func weiterleitenSagtWasGeschah() {
        #expect(AnkuendigenModell.weiterleitText(ok: 2, schon: 1, fehler: 0) == "An 2 Freunde weitergeleitet · 1 hatte sie schon")
        #expect(AnkuendigenModell.weiterleitText(ok: 1, schon: 0, fehler: 2) == "An 1 Freund weitergeleitet · 2 nicht gesendet")
        #expect(AnkuendigenModell.weiterleitText(ok: 0, schon: 2, fehler: 0) == "Die gewählten Freunde haben sie schon")
        #expect(AnkuendigenModell.weiterleitText(ok: 0, schon: 0, fehler: 1) == "Weiterleiten hat nicht geklappt")
    }

    /// „gelöscht“ und „eingeplant“ erst zeigen, wenn das Speichern geklappt hat.
    @Test func erfolgErstNachDemSpeichern() throws {
        let q = try Self.quelle("Planer/PlanerBausteine.swift")
        #expect(q.contains("if f == nil { danach?() }"))
        #expect(!(try Self.quelle("Planer/TagesplanSeite.swift")).contains("meldung: $meldung)\n        withAnimation"))
    }

    /// Dunkelmodus: Hausumrisse lagen als weißes Netz über der Karte, der Kopf der Chat-Info blieb hell unter weißer Uhrzeit.
    @Test func dunkelOhneHelleReste() throws {
        #expect(try Self.quelle("Karte/KartenFarben.swift").contains("f.fillOutlineColor = farbe("))
        #expect(try Self.quelle("Chat/ChatInfo.swift").contains(".opacity(schema == .dark ? 0.35 : 1)"))
    }
}
