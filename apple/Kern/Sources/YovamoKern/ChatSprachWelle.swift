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
}
