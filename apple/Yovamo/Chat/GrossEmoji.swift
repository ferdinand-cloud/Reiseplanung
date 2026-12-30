import SwiftUI
import UIKit
import YovamoKern

// Einzelne Emojis groß und bewegt wie WhatsApp (Ferdinand 25.12.2026, Karte „A · Apple-Emoji, bewegt sich als Ganzes“):
// 1–3 Emojis ohne Blase, Uhrzeit in einer Kapsel in Blasenfarbe darunter. Bewegt sich einmal, sobald zu sehen (je Öffnen des
// Chats), und beim Antippen. Regeln/Tabellen: Kern ChatGrossEmoji; Web: 08w-chat-emoji.js; BEWEGUNG.md Block 9 Nr. 21.
// Die Bewegung läuft als CAKeyframeAnimation im Render-Server: sie rechnet nicht auf dem Hauptthread mit und
// bremst das Scrollen auch auf älteren iPhones nicht (keine TimelineView, Absturz AsyncRenderer 13.12.).

/// Welche Nachrichten sich in diesem geöffneten Chat schon bewegt haben (die Zeile entsteht beim Scrollen neu)
final class GrossEmojiGespielt {
    private var ids: Set<String> = []
    /// erst wenn der Chat hereingefahren ist
    private let ab = CACurrentMediaTime() + 0.45

    /// Wartezeit bis zum Start, nil = schon gelaufen
    func starten(_ id: String) -> Double? {
        guard ids.insert(id).inserted else { return nil }
        return max(0, ab - CACurrentMediaTime())
    }
}

extension EnvironmentValues {
    /// gesetzt vom Verlauf; ohne (Nachrichteninfo) bewegt sich nichts von selbst
    @Entry var grossEmojiGespielt: GrossEmojiGespielt?
}

struct GrossEmojiBlase: View {
    let emojis: [String]
    let nachricht: String
    let zeit: String
    let eigen: Bool
    var gesucht = false
    @Environment(\.chatAussehen) private var aussehen
    @Environment(\.grossEmojiGespielt) private var gespielt
    @Environment(\.accessibilityReduceMotion) private var wenigBewegung
    @State private var start = GrossEmojiStart()

    var body: some View {
        let hell = eigen || aussehen.hintergrund.dunkel
        VStack(alignment: eigen ? .trailing : .leading, spacing: 5) {
            Button { spielen(warten: 0) } label: {
                HStack(spacing: 4) {
                    ForEach(Array(emojis.enumerated()), id: \.offset) { i, e in
                        GrossEmojiBild(emoji: e, groesse: ChatGrossEmoji.groesse(anzahl: emojis.count), platz: i, start: start)
                            .fixedSize()
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(emojis.joined(separator: " "))
            .accessibilityIdentifier("chat-emoji-gross")
            // Uhrzeit und Häkchen wie in jeder Blase (ChatBlase.swift)
            ZeitMitHaken(zeit: zeit, farbe: eigen ? aussehen.aufEigen.opacity(0.85) : (hell ? Color.white.opacity(0.85) : Farbe.leise), gelesen: aussehen.hakenGelesen)
                .font(.caption2.monospacedDigit())
                .padding(.horizontal, 9)
                .padding(.vertical, 3)
                .background(eigen ? aussehen.blasenFarbe : (aussehen.hintergrund.dunkel ? Color.white.opacity(0.14) : Farbe.feld), in: .capsule)
                .overlay { if gesucht { Capsule().stroke(Farbe.akzent.opacity(0.55), lineWidth: 2.5) } }
                .accessibilityHidden(true)
        }
        .padding(.top, 4)
        .onScrollVisibilityChange(threshold: 0.9) { sichtbar in
            guard sichtbar, !wenigBewegung, let warten = gespielt?.starten(nachricht) else { return }
            spielen(warten: warten)
        }
    }

    private func spielen(warten: Double) {
        guard !wenigBewegung else { return }
        start = GrossEmojiStart(nummer: start.nummer + 1, warten: warten)
    }
}

/// Neue Nummer = Bewegung (noch einmal) abspielen
nonisolated struct GrossEmojiStart: Equatable {
    var nummer = 0
    var warten = 0.0
}

/// Ein Emoji als Text; Größe steht fest, bewegt wird nur `transform` seiner Ebene
struct GrossEmojiBild: UIViewRepresentable {
    let emoji: String
    let groesse: Double
    let platz: Int
    let start: GrossEmojiStart

    final class Merker { var nummer = 0 }
    func makeCoordinator() -> Merker { Merker() }

    func makeUIView(context: Context) -> UILabel {
        let l = UILabel()
        l.font = .systemFont(ofSize: groesse)
        l.text = emoji
        l.isUserInteractionEnabled = false
        l.isAccessibilityElement = false
        l.clipsToBounds = false
        return l
    }

    func updateUIView(_ l: UILabel, context: Context) {
        if l.text != emoji { l.text = emoji }
        if l.font.pointSize != CGFloat(groesse) { l.font = .systemFont(ofSize: groesse) }
        guard start.nummer != context.coordinator.nummer else { return }
        context.coordinator.nummer = start.nummer
        guard start.nummer > 0 else { return }
        let b = ChatGrossEmoji.bewegung(emoji)
        guard !b.bilder.isEmpty else { return }
        let g = l.intrinsicContentSize
        // Drehpunkt relativ zur Mitte der Ebene
        let w = Double(g.width), h = Double(g.height)
        let ox = (b.drehpunktX - 0.5) * w, oy = (b.drehpunktY - 0.5) * h
        let a = CAKeyframeAnimation(keyPath: "transform")
        a.values = b.bilder.map { f -> NSValue in
            var t = CATransform3DMakeTranslation(ox + f.x / 100 * w, oy + f.y / 100 * h, 0)
            t = CATransform3DRotate(t, f.drehung * .pi / 180, 0, 0, 1)
            t = CATransform3DScale(t, f.breite, f.hoehe, 1)
            return NSValue(caTransform3D: CATransform3DTranslate(t, -ox, -oy, 0))
        }
        a.keyTimes = b.bilder.map { NSNumber(value: $0.zeit) }
        a.timingFunctions = Array(repeating: CAMediaTimingFunction(name: .easeInEaseOut), count: b.bilder.count - 1)
        a.duration = b.dauer
        a.beginTime = l.layer.convertTime(CACurrentMediaTime(), from: nil) + start.warten + Double(platz) * ChatGrossEmoji.versatz
        l.layer.add(a, forKey: "emoji")   // gleiche Kennung: ersetzt eine laufende
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UILabel, context: Context) -> CGSize? { uiView.intrinsicContentSize }
}
