import Testing
import Foundation
@testable import YovamoKern

/// Sammelkreise, Reise-Fotokreise, Kartenflug und Intro wie Web (17c-gruppen.js clPlan, 13-kartenpunkte.js farDraw, 26-effekte.js)
@Suite("Karte bündeln wie Web")
struct KartenBuendelTests {
    typealias E = KartenBuendel.Eintrag

    @Test func stufenWieWeb() {
        #expect(KartenBuendel.stufe(meterProPunkt: 2) == .nah)
        #expect(KartenBuendel.stufe(meterProPunkt: 3.6) == .stadtteile)
        #expect(KartenBuendel.stufe(meterProPunkt: 14.4) == .stadtteile)
        #expect(KartenBuendel.stufe(meterProPunkt: 14.5) == .stadt)
        // Zoom 14 am Äquator ≈ 4,78 m/px (Web mppAt)
        #expect(abs(KartenBuendel.meterProPunkt(zoom: 14, breite: 0) - 4.777) < 0.01)
        #expect(abs(KartenBuendel.zoom(meterProPunkt: KartenBuendel.meterProPunkt(zoom: 12.3, breite: 38.7), breite: 38.7) - 12.3) < 1e-9)
    }

    @Test func radiusWieClRad() {
        #expect(KartenBuendel.radius(anzahl: 2, foto: false) == 16)
        #expect(KartenBuendel.radius(anzahl: 2, foto: true) == 18)
        #expect(KartenBuendel.radius(anzahl: 1000, foto: false) == 30)
    }

    @Test func nahWirdNichtsGebuendelt() {
        let e = [E(id: "a", x: 0, y: 0, r: 15.5, farbe: 1, grau: false), E(id: "b", x: 1, y: 1, r: 15.5, farbe: 1, grau: false)]
        #expect(KartenBuendel.planen(e, stufe: .nah) == .init())
    }

    @Test func beruehrendeWerdenEinKreisBisSichNichtsBeruehrt() {
        // drei Punkte nebeneinander, einer weit weg
        let e = [E(id: "a", x: 100, y: 100, r: 15.5, farbe: 0xAA, grau: false),
                 E(id: "b", x: 120, y: 100, r: 15.5, farbe: 0xAA, grau: false),
                 E(id: "c", x: 130, y: 100, r: 7, farbe: 0x99, grau: true, foto: true),
                 E(id: "d", x: 400, y: 400, r: 15.5, farbe: 0xBB, grau: false)]
        let r = KartenBuendel.planen(e, stufe: .stadt)
        #expect(r.kreise.count == 1)
        let k = r.kreise[0]
        #expect(Set(k.ids) == ["a", "b", "c"])
        #expect(r.aus == ["a", "b", "c"])
        // Ring: Tag zuerst, grau zuletzt; Foto in der Mitte
        #expect(k.teile == [.init(farbe: 0xAA, grau: false, anzahl: 2), .init(farbe: 0x99, grau: true, anzahl: 1)])
        #expect(k.fotoId == "c")
        #expect(k.r == 18)
        #expect(abs(k.x - 350.0 / 3) < 0.001)
        // nichts berührt sich mehr
        for p in e where !r.aus.contains(p.id) { #expect(hypot(p.x - k.x, p.y - k.y) > p.r + k.r) }
    }

    @Test func festeBleibenEinzelnUndKreiseWeichenAus() {
        let e = [E(id: "tag", x: 100, y: 100, r: 15.5, farbe: 0xAA, grau: false, fest: true),
                 E(id: "g1", x: 105, y: 100, r: 7, farbe: 0x99, grau: true),
                 E(id: "g2", x: 110, y: 100, r: 7, farbe: 0x99, grau: true)]
        let r = KartenBuendel.planen(e, stufe: .stadtteile)
        #expect(!r.aus.contains("tag"))
        let k = try! #require(r.kreise.first)
        #expect(Set(k.ids) == ["g1", "g2"])
        #expect(hypot(k.x - 100, k.y - 100) >= k.r + 15.5 + 3 - 0.001)
    }

    @Test func stadtStufeBlendetEinzelneAlternativenAus() {
        let e = [E(id: "alt", x: 0, y: 0, r: 14, farbe: 0x99, grau: true, alternative: true)]
        #expect(KartenBuendel.planen(e, stufe: .stadt).aus == ["alt"])
        #expect(KartenBuendel.planen(e, stufe: .stadtteile).aus.isEmpty)
    }

    @Test func kreisAntippenZoomtOderListe() {
        #expect(KartenBuendel.hineinzoomen([(38.70, -9.14), (38.71, -9.13)]))
        #expect(!KartenBuendel.hineinzoomen([(38.70, -9.14), (38.70001, -9.14001)]))
    }

    @Test func reiseKreiseVerschmelzenUndWeichenAus() {
        typealias Z = KartenBuendel.Ziel
        let ziele = [Z(reise: "r1", name: "Lissabon", breite: 38.7, laenge: -9.1, x: 100, y: 100, gewaehlt: true, alle: 2),
                     Z(reise: "r1", name: "Sintra", breite: 38.8, laenge: -9.4, x: 110, y: 100, gewaehlt: true, alle: 2),
                     Z(reise: "r2", name: "Rom", breite: 41.9, laenge: 12.5, x: 102, y: 102, gewaehlt: false, alle: 1)]
        let k = KartenBuendel.reiseKreise(ziele) { x, y in (y, x) }
        #expect(k.count == 2)
        #expect(k.last?.reise == "r1")     // gewählte oben
        #expect(k.last?.abzeichen == 2)
        #expect(k.last?.name(reiseName: "Portugal") == "Portugal")
        let andere = k[0]
        #expect(hypot(andere.x - 100, andere.y - 100) >= 22 + 15 + 8 - 0.001)
        #expect(KartenBuendel.tipp(k[0]) == .andereReise("r2"))
        if case .zielePunkte(let p) = KartenBuendel.tipp(k[1]) { #expect(p.count == 2) } else { Issue.record("zielePunkte erwartet") }
    }

    @Test func einzelnesZielTraegtSeinenNamen() {
        let z = KartenBuendel.Ziel(reise: "r", name: "Porto", breite: 41, laenge: -8, x: 0, y: 0, gewaehlt: true, alle: 2)
        let k = KartenBuendel.reiseKreise([z]) { _, _ in nil }
        #expect(k[0].name(reiseName: "Portugal") == "Porto")
        #expect(KartenBuendel.tipp(k[0]) == .ziel(breite: 41, laenge: -8))
        let nur = KartenBuendel.Ziel(reise: "r", name: "Porto", breite: 41, laenge: -8, x: 0, y: 0, gewaehlt: true, alle: 1)
        #expect(KartenBuendel.tipp(KartenBuendel.reiseKreise([nur]) { _, _ in nil }[0]) == .ganzeReise)
    }

    @Test func kartenflugNachEntfernung() {
        #expect(KartenBuendel.flug(km: 0.5) == .kurz)
        #expect(KartenBuendel.flug(km: 30) == .gleiten)
        #expect(KartenBuendel.flug(km: 300) == .bogen)
        #expect(KartenBuendel.flug(km: 3000) == .globus)
        #expect(KartenBuendel.Flug.gleiten.dauer == 0.8)
        #expect(KartenBuendel.Flug.bogen.dauer == 1.5)
        #expect(KartenBuendel.Flug.globus.dauer == 2.5)
        // München → Lissabon ≈ 1.900 km: Bogen
        #expect(KartenBuendel.flug(von: (48.14, 11.58), nach: (38.72, -9.14)) == .bogen)
    }

    @Test func punktePloppenWennDieLinieSieErreicht() {
        let weg: [(x: Double, y: Double)] = [(0, 0), (100, 0), (200, 0)]
        let r = KartenBuendel.ploppZeiten(punkte: [(200, 0), (0, 0), (500, 500)], wege: [weg])
        #expect(r.dauer == 650)
        #expect(r.zeiten[1] < r.zeiten[0])
        #expect(abs(r.zeiten[0] - 650) < 1)
        #expect(r.ende >= r.zeiten.max()! + 380)
        #expect(KartenBuendel.feder(1) == 1 && KartenBuendel.feder(0) == 0)
        #expect(abs(KartenBuendel.sanft(KartenBuendel.sanftUmkehr(0.3)) - 0.3) < 1e-4)
    }

    @Test func stufeWechseltErstMitAbstand() {
        // knapp über der Grenze 3,6 bleibt nah, deutlich darüber wechselt
        #expect(KartenBuendel.stufe(meterProPunkt: 3.8, vorher: .nah) == .nah)
        #expect(KartenBuendel.stufe(meterProPunkt: 4.2, vorher: .nah) == .stadtteile)
        #expect(KartenBuendel.stufe(meterProPunkt: 3.4, vorher: .stadtteile) == .stadtteile)
        #expect(KartenBuendel.stufe(meterProPunkt: 3.1, vorher: .stadtteile) == .nah)
        #expect(KartenBuendel.stufe(meterProPunkt: 15, vorher: nil) == .stadt)
        #expect(KartenBuendel.weit(zoom: 9.05, vorher: true) && !KartenBuendel.weit(zoom: 8.95, vorher: false))
        #expect(!KartenBuendel.weit(zoom: 9.2, vorher: true) && KartenBuendel.weit(zoom: 8.8, vorher: false))
    }

    @Test func uebergangFaehrtZusammenUndAuseinander() {
        let a = KartenBuendel.Merkmal(schluessel: "a", ids: ["a"], breite: 0, laenge: 0)
        let b = KartenBuendel.Merkmal(schluessel: "b", ids: ["b"], breite: 0, laenge: 2)
        let c = KartenBuendel.Merkmal(schluessel: "c", ids: ["c"], breite: 5, laenge: 5)
        let k = KartenBuendel.Merkmal(schluessel: "k:a,b", ids: ["a", "b"], breite: 0, laenge: 1)
        // Zusammenfahren: a und b fahren in den Kreis und blenden aus, der Kreis blendet an Ort und Stelle ein, c bleibt
        let z = KartenBuendel.uebergang(alt: [a, b, c], neu: [k, c])
        let kz = z.first { $0.schluessel == "k:a,b" }!
        #expect(kz.neu && kz.deckVon == 0 && kz.von == (0, 1))
        let az = z.first { $0.schluessel == "a" }!
        #expect(!az.neu && az.nach == (0, 1) && az.deckNach == 0)
        let cz = z.first { $0.schluessel == "c" }!
        #expect(cz.deckVon == 1 && cz.deckNach == 1)
        // Auseinanderfahren: a und b kommen aus dem Kreis, der Kreis blendet aus
        let t = KartenBuendel.uebergang(alt: [k, c], neu: [a, b, c])
        let at = t.first { $0.schluessel == "a" }!
        #expect(at.von == (0, 1) && at.nach == (0, 0) && at.deckVon == 0)
        let kt = t.first { $0.schluessel == "k:a,b" }!
        #expect(!kt.neu && kt.nach == (0, 1) && kt.deckNach == 0)
        // Kreis teilt sich nur halb: a einzeln, b bleibt mit d zusammen → neuer Kreis kommt aus dem alten
        let d = KartenBuendel.Merkmal(schluessel: "d", ids: ["d"], breite: 0, laenge: 3)
        let k3 = KartenBuendel.Merkmal(schluessel: "k:a,b,d", ids: ["a", "b", "d"], breite: 0, laenge: 1.5)
        let kbd = KartenBuendel.Merkmal(schluessel: "k:b,d", ids: ["b", "d"], breite: 0, laenge: 2.5)
        let h = KartenBuendel.uebergang(alt: [k3], neu: [a, kbd])
        #expect(h.first { $0.schluessel == "k:b,d" }!.von == (0, 1.5))
    }
}
