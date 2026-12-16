import Foundation
import Testing
@testable import YovamoKern

@Suite("Reise-Menü wie tmHTML der Web-App")
struct ReiseMenueTests {
    func reise(_ id: String, _ start: String, _ ende: String, beobachter: Bool = false, json extra: String = "") -> ReiseKopf {
        ReiseKopf(id: id, felder: [
            "json": #"{"name":"\#(id)","start":"\#(start)","end":"\#(ende)"\#(extra)}"#,
            "owner": beobachter ? "u_x" : "u_me", "members": beobachter ? ["u_x", "u_me"] : ["u_me"],
            "viewers": beobachter ? ["u_me"] : []
        ])
    }
    let heute = "2026-12-16"

    @Test func freundeUnterwegsWieTmFriends() {
        let rs = [reise("obs", "2026-12-15", "2026-12-20", beobachter: true), reise("obsAlt", "2024-01-01", "2024-01-02", beobachter: true)]
        let l = ReiseMenue.listen(rs, uid: "u_me", heute: heute)
        let p = FreundPosition(uid: "u_y", breite: 1, laenge: 2, genauigkeit: .stadt, stadt: "Porto", um: 0, ablauf: 0)
        let f = ReiseMenue.freundeUnterwegs([p], l, heute: heute)
        #expect(f.map(\.uid) == ["u_y", "u_x"])
        #expect(f[1].reise?.id == "obs" && f[1].position == nil)
        let mitBeidem = ReiseMenue.freundeUnterwegs([FreundPosition(uid: "u_x", breite: 1, laenge: 2, genauigkeit: .genau, stadt: "", um: 0, ablauf: 0)], l, heute: heute)
        #expect(mitBeidem.count == 1 && mitBeidem[0].reise?.id == "obs" && mitBeidem[0].position != nil)
    }

    @Test func listenUndAlleWieTmAllIds() {
        let rs = [reise("alt", "2025-05-01", "2025-05-08"), reise("jetzt", "2026-12-14", "2026-12-19"),
                  reise("bald", "2027-01-10", "2027-01-12"), reise("obs", "2026-12-15", "2026-12-20", beobachter: true),
                  reise("obsAlt", "2024-01-01", "2024-01-02", beobachter: true), reise("alt2", "2026-03-01", "2026-03-04")]
        let l = ReiseMenue.listen(rs, uid: "u_me", heute: heute)
        #expect(l.jetzt.map(\.id) == ["jetzt", "bald"])
        #expect(l.vorbei.map(\.id) == ["alt2", "alt"])
        #expect(l.beobachtet.map(\.id) == ["obs", "obsAlt"])
        #expect(ReiseMenue.alle(l, heute: heute).map(\.id) == ["jetzt", "bald", "obs", "alt2", "alt", "obsAlt"])
        #expect(ReiseMenue.naechste(l, heute: heute)?.id == "jetzt")
        #expect(ReiseMenue.weitere(l, heute: heute, ohne: ["jetzt"]).map(\.id) == ["bald", "obs"])
        let g = ReiseMenue.gruppen(l)
        #expect(g.map(\.titel) == ["Aktuell und geplant", "Beobachtet", "2026", "2025"])
        #expect(g[2].anzahl == 1)
    }

    @Test func naechsteGeplanteUndText() {
        let r = reise("bald", "2026-12-21", "2026-12-26", json: #","order":{"2026-12-21":["p1"],"2026-12-22":["h1"]},"places":{"p1":{"n":"A"},"h1":{"n":"H","k":"hotel"}}"#)
        let l = ReiseMenue.listen([r], uid: "u_me", heute: heute)
        #expect(ReiseMenue.naechste(l, heute: heute)?.id == "bald")
        #expect(r.geplanteTage == 1)
        #expect(ReiseMenue.naechsteText(r, heute: heute) == "In 5 Tagen · 1 von 6 Tagen geplant")
        #expect(ReiseMenue.naechsteText(r, heute: "2026-12-20").hasPrefix("Morgen"))
        #expect(ReiseMenue.naechsteText(r, heute: "2026-12-23") == "Läuft · Tag 3 von 6")
    }

    @Test func kuerzelSucheFarbeTitelbild() {
        #expect(ReiseMenue.kuerzel("New York") == "NY")
        #expect(ReiseMenue.kuerzel("Lissabon") == "L")
        #expect(ReiseMenue.kuerzel("Rom-Florenz") == "RF")
        #expect(ReiseMenue.passt(reise("Paris", "2025-04-01", "2025-04-03"), "2025"))
        #expect(!ReiseMenue.passt(reise("Paris", "2025-04-01", "2025-04-03"), "rom"))
        #expect(ReiseMenue.farbe(id: "x", eigene: "#112233") == 0x112233)
        #expect(ReiseMenue.farben.contains(ReiseMenue.farbe(id: "t_lis", eigene: nil)))
        #expect(ReiseMenue.farbe(id: "x", eigene: "#FF375F") == 0xD69189) // alte Farbe → Pastell (cvPastel)
        let mitFoto = reise("f", "2026-01-01", "2026-01-02", json: #","photos":{"p1":["a","b"]},"cover":{"ph":"a"}"#)
        #expect(mitFoto.titelbild == "a")
        let ohneWahl = reise("g", "2026-01-01", "2026-01-02", json: #","photos":{"p1":["a","b"]}"#)
        #expect(ohneWahl.titelbild == "b")
        let text = reise("h", "2026-01-01", "2026-01-02", json: ##","photos":{"p1":["a"]},"cover":{"txt":"Hi","col":"#D69189"}"##)
        #expect(text.titelbild == nil)
        #expect(text.titelFarbe == "#D69189")
        #expect(ReiseMenue.weltText(reisen: 3, ziele: 1, freunde: 0) == "3 Reisen · 1 Ziel")
    }
}
