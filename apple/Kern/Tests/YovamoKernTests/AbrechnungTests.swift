import Foundation
import Testing
@testable import YovamoKern

/// Gleiche Werte wie der Klicktest „Abrechnung (Entwurf A, 19.12.2026)“ der Web-App (tests/smoke.mjs)
@Suite("Abrechnung rechnet wie die Web-App")
struct AbrechnungTests {
    let namen = ["u_me": "Du", "u_anna": "@anna", "u_ludwig": "@Ludwig"]
    func name(_ p: String) -> String { namen[p] ?? p }
    let drei = ["u_me", "u_anna", "u_ludwig"]

    @Test func aufteilen() {
        #expect(Abrechnung.aufteilen(betrag: 1000, teilnehmer: drei, art: .gleich, werte: [:], zahler: "u_me", name: name).anteile
                == ["u_me": 334, "u_anna": 333, "u_ludwig": 333])
        let b = Abrechnung.aufteilen(betrag: 8400, teilnehmer: drei, art: .betraege, werte: ["u_anna": 3000], zahler: "u_me", name: name)
        #expect(b.anteile == ["u_anna": 3000, "u_me": 2700, "u_ludwig": 2700])
        #expect(b.offen == 0)
        let c = Abrechnung.aufteilen(betrag: 1000, teilnehmer: drei, art: .prozent,
                                     werte: ["u_me": 3333, "u_anna": 3333, "u_ludwig": 3334], zahler: "u_me", name: name)
        #expect(c.anteile == ["u_me": 334, "u_anna": 333, "u_ludwig": 333])
        #expect(c.offen == 0)
        #expect(Abrechnung.aufteilen(betrag: 1000, teilnehmer: ["u_me", "u_anna"], art: .anteile, werte: ["u_me": 2, "u_anna": 1],
                                     zahler: "u_me", name: name).anteile == ["u_me": 667, "u_anna": 333])
        #expect(Abrechnung.aufteilen(betrag: 1000, teilnehmer: ["u_me", "u_anna"], art: .betraege, werte: ["u_me": 300, "u_anna": 300],
                                     zahler: "u_me", name: name).offen == 400)
    }

    @Test func betragLesen() {
        #expect(Abrechnung.betragLesen("62+22") == 8400)
        #expect(Abrechnung.betragLesen("1.234,5") == 123450)
        #expect(Abrechnung.betragLesen("12,3,4") == nil)
        #expect(Abrechnung.betragLesen("30") == 3000)
        #expect(Abrechnung.betragLesen("10-2,50") == 750)
        #expect(Abrechnung.wertLesen(.prozent, "33,33") == 3333)
        #expect(Abrechnung.zahlLesen("0,92") == 0.92)
    }

    @Test func saldenUndBegleichen() {
        var k = Abrechnung.Konfig()
        k.kurse["USD"] = 0.92
        let e = Abrechnung.Eintrag(id: "k1", titel: "Abendessen", betrag: 8400, waehrung: "USD", zahler: "u_me",
                                   anteile: ["u_anna": 3000, "u_me": 2700, "u_ludwig": 2700], art: .betraege)
        let st = Abrechnung.stand([e], personen: drei, konfig: k, ich: "u_me")
        #expect(st.gesamt == 7728)
        #expect(st.meins == 2484)
        #expect(st.saldo("u_me") == 5244)
        #expect(st.saldo("u_anna") == -2760)
        let z = Abrechnung.begleichen(st)
        #expect(z == [Abrechnung.Ueberweisung(von: "u_anna", an: "u_me", cent: 2760),
                      Abrechnung.Ueberweisung(von: "u_ludwig", an: "u_me", cent: 2484)])
        let bezahlt = z.map { Abrechnung.Eintrag(id: "z" + $0.von, zahlung: true, betrag: $0.cent, waehrung: "EUR", zahler: $0.von, an: $0.an) }
        #expect(Abrechnung.begleichen(Abrechnung.stand([e] + bezahlt, personen: drei, konfig: k, ich: "u_me")).isEmpty)
        // ohne Kurs zählt die Ausgabe nicht
        #expect(Abrechnung.stand([e], personen: drei, konfig: Abrechnung.Konfig(), ich: "u_me").gesamt == 0)
        #expect(Abrechnung.fehlendeKurse([e], konfig: Abrechnung.Konfig()) == ["USD"])
    }

    @Test func felderWieRegeln() {
        let e = Abrechnung.Eintrag(id: "k1", titel: "A", betrag: 8400, waehrung: "USD", zahler: "u_me", anteile: ["u_me": 8400],
                                   art: .betraege, werte: ["u_me": 8400], datum: 1_766_142_000_000, tag: 2, von: "u_me", angelegt: 1)
        let d = e.felder(ich: "u_me", geaendert: nil)
        #expect(Set(d.keys).isSubset(of: ["art", "t", "b", "w", "p", "s", "m", "v", "d", "tag", "pid", "cat", "bel", "cr", "at", "ed", "edBy"]))
        #expect(d["d"] is Int)
        #expect(d["at"] is Int)
        #expect((d["v"] as? [String: Any])?["u_me"] is Int)
        let zurueck = Abrechnung.Eintrag(id: "k1", felder: d)
        #expect(zurueck?.anteile == ["u_me": 8400])
        var k = Abrechnung.Konfig()
        k.gaeste["g_x"] = "Paul"
        #expect(Set(k.felder.keys).isSubset(of: ["kw", "ku", "g", "pp", "zu", "zuBy", "zuAt"]))
        #expect(Abrechnung.Konfig(felder: k.felder).gaeste == ["g_x": "Paul"])
    }

    @Test func geldUndTag() {
        #expect(Abrechnung.geld(5244, "EUR") == "52,44\u{00a0}€")
        #expect(Abrechnung.geld(-123456, "USD") == "−1.234,56\u{00a0}$")
        #expect(Abrechnung.geld(1500, "JPY") == "15\u{00a0}¥")
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Berlin")!
        let d = cal.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: 12))!
        #expect(Abrechnung.reisetag(d, start: "2026-12-11", ende: "2026-12-16", kalender: cal) == 3)
        #expect(Abrechnung.reisetag(d, start: "2026-12-14", ende: "2026-12-16", kalender: cal) == 0)
        #expect(Abrechnung.paypalLink(name: "anna", cent: 2760, waehrung: "EUR")?.absoluteString == "https://www.paypal.me/anna/27.60EUR")
    }

    /// Neue Einträge anderer verschieben die Liste: Die gewählte Zahlung bleibt über ihre Kennung dieselbe, oder sie ist weg.
    @Test func auswahlTrifftDieselbeZahlung() {
        let a = Abrechnung.Ueberweisung(von: "x", an: "y", cent: 500), b = Abrechnung.Ueberweisung(von: "z", an: "y", cent: 900)
        let gewaehlt: Set<String> = [a.kennung]
        #expect([b, a].filter { gewaehlt.contains($0.kennung) } == [a])
        #expect([b, .init(von: "x", an: "y", cent: 700)].filter { gewaehlt.contains($0.kennung) }.isEmpty)
    }

    /// Zwei Personen ändern gleichzeitig Einstellungen: geschrieben wird nur das eigene Geänderte
    @Test func einstellungenNurGeaendertes() {
        var alt = Abrechnung.Konfig()
        alt.kurse = ["USD": 0.9, "GBP": 1.1]; alt.gaeste = ["g_1": "Tom"]; alt.paypal = ["a": "anna"]
        var neu = alt
        neu.kurse["USD"] = 0.95; neu.kurse["GBP"] = nil; neu.gaeste["g_2"] = "Eva"
        let d = neu.aenderungen(gegen: alt, weg: "WEG")
        #expect(Set(d.keys) == ["ku", "g"])
        let ku = d["ku"] as? [String: Any] ?? [:]
        #expect(ku["USD"] as? Double == 0.95 && ku["GBP"] as? String == "WEG")
        #expect((d["g"] as? [String: Any])?.keys.sorted() == ["g_2"])
        #expect(alt.aenderungen(gegen: alt, weg: "WEG").isEmpty)
    }

    /// Kurse gelten je Reisewährung
    @Test func waehrungWechselRechnetUm() {
        var k = Abrechnung.Konfig()
        k.kurse = ["USD": 0.8, "GBP": 1.2]
        k.waehrungWechseln(auf: "USD")
        #expect(k.waehrung == "USD" && k.kurse == ["EUR": 1.25, "GBP": 1.5])
        k.waehrungWechseln(auf: "JPY")
        #expect(k.waehrung == "JPY" && k.kurse.isEmpty)
    }

    @Test func paypalNameAusAdresse() {
        #expect(Abrechnung.paypalName("https://www.paypal.me/Anna.M/25") == "Anna.M")
        #expect(Abrechnung.paypalName(" anna ") == "anna")
        #expect(Abrechnung.paypalName("paypal.me/") == "")
    }
}
