import SwiftUI
import FirebaseAuth
import MapKit
import YovamoKern

/// Gemerkte Ziele, Aufbau wie der Profil-Reiter „Ziele“ der Web-App (07-ziele-suche.js): Feld „Link oder Name einfügen“,
/// Ziele als Kacheln (Kürzel groß auf der Ziel-Farbe, darunter Name und „n gemerkt“), Kachel „+ Neues Ziel“.
/// Einstieg: `ZieleSeite()` (Profil oder Gemerkt › Aktionen). Tipp auf ein Ziel öffnet die Zielseite.
struct ZieleSeite: View {
    @State private var ziele = ZieleModell.shared
    @State private var neu = false
    @State private var meldung: String?
    @State private var dateiWahl = false
    @State private var importDatei: ZielImportStart?
    @State private var importHinweis = ZielImportHinweis.shared
    /// nur für den Bildvergleich
    var vorschau: [Reise]? = nil

    private var liste: [Reise] { vorschau ?? ziele.ziele }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                LinkMerkenFeld()
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)], spacing: 14) {
                    ForEach(liste, id: \.id) { z in
                        NavigationLink(value: ZielZiel(id: z.id)) { ZielKachel(ziel: z) }
                            .buttonStyle(.plain)
                    }
                    Button { neu = true } label: {
                        VStack(spacing: 8) {
                            Image(systemName: "plus").font(.system(size: 22, weight: .medium)).foregroundStyle(Farbe.aufAkzent)
                                .frame(width: 46, height: 46).akzentFlaeche(Circle())
                            Text("Neues Ziel").font(.system(size: 16, weight: .semibold)).foregroundStyle(Farbe.text)
                            Text("Stadt, Region oder Land").font(.footnote).foregroundStyle(Farbe.leise).multilineTextAlignment(.center).padding(.horizontal, 8)
                        }
                        .frame(maxWidth: .infinity).frame(height: 214)
                        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(Farbe.leise.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])))
                    }
                    .buttonStyle(.plain)
                    // Web: Kachel „Liste importieren“ (`ziPick` ohne Ziel) – jeder Ort ins passende Ziel, sonst neues Ziel nach Stadt
                    Button { dateiWahl = true } label: {
                        VStack(spacing: 8) {
                            Image(systemName: "square.and.arrow.down").font(.system(size: 20, weight: .medium)).foregroundStyle(Farbe.akzent)
                                .frame(width: 46, height: 46).background(Farbe.akzent.opacity(0.12), in: Circle())
                            Text("Liste importieren").font(.system(size: 16, weight: .semibold)).foregroundStyle(Farbe.text)
                            Text("Google Maps, KML, GPX, CSV").font(.footnote).foregroundStyle(Farbe.leise).multilineTextAlignment(.center).padding(.horizontal, 8)
                        }
                        .frame(maxWidth: .infinity).frame(height: 214)
                        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(Farbe.leise.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .scrollGrundAus()
        .background(Farbe.grund)
        .overlay {
            if vorschau == nil && ziele.laedt && ziele.ziele.isEmpty { ProgressView() }
        }
        .navigationTitle("Ziele")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: ZielZiel.self) { z in ZielDetail(id: z.id) }
        .sheet(isPresented: $neu) { Group {
            OrtSucheAnsicht(titel: "Neues Ziel") { t in
                Task { meldung = await ziele.neuesZiel(name: t.name, lage: Lage(breite: t.breite, laenge: t.laenge)) }
            }
        }.blattGrund() }
        .speicherMeldung($meldung)
        .fileImporter(isPresented: $dateiWahl, allowedContentTypes: ZielImportDatei.arten) { r in
            guard case .success(let url) = r else { return }
            switch ZielImportDatei.lesen(url) {
            case .fehler(let f): meldung = f
            case .orte(let q, let orte, let gekuerzt):
                if orte.isEmpty { meldung = "In der Datei wurden keine Orte gefunden." } else { importDatei = ZielImportStart(quelle: q, orte: orte, gekuerzt: gekuerzt) }
            }
        }
        .sheet(item: $importDatei) { d in
            ZielImportBlatt(ziel: nil, modell: nil, quelle: d.quelle, gekuerzt: d.gekuerzt, start: d.orte)
        }
        .alert("Importiert", isPresented: Binding(get: { importHinweis.text != nil }, set: { if !$0 { importHinweis.text = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(importHinweis.text ?? "") }
        .task { if vorschau == nil { ziele.starten(uid: eigeneUid()) } }
    }
}

nonisolated struct ZielZiel: Hashable, Sendable { let id: String }

/// Farbe eines Ziels wie `tripColor` (ohne Titelbild): fest aus der ID
nonisolated enum ZielFarbe {
    static let farben: [UInt32] = [0x8DA4D0, 0x9D9BCB, 0xAC98D0, 0xD69189, 0xD8A06C, 0x7FB0B4, 0x86B496, 0xA3A3A8]
    static func von(_ id: String) -> Color {
        var h: UInt32 = 0
        for c in id.unicodeScalars { h = h &* 31 &+ c.value }
        return Color(hex: farben[Int(h % UInt32(farben.count))])
    }
    /// Kürzel groß auf der Kachel (`tripInitials`)
    static func kuerzel(_ name: String) -> String {
        let w = name.split(separator: " ")
        if w.count > 1 { return w.prefix(2).compactMap(\.first).map(String.init).joined().uppercased() }
        return String(name.prefix(2)).uppercased()
    }
}

/// Kachel eines Ziels (`pf-trip zt`): Kürzel auf Farbverlauf, unten Name und „n gemerkt“
struct ZielKachel: View {
    let ziel: Reise
    var body: some View {
        let n = ZielDetail.offen(ziel).count
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [ZielFarbe.von(ziel.id), ZielFarbe.von(ziel.id).mix(with: .black, by: 0.45)], startPoint: .top, endPoint: .bottom)
            Text(ZielFarbe.kuerzel(ziel.name))
                .font(.system(size: 52, weight: .semibold)).foregroundStyle(.white.opacity(0.92))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.bottom, 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(ziel.name.isEmpty ? "Ziel" : ziel.name).font(.system(size: 17, weight: .semibold)).lineLimit(1)
                Text("\(n) gemerkt").font(.footnote).opacity(0.85)
            }
            .foregroundStyle(.white)
            .padding(12)
        }
        .frame(height: 214)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// Feld „Link oder Name einfügen …“ (`zLinkHTML`/`zLinkParse`/`zLinkRun`): beim Tippen (350 ms) Treffer mit **Merken**;
/// Google-Maps-/Apple-Karten-Link liefert Name und Lage, Instagram/TikTok/Kurzlinks zeigen den Hinweis der Web-App,
/// der Link wird als Quelle `src` gespeichert. Auf der Zielseite nur Treffer im Gebiet (wenn es welche gibt).
/// Ein Link `#liste=…` öffnet die geteilte Liste.
struct LinkMerkenFeld: View {
    var zielName: String? = nil
    /// Gebiete des Ziels (Zielseite) für Suche und Filter
    var gebiete: [JSONWert] = []
    @State private var text = ""
    @State private var ziele = ZieleModell.shared
    @State private var hinweis: String?
    @State private var laeuft = false
    @State private var liste: ListeEmpfangenWahl?
    @State private var treffer: [OrtTreffer] = []
    @State private var notiz = ""
    @State private var quelle = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "bookmark").fein(16).foregroundStyle(Farbe.leise)
                TextField("Link oder Name einfügen …", text: $text)
                    .submitLabel(.search)
                if laeuft { ProgressView() }
            }
            .padding(.horizontal, 16).frame(height: 50)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            if !notiz.isEmpty {
                Text(notiz).font(.footnote).foregroundStyle(Farbe.leise).padding(.horizontal, 4)
            }
            if !treffer.isEmpty {
                VStack(spacing: 0) {
                    ForEach(treffer) { t in
                        let da = GemerktZiele.finden(ziele.ziele, .objekt(["n": .text(t.name), "la": .zahl(t.breite), "lo": .zahl(t.laenge)]))
                        HStack(spacing: 12) {
                            SymbolKreis(symbol: Kategorie.symbol(t.kategorie))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(t.name).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text).lineLimit(1)
                                Text(da.map { "schon gemerkt in „\($0.ziel.name)“" } ?? t.adresse)
                                    .font(.footnote).foregroundStyle(Farbe.leise).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                            if da == nil {
                                Button("Merken") { merken(t) }
                                    .font(.system(size: 14, weight: .semibold))
                                    .buttonStyle(.glass)
                            }
                        }
                        .padding(.horizontal, 14).padding(.vertical, 9)
                    }
                }
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
        }
        .task(id: text) { await suchen(text) }
        .alert("Gemerkt", isPresented: Binding(get: { hinweis != nil }, set: { if !$0 { hinweis = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(hinweis ?? "") }
        .sheet(item: $liste) { w in ListeEmpfangenBlatt(geteilt: w.geteilt, modell: nil) { hinweis = $0 } }
    }

    private var mitte: Lage? { gebiete.compactMap(Lage.aus).first }

    /// `zLinkRun`
    private func suchen(_ v: String) async {
        guard !v.trimmingCharacters(in: .whitespaces).isEmpty else { treffer = []; notiz = ""; quelle = ""; return }
        try? await Task.sleep(for: .milliseconds(350))
        guard !Task.isCancelled else { return }
        // geteilte Liste (`#liste=…`, Web `lkCheck`)
        switch ListeEmpfangen.pruefen(v) {
        case .liste(let g): liste = ListeEmpfangenWahl(geteilt: g); text = ""; return
        case .kaputt: hinweis = ListeEmpfangen.kaputtText; return
        case .keinLink: break
        }
        let r = LinkEingabe.lesen(v)
        if !r.quelle.isEmpty { quelle = r.quelle }
        notiz = r.hinweis
        if let l = r.lage {
            treffer = [OrtTreffer(id: "link", name: r.name.isEmpty ? "Ort aus dem Link" : r.name, adresse: r.name.isEmpty ? "Lage aus dem Link" : "aus dem Link",
                                  breite: l.breite, laenge: l.laenge, kategorie: "sight")]
            return
        }
        guard r.name.count >= 2 else { treffer = []; return }
        laeuft = true
        defer { laeuft = false }
        let a = MKLocalSearch.Request()
        a.naturalLanguageQuery = r.name
        if let m = mitte {
            a.region = MKCoordinateRegion(center: .init(latitude: m.breite, longitude: m.laenge), latitudinalMeters: 60_000, longitudinalMeters: 60_000)
        }
        let alle = ((try? await MKLocalSearch(request: a).start())?.mapItems ?? []).prefix(6).map { OrtSucheModell.treffer(aus: $0) }
        guard !Task.isCancelled else { return }
        let imGebiet = alle.filter { t in gebiete.contains { GemerktZiele.imGebiet($0, Lage(breite: t.breite, laenge: t.laenge)) } }
        treffer = imGebiet.isEmpty ? Array(alle) : imGebiet
        if treffer.isEmpty && notiz.isEmpty { notiz = "Nichts gefunden. Versuche es mit einem anderen Namen." }
    }

    /// `zLinkAdd`: mit Quelle `src`
    private func merken(_ t: OrtTreffer) {
        var e = t.placesEintrag
        if !quelle.isEmpty { e["src"] = quelle }
        laeuft = true
        Task {
            defer { laeuft = false }
            hinweis = await ziele.merken(JSONWert(beliebig: e))
            text = ""; treffer = []; notiz = ""; quelle = ""
        }
    }
}

/// Zielseite (Web `zDetailHTML`, Aufbau wie die Reiseseite): Titelbild mit Kürzel über die ganze Breite (‹ und Tavi oben),
/// Kapsel „Ziel · n gemerkt“ und „Nur du“, runde Knöpfe Karte (blau) · Reise planen · Tipps holen · Teilen · Ankündigen,
/// Feld „Link oder Name einfügen“, „Gemerkt · n“ (neueste zuerst, 4 sichtbar, „Alle n anzeigen“) mit Kategorie-Menü
/// und Zeilen mit × (Löschen mit Rückfrage), darunter „Reisen hierhin“.
struct ZielDetail: View {
    let id: String
    /// nur für den Bildvergleich
    var vorschau: Reise? = nil
    @State private var ziele = ZieleModell.shared
    @State private var loeschen: Ort?
    @State private var meldung: String?
    @State private var kategorie: String?
    @State private var alle = false
    @State private var planen = false
    @State private var tipps = false
    @State private var einstellungen = false
    @State private var dateiWahl = false
    /// Filter „Importiert“ (`zImpF`)
    @State private var nurImportiert = false
    @State private var importDatei: ZielImportStart?
    /// Reisen im Gebiet, geladen für „Besucht auf Reisen“ (Web `zVisited` braucht die ganzen Reisen)
    @State private var besuchtModelle: [String: ReiseModell] = [:]
    @Environment(\.dismiss) private var zurueck
    /// Haupt-Thread: Karte zeigt das Ziel (Web `zmap`)
    @Environment(\.zielAufKarte) private var zielAufKarte

    /// gemerkte Orte, neueste zuerst (Web: `at` absteigend, dann Name)
    static func offen(_ z: Reise) -> [Ort] {
        z.orte.values.filter { $0.unterortVon == nil && !$0.istPlatzhalter }.sorted { a, b in
            let x = a.roh["at"]?.zahl ?? 0, y = b.roh["at"]?.zahl ?? 0
            return x != y ? x > y : Gemerkt.norm(a.name) < Gemerkt.norm(b.name)
        }
    }

    var body: some View {
        let m = ziele.modelle[id]
        let z = vorschau ?? m?.reise
        let kann = m?.kannAendern ?? (vorschau != nil)
        ScrollView {
            if let z {
                VStack(spacing: 0) {
                    kopf(z)
                    VStack(alignment: .leading, spacing: 16) {
                        HStack {
                            Label("Ziel · \(Self.offen(z).count) gemerkt", systemImage: "circle.fill")
                                .labelStyle(ZielKapselStil())
                            Spacer()
                            Label("Nur du", systemImage: "person.2").font(.footnote).foregroundStyle(Farbe.leise)
                        }
                        knoepfe(z)
                        LinkMerkenFeld(zielName: z.name, gebiete: z.roh["orte"]?.liste ?? [])
                        gemerkt(z, kann: kann, modell: m)
                        reisenHierhin(z)
                        besucht(z)
                        if kann { mehr }
                    }
                    .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 32)
                }
            }
        }
        .scrollGrundAus()
        .background(Farbe.grund)
        .ignoresSafeArea(edges: .top)
        .overlay {
            if z == nil { ProgressView() }
        }
        // Tavi-Hinweis unter dem Kopf statt Popover am Toolbar-Knopf (iOS 26: Popover sitzt falsch und sperrt Zurück)
        .overlay(alignment: .topTrailing) {
            if let z { TaviHinweisBlase(kontext: .ziel(name: z.name, gemerkt: Self.offen(z).count, reiseGeplant: !ziele.reisenIn(z).isEmpty, id: z.id)) }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Tavi im Kopf der Zielseite (Web 28-tavi-bereiche.js, docs/funktionen/08 Nr. 1); „Reise dorthin geplant“ = zTripsIn
            if let z {
                ToolbarItem(placement: .topBarTrailing) {
                    TaviKnopf(kontext: .ziel(name: z.name, gemerkt: Self.offen(z).count, reiseGeplant: !ziele.reisenIn(z).isEmpty, id: z.id), groesse: 32, mitBlase: false)
                }
                // eigener Glas-Kreis: ohne das legt iOS 26 noch die Leisten-Kapsel dahinter (doppelt, Ferdinand 16.12., FALLEN 11)
                .sharedBackgroundVisibility(.hidden)
                if m != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { einstellungen = true } label: { Image(systemName: "gearshape") }
                            .accessibilityLabel("Ziel-Einstellungen")
                    }
                }
            }
        }
        .navigationDestination(isPresented: $einstellungen) {
            if let m { ZielEinstellungen(modell: m) { einstellungen = false; zurueck() } }
        }
        .task(id: z.map { ziele.reisenIn($0).map(\.id) } ?? []) { besuchtLaden(z) }
        .fileImporter(isPresented: $dateiWahl, allowedContentTypes: ZielImportDatei.arten) { r in
            guard case .success(let url) = r else { return }
            switch ZielImportDatei.lesen(url) {
            case .fehler(let f): meldung = f
            case .orte(let q, let orte, let gekuerzt):
                if orte.isEmpty { meldung = "In der Datei wurden keine Orte gefunden." } else { importDatei = ZielImportStart(quelle: q, orte: orte, gekuerzt: gekuerzt) }
            }
        }
        .sheet(item: $importDatei) { d in
            if let m, let z { ZielImportBlatt(ziel: z, modell: m, quelle: d.quelle, gekuerzt: d.gekuerzt, start: d.orte) }
        }
        .sheet(isPresented: $planen) {
            // Web `zPlanTrip`: Name = Zielname, Reiseziele = Gebiete des Ziels (Planer-Schnittstelle 7ecbd25b)
            if let z {
                NeueReiseBlatt(uid: eigeneUid(), vorlageName: z.name, vorlageZiele: (z.roh["orte"]?.liste ?? []).compactMap { g in
                    Lage.aus(g).map { l in ReiseAnlegen.Ziel(name: g["n"]?.text.flatMap { $0.isEmpty ? nil : $0 } ?? z.name, breite: l.breite, laenge: l.laenge) }
                })
            }
        }
        .sheet(isPresented: $tipps) {
            if let z { TippsHolenBlatt(name: z.name, untertitel: "Ziel · \(Self.offen(z).count) Orte gemerkt") }
        }
        .confirmationDialog("Ort löschen?", isPresented: Binding(get: { loeschen != nil }, set: { if !$0 { loeschen = nil } }),
                            titleVisibility: .visible, presenting: loeschen) { o in
            Button("Löschen", role: .destructive) {
                Task { meldung = await m?.aendern(.gemerkt(.loeschen(ort: o.id))) }
            }
        } message: { o in
            Text("„\(o.name)“ wird aus dem Ziel entfernt.")
        }
        .speicherMeldung($meldung)
    }

    /// Großes Kürzel auf der Ziel-Farbe über die ganze Breite bis unter die Statusleiste, unten Name und Gebiet (`zHero`)
    private func kopf(_ z: Reise) -> some View {
        let gebiet = (z.roh["orte"]?.liste ?? []).compactMap { $0["n"]?.text }.filter { !$0.isEmpty }.joined(separator: ", ")
        return ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [ZielFarbe.von(z.id).mix(with: .white, by: 0.1), ZielFarbe.von(z.id).mix(with: .black, by: 0.5)], startPoint: .top, endPoint: .bottom)
            Text(ZielFarbe.kuerzel(z.name)).font(.system(size: 76, weight: .semibold)).foregroundStyle(.white.opacity(0.55))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            VStack(alignment: .leading, spacing: 2) {
                Text(z.name.isEmpty ? "Ziel" : z.name).font(.system(size: 28, weight: .semibold))
                Text(gebiet.isEmpty ? "Gebiet noch nicht festgelegt" : gebiet).font(.subheadline).opacity(0.85)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 20).padding(.bottom, 18)
        }
        .frame(height: 290)
        .clipped()
    }

    /// Runde Knöpfe (`rsp-bs`): Reise planen · Tipps holen (mit Freunden) · Teilen (mit Orten)
    @ViewBuilder private func knoepfe(_ z: Reise) -> some View {
        let orte = Self.offen(z)
        HStack(alignment: .top, spacing: 0) {
            if let zielAufKarte {
                Button { zielAufKarte(z.id) } label: { ZielRundKnopfInhalt(symbol: "map", text: "Karte", haupt: true) }
                    .buttonStyle(.plain).frame(maxWidth: .infinity)
            }
            Button { planen = true } label: { ZielRundKnopfInhalt(symbol: "calendar", text: "Reise planen", haupt: zielAufKarte == nil) }
                .buttonStyle(.plain).frame(maxWidth: .infinity)
            if vorschau != nil || !FreundeModell.shared.kreis.freunde.isEmpty {
                Button { tipps = true } label: { ZielRundKnopfInhalt(symbol: "lightbulb", text: "Tipps holen", haupt: false) }
                    .buttonStyle(.plain).frame(maxWidth: .infinity)
            }
            let offene = Sichtbarkeit.fuerLink(orte, z.roh)
            if offene.contains(where: { Lage.aus($0.roh) != nil }), let url = GemerktTeilen.link(name: z.name, von: "", orte: offene) {
                ShareLink(item: url) { ZielRundKnopfInhalt(symbol: "square.and.arrow.up", text: "Teilen", haupt: false) }
                    .buttonStyle(.plain).frame(maxWidth: .infinity)
            }
            if vorschau == nil {
                // Teilen-Thread: Ziel ankündigen bzw. Tipps (Web zAnTile/anBtnInfo), neben „Teilen“
                ZielAnkuendigenKnopf(zielId: z.id).labelStyle(RundBeschriftet()).buttonStyle(.plain).frame(maxWidth: .infinity)
            }
        }
    }

    @ViewBuilder private func gemerkt(_ z: Reise, kann: Bool, modell m: ReiseModell?) -> some View {
        let alleOrte = Self.offen(z)
        let mitImport = alleOrte.contains { $0.roh["imp"] != nil }
        let gezeigt = alleOrte.filter { (kategorie == nil || $0.kategorie == kategorie) && (!nurImportiert || !mitImport || $0.roh["imp"] != nil) }
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Gemerkt · \(gezeigt.count)" + (gezeigt.count != alleOrte.count ? " von \(alleOrte.count)" : ""))
                    .font(.footnote.weight(.medium)).foregroundStyle(Farbe.leise)
                Spacer()
                if alleOrte.count > 1 {
                    Menu {
                        Picker("Kategorie", selection: $kategorie) {
                            Text("Alle Kategorien").tag(String?.none)
                            ForEach(Gemerkt.kategorien.filter { k in alleOrte.contains { $0.kategorie == k } }, id: \.self) { k in
                                Text(Kategorie.name(k)).tag(String?.some(k))
                            }
                        }
                        if mitImport { Toggle("Nur importierte", isOn: $nurImportiert) }
                    } label: {
                        HStack(spacing: 3) {
                            Text(kategorie.map(Kategorie.name) ?? "Alle Kategorien")
                            Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold))
                        }
                        .font(.footnote).foregroundStyle(Farbe.leise)
                    }
                }
            }
            .padding(.horizontal, 4)
            if gezeigt.isEmpty {
                Text(alleOrte.isEmpty ? "Noch nichts gemerkt. Füge oben einen Link oder Namen ein oder tippe auf der Karte, in Entdecken oder im Chat auf das Merken-Zeichen."
                                      : "Keine gemerkten Orte in dieser Auswahl.")
                    .font(.footnote).foregroundStyle(Farbe.leise).padding(.horizontal, 4)
            } else {
                VStack(spacing: 0) {
                    let sichtbar = alle ? gezeigt : Array(gezeigt.prefix(4))
                    ForEach(Array(sichtbar.enumerated()), id: \.element.id) { i, o in
                        if i > 0 { Divider().padding(.leading, 66) }
                        zeile(o, kann: kann)
                    }
                    if gezeigt.count > 4 {
                        Divider()
                        Button { withAnimation(Bewegung.ruhig) { alle.toggle() } } label: {
                            Text(alle ? "Weniger anzeigen" : "Alle \(gezeigt.count) anzeigen")
                                .font(.system(size: 15, weight: .medium)).foregroundStyle(Farbe.akzent)
                                .frame(maxWidth: .infinity).padding(.vertical, 12)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
    }

    /// „Reisen hierhin“ (`zTripsIn`): eigene Reisen in diesem Gebiet, neueste zuerst
    @ViewBuilder private func reisenHierhin(_ z: Reise) -> some View {
        let tr = ziele.reisenIn(z).sorted { $0.start > $1.start }
        if !tr.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Reisen hierhin").font(.footnote.weight(.medium)).foregroundStyle(Farbe.leise).padding(.horizontal, 4)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(tr) { k in
                            NavigationLink(value: k) {
                                VStack(alignment: .leading, spacing: 4) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ZielFarbe.von(k.id).gradient)
                                        Text(ZielFarbe.kuerzel(k.name)).font(.system(size: 24, weight: .semibold)).foregroundStyle(.white)
                                    }
                                    .frame(width: 120, height: 90)
                                    Text(k.name.isEmpty ? "Reise" : k.name).font(.system(size: 14, weight: .medium)).foregroundStyle(Farbe.text).lineLimit(1)
                                    if !k.start.isEmpty { Text(String(k.start.prefix(7))).font(.caption).foregroundStyle(Farbe.leise) }
                                }
                                .frame(width: 120, alignment: .leading)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .scrollGrundAus()
            }
        }
    }

    /// „Mehr“ (`zDetailHTML`): Liste importieren (Google Maps, KML, GPX, CSV)
    private var mehr: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Mehr").font(.footnote.weight(.medium)).foregroundStyle(Farbe.leise).padding(.horizontal, 4)
            Button { dateiWahl = true } label: {
                HStack(spacing: 12) {
                    SymbolKreis(symbol: "square.and.arrow.down", groesse: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Liste importieren").font(.system(size: 16, weight: .medium)).foregroundStyle(Farbe.text)
                        Text("Google Maps, KML, GPX, CSV").font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise)
                }
                .padding(.horizontal, 14).padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
    }

    /// Reisen im Gebiet laden (höchstens 12, neueste zuerst); nicht mehr passende abbestellen
    private func besuchtLaden(_ z: Reise?) {
        guard vorschau == nil, FirebaseStart.an, let z else { return }
        let ids = Set(ziele.reisenIn(z).sorted { $0.start > $1.start }.prefix(12).map(\.id))
        for id in besuchtModelle.keys where !ids.contains(id) { besuchtModelle[id]?.stoppen(); besuchtModelle[id] = nil }
        for id in ids where besuchtModelle[id] == nil {
            let m = ReiseModell()
            m.starten(id: id, uid: eigeneUid(), beobachter: false)
            besuchtModelle[id] = m
        }
    }

    /// „Besucht auf Reisen · n“ (`zVisited`): erledigte Orte im Gebiet mit eigener Bewertung, Tipp = Reise öffnen
    @ViewBuilder private func besucht(_ z: Reise) -> some View {
        let koepfe = Dictionary(ziele.reisenIn(z).map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let reisen: [(reise: Reise, besitzer: String)] = besuchtModelle.values.compactMap { m in
            guard let r = m.reise else { return nil }
            return (r, koepfe[r.id]?.besitzer ?? "")
        }
        let alleB = ZielBesucht.liste(ziel: z, reisen: reisen, ich: eigeneUid())
        let gezeigt = alleB.filter { kategorie == nil || $0.ort.kategorie == kategorie }
        if !alleB.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("Besucht auf Reisen · \(gezeigt.count)" + (kategorie != nil ? " von \(alleB.count)" : ""))
                    .font(.footnote.weight(.medium)).foregroundStyle(Farbe.leise).padding(.horizontal, 4)
                VStack(spacing: 0) {
                    ForEach(Array(gezeigt.enumerated()), id: \.element.id) { i, e in
                        if i > 0 { Divider().padding(.leading, 66) }
                        besuchtZeile(e, kopf: koepfe[e.reise])
                    }
                }
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
    }

    @ViewBuilder private func besuchtZeile(_ e: ZielBesucht.Eintrag, kopf: ReiseKopf?) -> some View {
        let inhalt = HStack(spacing: 12) {
            SymbolKreis(symbol: Kategorie.symbol(e.ort), groesse: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(e.ort.name).font(.system(size: 16, weight: .medium)).foregroundStyle(Farbe.text).lineLimit(1)
                HStack(spacing: 0) {
                    Text(e.reiseName.isEmpty ? "Reise" : e.reiseName).foregroundStyle(Farbe.leise)
                    if let n = Bewertung.name(e.bewertung), let f = Bewertung.farbe(e.bewertung) {
                        Text(" · ").foregroundStyle(Farbe.leise)
                        Text(n).foregroundStyle(Color(hex: f)).italic()
                    }
                }
                .font(.system(size: 13.5)).lineLimit(1)
            }
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .contentShape(Rectangle())
        if let kopf {
            NavigationLink(value: kopf) { inhalt }.buttonStyle(.plain)
        } else {
            inhalt
        }
    }

    private func zeile(_ o: Ort, kann: Bool) -> some View {
        HStack(spacing: 12) {
            SymbolKreis(symbol: Kategorie.symbol(o), groesse: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(o.name).font(.system(size: 16, weight: .medium)).foregroundStyle(Farbe.text)
                Text(Kategorie.name(o.kategorie)).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(1)
            }
            Spacer()
            if kann {
                Button { loeschen = o } label: {
                    Image(systemName: "xmark").font(.system(size: 14, weight: .semibold)).foregroundStyle(Farbe.loeschen)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(FlaechenStil())
                .accessibilityLabel("„\(o.name)“ löschen")
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .contentShape(Rectangle())
        .contextMenu {
            if kann { Button(role: .destructive) { loeschen = o } label: { Label("Löschen", systemImage: "trash") } }
        }
    }
}

/// Kapsel „● Ziel · 4 gemerkt“ (`rsp-meta`)
private struct ZielKapselStil: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon.font(.system(size: 6)).foregroundStyle(Farbe.leise)
            configuration.title.font(.system(size: 14, weight: .medium)).foregroundStyle(Farbe.text)
        }
        .padding(.horizontal, 12).frame(height: 32)
        .background(Farbe.feld, in: Capsule())
    }
}

/// Runder Knopf mit Text darunter wie die Reiseseite (Hauptaktion blau)
private struct ZielRundKnopfInhalt: View {
    let symbol: String
    let text: String
    let haupt: Bool
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol).fein(20)
                .foregroundStyle(haupt ? Farbe.aufAkzent : Farbe.text)
                .frame(width: 52, height: 52)
                .background(haupt ? AnyShapeStyle(Farbe.akzent) : AnyShapeStyle(Color.clear), in: Circle())
                .glassEffect(haupt ? .identity : .regular.interactive(), in: Circle())
            Text(text).font(.footnote).foregroundStyle(Farbe.text)
        }
        .contentShape(Rectangle())
    }
}


/// Knopf „Merken“ für andere Bereiche (Ortskarte, Suche, Entdecken, Ort-Blatt): merkt den Ort im passenden Ziel
/// (`merken`/`pMerk`). `ort` mit `n`, `c`, `la`, `lo`, optional `addr`, `note`, `gid`, `rec`. Aus einer Reise: `herkunft`
/// verknüpft den Ort dort mit dem Ziel. Zeigt danach kurz, wo er gemerkt wurde.
struct MerkenKnopf<Inhalt: View>: View {
    let ort: JSONWert
    var herkunft: ZieleModell.Herkunft? = nil
    @ViewBuilder var inhalt: Inhalt
    @State private var ziele = ZieleModell.shared
    @State private var hinweis: String?
    @State private var laeuft = false

    var body: some View {
        Button {
            guard !laeuft else { return }
            laeuft = true
            Task {
                // Ziele erst laden, damit schon Gemerktes erkannt wird
                ziele.starten(uid: eigeneUid())
                for _ in 0..<30 where ziele.laedt || ziele.modelle.values.contains(where: { $0.laedt }) {
                    try? await Task.sleep(for: .milliseconds(100))
                }
                hinweis = await ziele.merken(ort, herkunft: herkunft)
                laeuft = false
            }
        } label: { inhalt }
        .disabled(laeuft)
        .alert("Gemerkt", isPresented: Binding(get: { hinweis != nil }, set: { if !$0 { hinweis = nil } })) {
            Button("OK", role: .cancel) { hinweis = nil }
        } message: { Text(hinweis ?? "") }
        .sensoryFeedback(.success, trigger: hinweis) { _, neu in neu != nil }
    }
}

/// gelesene Datei für den Import-Bereich
struct ZielImportStart: Identifiable {
    let id = UUID()
    let quelle: String
    let orte: [OrteDatei.Ort]
    let gekuerzt: Bool
}
