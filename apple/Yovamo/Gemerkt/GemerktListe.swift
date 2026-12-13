import SwiftUI
import MapKit
import YovamoKern

/// „Gemerkt“ einer Reise als Bereich von unten (Vorbild: Reiter Gemerkt der Web-App, Entwurf C2 vom 08.12.2026,
/// 17-wunschliste-reise.js `renderWish`/`gmHead`/`gmStMenu`/`gmSortMenu`). Nie „Wunschliste“ anzeigen (Regel 08.12.).
/// Oben Kategorien als runde Knöpfe (Mehrfachauswahl), darunter Stand (Offen/Schon eingeplant/Zurückgestellt) und Ordnen.
/// Tipp auf einen Ort = auf der Karte zeigen (`gewaehlt`). Mitreisende: Einplanen, Zurückstellen, Löschen,
/// Ort suchen und merken, Auf Tage verteilen, aus gemerkten Zielen übernehmen. Beobachter sehen Gemerkt nicht (Regel).
/// Schreiben nur über `ReiseModell.aendern` (ReiseSpeicher des Planer-Threads).
struct GemerktListe: View {
    let reise: Reise
    /// Tag für „nah am Tag“ (Karte: gewählter Tag), sonst heute bzw. erstes Ziel
    var tag: String? = nil
    let gewaehlt: (Ort) -> Void

    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @Environment(\.dismiss) private var schliessen
    @AppStorage("gemerkt.ordnung") private var ordnungRoh = GemerktOrdnung.kategorie.rawValue
    @State private var stand = GemerktStand.offen
    @State private var kategorien: Set<String> = []
    @State private var suche = ""
    @State private var einplanen: Ort?
    @State private var loeschen: Ort?
    @State private var sucheOffen = false
    @State private var verteilenOffen = false
    @State private var zieleOffen = false
    @State private var zieleSeite = false
    @State private var meldung: String?
    @State private var frage: Rueckfrage?

    private var aktuell: Reise { modell?.reise ?? reise }
    private var kannAendern: Bool { modell?.kannAendern ?? false }
    private var ordnung: GemerktOrdnung {
        let o = GemerktOrdnung(rawValue: ordnungRoh) ?? .kategorie
        return o == .ziel && aktuell.planZiele.count < 2 ? .kategorie : o
    }
    private var bezugTag: String? {
        if let tag { return tag }
        let h = heuteSchluessel()
        return aktuell.tage.first { $0.schluessel == h }?.schluessel
    }

    /// Stand + Suche (ohne Kategorie): Grundlage der Zähler an den Kategorie-Knöpfen
    private func basis(_ s: GemerktStand) -> [Ort] { aktuell.gemerkt(s).filter { Gemerkt.passt($0, suche: suche) } }
    private func gefiltert(_ s: GemerktStand) -> [Ort] {
        basis(s).filter { kategorien.isEmpty || kategorien.contains($0.kategorie) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    kategorieLeiste
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    standZeile
                        .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
                        .listRowBackground(Color.clear)
                }
                .listSectionSeparator(.hidden)
                let liste = gefiltert(stand)
                ForEach(aktuell.gemerktAbschnitte(liste, ordnung: ordnung, tag: bezugTag)) { a in
                    Section {
                        ForEach(a.orte) { o in zeile(o) }
                    } header: {
                        if !a.titel.isEmpty {
                            Text(ordnung == .kategorie ? (a.titel.isEmpty ? "Ohne Kategorie" : Kategorie.name(a.titel)) : a.titel)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .searchable(text: $suche, placement: .navigationBarDrawer(displayMode: .automatic), prompt: "In Gemerkt suchen …")
            .overlay { leer }
            .navigationTitle("Gemerkt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { mehrMenue }
                if kannAendern {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { sucheOffen = true } label: { Image(systemName: "plus") }
                            .accessibilityLabel("Ort suchen und merken")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() }
                }
            }
            .navigationDestination(isPresented: $zieleSeite) { ZieleSeite() }
            .sheet(item: $einplanen) { o in
                TagWahlBlatt(reise: aktuell, ort: o) { k in reiseAendern(.einplanen(ort: o.id, tag: k), modell, frage: $frage, meldung: $meldung) }
            }
            .sheet(isPresented: $sucheOffen) {
                OrtSucheAnsicht(titel: "Ort merken", umgebung: umgebung) { t in merken(t) }
            }
            .sheet(isPresented: $verteilenOffen) {
                VerteilenBlatt(reise: aktuell, pool: gefiltert(.offen)) { v in
                    reiseAendern(.gemerkt(v.alsAenderung), modell, frage: $frage, meldung: $meldung)
                }
            }
            .sheet(isPresented: $zieleOffen) {
                ZieleUebernehmenBlatt(reise: aktuell).environment(modell)
            }
            .confirmationDialog("Ort löschen?", isPresented: Binding(get: { loeschen != nil }, set: { if !$0 { loeschen = nil } }),
                                titleVisibility: .visible, presenting: loeschen) { o in
                Button("Löschen", role: .destructive) { reiseAendern(.gemerkt(.loeschen(ort: o.id)), modell, frage: $frage, meldung: $meldung) }
            } message: { o in
                Text("„\(o.name)“ wird aus der Reise entfernt.")
            }
            .speicherMeldung($meldung)
            .rueckfrage($frage, meldung: $meldung, modell: modell)
        }
    }

    // MARK: Kopf

    /// Kategorien als runde Knöpfe mit Zahl, „Alle“ vorn (`gmHead`)
    private var kategorieLeiste: some View {
        let b = basis(stand)
        var zahl: [String: Int] = [:]
        for o in b { zahl[o.kategorie, default: 0] += 1 }
        let sichtbar = Gemerkt.kategorien.filter { (zahl[$0] ?? 0) > 0 || kategorien.contains($0) }
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 14) {
                KategorieKnopf(symbol: "list.bullet", titel: "Alle", zahl: b.count, an: kategorien.isEmpty) {
                    kategorien = []
                }
                ForEach(sichtbar, id: \.self) { k in
                    KategorieKnopf(symbol: Kategorie.symbol(k), titel: Self.kurzName(k), zahl: zahl[k] ?? 0, an: kategorien.contains(k)) {
                        if kategorien.contains(k) { kategorien.remove(k) } else { kategorien.insert(k) }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
        }
        .sensoryFeedback(.selection, trigger: kategorien)
    }

    static func kurzName(_ k: String) -> String {
        String(Kategorie.name(k).components(separatedBy: " & ").first ?? Kategorie.name(k))
    }

    /// Leise Zeile: Stand-Menü links, Ordnen rechts (`gm-line`)
    private var standZeile: some View {
        HStack {
            Menu {
                Picker("Anzeigen", selection: $stand) {
                    ForEach(GemerktStand.allCases) { s in
                        Text("\(s.titel) · \(gefiltert(s).count)").tag(s)
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text("\(stand.titel) · \(gefiltert(stand).count)").font(.system(size: 15, weight: .semibold))
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(Farbe.text)
            }
            Spacer()
            Menu {
                Picker("Ordnen nach", selection: $ordnungRoh) {
                    ForEach(GemerktOrdnung.allCases.filter { $0 != .ziel || aktuell.planZiele.count > 1 }) { o in
                        Text(o.titel).tag(o.rawValue)
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text("Nach ").foregroundStyle(Farbe.leise) + Text(ordnung.titel).foregroundStyle(Farbe.text).bold()
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(Farbe.leise)
                }
                .font(.system(size: 14))
            }
        }
        .padding(.vertical, 2)
    }

    /// Aktionen (`gmSortMenu` › Aktionen)
    private var mehrMenue: some View {
        Menu {
            if kannAendern {
                Button { verteilenOffen = true } label: { Label("Auf Tage verteilen", systemImage: "calendar") }
                    .disabled(aktuell.tage.count < 2 || gefiltert(.offen).isEmpty)
                Button { zieleOffen = true } label: { Label("Aus deinen Zielen übernehmen", systemImage: "square.and.arrow.down") }
            }
            Button { zieleSeite = true } label: { Label("Gemerkte Ziele", systemImage: "bookmark") }
            let zeigt = gefiltert(stand)
            if let url = GemerktTeilen.link(name: aktuell.name, von: ProfilLader.shared.profil(modell?.ich ?? "")?.name ?? "", orte: zeigt) {
                ShareLink(item: url, subject: Text(aktuell.name), message: Text(GemerktTeilen.text(name: aktuell.name, anzahl: min(zeigt.count, 80)))) {
                    Label("Angezeigte als Link teilen", systemImage: "square.and.arrow.up")
                }
            }
        } label: {
            Image(systemName: "ellipsis")
        }
        .accessibilityLabel("Mehr")
    }

    // MARK: Zeilen

    private func zeile(_ o: Ort) -> some View {
        let k = aktuell.gemerktTag(o.id)
        let t = k.flatMap { s in aktuell.tage.first { $0.schluessel == s } }
        let bezug = aktuell.gemerktBezug(tag: bezugTag)
        var unter: [String] = []
        if let t { unter.append("Tag \(t.nummer) · \(Datum.kurz(t.schluessel))") }
        if ordnung != .kategorie, let n = KategorieName.text(o) { unter.append(n) }
        if let d = Reise.gemerktEntfernung(o, bezug), ordnung == .entfernung || d < 200_000 { unter.append(Geo.text(d)) }
        if unter.isEmpty, let a = o.adresse { unter.append(a) }
        return Button {
            gewaehlt(o)
            schliessen()
        } label: {
            HStack(spacing: 12) {
                if let t { TagKreis(nummer: t.nummer, groesse: 32) } else { SymbolKreis(symbol: Kategorie.symbol(o)) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(o.name.isEmpty ? "Ohne Namen" : o.name)
                        .font(.system(size: 15.5, weight: .medium))
                        .foregroundStyle(Farbe.text)
                    if !unter.isEmpty {
                        Text(unter.joined(separator: " · ")).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(1)
                    }
                    if let n = o.roh["note"]?.text, !n.isEmpty {
                        Text(n).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            if kannAendern {
                if k == nil {
                    Button { einplanen = o } label: { Label("Einplanen", systemImage: "calendar.badge.plus") }
                        .tint(Farbe.akzent)
                } else {
                    Button { reiseAendern(.stoppEntfernen(ort: o.id), modell, frage: $frage, meldung: $meldung) } label: {
                        Label("Zurück zu Gemerkt", systemImage: "arrow.uturn.backward")
                    }
                    .tint(Farbe.akzent)
                }
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if kannAendern {
                Button { loeschen = o } label: { Label("Löschen", systemImage: "trash") }
                    .tint(Farbe.loeschen)
                if k == nil {
                    let park = o.roh["park"]?.istWahr ?? false
                    Button { zurueckstellen(o, !park) } label: {
                        Label(park ? "Wieder merken" : "Zurückstellen", systemImage: park ? "bookmark" : "moon.zzz")
                    }
                    .tint(.gray)
                }
            }
        }
        .contextMenu {
            Button { gewaehlt(o); schliessen() } label: { Label("Auf der Karte zeigen", systemImage: "map") }
            if kannAendern {
                if k == nil {
                    Button { einplanen = o } label: { Label("Einplanen", systemImage: "calendar.badge.plus") }
                    let park = o.roh["park"]?.istWahr ?? false
                    Button { zurueckstellen(o, !park) } label: {
                        Label(park ? "Wieder merken" : "Zurückstellen", systemImage: park ? "bookmark" : "moon.zzz")
                    }
                } else {
                    Button { reiseAendern(.stoppEntfernen(ort: o.id), modell, frage: $frage, meldung: $meldung) } label: {
                        Label("Zurück zu Gemerkt", systemImage: "arrow.uturn.backward")
                    }
                }
                Button(role: .destructive) { loeschen = o } label: { Label("Löschen", systemImage: "trash") }
            }
        }
    }

    @ViewBuilder private var leer: some View {
        if gefiltert(stand).isEmpty {
            if !suche.isEmpty || !kategorien.isEmpty {
                ContentUnavailableView {
                    Label("Nichts gefunden", systemImage: "magnifyingglass")
                } actions: {
                    Button("Filter zurücksetzen") { suche = ""; kategorien = [] }
                }
            } else {
                switch stand {
                case .offen:
                    ContentUnavailableView("Noch nichts gemerkt", systemImage: "bookmark",
                                           description: Text(kannAendern ? "Mit + einen Ort suchen und merken." : "Gemerkte Orte erscheinen hier."))
                case .eingeplant:
                    ContentUnavailableView("Nichts eingeplant", systemImage: "calendar")
                case .zurueckgestellt:
                    ContentUnavailableView("Nichts zurückgestellt", systemImage: "moon.zzz")
                }
            }
        }
    }

    // MARK: Aktionen

    private func zurueckstellen(_ o: Ort, _ an: Bool) {
        reiseAendern(.gemerkt(.zurueckstellen(ort: o.id, an: an)), modell, frage: $frage, meldung: $meldung)
    }

    /// Suchgebiet: um den Bezug (Tag/Unterkunft/Ziel)
    private var umgebung: MKCoordinateRegion? {
        guard let l = aktuell.gemerktBezug(tag: bezugTag).first else { return nil }
        return MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: l.breite, longitude: l.laenge),
                                  latitudinalMeters: 30_000, longitudinalMeters: 30_000)
    }

    /// Gesuchten Ort merken; gibt es ihn schon (gleicher Name, unter 120 m, wie `samePl`), nur Hinweis bzw. wieder merken
    private func merken(_ t: OrtTreffer) {
        let neu = Lage(breite: t.breite, laenge: t.laenge)
        if let da = aktuell.orte.values.first(where: { o in
            guard !o.istPlatzhalter, let l = Lage.von(o.roh) else { return false }
            return l.entfernung(neu) < 120 && GemerktZiele.schluessel(o.name) == GemerktZiele.schluessel(t.name)
        }) {
            let wurzel = da.unterortVon ?? da.id
            if let k = aktuell.tag(von: wurzel) {
                meldung = "„\(da.name)“ ist schon am \(Datum.kurz(k)) eingeplant."
            } else if da.roh["park"]?.istWahr ?? false {
                zurueckstellen(da, false)
            } else {
                meldung = "„\(da.name)“ ist schon gemerkt."
            }
            return
        }
        let a = ReiseAenderung.ortAnlegen(id: ReiseBearbeiten.neueId(), eintrag: JSONWert(beliebig: t.placesEintrag), tag: nil)
        reiseAendern(a, modell, frage: $frage, meldung: $meldung)
    }
}

/// Runder Kategorie-Knopf mit Name und Zahl (`gmc`)
private struct KategorieKnopf: View {
    let symbol: String
    let titel: String
    let zahl: Int
    let an: Bool
    let tipp: () -> Void
    var body: some View {
        Button(action: tipp) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .symbolVariant(an ? .fill : .none)
                    .font(.system(size: 17, weight: .regular))
                    .foregroundStyle(an ? Color.white : Farbe.leise)
                    .frame(width: 46, height: 46)
                    .background(an ? Farbe.akzent : Farbe.feld, in: Circle())
                Text(titel).font(.system(size: 11.5, weight: an ? .semibold : .regular)).foregroundStyle(Farbe.text).lineLimit(1)
                Text("\(zahl)").font(.system(size: 11)).foregroundStyle(Farbe.leise)
            }
            .frame(minWidth: 54)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(an ? .isSelected : [])
        .accessibilityLabel("\(titel), \(zahl)")
    }
}
