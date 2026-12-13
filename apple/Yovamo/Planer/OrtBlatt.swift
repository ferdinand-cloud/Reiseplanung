import SwiftUI
import MapKit
import YovamoKern

/// Ort aus dem Tagesplan als Bereich von unten (Vorbild Ortskarte/Ort-Detail):
/// kleine Karte, Name, Tag und Uhrzeit, Notiz, Adresse, Fotos. × rechts. Mitreisende bewerten, setzen Uhrzeit und Notiz,
/// fügen Fotos hinzu (`OrtBearbeiten`) und haken unten ab.
struct OrtBlatt: View {
    let reise: Reise
    let ort: Ort
    let tag: String
    @Environment(\.dismiss) private var schliessen
    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @State private var meldung: String?
    @State private var teilen = false

    private var aktuell: Reise { modell?.reise ?? reise }

    /// Im Chat teilen wie `chPlaceFrom`: nur Mitreisende, nur Orte mit Lage, nie private Orte oder private Fotos
    private var teilbar: Bool {
        guard let m = modell, m.darfSchreiben, ort.hatLage, !ort.istPlatzhalter else { return false }
        let wurzel = ort.unterortVon ?? ort.id
        return !(aktuell.roh["privP"]?[wurzel]?.istWahr ?? false) && !(aktuell.roh["privP"]?[ort.id]?.istWahr ?? false)
    }

    private var chatOrt: [String: Any] {
        let r = aktuell, ich = modell?.ich ?? ""
        let b = r.bewertung(ort.id, von: ich, besitzer: modell?.personen.besitzer ?? "")
        let fotos = r.fotos(ort.id).filter { !(r.roh["privPh"]?[$0]?.istWahr ?? false) }
        return ChatTeilen.ort(name: ort.name, kategorie: ort.kategorie, breite: ort.breite ?? 0, laenge: ort.laenge ?? 0,
                              adresse: ort.adresse ?? "", reise: r.name, ortId: ort.id, reiseId: r.id,
                              bewertung: b == 0 ? nil : b, vorschau: nil, fotos: fotos)
    }

    var body: some View {
        NavigationStack {
            OrtInhalt(reise: aktuell, ort: ort, tag: tag)
                .toolbar {
                    if teilbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button { teilen = true } label: { Image(systemName: "paperplane") }
                                .accessibilityLabel("Im Chat teilen")
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(role: .close) { schliessen() }
                    }
                }
                .sheet(isPresented: $teilen) {
                    AnChatSenden(uid: modell?.ich ?? "", nachricht: ["place": chatOrt], vorschau: ort.name)
                }
                .safeAreaInset(edge: .bottom) { abhaken }
        }
        .speicherMeldung($meldung)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

extension OrtBlatt {
    /// Hauptaktion unten über die volle Breite: Abhaken (nur Mitreisende, nur eingeplante Stopps)
    @ViewBuilder var abhaken: some View {
        if let modell, modell.kannAendern, aktuell.tag(von: ort.id) != nil, ort.art != "hotel", !ort.istPlatzhalter {
            let fertig = aktuell.erledigt(ort.id)
            Group {
                if fertig {
                    Button { speichern(an: false) } label: { knopfText("Erledigt · zurücknehmen", "checkmark.circle.fill") }
                        .buttonStyle(.glass)
                } else {
                    Button { speichern(an: true) } label: { knopfText("Abhaken", "checkmark.circle") }
                        .buttonStyle(.glassProminent)
                }
            }
            .controlSize(.large)
            .padding(.horizontal, 18)
            .padding(.bottom, 8)
            .sensoryFeedback(.success, trigger: fertig) { alt, neu in !alt && neu }
        }
    }

    private func knopfText(_ t: String, _ symbol: String) -> some View {
        Label(t, systemImage: symbol)
            .font(.system(size: 16.5, weight: .semibold))
            .frame(maxWidth: .infinity)
            .frame(height: 30)
    }

    private func speichern(an: Bool) {
        guard let modell else { return }
        let id = ort.id
        Task { meldung = await modell.aendern(.erledigt(ort: id, an: an)) }
    }
}

struct OrtInhalt: View {
    let reise: Reise
    let ort: Ort
    let tag: String
    @State private var galerie: GalerieAuswahl?
    @Environment(ReiseModell.self) private var modell: ReiseModell?

    private var bearbeiter: ReiseModell? { modell.flatMap { $0.kannAendern ? $0 : nil } }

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
                if bearbeiter == nil, let n = reise.notiz(ort.id) {
                    Insel {
                        Text(n).font(.system(size: 15)).foregroundStyle(Farbe.text).padding(16)
                    }
                }
                angaben
                if let m = bearbeiter {
                    if ort.art != "hotel" && !ort.istPlatzhalter {
                        Insel {
                            HStack(spacing: 12) {
                                SymbolKreis(symbol: "eye")
                                Text("Sichtbar für").font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                                Spacer()
                                SichtbarkeitKnopf(modell: m, ort: ort.unterortVon ?? ort.id)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                        }
                    }
                    OrtBearbeiten(basis: reise, ort: ort, modell: m)
                    if ort.hatLage && ort.art != "hotel" && !ort.istPlatzhalter && ort.kategorie != "hotel" {
                        // Gemerkt/Rückblick-Thread: merkt im passenden Ziel und verknüpft den Ort (zl)
                        MerkenKnopf(ort: ort.roh, herkunft: .init(modell: m, ort: ort.unterortVon ?? ort.id)) {
                            Label("Fürs nächste Mal merken", systemImage: "bookmark")
                                .font(.system(size: 15.5, weight: .medium))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.glass)
                    }
                }
                fotos
                if let m = modell, !m.ich.isEmpty, !ort.istPlatzhalter {
                    let wurzel = ort.unterortVon ?? ort.id
                    VStack(spacing: 6) {
                        InselTitel(text: "Kommentare")
                        OrtKommentare(reise: reise.id, ort: wurzel,
                                      privat: reise.roh["privP"]?[wurzel]?.istWahr ?? false,
                                      mitreisende: m.personen.mitglieder.filter { !m.personen.beobachter.contains($0) },
                                      mitPrivatLesen: m.darfSchreiben, uid: m.ich)
                    }
                }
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
                    let item = MKMapItem(location: CLLocation(latitude: k.latitude, longitude: k.longitude), address: nil)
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
        // Öffnungszeiten (OpenStreetMap), Webseite und Telefon (Overture) wie die Ortskarte der Web-App
        if let la = ort.breite, let lo = ort.laenge, ort.art != "hotel", !ort.istPlatzhalter, ort.art != "photo" {
            OrtInfosInsel(name: ort.name, lage: Lage(breite: la, laenge: lo), tag: ortTag?.schluessel,
                          uhrzeit: reise.uhrzeit(ort.id))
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
