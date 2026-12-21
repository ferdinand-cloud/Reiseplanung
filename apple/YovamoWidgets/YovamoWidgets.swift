import SwiftUI
import WidgetKit

@main
struct YovamoWidgets: WidgetBundle {
    var body: some Widget {
        CountdownWidget()
        UnterwegsAnzeigeWidget()
    }
}

/// Farben wie `Farbe` in der App (dort hängen sie an App-Bausteinen, deshalb hier nur die nötigen)
enum WFarbe {
    static let akzent = dyn(0x467B95, 0x86B4CB)
    static let tage: [UInt32] = [0xD69189, 0x86B496, 0xD8A06C, 0x8DA4D0, 0xAC98D0, 0xD2BC70, 0xA99A8C]
    static func tag(_ n: Int) -> Color { Color(uiColor: hex(tage[((n - 1) % 7 + 7) % 7])) }
    static func hex(_ h: UInt32) -> UIColor {
        UIColor(red: CGFloat((h >> 16) & 0xFF) / 255, green: CGFloat((h >> 8) & 0xFF) / 255, blue: CGFloat(h & 0xFF) / 255, alpha: 1)
    }
    private static func dyn(_ hell: UInt32, _ dunkel: UInt32) -> Color {
        Color(uiColor: UIColor { @Sendable m in m.userInterfaceStyle == .dark ? hex(dunkel) : hex(hell) })
    }
}
