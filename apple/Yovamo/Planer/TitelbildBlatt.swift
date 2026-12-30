import SwiftUI
import PhotosUI
import CryptoKit
import FirebaseAuth
import FirebaseStorage
import YovamoKern

/// Titelbild der Reise wählen – Entwurf A „Eine Seite“ (Ferdinand 20.12.2026, Web `openCoverPick`/`renderCoverPick`):
/// Vorschau oben, darunter Mediathek, Fotos der Reise, Motive (Postkarte, passende Stadt zuerst), weitere Reiseziele,
/// „Ohne Bild“ (Automatisch, Buchstaben ›). Ein Tipp ändert nur die Vorschau, gespeichert wird mit „Übernehmen“.
/// Mediathek-Foto = nur Titelbild (kein Foto der Reise): Upload nach Storage `trips/<id>/titel/<sha256-32hex>`, `cover.st`.
struct TitelbildBlatt: View {
    let reise: Reise
    let waehlen: (ReiseAenderung) -> Void
    @Environment(\.dismiss) private var schliessen
    @State private var wahl: TitelWahl = .automatisch
    /// Gewähltes, noch nicht hochgeladenes Mediathek-Foto (JPEG)
    @State private var mediathek: Data?
    @State private var mediathekBild: UIImage?
    @State private var item: PhotosPickerItem?
    @State private var laedt = false
    @State private var fehler: String?
    @State private var pfad: [Ansicht] = []
    @State private var farbe = ""

    enum Ansicht: Hashable { case fotos, buchstaben }

    private var anfang: TitelWahl { reise.titelWahl }
    private var gleich: Bool { mediathek == nil && wahl == anfang }
    private var passend: String? { Titelmotive.passend(name: reise.name, ziele: reise.ziele.map(\.name)) }
    private var kuerzel: String { ReiseMenue.kuerzel(reise.name.isEmpty ? "R" : reise.name) }

    var body: some View {
        NavigationStack(path: $pfad) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    vorschau.padding(.bottom, 18)
                    mediathekZeile
                    fotosAbschnitt
                    motive
                    ohneBild
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .scrollGrundAus()
            .background(Farbe.grund)
            .navigationTitle("Titelbild")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { SchliessenKnopf { schliessen() } } }
            .hauptAktionUnten { uebernehmenKnopf }
            .navigationDestination(for: Ansicht.self) { a in
                Group {
                    switch a {
                    case .fotos: alleFotos
                    case .buchstaben: buchstabenSeite
                    }
                }
                .background(Farbe.grund)
                .hauptAktionUnten { uebernehmenKnopf }
            }
        }
        .onAppear {
            wahl = anfang
            if case .buchstaben(let c) = anfang, !c.isEmpty { farbe = c } else { farbe = standardFarbe }
        }
        .onChange(of: item) { _, neu in Task { await mediathekLaden(neu) } }
        .alert("Titelbild", isPresented: Binding(get: { fehler != nil }, set: { if !$0 { fehler = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(fehler ?? "") }
        .presentationDetents([.large])
        .blattGrund()
        .presentationDragIndicator(.visible)
    }

    // MARK: Vorschau

    /// Farbe der Reise wie `tripColor` (eigene Farbe, sonst aus der ID) als „#RRGGBB“
    private var standardFarbe: String {
        let col = reise.roh["cover"]?["col"]?.text
        return String(format: "#%06X", ReiseMenue.farbe(id: reise.id, eigene: (col?.isEmpty ?? true) ? nil : col))
    }

    /// Anzeige-Kennung der aktuellen Wahl (wie `coverSrc`), nil = Buchstaben
    private var kennung: String? {
        if mediathek != nil { return nil }
        switch wahl {
        case .buchstaben: return nil
        case .motiv(let m): return "mo:" + m
        case .speicher(let s): return s
        case .foto(let f) where reise.alleFotoIds.contains(f): return f
        default: return reise.alleFotoIds.last ?? reise.titelMotivAuto.map { "mo:" + $0 }
        }
    }

    private var vorschau: some View {
        ZStack(alignment: .bottomLeading) {
            Rectangle().fill(Color(hex: UInt32(farbe.dropFirst(), radix: 16) ?? 0x8DA4D0))
                .overlay {
                    if let b = mediathekBild {
                        Image(uiImage: b).resizable().scaledToFill()
                    } else if let k = kennung {
                        FotoFlaeche(quelle: .reise(reise: reise.id, foto: k), kante: 400)
                    } else {
                        Text(kuerzel).font(.system(size: 56, weight: .semibold)).foregroundStyle(.white.opacity(0.55))
                    }
                }
                .clipped()
            LinearGradient(colors: [.clear, .black.opacity(0.45)], startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 2) {
                Text(reise.name.isEmpty ? "Reise" : reise.name)
                    .font(.system(size: 21, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                if let z = Zeitraum.text(start: reise.start, ende: reise.ende) {
                    Text(z).font(.system(size: 13.5)).foregroundStyle(.white.opacity(0.85))
                }
            }
            .padding(16)
        }
        .frame(height: 190)
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .shadow(color: .black.opacity(0.12), radius: 12, y: 6)
        .animation(.easeOut(duration: 0.25), value: wahl)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Vorschau Titelbild")
    }

    // MARK: Abschnitte

    private var mediathekZeile: some View {
        PhotosPicker(selection: $item, matching: .images, preferredItemEncoding: .current) {
            HStack(spacing: 12) {
                Image(systemName: "photo.on.rectangle").font(.system(size: 17, weight: .light))
                    .frame(width: 36, height: 36).background(Farbe.feld, in: Circle()).foregroundStyle(Farbe.text)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Aus der Mediathek").font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                    Text(laedt ? "Wird vorbereitet …" : "Nur als Titelbild, nicht bei den Fotos der Reise")
                        .font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(1)
                }
                Spacer(minLength: 0)
                if mediathek != nil || istSpeicher {
                    haken
                } else {
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise)
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
            .contentShape(RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .disabled(laedt)
        .accessibilityLabel("Foto aus der Mediathek wählen")
    }

    @ViewBuilder private var fotosAbschnitt: some View {
        let alle = Array(reise.alleFotoIds.reversed())
        if !alle.isEmpty {
            HStack {
                ueberschrift("Fotos der Reise")
                Spacer()
                if alle.count > 12 {
                    Button("Alle \(alle.count)") { pfad.append(.fotos) }
                        .font(.system(size: 13.5, weight: .medium)).tint(Farbe.akzent)
                }
            }
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 8) {
                    ForEach(alle.prefix(12), id: \.self) { f in fotoKachel(f, kante: 92) }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .scrollClipDisabled()
        .scrollGrundAus()
            .scrollGrundAus()
        }
    }

    @ViewBuilder private var motive: some View {
        let m = passend
        let oben = (m.map { [$0] } ?? []) + Titelmotive.allgemein.map(\.id)
        HStack(alignment: .firstTextBaseline) {
            ueberschrift("Motive")
            if let m, let n = Titelmotive.motiv(m)?.name {
                Text("\(n) passt zum Reiseziel").font(.system(size: 12.5)).foregroundStyle(Farbe.leise)
            }
        }
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(oben, id: \.self) { k in motivKachel(k, gross: true) }
        }
        ueberschrift("Weitere Reiseziele")
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHStack(spacing: 8) {
                ForEach(Titelmotive.staedte.map(\.id).filter { $0 != m }, id: \.self) { k in motivKachel(k, gross: false) }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .scrollClipDisabled()
        .scrollGrundAus()
    }

    private var ohneBild: some View {
        VStack(alignment: .leading, spacing: 0) {
            ueberschrift("Ohne Bild")
            VStack(spacing: 0) {
                Button { mediathekWeg(); wahl = .automatisch } label: {
                    zeile(symbol: "arrow.triangle.2.circlepath", titel: "Automatisch", unter: reise.titelMotivAuto == nil ? "Immer das neueste Foto" : "Neuestes Foto, sonst passendes Motiv") {
                        if mediathek == nil && wahl == .automatisch { haken } else { kreis }
                    }
                }
                .buttonStyle(.plain)
                Divider().padding(.leading, 62)
                Button {
                    mediathekWeg()
                    wahl = .buchstaben(farbe: farbe)
                    pfad.append(.buchstaben)
                } label: {
                    zeile(kuerzelKreis: true, titel: "Buchstaben", unter: "\(kuerzel) auf einer Pastellfarbe") {
                        if case .buchstaben = wahl, mediathek == nil { haken } else {
                            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise)
                        }
                    }
                }
                .buttonStyle(.plain)
            }
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        }
    }

    // MARK: Unterseiten

    private var alleFotos: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 4)], spacing: 4) {
                ForEach(reise.alleFotoIds.reversed(), id: \.self) { f in fotoKachel(f, kante: 112, raster: true) }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
        .scrollGrundAus()
        .navigationTitle("Fotos der Reise")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var buchstabenSeite: some View {
        ScrollView {
            VStack(spacing: 20) {
                vorschau
                HStack(spacing: 12) {
                    ForEach(Titelmotive.farben, id: \.self) { c in
                        Button {
                            farbe = c
                            wahl = .buchstaben(farbe: c)
                        } label: {
                            Circle().fill(Color(hex: UInt32(c.dropFirst(), radix: 16) ?? 0))
                                .frame(width: 34, height: 34)
                                .overlay {
                                    if farbe.uppercased() == c {
                                        Image(systemName: "checkmark").font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                                    }
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Farbe \(c)")
                        .accessibilityAddTraits(farbe.uppercased() == c ? .isSelected : [])
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
        .scrollGrundAus()
        .navigationTitle("Buchstaben")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Bausteine

    private func ueberschrift(_ t: String) -> some View {
        Text(t).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Farbe.leise)
            .padding(.top, 20).padding(.bottom, 8).padding(.leading, 4)
    }

    private var haken: some View {
        Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(Farbe.aufAkzent)
            .frame(width: 24, height: 24).akzentFlaeche(Circle())
    }

    private var kreis: some View {
        Circle().strokeBorder(Farbe.leise.opacity(0.5), lineWidth: 1.25).frame(width: 24, height: 24)
    }

    private func zeile<R: View>(symbol: String? = nil, kuerzelKreis: Bool = false, titel: String, unter: String, @ViewBuilder rechts: () -> R) -> some View {
        HStack(spacing: 12) {
            Group {
                if kuerzelKreis {
                    Text(kuerzel).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                        .frame(width: 36, height: 36).background(Color(hex: UInt32(farbe.dropFirst(), radix: 16) ?? 0x8DA4D0), in: Circle())
                } else if let symbol {
                    Image(systemName: symbol).font(.system(size: 16, weight: .light)).foregroundStyle(Farbe.text)
                        .frame(width: 36, height: 36).background(Farbe.feld, in: Circle())
                }
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(titel).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                Text(unter).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(1)
            }
            Spacer(minLength: 0)
            rechts()
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .contentShape(Rectangle())
    }

    private func gewaehlt(_ w: TitelWahl) -> Bool { mediathek == nil && wahl == w }
    private var istSpeicher: Bool { if case .speicher = wahl { return true }; return false }

    private func fotoKachel(_ f: String, kante: CGFloat, raster: Bool = false) -> some View {
        Button {
            mediathekWeg()
            wahl = .foto(f)
        } label: {
            FotoKachel(reise: reise.id, foto: f, kante: kante)
                .overlay(alignment: .topTrailing) { if gewaehlt(.foto(f)) { haken.padding(6) } }
                .overlay { if gewaehlt(.foto(f)) { RoundedRectangle(cornerRadius: 10).strokeBorder(Farbe.akzent, lineWidth: 2.5) } }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Foto als Titelbild")
        .accessibilityAddTraits(gewaehlt(.foto(f)) ? .isSelected : [])
    }

    private func motivKachel(_ k: String, gross: Bool) -> some View {
        let on = gewaehlt(.motiv(k))
        return Button {
            mediathekWeg()
            wahl = .motiv(k)
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                Color.clear
                    .aspectRatio(1.6, contentMode: .fit)
                    .overlay { FotoFlaeche(quelle: .reise(reise: reise.id, foto: "mo:" + k), kante: gross ? 180 : 120) }
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .overlay(alignment: .topTrailing) { if on { haken.padding(6) } }
                    .overlay { if on { RoundedRectangle(cornerRadius: 12).strokeBorder(Farbe.akzent, lineWidth: 2.5) } }
                Text(Titelmotive.motiv(k)?.name ?? k).font(.system(size: 13.5, weight: .medium)).foregroundStyle(Farbe.text)
                    .padding(.leading, 2)
            }
            .frame(width: gross ? nil : 132)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Motiv \(Titelmotive.motiv(k)?.name ?? k)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var uebernehmenKnopf: some View {
        HauptAktion(titel: laedt ? "Wird hochgeladen …" : gleich ? "Ist eingestellt" : "Übernehmen") {
            Task { await uebernehmen() }
        }
        .disabled(gleich || laedt)
    }

    // MARK: Mediathek

    private func mediathekWeg() {
        mediathek = nil
        mediathekBild = nil
        item = nil
    }

    /// Foto aus der Auswahl von Apple: lange Seite 1280 px, JPEG wie Web `shrink` (unter 2 MB, Regel Storage (6))
    private func mediathekLaden(_ i: PhotosPickerItem?) async {
        guard let i else { return }
        laedt = true
        defer { laedt = false }
        guard let d = try? await i.loadTransferable(type: Data.self), let b = UIImage(data: d),
              let jpeg = StoryErstellen.jpeg(b, kante: 1280, guete: 0.8, hoechstens: 900_000) else {
            fehler = "Das Foto konnte nicht gelesen werden. Bitte ein anderes Foto wählen."
            return
        }
        mediathek = jpeg
        mediathekBild = UIImage(data: jpeg)
    }

    private func uebernehmen() async {
        guard !gleich, !laedt else { return }
        guard let jpeg = mediathek else {
            waehlen(.titelWahl(wahl))
            schliessen()
            return
        }
        guard FirebaseStart.an, let ich = Auth.auth().currentUser?.uid else {
            fehler = "Das Foto kann gerade nicht hochgeladen werden – bitte mit Internet und angemeldet erneut versuchen."
            return
        }
        laedt = true
        defer { laedt = false }
        let pfad = "trips/\(reise.id)/titel/" + SHA256.hash(data: jpeg).prefix(16).map { String(format: "%02x", $0) }.joined()
        if let f = await Self.hochladen(pfad: pfad, jpeg: jpeg, ich: ich) {
            fehler = f
            return
        }
        FotoLader.shared.vormerken(speicher: pfad, daten: jpeg)
        waehlen(.titelWahl(.speicher("st:" + pfad)))
        schliessen()
    }

    /// Außerhalb des MainActor (Storage-Typen sind nicht Sendable). Gleiche Datei schon da (gleicher Hash) = kein Fehler.
    nonisolated static func hochladen(pfad: String, jpeg: Data, ich: String) async -> String? {
        if Beispielschutz.an { return Beispielschutz.text }
        let m = StorageMetadata()
        m.contentType = "image/jpeg"
        m.customMetadata = ["by": ich]
        let ref = Storage.storage().reference(withPath: pfad)
        do {
            _ = try await ref.putDataAsync(jpeg, metadata: m)
            return nil
        } catch {
            // Regel verbietet Überschreiben: dasselbe Foto liegt schon dort → einfach verwenden
            if (try? await ref.getMetadata()) != nil { return nil }
            return "Hochladen fehlgeschlagen. Bitte später erneut versuchen."
        }
    }
}
