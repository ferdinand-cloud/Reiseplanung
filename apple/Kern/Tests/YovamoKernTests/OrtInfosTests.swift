import Testing
@testable import YovamoKern

@Suite("Ort-Infos: Overture und Öffnungszeiten")
struct OrtInfosTests {
    let lage = Lage(breite: 52.5200, laenge: 13.4050)

    @Test func kachelnRundUmDenOrt() {
        let k = OrtInfos.kacheln(lage)
        #expect(k.contains("1340_5252"))
        #expect(k.count >= 1 && k.count <= 5)
        #expect(Set(k).count == k.count)
    }

    @Test func kontaktNachNameUndNaehe() {
        let p: [[JSONWert]] = [
            [.text("Café Einstein"), .zahl(52.5201), .zahl(13.4051), .text("cafe"), .text("https://www.einstein.de/"), .text("+49 30 123")],
            [.text("Einstein Kaffee"), .zahl(52.5300), .zahl(13.4050), .text("cafe"), .text("https://weit.de"), .text("")],
            [.text("Bäckerei Mustermann"), .zahl(52.52005), .zahl(13.40505), .text("shop"), .text(""), .text("+49 30 999")]
        ]
        let k = OrtInfos.kontakt(name: "Cafe Einstein", lage: lage, eintraege: p)
        #expect(k?.webseite == "https://www.einstein.de/")
        #expect(k?.telefon == "+49 30 123")
        #expect(OrtInfos.host(k?.webseite ?? "") == "einstein.de")
        #expect(OrtInfos.telLink("+49 30 123") == "tel:+4930123")
        // gleicher Name, aber zu weit weg
        #expect(OrtInfos.kontakt(name: "Einstein Kaffee", lage: lage, eintraege: [p[1]]) == nil)
        // Bäckerei: Name enthalten
        #expect(OrtInfos.kontakt(name: "Mustermann", lage: lage, eintraege: p)?.telefon == "+49 30 999")
        #expect(OrtInfos.kontakt(name: "Mustermann", lage: lage, eintraege: p)?.webseite == nil)
    }

    @Test func oeffnungszeitenAusOverpass() throws {
        let a = try JSONWert(jsonText: """
        {"elements":[{"type":"node","lat":52.5201,"lon":13.4051,"tags":{"name":"Café Einstein","opening_hours":"Mo-Fr 08:00-18:00; Sa 10:00-14:00"}},
                     {"type":"way","center":{"lat":52.5203,"lon":13.4052},"tags":{"name":"Andere Bar","opening_hours":"24/7"}}]}
        """)
        #expect(OrtInfos.oeffnungszeiten(name: "Cafe Einstein", lage: lage, antwort: a) == "Mo-Fr 08:00-18:00; Sa 10:00-14:00")
        #expect(OrtInfos.oeffnungszeiten(name: "Museum", lage: lage, antwort: a) == nil)
    }

    @Test func regelnLesen() {
        let t = "Mo-Fr 08:00-18:00; Sa 10:00-14:00"
        // 2027-05-03 ist ein Montag, 2027-05-08 Samstag, 2027-05-09 Sonntag
        #expect(OrtInfos.pruefen(t, tag: "2027-05-03") == .offen(zeiten: "08:00–18:00"))
        #expect(OrtInfos.pruefen(t, tag: "2027-05-09") == .geschlossen)
        #expect(OrtInfos.pruefen(t, tag: "2027-05-08", uhrzeit: "15:00") == .zuUm(zeiten: "10:00–14:00"))
        #expect(OrtInfos.pruefen("24/7", tag: "2027-05-09") == .offen(zeiten: "00:00–24:00"))
        #expect(OrtInfos.pruefen("Tu-Su 18:00-02:00", tag: "2027-05-04", uhrzeit: "23:30") == .offen(zeiten: "18:00–02:00"))
        #expect(OrtInfos.pruefen("Mo 10:00-12:00, 14:00-18:00", tag: "2027-05-03", uhrzeit: "13:00") == .zuUm(zeiten: "10:00–12:00, 14:00–18:00"))
        #expect(OrtInfos.pruefen("Mo-Sa 10:00-20:00, Su off", tag: "2027-05-09") == .geschlossen)
        #expect(OrtInfos.woche("sunrise-sunset") == nil)
        #expect(OrtInfos.wochentag("2027-05-09") == "So" && OrtInfos.wochentag("2027-05-03") == "Mo")
        #expect(OrtInfos.wochenText("Tu-Su 18:00-02:00; Mo off") == ["Di-So 18:00-02:00", "Mo geschlossen"])
    }
}

@Suite("Öffnungszeiten-Warnung")
struct OeffnungWarnungTests {
    @Test func warnungImTagesplan() {
        // 2026-12-14 ist ein Montag
        let w = OrtInfos.warnung(name: "Museum", tag: "2026-12-14", uhrzeit: nil, oeffnung: "Tu-Su 10:00-18:00")
        #expect(w?.kurz == "Laut OpenStreetMap am Mo geschlossen")
        #expect(w?.satz == "Museum hat am Mo laut OpenStreetMap geschlossen.")
        let z = OrtInfos.warnung(name: "Museum", tag: "2026-12-15", uhrzeit: "19:00", oeffnung: "Tu-Su 10:00-18:00")
        #expect(z?.kurz == "Um 19:00 geschlossen · geöffnet 10:00–18:00")
        #expect(OrtInfos.warnung(name: "Museum", tag: "2026-12-15", uhrzeit: "11:00", oeffnung: "Tu-Su 10:00-18:00") == nil)
        #expect(OrtInfos.warnung(name: "Museum", tag: "2026-12-15", uhrzeit: nil, oeffnung: "nach Absprache") == nil)
        let q = OrtInfos.overpassAbfrage([Lage(breite: 1, laenge: 2), Lage(breite: 3, laenge: 4)])
        #expect(q.components(separatedBy: "nwr(").count == 3)
    }
}
