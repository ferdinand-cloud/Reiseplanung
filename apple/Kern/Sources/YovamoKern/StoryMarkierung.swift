import Foundation

/// Markierte einer neuen Story (Ferdinand 25.12.2026, wie Instagram): Ein @Sticker auf dem Foto ist eine Markierung.
/// Er steht deshalb auch in „Personen markieren“, bekommt die Mitteilung und sieht die Story. Umgekehrt nimmt Abwählen im Menü
/// den Sticker vom Foto. Wird nur der Sticker gelöscht, bleibt markiert, wer zusätzlich im Menü gewählt wurde.
public enum StoryMarkierung {
    /// Grenze der Firestore-Regeln (`tg` ≤ 20)
    public static let hoechstens = 20

    /// jede Person einmal, Sticker zuerst (stehen sichtbar auf dem Foto und dürfen an der Grenze nicht herausfallen)
    public static func alle(sticker: [String], menue: Set<String>) -> [String] {
        var gesehen = Set<String>()
        return (sticker + menue.sorted()).filter { gesehen.insert($0).inserted }
    }

    /// Nach dem Schließen des Menüs: neue Menü-Auswahl und die Personen, deren Sticker vom Foto müssen.
    /// Wer nur über seinen Sticker angehakt war, wird dadurch nicht zur Menü-Auswahl.
    public static func nachWahl(_ wahl: Set<String>, sticker: [String], menue: Set<String>) -> (menue: Set<String>, stickerWeg: Set<String>) {
        let s = Set(sticker)
        return (menue.intersection(wahl).union(wahl.subtracting(s)), s.subtracting(wahl))
    }
}
