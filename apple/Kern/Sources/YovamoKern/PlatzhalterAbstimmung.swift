import Foundation

/// Abstimmung über die Alternativen eines Platzhalters im Reisechat (`slotVoteState`, 17b-platzhalter.js).
/// Der Platzhalter merkt sich die Nachricht in `vote` = {c: Chat, m: Nachricht, end?: ohne Übernahme beendet}.
public struct PlatzhalterAbstimmung: Sendable, Equatable {
    /// Ort-ID → Anzahl Stimmen
    public let stimmen: [String: Int]
    /// Alternative mit den meisten Stimmen; nil bei Gleichstand oder ohne Stimmen
    public let fuehrend: String?
    /// Abstimmung läuft noch (nicht beendet, nichts übernommen)
    public let laeuft: Bool
    /// Personen, die abgestimmt haben
    public let abgestimmt: Int
    /// Wer die Abstimmung gestartet hat (nur dieser darf `poll.end` setzen)
    public let von: String

    /// Chat und Nachricht der Abstimmung aus dem Platzhalter; nil = keine oder ohne Übernahme beendet
    public static func verweis(_ platzhalter: Ort) -> (chat: String, nachricht: String)? {
        guard let v = platzhalter.roh["vote"], let c = v["c"]?.text, let m = v["m"]?.text, !c.isEmpty, !m.isEmpty,
              !(v["end"]?.istWahr ?? false) else { return nil }
        return (c, m)
    }

    /// Stand aus dem Nachrichten-Dokument (Felder `poll`, `pv`, `from`); `gewaehlt` = Platzhalter hat schon eine Wahl
    public init?(nachricht d: [String: Any]?, alternativen: [String], gewaehlt: Bool) {
        guard let d, let u = Umfrage(d["poll"], stimmen: d["pv"]) else { return nil }
        var z: [String: Int] = [:]
        for (_, l) in u.stimmen { for k in Set(l) { z[k, default: 0] += 1 } }
        stimmen = z
        var best = 0, lead: String?, gleich = false
        for a in alternativen {
            let c = z[a] ?? 0
            if c > best { best = c; lead = a; gleich = false } else if c > 0 && c == best { gleich = true }
        }
        fuehrend = gleich ? nil : lead
        laeuft = !u.beendet && !gewaehlt
        abgestimmt = u.stimmen.count
        von = ChatFeld.text(d["from"])
    }

    /// Alternativen nach Stimmen sortiert, bei gleich vielen in der gespeicherten Reihenfolge (`slotTakeRows`)
    public func sortiert(_ ids: [String]) -> [String] {
        ids.enumerated().sorted { a, b in
            let x = stimmen[a.element] ?? 0, y = stimmen[b.element] ?? 0
            return x != y ? x > y : a.offset < b.offset
        }.map(\.element)
    }

    /// Systemzeile im Reisechat nach dem Übernehmen (`rcSlotSys({k:"slot"})`) und Vorschau `last.t`
    public static func uebernommenNotiz(ich: String, platzhalter: String, auswahl: String, at: Int64) -> (nachricht: [String: Any], letzte: String) {
        let sys: [String: Any] = ["k": "slot", "n": platzhalter, "a": auswahl]
        let t = String("„\(auswahl)“ für „\(platzhalter)“ übernommen".prefix(140))
        return (["from": ich, "t": "", "at": at, "sys": sys], t)
    }
}
