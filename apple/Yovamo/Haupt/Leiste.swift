import SwiftUI
import UIKit

/// Eigene Glas-Leiste unten wie die Web-App (22-leiste-unten.js, Variante 1 „Kleine Kapsel“):
/// alle Hauptseiten als Symbole in einer Liquid-Glass-Kapsel. Die System-TabView zeigt auf dem iPhone
/// höchstens 5 Plätze inkl. Suche (sonst „Mehr“) – Ferdinand 13.12.2026: alle Reiter wie in der Web-App.
@Observable
final class LeisteModell {
    /// Seiten, die die Leiste gerade ausblenden (Chat-Gespräch, Vollbild …), per `.ohneLeiste()`
    private(set) var verbergen: Set<String> = []
    private(set) var tastatur = false
    /// Klein beim Scrollen nach unten (Web: body.nbsm, scale .8 von der Unterkante)
    var klein = false

    var sichtbar: Bool { verbergen.isEmpty && !tastatur }

    @ObservationIgnored nonisolated(unsafe) private var beobachter: [NSObjectProtocol] = []

    init() {
        let nc = NotificationCenter.default
        beobachter = [
            nc.addObserver(forName: UIResponder.keyboardWillShowNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.tastatur = true }
            },
            nc.addObserver(forName: UIResponder.keyboardWillHideNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.tastatur = false }
            },
        ]
    }

    deinit { beobachter.forEach { NotificationCenter.default.removeObserver($0) } }

    func verberge(_ id: String, _ an: Bool) {
        if an { verbergen.insert(id) } else { verbergen.remove(id) }
    }
}

extension View {
    /// Blendet die Leiste aus, solange diese Ansicht zu sehen ist (z. B. Chat-Gespräch, Vollbildseiten).
    func ohneLeiste() -> some View { modifier(OhneLeiste()) }

    /// Meldet Scrollen an die Leiste: nach unten → klein, nach oben → groß (Web: Scroll-Listener, nbsm).
    func leisteScrollen() -> some View { modifier(LeisteScrollen()) }
}

private struct OhneLeiste: ViewModifier {
    @Environment(LeisteModell.self) private var leiste
    @State private var id = UUID().uuidString
    func body(content: Content) -> some View {
        content
            .onAppear { leiste.verberge(id, true) }
            .onDisappear { leiste.verberge(id, false) }
    }
}

private struct LeisteScrollen: ViewModifier {
    @Environment(LeisteModell.self) private var leiste
    func body(content: Content) -> some View {
        content.onScrollGeometryChange(for: CGFloat.self) { @Sendable g in
            g.contentOffset.y + g.contentInsets.top
        } action: { alt, neu in
            if neu <= 4 { leiste.klein = false }
            else if neu - alt > 6 { leiste.klein = true }
            else if alt - neu > 6 { leiste.klein = false }
        }
    }
}

nonisolated struct LeisteKnopf: Identifiable, Sendable {
    let id: Hauptseiten.Reiter
    let titel: String
    let symbol: String
    let symbolGewaehlt: String
    var zahl: Int = 0
}

struct GlasLeiste: View {
    let knoepfe: [LeisteKnopf]
    @Binding var reiter: Hauptseiten.Reiter
    let erneut: (Hauptseiten.Reiter) -> Void
    @Environment(LeisteModell.self) private var leiste
    @Namespace private var glas

    var body: some View {
        GlassEffectContainer {
            HStack(spacing: 0) {
                ForEach(knoepfe) { k in
                    Button {
                        if reiter == k.id { erneut(k.id) } else { reiter = k.id }
                        leiste.klein = false
                    } label: {
                        Image(systemName: reiter == k.id ? k.symbolGewaehlt : k.symbol)
                            .font(.system(size: 19, weight: .regular))
                            .foregroundStyle(reiter == k.id ? Farbe.akzent : Farbe.text)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .overlay(alignment: .topTrailing) {
                                if k.zahl > 0 {
                                    Text(k.zahl > 99 ? "99+" : "\(k.zahl)")
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundStyle(.white)
                                        .padding(.horizontal, 4)
                                        .frame(minWidth: 16, minHeight: 16)
                                        .background(Farbe.akzent, in: Capsule())
                                        .offset(x: -6, y: 2)
                                }
                            }
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(k.titel)
                    .accessibilityAddTraits(reiter == k.id ? .isSelected : [])
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .glassEffect(.regular.interactive(), in: Capsule())
        }
        .frame(maxWidth: 440)
        .padding(.horizontal, 16)
        .scaleEffect(leiste.klein ? 0.8 : 1, anchor: .bottom)
        // Web: klein/groß nur per Skalierung von der Unterkante, 0,3 s ruhig (BEWEGUNG.md Block 6 Nr. 7)
        .animation(.easeInOut(duration: 0.3), value: leiste.klein)
    }
}
