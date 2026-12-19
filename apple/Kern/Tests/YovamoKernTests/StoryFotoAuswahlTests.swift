import Foundation
import Testing
@testable import YovamoKern

/// „Neue Story“ › Fotoauswahl (Ferdinand 19.12.2026, Entwurf story-neu/runde3)
@Suite struct StoryFotoAuswahlTests {
    static var utc: Calendar {
        var k = Calendar(identifier: .gregorian)
        k.timeZone = TimeZone(identifier: "UTC")!
        return k
    }

    static func zeit(_ s: String, _ stunde: Int = 12) -> Date {
        let t = s.split(separator: "-").compactMap { Int($0) }
        return utc.date(from: DateComponents(year: t[0], month: t[1], day: t[2], hour: stunde))!
    }

    static let reise = Reise(id: "t", roh: .objekt([
        "name": .text("Portugal"), "start": .text("2026-12-17"), "end": .text("2026-12-19"),
        "orte": .liste([
            .objekt(["n": .text("Lissabon"), "from": .text("2026-12-17"), "to": .text("2026-12-17")]),
            .objekt(["n": .text("Sintra"), "from": .text("2026-12-18"), "to": .text("2026-12-18")]),
            .objekt(["n": .text("Lissabon"), "from": .text("2026-12-19"), "to": .text("2026-12-19")])
        ]),
        "places": .objekt([
            "pena": .objekt(["n": .text("Palácio da Pena"), "la": .zahl(38.7876), "lo": .zahl(-9.3906)]),
            "pena2": .objekt(["n": .text("Terrasse"), "of": .text("pena"), "la": .zahl(38.7877), "lo": .zahl(-9.3905)]),
            "torre": .objekt(["n": .text("Torre de Belém"), "la": .zahl(38.6916), "lo": .zahl(-9.2160)]),
            "frei": .objekt(["n": .text("Ohne Tag"), "la": .zahl(38.7), "lo": .zahl(-9.1)]),
            "slot": .objekt(["n": .text("Mittagessen"), "k": .text("slot")])
        ]),
        "order": .objekt([
            "2026-12-17": .liste([.text("torre")]),
            "2026-12-18": .liste([.text("pena"), .text("slot")])
        ])
    ]))

    @Test func zuletztOhneAbschnitteUndOhneOrt() {
        let f = [StoryMediathekFoto(kennung: "a", datum: Self.zeit("2026-12-19"), breite: 38.6916, laenge: -9.2160),
                 StoryMediathekFoto(kennung: "b", datum: nil)]
        let a = StoryFotoAuswahl.abschnitte(f, sortierung: .zuletzt, reise: StoryReiseRahmen(Self.reise), jetzt: Self.zeit("2026-12-19"), kalender: Self.utc)
        #expect(a.count == 1)
        #expect(a[0].titel.isEmpty)
        #expect(a[0].fotos.map(\.id) == ["a", "b"])   // Reihenfolge der Mediathek bleibt
        #expect(a[0].fotos.allSatisfy { $0.ortName == nil })
        #expect(StoryFotoAuswahl.abschnitte([], sortierung: .zuletzt, reise: nil).isEmpty)
    }

    @Test func nachTagenMitReise() {
        let f = [
            StoryMediathekFoto(kennung: "neu", datum: Self.zeit("2026-12-20")),
            StoryMediathekFoto(kennung: "heute", datum: Self.zeit("2026-12-19"), breite: 38.6916, laenge: -9.2160),
            StoryMediathekFoto(kennung: "pena", datum: Self.zeit("2026-12-18", 10), breite: 38.78765, laenge: -9.39055),
            StoryMediathekFoto(kennung: "screenshot", datum: Self.zeit("2026-12-18", 9)),
            StoryMediathekFoto(kennung: "alt", datum: Self.zeit("2026-11-02"))
        ]
        let a = StoryFotoAuswahl.abschnitte(f, sortierung: .tage, reise: StoryReiseRahmen(Self.reise), jetzt: Self.zeit("2026-12-19"), kalender: Self.utc)
        #expect(a.map(\.id) == ["neuer", "2026-12-19", "2026-12-18", "aelter"])
        #expect(a[1].titel == "Heute")
        #expect(a[1].unter == "Tag 3 · Lissabon")
        #expect(a[1].tagNummer == 3)
        #expect(a[2].titel == "Gestern")
        #expect(a[2].unter == "Tag 2 · Sintra")
        #expect(a[2].fotos.map(\.id) == ["pena", "screenshot"])
        #expect(a[3].titel == "Ältere Fotos")
        #expect(a[3].unter == "nicht von dieser Reise")
        // nur Tage: keine Ortsnamen
        #expect(a.flatMap(\.fotos).allSatisfy { $0.ortName == nil })
    }

    @Test func nachTagenUndOrten() {
        let f = [
            StoryMediathekFoto(kennung: "pena", datum: Self.zeit("2026-12-18", 10), breite: 38.78765, laenge: -9.39055),
            StoryMediathekFoto(kennung: "screenshot", datum: Self.zeit("2026-12-18", 9)),
            StoryMediathekFoto(kennung: "weit", datum: Self.zeit("2026-12-18", 8), breite: 38.75, laenge: -9.30)
        ]
        let a = StoryFotoAuswahl.abschnitte(f, sortierung: .tageOrte, reise: StoryReiseRahmen(Self.reise), jetzt: Self.zeit("2026-12-19"), kalender: Self.utc)
        #expect(a.count == 1)
        // nächster Ort (Unterort „Terrasse“ ist 10 m daneben, Palácio liegt näher)
        #expect(a[0].fotos[0].ortName == "Palácio da Pena" || a[0].fotos[0].ortName == "Terrasse")
        #expect(a[0].fotos[1].ortName == nil)   // Bildschirmfoto ohne Ortsdaten
        #expect(a[0].fotos[2].ortName == nil)   // zu weit weg
    }

    @Test func ohneReiseNachKalendertagen() {
        let f = [StoryMediathekFoto(kennung: "a", datum: Self.zeit("2026-12-19")),
                 StoryMediathekFoto(kennung: "b", datum: Self.zeit("2026-12-15")),
                 StoryMediathekFoto(kennung: "c", datum: nil)]
        let a = StoryFotoAuswahl.abschnitte(f, sortierung: .tage, reise: nil, jetzt: Self.zeit("2026-12-19"), kalender: Self.utc)
        #expect(a.map(\.titel) == ["Heute", "Di 15. Dez", "Ohne Datum"])
        #expect(a.allSatisfy { $0.tagNummer == nil })
    }

    @Test func naechsterOrtNurImUmkreis() {
        let o = [StoryReiseRahmen.OrtLage(name: "A", breite: 38.7, laenge: -9.1)]
        #expect(StoryFotoAuswahl.naechsterOrt(breite: 38.7005, laenge: -9.1, orte: o) == "A")
        #expect(StoryFotoAuswahl.naechsterOrt(breite: 38.71, laenge: -9.1, orte: o) == nil)
        #expect(StoryFotoAuswahl.naechsterOrt(breite: nil, laenge: nil, orte: o) == nil)
        #expect(StoryFotoAuswahl.naechsterOrt(breite: 0, laenge: 0, orte: o) == nil)
    }

    @Test func reiseTageNeuesterZuerst() {
        let fotos = [
            Sichtbarkeit.ReiseFoto(ort: "torre", foto: "f1", name: "Torre de Belém", kategorie: "sight", top: false),
            Sichtbarkeit.ReiseFoto(ort: "pena2", foto: "f2", name: "Palácio da Pena", kategorie: "sight", top: true),
            Sichtbarkeit.ReiseFoto(ort: "frei", foto: "f3", name: "Ohne Tag", kategorie: "sight", top: false)
        ]
        let t = StoryFotoAuswahl.reiseTage(Self.reise, fotos: fotos)
        #expect(t.map(\.id) == ["2026-12-18", "2026-12-17", "ohne"])
        #expect(t[0].titel == "Sintra")
        #expect(t[0].datum == "Fr 18. Dez")
        #expect(t[0].tag?.nummer == 2)
        #expect(t[0].fotos.map(\.foto) == ["f2"])   // Unterort zählt zum Tag des Oberorts
        #expect(t[2].titel == "Ohne Tag")
        #expect(StoryFotoAuswahl.kapselDatum("2026-12-18") == "Fr 18.")
    }

    @Test func vorauswahlLaufendeReise() {
        let a = ReiseKopf(id: "a", felder: ["json": #"{"name":"Alt","start":"2026-10-01","end":"2026-10-05"}"#])
        let b = ReiseKopf(id: "b", felder: ["json": #"{"name":"Jetzt","start":"2026-12-17","end":"2026-12-21"}"#])
        let c = ReiseKopf(id: "c", felder: ["json": #"{"name":"Später","start":"2027-03-01","end":"2027-03-05"}"#])
        #expect(StoryFotoAuswahl.vorauswahl([a, b, c], heute: "2026-12-19")?.id == "b")
        #expect(StoryFotoAuswahl.vorauswahl([a, b, c], heute: "2026-12-25")?.id == "b")
        #expect(StoryFotoAuswahl.vorauswahl([a, c], heute: "2026-12-25")?.id == "a")
        #expect(StoryFotoAuswahl.vorauswahl([], heute: "2026-12-25") == nil)
    }
}
