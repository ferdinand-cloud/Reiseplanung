import Foundation

/// Fotoansicht im Chat wie WhatsApp (Ferdinand 18.12.2026, Sprachanruf mit Screenshots):
/// alle Fotos des Chats in Reihenfolge des Verlaufs (älteste zuerst), Kopf mit Absender und „TT.MM.JJ, HH:MM“.
public struct ChatFotoEintrag: Sendable, Hashable, Identifiable {
    /// `{Nachricht}#{Index im Album}`
    public let id: String
    public let nachricht: ChatNachricht
    public let index: Int
    public var bild: AlbumBild { nachricht.album[index] }

    public init(nachricht: ChatNachricht, index: Int) {
        self.nachricht = nachricht
        self.index = index
        id = "\(nachricht.id)#\(index)"
    }
}

public enum ChatFotoAnsicht {
    /// Alle Album-Fotos des Chats, älteste zuerst; ohne „Für dich gelöschte“, geleerte und Systemzeilen
    public static func eintraege(_ nachrichten: [ChatNachricht], einstellung e: ChatEinstellung) -> [ChatFotoEintrag] {
        var r: [ChatFotoEintrag] = []
        for m in nachrichten.sorted(by: { $0.at < $1.at }) where m.system == nil && !e.verborgen.contains(m.id)
            && !(e.geleert > 0 && m.at <= e.geleert) {
            for i in m.album.indices { r.append(ChatFotoEintrag(nachricht: m, index: i)) }
        }
        return r
    }

    /// Kennung des Eintrags zu Nachricht + Album-Bild (Start beim Antippen eines Fotos in der Blase)
    public static func kennung(nachricht: String, bild: String, in liste: [ChatFotoEintrag]) -> String? {
        liste.first { $0.nachricht.id == nachricht && $0.bild.id == bild }?.id
    }

    /// „12.12.26, 19:27“ wie WhatsApp unter dem Namen
    public static func zeit(_ ms: Int64, zeitzone: TimeZone = .current) -> String {
        guard ms > 0 else { return "" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.timeZone = zeitzone
        f.dateFormat = "dd.MM.yy, HH:mm"
        return f.string(from: Date(timeIntervalSince1970: Double(ms) / 1000))
    }

    /// Lage für `la`/`lo` im Album-Eintrag: auf 5 Nachkommastellen (≈ 1 m) gerundet, ungültig/0-0 = nil
    public static func lage(_ breite: Double?, _ laenge: Double?) -> (Double, Double)? {
        guard let b = breite, let l = laenge, abs(b) <= 90, abs(l) <= 180, b != 0 || l != 0 else { return nil }
        return ((b * 100_000).rounded() / 100_000, (l * 100_000).rounded() / 100_000)
    }

    /// Weiterleiten: den Ort nimmt nur mit, wer das Foto selbst geschickt hat (fremde Aufnahmeorte bleiben im Chat)
    public static func ortWeitergeben(_ m: ChatNachricht, ich: String) -> Bool { m.von == ich }
}
