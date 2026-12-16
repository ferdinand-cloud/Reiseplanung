import SwiftUI
import YovamoKern

/// „Fahrt zeigen“ (Web `lnmenu` › `lineVshow`/`showLine`, Banner `#lineV`): eine Fahrt einer Verbindung vom Einstieg bis zum Ausstieg
/// auf der Karte, mit allen Halten; Einstieg und Ausstieg groß und beschriftet. Oben ein Banner mit × (`lineVclose`).
@MainActor @Observable
final class FahrtAnzeige {
    static let shared = FahrtAnzeige()
    var abschnitt: OEPNV.Abschnitt?

    /// Alle Halte der Fahrt in Reihenfolge
    static func halte(_ a: OEPNV.Abschnitt) -> [OEPNV.Halt] { [a.von] + a.zwischenhalte + [a.nach] }

    /// „Haltestellen“ (Bus), „Anleger“ (Fähre), sonst „Stationen“ wie `renderLineBanner`
    static func haltWort(_ a: OEPNV.Abschnitt) -> String {
        switch a.art {
        case "FERRY": return "Anleger"
        case "BUS", "COACH": return "Haltestellen"
        default: return "Stationen"
        }
    }

    static func farbe(_ a: OEPNV.Abschnitt) -> UInt32 { UInt32(a.farbe ?? "6E6E73", radix: 16) ?? 0x6E6E73 }
}

/// Banner oben (Glas wie die anderen Kapseln der Karte)
struct FahrtKapsel: View {
    let a: OEPNV.Abschnitt
    let schliessen: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            LinienKapsel(a: a)
            VStack(alignment: .leading, spacing: 1) {
                Text("\(a.von.name) → \(a.nach.name)")
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(Farbe.text)
                    .lineLimit(1)
                Text("Fahrt · \(FahrtAnzeige.halte(a).count) \(FahrtAnzeige.haltWort(a))")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Farbe.leise)
            }
            Spacer(minLength: 4)
            Button(action: schliessen) {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Farbe.text)
                    .frame(width: 30, height: 30)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Fahrt ausblenden")
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .padding(.vertical, 8)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 22))
        .padding(.horizontal, 12)
        .accessibilityElement(children: .contain)
    }
}

/// Halt der gezeigten Fahrt: weißer Punkt mit Rand in Linienfarbe; Einstieg/Ausstieg größer und beschriftet
struct FahrtHaltMarke: View {
    let farbe: Color
    let wichtig: Bool
    let name: String?

    var body: some View {
        let d: CGFloat = wichtig ? 13 : 8
        HStack(spacing: 5) {
            Color.clear.frame(width: 90, height: 1)
            Circle()
                .fill(Color.white)
                .overlay(Circle().stroke(farbe, lineWidth: wichtig ? 3.5 : 2.5))
                .frame(width: d, height: d)
            Text(name ?? "")
                .font(.system(size: 11.5, weight: wichtig ? .semibold : .regular))
                .foregroundStyle(Farbe.text)
                .shadow(color: .white, radius: 1.5)
                .lineLimit(1)
                .frame(width: 90, alignment: .leading)
        }
        .allowsHitTesting(false)
    }
}
