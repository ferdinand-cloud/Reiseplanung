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
                            Image(systemName: "plus").font(.system(size: 22, weight: .medium)).foregroundStyle(.white)
                                .frame(width: 46, height: 46).background(Farbe.akzent, in: Circle())
                            Text("Neues Ziel").font(.system(size: 16, weight: .semibold)).foregroundStyle(Farbe.text)
                            Text("Stadt, Region oder Land").font(.footnote).foregroundStyle(Farbe.leise)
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
        .background(Farbe.grund)
        .overlay {
            if vorschau == nil && ziele.laedt && ziele.ziele.isEmpty { ProgressView() }
        }
        .navigationTitle("Ziele")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: ZielZiel.self) { z in ZielDetail(id: z.id) }
        .sheet(isPresented: $neu) {
            OrtSucheAnsicht(titel: "Neues Ziel") { t in
                Task { meldung = await ziele.neuesZiel(name: t.name, lage: Lage(breite: t.breite, laenge: t.laenge)) }
            }
        }
        .speicherMeldung($meldung)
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

/// Feld „Link oder Name einfügen …“ (`zLinkHTML`): Link aus Google Maps/Apple Karten oder Name → Ort suchen und merken
struct LinkMerkenFeld: View {
    var zielName: String? = nil
    @State private var text = ""
    @State private var ziele = ZieleModell.shared
    @State private var hinweis: String?
    @State private var laeuft = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "bookmark").fein(16).foregroundStyle(Farbe.leise)
            TextField("Link oder Name einfügen …", text: $text)
                .submitLabel(.done)
                .onSubmit(merken)
            if laeuft { ProgressView() }
        }
        .padding(.horizontal, 16).frame(height: 50)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .alert("Gemerkt", isPresented: Binding(get: { hinweis != nil }, set: { if !$0 { hinweis = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(hinweis ?? "") }
    }

    private func merken() {
        guard let z = NachgetragenSeite.zeilen(text).first else { return }
        laeuft = true
        Task {
            defer { laeuft = false }
            let a = MKLocalSearch.Request()
            a.naturalLanguageQuery = [z.name, zielName ?? ""].filter { !$0.isEmpty && $0 != "Ort" }.joined(separator: " ")
            if let l = z.lage { a.region = MKCoordinateRegion(center: .init(latitude: l.breite, longitude: l.laenge), latitudinalMeters: 500, longitudinalMeters: 500) }
            guard let r = try? await MKLocalSearch(request: a).start(), let m = r.mapItems.first else {
                hinweis = "Nichts gefunden"; return
            }
            let t = OrtSucheModell.treffer(aus: m)
            hinweis = await ziele.merken(JSONWert(beliebig: t.placesEintrag))
            text = ""
        }
    }
}

/// Zielseite (Aufbau wie die Reiseseite eines Ziels in der Web-App): großes Kürzel auf der Ziel-Farbe mit Name,
/// Kapsel „Ziel · n gemerkt“, runder Knopf Teilen, Feld „Link oder Name einfügen“,
/// „Gemerkt · n“ mit Kategorie-Menü und Zeilen mit × (Löschen mit Rückfrage), Wischen zum Löschen.
struct ZielDetail: View {
    let id: String
    /// nur für den Bildvergleich
    var vorschau: Reise? = nil
    @State private var ziele = ZieleModell.shared
    @State private var loeschen: Ort?
    @State private var meldung: String?
    @State private var kategorie: String?

    static func offen(_ z: Reise) -> [Ort] {
        z.orte.values.filter { $0.unterortVon == nil && !$0.istPlatzhalter }.sorted { Gemerkt.norm($0.name) < Gemerkt.norm($1.name) }
    }

    var body: some View {
        let m = ziele.modelle[id]
        let z = vorschau ?? m?.reise
        let kann = m?.kannAendern ?? (vorschau != nil)
        List {
            if let z {
                kopf(z)
                    .listRowInsets(EdgeInsets()).listRowBackground(Color.clear).listRowSeparator(.hidden)
                VStack(spacing: 14) {
                    HStack {
                        Label("Ziel · \(Self.offen(z).count) gemerkt", systemImage: "circle.fill")
                            .labelStyle(ZielKapselStil())
                        Spacer()
                        Label("Nur du", systemImage: "person.2").font(.footnote).foregroundStyle(Farbe.leise)
                    }
                    HStack(spacing: 0) {
                        if let url = GemerktTeilen.link(name: z.name, von: "", orte: Self.offen(z)) {
                            ShareLink(item: url) { ZielRundKnopfInhalt(symbol: "paperplane", text: "Teilen", haupt: true) }
                                .buttonStyle(.plain).frame(maxWidth: .infinity)
                        }
                    }
                    LinkMerkenFeld(zielName: z.name)
                }
                .padding(.horizontal, 16)
                .listRowInsets(EdgeInsets()).listRowBackground(Color.clear).listRowSeparator(.hidden)
                let alle = Self.offen(z)
                let gezeigt = alle.filter { kategorie == nil || $0.kategorie == kategorie }
                Section {
                    ForEach(gezeigt) { o in zeile(o, kann: kann) }
                } header: {
                    HStack {
                        Text("Gemerkt · \(gezeigt.count)").font(.footnote.weight(.medium)).foregroundStyle(Farbe.leise)
                        Spacer()
                        Menu {
                            Picker("Kategorie", selection: $kategorie) {
                                Text("Alle Kategorien").tag(String?.none)
                                ForEach(Gemerkt.kategorien.filter { k in alle.contains { $0.kategorie == k } }, id: \.self) { k in
                                    Text(Kategorie.name(k)).tag(String?.some(k))
                                }
                            }
                        } label: {
                            HStack(spacing: 3) {
                                Text(kategorie.map(Kategorie.name) ?? "Alle Kategorien")
                                Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold))
                            }
                            .font(.footnote).foregroundStyle(Farbe.leise)
                        }
                    }
                    .textCase(nil)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Farbe.grund)
        .ignoresSafeArea(edges: .top)
        .overlay {
            if z == nil { ProgressView() }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Tavi im Kopf der Zielseite (Web 28-tavi-bereiche.js, docs/funktionen/08 Nr. 1); „Reise dorthin geplant“ = zTripsIn
            if let z {
                ToolbarItem(placement: .topBarTrailing) {
                    TaviKnopf(kontext: .ziel(name: z.name, gemerkt: Self.offen(z).count, reiseGeplant: !ziele.reisenIn(z).isEmpty, id: z.id), groesse: 32)
                }
            }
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

    /// Großes Kürzel auf der Ziel-Farbe, unten Name und Gebiet (`zsView` Kopf)
    private func kopf(_ z: Reise) -> some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [ZielFarbe.von(z.id), ZielFarbe.von(z.id).mix(with: .black, by: 0.45)], startPoint: .top, endPoint: .bottom)
            Text(ZielFarbe.kuerzel(z.name)).font(.system(size: 92, weight: .semibold)).foregroundStyle(.white.opacity(0.85))
                .frame(maxWidth: .infinity, maxHeight: .infinity).padding(.top, 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(z.name.isEmpty ? "Ziel" : z.name).font(.system(size: 28, weight: .semibold))
                if let g = z.ziele.first?.name, !g.isEmpty { Text(g).font(.subheadline).opacity(0.85) }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 20).padding(.bottom, 20)
        }
        .frame(height: 270)
        .clipped()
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
                .buttonStyle(.plain)
                .accessibilityLabel("„\(o.name)“ löschen")
            }
        }
        .swipeActions(edge: .trailing) {
            if kann { Button { loeschen = o } label: { Label("Löschen", systemImage: "trash") }.tint(Farbe.loeschen) }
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
                .foregroundStyle(haupt ? .white : Farbe.text)
                .frame(width: 52, height: 52)
                .background(haupt ? AnyShapeStyle(Farbe.akzent) : AnyShapeStyle(Color(uiColor: .secondarySystemGroupedBackground)), in: Circle())
            Text(text).font(.footnote).foregroundStyle(Farbe.text)
        }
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
