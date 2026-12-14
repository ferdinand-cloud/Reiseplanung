import SwiftUI
import YovamoKern

/// Geteilte Liste öffnen (Web `lkCheck`/`renderLkIn`/`lkTake`, 17-wunschliste-reise.js): Name, „Geteilt von @x · n Orte“,
/// Orte mit Kategorie, Adresse, Notiz; **Merken** (neue Liste in der Reise, nur wer schreiben darf) und **Als Ziel merken**.
/// Einstieg ohne Universal Links: Link `…#liste=…` ins Feld „Link oder Name einfügen“ (Ziele) oder in die Suche von Gemerkt
/// einfügen. Später ruft die Hauptseite bei einem geöffneten Link `ListeEmpfangen.code(in:)` auf.
struct ListeEmpfangenBlatt: View {
    let geteilt: GemerktTeilen.Geteilt
    /// Reise für „Merken“; nil = nur „Als Ziel merken“
    let modell: ReiseModell?
    var fertig: (String) -> Void = { _ in }

    @Environment(\.dismiss) private var schliessen
    @State private var laeuft = false
    @State private var meldung: String?

    private var kannMerken: Bool { modell?.kannAendern == true }

    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: geteilt.name,
                        untertitel: (geteilt.von.isEmpty ? "" : "Geteilt von @\(geteilt.von) · ") + (geteilt.orte.count == 1 ? "1 Ort" : "\(geteilt.orte.count) Orte"))
            List {
                ForEach(Array(geteilt.orte.enumerated()), id: \.offset) { _, p in
                    let c = p["c"]?.text ?? "sight"
                    HStack(spacing: 12) {
                        SymbolKreis(symbol: Kategorie.symbol(c))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(p["n"]?.text ?? "Ort").font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text).lineLimit(1)
                            let teile = [Kategorie.name(c), p["addr"]?.text ?? "", p["note"]?.text ?? ""].filter { !$0.isEmpty }
                            Text(teile.joined(separator: " · ")).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(2)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            VStack(spacing: 10) {
                if kannMerken {
                    HauptAktion(titel: laeuft ? "Wird gemerkt …" : "Merken", symbol: "bookmark") { inReise() }
                        .disabled(laeuft)
                }
                Button { alsZiel() } label: {
                    Text("Als Ziel merken").font(.system(size: 16, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 50)
                }
                .buttonStyle(.glass)
                .disabled(laeuft)
            }
            .padding(.horizontal, 16).padding(.bottom, 8)
        }
        .bereich()
        .speicherMeldung($meldung)
    }

    /// `lkTake(false)`: neue Liste mit dem Namen, Orte ohne Doppelte
    private func inReise() {
        guard let modell, let r = modell.reise else { return }
        let da = r.orte.values.map(\.roh)
        let neu = geteilt.orte.map { q -> GemerktNeu in
            var p = q.objekt ?? [:]
            if !geteilt.von.isEmpty { p["rec"] = .objekt(["by": .text(""), "name": .text(geteilt.von)]) }
            return GemerktNeu(id: ReiseBearbeiten.neueId("w"), eintrag: .objekt(p))
        }
        let n = neu.filter { x in !da.contains { GemerktZiele.gleich($0, x.eintrag) } }.count
        laeuft = true
        Task {
            defer { laeuft = false }
            if let f = await modell.aendern(.gemerkt(.listeUebernehmen(liste: ReiseBearbeiten.neueId("l"), name: geteilt.name, orte: neu))) {
                meldung = f; return
            }
            fertig("\(n) \(n == 1 ? "Ort" : "Orte") in der Liste „\(String(geteilt.name.prefix(40)))“")
            schliessen()
        }
    }

    private func alsZiel() {
        laeuft = true
        Task {
            let t = await ZieleModell.shared.listeAlsZiel(geteilt)
            laeuft = false
            fertig(t)
            schliessen()
        }
    }
}

/// Text auf einen Listen-Link prüfen; bei beschädigtem Code die Meldung der Web-App
enum ListeEmpfangen {
    enum Ergebnis { case keinLink, liste(GemerktTeilen.Geteilt), kaputt }
    static let kaputtText = "Der Link zur Liste ist unvollständig oder beschädigt."

    static func pruefen(_ text: String) -> Ergebnis {
        guard let c = GemerktTeilen.code(in: text) else { return .keinLink }
        guard let g = GemerktTeilen.lesen(c), !g.orte.isEmpty else { return .kaputt }
        return .liste(g)
    }
}

/// Identifizierbare Hülle für `.sheet(item:)`
struct ListeEmpfangenWahl: Identifiable {
    let id = UUID()
    let geteilt: GemerktTeilen.Geteilt
}

/// Kurze Erfolgsmeldung oben (wie `toast` der Web-App, Symbol Lesezeichen), verschwindet nach 2,5 s
struct GemerktHinweis: ViewModifier {
    @Binding var text: String?
    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if let t = text {
                Label(t, systemImage: "bookmark.fill")
                    .font(.system(size: 14.5, weight: .medium))
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .glassEffect(.regular, in: Capsule())
                    .padding(.top, 8).padding(.horizontal, 16)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .task(id: t) {
                        try? await Task.sleep(for: .seconds(2.5))
                        withAnimation(.smooth) { text = nil }
                    }
                    .onTapGesture { withAnimation(.smooth) { text = nil } }
            }
        }
        .animation(.smooth, value: text)
    }
}

extension View {
    func gemerktHinweis(_ text: Binding<String?>) -> some View { modifier(GemerktHinweis(text: text)) }
}
