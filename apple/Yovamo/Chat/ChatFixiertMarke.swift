import SwiftUI

// Fixierte Nachricht im Verlauf erkennbar (Ferdinand 19.12.2026: „dezent mit dem Stecknadelsymbol“, wie WhatsApp):
// kleine Stecknadel vor der Uhrzeit in der Blase. Die Zeile setzt `nachrichtFixiert` (NachrichtZeile), alle Uhrzeit-Stellen
// (Text, Foto, Sprache, Karte) lesen es – so muss kein Blasen-Baustein einen neuen Parameter bekommen.
// Web: `chBt` in 08-chat.js (Klasse .ch-btpin).

extension EnvironmentValues {
    /// Die Nachricht dieser Zeile ist oben im Chat fixiert
    @Entry var nachrichtFixiert = false
}

enum FixiertMarke {
    /// Uhrzeit, bei fixierter Nachricht mit feiner Stecknadel davor (gleiches Symbol wie die Leiste „Fixiert“ oben)
    static func zeit(_ zeit: String, fixiert: Bool) -> Text {
        guard fixiert, !zeit.isEmpty else { return Text(zeit) }
        return Text("\(Text(Image(systemName: "pin")).font(.system(size: 9, weight: .regular)))\u{2009}\(zeit)")
    }
}
