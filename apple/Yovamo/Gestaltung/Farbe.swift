import SwiftUI
import UIKit

/// Designsprache „Helles Glas, Pastell-Tage“ (gewählt 07.12.2026), Werte wie src/app.css (letzte Schicht).
/// Akzent nur für: gewählter Knopf, Haken, Zähler-Punkte, eine Hauptaktion je Bereich.
/// nonisolated: UIKit/SwiftUI lösen dynamische Farben auch im Hintergrund auf (com.apple.SwiftUI.AsyncRenderer).
/// Mit dem MainActor-Standard stürzte die App dort ab (_dispatch_assert_queue_fail, 13.12.2026).
nonisolated enum Farbe {
    static let text = dyn(hell: 0x1C1C1E, dunkel: 0xF2F2F7)
    static let leise = dyn(hell: 0x7E8088, dunkel: 0x98989F)
    /// Akzent „Logo dunkel“ (Ferdinand 19.12.2026, gleicher Ton wie das Logo, dunkler); dunkel aufgehellt
    static let akzentHex: (hell: UInt32, dunkel: UInt32) = (0x467B95, 0x86B4CB)
    static let akzent = dyn(hell: akzentHex.hell, dunkel: akzentHex.dunkel)
    /// Schrift/Symbol auf gefülltem Akzent: hell weiß, dunkel fast schwarz (der helle Ton trägt keine weiße Schrift)
    static let aufAkzent = dyn(hell: 0xFFFFFF, dunkel: 0x10151F)
    /// Gelesen-Häkchen in der eigenen Chat-Blase (Akzent): hell hellblau, dunkel tiefblau (die Blase ist dort hell; 4,6:1, klar blau neben den dunklen Häkchen)
    static let hakenAufAkzent = dyn(hell: 0xA6E1FF, dunkel: 0x003C8F)
    /// Verlauf einer gefüllten Akzentfläche (wie Web, abgestimmt 19.12.2026): oben Ton + 13 % Weiß, unten Ton + 13 % Schwarz
    /// (hell #5E8CA3 → #3D6B82, dunkel #96BED2 → #759DB1). Schein und Schatten legt `AkzentGlas` darüber.
    static var akzentVerlauf: LinearGradient {
        LinearGradient(colors: [dyn(hell: mische(akzentHex.hell, weiss: 0.13), dunkel: mische(akzentHex.dunkel, weiss: 0.13)),
                                dyn(hell: dunkler(akzentHex.hell, 0.87), dunkel: dunkler(akzentHex.dunkel, 0.87))],
                       startPoint: .top, endPoint: .bottom)
    }

    /// Ton mit Weiß mischen (Anteil 0…1)
    static func mische(_ hex: UInt32, weiss anteil: Double) -> UInt32 {
        kanaele(hex) { UInt32((Double($0) + (255 - Double($0)) * anteil).rounded()) }
    }
    /// Ton abdunkeln (Faktor 0…1)
    static func dunkler(_ hex: UInt32, _ faktor: Double) -> UInt32 {
        kanaele(hex) { UInt32((Double($0) * faktor).rounded()) }
    }
    private static func kanaele(_ hex: UInt32, _ f: (UInt32) -> UInt32) -> UInt32 {
        (min(255, f((hex >> 16) & 0xFF)) << 16) | (min(255, f((hex >> 8) & 0xFF)) << 8) | min(255, f(hex & 0xFF))
    }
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
