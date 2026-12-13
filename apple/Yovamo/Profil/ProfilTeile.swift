import SwiftUI
import MapKit
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“.
// Bausteine für eigenes und fremdes Profil nach der Web-App (Entwurf D1 „Symbol-Reiter“, 07.12.2026; Profilkopf ohne
// Instagram-Zahlenreihe unter dem Namen, Zahlen neben dem Bild). Designsprache „Helles Glas, Pastell-Tage“.

/// Ziel für NavigationLink: Profil einer Person öffnen (Antippen einer Person öffnet ihr Profil, Ferdinand 07.12.2026)
nonisolated struct ProfilZiel: Hashable {
    let uid: String
}

/// Kopf: Bild links, Name, @name · Creator, Zahlen daneben
struct ProfilKopf: View {
    let uid: String
    let zahlen: [(wert: String, name: String, aktion: (() -> Void)?)]
    var unterzeile: String?

    var body: some View {
        let p = ProfilLader.shared.profil(uid)
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 16) {
                ProfilBild(uid: uid, groesse: 84)
                VStack(alignment: .leading, spacing: 4) {
                    Text(ProfilLader.shared.name(uid).isEmpty ? (p == nil ? " " : "Kein Benutzername") : ProfilLader.shared.name(uid))
                        .font(.system(size: 21, weight: .semibold))
                        .foregroundStyle(Farbe.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    let zeile = [p.map { $0.nameKlein.isEmpty ? "" : "@\($0.nameKlein)" } ?? "", p?.creator == true ? "Creator" : "", unterzeile ?? ""]
                        .filter { !$0.isEmpty }.joined(separator: " · ")
                    if !zeile.isEmpty {
                        Text(zeile).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(1)
                    }
                    HStack(spacing: 14) {
                        ForEach(Array(zahlen.enumerated()), id: \.offset) { _, z in
                            Button { z.aktion?() } label: {
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(z.wert).font(.system(size: 16, weight: .semibold)).foregroundStyle(Farbe.text)
                                        .contentTransition(.numericText())
                                    Text(z.name).font(.system(size: 12)).foregroundStyle(Farbe.leise)
                                }
                            }
                            .buttonStyle(.plain)
                            .disabled(z.aktion == nil)
                        }
                    }
                    .padding(.top, 4)
                }
                Spacer(minLength: 0)
            }
            if let bio = p?.bio {
                Text(bio).font(.system(size: 14.5)).foregroundStyle(Farbe.text)
            }
        }
    }
}

/// Symbol-Reiter wie die Web-App (Reisen · Tipps · Fotos · Karte), gewählt = gefüllt (Regel Symbole filigran)
enum ProfilReiter: String, CaseIterable, Identifiable {
    case reisen, tipps, fotos, karte, mitmir
    var id: String { rawValue }
    var name: String {
        switch self {
        case .reisen: "Reisen"
        case .tipps: "Tipps"
        case .fotos: "Fotos"
        case .karte: "Karte"
        case .mitmir: "Mit mir"
        }
    }
    func symbol(_ an: Bool) -> String {
        switch self {
        case .reisen: an ? "suitcase.fill" : "suitcase"
        case .tipps: an ? "mappin.circle.fill" : "mappin.circle"
        case .fotos: an ? "square.grid.2x2.fill" : "square.grid.2x2"
        case .karte: an ? "globe.europe.africa.fill" : "globe.europe.africa"
        case .mitmir: an ? "person.crop.square.fill" : "person.crop.square" // Teilen-Thread: Fotos mit mir (09k)
        }
    }
}

struct ProfilReiterLeiste: View {
    @Binding var reiter: ProfilReiter
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 0) {
            ForEach(ProfilReiter.allCases) { r in
                let an = r == reiter
                Button {
                    withAnimation(.snappy(duration: 0.3)) { reiter = r }
                } label: {
                    VStack(spacing: 7) {
                        Image(systemName: r.symbol(an))
                            .font(.system(size: 19, weight: .light))
                            .foregroundStyle(an ? Farbe.text : Farbe.leise)
                            .frame(height: 24)
                        ZStack {
                            Capsule().fill(.clear).frame(height: 2)
                            if an {
                                Capsule().fill(Farbe.text).frame(width: 28, height: 2)
                                    .matchedGeometryEffect(id: "strich", in: ns)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(r.name)
                .accessibilityAddTraits(an ? .isSelected : [])
            }
        }
        .padding(.top, 4)
    }
}

/// Kapsel-Auswahl (wie `.pfo-chip`)
struct Kapsel: View {
    let text: String
    var zahl: Int?
    let an: Bool
    let aktion: () -> Void

    var body: some View {
        Button(action: aktion) {
            HStack(spacing: 5) {
                Text(text)
                if let zahl { Text("\(zahl)").foregroundStyle(an ? .white.opacity(0.8) : Farbe.leise) }
            }
            .font(.system(size: 13.5, weight: .medium))
            .foregroundStyle(an ? .white : Farbe.text)
            .padding(.horizontal, 13).padding(.vertical, 7)
            .background(an ? AnyShapeStyle(Farbe.akzent) : AnyShapeStyle(Farbe.feld), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(an ? .isSelected : [])
    }
}

/// Leerer Zustand ruhig und kurz
struct ProfilLeer: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 14))
            .foregroundStyle(Farbe.leise)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 36)
            .padding(.horizontal, 24)
    }
}

/// Ladeumriss: atmet ruhig (~1,6 s), kein Kreisel (BEWEGUNG.md 8.1)
struct LadeUmriss: View {
    var zeilen = 3
    @State private var hell = false
    var body: some View {
        VStack(spacing: 12) {
            ForEach(0..<zeilen, id: \.self) { _ in
                RoundedRectangle(cornerRadius: 14).fill(Farbe.feld).frame(height: 64)
            }
        }
        .opacity(hell ? 1 : 0.55)
        .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: hell)
        .onAppear { hell = true }
        .accessibilityLabel("Lädt")
    }
}

// MARK: - Inhalte der Reiter für veröffentlichte Orte

/// Reiter „Reisen“ einer Person: Zeitleiste nach Jahren, je Reise Name, Monat · N Orte, Fotostreifen (`pfoTripsHTML`)
struct BeitragsReisenListe: View {
    let reisen: [BeitragsReise]

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 10) {
            ForEach(Array(reisen.enumerated()), id: \.element.id) { i, r in
                let jahr = Self.jahr(r.zuletzt)
                if !jahr.isEmpty, i == 0 || Self.jahr(reisen[i - 1].zuletzt) != jahr {
                    Text(jahr).font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise)
                        .padding(.top, i == 0 ? 0 : 8)
                }
                NavigationLink(value: r.beitraege.first.map { BeitragsReiseZiel(person: $0.von, name: r.name) }) {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(r.name.isEmpty ? "Weitere Orte" : r.name)
                                .font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                            Text([Self.monat(r.zuletzt), r.beitraege.count == 1 ? "1 Ort" : "\(r.beitraege.count) Orte"]
                                .filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(.system(size: 13)).foregroundStyle(Farbe.leise)
                        }
                        Spacer(minLength: 8)
                        FotoStreifen(fotos: r.fotos)
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Farbe.leise)
                    }
                    .padding(12)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                }
                .buttonStyle(.plain)
            }
        }
    }

    static func jahr(_ ms: Double) -> String {
        ms > 0 ? String(Calendar.current.component(.year, from: Date(timeIntervalSince1970: ms / 1000))) : ""
    }

    static func monat(_ ms: Double) -> String {
        guard ms > 0 else { return "" }
        return Date(timeIntervalSince1970: ms / 1000).formatted(.dateTime.month(.abbreviated).locale(Locale(identifier: "de_DE")))
    }
}

/// Bis zu drei kleine Fotos nebeneinander, danach „+N“ (Fotos nur nebeneinander, BEWEGUNG.md 7.11)
struct FotoStreifen: View {
    let fotos: [String]
    var body: some View {
        if !fotos.isEmpty {
            HStack(spacing: -10) {
                ForEach(Array(fotos.prefix(3).enumerated()), id: \.offset) { _, f in
                    FotoFlaeche(quelle: .daten(f), kante: 36)
                        .frame(width: 36, height: 36)
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                        .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color(uiColor: .secondarySystemGroupedBackground), lineWidth: 2))
                }
                if fotos.count > 3 {
                    Text("+\(fotos.count - 3)")
                        .font(.system(size: 11.5, weight: .semibold)).foregroundStyle(Farbe.leise)
                        .frame(width: 36, height: 36)
                        .background(Farbe.feld, in: RoundedRectangle(cornerRadius: 9))
                }
            }
        }
    }
}

struct BeitragsReiseZiel: Hashable {
    let person: String
    let name: String
}

/// Reiter „Tipps“: Kategorien als Kapseln, darunter Karten mit Foto, Bewertung, Name, Reise/Notiz (`pfoTipsHTML`)
struct BeitragsTipps: View {
    let beitraege: [Beitrag]
    @State private var kategorie = ""

    var body: some View {
        let kats = Beitraege.kategorien(beitraege)
        VStack(alignment: .leading, spacing: 12) {
            if kats.count > 1 {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        Kapsel(text: "Alle", an: kategorie.isEmpty) { kategorie = "" }
                        ForEach(kats.indices, id: \.self) { i in
                            let k = kats[i]
                            Kapsel(text: Kategorie.name(k.0), zahl: k.1, an: kategorie == k.0) { kategorie = k.0 }
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(beitraege.filter { kategorie.isEmpty || $0.kategorie == kategorie }) { b in
                    NavigationLink(value: b) { TippKarte(b: b) }.buttonStyle(.plain)
                }
            }
        }
    }
}

struct TippKarte: View {
    let b: Beitrag
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                if let f = b.fotos.last {
                    FotoFlaeche(quelle: .daten(f), kante: 180)
                } else {
                    Rectangle().fill(Farbe.feld)
                        .overlay(Image(systemName: Kategorie.symbol(b.kategorie)).font(.system(size: 26, weight: .light)).foregroundStyle(Farbe.leise))
                }
                if let n = b.highlight ? "Highlight" : Bewertung.name(b.bewertung) {
                    Text(n).font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(.black.opacity(0.35), in: Capsule())
                        .padding(8)
                }
            }
            .frame(height: 130)
            .clipped()
            VStack(alignment: .leading, spacing: 2) {
                Text(b.name.isEmpty ? "Ort" : b.name).font(.system(size: 14.5, weight: .medium)).foregroundStyle(Farbe.text).lineLimit(1)
                Text(b.notiz.map { "„\($0.prefix(60))“" } ?? (b.reise.isEmpty ? Kategorie.name(b.kategorie) : b.reise))
                    .font(.system(size: 12.5)).foregroundStyle(Farbe.leise).lineLimit(2)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

/// Reiter „Fotos“: Raster mit drei Spalten, Antippen öffnet das Vollbild
struct BeitragsFotos: View {
    let beitraege: [Beitrag]
    @State private var galerie: FotoQuelle?

    var body: some View {
        let alle = beitraege.flatMap { b in b.fotos.map { (b, FotoQuelle.daten($0)) } }
        if alle.isEmpty {
            ProfilLeer(text: "Noch keine Fotos veröffentlicht.")
        } else {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 3), spacing: 2) {
                ForEach(Array(alle.enumerated()), id: \.offset) { _, x in
                    Button { galerie = x.1 } label: {
                        Color.clear.aspectRatio(1, contentMode: .fit)
                            .overlay(FotoFlaeche(quelle: x.1, kante: 130))
                            .clipped()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(x.0.name.isEmpty ? "Foto" : x.0.name)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .fullScreenCover(item: $galerie) { start in
                FotoGalerie(fotos: alle.map(\.1), aktuell: start, texte: Self.texte(alle))
            }
        }
    }
}

extension BeitragsFotos {
    static func texte(_ alle: [(Beitrag, FotoQuelle)]) -> [FotoQuelle: FotoText] {
        var t: [FotoQuelle: FotoText] = [:]
        for (b, q) in alle { t[q] = FotoText(ort: b.name, text: b.notiz) }
        return t
    }
}

/// Reiter „Karte“: veröffentlichte Orte auf Apple Karten, Fotokreise wie die Profil-Weltkarte (Entwurf A)
struct BeitragsKarte: View {
    let beitraege: [Beitrag]
    @State private var gewaehlt: Beitrag?

    var body: some View {
        let mitLage = beitraege.filter(\.hatLage)
        if mitLage.isEmpty {
            ProfilLeer(text: "Noch keine Orte mit Lage veröffentlicht.")
        } else {
            Map(selection: $gewaehlt) {
                ForEach(mitLage) { b in
                    Annotation(b.name, coordinate: CLLocationCoordinate2D(latitude: b.breite ?? 0, longitude: b.laenge ?? 0)) {
                        Group {
                            if let f = b.fotos.last {
                                FotoFlaeche(quelle: .daten(f), kante: 34).frame(width: 34, height: 34).clipShape(Circle())
                            } else {
                                Image(systemName: Kategorie.symbol(b.kategorie)).font(.system(size: 13))
                                    .foregroundStyle(.white).frame(width: 30, height: 30).background(Farbe.akzent, in: Circle())
                            }
                        }
                        .overlay(Circle().stroke(gewaehlt == b ? Farbe.akzent : .white, lineWidth: gewaehlt == b ? 3 : 2))
                        .shadow(color: .black.opacity(0.2), radius: 3, y: 1)
                        .scaleEffect(gewaehlt == b ? 1.15 : 1)
                        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: gewaehlt == b)
                    }
                    .annotationTitles(.hidden)
                    .tag(b)
                }
            }
            .mapStyle(.standard(pointsOfInterest: .excludingAll))
            .frame(height: 420)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .overlay(alignment: .bottom) {
                if let b = gewaehlt {
                    NavigationLink(value: b) {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(b.name).font(.system(size: 15, weight: .medium)).foregroundStyle(Farbe.text)
                                Text(b.reise.isEmpty ? Kategorie.name(b.kategorie) : b.reise).font(.system(size: 12.5)).foregroundStyle(Farbe.leise)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Farbe.leise)
                        }
                        .padding(12)
                        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16))
                        .padding(10)
                    }
                    .buttonStyle(.plain)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.smooth(duration: 0.3), value: gewaehlt)
        }
    }
}

/// Kategorien der App (`CATS` in 03-kategorien-zustand.js), Symbole als SF Symbols
enum Kategorie {
    static let alle: [(String, String)] = [
        ("essen", "Restaurant"), ("cafe", "Café & Süßes"), ("bar", "Bar"), ("kultur", "Museum & Kunst"),
        ("aussicht", "Aussicht"), ("sight", "Sehenswürdigkeit"), ("park", "Park & Spaziergang"),
        ("shop", "Shopping & Markt"), ("erlebnis", "Erlebnis & Wellness"), ("hotel", "Unterkunft"), ("event", "Event")
    ]

    static func name(_ k: String) -> String {
        alle.first { $0.0 == k }?.1 ?? "Sehenswürdigkeit"
    }

    static func symbol(_ k: String) -> String {
        switch k {
        case "essen": "fork.knife"
        case "cafe": "cup.and.saucer"
        case "bar": "wineglass"
        case "kultur": "building.columns"
        case "aussicht": "binoculars"
        case "park": "leaf"
        case "shop": "bag"
        case "erlebnis": "sparkles"
        case "hotel": "bed.double"
        case "event": "ticket"
        default: "mappin"
        }
    }
}
