import Foundation

/// Anzahl ungelesener Nachrichten je Chat wie in der Web-App (`08n-chat-ungelesen-zahl.js`, Ferdinand 19.12.2026, Vorbild WhatsApp):
/// gezählt werden fremde Nachrichten nach der eigenen Lesestelle (bzw. nach „Chat leeren“), ohne eigene und Systemzeilen.
/// Ab 100 steht „99+“. Nur „als ungelesen markiert“ ohne neue Nachricht = Kreis ohne Zahl.
/// Lesekosten: im geladenen Verlauf zählen, wenn er bis zur Lesestelle zurückreicht; sonst nur die Nachrichten nach der
/// Lesestelle holen (höchstens `max + 1`) und danach je neue Nachricht nur diese (`Stand.bis`).
public enum ChatUngelesen {
    public static let max = 99

    /// zählt diese Nachricht mit?
    public static func zaehlt(_ m: ChatNachricht, ab: Int64, ich: String, ohne: Set<String> = []) -> Bool {
        m.at > ab && !m.von.isEmpty && m.von != ich && m.system == nil && !ohne.contains(m.von)
    }

    /// `ohne`: in Gruppen blockierte Personen (25.12.2026)
    public static func zaehlen(_ L: [ChatNachricht], ab: Int64, ich: String, ohne: Set<String> = []) -> Int {
        min(L.filter { zaehlt($0, ab: ab, ich: ich, ohne: ohne) }.count, max + 1)
    }

    /// Reicht der geladene Verlauf, um ohne Server zu zählen? Er muss bis zur letzten Nachricht des Chats gehen und vor der
    /// Lesestelle beginnen (oder der ganze Verlauf sein: weniger als eine Seite).
    public static func deckt(_ L: [ChatNachricht], ab: Int64, letzte: Int64, seite: Int = ChatLogik.seite) -> Bool {
        guard let f = L.first, let l = L.last else { return false }
        return l.at >= letzte && (f.at <= ab || L.count < seite)
    }

    /// Text im Kreis: "" (ohne Zahl), "1" … "99", "99+"
    public static func text(_ n: Int) -> String { n > max ? "\(max)+" : n > 0 ? "\(n)" : "" }

    /// Bedienhilfe-Text
    public static func ansage(_ n: Int) -> String { n > max ? "mehr als \(max) ungelesen" : n > 0 ? "\(n) ungelesen" : "Ungelesen" }

    /// gemerkter Zählstand je Chat (auf dem Gerät): ab = Lesestelle, bis = letzte gezählte Zeit, n = Anzahl, da = schon geholt
    public struct Stand: Codable, Sendable, Equatable {
        public var ab: Int64
        public var bis: Int64
        public var n: Int
        public var da: Bool
        public init(ab: Int64) { self.ab = ab; bis = ab; n = 0; da = false }

        /// noch Nachrichten zu holen?
        public func fehlt(letzte: Int64) -> Bool { n <= ChatUngelesen.max && bis < letzte }
        /// so viele höchstens holen
        public var grenze: Int { Swift.max(1, ChatUngelesen.max + 1 - n) }

        /// geholte Nachrichten (nach `bis`, nach Zeit sortiert) einrechnen
        public mutating func dazu(_ L: [ChatNachricht], ich: String, letzte: Int64, grenze k: Int, ohne: Set<String> = []) {
            for m in L {
                if ChatUngelesen.zaehlt(m, ab: ab, ich: ich, ohne: ohne) { n += 1 }
                if m.at > bis { bis = m.at }
            }
            if L.count >= k { n = ChatUngelesen.max + 1 }
            if L.isEmpty, letzte > bis { bis = letzte }   // nichts gefunden (z. B. gelöscht): nicht erneut fragen
            da = true
        }
    }
}
