import Foundation
import Testing
@testable import YovamoKern

@Suite("Chat: Daten und Logik wie die Web-App")
struct ChatTests {
    let ich = "aaa"
    let du = "bbb"
    func name(_ u: String) -> String { ["aaa": "Ferdinand", "bbb": "Hannah", "ccc": "Max"][u] ?? "Freund" }

    var berlin: Calendar {
        var k = Calendar(identifier: .gregorian)
        k.locale = Locale(identifier: "de_DE")
        k.timeZone = TimeZone(identifier: "Europe/Berlin")!
        return k
    }

    func d(_ x: [String: Any]) -> [String: Any] { x }
    func chat(_ id: String, _ felder: [String: Any]) -> Chat { Chat(id: id, felder: felder, ich: ich) }
    func msg(_ id: String, _ felder: [String: Any]) -> ChatNachricht { ChatNachricht(id: id, felder: felder) }

    @Test func kennungen() {
        #expect(ChatKennung.zweier("zz", "aa") == "aa_zz")
        #expect(ChatKennung.istGruppe("gabc123"))
        #expect(!ChatKennung.istGruppe("aaa_bbb"))
        #expect(!ChatKennung.istGruppe("g"))
        #expect(ChatKennung.reisechat("Ab-C_9") == "gtabc9")
    }

    @Test func chatDokumentLesen() {
        let c = chat("aaa_bbb", [
            "members": ["aaa", "bbb"], "names": ["bbb": "Hannah"], "at": NSNumber(value: 1_765_000_000_000 as Int64),
            "last": d(["t": "Hallo", "from": "bbb", "at": 1_765_000_000_000 as Int64]),
            "dl": ["bbb": 5], "read": ["aaa": 7], "mute": ["aaa": true], "hide": ["aaa": ["m1": true]],
            "pin": ["id": "m9", "t": "Treffpunkt", "from": "bbb"]
        ])
        #expect(!c.gruppe)
        #expect(c.partner(ich: ich) == du)
        #expect(c.letzte?.text == "Hallo")
        #expect(c.zugestellt[du] == 5)
        #expect(c.altGelesen == 7)
        #expect(c.altEinstellung.stumm == true)
        #expect(c.altEinstellung.verborgen == ["m1"])
        #expect(c.fixiert?.id == "m9")
    }

    @Test func ungelesen() {
        let c = chat("aaa_bbb", ["members": ["aaa", "bbb"], "last": d(["t": "x", "from": "bbb", "at": 100])])
        #expect(ChatLogik.ungelesen(c, ich: ich, chread: 50))
        #expect(!ChatLogik.ungelesen(c, ich: ich, chread: 100))
        let eigen = chat("aaa_bbb", ["members": ["aaa", "bbb"], "last": d(["t": "x", "from": "aaa", "at": 100])])
        #expect(!ChatLogik.ungelesen(eigen, ich: ich, chread: 0))
        let alt = chat("aaa_bbb", ["members": ["aaa", "bbb"], "read": ["aaa": 200], "last": d(["t": "x", "from": "bbb", "at": 100])])
        #expect(!ChatLogik.ungelesen(alt, ich: ich, chread: 0))
    }

    @Test func listeFixiertArchivGeloescht() {
        let a = chat("aaa_bbb", ["at": 300, "last": d(["at": 300, "from": "bbb", "t": "a"])])
        let b = chat("aaa_ccc", ["at": 200, "last": d(["at": 200, "from": "ccc", "t": "b"])])
        let g = chat("gxyz", ["at": 100, "grp": true, "last": d(["at": 100, "from": "ccc", "t": "g"])])
        let d = chat("aaa_ddd", ["at": 50, "last": d(["at": 50, "from": "ddd", "t": "d"])])
        var e: [String: ChatEinstellung] = [:]
        e["aaa_ccc"] = ChatEinstellung(felder: ["pin": 10])
        e["gxyz"] = ChatEinstellung(felder: ["arc": true])
        e["aaa_ddd"] = ChatEinstellung(felder: ["del": 60])
        let l = ChatLogik.liste([d, g, b, a]) { e[$0.id] ?? ChatEinstellung() }
        #expect(l.fixiert.map(\.id) == ["aaa_ccc"])
        #expect(l.archiviert.map(\.id) == ["gxyz"])
        #expect(l.haupt.map(\.id) == ["aaa_bbb"])
    }

    /// Chat-Anfragen (`rq`, Web 09e anRq/chRqList): an mich → „Anfragen“, nicht in Liste/Kreisen; eigene Anfrage bleibt in der Liste
    @Test func anfragenGetrennt() {
        let an = chat("aaa_eee", ["at": 300, "rq": ["by": "eee", "p": "p1", "z": "Lissabon", "via": "bbb", "vian": "Max"] as [String: Any]])
        let von = chat("aaa_fff", ["at": 200, "rq": ["by": ich, "p": "p2", "z": "Rom"] as [String: Any]])
        let n = chat("aaa_bbb", ["at": 100])
        let l = ChatLogik.liste([an, von, n]) { $0.id == "aaa_eee" ? ChatEinstellung(felder: ["pin": 5]) : ChatEinstellung() }
        #expect(l.anfragen.map(\.id) == ["aaa_eee"])
        #expect(l.fixiert.isEmpty)
        #expect(l.haupt.map(\.id) == ["aaa_fff", "aaa_bbb"])
        #expect(an.anfrage?.ziel == "Lissabon" && an.anfrage?.ueberName == "Max" && an.anfrageAnMich)
        #expect(von.anfrage != nil && !von.anfrageAnMich)
        #expect(n.anfrage == nil)
    }

    @Test func titelUndVorschau() {
        let g = chat("gabc", ["grp": true, "members": ["aaa", "bbb", "ccc"], "last": d(["t": "Hi", "from": "bbb", "at": 10])])
        #expect(ChatLogik.titel(g, ich: ich, reiseName: nil, name: name) == "Hannah, Max")
        let v = ChatLogik.vorschau(g, ich: ich, geleert: 0, name: name)
        #expect(v.wer == "Hannah: ")
        #expect(v.text == "Hi")
        #expect(ChatLogik.vorschau(g, ich: ich, geleert: 10, name: name).text == "")
        let r = chat("gtxyz", ["grp": true, "trip": "xyz", "members": ["aaa", "bbb", "ccc"], "last": d(["place": "Café", "ph": true, "from": "aaa", "at": 5])])
        #expect(ChatLogik.titel(r, ich: ich, reiseName: "New York", name: name) == "New York")
        let rv = ChatLogik.vorschau(r, ich: ich, geleert: 0, name: name)
        #expect(rv.wer == "Du: ")
        #expect(rv.symbol == "camera")
        for (ort, symbol) in [("Kontakt · Bert", "person.crop.circle"), ("PDF · Ticket.pdf", "doc"), ("Reise · Rom", "suitcase"),
                              ("Tag 2 · Rom", "calendar"), ("Café", "mappin"), ("Tag am Meer", "mappin")] {
            let c = chat("aaa_bbb", ["members": ["aaa", "bbb"], "last": d(["place": ort, "from": "bbb", "at": 5])])
            #expect(ChatLogik.vorschau(c, ich: ich, geleert: 0, name: name).symbol == symbol)
        }
    }

    @Test func zeitTexte() {
        let jetzt = Date(timeIntervalSince1970: 1_765_620_000) // 13.12.2025 ~11:00 Berlin
        let heute = Int64(1_765_620_000 - 3600) * 1000
        let gestern = Int64(1_765_620_000 - 86_400) * 1000
        let frueher = Int64(1_765_620_000 - 10 * 86_400) * 1000
        #expect(ChatLogik.zeit(heute, jetzt: jetzt, kalender: berlin).contains(":"))
        #expect(ChatLogik.zeit(gestern, jetzt: jetzt, kalender: berlin) == "Gestern")
        #expect(ChatLogik.zeit(gestern, jetzt: jetzt, lang: true, kalender: berlin).hasPrefix("Gestern, "))
        #expect(ChatLogik.zeit(frueher, jetzt: jetzt, kalender: berlin).contains("Dez"))
        #expect(ChatLogik.zeit(0) == "")
    }

    @Test func hakenWieWhatsApp() {
        let c = chat("gabc", ["grp": true, "members": ["aaa", "bbb", "ccc"], "dl": ["bbb": 100, "ccc": 100]])
        let m = msg("m1", ["from": "aaa", "at": 100, "t": "Hallo"])
        #expect(ChatLogik.haken(m, chat: c, ich: ich, gelesenVon: [:], lesebestaetigungAn: true) == .zugestellt)
        #expect(ChatLogik.haken(m, chat: c, ich: ich, gelesenVon: ["bbb": 100], lesebestaetigungAn: true) == .zugestellt)
        #expect(ChatLogik.haken(m, chat: c, ich: ich, gelesenVon: ["bbb": 100, "ccc": 150], lesebestaetigungAn: true) == .gelesen)
        // eigene Lesebestätigungen aus: nie blau
        #expect(ChatLogik.haken(m, chat: c, ich: ich, gelesenVon: ["bbb": 100, "ccc": 150], lesebestaetigungAn: false) == .zugestellt)
        let c2 = chat("aaa_bbb", ["members": ["aaa", "bbb"]])
        #expect(ChatLogik.haken(m, chat: c2, ich: ich, gelesenVon: ["bbb": -1], lesebestaetigungAn: true) == .gesendet)
        let fremd = msg("m2", ["from": "bbb", "at": 100, "t": "x"])
        #expect(ChatLogik.haken(fremd, chat: c2, ich: ich, gelesenVon: [:], lesebestaetigungAn: true) == .keiner)
        let i = ChatLogik.info(m, chat: c, ich: ich, gelesenVon: ["bbb": 100], lesebestaetigungAn: true)
        #expect(i.gelesen == ["bbb"])
        #expect(i.zugestellt == ["ccc"])
    }

    @Test func nachrichtenArten() {
        let foto = msg("f", ["from": "bbb", "at": 1, "photo": ["ph": "p123", "pid": "o1", "gid": "t1", "n": "Brücke", "trip": "NY"]])
        #expect(foto.foto?.foto == "p123")
        #expect(foto.ort == nil)
        // alter „Foto“-Eintrag mit Vorschaubild = eigentlich ein Ort
        let altOrt = msg("o", ["from": "bbb", "at": 1, "photo": d(["ph": "data:image/jpeg;base64,AAAA", "n": "Café", "la": 40.7, "lo": -74.0])])
        #expect(altOrt.foto == nil)
        #expect(altOrt.ort?.name == "Café")
        #expect(altOrt.ort?.hatLage == true)
        let al = msg("a", ["from": "aaa", "at": 1, "al": [d(["id": "al1", "th": "data:x", "w": 800, "h": 600]), d(["th": "ohne id"])]])
        #expect(al.album.count == 1)
        #expect(al.kurztext == "Foto")
        let vo = msg("v", ["from": "aaa", "at": 1, "vo": d(["id": "vo1", "n": 3, "d": 4.2, "mt": "audio/mp4", "wv": "123"])])
        #expect(vo.sprache?.teilIds == ["vo1", "vo1_1", "vo1_2"])
        #expect(vo.sprache?.welle == [1, 2, 3])
        let poll = msg("p", ["from": "aaa", "at": 1, "poll": d(["q": "Wohin?", "o": ["A", ["t": "B"]] as [Any], "mu": true]), "pv": ["aaa": [0], "bbb": [0, 1], "ccc": [7]]])
        #expect(poll.umfrage?.antworten.map(\.text) == ["A", "B"])
        #expect(poll.umfrage?.zaehlung == [2, 1])
        #expect(poll.umfrage?.teilnehmer == 2)
        let sys = msg("s", ["from": "bbb", "at": 1, "sys": d(["k": "add", "u": ["aaa", "ccc"]])])
        #expect(ChatLogik.systemText(sys, ich: ich, name: name) == "Hannah hat dich, Max hinzugefügt")
        let re = msg("r", ["from": "bbb", "at": 1, "t": "Ja", "re": ["id": "x", "from": "aaa", "t": "Kommst du?"]])
        #expect(ChatLogik.zitatTitel(re, ich: ich, name: name) == "Hannah hat dir geantwortet")
    }

    @Test func verlaufZeilen() {
        let t0: Int64 = 1_765_620_000_000
        let L = [
            msg("1", ["from": "bbb", "at": t0, "t": "a"]),
            msg("2", ["from": "bbb", "at": t0 + 1000, "t": "b"]),
            msg("3", ["from": "ccc", "at": t0 + 2000, "t": "c"]),
            msg("4", ["from": "aaa", "at": t0 + 400_000, "t": "d"]),
            msg("5", ["from": "bbb", "at": t0 + 86_400_000, "t": "e"])
        ]
        var e = ChatEinstellung()
        e.verborgen = ["3"]
        let z = ChatLogik.zeilen(L, ich: ich, gruppe: true, einstellung: e, neuAb: t0 + 500_000, name: name, kalender: berlin, zeitInBlase: false)
        let ids = z.map(\.id)
        #expect(ids == ["tag-1", "1", "2", "4", "tag-5", "neu", "5"])
        if case .nachricht(_, _, let ende, let absender, let anfang) = z[1] { #expect(!ende); #expect(absender); #expect(anfang) }
        if case .nachricht(_, _, let ende, let absender, let anfang) = z[2] { #expect(ende); #expect(!absender); #expect(!anfang) }
        if case .nachricht(_, let eigen, let ende, _, let anfang) = z[3] { #expect(eigen); #expect(anfang); #expect(ende) }
        if case .tag(_, let titel) = z[0] { #expect(titel.hasSuffix(ChatLogik.uhrzeit(t0, kalender: berlin))) }
        // Pause ab 15 min: Uhrzeit mittig, kürzere Pausen ohne
        let P = [msg("a", ["from": "bbb", "at": t0, "t": "a"]),
                 msg("b", ["from": "bbb", "at": t0 + 600_000, "t": "b"]),
                 msg("c", ["from": "aaa", "at": t0 + 600_000 + ChatLogik.zeitPause, "t": "c"])]
        let zp = ChatLogik.zeilen(P, ich: ich, gruppe: false, einstellung: ChatEinstellung(), neuAb: nil, name: name, kalender: berlin, zeitInBlase: false)
        #expect(zp.map(\.id) == ["tag-a", "a", "b", "zeit-c", "c"])
        // Uhrzeit in der Blase (WhatsApp, 17.12.2026): keine Zeitzeilen, Datumszeile ohne Uhrzeit
        let zw = ChatLogik.zeilen(P, ich: ich, gruppe: false, einstellung: ChatEinstellung(), neuAb: nil, name: name, kalender: berlin)
        #expect(zw.map(\.id) == ["tag-a", "a", "b", "c"])
        if case .tag(_, let titel) = zw[0] { #expect(!titel.contains(":")) }
    }

    @Test func listenHaken() {
        let c = chat("aaa_bbb", ["members": ["aaa", "bbb"], "last": ["from": ich, "t": "Hi", "at": 100], "dl": ["bbb": 50]])
        #expect(ChatLogik.listenHaken(c, ich: ich, partnerGelesen: nil, lesebestaetigungAn: true) == .gesendet)
        #expect(ChatLogik.listenHaken(c, ich: ich, partnerGelesen: 100, lesebestaetigungAn: true) == .gelesen)
        #expect(ChatLogik.listenHaken(c, ich: ich, partnerGelesen: 100, lesebestaetigungAn: false) == .zugestellt)
        let z = chat("aaa_bbb", ["members": ["aaa", "bbb"], "last": ["from": ich, "t": "Hi", "at": 100], "dl": ["bbb": 120]])
        #expect(ChatLogik.listenHaken(z, ich: ich, partnerGelesen: -1, lesebestaetigungAn: true) == .zugestellt)
        let fremd = chat("aaa_bbb", ["members": ["aaa", "bbb"], "last": ["from": "bbb", "t": "Hi", "at": 100]])
        #expect(ChatLogik.listenHaken(fremd, ich: ich, partnerGelesen: 200, lesebestaetigungAn: true) == .keiner)
    }

    @Test func filter() {
        let zwei = Chat(id: "aaa_bbb", felder: ["members": ["aaa", "bbb"]], ich: ich)
        let gruppe = Chat(id: "gabc", felder: ["members": ["aaa", "bbb", "ccc"]], ich: ich)
        let reise = Chat(id: "gtx1", felder: ["members": ["aaa", "bbb"]], ich: ich)
        #expect(ChatLogik.Filter.gruppen.passt(gruppe, ungelesen: false))
        #expect(!ChatLogik.Filter.gruppen.passt(zwei, ungelesen: false))
        #expect(!ChatLogik.Filter.gruppen.passt(reise, ungelesen: false))
        #expect(ChatLogik.Filter.reisen.passt(reise, ungelesen: false))
        #expect(ChatLogik.Filter.ungelesen.passt(zwei, ungelesen: true))
        #expect(!ChatLogik.Filter.ungelesen.passt(zwei, ungelesen: false))
        #expect(ChatLogik.Filter.alle.passt(zwei, ungelesen: false))
    }

    @Test func zusammenfuehren() {
        let alt = [msg("a", ["at": 1]), msg("b", ["at": 2]), msg("c", ["at": 3])]
        let neu = [msg("c", ["at": 3]), msg("d", ["at": 4])]
        #expect(ChatLogik.zusammenfuehren(alt: alt, neu: neu).map(\.id) == ["a", "b", "c", "d"])
    }

    @Test func datenURL() {
        #expect(DatenURL.daten("data:image/png;base64,SGFsbG8=") == Data("Hallo".utf8))
        #expect(DatenURL.daten("SGFsbG8=") == Data("Hallo".utf8))
        #expect(DatenURL.daten("") == nil)
    }

    @Test func suche() {
        #expect(ChatLogik.passt("Café Müller", suche: "cafe"))
        #expect(ChatLogik.passt("Hannah", suche: "@han"))
        #expect(!ChatLogik.passt("Max", suche: "han"))
    }

    @Test func sendenFelder() {
        let z = ChatSenden.chatFelder(cid: "aaa_bbb", ich: ich, meinName: "Ferdinand", partner: du, partnerName: "Hannah",
                                      at: 5, letzteText: String(repeating: "x", count: 200))
        #expect(z["members"] as? [String] == ["aaa", "bbb"])
        #expect((z["names"] as? [String: String])?["bbb"] == "Hannah")
        #expect(((z["last"] as? [String: Any])?["t"] as? String)?.count == 140)
        #expect(z["read"] == nil)
        let g = ChatSenden.chatFelder(cid: "gabc", ich: ich, meinName: "F", partner: "", partnerName: "", at: 5, letzteText: "Hi")
        #expect(g["members"] == nil)
        #expect(g["names"] == nil)
        let ziel = msg("z", ["from": "bbb", "at": 1, "t": "  Kommst\n du?  "])
        let m = ChatSenden.textNachricht(von: ich, text: "Ja", at: 9, antwortAuf: ziel)
        #expect((m["re"] as? [String: Any])?["t"] as? String == "Kommst du?")
        #expect(ChatSenden.bereinigt("  hallo \n") == "hallo")
        #expect(ChatSenden.reaktion(alt: "👍", neu: "👍") == "")
        #expect(ChatSenden.reaktion(alt: nil, neu: "👍") == "👍")
    }

    @Test func sprachHilfen() {
        #expect(ChatSenden.dauerText(72.4) == "1:12")
        #expect(ChatSenden.dauerText(5) == "0:05")
        #expect(ChatSenden.welle([0.1, 0.5, 1.0], dauer: 1).count == 18)
        #expect(ChatSenden.welle([0.1, 0.5, 1.0], dauer: 1).contains("9"))
        #expect(ChatSenden.teile("abcdefg", groesse: 3) == ["abc", "def", "g"])
        let vo = msg("v", ["from": "aaa", "at": 1, "vo": d(["id": "vo1", "st": 1, "n": 0, "d": 3])])
        #expect(vo.sprache?.imSpeicher == true)
        #expect(ChatSenden.zitatText(vo) == "Sprachnachricht · 0:03")
    }

    /// Eigenes „schreibt …“ ändert den Chat nicht (sonst zeichnet jeder Tipp-Hinweis Übersicht und Verlauf neu)
    @Test func eigenesTippenAendertChatNicht() {
        let basis: [String: Any] = ["members": [ich, du], "at": 5]
        let ohne = chat("aaa_bbb", basis)
        var mit = basis
        mit["typ"] = [ich: 123456]
        #expect(chat("aaa_bbb", mit) == ohne)
        mit["typ"] = [ich: 123456, du: 99]
        let fremd = chat("aaa_bbb", mit)
        #expect(fremd != ohne)
        #expect(fremd.tippt == [du: 99])
    }

    /// „Tippt …“-Blase (25.12.2026): nur andere, nur 7 s nach dem letzten Signal, 0 = aufgehört
    @Test func tipptNurFrischUndFremd() {
        let c = chat("aaa_bbb", ["members": [ich, du, "ccc"], "at": 5, "typ": [du: 10_000, "ccc": 0]])
        #expect(ChatLogik.tippen(c, ich: ich, jetzt: 16_000) == [du])
        #expect(ChatLogik.tippen(c, ich: ich, jetzt: 17_000).isEmpty)
        #expect(ChatLogik.tippen(c, ich: du, jetzt: 12_000).isEmpty)
    }

    // Lesezeiten und Zustellzeiten (Ferdinand 19.12.2026)
    @Test func zeitenListe() {
        #expect(ChatLogik.zeitenErgaenzt([10, 30], um: 20, hoechstens: 50) == [10, 20, 30])
        #expect(ChatLogik.zeitenErgaenzt([10, 20], um: 20, hoechstens: 50) == [10, 20])
        #expect(ChatLogik.zeitenErgaenzt([1, 2, 3], um: 4, hoechstens: 2) == [3, 4])
        #expect(ChatLogik.zeitpunkt(ab: 15, in: [10, 20, 30]) == 20)
        #expect(ChatLogik.zeitpunkt(ab: 20, in: [10, 20, 30]) == 20)
        #expect(ChatLogik.zeitpunkt(ab: 31, in: [10, 20, 30]) == nil)
    }

    @Test func lesemarkeImZweierChat() {
        let c = chat("aaa_bbb", ["members": ["aaa", "bbb"], "dl": ["bbb": 200], "dlh": ["bbb": [120, 210]]])
        #expect(c.zustellzeiten == ["bbb": [120, 210]])
        let m = msg("m1", ["from": "aaa", "at": 100, "t": "Hallo"])
        // gelesen: blaue Haken mit der Lesezeit des Gegenübers
        let g = ChatLogik.lesemarke(m, chat: c, ich: ich, gelesenVon: ["bbb": 300], lesezeiten: ["bbb": [50, 150, 300]], lesebestaetigungAn: true)
        #expect(g == ChatLogik.Lesemarke(haken: .gelesen, zeit: 150))
        // gelesen ohne gespeicherte Zeit (alte App-Version schreibt nur r): späteste mögliche Zeit = Lesestelle
        let alt = ChatLogik.lesemarke(m, chat: c, ich: ich, gelesenVon: ["bbb": 300], lesezeiten: [:], lesebestaetigungAn: true)
        #expect(alt == ChatLogik.Lesemarke(haken: .gelesen, zeit: 300))
        // … bzw. die nächste Nachricht des Gegenübers danach; ein viel späterer Eintrag in h zählt dann nicht
        let antwort = [m, msg("a1", ["from": "bbb", "at": 180, "t": "Antwort"]), msg("a2", ["from": "bbb", "at": 260, "t": "noch was"])]
        let spaet = ChatLogik.lesemarke(m, chat: c, ich: ich, gelesenVon: ["bbb": 900], lesezeiten: ["bbb": [700]], lesebestaetigungAn: true,
                                        nachrichten: antwort)
        #expect(spaet == ChatLogik.Lesemarke(haken: .gelesen, zeit: 180))
        // ein passender Eintrag in h bleibt die genaue Zeit
        #expect(ChatLogik.lesezeit(ab: 100, von: "bbb", zeiten: [150], stelle: 900, nachrichten: antwort) == 150)
        #expect(ChatLogik.lesezeit(ab: 100, von: "bbb", zeiten: [], stelle: 0, nachrichten: []) == nil)
        // nur zugestellt: graue Haken mit der Zustellzeit
        let z = ChatLogik.lesemarke(m, chat: c, ich: ich, gelesenVon: [:], lesezeiten: [:], lesebestaetigungAn: true)
        #expect(z == ChatLogik.Lesemarke(haken: .zugestellt, zeit: 120))
        // Lesebestätigungen aus: höchstens zugestellt
        let aus = ChatLogik.lesemarke(m, chat: c, ich: ich, gelesenVon: ["bbb": 300], lesezeiten: ["bbb": [150]], lesebestaetigungAn: false)
        #expect(aus.haken == .zugestellt)
        // noch nicht zugestellt: nichts
        let neu = msg("m2", ["from": "aaa", "at": 400, "t": "x"])
        #expect(ChatLogik.lesemarke(neu, chat: c, ich: ich, gelesenVon: ["bbb": 300], lesezeiten: [:], lesebestaetigungAn: true).leer)
        // fremde Nachricht: eigene Lesezeit ohne Haken
        let f = msg("m3", ["from": "bbb", "at": 100, "t": "x"])
        #expect(ChatLogik.lesemarke(f, chat: c, ich: ich, gelesenVon: [:], lesezeiten: ["aaa": [90, 130]], lesebestaetigungAn: true)
                == ChatLogik.Lesemarke(haken: .keiner, zeit: 130))
    }

    @Test func nachrichteninfoMitZeiten() {
        let c = chat("gabc", ["grp": true, "members": ["aaa", "bbb", "ccc", "ddd", "eee"], "dl": ["ddd": 100], "dlh": ["ddd": [105]]])
        let m = msg("m1", ["from": "aaa", "at": 100, "t": "Hallo"])
        let i = ChatLogik.infoMitZeiten(m, chat: c, ich: ich, gelesenVon: ["bbb": 500, "ccc": 300], lesezeiten: ["bbb": [400, 500], "ccc": [200, 300]], lesebestaetigungAn: true)
        #expect(i.gelesen == [.init(uid: "ccc", zeit: 200), .init(uid: "bbb", zeit: 400)])
        #expect(i.zugestellt == [.init(uid: "ddd", zeit: 105)])
        #expect(i.offen == [.init(uid: "eee", zeit: nil)])
    }

    @Test func lesezeitTexte() {
        var t = DateComponents(); t.year = 2026; t.month = 12; t.day = 18; t.hour = 21; t.minute = 55
        let gesendet = Int64(berlin.date(from: t)!.timeIntervalSince1970 * 1000)
        #expect(ChatLogik.lesezeitText(gesendet + 5 * 60_000, gesendet: gesendet, kalender: berlin) == "22:00")
        let morgens = gesendet + 9 * 3_600_000 + 17 * 60_000
        #expect(ChatLogik.lesezeitText(morgens, gesendet: gesendet, kalender: berlin).hasSuffix("7:12"))
        #expect(ChatLogik.lesezeitText(morgens, gesendet: gesendet, kalender: berlin).hasPrefix("Sa"))
        let jetzt = Date(timeIntervalSince1970: Double(morgens) / 1000 + 3600)
        let heute = ChatLogik.infoZeit(morgens, jetzt: jetzt, kalender: berlin)
        #expect(heute.tag == "" && heute.uhr == "7:12")
        let gestern = ChatLogik.infoZeit(gesendet, jetzt: jetzt, kalender: berlin)
        #expect(gestern.tag == "gestern" && gestern.uhr == "21:55")
        let davor = ChatLogik.infoZeit(gesendet - 86_400_000, jetzt: jetzt, kalender: berlin)
        #expect(davor.tag == "17.12.26" && davor.uhr == "21:55")
    }
}
