import Foundation

/// Unterkunft einplanen oder ändern (Vorbild `staySave`, 10-karte.js): Nächte von–bis, Check-in/-out,
/// Buchungsdaten (Preis, Buchungsnummer, Link) privat in `stayB` (pubOf entfernt sie).
public struct UnterkunftEntwurf: Sendable, Equatable {
    /// bestehende Unterkunft (`hotels[].id`) zum Ändern; nil = neu einplanen
    public var hotelId: String?
    public var neueId: String
    /// gemerkter Kandidat (Ort der Reise), wird `src`
    public var ort: String?
    public var name: String
    public var breite: Double?
    public var laenge: Double?
    public var adresse = ""
    public var von: String
    public var bis: String
    public var checkIn = ""
    public var checkOut = ""
    public var preis = ""
    public var nummer = ""
    public var link = ""

    public init(hotelId: String? = nil, neueId: String, ort: String? = nil, name: String, breite: Double?, laenge: Double?,
                adresse: String = "", von: String, bis: String) {
        self.hotelId = hotelId; self.neueId = neueId; self.ort = ort; self.name = name
        self.breite = breite; self.laenge = laenge; self.adresse = adresse; self.von = von; self.bis = bis
    }

    /// Bestehende Unterkunft mit ihren Buchungsdaten
    public init(hotel h: Hotel, buchung b: JSONWert?) {
        hotelId = h.id; neueId = h.id; ort = h.roh["src"]?.text; name = h.name
        breite = h.lage?.breite; laenge = h.lage?.laenge; adresse = h.adresse ?? ""
        von = h.von; bis = h.bis; checkIn = h.checkIn ?? ""; checkOut = h.checkOut ?? ""
        preis = b?["pr"]?.text ?? ""; nummer = b?["nr"]?.text ?? ""; link = b?["url"]?.text ?? ""
    }

    /// Link mit https:// davor; nil = ungültig
    var linkSauber: String? {
        var u = link.trimmingCharacters(in: .whitespaces)
        if u.isEmpty { return "" }
        if !u.lowercased().hasPrefix("http://") && !u.lowercased().hasPrefix("https://") { u = "https://" + u }
        return u.range(of: #"^https?://[^\s.]+\.[^\s]+$"#, options: [.regularExpression, .caseInsensitive]) != nil ? u : nil
    }

    public var fehler: String? {
        guard Tag.datum(von) != nil, Tag.datum(bis) != nil, bis > von else { return "Der Check-out muss nach dem Check-in liegen." }
        if hotelId == nil && name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Bitte gib einen Namen ein." }
        if hotelId == nil && (breite == nil || laenge == nil) { return "Diese Unterkunft hat keinen Ort auf der Karte." }
        if linkSauber == nil { return "Der Link sieht nicht gültig aus." }
        return nil
    }

    var buchung: [String: JSONWert] {
        var b: [String: JSONWert] = [:]
        for (k, v) in [("pr", preis), ("nr", nummer), ("url", linkSauber ?? "")] {
            let t = v.trimmingCharacters(in: .whitespaces)
            if !t.isEmpty { b[k] = .text(t) }
        }
        return b
    }
}

extension ReiseBearbeiten {
    static func buchungSetzen(_ o: inout O, _ id: String, _ b: [String: JSONWert]) {
        var m = o["stayB"]?.objekt ?? [:]
        m[id] = b.isEmpty ? nil : .objekt(b)
        o["stayB"] = .objekt(m)
    }

    static func unterkunftSpeichern(_ o: inout O, _ e: UnterkunftEntwurf) {
        guard e.fehler == nil else { return }
        let ist = { (t: String) -> Bool in t.count == 5 && t.range(of: #"^\d\d:\d\d$"#, options: .regularExpression) != nil }
        var hs = o["hotels"]?.liste ?? []
        var h: O
        let i: Int?
        if let hid = e.hotelId {
            guard let j = hs.firstIndex(where: { $0["id"]?.text == hid }), let x = hs[j].objekt else { return }
            h = x; i = j
        } else {
            h = ["id": .text(e.neueId), "n": .text(String(e.name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))),
                 "la": .zahl(e.breite ?? 0), "lo": .zahl(e.laenge ?? 0)]
            if !e.adresse.isEmpty { h["addr"] = .text(e.adresse) }
            if let p = e.ort, ort(o, p) != nil { h["src"] = .text(p) }
            i = nil
        }
        h["from"] = .text(e.von)
        h["to"] = .text(e.bis)
        h["ci"] = ist(e.checkIn) ? .text(e.checkIn) : nil
        h["co"] = ist(e.checkOut) ? .text(e.checkOut) : nil
        if let i { hs[i] = .objekt(h) } else { hs.append(.objekt(h)) }
        o["hotels"] = .liste(hs)
        let id = h["id"]?.text ?? e.neueId
        buchungSetzen(&o, id, e.buchung)
        if let p = e.ort, ort(o, p) != nil, let pr = e.buchung["pr"] {
            var b = o["stayB"]?[p]?.objekt ?? [:]
            b["pr"] = pr
            buchungSetzen(&o, p, b)
        }
    }

    /// `stayUnbook`: aus den Nächten nehmen, bleibt als Kandidat (ohne Quell-Ort: neuer Ort der Reise)
    static func unterkunftEntfernen(_ o: inout O, _ hid: String, _ neu: String) {
        var hs = o["hotels"]?.liste ?? []
        guard let j = hs.firstIndex(where: { $0["id"]?.text == hid }), let h = hs[j].objekt else { return }
        hs.remove(at: j)
        o["hotels"] = .liste(hs)
        let src = h["src"]?.text
        if !(src.map { ort(o, $0) != nil } ?? false), case .zahl? = h["la"], case .zahl? = h["lo"] {
            var p: O = ["id": .text(neu), "n": h["n"] ?? .text("Unterkunft"), "c": .text("hotel"), "la": h["la"]!, "lo": h["lo"]!,
                        "addr": h["addr"] ?? .text(""), "list": o["lists"]?.liste?.first?["id"] ?? .text("")]
            if p["n"]?.text?.isEmpty ?? true { p["n"] = .text("Unterkunft") }
            eintragSetzen(&o, "places", neu, .objekt(p))
            if let pr = o["stayB"]?[hid]?["pr"] { buchungSetzen(&o, neu, ["pr": pr]) }
        }
        buchungSetzen(&o, hid, [:])
    }
}

public extension Reise {
    /// Private Buchungsdaten einer Unterkunft oder eines Kandidaten (`stayB`)
    func unterkunftBuchung(_ id: String) -> JSONWert? { roh["stayB"]?[id] }
}
