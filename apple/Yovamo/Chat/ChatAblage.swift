import Foundation
import FirebaseFirestore

// Zuständig: Thread „Chats lokal speichern, Reisefotos zentral“ (Speicherkonzept, Ferdinand 17.12.2026).
// Chat wie WhatsApp: jede Nachricht, die das iPhone einmal gesehen hat, bleibt dauerhaft auf dem Gerät – auch wenn der
// Server sie später löscht (geplanter 30-Tage-Puffer, erst nach dem Wechsel auf TestFlight). Der Firestore-Speicher reicht
// dafür nicht: er spiegelt Löschungen des Servers und räumt nach Größe auf.
// Ablage: Application Support/chats/{cid}.json = {"v": 1, "m": {nachrichtId: felder}} – NICHT Caches (übersteht
// App-Updates, iOS räumt dort nie auf) und NICHT vom Backup ausgenommen (landet im normalen iPhone-iCloud-Backup).
// Felder bleiben im Firestore-Format (wie die Web-App sie schreibt), Zeitstempel als ms.

nonisolated enum ChatAblage {
    private static let sperre = NSLock()

    static var ordner: URL {
        let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("chats", isDirectory: true)
        if !FileManager.default.fileExists(atPath: u.path) {
            try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        }
        return u
    }

    static func datei(_ cid: String) -> URL {
        let name = cid.map { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" ? $0 : "_" }
        return ordner.appendingPathComponent(String(name) + ".json")
    }

    /// Alle gespeicherten Nachrichten eines Chats (id → Felder)
    static func lesen(_ cid: String) -> [String: [String: Any]] {
        sperre.lock(); defer { sperre.unlock() }
        guard let d = try? Data(contentsOf: datei(cid)),
              let j = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
              let m = j["m"] as? [String: [String: Any]] else { return [:] }
        return m
    }

    /// Schreibt die Nachrichten (vorher mit `jsonSicher` umgewandelt) als Ganzes
    static func schreiben(_ cid: String, daten: Data) {
        sperre.lock(); defer { sperre.unlock() }
        try? daten.write(to: datei(cid), options: .atomic)
    }

    /// Belegter Platz aller Chats in Bytes (Einstellungen › Offline und Speicher)
    static func groesse() -> Int64 {
        let liste = (try? FileManager.default.contentsOfDirectory(at: ordner, includingPropertiesForKeys: [.totalFileAllocatedSizeKey])) ?? []
        return liste.reduce(0) { $0 + Int64((try? $1.resourceValues(forKeys: [.totalFileAllocatedSizeKey]).totalFileAllocatedSize) ?? 0) }
    }

    /// Firestore-Werte JSON-fähig machen (Zeitstempel → ms, Unbekanntes weglassen)
    static func jsonSicher(_ v: Any) -> Any? {
        switch v {
        case let s as String: return s
        case let n as NSNumber: return n
        case let t as Timestamp: return Int64(t.dateValue().timeIntervalSince1970 * 1000)
        case let d as Date: return Int64(d.timeIntervalSince1970 * 1000)
        case let a as [Any]: return a.compactMap { jsonSicher($0) }
        case let k as [String: Any]:
            var o: [String: Any] = [:]
            for (s, w) in k { if let x = jsonSicher(w) { o[s] = x } }
            return o
        case let g as GeoPoint: return ["la": g.latitude, "lo": g.longitude]
        default: return nil
        }
    }

    static func felderSicher(_ d: [String: Any]) -> [String: Any] {
        (jsonSicher(d) as? [String: Any]) ?? [:]
    }
}
