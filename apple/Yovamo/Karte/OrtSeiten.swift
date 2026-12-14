import SwiftUI
import YovamoKern

/// Ortskarte mit seitlichem Wischen wie Web (`26`/`14`, 02 Nr. 4): links = nächster, rechts = voriger Stopp des Tages.
/// Apple-Geste: Seiten wie in Fotos (TabView als Seitenansicht), am Rand federt es von selbst.
/// Der Inhalt jeder Seite ist das OrtBlatt des Planers, unverändert.
struct OrtSeiten: View {
    let reise: Reise
    let ort: Ort
    let tag: String
    /// anderer Stopp gezeigt (Karte wählt ihn und schiebt hin)
    let gewechselt: (String) -> Void
    @State private var aktuell: String = ""

    /// Stopps des Tages mit Lage; ist der Ort nicht darunter (Gemerkt, Suche), nur er allein
    private var seiten: [Ort] {
        let s = tag.isEmpty ? [] : reise.stopps(tag).filter { $0.breite != nil }
        return s.contains { $0.id == ort.id } ? s : [ort]
    }

    var body: some View {
        Group {
            if seiten.count > 1 {
                TabView(selection: $aktuell) {
                    ForEach(seiten) { o in
                        OrtBlatt(reise: reise, ort: o, tag: tag).tag(o.id)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            } else {
                OrtBlatt(reise: reise, ort: ort, tag: tag)
            }
        }
        .onAppear { aktuell = ort.id }
        .onChange(of: ort.id) { _, id in if aktuell != id { aktuell = id } }
        .onChange(of: aktuell) { alt, neu in
            guard !alt.isEmpty, neu != ort.id else { return }
            UISelectionFeedbackGenerator().selectionChanged()
            gewechselt(neu)
        }
    }
}
