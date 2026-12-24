import SwiftUI
import YovamoKern

/// Vorschau ohne Firebase: `rundgang` (Ablauf von vorn, Oberflächentests), `rundgang-probe-<ziel>` (echte Seite zu einer Karte),
/// `rundgang-frei`, `rundgang-schluss`
func rundgangVorschau(_ name: String) -> AnyView? {
    guard name == "rundgang" || name.hasPrefix("rundgang-") else { return nil }
    let m = RundgangModell.shared
    let rest = name.dropFirst("rundgang".count).drop { $0 == "-" }
    if rest.isEmpty {
        m.oeffnen()
    } else if rest == "frei" {
        m.oeffnen(); m.frei()
    } else if rest == "schluss" {
        m.oeffnen(); m.stand.waehlen(.planen); m.stand.springen(Rundgang.schluss)
    } else if rest.hasPrefix("probe-"),
              let z = Rundgang.Ziel.allCases.first(where: { $0.rawValue.lowercased() == rest.dropFirst("probe-".count) }) {
        m.oeffnen()
        if z.rawValue.hasPrefix("beobachter") { m.stand.waehlen(.mitverfolgen) }
        m.ausprobieren(z)
    } else {
        return nil
    }
    return AnyView(RundgangVorschauWurzel().environment(KontoModell()))
}

/// Nach dem Schließen steht „Rundgang geschlossen“ (Oberflächentests), sonst wie in der App
private struct RundgangVorschauWurzel: View {
    @State private var m = RundgangModell.shared
    var body: some View {
        ZStack {
            Text(m.danach == .neueReise ? "Neue Reise folgt" : "Rundgang geschlossen")
            if m.offen { RundgangWurzel().zIndex(1) }
        }
    }
}
