import Foundation

/// Wellenform der Sprachnachricht mit fester Balkenzahl (Fehler 19.12.2026, IMG_3516): vorher ein Balken je gespeichertem
/// Wert – je nach Länge 18 bis über 60 Balken, die Blase wurde unterschiedlich breit und das Absenderbild rutschte
/// über Uhrzeit und Welle. Wie WhatsApp: jede Sprachnachricht gleich breit.
public enum ChatSprachWelle {
    public static let balken = 30

    /// Werte auf `anzahl` Balken bringen: längere Wellen nehmen je Abschnitt den Höchstwert, kürzere werden gestreckt
    public static func angepasst(_ w: [Int], anzahl: Int = balken) -> [Int] {
        guard anzahl > 0 else { return [] }
        guard !w.isEmpty else { return Array(repeating: 3, count: anzahl) }
        return (0..<anzahl).map { i in
            let a = i * w.count / anzahl
            let b = min(w.count, max(a + 1, (i + 1) * w.count / anzahl))
            return w[a..<b].max() ?? 0
        }
    }

    // MARK: Tempo beim Abspielen (Web `VPTEMPO`/`vpSpdNext`)

    public static let tempi: [Double] = [1, 1.5, 2]
    /// gemerkter Wert, Unbekanntes = 1×
    public static func tempo(_ gemerkt: Double) -> Double { tempi.contains(gemerkt) ? gemerkt : 1 }
    public static func naechstesTempo(_ t: Double) -> Double {
        tempi[((tempi.firstIndex(of: t) ?? 0) + 1) % tempi.count]
    }
    public static func tempoText(_ t: Double) -> String {
        (t == t.rounded() ? String(Int(t)) : String(t).replacingOccurrences(of: ".", with: ",")) + "×"
    }
}
