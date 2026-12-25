import SwiftUI
import YovamoKern

// „Tippt …“ wie WhatsApp (Ferdinand 25.12.2026): Schreibt jemand im offenen Chat, steht unten im Verlauf eine fremde Blase
// mit drei hüpfenden Punkten (Web: `.ch-typ` in 08-chat.js/app.css, Aufploppen in 26-effekte.js). Gruppe: Namen klein darüber.
// Daten wie bisher: `typ.{uid}` am Chat-Dokument (höchstens alle 4 s geschrieben, gültig 7 s) – die Blase kostet kein
// zusätzliches Lesen oder Schreiben. Bewegung ohne TimelineView (Absturz AsyncRenderer 13.12.): je Punkt eine
// wiederholte Animation, bei „Bewegung reduzieren“ stehen die Punkte still.

/// Fremde Blase mit drei hüpfenden Punkten (Zipfel unten links wie die letzte Blase einer Folge)
struct TipptBlase: View {
    /// Gruppe: Namen der Schreibenden (leer = Einzelchat, keine Zeile)
    var namen: String = ""
    @Environment(\.chatAussehen) private var aussehen
    @Environment(\.accessibilityReduceMotion) private var wenigBewegung
    @State private var hoch = false

    var body: some View {
        let farbe: Color = aussehen.hintergrund.dunkel ? Color.white.opacity(0.14) : Farbe.feld
        let punkt: Color = aussehen.hintergrund.dunkel ? .white : Farbe.leise
        VStack(alignment: .leading, spacing: 2) {
            if !namen.isEmpty {
                Text(namen)
                    .font(.caption2)
                    .foregroundStyle(aussehen.hintergrund.dunkel ? Color.white.opacity(0.7) : Farbe.leise)
                    .lineLimit(1)
                    .padding(.horizontal, 6)
            }
            HStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { i in
                    Circle()
                        .fill(punkt)
                        .frame(width: 7, height: 7)
                        // wie Web @keyframes chTyp: blass unten, kurz hell 3 pt höher, nacheinander versetzt
                        .opacity(wenigBewegung ? 0.6 : (hoch ? 0.9 : 0.35))
                        .offset(y: wenigBewegung || !hoch ? 0 : -3)
                        .animation(wenigBewegung ? nil : .easeInOut(duration: 0.4).repeatForever(autoreverses: true)
                            .delay(Double(i) * 0.15), value: hoch)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(farbe, in: BlasenForm(eigen: false, zipfel: true))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { hoch = true }
        .onDisappear { hoch = false }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(namen.isEmpty ? "schreibt" : "\(namen) schreibt")
        .accessibilityIdentifier("chat-tippt")
    }
}

extension AnyTransition {
    /// Aufploppen wie Web (scale .6 → 1 vom unteren linken Rand, Feder 0,32 s); Verschwinden nur ausblenden
    static var tipptBlase: AnyTransition {
        .asymmetric(insertion: .scale(scale: 0.6, anchor: .bottomLeading).combined(with: .opacity), removal: .opacity)
    }
}
