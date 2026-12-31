import SwiftUI

/// Gemeinsame Meldung unten (Web toast, docs/funktionen/01 › 1.11, 01 Nr. 4): Glasinsel über dem untersten Bedienstreifen,
/// links Symbol im grauen Kreis (Fehler gedämpft rot), Text bis zwei Zeilen + leise zweite Zeile, rechts eine Aktion in Blau
/// (z. B. **Rückgängig**), feiner Strich unten = Restzeit. Nach unten wischen schließt. Dauer wie Web: 5 s, mit Aktion 7 s.
/// Gebrauch: `@State var meldung: UntenMeldung?` + `.untenMeldung($meldung)`; nach Löschen/Verschieben/Einplanen
/// `meldung = UntenMeldung("„Name“ verschoben") { … zurück … }`.
struct UntenMeldung: Identifiable, Equatable {
    let id = UUID()
    var text: String
    var symbol = "checkmark"
    var fehler = false
    /// leise zweite Zeile (Web `.t-sub`)
    var unter: String?
    /// Aktion rechts (Web: eine Aktion in Blau); `rueckgaengig` ist die häufigste
    var aktionTitel: String?
    var aktion: (@MainActor () -> Void)?

    init(_ text: String, symbol: String = "checkmark", fehler: Bool = false, unter: String? = nil,
         rueckgaengig: (@MainActor () -> Void)? = nil) {
        self.text = text
        self.symbol = fehler ? "exclamationmark.triangle" : symbol
        self.fehler = fehler
        self.unter = unter
        if let rueckgaengig { aktionTitel = "Rückgängig"; aktion = rueckgaengig }
    }

    /// Meldung mit eigener Aktion („Ansehen“, „Öffnen“ …)
    init(_ text: String, symbol: String, unter: String? = nil, aktion titel: String, _ tun: @escaping @MainActor () -> Void) {
        self.text = text
        self.symbol = symbol
        self.unter = unter
        self.aktionTitel = titel
        self.aktion = tun
    }

    /// bisheriger Name (Karte, Mitteilungen)
    var rueckgaengig: (@MainActor () -> Void)? { aktionTitel == "Rückgängig" ? aktion : nil }

    /// Standzeit wie Web: 5 s, mit Aktion 7 s (Freundschafts-Meldung 7 s, Rückgängig muss erreichbar bleiben)
    var dauer: Double { aktion == nil ? 5 : 7 }

    static func == (a: UntenMeldung, b: UntenMeldung) -> Bool { a.id == b.id }
}

private struct MeldungAnzeige: ViewModifier {
    @Binding var meldung: UntenMeldung?
    var abstandUnten: CGFloat = 12

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let m = meldung {
                MeldungInsel(m: m, schliessen: { schliessen(m) })
                    .padding(.horizontal, 8)
                    .padding(.bottom, abstandUnten)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: m.id) {
                        // VoiceOver liest die Meldung vor, sie steht außerhalb des Fokus (Web: `aria-live`, 31.12.2026)
                        AccessibilityNotification.Announcement(m.text).post()
                        try? await Task.sleep(for: .seconds(m.dauer))
                        schliessen(m)
                    }
            }
        }
        .animation(Bewegung.bereich, value: meldung)
    }

    private func schliessen(_ m: UntenMeldung) {
        if meldung?.id == m.id { withAnimation(Bewegung.bereich) { meldung = nil } }
    }
}

/// Die Insel selbst (auch für eigene Plätze nutzbar)
struct MeldungInsel: View {
    let m: UntenMeldung
    let schliessen: () -> Void
    @State private var zug: CGFloat = 0
    @State private var rest: CGFloat = 1

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: m.symbol)
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(m.fehler ? Farbe.loeschen : Farbe.text)
                .frame(width: 34, height: 34)
                .background((m.fehler ? Farbe.loeschen.opacity(0.14) : Farbe.feld), in: Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text(m.text)
                    .font(.system(size: 14.5, weight: .medium))
                    .foregroundStyle(Farbe.text)
                    .lineLimit(2)
                if let u = m.unter, !u.isEmpty {
                    Text(u).font(.system(size: 12.5)).foregroundStyle(Farbe.leise).lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let t = m.aktionTitel, let a = m.aktion {
                Button(t) {
                    a()
                    schliessen()
                }
                .font(.system(size: 14.5, weight: .semibold))
                .foregroundStyle(Farbe.akzent)
                .buttonStyle(.plain)
            }
        }
        .padding(.leading, 10).padding(.trailing, 16).padding(.vertical, 10)
        .overlay(alignment: .bottomLeading) {
            // feiner Strich = Restzeit (Web .t-bar)
            GeometryReader { g in
                Capsule().fill(Farbe.leise.opacity(0.35))
                    .frame(width: g.size.width * rest, height: 2)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
            .padding(.horizontal, 18).padding(.bottom, 3)
            .allowsHitTesting(false)
        }
        .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 22))
        .offset(y: max(0, zug))
        .gesture(DragGesture(minimumDistance: 8)
            .onChanged { g in zug = g.translation.height }
            .onEnded { g in
                if g.translation.height > 30 || g.predictedEndTranslation.height > 80 { schliessen() }
                else { withAnimation(Bewegung.bereich) { zug = 0 } }
            })
        .onAppear { withAnimation(.linear(duration: m.dauer)) { rest = 0 } }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
    }
}

extension View {
    /// `abstandUnten`: Abstand über dem untersten Bedienstreifen der Seite (Web: Meldung liegt darüber, nie über der Kopfzeile)
    func untenMeldung(_ m: Binding<UntenMeldung?>, abstandUnten: CGFloat = 12) -> some View {
        modifier(MeldungAnzeige(meldung: m, abstandUnten: abstandUnten))
    }
}
