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
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Farbe.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    // wie pfoHead: nur der Name; „@name“ nur, wenn er vom angezeigten Namen abweicht (sonst doppelt)
                    let anzeige = ProfilLader.shared.name(uid).lowercased()
                    let zeile = [p.map { $0.nameKlein.isEmpty || $0.nameKlein == anzeige ? "" : "@\($0.nameKlein)" } ?? "", p?.offiziell == true ? "Offiziell" : p?.demo == true ? "Beispielkonto" : p?.creator == true ? "Creator" : "", unterzeile ?? ""]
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
                                    Text(z.name).font(.system(size: 12.5)).foregroundStyle(Farbe.leise)
                                }
                            }
                            .buttonStyle(.plain)
                            .allowsHitTesting(z.aktion != nil)   // nicht antippbar, aber nicht ausgegraut (Web: Zahl schwarz)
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
    case reisen, tipps, fotos, karte, mitmir, gemeinsam
    /// eigenes Profil (`PFOTABS` ohne „Gemeinsam“)
    static let eigene: [ProfilReiter] = [.reisen, .tipps, .fotos, .karte, .mitmir]
    var id: String { rawValue }
    var name: String {
        switch self {
        case .reisen: "Reisen"
        case .tipps: "Tipps"
        case .fotos: "Fotos"
        case .karte: "Karte"
        case .mitmir: "Mit mir"
        case .gemeinsam: "Gemeinsam"
        }
    }
    func symbol(_ an: Bool) -> String {
        switch self {
        case .reisen: an ? "suitcase.fill" : "suitcase"
        case .tipps: "mappin.and.ellipse"   // Web Nadel ohne Kreis; gleiches Symbol wie „Ort“ in der Foto-Ansicht
        case .fotos: an ? "square.grid.2x2.fill" : "square.grid.2x2"
        case .karte: an ? "globe.europe.africa.fill" : "globe.europe.africa"
        case .mitmir: an ? "person.crop.square.fill" : "person.crop.square" // Teilen-Thread: Fotos mit mir (09k)
        case .gemeinsam: an ? "person.2.fill" : "person.2"
        }
    }
}

/// Symbol-Reiter wie `.pfo-tabs`: 44 pt hoch, feine Trennlinie unten über die ganze Breite, Strich unter dem gewählten
struct ProfilReiterLeiste: View {
    @Binding var reiter: ProfilReiter
    var auswahl: [ProfilReiter] = ProfilReiter.eigene
    @Namespace private var ns

    var body: some View {
        HStack(spacing: 0) {
            ForEach(auswahl) { r in
                let an = r == reiter
                Button {
                    withAnimation(Bewegung.ruhig) { reiter = r }
                } label: {
                    Image(systemName: r.symbol(an))
                        .fein(20)
                        .foregroundStyle(an ? Farbe.text : Farbe.leise)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .overlay(alignment: .bottom) {
                            GeometryReader { g in
                                if an {
                                    Capsule().fill(Farbe.text).frame(width: g.size.width * 0.52, height: 2)
                                        .frame(maxWidth: .infinity)
                                        .matchedGeometryEffect(id: "strich", in: ns)
                                }
                            }
                            .frame(height: 2)
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(r.name)
                .accessibilityAddTraits(an ? .isSelected : [])
            }
        }
        .padding(.horizontal, 4)
        .overlay(alignment: .bottom) { Rectangle().fill(Color(uiColor: .separator)).frame(height: 0.5) }
    }
}

/// Kapsel-Auswahl (wie `.pfo-chip`: gewählt dunkel gefüllt, sonst grau)
struct Kapsel: View {
    let text: String
    var zahl: Int?
    let an: Bool
    let aktion: () -> Void

    var body: some View {
        Button(action: aktion) { KapselText(text: text, zahl: zahl, an: an) }
            .buttonStyle(.plain)
            .accessibilityAddTraits(an ? .isSelected : [])
    }
}

/// Aussehen einer Kapsel (auch für NavigationLink, z. B. „Ziele“)
struct KapselText: View {
    let text: String
    var zahl: Int?
    var an = false

    var body: some View {
        HStack(spacing: 5) {
            Text(text)
            if let zahl { Text("\(zahl)").opacity(0.7) }
        }
        // nie umbrechen (Ferdinand 14.12.: „Beobachtet“ stand zweizeilig, weil die Reihe die Kapseln stauchte)
        .lineLimit(1)
        .fixedSize()
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(an ? Color(uiColor: .systemBackground) : Farbe.text)
        .padding(.horizontal, 12).padding(.vertical, 6)
        .background(an ? AnyShapeStyle(Farbe.text) : AnyShapeStyle(Farbe.feld), in: Capsule())
    }
}

/// Knopf im Profilkopf (`.pfo-pl`): Glaskapsel 38 pt, Text mittig, teilt sich die Breite
struct PillText: View {
    let text: String
    var symbol: String?
    /// gefüllt in Akzentfarbe (`.pfo-pl.on`), z. B. „Freunde“, „Anfragen“
    var betont = false
    init(_ text: String, symbol: String? = nil, betont: Bool = false) { self.text = text; self.symbol = symbol; self.betont = betont }
    var body: some View {
        HStack(spacing: 6) {
            if let symbol { Image(systemName: symbol).font(.system(size: 13, weight: .regular)) }
            Text(text).lineLimit(1)
        }
        .font(.system(size: 14, weight: betont ? .semibold : .medium))
        .foregroundStyle(betont ? Color.white : Farbe.text)
        .frame(maxWidth: .infinity)
        .frame(height: 38)
        .glassEffect(betont ? .regular.tint(Farbe.akzent).interactive() : .regular.interactive(), in: Capsule())
    }
}

/// Runder Knopf im Profilkopf (`.pfo-pl.ic`, 38 pt), z. B. Zahnrad
struct PillRund<Inhalt: View>: View {
    @ViewBuilder var inhalt: () -> Inhalt
    var body: some View {
        inhalt()
            .font(.system(size: 17, weight: .light))
            .foregroundStyle(Farbe.text)
            .frame(width: 38, height: 38)
            .glassEffect(.regular.interactive(), in: Circle())
    }
}

/// Umschalter Zeitleiste/Kacheln (`pfVwHTML`, gemerkt auf dem Gerät)
struct AnsichtUmschalter: View {
    @Binding var ansicht: String
    var body: some View {
        HStack(spacing: 2) {
            ForEach([("tl", "list.bullet.below.rectangle", "Zeitleiste"), ("grid", "square.grid.2x2", "Kacheln")], id: \.0) { k, sym, name in
                Button { withAnimation(Bewegung.ruhig) { ansicht = k } } label: {
                    Image(systemName: sym).fein(15)
                        .foregroundStyle(ansicht == k ? Farbe.text : Farbe.leise)
                        .frame(width: 34, height: 28)
                        .background(ansicht == k ? AnyShapeStyle(Color(uiColor: .systemBackground)) : AnyShapeStyle(.clear), in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(name)
                .accessibilityAddTraits(ansicht == k ? .isSelected : [])
            }
        }
        .padding(2)
        .background(Farbe.feld, in: Capsule())
    }
}

/// „Neue Reise“ / „Reise nachtragen“ über der Zeitleiste (`.pf-newrow .pf-cap`)
struct NeuKapsel: View {
    let symbol: String
    let titel: String
    var akzent = false
    let aktion: () -> Void
    var body: some View {
        Button(action: aktion) {
            HStack(spacing: 7) {
                Image(systemName: symbol).fein(15)
                Text(titel).font(.system(size: 14.5, weight: .medium)).lineLimit(1)
            }
            .foregroundStyle(akzent ? Farbe.akzent : Farbe.text)
            .frame(maxWidth: .infinity)
            .frame(height: 42)
            .glassEffect(akzent ? .regular.tint(Farbe.akzent.opacity(0.08)).interactive() : .regular.interactive(), in: Capsule())
            .overlay { if akzent { Capsule().stroke(Farbe.akzent.opacity(0.45), lineWidth: 1) } }
        }
        .buttonStyle(.plain)
    }
}

/// Kachel „Neue Reise“ im Kachel-Raster ohne Reisen (`.pf-new`)
struct NeuKachel: View {
    let symbol: String
    let titel: String
    let unter: String
    var akzent = false
    let aktion: () -> Void
    var body: some View {
        Button(action: aktion) {
            VStack(spacing: 6) {
                Image(systemName: symbol).fein(22)
                Text(titel).font(.system(size: 14.5, weight: .semibold))
                Text(unter).font(.system(size: 12.5)).foregroundStyle(Farbe.leise)
            }
            .foregroundStyle(akzent ? Farbe.akzent : Farbe.text)
            .frame(maxWidth: .infinity)
            .aspectRatio(0.85, contentMode: .fit)
            .background(Farbe.feld, in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
    }
}

/// Rolle in der Reise wie `renderProfile`: Beobachter · Privat · mit N Personen · Mitreisende/r
func reiseRolle(_ r: ReiseKopf, uid: String) -> String {
    if r.istBeobachter(uid) { return "Beobachter" }
    if r.besitzer == uid || r.besitzer.isEmpty {
        let n = r.mitglieder.count
        return n > 1 ? "mit \(n - 1) \(n == 2 ? "Person" : "Personen")" : "Privat"
    }
    return "Mitreisende/r"
}

/// Zeitraum kurz wie `shortD(a)+"–"+shortD(b)` („11.12.–16.12.“), sonst ungefähre Zeit bzw. „ohne Termin“
func reiseZeitKurz(_ r: ReiseKopf) -> String {
    if r.option { return "ohne Termin" }
    let k = { (s: String) -> String? in
        let p = s.split(separator: "-").compactMap { Int($0) }
        return p.count == 3 ? "\(p[2]).\(p[1])." : nil
    }
    if let a = k(r.start), let b = k(r.ende) { return "\(a)–\(b)" }
    return r.ungefaehr ?? ""
}

/// Eintrag der Zeitleiste (`.pfo-ti`): Punkt auf der Linie, Name, Zeit · Rolle, Fotostreifen (letzte 3 + „+N“)
struct ZeitleisteEintrag: View {
    let reise: ReiseKopf
    let uid: String

    var body: some View {
        let jetzt = reise.status(heute: heuteSchluessel()) == .jetzt
        let fs = Array(reise.fotos.suffix(3).reversed())
        VStack(alignment: .leading, spacing: 0) {
            Text(reise.name.isEmpty ? "Reise" : reise.name).font(.system(size: 15.5, weight: .semibold)).foregroundStyle(Farbe.text)
            Text([reiseZeitKurz(reise), reiseRolle(reise, uid: uid)].filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                .padding(.top, 1).padding(.bottom, fs.isEmpty ? 0 : 7)
            if !fs.isEmpty {
                HStack(spacing: 6) {
                    ForEach(fs, id: \.self) { f in
                        FotoFlaeche(quelle: .reise(reise: reise.id, foto: f), kante: 76)
                            .frame(width: 76, height: 76)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    if reise.fotos.count > 3 {
                        Text("+\(reise.fotos.count - 3)").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise)
                            .frame(width: 76, height: 76).background(Farbe.feld, in: RoundedRectangle(cornerRadius: 12))
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.leading, 22)
        .padding(.bottom, 16)
        .overlay(alignment: .topLeading) {
            // Punkt (.pfo-ti::before): 12 pt, Rand 2,5 pt Akzent, unterwegs gefüllt
            AkzentWahl(an: jetzt, sonst: Color(uiColor: .systemBackground), form: Circle())
                .overlay(Circle().strokeBorder(Farbe.akzent, lineWidth: 2.5))
                .frame(width: 12, height: 12)
                .padding(.top, 4).padding(.leading, 1)
        }
        .contentShape(Rectangle())
    }
}

/// Kachel im Raster (`.pf-trip` im `.pf-grid`): Titelbild oder Anfangsbuchstaben, Status, Name, Zeit · Rolle
struct ReiseKachel: View {
    let reise: ReiseKopf
    let uid: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Color.clear.aspectRatio(1, contentMode: .fit)
                .overlay {
                    if let f = reise.fotos.last {
                        FotoFlaeche(quelle: .reise(reise: reise.id, foto: f), kante: 180)
                    } else {
                        Text(Self.kuerzel(reise.name)).font(.system(size: 28, weight: .semibold)).foregroundStyle(.white.opacity(0.9))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Farbe.tag(reise.id.unicodeScalars.reduce(0) { $0 + Int($1.value) } % 7 + 1))
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 14))
            Text(reise.name.isEmpty ? "Reise" : reise.name).font(.system(size: 14.5, weight: .semibold)).foregroundStyle(Farbe.text).lineLimit(1)
            Text([reiseZeitKurz(reise), reiseRolle(reise, uid: uid)].filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.system(size: 12.5)).foregroundStyle(Farbe.leise).lineLimit(1)
        }
        .contentShape(Rectangle())
    }

    /// `tripInitials`
    static func kuerzel(_ n: String) -> String {
        let w = n.split(whereSeparator: { $0 == " " || $0 == "-" || $0 == "–" })
        if w.count > 1 { return (String(w[0].prefix(1)) + String(w[1].prefix(1))).uppercased() }
        return String((w.first ?? "?").prefix(1)).uppercased()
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

    // Zeitleiste wie `pfoTripsHTML` (.pfo-tl): Linie links, Jahr, je Reise Kreis, Name, „Dez. · n Orte“, Fotostreifen 76 pt
    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(Array(reisen.enumerated()), id: \.element.id) { i, r in
                let jahr = Self.jahr(r.zuletzt)
                if !jahr.isEmpty, i == 0 || Self.jahr(reisen[i - 1].zuletzt) != jahr {
                    Text(jahr).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Farbe.leise)
                        .padding(.leading, 22).padding(.bottom, 8)
                }
                NavigationLink(value: r.beitraege.first.map { BeitragsReiseZiel(person: $0.von, name: r.name) }) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(r.name.isEmpty ? "Weitere Orte" : r.name)
                            .font(.system(size: 15.5, weight: .semibold)).foregroundStyle(Farbe.text)
                        Text([Self.monat(r.zuletzt), r.beitraege.count == 1 ? "1 Ort" : "\(r.beitraege.count) Orte"]
                            .filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                            .padding(.top, 1).padding(.bottom, r.fotos.isEmpty ? 0 : 7)
                        if !r.fotos.isEmpty {
                            HStack(spacing: 6) {
                                ForEach(Array(r.fotos.prefix(3).enumerated()), id: \.offset) { _, f in
                                    FotoFlaeche(quelle: .daten(f), kante: 76)
                                        .frame(width: 76, height: 76)
                                        .clipShape(RoundedRectangle(cornerRadius: 12))
                                }
                                if r.fotos.count > 3 {
                                    Text("+\(r.fotos.count - 3)").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise)
                                        .frame(width: 76, height: 76).background(Farbe.feld, in: RoundedRectangle(cornerRadius: 12))
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 22)
                    .padding(.bottom, 16)
                    .overlay(alignment: .topLeading) {
                        // Kreis wie .pfo-ti::before (12 pt, Rand 2,5 pt Akzent)
                        Circle().fill(Color(uiColor: .systemBackground))
                            .overlay(Circle().strokeBorder(Farbe.akzent, lineWidth: 2.5))
                            .frame(width: 12, height: 12)
                            .padding(.top, 4).padding(.leading, 1)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 8)
        .background(alignment: .topLeading) {
            Capsule().fill(Farbe.feld).frame(width: 2).padding(.top, 14).padding(.bottom, 4).padding(.leading, 6)
        }
    }

    static func jahr(_ ms: Double) -> String {
        ms > 0 ? String(Calendar.current.component(.year, from: Date(timeIntervalSince1970: ms / 1000))) : ""
    }

    static func monat(_ ms: Double) -> String {
        guard ms > 0 else { return "" }
        // wie pfoMon (toLocaleDateString de-DE month short): „Dez.“, „Mai“
        let m = Date(timeIntervalSince1970: ms / 1000).formatted(.dateTime.month(.abbreviated).locale(Locale(identifier: "de_DE")))
        return m.hasSuffix(".") || ["Mai", "Juni", "Juli", "März"].contains(m) ? m : m + "."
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
                .scrollGrundAus()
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
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(x.0.name.isEmpty ? "Foto" : x.0.name)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .fullScreenCover(item: $galerie) { start in
                FotoGalerie(fotos: alle.map(\.1), aktuell: start, texte: Self.texte(alle),
                            beitraege: Dictionary(alle.map { ($0.1, $0.0) }, uniquingKeysWith: { a, _ in a }))
            }
        }
    }
}

extension BeitragsFotos {
    static func texte(_ alle: [(Beitrag, FotoQuelle)]) -> [FotoQuelle: FotoText] {
        var t: [FotoQuelle: FotoText] = [:]
        for (b, q) in alle { t[q] = FotoText(ort: b.name, text: b.notiz, person: b.von) }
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
                                    .foregroundStyle(Farbe.aufAkzent).frame(width: 30, height: 30).akzentFlaeche(Circle())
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
