import Foundation

/// Nicht gesendete Nachrichten überstehen einen Neustart (Ferdinand 25.12.2026, Messenger-Punkte 2 und 13).
/// Je Konto eine Datei mit allen Einträgen; Aufnahmen und PDFs liegen als Dateien im selben Ordner.
public struct NichtGesendet: Codable, Equatable, Sendable, Identifiable {
    public struct Ton: Codable, Equatable, Sendable {
        public let datei: String, dauer: Double, welle: String
        public init(datei: String, dauer: Double, welle: String) { self.datei = datei; self.dauer = dauer; self.welle = welle }
    }
    public struct Pdf: Codable, Equatable, Sendable {
        public let datei: String, name: String
        public init(datei: String, name: String) { self.datei = datei; self.name = name }
    }
    /// fertige Nachricht (Abstimmung, Ort, Kontakt, Reise …) als JSON, dazu die Zeile für die Übersicht
    public struct Roh: Codable, Equatable, Sendable {
        public let felder: Data, letzte: String, ort: String
        public init(felder: Data, letzte: String, ort: String) { self.felder = felder; self.letzte = letzte; self.ort = ort }
    }
    public let id: String
    public let cid: String
    public let text: String
    public let antwortId: String?
    public let at: Int64
    public var laeuft: Bool
    public let ton: Ton?
    public let pdf: Pdf?
    public let roh: Roh?

    public init(id: String, cid: String, text: String, antwortId: String?, at: Int64, laeuft: Bool, ton: Ton? = nil, pdf: Pdf? = nil, roh: Roh? = nil) {
        self.id = id; self.cid = cid; self.text = text; self.antwortId = antwortId; self.at = at; self.laeuft = laeuft
        self.ton = ton; self.pdf = pdf; self.roh = roh
    }

    /// Texte, Abstimmungen usw. hält Firestore selbst fest (Uhr an der Nachricht); Aufnahme und PDF lädt die App hoch
    public var brauchtDatei: Bool { ton != nil || pdf != nil }
    var datei: String? { ton?.datei ?? pdf?.datei }
}

public enum NichtGesendetAblage {
    static func liste(_ ordner: URL, konto: String) -> URL {
        ordner.appendingPathComponent(String(konto.map { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" ? $0 : "_" }) + ".json")
    }

    public static func speichern(_ e: [NichtGesendet], ordner: URL, konto: String) {
        let ziel = liste(ordner, konto: konto)
        guard !e.isEmpty else { try? FileManager.default.removeItem(at: ziel); return }
        try? FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
        guard let d = try? JSONEncoder().encode(e) else { return }
        try? d.write(to: ziel, options: .atomic)
    }

    public static func lesen(ordner: URL, konto: String) -> [NichtGesendet] {
        guard let d = try? Data(contentsOf: liste(ordner, konto: konto)) else { return [] }
        return (try? JSONDecoder().decode([NichtGesendet].self, from: d)) ?? []
    }

    /// Stand nach einem Neustart: Das Hochladen einer Aufnahme oder eines PDFs ist abgebrochen, also „Nicht gesendet“ (erneut senden).
    /// Texte bleiben „unterwegs“, bis der Server antwortet: Firestore schickt sie selbst noch ab. Ohne Datei ist nichts mehr zu senden.
    public static func nachNeustart(_ e: [NichtGesendet], ordner: URL) -> [NichtGesendet] {
        e.compactMap { x in
            guard let n = x.datei else { return x }
            guard FileManager.default.fileExists(atPath: ordner.appendingPathComponent(n).path) else { return nil }
            var y = x
            y.laeuft = false
            return y
        }
    }
}
