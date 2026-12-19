import Foundation

/// Fotoauswahl im Chat › Plus › Mediathek wie WhatsApp (Ferdinand 19.12.2026): Tipp wählt ein Foto mit
/// Reihenfolge-Nummer (BEWEGUNG 7 Nr. 5), noch ein Tipp wählt es ab, höchstens ein Album (ChatSenden.albumMax).
public enum ChatMediathekAuswahl {
    /// Tipp auf ein Foto: gewählt → abwählen (die Nummern dahinter rücken auf), sonst hinten anhängen, solange Platz ist
    public static func umschalten(_ gewaehlt: [String], _ kennung: String, hoechstens: Int = ChatSenden.albumMax) -> [String] {
        if gewaehlt.contains(kennung) { return gewaehlt.filter { $0 != kennung } }
        guard gewaehlt.count < hoechstens else { return gewaehlt }
        return gewaehlt + [kennung]
    }

    /// Reihenfolge-Nummer am Foto (1, 2, …), nil = nicht gewählt
    public static func nummer(_ gewaehlt: [String], _ kennung: String) -> Int? {
        gewaehlt.firstIndex(of: kennung).map { $0 + 1 }
    }

    /// Bildunterschrift aus der Auswahl: leer lässt den Text im Eingabefeld stehen (wird dann Bildunterschrift)
    public static func unterschrift(_ eingabe: String) -> String? {
        let t = eingabe.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }
}
