import Foundation

// Fotos zur Einmalansicht im Chat wie WhatsApp „Einmal ansehen“ (Ferdinand 25.12.2026).
// Vertrag (docs/DATENMODELL.md › Chat): Nachricht {from, at, eo: {id, w, h, st: 1}, re?} ohne Vorschaubild, ohne Blurhash, ohne Text;
// Datei chats/{cid}/eo/{id} mit id = Nachrichten-ID (JPEG, metadata.by). Empfänger setzen beim Öffnen ev.{uid} = Zeitpunkt (ms),
// genau einmal; danach verweigert die Storage-Regel (7) jeden weiteren Download. Der Absender kann sein eigenes Foto nicht öffnen.
// Nach dem Ansehen löscht der Empfänger die Datei (Zweier-Chat) bzw. der Letzte der Gruppe.

/// `eo` an einer Nachricht + wer es schon geöffnet hat (`ev`)
public struct EinmalFoto: Sendable, Hashable {
    /// Datei-Kennung = Nachrichten-ID
    public let id: String
    public let breite: Double
    public let hoehe: Double
    /// uid → Zeitpunkt des Öffnens (ms)
    public let geoeffnet: [String: Int64]

    /// Text in Vorschau, Zitat, Suche
    public static let kurztext = "Foto · Einmalansicht"

    public init?(_ v: Any?, geoeffnet ev: Any? = nil) {
        guard let d = v as? [String: Any], let id = d["id"] as? String, !id.isEmpty else { return nil }
        self.id = id
        breite = ChatFeld.zahl(d["w"]) ?? 0
        hoehe = ChatFeld.zahl(d["h"]) ?? 0
        var g: [String: Int64] = [:]
        for (u, z) in ChatFeld.karte(ev) { let ms = ChatFeld.ms(z); if ms > 0 { g[u] = ms } }
        geoeffnet = g
    }

    public func geoeffnet(von u: String) -> Bool { geoeffnet[u] != nil }
}

public enum ChatEinmal {
    /// Zustand der Blase aus Sicht von `ich`
    public enum Zustand: Equatable, Sendable {
        /// Empfänger, noch nicht geöffnet: Antippen öffnet
        case oeffnen
        /// Empfänger, schon angesehen
        case geoeffnet
        /// Absender: noch niemand hat es geöffnet
        case gesendet
        /// Absender: geöffnet (Zweier-Chat) bzw. von allen anderen geöffnet (Gruppe)
        case vonAllenGeoeffnet
        /// Absender in der Gruppe: n von m haben es geöffnet
        case teilweise(Int, Int)
    }

    /// Pfad der Datei in Storage
    public static func pfad(cid: String, id: String) -> String { "chats/\(cid)/eo/\(id)" }

    /// Felder der Nachricht beim Senden (ohne `th`/`bh`/`t`: nichts vom Foto bleibt in Firestore sichtbar)
    public static func nachricht(von: String, id: String, breite: Int, hoehe: Int, at: Int64,
                                 antwortAuf: ChatNachricht? = nil) -> [String: Any] {
        var m: [String: Any] = ["from": von, "at": at, "eo": ["id": id, "w": breite, "h": hoehe, "st": 1]]
        if let a = antwortAuf { m["re"] = ChatSenden.zitat(a) }
        return m
    }

    /// Eintrag „geöffnet“ (nur der eigene, Regel 30)
    public static func geoeffnetFeld(ich: String, at: Int64) -> [String: Any] { ["ev.\(ich)": at] }

    public static func zustand(_ e: EinmalFoto, von: String, ich: String, mitglieder: [String]) -> Zustand {
        if von != ich { return e.geoeffnet(von: ich) ? .geoeffnet : .oeffnen }
        let andere = Set(mitglieder).subtracting([von])
        let auf = andere.filter { e.geoeffnet(von: $0) }.count
        if andere.isEmpty { return e.geoeffnet.isEmpty ? .gesendet : .vonAllenGeoeffnet }
        if auf == 0 { return .gesendet }
        if auf >= andere.count { return .vonAllenGeoeffnet }
        return .teilweise(auf, andere.count)
    }

    /// Text unter dem Symbol in der Blase
    public static func blasenText(_ z: Zustand) -> String {
        switch z {
        case .oeffnen, .gesendet: return "Foto"
        case .geoeffnet, .vonAllenGeoeffnet: return "Geöffnet"
        case .teilweise(let a, let b): return "Von \(a) von \(b) geöffnet"
        }
    }

    /// Darf ich die Datei nach dem Ansehen löschen? Zweier-Chat: ja; Gruppe: erst, wenn alle anderen sie geöffnet haben
    /// (gleiche Bedingung wie Storage-Regel 7). `ichGeoeffnet` gilt auch, wenn der Horcher den eigenen Eintrag noch nicht gemeldet hat.
    public static func darfLoeschen(_ e: EinmalFoto, von: String, ich: String, mitglieder: [String], gruppe: Bool) -> Bool {
        if von == ich { return true }
        guard gruppe else { return true }
        let offen = Set(mitglieder).subtracting([von, ich]).filter { !e.geoeffnet(von: $0) }
        return offen.isEmpty
    }
}
