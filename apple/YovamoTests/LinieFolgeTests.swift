import Testing
@testable import Yovamo

/// Hineinziehen in die Tageslinie (Mac-Prüfung 20.12.2026): Ein Stopp des Tages, der nach hinten gezogen wird, landet genau
/// an der Lücke – vorher zählte die Stelle den gezogenen Ort noch mit und er landete einen Platz dahinter.
@Suite("Karte: Ablegen in der Tageslinie")
@MainActor struct LinieFolgeTests {
    let folge = ["a", "b", "c", "d", "e", "f"]

    @Test func nachHintenZiehen() {
        // „b“ (2.) zwischen „d“ und „e“ ablegen: Lücke an Stelle 4 der Linie (a b c d | e f)
        #expect(KarteSeite.neueFolge(alt: folge, stopps: folge, id: "b", an: 4) == ["a", "c", "d", "b", "e", "f"])
    }

    @Test func nachVorneZiehen() {
        #expect(KarteSeite.neueFolge(alt: folge, stopps: folge, id: "e", an: 1) == ["a", "e", "b", "c", "d", "f"])
    }

    @Test func ansEnde() {
        #expect(KarteSeite.neueFolge(alt: folge, stopps: folge, id: "a", an: 6) == ["b", "c", "d", "e", "f", "a"])
    }

    @Test func neuerOrt() {
        #expect(KarteSeite.neueFolge(alt: folge, stopps: folge, id: "x", an: 2) == ["a", "b", "x", "c", "d", "e", "f"])
    }

    @Test func anGleicherStelle() {
        #expect(KarteSeite.neueFolge(alt: folge, stopps: folge, id: "c", an: 2) == folge)
        #expect(KarteSeite.neueFolge(alt: folge, stopps: folge, id: "c", an: 3) == folge)
    }
}
