import SwiftUI
import FirebaseAuth
import YovamoKern

/// Gemeinsames für Reise-Rückblick, Reise-Story und nachgetragene Reise (Gemerkt/Rückblick-Thread).

/// Eigene uid; in Vorschau und Xcode-Canvas (ohne Firebase) fest „u_me“
func eigeneUid() -> String {
    if Beispielschutz.an { return BeispielNewYork.ich }
    guard FirebaseStart.an else { return "u_me" }
    return Auth.auth().currentUser?.uid ?? ""
}

/// Dunkle Fläche von Rückblick und Story (Web `#trc` #06080c)
nonisolated enum RueckblickFarbe {
    static let grund = Color(hex: 0x06080C)
    static let blau = Color(hex: 0x0A84FF)
    static let lila = Color(red: 191 / 255, green: 90 / 255, blue: 242 / 255)

    /// Farbe der Bewertung wie `RATES` (Kapsel im Rückblick)
    static func bewertung(_ code: Int) -> Color {
        switch code {
        case 1: Color(hex: 0xB8860B)
        case 2: Color(hex: 0x5E9970)
        case 6: Color(hex: 0x2E9E9A)
        case 3: Color(hex: 0x007AFF)
        case 4: Color(hex: 0x6B7785)
        case 7: Color(hex: 0xE8853A)
        case 8: Color(hex: 0xFF3B30)
        default: .gray
        }
    }
}

/// Kleine Überzeile mit leuchtendem Punkt (`.rc-kick`, `.trs-k`)
struct RueckblickKick: View {
    let text: String
    var farbe: Color = RueckblickFarbe.blau
    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(farbe).frame(width: 8, height: 8).shadow(color: farbe, radius: 6)
            Text(text.uppercased())
                .font(.system(size: 12, weight: .semibold))
                .tracking(2.2)
                .foregroundStyle(.white.opacity(0.8))
        }
    }
}

/// Zahl mit Beschriftung in einer Glaskachel (`.rc-stat`)
struct RueckblickZahl: View {
    let wert: String
    let text: String
    var gross: CGFloat = 26
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(wert).font(.system(size: gross, weight: .semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            Text(text).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.7)).lineLimit(2)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .topLeading)
        .padding(.horizontal, 12).padding(.top, 14).padding(.bottom, 12)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/// Lieblingsort als Glaszeile (`.trc-fav`): Bild, Name, Kategorie, Bewertung als farbige Kapsel
struct RueckblickLieblingZeile: View {
    let reiseId: String
    let ort: Ort
    let stufe: Int
    let foto: String?
    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let foto { FotoFlaeche(quelle: .reise(reise: reiseId, foto: foto), kante: 46) }
                else { Image(systemName: Kategorie.symbol(ort)).fein(18).foregroundStyle(.white.opacity(0.8)) }
            }
            .frame(width: 46, height: 46)
            .background(Color(hex: 0x8E8E93).opacity(0.55))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(ort.name).font(.system(size: 15, weight: .semibold)).lineLimit(1)
                Text(Kategorie.name(ort.kategorie))
                    .font(.system(size: 12)).foregroundStyle(.white.opacity(0.6)).lineLimit(1)
            }
            Spacer(minLength: 6)
            if let n = Bewertung.name(stufe) {
                Text(n).font(.system(size: 11, weight: .semibold)).foregroundStyle(.white)
                    .padding(.horizontal, 8).padding(.vertical, 5)
                    .background(RueckblickFarbe.bewertung(stufe), in: Capsule())
            }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12).padding(.vertical, 10)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// Hintergrund mit farbigen Lichtern (`.rc-hero::before`), unten in den dunklen Grund auslaufend
struct RueckblickLichter: View {
    var farbe: Color = RueckblickFarbe.blau
    var body: some View {
        ZStack {
            RueckblickFarbe.grund
            RadialGradient(colors: [farbe.opacity(0.55), .clear], center: UnitPoint(x: 0.15, y: 0.2), startRadius: 0, endRadius: 320)
            RadialGradient(colors: [RueckblickFarbe.lila.opacity(0.45), .clear], center: UnitPoint(x: 0.9, y: 0.35), startRadius: 0, endRadius: 260)
            RadialGradient(colors: [RueckblickFarbe.blau.opacity(0.35), .clear], center: UnitPoint(x: 0.6, y: 0.9), startRadius: 0, endRadius: 300)
        }
    }
}

/// Glanz über großer Schrift wie `.rc-big` (Verlauf weiß → Tagesfarbe → weiß, wandert in 6 s durch; ruhig bei „Bewegung reduzieren“)
struct RueckblickGlanz: ViewModifier {
    let farbe: Color
    @Environment(\.accessibilityReduceMotion) private var wenigBewegung

    func body(content: Content) -> some View {
        if wenigBewegung {
            content.foregroundStyle(.white)
        } else {
            TimelineView(.animation(minimumInterval: 1 / 30)) { k in
                // CSS: background-size 250 %, background-position 120 % → −120 % in 6 s
                let p = k.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 6) / 6
                let x = -1.8 + 3.6 * p
                content.foregroundStyle(LinearGradient(
                    stops: [.init(color: .white, location: 0.2), .init(color: farbe.mix(with: .white, by: 0.4), location: 0.5),
                            .init(color: .white, location: 0.8)],
                    startPoint: UnitPoint(x: x, y: 0.3), endPoint: UnitPoint(x: x + 2.5, y: 0.7)))
            }
        }
    }
}

extension View {
    func rueckblickGlanz(_ farbe: Color) -> some View { modifier(RueckblickGlanz(farbe: farbe)) }
}
