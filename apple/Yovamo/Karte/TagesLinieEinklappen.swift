import SwiftUI
import YovamoKern

// Tagesleiste nach links einklappen (Ferdinand 20.12.2026, Entwurf C „Punktlinie“, Bilder Projektdateien tagesleiste-einklappen/).
// Web: 24-karte-v1.js kvMiniSet/KVSW. Regeln: docs/BEWEGUNG.md Block 9, Rechnung im Kern (TagesleisteEinklappen).

/// Eingeklappte Tageslinie: 18 pt schmale Glaslinie am linken Rand, ein Punkt je Stopp, darunter der Ausklapp-Pfeil
struct TagesPunktlinie: View {
    let reise: Reise
    let tag: Tag
    let ausklappen: () -> Void

    var body: some View {
        let alle = reise.stopps(tag.schluessel)
        let nx: String? = tag.schluessel == heuteSchluessel() ? alle.first { !reise.erledigt($0.id) && !$0.istPlatzhalter }?.id : nil
        let punkte = TagesleisteEinklappen.punkte(
            ids: alle.map(\.id),
            erledigt: Set(alle.filter { reise.erledigt($0.id) }.map(\.id)),
            platzhalter: Set(alle.filter(\.istPlatzhalter).map(\.id)),
            naechster: nx)
        let farbe = Farbe.tag(tag.nummer)
        Button(action: ausklappen) {
            VStack(spacing: 5) {
                ForEach(Array(punkte.enumerated()), id: \.offset) { _, p in
                    punkt(p, farbe: farbe)
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Farbe.leise)
                    .padding(.top, 1)
            }
            .padding(.top, 8).padding(.bottom, 7)
            .frame(width: 18)
            .glassEffect(.regular, in: Capsule())
            // Tippziel unsichtbar auf 44 pt vergrößert
            .padding(.trailing, 26).padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("tagesleiste-punktlinie")
        .accessibilityLabel("Tagesleiste ausklappen")
        .accessibilityValue("\(alle.count) \(alle.count == 1 ? "Stopp" : "Stopps")")
    }

    @ViewBuilder private func punkt(_ p: TagesleisteEinklappen.Punkt, farbe: Color) -> some View {
        switch p {
        case .offen:
            Circle().fill(farbe).frame(width: 6, height: 6)
        case .erledigt:
            Circle().fill(farbe.opacity(0.35)).frame(width: 6, height: 6)
        case .platzhalter:
            Circle().strokeBorder(farbe.opacity(0.7), lineWidth: 1.2).frame(width: 6, height: 6)
        case .naechster:
            Circle().fill(farbe).frame(width: 8, height: 8)
                .padding(3)
                .overlay(Circle().strokeBorder(farbe, lineWidth: 1.5))
                .padding(.vertical, 1)
        }
    }
}

/// Sperrt Tipps auf Kreise, Stapel und „+“ während eines seitlichen Zugs und kurz danach: die Linie folgt dem Finger,
/// der Knopf darunter bleibt also unter dem Finger und zählte das Loslassen als Tipp (Wischen öffnete den kompakten Plan, 20.12.2026).
@MainActor final class WischSperre {
    var bis = Date.distantPast
    var aktiv: Bool { Date() < bis }
    func setzen() { bis = Date().addingTimeInterval(0.45) }
}

/// Hüllt die Tageslinie ein: nach links wischen klappt sie zur Punktlinie ein, Antippen oder Ziehen nach rechts klappt aus.
/// Der Zustand bleibt je Gerät gemerkt (nicht in der Vorschau der Oberflächentests, damit Tests einander nicht stören).
struct TagesLinieEinklappbar<Linie: View>: View {
    let reise: Reise
    let tag: Tag
    /// Beim Hineinziehen eines Kartenpunkts zeigt sich die ganze Linie
    var offenHalten = false
    /// Tipps der Linie fragen diese Sperre (siehe `WischSperre`)
    let sperre: WischSperre
    @ViewBuilder let linie: () -> Linie

    private static var schluessel: String { "tagesleiste-eingeklappt" }
    private static var vorschau: Bool { ProcessInfo.processInfo.arguments.contains("-vorschau") }

    @State private var eingeklappt = !TagesLinieEinklappbar.vorschau && UserDefaults.standard.bool(forKey: TagesLinieEinklappbar.schluessel)
    @GestureState(resetTransaction: Transaction(animation: .timingCurve(0.32, 0.72, 0, 1, duration: 0.3))) private var zug: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var ruhig

    private func setzen(_ an: Bool) {
        withAnimation(ruhig ? nil : .timingCurve(0.32, 0.72, 0, 1, duration: 0.3)) { eingeklappt = an }
        if !Self.vorschau { UserDefaults.standard.set(an, forKey: Self.schluessel) }
    }

    var body: some View {
        let mini = eingeklappt && !offenHalten
        ZStack(alignment: .leading) {
            if mini {
                TagesPunktlinie(reise: reise, tag: tag) { setzen(false) }
                    .padding(.leading, 6)
                    .transition(.move(edge: .leading).combined(with: .opacity))
            } else {
                linie()
                    .padding(.leading, 12)
                    .opacity(TagesleisteEinklappen.deckkraft(versatz: zug))
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }
        }
        .offset(x: zug)
        .simultaneousGesture(
            DragGesture(minimumDistance: 10)
                .updating($zug) { g, z, _ in
                    guard TagesleisteEinklappen.quer(dx: g.translation.width, dy: g.translation.height) else { z = 0; return }
                    sperre.setzen()
                    z = TagesleisteEinklappen.versatz(dx: g.translation.width, eingeklappt: mini)
                }
                .onEnded { g in
                    guard TagesleisteEinklappen.quer(dx: g.translation.width, dy: g.translation.height),
                          TagesleisteEinklappen.wechselt(dx: g.translation.width, schwung: g.predictedEndTranslation.width, eingeklappt: mini)
                    else { return }
                    sperre.setzen()
                    setzen(!mini)
                }
        )
    }
}
