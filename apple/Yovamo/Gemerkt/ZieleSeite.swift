import SwiftUI
import FirebaseAuth
import YovamoKern

/// Gemerkte Ziele (Profil-Reiter „Ziele“ der Web-App, 07-ziele-suche.js): je Stadt/Gebiet die Orte „fürs nächste Mal“.
/// Einstieg: `ZieleSeite()` (Profil oder Gemerkt › Mehr). Tipp auf ein Ziel zeigt dessen gemerkte Orte.
struct ZieleSeite: View {
    @State private var ziele = ZieleModell.shared

    var body: some View {
        List {
            ForEach(ziele.ziele, id: \.id) { z in
                NavigationLink(value: ZielZiel(id: z.id)) {
                    HStack(spacing: 12) {
                        SymbolKreis(symbol: "bookmark")
                        VStack(alignment: .leading, spacing: 2) {
                            Text(z.name.isEmpty ? "Ziel" : z.name).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                            let n = ZielDetail.offen(z).count
                            Text(n == 1 ? "1 gemerkter Ort" : "\(n) gemerkte Orte").font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .overlay {
            if ziele.laedt && ziele.ziele.isEmpty { ProgressView() }
            else if ziele.ziele.isEmpty {
                ContentUnavailableView("Noch keine Ziele", systemImage: "bookmark",
                                       description: Text("Merke dir Orte fürs nächste Mal – sie landen automatisch im passenden Ziel."))
            }
        }
        .navigationTitle("Gemerkte Ziele")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: ZielZiel.self) { z in ZielDetail(id: z.id) }
        .task { ziele.starten(uid: Auth.auth().currentUser?.uid ?? "") }
    }
}

nonisolated struct ZielZiel: Hashable, Sendable { let id: String }

/// Ein Ziel: gemerkte Orte nach Kategorie; Löschen per Wischen
struct ZielDetail: View {
    let id: String
    @State private var ziele = ZieleModell.shared
    @State private var loeschen: Ort?
    @State private var meldung: String?

    static func offen(_ z: Reise) -> [Ort] {
        z.orte.values.filter { $0.unterortVon == nil && !$0.istPlatzhalter }.sorted { Gemerkt.norm($0.name) < Gemerkt.norm($1.name) }
    }

    var body: some View {
        let m = ziele.modelle[id]
        let z = m?.reise
        List {
            if let z {
                ForEach(z.gemerktAbschnitte(Self.offen(z), ordnung: .kategorie, tag: nil)) { a in
                    Section(a.titel.isEmpty ? "Ohne Kategorie" : Kategorie.name(a.titel)) {
                        ForEach(a.orte) { o in
                            HStack(spacing: 12) {
                                SymbolKreis(symbol: Kategorie.symbol(o))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(o.name).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                                    if let t = [o.adresse, o.roh["note"]?.text].compactMap({ $0 }).filter({ !$0.isEmpty }).first {
                                        Text(t).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(2)
                                    }
                                }
                            }
                            .swipeActions(edge: .trailing) {
                                if m?.kannAendern ?? false {
                                    Button { loeschen = o } label: { Label("Löschen", systemImage: "trash") }.tint(Farbe.loeschen)
                                }
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .overlay {
            if z == nil { ProgressView() }
            else if let z, Self.offen(z).isEmpty { ContentUnavailableView("Nichts gemerkt", systemImage: "bookmark") }
        }
        .navigationTitle(z?.name ?? "Ziel")
        .navigationBarTitleDisplayMode(.inline)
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
                ziele.starten(uid: Auth.auth().currentUser?.uid ?? "")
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
