import Foundation
import Testing
@testable import YovamoKern

@Suite("Konto erstellen und Passwort vergessen wie die Web-App")
struct KontoRegelnTests {
    @Test func benutzername() {
        #expect(KontoRegeln.benutzernameGueltig("@anna.b"))
        #expect(KontoRegeln.benutzernameGueltig("a_b-c"))
        #expect(!KontoRegeln.benutzernameGueltig("ab"))
        #expect(!KontoRegeln.benutzernameGueltig("änne"))
        #expect(!KontoRegeln.benutzernameGueltig("anna b"))
        #expect(!KontoRegeln.benutzernameGueltig(String(repeating: "x", count: 21)))
        #expect(KontoRegeln.benutzername(" @Anna ") == "Anna")
    }

    @Test func emailUndPasswort() {
        #expect(KontoRegeln.emailGueltig("a@b.de"))
        #expect(!KontoRegeln.emailGueltig("a@b"))
        #expect(!KontoRegeln.passwoerterFalsch("geheim12", "geh", endgueltig: false))
        #expect(KontoRegeln.passwoerterFalsch("geheim12", "geheim13", endgueltig: false))
        #expect(KontoRegeln.passwoerterFalsch("geheim12", "geh", endgueltig: true))
        #expect(!KontoRegeln.passwoerterFalsch("geheim12", "", endgueltig: true))
    }

    @Test func sendungen() {
        var s = MailSendungen()
        #expect(s.zustand("a@b.de", jetzt: 0).ab <= 0)
        s.gesendet("A@b.de", jetzt: 1_000)
        let z = s.zustand("a@b.de", jetzt: 31_000)
        #expect(z.anzahl == 1)
        #expect(!z.grenze)
        #expect(z.ab == 61_000)
        #expect(s.knopfText("a@b.de", jetzt: 31_000, uhr: { _ in "" }) == "Erneut senden in 0:30")
        #expect(s.knopfText("a@b.de", jetzt: 70_000, uhr: { _ in "" }) == "Erneut senden")
        s.gesendet("a@b.de", jetzt: 100_000)
        s.gesendet("a@b.de", jetzt: 200_000)
        let g = s.zustand("a@b.de", jetzt: 300_000)
        #expect(g.grenze)
        #expect(g.ab == 1_000 + MailSendungen.stunde)
        #expect(s.knopfText("a@b.de", jetzt: 300_000, uhr: { _ in "12:00" }) == "Erneut senden ab 12:00")
        s.bereinigen(jetzt: 1_000 + MailSendungen.stunde + 1)
        #expect(s.zeiten["a@b.de"]?.count == 2)
    }

    @Test func serverSperre() {
        let s = MailSendungen()
        let z = s.zustand("x@y.de", jetzt: 0, sperreBis: 5_000)
        #expect(z.grenze)
        #expect(z.ab == 5_000)
    }
}
