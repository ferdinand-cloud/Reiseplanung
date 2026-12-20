import SwiftUI
import MapKit
import YovamoKern

// Kartensuche wie die Web-App (09-suche, 10-karte.js renderSearch, Design „Ruhig · Glas“ 07.12.2026):
// kein Titel, Feld mit × daneben, Filterzeile „Überall · Kartenmitte · 10 km“, Arten als runde Knöpfe zum Wischen,
// darunter Hinweis bzw. Treffer. Öffnet OHNE Tastatur (Web: Lupe auf der Karte fokussiert erst beim Antippen des Felds).
// Treffer: Orte der Reise (Plan + Gemerkt) und Apples Ortssuche im Umkreis um den Suchort.

/// Suchen in (Web: SRSRC)
nonisolated enum SuchQuelle: String, CaseIterable, Identifiable, Sendable {
    case alle = "", reise = "mine", neu = "neu"
    var id: String { rawValue }
    var kurz: String { switch self { case .alle: "Überall"; case .reise: "Meine Reise"; case .neu: "Neu" } }
    var name: String { switch self { case .alle: "Alle Orte"; case .reise: "Meine Reise"; case .neu: "Neu entdecken" } }
    var erklaerung: String {
        switch self {
        case .alle: "Plan, Gemerkt und neue Orte"
        case .reise: "nur Plan und Gemerkt"
        case .neu: "nur Orte, die noch nicht in der Reise sind"
        }
    }
}

/// Suchort (Web: srLocCands): Kartenmitte, mein Standort oder ein Reiseziel
nonisolated enum SuchOrt: Hashable, Sendable {
    case kartenmitte, standort
    case ziel(String, Double, Double)
    var name: String {
        switch self { case .kartenmitte: "Kartenmitte"; case .standort: "Mein Standort"; case let .ziel(n, _, _): n }
    }
}

struct KartenSuche: View {
    let seite: KarteSeite
    @State private var modell = OrtSucheModell()
    @AppStorage("rp-sr-rad") private var umkreis = 10_000
    @AppStorage("rp-sr-src") private var quelleRoh = ""
    /// „Zuletzt gesucht“ (Web rp-sr-hist, Kern SuchVerlauf)
    @AppStorage("rp-sr-hist") private var verlaufDaten = Data()
    @State private var ort: SuchOrt = .kartenmitte
    @State private var art: String?
    @State private var artTreffer: [OrtTreffer] = []
    @FocusState private var fokus: Bool
    @Environment(\.dismiss) private var schliessen
    @Environment(\.xImKopf) private var xImKopf

    /// Web: SRRAD
    static let umkreise: [(Int, String)] = [(500, "500 m"), (1000, "1 km"), (2000, "2 km"), (5000, "5 km"),
                                            (10_000, "10 km"), (25_000, "25 km"), (50_000, "50 km"), (0, "Unbegrenzt")]
    /// Arten ohne Event (Web: CATS ohne event, Kurznamen SRSHORT)
    static let arten: [(String, String)] = [("essen", "Essen"), ("cafe", "Café"), ("bar", "Bar"), ("kultur", "Kultur"),
                                            ("aussicht", "Aussicht"), ("sight", "Sehenswert"), ("park", "Natur"),
                                            ("shop", "Shopping"), ("erlebnis", "Erlebnis"), ("hotel", "Hotel")]
    /// Suchwort für Apples Ortssuche je Art (Aussicht hat keine Apple-Kategorie)
    static let artWort: [String: String] = ["essen": "Restaurant", "cafe": "Café", "bar": "Bar", "kultur": "Museum",
                                            "aussicht": "Aussichtspunkt", "sight": "Sehenswürdigkeit", "park": "Park",
                                            "shop": "Geschäft", "erlebnis": "Erlebnis", "hotel": "Hotel"]

    private var quelle: SuchQuelle { SuchQuelle(rawValue: quelleRoh) ?? .alle }
    private var frage: String { modell.text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            feld
                .padding(.horizontal, 18)
                .padding(.top, 10)
            filter
                .padding(.horizontal, 18)
                .padding(.top, 12)
            if frage.isEmpty, art != nil {
                artKapsel
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
            }
            ScrollView {
                inhalt
                    .padding(.horizontal, 18)
                    .padding(.top, 14)
                    .padding(.bottom, 30)
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .onChange(of: modell.text) { suchen() }
        .onChange(of: umkreis) { suchen(); artSuchen() }
        .onChange(of: ort) { suchen(); artSuchen() }
        .onChange(of: art) { artSuchen() }
    }

    // MARK: Kopf

    private var feld: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").font(.system(size: 17, weight: .light)).foregroundStyle(Farbe.leise)
                TextField("Orte, Adressen, Notizen", text: $modell.text)
                    .focused($fokus)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                if !modell.text.isEmpty {
                    Button { modell.text = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Farbe.leise)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Suchbegriff löschen")
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 46)
            .background(Color(.tertiarySystemFill), in: Capsule())
            if !xImKopf { SchliessenKnopf { schliessen() } }
        }
    }

    private var filter: some View {
        HStack(spacing: 22) {
            Menu {
                Picker("Suchen in", selection: $quelleRoh) {
                    ForEach(SuchQuelle.allCases) { q in
                        Text(q.name).tag(q.rawValue)
                    }
                }
            } label: { filterText(quelle.kurz, stark: true).fixedSize() }
            if quelle != .reise {
                Menu {
                    Picker("Suchen bei", selection: $ort) {
                        ForEach(orte, id: \.self) { o in Text(o.name).tag(o) }
                    }
                } label: { filterText(ort.name) }   // langer Reisezielname: einzeilig mit … (Ferdinand 16.12.2026)
                Menu {
                    Picker("Umkreis", selection: $umkreis) {
                        ForEach(Self.umkreise, id: \.0) { u in Text(u.1).tag(u.0) }
                    }
                } label: { filterText(Self.umkreise.first { $0.0 == umkreis }?.1 ?? "10 km").fixedSize() }
            }
            Spacer(minLength: 0)
        }
    }

    private func filterText(_ t: String, stark: Bool = false) -> some View {
        HStack(spacing: 5) {
            // nie zweizeilig: einzeilig, zu lang → mit … gekürzt (Ferdinand 16.12.2026)
            Text(t).font(.system(size: 16, weight: stark ? .semibold : .regular))
                .lineLimit(1).truncationMode(.tail)
            Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).fixedSize()
        }
        .foregroundStyle(stark ? Farbe.text : Farbe.leise)
    }

    private var orte: [SuchOrt] {
        var a: [SuchOrt] = [.kartenmitte, .standort]
        for z in seite.reiseModell.reise?.ziele ?? [] {
            if let la = z.breite, let lo = z.laenge, !z.name.isEmpty { a.append(.ziel(z.name, la, lo)) }
        }
        return a
    }

    /// Kategorien als Vorschlagszeilen, solange nichts getippt ist (Ferdinand 14.12.2026, Vorschlag 3, wie Apple Karten)
    private var artVorschlaege: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(Self.arten, id: \.0) { a in
                Button { withAnimation(Bewegung.ploppen) { art = a.0 } } label: {
                    HStack(spacing: 12) {
                        Image(systemName: Kategorie.symbol(a.0))
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Farbe.aufAkzent)
                            .frame(width: 34, height: 34)
                            .akzentFlaeche(Circle())
                        Text(a.1).font(.system(size: 16)).foregroundStyle(Farbe.text)
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(a.1) in der Nähe suchen")
                Divider().padding(.leading, 46)
            }
        }
    }

    /// Gewählte Kategorie als Kapsel mit × (zurück zu den Vorschlägen)
    private var artKapsel: some View {
        Button { withAnimation(Bewegung.ploppen) { art = nil } } label: {
            HStack(spacing: 6) {
                Image(systemName: Kategorie.symbol(art ?? "")).font(.system(size: 13, weight: .medium))
                Text(artName).font(.system(size: 14.5, weight: .semibold))
                Image(systemName: "xmark").font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(Farbe.aufAkzent)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .akzentFlaeche(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Kategorie \(artName) aufheben")
    }

    /// Hinweis ohne Suchbegriff je Quelle (Web srch.src: mine/neu/alle, Beobachter nur Orte der Reise)
    private var hinweis: String {
        let eigen = seite.istBeobachter ? "die Orte der Reise" : "deinen Plan und deine gemerkten Orte"
        switch quelle {
        case .reise: return "Durchsucht nur \(eigen)."
        case .neu: return "Findet neue Orte: die Punkte auf der Karte und weitere Orte – im gewählten Umkreis um „\(ort.name)“."
        case .alle:
            return "Durchsucht \(seite.istBeobachter ? "die Orte der Reise" : "deinen Plan, deine gemerkten Orte"), die Punkte auf der Karte und weitere Orte – im gewählten Umkreis um „\(ort.name)“."
        }
    }

    // MARK: Treffer

    @ViewBuilder private var inhalt: some View {
        let eigene = eigeneTreffer
        let neue = quelle == .reise ? [] : (frage.isEmpty ? artTreffer : modell.treffer).filter { t in !eigene.contains { $0.name == t.name } }
        if frage.isEmpty && art == nil {
            VStack(alignment: .leading, spacing: 14) {
                if quelle != .reise { artVorschlaege }
                if !verlauf.isEmpty {
                    // Web srlbl „Zuletzt gesucht“ mit Uhr-Symbol je Zeile
                    LazyVStack(alignment: .leading, spacing: 0) {
                        abschnitt("Zuletzt gesucht")
                        ForEach(verlauf, id: \.schluessel) { e in
                            zeile(name: e.n, unter: e.sub ?? "", kategorie: e.c ?? "", symbol: "clock") { verlaufOeffnen(e) }
                        }
                    }
                } else {
                    Text(hinweis)
                        .font(.system(size: 13.5))
                        .foregroundStyle(Farbe.leise)
                }
            }
        } else if eigene.isEmpty && neue.isEmpty {
            if modell.laedt { ProgressView().frame(maxWidth: .infinity) }
            else {
                Text(frage.isEmpty ? "Keine \(artName) in der Nähe. Gib einen Suchbegriff ein, um weiter zu suchen." : "Nichts gefunden.")
                    .font(.system(size: 15)).foregroundStyle(Farbe.leise)
            }
        } else {
            LazyVStack(alignment: .leading, spacing: 0) {
                if !eigene.isEmpty && quelle != .neu {
                    abschnitt("In deiner Reise")
                    ForEach(eigene) { o in
                        zeile(name: o.name, unter: o.adresse ?? Kategorie.name(o.kategorie), kategorie: o.kategorie) {
                            merken(.init(kind: "place", id: o.id, n: o.name, sub: o.adresse ?? Kategorie.name(o.kategorie), c: o.kategorie))
                            seite.zeigen(o)
                            schliessen()
                        }
                    }
                }
                if !neue.isEmpty {
                    abschnitt(frage.isEmpty ? "\(artName) in der Nähe · \(neue.count)" : "Weitere Orte")
                    ForEach(neue) { t in
                        zeile(name: t.name, unter: t.adresse, kategorie: t.kategorie, abstand: abstand(t)) {
                            merken(.init(kind: "poi", n: t.name, sub: t.adresse, la: t.breite, lo: t.laenge, c: t.kategorie, addr: t.adresse))
                            seite.$suchZiel.wrappedValue = t
                            schliessen()
                        }
                    }
                }
            }
        }
    }

    private var artName: String { Self.arten.first { $0.0 == art }?.1 ?? "Orte" }

    private func abschnitt(_ t: String) -> some View {
        Text(t).font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise)
            .padding(.top, 6).padding(.bottom, 4)
    }

    // MARK: Zuletzt gesucht (Web srHist/srHistAdd/srHistGo)

    private var verlauf: [SuchVerlauf.Eintrag] {
        let r = seite.reiseModell.reise
        return SuchVerlauf.sichtbar(SuchVerlauf.lesen(verlaufDaten)) { id in r?.orte[id] != nil }
    }

    private func merken(_ e: SuchVerlauf.Eintrag) {
        if let d = SuchVerlauf.daten(SuchVerlauf.hinzu(e, zu: SuchVerlauf.lesen(verlaufDaten))) { verlaufDaten = d }
    }

    private func verlaufOeffnen(_ e: SuchVerlauf.Eintrag) {
        merken(e)
        if e.kind == "place", let id = e.id, let o = seite.reiseModell.reise?.orte[id] {
            seite.zeigen(o)
        } else if let la = e.la, let lo = e.lo {
            seite.$suchZiel.wrappedValue = OrtTreffer(id: "verlauf|\(e.schluessel)", name: e.n, adresse: e.addr ?? e.sub ?? "",
                                                      breite: la, laenge: lo, kategorie: e.c ?? "sight")
        } else {
            return
        }
        schliessen()
    }

    private func zeile(name: String, unter: String, kategorie: String, abstand: String? = nil, symbol: String? = nil, aktion: @escaping () -> Void) -> some View {
        Button(action: aktion) {
            HStack(spacing: 12) {
                Image(systemName: symbol ?? Kategorie.symbol(kategorie)).font(.system(size: 16, weight: .light))
                    .foregroundStyle(Farbe.leise).frame(width: 34, height: 34)
                    .glassEffect(.regular, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(.system(size: 16)).foregroundStyle(Farbe.text).lineLimit(1)
                    if !unter.isEmpty { Text(unter).font(.system(size: 13)).foregroundStyle(Farbe.leise).lineLimit(1) }
                }
                Spacer(minLength: 0)
                if let abstand { Text(abstand).font(.system(size: 13)).foregroundStyle(Farbe.leise) }
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Orte der Reise, die zum Suchbegriff bzw. zur Art passen
    private var eigeneTreffer: [Ort] {
        guard quelle != .neu, let r = seite.reiseModell.reise else { return [] }
        let f = frage.lowercased()
        guard !f.isEmpty || art != nil else { return [] }
        return r.orte.values
            .filter { o in o.hatLage && !o.istPlatzhalter
                && (f.isEmpty || o.name.lowercased().contains(f) || (o.adresse?.lowercased().contains(f) ?? false))
                && (art == nil || o.kategorie == art) }
            .sorted { $0.name < $1.name }
            .prefix(30).map { $0 }
    }

    // MARK: Suche

    private var mitte: CLLocationCoordinate2D? {
        switch ort {
        case .kartenmitte: seite.steuerung.karte?.centerCoordinate
        case .standort: FreundeStandort.shared.ich ?? seite.steuerung.karte?.centerCoordinate
        case let .ziel(_, la, lo): CLLocationCoordinate2D(latitude: la, longitude: lo)
        }
    }

    private var region: MKCoordinateRegion? {
        guard let m = mitte, umkreis > 0 else { return nil }
        return MKCoordinateRegion(center: m, latitudinalMeters: Double(umkreis) * 2, longitudinalMeters: Double(umkreis) * 2)
    }

    private func suchen() {
        guard quelle != .reise else { return }
        modell.suchen(umgebung: region)
    }

    private func artSuchen() {
        artTreffer = []
        guard let a = art, quelle != .reise, let wort = Self.artWort[a] else { return }
        let anfrage = MKLocalSearch.Request()
        anfrage.naturalLanguageQuery = wort
        anfrage.resultTypes = .pointOfInterest
        if let region { anfrage.region = region }
        let gewollt = a
        Task {
            guard let antwort = try? await MKLocalSearch(request: anfrage).start(), art == gewollt else { return }
            artTreffer = antwort.mapItems.prefix(25).map(OrtSucheModell.treffer(aus:))
        }
    }

    private func abstand(_ t: OrtTreffer) -> String? {
        guard let m = mitte else { return nil }
        let d = CLLocation(latitude: m.latitude, longitude: m.longitude).distance(from: CLLocation(latitude: t.breite, longitude: t.laenge))
        return d < 1000 ? "\(Int((d / 10).rounded()) * 10) m" : String(format: "%.1f km", d / 1000).replacingOccurrences(of: ".", with: ",")
    }
}
