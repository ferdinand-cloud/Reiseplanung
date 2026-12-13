import SwiftUI
import UIKit

/// Designsprache „Helles Glas, Pastell-Tage“ (gewählt 07.12.2026), Werte wie src/app.css (letzte Schicht).
/// Akzent nur für: gewählter Knopf, Haken, Zähler-Punkte, eine Hauptaktion je Bereich.
/// nonisolated: UIKit/SwiftUI lösen dynamische Farben auch im Hintergrund auf (com.apple.SwiftUI.AsyncRenderer).
/// Mit dem MainActor-Standard stürzte die App dort ab (_dispatch_assert_queue_fail, 13.12.2026).
nonisolated enum Farbe {
    static let text = dyn(hell: 0x1C1C1E, dunkel: 0xF2F2F7)
    static let leise = dyn(hell: 0x7E8088, dunkel: 0x98989F)
    static let akzent = dyn(hell: 0x4F74B3, dunkel: 0x8BA9DD)
    static let loeschen = dyn(hell: 0xC4584F, dunkel: 0xD2706A)
    static let grund = Color(uiColor: .systemGroupedBackground)
    static let feld = Color(red: 118 / 255, green: 118 / 255, blue: 128 / 255).opacity(0.12)

    /// Tagesfarben 1–7, ab Tag 8 wiederholt (`dayColor` % 7)
    static let tageHex: [UInt32] = [0xD69189, 0x86B496, 0xD8A06C, 0x8DA4D0, 0xAC98D0, 0xD2BC70, 0xA99A8C]
    static let tage: [Color] = tageHex.map { Color(hex: $0) }
    static func tag(_ nummer: Int) -> Color { tage[((nummer - 1) % 7 + 7) % 7] }
    /// Tagesfarbe als Zahl (Karte: MapLibre-Ebenen)
    static func tagHex(_ nummer: Int) -> UInt32 { tageHex[((nummer - 1) % 7 + 7) % 7] }

    private static func dyn(hell: UInt32, dunkel: UInt32) -> Color {
        Color(uiColor: UIColor { @Sendable merkmale in
            merkmale.userInterfaceStyle == .dark ? UIColor(hex: dunkel) : UIColor(hex: hell)
        })
    }
}

extension Color {
    nonisolated init(hex: UInt32) { self.init(uiColor: UIColor(hex: hex)) }
}

extension UIColor {
    nonisolated convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}
