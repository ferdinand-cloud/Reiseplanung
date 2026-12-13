import SwiftUI
import MapKit

/// Such-Reiter (runder Knopf der iOS-26-Leiste): Orte über Apples Suche; Tipp auf einen Treffer
/// zeigt ihn auf der Karte. Personen und Reisen kommen später dazu (LUECKEN.md).
struct SucheSeite: View {
    let gewaehlt: (OrtTreffer) -> Void
    @State private var modell = OrtSucheModell()

    var body: some View {
        NavigationStack {
            List(modell.treffer) { t in
                Button { gewaehlt(t) } label: { OrtTrefferZeile(treffer: t) }
            }
            .overlay {
                if modell.laedt && modell.treffer.isEmpty {
                    ProgressView()
                } else if let f = modell.fehler {
                    ContentUnavailableView(f, systemImage: "magnifyingglass")
                } else if modell.text.isEmpty {
                    ContentUnavailableView("Orte suchen", systemImage: "magnifyingglass",
                                           description: Text("Cafés, Sehenswürdigkeiten, Adressen – der Treffer erscheint auf der Karte."))
                }
            }
            .navigationTitle("Suche")
            .searchable(text: $modell.text, prompt: "Ort, Adresse, Café …")
            .onChange(of: modell.text) { modell.suchen(umgebung: nil) }
        }
    }
}
