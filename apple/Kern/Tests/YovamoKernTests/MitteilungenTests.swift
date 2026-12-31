import Foundation
import Testing
@testable import YovamoKern

@Suite("Mitteilungen wie ntAdd/ntSyncTrips/frNotify der Web-App")
struct MitteilungenTests {
    @Test func listeOhneDoppelteNeuesteZuerst() {
        var l = MitteilungenListe()
        let a1 = l.hinzu(Mitteilung(id: "a", art: .comment, von: "u", rest: " x", at: 1))
        #expect(a1)
        let b1 = l.hinzu(Mitteilung(id: "b", art: .like, von: "u", rest: " y", at: 5))
        #expect(b1)
        let a2 = l.hinzu(Mitteilung(id: "a", art: .comment, von: "u", rest: " x", at: 9))
        #expect(!a2)
        #expect(l.items.map(\.id) == ["b", "a"])
        #expect(l.ungelesen == 2)
        l.gelesen("a", true)
        #expect(l.ungelesen == 1)
        l.alleGelesen(); #expect(l.ungelesen == 0)
        for i in 0..<120 { l.hinzu(Mitteilung(id: "n\(i)", art: .tag, von: "", rest: "", at: Double(100 + i))) }
        #expect(l.items.count == 100 && l.items.first?.id == "n119")
        l.entfernen("n119"); #expect(l.items.first?.id == "n118")
    }

    /// Beim nächsten Start melden die Beobachter dasselbe noch einmal: Gelöschtes bleibt weg, auch nach Speichern und Laden.
    @Test func geloeschteKommenNichtWieder() throws {
        let a = Mitteilung(id: "a", art: .comment, von: "u", rest: "", at: 1), b = Mitteilung(id: "b", art: .like, von: "u", rest: "", at: 2)
        var l = MitteilungenListe(items: [b, a])
        l.entfernen("a")
        l = try JSONDecoder().decode(MitteilungenListe.self, from: JSONEncoder().encode(l))
        #expect(l.hinzu(a) == false)
        l.zurueckholen(a); #expect(l.items.map(\.id) == ["b", "a"])
        l.alleEntfernen()
        #expect(l.hinzu(a) == false && l.hinzu(b) == false && l.items.isEmpty)
        // Stand einer älteren Fassung ohne den Merker bleibt lesbar
        let alt = try JSONDecoder().decode(MitteilungenListe.self, from: Data(#"{"items":[]}"#.utf8))
        #expect(alt.items.isEmpty)
        // älter als die 100 behaltenen: nicht wieder als neu
        var voll = MitteilungenListe()
        for i in 0..<100 { voll.hinzu(Mitteilung(id: "n\(i)", art: .tag, von: "", rest: "", at: Double(100 + i))) }
        #expect(voll.hinzu(a) == false)
    }

    @Test func textMitName() {
        let m = Mitteilung(id: "a", art: .friend, von: "u", ersatz: "a@b.de", rest: " möchte mit dir befreundet sein", at: 1)
        #expect(m.text(name: "anna") == "@anna möchte mit dir befreundet sein")
        #expect(m.text(name: nil) == "a@b.de möchte mit dir befreundet sein")
        #expect(Mitteilung(id: "b", art: .tag, von: "", rest: " hat", at: 1).text(name: nil) == "Jemand hat")
    }

    @Test func kommentareInGemeinsamerReise() {
        let ortName: (String) -> String? = { $0 == "o1" ? "Museum" : nil }
        let fotoOrt: (String) -> String = { $0 == "f1" ? "o1" : "" }
        func m(_ v: [String: JSONWert]) -> Mitteilung? {
            MitteilungText.kommentar(docId: "d", felder: v, ich: "ich", reise: "t", reiseName: "Rom", fotoOrt: fotoOrt, ortName: ortName)
        }
        #expect(m(["by": .text("ich"), "pid": .text("o1")]) == nil)
        let c = m(["by": .text("du"), "pid": .text("o1"), "text": .text("  sehr\n schön "), "at": .zahl(5)])
        #expect(c?.rest == " hat „Museum“ in „Rom“ kommentiert" && c?.sub == "sehr schön" && c?.art == .comment)
        let men = m(["by": .text("du"), "pid": .text("o1"), "mentions": .liste([.text("ich")])])
        #expect(men?.art == .mention && men?.rest == " hat dich bei „Museum“ in „Rom“ erwähnt")
        let lk = m(["by": .text("du"), "pid": .text("lk:f1"), "at": .zahl(7)])
        #expect(lk?.id == "lk:d:7" && lk?.rest == " gefällt ein Foto von „Museum“ in „Rom“" && lk?.ort == "o1")
        let ph = m(["by": .text("du"), "pid": .text("ph:f1"), "replyToUid": .text("ich")])
        #expect(ph?.art == .reply && ph?.rest == " hat auf deinen Kommentar zu einem Foto geantwortet von „Museum“ in „Rom“")
        #expect(m(["by": .text("du"), "pid": .text("lc:k"), "cby": .text("er")]) == nil)
        #expect(m(["by": .text("du"), "pid": .text("lc:k"), "cby": .text("ich"), "on": .text("ph:f1")])?.foto == "f1")
    }

    @Test func freundschaftNurEinmal() {
        var g: Set<String> = []
        let rein = [Folgen(von: "a", an: "ich", stand: "req", um: 10)]
        let raus = [Folgen(von: "ich", an: "b", stand: "req", um: 11)]
        let r1 = MitteilungText.freunde(rein: rein, raus: raus, gesehen: &g, erstesMal: true, jetzt: 100)
        #expect(r1.map(\.von) == ["a"])
        #expect(MitteilungText.freunde(rein: rein, raus: raus, gesehen: &g, erstesMal: false, jetzt: 100).isEmpty)
        let ok = [Folgen(von: "ich", an: "b", stand: "ok", um: 11)]
        let r3 = MitteilungText.freunde(rein: rein, raus: ok, gesehen: &g, erstesMal: false, jetzt: 200)
        #expect(r3.count == 1 && r3[0].rest.contains("angenommen"))
        #expect(MitteilungText.freunde(rein: rein, raus: ok, gesehen: &g, erstesMal: false, jetzt: 300).isEmpty)
    }

    @Test func weitereArten() {
        #expect(MitteilungText.einladung(reise: "t", name: "Rom", von: "u", ersatz: "", ziel: false, nachtraeglich: false, beobachter: true, at: 1).rest
                == " lädt dich zur Reise „Rom“ ein (als Beobachter)")
        #expect(MitteilungText.markierung(id: "x", felder: ["by": .text("u"), "k": .text("s"), "at": .zahl(3)]).rest == " hat dich in einer Story markiert")
        let h = MitteilungText.storyHerz(sid: "s1", von: "u1", felder: ["name": .text("Anna"), "at": .zahl(5), "lk": .wahr(true)])
        #expect(h.id == "stlk:s1:u1" && h.art == .like && h.rest == " gefällt deine Story" && h.schluessel == "s1" && h.at == 5)
        #expect(MitteilungText.tipp(id: "t", felder: ["from": .text("u"), "kind": .text("t"), "note": .text("Geh hin")], ziel: "Rom").rest
                == " hat dir einen Tipp für Rom geschickt")
        #expect(MitteilungText.vor(1000, jetzt: 1000 + 5 * 60000) == "vor 5 Min.")
        #expect(MitteilungText.vor(0, jetzt: 3 * 3600000) == "vor 3 Std.")
    }
}

@Suite("Mitteilungen: Reiter nach Art wie NTKINDS")
struct MitteilungReiterTests {
    @Test func reiterErstAbZweiArten() {
        let eine = [Mitteilung(id: "a", art: .comment, von: "u", rest: "", at: 1)]
        #expect(MitteilungReiter.reiter(eine).isEmpty)
        #expect(MitteilungReiter.filtern(eine, art: .like).count == 1)
    }

    @Test func reiterMitZahlUndFilter() {
        var gelesen = Mitteilung(id: "b", art: .like, von: "u", rest: "", at: 2)
        gelesen.gelesen = true
        let items = [Mitteilung(id: "a", art: .comment, von: "u", rest: "", at: 1), gelesen,
                     Mitteilung(id: "c", art: .tag, von: "u", rest: "", at: 3)]
        let r = MitteilungReiter.reiter(items)
        #expect(r.map(\.titel) == ["Alle", "Kommentare", "Gefällt mir"])
        #expect(r.map(\.ungelesen) == [2, 1, 0])
        #expect(MitteilungReiter.filtern(items, art: .like).map(\.id) == ["b"])
        #expect(MitteilungReiter.filtern(items, art: .tag).count == 3)
        #expect(MitteilungReiter.filtern(items, art: nil).count == 3)
    }
}

@Suite("Mitteilungen: Abschnitte Heute/Gestern/Diese Woche/Früher wie renderNt")
struct MitteilungAbschnitteTests {
    @Test func abschnitteNachTagen() {
        var k = Calendar(identifier: .gregorian)
        k.timeZone = TimeZone(identifier: "Europe/Berlin")!
        let jetzt = k.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 10))!.timeIntervalSince1970 * 1000
        let std = 3_600_000.0
        let l = [
            Mitteilung(id: "a", art: .like, von: "u", rest: " x", at: jetzt - 1 * std),      // Heute
            Mitteilung(id: "b", art: .like, von: "u", rest: " x", at: jetzt - 9 * std),      // Heute 01:00
            Mitteilung(id: "c", art: .like, von: "u", rest: " x", at: jetzt - 20 * std),     // Gestern 14:00
            Mitteilung(id: "d", art: .like, von: "u", rest: " x", at: jetzt - 4 * 24 * std), // Diese Woche
            Mitteilung(id: "e", art: .like, von: "u", rest: " x", at: jetzt - 9 * 24 * std), // Früher
        ]
        let a = MitteilungAbschnitte.teilen(l, jetzt: jetzt, kalender: k)
        #expect(a.map(\.titel) == ["Heute", "Gestern", "Diese Woche", "Früher"])
        #expect(a[0].items.map(\.id) == ["a", "b"])
        #expect(a[3].items.map(\.id) == ["e"])
        #expect(MitteilungAbschnitte.teilen([], jetzt: jetzt, kalender: k).isEmpty)
    }
}
