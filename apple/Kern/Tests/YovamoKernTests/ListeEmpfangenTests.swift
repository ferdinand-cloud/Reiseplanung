import Testing
import Foundation
@testable import YovamoKern

@Suite("Geteilte Liste empfangen")
struct ListeEmpfangenTests {
    /// erzeugt wie Web `lkPack` (deflate-raw, base64url): 3 Orte, einer mit ungültiger Lage
    static let z = "zJYxNDoIwGESv0sz6k6D8s3OrEjbsCIuiVRu1bWghGuNhPIsXs-juZWbePDGhXBIUSuyktbzXijXSGAtC__ApV4p7NijbFo28CVaPjlV8uAjnc2GtUKAoD7IwLWhRBMs4yQnrKWCrmB0E24zXs_bLSjrHT-ioxZab0c32HVQkFBI8_5p6L7j6vAc5G0et_89plMzPYRFlXff6Ag"

    @Test func codeAusText() {
        #expect(GemerktTeilen.code(in: "Schau mal https://x.io/R/#liste=jAbC_-1 danke") == "jAbC_-1")
        #expect(GemerktTeilen.code(in: "https://maps.apple.com/?q=1") == nil)
    }

    @Test func gepackt() throws {
        let g = try #require(GemerktTeilen.lesen(Self.z))
        #expect(g.name == "Lissabon Tipps")
        #expect(g.von == "anna")
        #expect(g.orte.count == 2)
        #expect(g.orte[0]["c"]?.text == "essen")
        #expect(g.orte[0]["note"]?.text == "Mittag")
        #expect(g.orte[1]["c"]?.text == "sight")
        #expect(g.orte[1]["addr"]?.text == "")
    }

    @Test func hinUndZurueck() throws {
        let r = try Reise(id: "t", jsonText: #"{"id":"t","places":{"a":{"id":"a","n":"Café A","c":"cafe","la":48.1,"lo":11.5,"addr":"Str. 1","note":"gut"}}}"#)
        let url = try #require(GemerktTeilen.link(name: "Meine", von: "ich", orte: Array(r.orte.values)))
        let c = try #require(GemerktTeilen.code(in: url.absoluteString))
        let g = try #require(GemerktTeilen.lesen(c))
        #expect(g.name == "Meine")
        #expect(g.orte.first?["n"]?.text == "Café A")
        #expect(GemerktTeilen.lesen("jkaputt!!") == nil)
        #expect(GemerktTeilen.lesen("x123") == nil)
    }

    @Test func zielGebiet() throws {
        let g = try #require(GemerktTeilen.lesen(Self.z))
        let geb = try #require(GemerktTeilen.gebiet(id: "o", name: "Lissabon Tipps", orte: g.orte))
        let bb = geb["bb"]?.liste?.compactMap(\.zahl) ?? []
        #expect(bb.count == 4)
        #expect(GemerktZiele.imGebiet(geb, Lage(breite: 38.73, laenge: -9.12)))
    }

    @Test func listeUebernehmen() throws {
        var o = try JSONWert(jsonText: #"{"id":"t","lists":[{"id":"l_main","name":"Wunschliste"}],"places":{"a":{"id":"a","n":"Time Out Market","la":38.7069,"lo":-9.1458}}}"#).objekt ?? [:]
        let g = try #require(GemerktTeilen.lesen(Self.z))
        let neu = g.orte.enumerated().map { GemerktNeu(id: "w\($0.offset)", eintrag: $0.element) }
        GemerktAenderung.listeUebernehmen(liste: "l_x", name: g.name, orte: neu).anwenden(&o)
        let r = Reise(id: "t", roh: .objekt(o))
        // Time Out Market war schon da → nur Oceanário neu, in der neuen Liste
        #expect(r.orte.count == 2)
        #expect(r.orte["w1"]?.roh["list"]?.text == "l_x")
        #expect(r.orte["w0"] == nil)
        #expect(o["lists"]?.liste?.count == 2)
    }
}

@Suite("Formular Ort merken")
struct OrtEingabeTests {
    @Test func lage() {
        #expect(OrtEingabe.lage("") == .leer)
        #expect(OrtEingabe.lage("40.7580, -73.9855") == .lage(Lage(breite: 40.758, laenge: -73.9855)))
        #expect(OrtEingabe.lage("https://www.google.com/maps/place/X/@48.13,11.57,15z") == .lage(Lage(breite: 48.13, laenge: 11.57)))
        #expect(OrtEingabe.lage("irgendwo") == .unbekannt)
        #expect(OrtEingabe.lage("95, 10") == .unbekannt)
    }

    @Test func eintrag() {
        #expect(OrtEingabe.eintrag(name: "  ", kategorie: "", liste: nil, adresse: "", notiz: "", lage: nil) == nil)
        let e = OrtEingabe.eintrag(name: " Joe’s Pizza ", kategorie: "essen", liste: "l_main", adresse: "51 Grove St", notiz: "", lage: nil)
        #expect(e?["n"]?.text == "Joe’s Pizza")
        #expect(e?["own"]?.zahl == 1)
        #expect(e?["la"] == nil)
        #expect(e?["list"]?.text == "l_main")
    }
}

@Suite("Link oder Name einfügen")
struct LinkEingabeTests {
    @Test func name() {
        #expect(LinkEingabe.lesen("  Café Central ").name == "Café Central")
        #expect(LinkEingabe.lesen("Café Central").quelle == "")
    }

    @Test func google() {
        let e = LinkEingabe.lesen("https://www.google.com/maps/place/Caf%C3%A9+Central/@48.2104,16.3655,17z")
        #expect(e.name == "Café Central")
        #expect(e.lage == Lage(breite: 48.2104, laenge: 16.3655))
        #expect(e.hinweis == "")
    }

    @Test func apple() {
        let e = LinkEingabe.lesen("https://maps.apple.com/?q=Prater&ll=48.2166,16.3959")
        #expect(e.name == "Prater")
        #expect(e.lage == Lage(breite: 48.2166, laenge: 16.3959))
    }

    @Test func instagramMitName() {
        let e = LinkEingabe.lesen("https://www.instagram.com/reel/abc/ Café Sperl")
        #expect(e.quelle == "https://www.instagram.com/reel/abc/")
        #expect(e.name == "Café Sperl")
        #expect(e.hinweis.hasPrefix("Aus Instagram"))
        #expect(LinkEingabe.lesen("https://vm.tiktok.com/xyz").hinweis.hasPrefix("Aus TikTok"))
        #expect(LinkEingabe.lesen("https://maps.app.goo.gl/abc").hinweis.hasPrefix("Kurzlinks"))
    }
}
