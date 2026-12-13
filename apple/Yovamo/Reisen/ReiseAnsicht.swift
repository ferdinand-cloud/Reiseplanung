import SwiftUI
import YovamoKern

/// Schritt 2: Reise öffnen – Tage mit Stopps (nur lesen). Gestaltung: Tage als Pastellkreise,
/// Kategorien grau, Erledigtes blasser (Designsprache „Helles Glas, Pastell-Tage“).
struct ReiseAnsicht: View {
    let kopf: ReiseKopf
    let uid: String
    @State private var modell = ReiseModell()

    var body: some View {
        Group {
            if let r = modell.reise {
                Inhalt(reise: r)
            } else if let f = modell.fehler {
                ContentUnavailableView("Fehler", systemImage: "exclamationmark.triangle", description: Text(f))
            } else {
                ProgressView()
            }
        }
        .navigationTitle(kopf.name.isEmpty ? "Reise" : kopf.name)
        .navigationBarTitleDisplayMode(.large)
        .task(id: kopf.id) { modell.starten(id: kopf.id, uid: uid, beobachter: kopf.istBeobachter(uid)) }
        .onDisappear { modell.stoppen() }
    }

    struct Inhalt: View {
        let reise: Reise
        @State private var galerie: Galerie?

        struct Galerie: Identifiable {
            let fotos: [String]
            let start: String
            var id: String { start }
        }

        var body: some View {
            List {
                if let z = Zeitraum.text(start: reise.start, ende: reise.ende) {
                    Section {
                        Label(z, systemImage: "calendar")
                            .font(.system(size: 15.5))
                            .foregroundStyle(Farbe.text)
                        ForEach(Array(reise.unterkuenfte.enumerated()), id: \.offset) { _, h in
                            if !h.name.isEmpty {
                                Label(h.name, systemImage: "bed.double")
                                    .font(.system(size: 15.5))
                                    .foregroundStyle(Farbe.text)
                            }
                        }
                    }
                }
                ForEach(reise.tage) { tag in
                    Section {
                        let stopps = reise.stopps(tag.schluessel)
                        if stopps.isEmpty {
                            Text("Noch nichts geplant")
                                .font(.system(size: 13.5))
                                .foregroundStyle(Farbe.leise)
                        }
                        ForEach(stopps) { ort in
                            VStack(alignment: .leading, spacing: 8) {
                                StoppZeile(ort: ort, reise: reise)
                                let fotos = reise.fotos(ort.id)
                                if !fotos.isEmpty {
                                    ScrollView(.horizontal) {
                                        HStack(spacing: 6) {
                                            ForEach(fotos, id: \.self) { f in
                                                Button { galerie = Galerie(fotos: fotos, start: f) } label: {
                                                    FotoKachel(reise: reise.id, foto: f)
                                                }
                                                .buttonStyle(.plain)
                                            }
                                        }
                                        .padding(.leading, 44)
                                    }
                                    .scrollIndicators(.hidden)
                                }
                            }
                        }
                        if let text = reise.tagebuch(tag.schluessel) {
                            Label {
                                Text(text).font(.system(size: 13.5)).foregroundStyle(Farbe.text)
                            } icon: {
                                Image(systemName: reise.istHighlightTag(tag.schluessel) ? "star.fill" : "book")
                                    .foregroundStyle(Farbe.leise)
                            }
                        }
                    } header: {
                        TagKopf(tag: tag)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .fullScreenCover(item: $galerie) { g in
                FotoGalerie(reise: reise.id, fotos: g.fotos, aktuell: g.start)
            }
        }
    }
}

struct TagKopf: View {
    let tag: Tag
    // Tage sind Kalendertage ohne Uhrzeit → in UTC formatieren, sonst verrutscht der Wochentag
    private static let stil = Date.FormatStyle(date: .complete, time: .omitted,
                                               locale: Locale(identifier: "de_DE"),
                                               timeZone: TimeZone(identifier: "UTC")!)

    var body: some View {
        HStack(spacing: 10) {
            Text("\(tag.nummer)")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(Farbe.tag(tag.nummer), in: Circle())
            Text(tag.datum.map { $0.formatted(Self.stil) } ?? tag.schluessel)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(Farbe.leise)
                .textCase(nil)
        }
        .padding(.leading, -4)
    }
}

struct StoppZeile: View {
    let ort: Ort
    let reise: Reise

    var body: some View {
        let fertig = reise.erledigt(ort.id)
        HStack(spacing: 12) {
            Image(systemName: Kategorie.symbol(ort))
                .font(.system(size: 14))
                .foregroundStyle(Farbe.leise)
                .frame(width: 32, height: 32)
                .background(Farbe.feld, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(ort.name.isEmpty ? "Ohne Namen" : ort.name)
                    .font(.system(size: 15.5, weight: .medium))
                    .foregroundStyle(Farbe.text)
                if let zweite = zweiteZeile {
                    Text(zweite)
                        .font(.system(size: 13.5))
                        .foregroundStyle(Farbe.leise)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 6)
            if fertig {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Farbe.akzent)
                    .accessibilityLabel("Erledigt")
            }
        }
        .opacity(fertig ? 0.55 : 1)
    }

    private var zweiteZeile: String? {
        var t: [String] = []
        if let u = reise.uhrzeit(ort.id) { t.append(u) }
        if ort.istPlatzhalter { t.append("Platzhalter") }
        if let n = reise.notiz(ort.id) { t.append(n) }
        else if let a = ort.adresse { t.append(a) }
        let f = reise.fotos(ort.id).count
        if f > 0 { t.append(f == 1 ? "1 Foto" : "\(f) Fotos") }
        return t.isEmpty ? nil : t.joined(separator: " · ")
    }
}

/// Kategorie → SF Symbol (immer grau). Unbekanntes → Ortsnadel.
enum Kategorie {
    static func symbol(_ ort: Ort) -> String {
        if ort.istPlatzhalter { return "circle.dashed" }
        if ort.art == "photo" { return "camera" }
        // Kategorien wie CATS in src/teile/03-kategorien-zustand.js
        switch ort.kategorie {
        case "essen": return "fork.knife"
        case "cafe": return "cup.and.saucer"
        case "bar": return "wineglass"
        case "kultur": return "theatermasks"
        case "aussicht": return "binoculars"
        case "sight": return "building.columns"
        case "park": return "leaf"
        case "shop": return "bag"
        case "erlebnis": return "sparkles"
        case "hotel": return "bed.double"
        case "event": return "ticket"
        default: return "mappin"
        }
    }
}
