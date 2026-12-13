import SwiftUI
import MapKit
import YovamoKern

/// Ort aus dem Tagesplan als Bereich von unten (Vorbild Ortskarte/Ort-Detail, nur lesen):
/// kleine Karte, Name, Tag und Uhrzeit, Notiz, Adresse, Fotos. × rechts.
struct OrtBlatt: View {
    let reise: Reise
    let ort: Ort
    let tag: String
    @Environment(\.dismiss) private var schliessen

    var body: some View {
        NavigationStack {
            OrtInhalt(reise: reise, ort: ort, tag: tag)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(role: .close) { schliessen() }
                    }
                }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

struct OrtInhalt: View {
    let reise: Reise
    let ort: Ort
    let tag: String
    @State private var galerie: GalerieAuswahl?

    private var koordinate: CLLocationCoordinate2D? {
        guard let la = ort.breite, let lo = ort.laenge else { return nil }
        return CLLocationCoordinate2D(latitude: la, longitude: lo)
    }

    private var ortTag: Tag? {
        let k = reise.tag(von: ort.id) ?? tag
        return reise.tage.first { $0.schluessel == k && reise.tag(von: ort.id) != nil }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if let k = koordinate {
                    Map(initialPosition: .region(MKCoordinateRegion(center: k, latitudinalMeters: 900, longitudinalMeters: 900)),
                        interactionModes: []) {
                        Marker(ort.name, systemImage: Kategorie.symbol(ort), coordinate: k)
                            .tint(ortTag.map { Farbe.tag($0.nummer) } ?? Farbe.leise)
                    }
                    .frame(height: 150)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .allowsHitTesting(false)
                }
                kopf
                if let n = reise.notiz(ort.id) {
                    Insel {
                        Text(n).font(.system(size: 15)).foregroundStyle(Farbe.text).padding(16)
                    }
                }
                angaben
                fotos
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
        .navigationTitle(ort.name)
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $galerie) { g in FotoGalerie(reise: reise.id, fotos: g.fotos, aktuell: g.start, texte: reise.fotoTexte) }
    }

    private var kopf: some View {
        HStack(spacing: 12) {
            if let t = ortTag {
                TagKreis(nummer: t.nummer, groesse: 36, erledigt: reise.erledigt(ort.id))
            } else {
                SymbolKreis(symbol: Kategorie.symbol(ort), groesse: 36)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(ort.name.isEmpty ? "Ohne Namen" : ort.name)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(Farbe.text)
                Text(zeile)
                    .font(.system(size: 13.5))
                    .foregroundStyle(Farbe.leise)
            }
            Spacer()
        }
        .padding(.horizontal, 4)
    }

    private var zeile: String {
        var t: [String] = []
        if let k = KategorieName.text(ort) { t.append(k) }
        if let d = ortTag { t.append("Tag \(d.nummer) · \(Datum.kurz(d.schluessel))") } else { t.append("Gemerkt") }
        if let u = reise.uhrzeit(ort.id) { t.append(u) }
        if reise.erledigt(ort.id) { t.append("Erledigt") }
        return t.joined(separator: " · ")
    }

    @ViewBuilder private var angaben: some View {
        if let a = ort.adresse {
            Insel {
                Button {
                    guard let k = koordinate else { return }
                    let item = MKMapItem(placemark: MKPlacemark(coordinate: k))
                    item.name = ort.name
                    _ = item.openInMaps()
                } label: {
                    InselZeile(titel: a, unter: koordinate == nil ? nil : "In Apple Karten zeigen", pfeil: koordinate != nil) {
                        SymbolKreis(symbol: "mappin.and.ellipse")
                    }
                }
                .buttonStyle(.plain)
                .disabled(koordinate == nil)
            }
        }
    }

    @ViewBuilder private var fotos: some View {
        let f = reise.fotos(ort.id)
        if !f.isEmpty {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 4)], spacing: 4) {
                ForEach(f, id: \.self) { x in
                    Button { galerie = GalerieAuswahl(fotos: f, start: x) } label: {
                        FotoKachel(reise: reise.id, foto: x, kante: 110)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}
