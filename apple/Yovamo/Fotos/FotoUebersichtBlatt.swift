import SwiftUI
import YovamoKern
import FirebaseFirestore

// Fotoübersicht der Reise (Reiseseite › Erinnerungen › „Fotos“, Entwurf C „Erinnerungen“, Ferdinand 21.12.2026):
// Bereich von unten im ÖPNV-Stil, fast im Vollbild. Oben die Highlights als großes Bild, darunter Tage und Orte als
// Wisch-Leisten, „Aufgenommen von“ (nur Mitreisende, gezählt ohne die Foto-Dokumente zu laden) und alle Fotos als Raster.
// Ein Tag, ein Ort oder die Highlights öffnen ihr Raster als Bereich über diesem Bereich (BEWEGUNG Block 2 Nr. 4/26),
// ein Foto die Vollbild-Galerie. Hauptaktion „Fotos hinzufügen“ unten.

/// Ausschnitt der Fotos (ein Tag, ein Ort, Highlights) für das Raster über der Übersicht
struct FotoGruppe: Identifiable {
    let id: String
    let titel: String
    let fotos: [String]
    /// Tagesnummer für den Pastellkreis im Kopf (nur bei Tagen)
    var tag: Int? = nil
}

struct FotoUebersichtBlatt: View {
    let reise: Reise
    let beobachter: Bool
    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @State private var galerie: GalerieAuswahl?
    @State private var gruppe: FotoGruppe?
    @State private var mediathek = false
    @State private var zuordnen = false
    /// Fotos je Mitreisendem (`photos` mit `by`), nur gezählt
    @State private var zahlen: [String: Int] = [:]

    private var ich: String { modell?.ich ?? "" }
    private var hinzufuegen: Bool { modell?.kannAendern == true && !reise.istOption && !beobachter }
    private var nachgetragen: Bool { reise.roh["nach"]?.istWahr == true }
    /// wer mitreist (ohne Beobachter), ich zuerst
    private var reisende: [String] {
        guard let p = modell?.personen, !beobachter else { return [] }
        let alle = p.mitglieder.filter { !p.beobachter.contains($0) }
        return alle.filter { $0 == ich } + alle.filter { $0 != ich }
    }

    var body: some View {
        let u = FotoUebersicht(reise: reise, ich: ich, besitzer: modell?.personen.besitzer ?? "")
        VStack(spacing: 0) {
            BereichKopf(titel: "Fotos", untertitel: "\(reise.name.isEmpty ? "Reise" : reise.name) · \(FotoUebersicht.anzahl(u.alle.count))")
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if u.alle.isEmpty {
                        Text("Noch keine Fotos")
                            .foregroundStyle(Farbe.leise)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 48)
                    } else {
                        if !u.highlights.isEmpty { highlights(u.highlights) }
                        if !u.tage.isEmpty { tage(u.tage) }
                        if !u.orte.isEmpty { orte(u.orte) }
                        aufgenommen
                        alleFotos(u.alle)
                    }
                }
                .padding(.top, 2)
                .padding(.bottom, 16)
            }
            .weicheKante()
        }
        .hauptAktionUnten {
            if hinzufuegen {
                HauptAktion(titel: nachgetragen ? "Fotos zuordnen" : "Fotos hinzufügen", symbol: "plus") {
                    if nachgetragen { zuordnen = true } else { mediathek = true }
                }
                .accessibilityIdentifier("fotosHinzufuegen")
            }
        }
        .bereich(nurHoch: true)
        .task(id: reisende) { await zaehlen() }
        .fullScreenCover(item: $galerie) { g in
            FotoGalerie(reise: reise.id, fotos: g.fotos, aktuell: g.start, texte: reise.fotoTexte)
        }
        .sheet(item: $gruppe) { g in
            FotoGruppeBlatt(reise: reise, gruppe: g)
        }
        .modifier(FotosHinzuWege(modell: modell, offen: $mediathek, zuordnen: $zuordnen))
    }

    // MARK: Highlights

    /// Großes Bild links, zwei kleine rechts; öffnet das Raster der Highlights
    private func highlights(_ fotos: [String]) -> some View {
        Button {
            gruppe = FotoGruppe(id: "highlights", titel: "Highlights", fotos: fotos)
        } label: {
            GeometryReader { g in
                let klein = fotos.count > 1 ? (g.size.width - 2) / 3 : 0
                HStack(spacing: 2) {
                    FotoFlaeche(quelle: .reise(reise: reise.id, foto: fotos[0]), kante: 280)
                        .frame(width: g.size.width - (klein > 0 ? klein + 2 : 0))
                        .overlay(alignment: .bottom) {
                            LinearGradient(colors: [.black.opacity(0), .black.opacity(0.55)], startPoint: .top, endPoint: .bottom)
                                .frame(height: 110)
                        }
                        .overlay(alignment: .bottomLeading) {
                            VStack(alignment: .leading, spacing: 3) {
                                Label("Highlights", systemImage: "sparkles")
                                    .font(.system(size: 17, weight: .semibold))
                                Text("\(FotoUebersicht.anzahl(fotos.count)) von euren besten Orten")
                                    .font(.system(size: 13))
                                    .opacity(0.88)
                                    .lineLimit(1)
                            }
                            .foregroundStyle(.white)
                            .padding(.leading, 14)
                            .padding(.bottom, 13)
                        }
                    if klein > 0 {
                        VStack(spacing: 2) {
                            ForEach(Array(fotos.dropFirst().prefix(2)), id: \.self) { f in
                                FotoFlaeche(quelle: .reise(reise: reise.id, foto: f), kante: 140)
                            }
                        }
                        .frame(width: klein)
                    }
                }
            }
            .frame(height: 212)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .accessibilityLabel("Highlights, \(FotoUebersicht.anzahl(fotos.count))")
        .accessibilityIdentifier("fotosHighlights")
    }

    // MARK: Tage

    private func tage(_ gruppen: [FotoUebersicht.TagGruppe]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            titel("Tage")
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 8) {
                    ForEach(gruppen) { g in
                        Button {
                            gruppe = FotoGruppe(id: "tag-" + g.id, titel: Self.tagLang(g.tag), fotos: g.fotos, tag: g.tag.nummer)
                        } label: {
                            FotoFlaeche(quelle: .reise(reise: reise.id, foto: g.fotos[0]), kante: 140)
                                .frame(width: 104, height: 128)
                                .overlay(alignment: .bottom) {
                                    LinearGradient(colors: [.black.opacity(0), .black.opacity(0.6)], startPoint: .top, endPoint: .bottom)
                                        .frame(height: 70)
                                }
                                .overlay(alignment: .topLeading) {
                                    TagKreis(nummer: g.tag.nummer, groesse: 24)
                                        .overlay(Circle().stroke(.white.opacity(0.9), lineWidth: 1.5))
                                        .padding(8)
                                }
                                .overlay(alignment: .bottomLeading) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(Self.tagKurz(g.tag)).font(.system(size: 13.5, weight: .semibold))
                                        Text(FotoUebersicht.anzahl(g.fotos.count)).font(.system(size: 12)).opacity(0.88)
                                    }
                                    .foregroundStyle(.white)
                                    .padding(.leading, 10)
                                    .padding(.bottom, 9)
                                }
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Tag \(g.tag.nummer), \(FotoUebersicht.anzahl(g.fotos.count))")
                    }
                }
                .padding(.horizontal, 16)
            }
            .scrollGrundAus()
            .frame(height: 128)
        }
    }

    // MARK: Orte

    private func orte(_ gruppen: [FotoUebersicht.OrtGruppe]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            titel("Orte", rechts: "\(gruppen.count)")
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 6) {
                    ForEach(gruppen) { g in
                        let name = g.name.isEmpty ? "Ort" : g.name
                        Button {
                            gruppe = FotoGruppe(id: "ort-" + g.id, titel: name, fotos: g.fotos)
                        } label: {
                            VStack(spacing: 0) {
                                FotoFlaeche(quelle: .reise(reise: reise.id, foto: g.fotos[0]), kante: 96)
                                    .frame(width: 88, height: 88)
                                    .clipShape(Circle())
                                Text(name)
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(Farbe.text)
                                    .lineLimit(1)
                                    .padding(.top, 7)
                                Text("\(g.fotos.count)")
                                    .font(.system(size: 12))
                                    .foregroundStyle(Farbe.leise)
                                    .padding(.top, 1)
                            }
                            .frame(width: 98)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(name), \(FotoUebersicht.anzahl(g.fotos.count))")
                    }
                }
                .padding(.horizontal, 12)
            }
            .scrollGrundAus()
            .frame(height: 130)
        }
    }

    // MARK: Aufgenommen von

    /// Nur wenn mehrere mitreisen und gezählt werden konnte
    @ViewBuilder private var aufgenommen: some View {
        let wer = reisende.filter { (zahlen[$0] ?? 0) > 0 }
        if reisende.count > 1, !wer.isEmpty {
            titel("Aufgenommen von")
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 0), GridItem(.flexible(), spacing: 0)], alignment: .leading, spacing: 0) {
                ForEach(wer, id: \.self) { uid in
                    HStack(spacing: 10) {
                        ProfilBild(uid: uid, groesse: 34)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(uid == ich ? "Du" : Self.anzeigeName(uid))
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(Farbe.text)
                                .lineLimit(1)
                            Text(FotoUebersicht.anzahl(zahlen[uid] ?? 0))
                                .font(.system(size: 13))
                                .foregroundStyle(Farbe.leise)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .accessibilityElement(children: .combine)
                }
            }
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .padding(.horizontal, 16)
        }
    }

    private static func anzeigeName(_ uid: String) -> String {
        let n = ProfilLader.shared.name(uid)
        return n.isEmpty ? "Mitreisende" : n
    }

    /// Zählt je Mitreisendem über eine Zähl-Abfrage (kein Foto-Dokument wird geladen; alte Fotos tragen das Bild im Dokument)
    private func zaehlen() async {
        let wer = reisende
        guard wer.count > 1, FirebaseStart.an else { return }
        let fotos = Firestore.firestore().collection("trips").document(reise.id).collection("photos")
        var z: [String: Int] = [:]
        for uid in wer {
            if let s = try? await fotos.whereField("by", isEqualTo: uid).count.getAggregation(source: .server) {
                z[uid] = s.count.intValue
            }
        }
        zahlen = z
    }

    // MARK: Alle Fotos

    private func alleFotos(_ fotos: [String]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            titel("Alle Fotos", rechts: "\(fotos.count)")
            FotoRaster(reise: reise.id, fotos: fotos, spalten: 4) { f in galerie = GalerieAuswahl(fotos: fotos, start: f) }
                .padding(.horizontal, 16)
        }
    }

    /// Kleine graue Überschrift, rechts optional eine Zahl
    private func titel(_ text: String, rechts: String? = nil) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text)
            Spacer()
            if let rechts { Text(rechts).fontWeight(.medium) }
        }
        .font(.system(size: 13, weight: .semibold))
        .foregroundStyle(Farbe.leise)
        .padding(.horizontal, 20)
        .padding(.top, 20)
        .padding(.bottom, 9)
    }

    private static let datumStil = Date.FormatStyle(date: .omitted, time: .omitted, locale: Locale(identifier: "de_DE"), timeZone: TimeZone(identifier: "UTC")!)

    /// „Mi 21.“
    static func tagKurz(_ t: Tag) -> String {
        guard let d = t.datum else { return "Tag \(t.nummer)" }
        let w = d.formatted(datumStil.weekday(.abbreviated)).replacingOccurrences(of: ".", with: "")
        return "\(w) \(d.formatted(datumStil.day()))."
    }

    /// „Mi 21. Okt.“
    static func tagLang(_ t: Tag) -> String {
        guard let d = t.datum else { return "Tag \(t.nummer)" }
        let w = d.formatted(datumStil.weekday(.abbreviated)).replacingOccurrences(of: ".", with: "")
        return "\(w) \(d.formatted(datumStil.day().month(.abbreviated)))"
    }
}

/// Quadratische Fotos im Raster mit 2 pt Fuge und runden Außenecken; lädt nur, was sichtbar ist
struct FotoRaster: View {
    let reise: String
    let fotos: [String]
    var spalten = 3
    var tippen: (String) -> Void = { _ in }

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: spalten), spacing: 2) {
            ForEach(fotos, id: \.self) { f in
                Button { tippen(f) } label: {
                    Color.clear
                        .aspectRatio(1, contentMode: .fit)
                        .overlay { FotoFlaeche(quelle: .reise(reise: reise, foto: f), kante: spalten > 3 ? 96 : 128) }
                        .clipped()
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Foto")
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

/// Raster eines Tages, eines Orts oder der Highlights als Bereich über der Fotoübersicht
struct FotoGruppeBlatt: View {
    let reise: Reise
    let gruppe: FotoGruppe
    @State private var galerie: GalerieAuswahl?

    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: gruppe.titel, untertitel: (gruppe.tag.map { "Tag \($0) · " } ?? "") + FotoUebersicht.anzahl(gruppe.fotos.count))
            ScrollView {
                FotoRaster(reise: reise.id, fotos: gruppe.fotos, spalten: 3) { f in
                    galerie = GalerieAuswahl(fotos: gruppe.fotos, start: f)
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 24)
            }
            .weicheKante()
        }
        .bereich(nurHoch: true)
        .fullScreenCover(item: $galerie) { g in
            FotoGalerie(reise: reise.id, fotos: g.fotos, aktuell: g.start, texte: reise.fotoTexte)
        }
    }
}

/// Mediathek-Import und „Fotos zuordnen“ (nachgetragene Reise) aus der Fotoübersicht, nur mit geladenem Modell
private struct FotosHinzuWege: ViewModifier {
    let modell: ReiseModell?
    @Binding var offen: Bool
    @Binding var zuordnen: Bool
    func body(content: Content) -> some View {
        if let modell { content.mediathekImport(modell, offen: $offen).fotosZuordnen(modell, offen: $zuordnen) } else { content }
    }
}
