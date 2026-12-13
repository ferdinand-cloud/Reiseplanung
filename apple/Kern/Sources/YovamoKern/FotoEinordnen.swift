import Foundation

/// Fotos einer Reise hinzufügen wie die Web-App (16-tagesplan-planer-fotos.js `addPhotos`, `libApply`, `camTarget`):
/// - an einen bestehenden Ort: `photos[ort]` += Foto-IDs, bei Standard „privat“ zusätzlich `privPh[foto] = 1`
/// - aus der Mediathek: Fotos mit Aufnahmeort werden nach Tag und Nähe (< 75 m) zu Gruppen, je Gruppe ein eigener
///   „Fotospot“ (`k: "photo"`); Fotos ohne Ortsdaten kommen zusammen an den aktuellen Standort.
///   Liegt der Tag in der Reise, steht der Fotospot im Tagesplan als besucht (mit Uhrzeit), sonst unter „Gemerkt“.
public enum FotoEinordnen {
    public struct Aufnahme: Sendable, Equatable {
        public let breite: Double?
        public let laenge: Double?
        /// Tag der Aufnahme `JJJJ-MM-TT` (Ortszeit), leer wenn unbekannt
        public let tag: String
        public let wann: Double?   // ms
        public init(breite: Double?, laenge: Double?, tag: String, wann: Double?) {
            self.breite = breite; self.laenge = laenge; self.tag = tag; self.wann = wann
        }
        var ort: (Double, Double)? { if let b = breite, let l = laenge { return (b, l) }; return nil }
    }

    public struct Gruppe: Sendable, Equatable {
        public var indizes: [Int]
        public let breite: Double?
        public let laenge: Double?
        public let tag: String
        /// früheste Aufnahmezeit der Gruppe (ms) oder nil (= aktueller Standort / jetzt)
        public var wann: Double?
        /// Fotos ohne Ortsdaten (bzw. alle, wenn ohne Metadaten gewählt): an den aktuellen Standort
        public let aktuell: Bool
    }

    /// Gruppen wie `libApply`: mit Metadaten nach Tag + Nähe < 75 m, der Rest als eine Gruppe am aktuellen Standort (zuletzt)
    public static func gruppen(_ a: [Aufnahme], mitMetadaten: Bool) -> [Gruppe] {
        var g: [Gruppe] = []
        var ohne: [Int] = []
        for (i, x) in a.enumerated() {
            guard mitMetadaten, let o = x.ort else { ohne.append(i); continue }
            if let j = g.firstIndex(where: { $0.tag == x.tag && EntdeckenListe.abstand(($0.breite!, $0.laenge!), o) < 75 }) {
                g[j].indizes.append(i)
                if let w = x.wann { g[j].wann = min(g[j].wann ?? w, w) }
            } else {
                g.append(Gruppe(indizes: [i], breite: o.0, laenge: o.1, tag: x.tag, wann: x.wann, aktuell: false))
            }
        }
        if !ohne.isEmpty { g.append(Gruppe(indizes: ohne, breite: nil, laenge: nil, tag: "", wann: nil, aktuell: true)) }
        return g
    }

    /// Fotos an einen Ort hängen (`addPhotos`)
    public static func anhaengen(_ roh: JSONWert, ort: String, fotos: [String], privat: Bool) -> JSONWert {
        guard case .objekt(var o) = roh, !fotos.isEmpty else { return roh }
        var ph = o["photos"]?.objekt ?? [:]
        let alt = ph[ort]?.textListe ?? []
        ph[ort] = .liste((alt + fotos.filter { !alt.contains($0) }).map(JSONWert.text))
        o["photos"] = .objekt(ph)
        if privat {
            var pp = o["privPh"]?.objekt ?? [:]
            for f in fotos { pp[f] = .zahl(1) }
            o["privPh"] = .objekt(pp)
        }
        return .objekt(o)
    }

    /// Neuer Fotospot (`camTarget`). `tag` = Tag der Aufnahme bzw. heute; steht er in `reiseTage`, kommt der Ort in den
    /// Tagesplan (besucht, Uhrzeit `zeit`), sonst nur unter „Gemerkt“. `name` z. B. „Fotospot“ oder „Fotospot Kreuzberg“.
    public static func fotospot(_ roh: JSONWert, id: String, breite: Double?, laenge: Double?, name: String, notiz: String,
                                tag: String, reiseTage: [String], zeit: String) -> JSONWert {
        guard case .objekt(var o) = roh else { return roh }
        var p: [String: JSONWert] = ["id": .text(id), "k": .text("photo"), "n": .text(name), "c": .text("sight"),
                                     "note": .text(notiz), "addr": .text("")]
        p["list"] = (o["lists"]?.liste?.first?["id"]).flatMap { $0.text.map(JSONWert.text) } ?? .null
        if let b = breite, let l = laenge {
            p["la"] = .zahl((b * 1e6).rounded() / 1e6)
            p["lo"] = .zahl((l * 1e6).rounded() / 1e6)
        }
        var places = o["places"]?.objekt ?? [:]
        places[id] = .objekt(p)
        o["places"] = .objekt(places)
        guard reiseTage.contains(tag) else { return .objekt(o) }
        var order = o["order"]?.objekt ?? [:]
        order[tag] = .liste((order[tag]?.liste ?? []) + [.text(id)])
        o["order"] = .objekt(order)
        var times = o["times"]?.objekt ?? [:]
        times[id] = .text(zeit)
        o["times"] = .objekt(times)
        // besucht, hinter die schon erledigten Stopps (doneMove)
        return ReiseAenderung.erledigt(ort: id, an: true).anwenden(auf: .objekt(o))
    }

    /// Notiz des Fotospots wie `camTarget`
    public static func notiz(datum: String?, zeit: String, mediathek: Bool) -> String {
        if let datum { return "Foto vom \(datum), \(zeit) Uhr" }
        return (mediathek ? "Foto hinzugefügt um " : "Foto aufgenommen um ") + zeit
    }

    /// IDs wie `uid(p)` der Web-App: Präfix + Zeit (Basis 36) + 4 Zeichen Zufall
    public static func kennung(_ praefix: String, jetzt: Double = Date().timeIntervalSince1970 * 1000) -> String {
        let z = String(Int64(jetzt), radix: 36)
        let zeichen = Array("abcdefghijklmnopqrstuvwxyz0123456789")
        return praefix + z + String((0..<4).map { _ in zeichen.randomElement()! })
    }
}
