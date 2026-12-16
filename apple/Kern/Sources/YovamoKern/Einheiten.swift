import Foundation

/// Einstellung „Entfernungen“ (Einstellungen › App und Karte, Web `rp-unit`/`miles()`/`fmtDist`):
/// Kilometer oder Meilen, nur auf diesem Gerät. Zuständig: Fotos/Profil-Thread (16.12.2026).
public enum Einheiten {
    public static let schluessel = "app.einheit"
    /// true = Meilen (gespeicherter Wert "mi")
    public static var meilen: Bool { UserDefaults.standard.string(forKey: schluessel) == "mi" }
    public static func setzen(meilen: Bool) { UserDefaults.standard.set(meilen ? "mi" : "", forKey: schluessel) }

    /// wie `fmtDist` im Meilen-Zweig: unter 0,1 mi in Fuß (auf 10 gerundet), sonst „1,2 mi“ / „35 mi“
    public static func meilenText(_ m: Double) -> String {
        let mi = m / 1609.344
        if mi < 0.1 { return "\(Int((m * 3.28084 / 10).rounded()) * 10) ft" }
        return String(format: mi < 10 ? "%.1f" : "%.0f", mi).replacingOccurrences(of: ".", with: ",") + " mi"
    }
}
