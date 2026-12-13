import SwiftUI
import YovamoKern

/// Inhalt der Reiseseite (Vorbild `rspHTML`): Kopf mit Titelbild, Status, runde Knöpfe (Hauptaktion blau je nach Zeitpunkt),
/// Tage als Pastellkreise, „Heute“ (nur laufend), Inseln „Reise“ und „Erinnerungen“.
/// Beobachter: keine Planung, keine Unterkünfte (wie in der Web-App).
struct ReiseSeite: View {
    let kopf: ReiseKopf
    let reise: Reise
    let beobachter: Bool
    @State private var galerie: GalerieAuswahl?
    @State private var mediathek = false
    @State private var zuordnen = false
    @State private var rueckblick = false
    @State private var gemerkt = false
    @Environment(ReiseModell.self) private var modell: ReiseModell?

    private var heute: String { heuteSchluessel() }
    private var status: ReiseKopf.Status { kopf.status(heute: heute) }
    private var heuteTag: Tag? { reise.tage.first { $0.schluessel == heute } }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                TitelBild(reise: reise)
                statusZeile
                if !beobachter { knoepfe }
                if !beobachter && status != .vorbei { ZieleAngebotHinweis(reise: reise) } // Gemerkt-Thread: aus gemerkten Zielen übernehmen
                if !beobachter && NachgetragenSeite.gilt(reise, kannAendern: modell?.kannAendern == true) {
                    NachgetragenInsel(reise: reise) { zuordnen = true } // Gemerkt-Thread: Checkliste nachgetragene Reise (09m)
                }
                tage
                if status == .jetzt, let t = heuteTag { heuteInsel(t) }
                if !beobachter { reiseInsel }
                erinnerungen
                AktivitaetenInsel(reise: reise, beobachter: beobachter)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(Farbe.grund)
        .fullScreenCover(item: $galerie) { g in
            FotoGalerie(reise: reise.id, fotos: g.fotos, aktuell: g.start, texte: reise.fotoTexte)
        }
        .modifier(MediathekWennModell(modell: modell, offen: $mediathek, zuordnen: $zuordnen))
        .fullScreenCover(isPresented: $rueckblick) {
            ReiseRueckblickSeite(reise: reise, beobachter: beobachter).environment(modell)
        }
        .sheet(isPresented: $gemerkt) {
            GemerktListe(reise: reise) { _ in }.environment(modell)
        }
    }

    // MARK: Status

    private var statusZeile: some View {
        HStack(spacing: 8) {
            Circle().fill(status == .jetzt ? Farbe.akzent : Farbe.leise.opacity(0.5)).frame(width: 8, height: 8)
            Text(statusText)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Farbe.text)
            Spacer()
            if beobachter {
                Label("Beobachter", systemImage: "eye")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Farbe.leise)
            } else if kopf.mitglieder.count - kopf.beobachter.count > 1 {
                Label("\(kopf.mitglieder.count - kopf.beobachter.count) Mitreisende", systemImage: "person.2")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Farbe.leise)
            }
        }
        .padding(.horizontal, 4)
    }

    private var statusText: String {
        let n = reise.tage.count
        switch status {
        case .jetzt:
            if let t = heuteTag { return "Läuft · Tag \(t.nummer) von \(n)" }
            return "Läuft"
        case .vorbei: return "Abgeschlossen"
        case .option: return "Option · ohne Termin"
        case .geplant:
            let bis = Datum.naechte(heute, reise.start)
            if bis > 0 { return "Geplant · in \(bis) \(bis == 1 ? "Tag" : "Tagen")" }
            return "Geplant"
        }
    }

    // MARK: Runde Knöpfe

    private var knoepfe: some View {
        VStack(spacing: 12) {
        HStack(alignment: .top, spacing: 18) {
            if status == .jetzt, let t = heuteTag {
                NavigationLink(value: ReiseWeg.tag(t.schluessel)) { BeschrifteterKnopf(symbol: "list.bullet", text: "Heute", haupt: true) }
                NavigationLink(value: ReiseWeg.planer) { BeschrifteterKnopf(symbol: "calendar", text: "Planer") }
            } else if status != .vorbei {
                NavigationLink(value: ReiseWeg.planer) { BeschrifteterKnopf(symbol: "calendar", text: "Planer", haupt: true) }
            } else {
                // vorbei: Rückblick ist die Hauptaktion (Gemerkt/Rückblick-Thread: ReiseRueckblickSeite)
                Button { rueckblick = true } label: { BeschrifteterKnopf(symbol: "play.circle", text: "Rückblick", haupt: true) }
                NavigationLink(value: ReiseWeg.planer) { BeschrifteterKnopf(symbol: "calendar", text: "Planer") }
            }
            if status != .vorbei && !reise.istOption {
                NavigationLink(value: ReiseWeg.unterkuenfte) {
                    BeschrifteterKnopf(symbol: "bed.double", text: "Unterkünfte", zahl: reise.unterkunftKandidaten.count)
                }
            }
            if modell?.kannAendern == true && reise.roh["nach"]?.istWahr == true {
                // nachgetragene Reise: Fotos je Stadt zuordnen (Web `rnPhStart`)
                Button { zuordnen = true } label: { BeschrifteterKnopf(symbol: "photo.on.rectangle", text: "Fotos zuordnen") }
            } else if modell?.kannAendern == true && !reise.istOption {
                Button { mediathek = true } label: { BeschrifteterKnopf(symbol: "photo.on.rectangle", text: "Fotos") }
                    .accessibilityLabel("Fotos aus der Mediathek hinzufügen")
            }
            if status != .vorbei && modell != nil {
                Button { gemerkt = true } label: { BeschrifteterKnopf(symbol: "bookmark", text: "Gemerkt") }
            }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
        if status != .vorbei {
            AnkuendigenKnopf(reise: kopf).buttonStyle(.glass) // Teilen-Thread: Reise ankündigen / Tipps (tmAnBtn)
        }
        if status == .jetzt {
            Button { rueckblick = true } label: { Label("Rückblick bis heute", systemImage: "play.circle") }
                .buttonStyle(.glass)
        }
        }
    }

    // MARK: Tage

    @ViewBuilder private var tage: some View {
        if !reise.tage.isEmpty {
            VStack(spacing: 6) {
                InselTitel(text: "Tage")
                Insel {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 50), spacing: 6)], spacing: 10) {
                        ForEach(reise.tage) { t in
                            NavigationLink(value: ReiseWeg.tag(t.schluessel)) {
                                VStack(spacing: 4) {
                                    TagKreis(nummer: t.nummer, groesse: 34)
                                        .overlay(Circle().stroke(Farbe.text, lineWidth: t.schluessel == heute ? 2 : 0).padding(-3))
                                    Text(Datum.kurz(t.schluessel).split(separator: " ").first.map(String.init) ?? "")
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundStyle(Farbe.leise)
                                }
                                .opacity(status == .jetzt && t.schluessel < heute ? 0.55 : 1)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Tag \(t.nummer), \(Datum.kurz(t.schluessel))")
                        }
                    }
                    .padding(14)
                }
            }
        }
    }

    // MARK: Heute

    private func heuteInsel(_ t: Tag) -> some View {
        let stopps = reise.echteStopps(t.schluessel)
        let ziel = reise.planZiele.first { ($0.von ?? reise.start) <= t.schluessel && t.schluessel <= ($0.bis ?? reise.ende) }
        return NavigationLink(value: ReiseWeg.tag(t.schluessel)) {
            Insel {
                HStack(spacing: 10) {
                    TagKreis(nummer: t.nummer)
                    Text("Heute" + (ziel.map { " · \($0.name)" } ?? ""))
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundStyle(Farbe.text)
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise.opacity(0.6))
                }
                .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 8)
                if stopps.isEmpty {
                    Text("Für heute ist noch nichts geplant")
                        .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                        .padding(.horizontal, 16).padding(.bottom, 14)
                } else {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(stopps.prefix(4)) { o in
                            HStack(spacing: 10) {
                                Circle().fill(Farbe.tag(t.nummer)).frame(width: 7, height: 7)
                                Text(o.name).font(.system(size: 14.5)).foregroundStyle(Farbe.text)
                                    .strikethrough(reise.erledigt(o.id), color: Farbe.leise)
                                    .opacity(reise.erledigt(o.id) ? 0.55 : 1)
                            }
                        }
                        if stopps.count > 4 {
                            Text("+\(stopps.count - 4) weitere").font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                        }
                    }
                    .padding(.horizontal, 20).padding(.bottom, 14)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: Reise

    private var reiseInsel: some View {
        let orte = reise.orte.values.filter { $0.art != "hotel" && !$0.istPlatzhalter && $0.unterortVon == nil }.count
        let gemerkt = reise.gemerkt.count
        let nh = reise.hotels.count
        return VStack(spacing: 6) {
            InselTitel(text: "Reise")
            Insel {
                InselZeile(titel: "Orte & Gemerkt",
                           unter: orte == 0 ? "Noch keine Orte" : "\(orte) \(orte == 1 ? "Ort" : "Orte") · \(gemerkt) gemerkt",
                           pfeil: false) { SymbolKreis(symbol: "mappin") }
                if status != .vorbei && !reise.istOption {
                    InselLinie()
                    NavigationLink(value: ReiseWeg.unterkuenfte) {
                        InselZeile(titel: "Unterkünfte",
                                   unter: nh == 0 ? "Noch keine Unterkunft" : "\(nh) \(nh == 1 ? "Unterkunft" : "Unterkünfte") · \(reise.naechteGebucht) von \(reise.naechteGesamt) Nächten") {
                            SymbolKreis(symbol: "bed.double")
                        }
                    }
                    .buttonStyle(.plain)
                }
                if !reise.fluege.isEmpty {
                    InselLinie()
                    InselZeile(titel: "Flüge", unter: reise.fluege.map(\.titel).joined(separator: " · "), pfeil: false) {
                        SymbolKreis(symbol: "airplane")
                    }
                }
            }
        }
    }

    // MARK: Erinnerungen

    @ViewBuilder private var erinnerungen: some View {
        let fotos = alleFotos
        if !fotos.isEmpty {
            VStack(spacing: 6) {
                InselTitel(text: "Erinnerungen")
                Insel {
                    InselZeile(titel: "Fotos", unter: fotos.count == 1 ? "1 Foto" : "\(fotos.count) Fotos", pfeil: false) {
                        SymbolKreis(symbol: "square.grid.2x2")
                    }
                    HStack(spacing: 6) {
                        ForEach(fotos.suffix(4).reversed(), id: \.self) { f in
                            Button { galerie = GalerieAuswahl(fotos: fotos, start: f) } label: {
                                FotoKachel(reise: reise.id, foto: f, kante: 72)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 14)
                }
            }
        }
    }

    /// Fotos in Reihenfolge der Tage, dann die übrigen
    private var alleFotos: [String] {
        var gesehen = Set<String>(), r: [String] = []
        for t in reise.tage {
            for o in reise.stopps(t.schluessel) { for f in reise.fotos(o.id) where gesehen.insert(f).inserted { r.append(f) } }
        }
        for (id, _) in reise.orte.sorted(by: { $0.key < $1.key }) {
            for f in reise.fotos(id) where gesehen.insert(f).inserted { r.append(f) }
        }
        return r
    }
}

struct GalerieAuswahl: Identifiable {
    let fotos: [String]
    let start: String
    var id: String { start }
}

/// Titelbild der Reise (`cover.ph`) oder Pastellfläche mit Anfangsbuchstaben, darüber Name und Zeitraum
struct TitelBild: View {
    let reise: Reise
    @State private var bild: UIImage?

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            Rectangle()
                .fill(LinearGradient(colors: [Farbe.tag(4), Farbe.tag(2)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay {
                    if let bild {
                        Image(uiImage: bild).resizable().scaledToFill()
                    } else {
                        Text(anfang)
                            .font(.system(size: 56, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                }
                .clipped()
            LinearGradient(colors: [.clear, .black.opacity(bild == nil ? 0.15 : 0.45)], startPoint: .center, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 3) {
                Text(reise.name.isEmpty ? "Reise" : reise.name)
                    .font(.system(size: 24, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                if let z = untertitel {
                    Text(z).font(.system(size: 13.5, weight: .medium)).foregroundStyle(.white.opacity(0.9))
                }
            }
            .padding(18)
        }
        .frame(height: 200)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .task(id: reise.titelbildAnzeige) {
            guard let f = reise.titelbildAnzeige else { bild = nil; return }
            bild = await FotoLader.shared.bild(reise: reise.id, foto: f, kante: 400)
        }
        .accessibilityElement(children: .combine)
    }

    private var anfang: String {
        let w = reise.name.split(separator: " ").prefix(2).compactMap(\.first)
        return w.isEmpty ? "R" : String(w).uppercased()
    }

    private var untertitel: String? {
        var t: [String] = []
        if reise.istOption { t.append("ohne Termin") }
        else if let z = Zeitraum.text(start: reise.start, ende: reise.ende) { t.append(z) }
        if !reise.tage.isEmpty { t.append(reise.tage.count == 1 ? "1 Tag" : "\(reise.tage.count) Tage") }
        return t.isEmpty ? nil : t.joined(separator: " · ")
    }
}

/// `.mediathekImport` braucht ein Modell; ohne (z. B. Vorschau) bleibt die Seite unverändert
private struct MediathekWennModell: ViewModifier {
    let modell: ReiseModell?
    @Binding var offen: Bool
    @Binding var zuordnen: Bool
    func body(content: Content) -> some View {
        if let modell { content.mediathekImport(modell, offen: $offen).fotosZuordnen(modell, offen: $zuordnen) } else { content }
    }
}
