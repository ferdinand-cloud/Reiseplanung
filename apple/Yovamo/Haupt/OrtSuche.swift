import SwiftUI
import MapKit
import YovamoKern

/// Ein Suchtreffer aus Apples Ortssuche, in den Feldern der Web-App (`places`: n, la, lo, c, addr).
nonisolated struct OrtTreffer: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let adresse: String
    let breite: Double
    let laenge: Double
    let kategorie: String

    /// Ort-Eintrag fürs Reise-JSON (gleiche Schlüssel wie gesuchte Orte der Web-App).
    var placesEintrag: [String: Any] {
        var e: [String: Any] = ["n": name, "la": breite, "lo": laenge, "c": kategorie]
        if !adresse.isEmpty { e["addr"] = adresse }
        return e
    }
}

/// Gemeinsamer Such-Baustein (Haupt-Thread). Nutzung:
/// `OrtSucheAnsicht(umgebung: region) { treffer in … }` – z. B. in einem Sheet.
/// Apples Suche ist für Apps mit MapKit frei nutzbar (kein Photon/Nominatim nötig).
@Observable
final class OrtSucheModell {
    var text = ""
    private(set) var treffer: [OrtTreffer] = []
    private(set) var laedt = false
    private(set) var fehler: String?
    @ObservationIgnored private var aufgabe: Task<Void, Never>?

    /// Sucht verzögert (0,3 s nach dem letzten Tippen), alte Anfragen werden abgebrochen.
    func suchen(umgebung: MKCoordinateRegion?) {
        aufgabe?.cancel()
        let frage = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard frage.count >= 2 else { treffer = []; fehler = nil; return }
        aufgabe = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await self?.ausfuehren(frage, umgebung: umgebung)
        }
    }

    private func ausfuehren(_ frage: String, umgebung: MKCoordinateRegion?) async {
        let anfrage = MKLocalSearch.Request()
        anfrage.naturalLanguageQuery = frage
        anfrage.resultTypes = [.pointOfInterest, .address]
        if let umgebung { anfrage.region = umgebung }
        laedt = true
        defer { laedt = false }
        do {
            let antwort = try await MKLocalSearch(request: anfrage).start()
            guard !Task.isCancelled else { return }
            treffer = antwort.mapItems.prefix(25).map(Self.treffer(aus:))
            fehler = treffer.isEmpty ? "Nichts gefunden" : nil
        } catch {
            guard !Task.isCancelled else { return }
            treffer = []
            fehler = "Nichts gefunden"
        }
    }

    static func treffer(aus item: MKMapItem) -> OrtTreffer {
        let k = item.location.coordinate
        let adresse = item.address?.shortAddress ?? item.address?.fullAddress ?? ""
        let name = item.name ?? adresse
        return OrtTreffer(id: "\(name)|\(k.latitude)|\(k.longitude)", name: name, adresse: adresse,
                          breite: k.latitude, laenge: k.longitude,
                          kategorie: OrtKategorie.ausApple(item.pointOfInterestCategory?.rawValue))
    }
}

struct OrtSucheAnsicht: View {
    var titel = "Ort suchen"
    var umgebung: MKCoordinateRegion?
    let gewaehlt: (OrtTreffer) -> Void
    @State private var modell = OrtSucheModell()
    @Environment(\.dismiss) private var schliessen
    @FocusState private var fokus: Bool

    var body: some View {
        NavigationStack {
            List {
                ForEach(modell.treffer) { t in
                    Button {
                        gewaehlt(t)
                        schliessen()
                    } label: {
                        OrtTrefferZeile(treffer: t)
                    }
                }
            }
            .overlay {
                if modell.laedt && modell.treffer.isEmpty {
                    ProgressView()
                } else if let f = modell.fehler {
                    ContentUnavailableView(f, systemImage: "magnifyingglass")
                }
            }
            .searchable(text: $modell.text, placement: .navigationBarDrawer(displayMode: .always), prompt: "Ort, Adresse, Café …")
            .searchFocused($fokus)
            .onChange(of: modell.text) { modell.suchen(umgebung: umgebung) }
            .onAppear { fokus = true }
            .navigationTitle(titel)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }
                    .tint(Farbe.text)
                        .tint(Farbe.text)
                }
            }
        }
    }
}

/// Zeile eines Suchtreffers: graues Kategorie-Symbol, Name, Adresse
struct OrtTrefferZeile: View {
    let treffer: OrtTreffer
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: Kategorie.symbol(treffer.kategorie))
                .foregroundStyle(Farbe.leise)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(treffer.name).foregroundStyle(Farbe.text)
                if !treffer.adresse.isEmpty {
                    Text(treffer.adresse).font(.footnote).foregroundStyle(Farbe.leise).lineLimit(1)
                }
            }
        }
    }
}
