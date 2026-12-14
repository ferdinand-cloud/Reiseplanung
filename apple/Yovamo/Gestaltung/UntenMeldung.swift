import SwiftUI

/// Gemeinsame Meldung unten mit Symbol und optional **Rückgängig** (Web toast(text, undo), 01 Nr. 4).
/// Gebrauch: `@State var meldung: UntenMeldung?` + `.untenMeldung($meldung)`; nach Löschen/Verschieben/Einplanen
/// `meldung = UntenMeldung("„Name“ verschoben") { … zurück … }`.
struct UntenMeldung: Identifiable, Equatable {
    let id = UUID()
    var text: String
    var symbol = "checkmark"
    var fehler = false
    var rueckgaengig: (@MainActor () -> Void)?

    init(_ text: String, symbol: String = "checkmark", fehler: Bool = false, rueckgaengig: (@MainActor () -> Void)? = nil) {
        self.text = text
        self.symbol = fehler ? "exclamationmark.circle" : symbol
        self.fehler = fehler
        self.rueckgaengig = rueckgaengig
    }

    static func == (a: UntenMeldung, b: UntenMeldung) -> Bool { a.id == b.id }
}

private struct MeldungAnzeige: ViewModifier {
    @Binding var meldung: UntenMeldung?

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let m = meldung {
                HStack(spacing: 12) {
                    Label(m.text, systemImage: m.symbol)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(m.fehler ? Farbe.loeschen : Farbe.text)
                        .lineLimit(2)
                    if let zurueck = m.rueckgaengig {
                        Button("Rückgängig") {
                            zurueck()
                            withAnimation(Bewegung.ruhig) { meldung = nil }
                        }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Farbe.akzent)
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 10)
                .glassEffect(.regular.interactive(), in: .capsule)
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: m.id) {
                    // mit Rückgängig länger stehen lassen, damit man es noch erreicht
                    try? await Task.sleep(for: .seconds(m.rueckgaengig == nil ? 2.5 : 5))
                    if meldung?.id == m.id { withAnimation(Bewegung.ruhig) { meldung = nil } }
                }
                .accessibilityAddTraits(.isStaticText)
            }
        }
        .animation(Bewegung.bereich, value: meldung)
    }
}

extension View {
    func untenMeldung(_ m: Binding<UntenMeldung?>) -> some View { modifier(MeldungAnzeige(meldung: m)) }
}
