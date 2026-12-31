import Foundation
import Testing
@testable import YovamoKern

@Suite struct KommentareTests {
    @Test func erwaehnungen() {
        let p = ["u1": "Bea", "u2": "carl.m"]
        #expect(KommentarLogik.erwaehnungen("Hi @bea und @Carl.M!", personen: p) == ["u1", "u2"])
        #expect(KommentarLogik.erwaehnungen("kein @x", personen: p).isEmpty)
    }
    @Test func felder() {
        #expect(KommentarLogik.felder(ort: "p", text: "  ", ich: "a", email: "", at: 1, personen: [:]) == nil)
        let d = KommentarLogik.felder(ort: "p", text: "@Bea ja", ich: "a", email: "e", at: 1, personen: ["b": "Bea"], antwort: (id: "k1", uid: "b", name: "Bea"))!
        #expect(d["replyTo"] as? String == "k1")
        #expect(d["mentions"] as? [String] == ["b"])
        let d2 = KommentarLogik.felder(ort: "p", text: "ja", ich: "a", email: "e", at: 1, personen: ["b": "Bea"], antwort: (id: "k1", uid: "b", name: "Bea"))!
        #expect(d2["replyTo"] == nil)
    }
    @Test func faden() {
        let k = { (id: String, at: Int64, re: String) in Kommentar(id: id, felder: ["pid": "p", "text": "t", "by": "a", "at": at, "replyTo": re], privat: false) }
        let f = KommentarLogik.faden([k("c", 3, "b"), k("a", 1, ""), k("b", 2, "a"), k("d", 4, ""),
                                      Kommentar(id: "x", felder: ["pid": "lc:a", "by": "b", "at": 5], privat: false)])
        #expect(f.map(\.0.id) == ["a", "d"])
        #expect(f[0].1.map(\.id) == ["b", "c"])
    }
    @Test func erwaehnungsAnfang() {
        #expect(KommentarLogik.erwaehnungsAnfang("Hallo @Be") == "Be")
        #expect(KommentarLogik.erwaehnungsAnfang("mail@x") == nil)
        #expect(KommentarLogik.erwaehnungsAnfang("@Bea ok") == nil)
    }
}

@Suite struct OnlineStatusTests {
    @Test func texte() {
        var k = Calendar(identifier: .gregorian)
        k.timeZone = TimeZone(identifier: "Europe/Berlin")!
        let jetzt = Date(timeIntervalSince1970: 1_765_650_000) // 13.12.2025 19:20 Berlin
        let ms = ChatLogik.jetztMs(jetzt)
        #expect(OnlineStatus.text(t: ms - 30_000, sichtbar: true, jetzt: jetzt, kalender: k) == "online")
        #expect(OnlineStatus.text(t: ms - 30_000, sichtbar: false, jetzt: jetzt, kalender: k).hasPrefix("zuletzt online heute um"))
        #expect(OnlineStatus.text(t: ms - 86_400_000, sichtbar: false, jetzt: jetzt, kalender: k).hasPrefix("zuletzt online gestern um"))
        #expect(OnlineStatus.text(t: 0, sichtbar: true, jetzt: jetzt, kalender: k) == "")
        #expect(!OnlineStatus.online(t: ms - 100_000, sichtbar: true, jetzt: jetzt))
    }
}

@Suite struct ReiseTeilenTests {
    @Test func zeitraum() {
        #expect(ChatTeilen.zeitraum("2026-12-03", "2026-12-07") == "3.–7. Dez.")
        #expect(ChatTeilen.zeitraum("2026-11-28", "2026-12-02") == "28.11.–2.12.")
        #expect(ChatTeilen.zeitraum("2026-12-31", "2026-12-31") == "31. Dez.")
        #expect(ChatTeilen.zeitraum("2026-12-30", "2027-12-02") == "30.12.–2.12.")
        #expect(ChatTeilen.zeitraum("2026-05-03", "2026-05-07") == "3.–7. Mai")
    }
    @Test func ansehen() throws {
        let r = try Reise(id: "t", jsonText: #"{"name":"Rom","start":"2026-12-03","end":"2026-12-04","orte":[{"n":"Rom"}],"places":{"a":{"n":"Pantheon","c":"sight"},"h":{"n":"Hotel","k":"hotel"}},"order":{"2026-12-03":["a"]}}"#)
        let o = ChatTeilen.reiseAnsehen(r, id: "g1")
        #expect(o["role"] as? String == "view")
        #expect(o["nd"] as? Int == 2)
        #expect(o["np"] as? Int == 1)
        #expect((o["dy"] as? [[String: Any]])?.count == 1)
        #expect(((o["dy"] as? [[String: Any]])?.first?["l"] as? String) == "Tag 1 · Do 3.12.")
        let m = ChatNachricht(id: "m", felder: ["from": "a", "at": 1, "trip": o])
        #expect(m.reise?.name == "Rom")
    }
    @Test func einladenOhneTagesplan() throws {
        let r = try Reise(id: "t", jsonText: #"{"name":"Rom","start":"2026-12-03","end":"2026-12-04","places":{"a":{"n":"Pantheon"}},"order":{"2026-12-03":["a"]}}"#)
        let o = ChatTeilen.reiseAnsehen(r, id: "g1", rolle: .beobachter)
        #expect(o["role"] as? String == "viewer")
        #expect(o["dy"] == nil)
        #expect(o["nd"] as? Int == 2)
    }
    @Test func rechte() {
        let rollen = ReiseRollen(besitzer: "ich", mitglieder: ["ich", "b", "c"], beobachter: ["c"], admins: [])
        let alle = ReiseTeilenRecht(rollen: rollen, ich: "ich", chatMitglieder: ["ich", "a", "b"], freunde: ["a", "b"], mails: ["a": " A@x.de ", "b": "b@x.de"])
        #expect(alle.erlaubt(.ansehen) && alle.erlaubt(.beobachter) && alle.erlaubt(.mitreisend))
        #expect(alle.grund == nil)
        #expect(alle.einzuladen == ["a@x.de"])   // b ist schon in der Reise
        let fremd = ReiseTeilenRecht(rollen: rollen, ich: "ich", chatMitglieder: ["ich", "a", "z"], freunde: ["a"], mails: ["a": "a@x.de"])
        #expect(fremd.empfaenger == nil && !fremd.erlaubt(.beobachter))
        #expect(fremd.grund?.hasPrefix("Einladen geht nur") == true)
        let mit = ReiseTeilenRecht(rollen: rollen, ich: "b", chatMitglieder: ["b", "a"], freunde: ["a"], mails: ["a": "a@x.de"])
        #expect(mit.erlaubt(.beobachter) && !mit.erlaubt(.mitreisend))
        #expect(mit.grund?.hasPrefix("Als Mitreisende") == true)
        let beob = ReiseTeilenRecht(rollen: rollen, ich: "c", chatMitglieder: ["c", "a"], freunde: ["a"], mails: ["a": "a@x.de"])
        #expect(!beob.erlaubt(.beobachter))
    }
    @Test func kontaktUndDokument() {
        let k = ChatTeilen.kontakt(uid: "u1", name: "anna")
        let m = ChatNachricht(id: "m", felder: k.merging(["from": "a", "at": 1]) { a, _ in a })
        #expect(m.kontakt?.uid == "u1" && m.kontakt?.name == "anna")
        #expect(ChatTeilen.kontaktLetzte("anna") == "Kontakt · anna")
        let id = ChatTeilen.dokumentId(jetzt: 36, zufall: "AB-CDEFG")
        #expect(id == "d10abcdef")
        let d = ChatNachricht(id: "d", felder: ChatTeilen.dokument(id: id, name: "Plan.pdf", groesse: 2000).merging(["from": "a", "at": 1]) { a, _ in a })
        #expect(d.dokument?.name == "Plan.pdf" && d.dokument?.groesse == 2000)
        #expect(ChatTeilen.dokumentFehler(name: "a.png", typ: "image/png", groesse: 10) != nil)
        #expect(ChatTeilen.dokumentFehler(name: "a.PDF", typ: nil, groesse: 10) == nil)
        #expect(ChatTeilen.dokumentFehler(name: "a.pdf", typ: "application/pdf", groesse: ChatTeilen.dokumentMax) != nil)
    }
    @Test func fotosTeilen() throws {
        let alt = "ph" + String(Int64(1_700_000_000_000), radix: 36), neu = "ph" + String(Int64(1_765_000_000_000), radix: 36)
        #expect(ChatTeilen.fotoZeit(neu) > ChatTeilen.fotoZeit(alt))
        let L = ChatTeilen.neuesteFotos([("t1", [alt, neu]), ("t2", [neu])])
        #expect(L.map(\.foto) == [neu, alt])
        #expect(L.first?.reise == "t1")
        let r = try Reise(id: "t1", jsonText: "{\"name\":\"NY\",\"places\":{\"p1\":{\"n\":\"Katz\",\"c\":\"essen\"}},\"photos\":{\"p1\":[\"\(neu)\"]}}")
        let d = try #require(ChatTeilen.foto(r, foto: neu))
        #expect(d["pid"] as? String == "p1")
        #expect(d["n"] as? String == "Katz")
        #expect(d["trip"] as? String == "NY")
        #expect(ChatTeilen.foto(r, foto: alt) == nil)
        #expect(ChatTeilen.fotoLetzte("Katz") == "Foto · Katz")
    }

    @Test func inDeinerReise() {
        let k = ReiseKopf(id: "t1", felder: ["json": #"{"name":"NY","places":{"p1":{"n":"Katz's Delicatessen","la":40.7223,"lo":-73.9874},"p2":{"n":"Katz Teil","la":40.7223,"lo":-73.9874,"of":"p1"}}}"#])
        #expect(k.ortPunkte.count == 1)
        #expect(ChatTeilen.inReise(name: "Katz's Deli", breite: 40.7224, laenge: -73.9875, reisen: [k])?.ort == "p1")
        #expect(ChatTeilen.inReise(name: "Katz's Deli", breite: 40.73, laenge: -73.9875, reisen: [k]) == nil)
        #expect(ChatTeilen.inReise(name: "Joe's Pizza", breite: 40.7224, laenge: -73.9875, reisen: [k]) == nil)
    }

    @Test func weiterleitenUndFixieren() {
        let t = ChatNachricht(id: "m", felder: ["from": "a", "at": 1, "t": "Hallo"])
        #expect((ChatTeilen.weiterleitung(t)?.nachricht["fwd"] as? Bool) == true)
        let o = ChatNachricht(id: "o", felder: ["from": "a", "at": 1, "t": "", "place": ["n": "Katz", "c": "essen", "la": 1.0, "lo": 2.0]])
        let w = ChatTeilen.weiterleitung(o)
        #expect(w?.ort == "Katz" && ((w?.nachricht["place"] as? [String: Any])?["la"] as? Double) == 1.0)
        let u = ChatNachricht(id: "u", felder: ["from": "a", "at": 1, "poll": ["q": "?", "o": [["t": "a"], ["t": "b"]]]])
        #expect(ChatTeilen.weiterleitung(u) == nil)
        let ph = ChatNachricht(id: "p", felder: ["from": "a", "at": 1, "t": "", "photo": ["ph": "phabc", "pid": "p1", "gid": "t1", "n": "Katz", "c": "essen", "trip": "NY"]])
        let wp = ChatTeilen.weiterleitung(ph)
        #expect(wp?.ort == "Foto · Katz")
        #expect((wp?.nachricht["photo"] as? [String: Any])?["pid"] as? String == "p1")
        let tg = ChatNachricht(id: "d", felder: ["from": "a", "at": 1, "t": "", "day": ["dn": 2, "dt": "Mi., 3. Dez.", "trip": "NY", "km": 3.5,
                                                                                         "st": [["n": "Katz", "c": "essen"]]]])
        let wt = ChatTeilen.weiterleitung(tg)
        #expect(wt?.ort == "Tag 2 · Mi., 3. Dez.")
        let tagFeld = wt?.nachricht["day"] as? [String: Any]
        #expect(tagFeld?["dn"] as? Int64 == 2)
        #expect(tagFeld?["km"] as? Double == 3.5)
        let f = ChatTeilen.fixierung(t, ich: "b", at: 5)
        #expect(f["id"] as? String == "m" && f["t"] as? String == "Hallo" && f["from"] as? String == "a" && f["by"] as? String == "b")
    }
}
