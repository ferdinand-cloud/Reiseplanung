import SwiftUI
import MapKit
import UniformTypeIdentifiers
import YovamoKern

/// „Liste importieren“ auf der Zielseite (Web `ziLoad`/`ziFind`/`ziPop`/`ziSave`, 07-ziele-suche.js):
/// Datei (Google Takeout, GeoJSON, KML, GPX, CSV) lesen mit Kern `OrteDatei`, Orte ohne Lage nacheinander über die Apple-Suche
/// im Gebiet des Ziels finden, Vorschau mit Haken (Alle/Keine, „schon gemerkt“, „nicht gefunden“), „n Orte merken“.
/// Gespeichert wird wie `zielAdd` (mit `imp` = Quelle) über `ReiseModell.aendern`.
/// Ohne Ziel (Profil › Ziele, Kachel „Liste importieren“): jeder Ort ins passende Ziel, sonst neues Ziel nach Stadt.
struct ZielImportBlatt: View {
    let ziel: Reise?
    let modell: ReiseModell?
    let quelle: String
    let gekuerzt: Bool
    let start: [OrteDatei.Ort]

    nonisolated struct Eintrag: Identifiable {
        enum Stand { case suchen, ok, fehlt }
        let id: Int
        var name: String
        var adresse: String
        var notiz: String
        var kategorie: String
        var link: String?
        var lage: Lage?
        var unter = ""
        var stand: Stand
        var an: Bool
        var doppelt = false
    }

    @Environment(\.dismiss) private var schliessen
    @State private var eintraege: [Eintrag] = []
    @State private var laeuft = false
    @State private var meldung: String?

    private var gebiete: [JSONWert] { ziel?.roh["orte"]?.liste ?? [] }
    private var mitte: Lage? { gebiete.compactMap(Lage.aus).first }
    private var gewaehlt: [Eintrag] { eintraege.filter { $0.an && $0.stand == .ok && !$0.doppelt } }
    private var sucht: Int { eintraege.filter { $0.stand == .suchen }.count }

    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: "Importieren", untertitel: "\(quelle) · \(eintraege.count == 1 ? "1 Ort" : "\(eintraege.count) Orte")" + (gekuerzt ? " (nur die ersten \(OrteDatei.hoechstens))" : ""))
            List {
                Section {
                    ForEach($eintraege) { $e in
                        let aus = e.stand != .ok || e.doppelt
                        Button { if !aus { e.an.toggle() } } label: {
                            HStack(spacing: 12) {
                                Image(systemName: e.an && !aus ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 20)).foregroundStyle(e.an && !aus ? Farbe.akzent : Farbe.leise)
                                SymbolKreis(symbol: Kategorie.symbol(e.kategorie))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(e.name).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text).lineLimit(1)
                                    Text(unter(e)).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(1)
                                }
                                Spacer(minLength: 0)
                                if e.stand == .suchen { ProgressView().controlSize(.small) }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .opacity(aus ? 0.55 : 1)
                    }
                } header: {
                    HStack {
                        Text(ziel.map { "Ins Ziel „\($0.name)“" } ?? "Ins passende Ziel, sonst neues Ziel nach Stadt")
                        Spacer()
                        Button("Alle") { alle(true) }
                        Text("·")
                        Button("Keine") { alle(false) }
                    }
                    .font(.footnote).textCase(nil)
                } footer: {
                    Text(fortschritt).font(.footnote)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            let n = gewaehlt.count
            HauptAktion(titel: laeuft ? "Wird gemerkt …" : n == 1 ? "1 Ort merken" : n > 0 ? "\(n) Orte merken" : "Nichts ausgewählt", symbol: "bookmark") { merken() }
                .disabled(n == 0 || laeuft)
                .padding(.horizontal, 16).padding(.bottom, 8)
        }
        .bereich()
        .speicherMeldung($meldung)
        .task {
            guard eintraege.isEmpty else { return }
            eintraege = start.enumerated().map { i, o in
                var e = Eintrag(id: i, name: o.name, adresse: o.adresse, notiz: o.notiz, kategorie: o.kategorie.isEmpty ? "sight" : o.kategorie,
                                link: o.link, lage: o.lage, stand: o.lage == nil ? .suchen : .ok, an: o.lage != nil)
                if let l = o.lage { e.doppelt = schonGemerkt(e.name, l); if e.doppelt { e.an = false } }
                return e
            }
            await lageSuchen()
        }
    }

    private var fortschritt: String {
        let ohne = eintraege.filter { $0.stand == .fehlt }.count, dop = eintraege.filter(\.doppelt).count
        if sucht > 0 {
            let noetig = start.filter { $0.lage == nil }.count
            return "Lage wird gesucht … \(noetig - sucht) von \(noetig)"
        }
        return [ohne > 0 ? "\(ohne) ohne Treffer" : "", dop > 0 ? "\(dop) schon gemerkt" : ""].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func unter(_ e: Eintrag) -> String {
        if e.doppelt { return "schon gemerkt" }
        switch e.stand {
        case .fehlt: return "nicht gefunden"
        case .suchen: return "Lage wird gesucht …"
        case .ok: return !e.unter.isEmpty ? e.unter : !e.adresse.isEmpty ? e.adresse : Kategorie.name(e.kategorie)
        }
    }

    private func alle(_ an: Bool) {
        for i in eintraege.indices where eintraege[i].stand == .ok && !eintraege[i].doppelt { eintraege[i].an = an }
    }

    /// `zFind`/`samePl`: schon als gemerkter Ort im Ziel
    private func schonGemerkt(_ name: String, _ l: Lage) -> Bool {
        let q: JSONWert = .objekt(["n": .text(name), "la": .zahl(l.breite), "lo": .zahl(l.laenge)])
        guard let ziel else { return GemerktZiele.finden(ZieleModell.shared.ziele, q) != nil }
        return (ziel.roh["places"]?.objekt ?? [:]).values.contains { GemerktZiele.gleich($0, q) }
    }

    /// ohne Ziel gilt jeder Treffer (Web: erster Photon-Treffer)
    private func imZiel(_ l: Lage) -> Bool { ziel == nil || gebiete.contains { GemerktZiele.imGebiet($0, l) } }

    /// `ziFind`: eine Anfrage nach der anderen; Treffer im Gebiet zuerst, sonst bis 80 km um das Ziel
    private func lageSuchen() async {
        for i in eintraege.indices where eintraege[i].stand == .suchen {
            let e = eintraege[i]
            let a = MKLocalSearch.Request()
            a.naturalLanguageQuery = [e.name, e.adresse].filter { !$0.isEmpty }.joined(separator: ", ")
            a.resultTypes = [.pointOfInterest, .address]
            if let m = mitte {
                a.region = MKCoordinateRegion(center: .init(latitude: m.breite, longitude: m.laenge), latitudinalMeters: 80_000, longitudinalMeters: 80_000)
            }
            let treffer = ((try? await MKLocalSearch(request: a).start())?.mapItems ?? []).map { OrtSucheModell.treffer(aus: $0) }
            let passend = treffer.filter { imZiel(Lage(breite: $0.breite, laenge: $0.laenge)) }
                + treffer.filter { t in
                    let l = Lage(breite: t.breite, laenge: t.laenge)
                    return !imZiel(l) && (mitte.map { $0.entfernung(l) < 80_000 } ?? true)
                }
            guard eintraege.indices.contains(i) else { return }
            if let t = passend.first {
                let l = Lage(breite: t.breite, laenge: t.laenge)
                eintraege[i].lage = l
                eintraege[i].stand = .ok
                if eintraege[i].adresse.isEmpty { eintraege[i].adresse = t.adresse }
                if eintraege[i].kategorie == "sight", !t.kategorie.isEmpty { eintraege[i].kategorie = t.kategorie }
                eintraege[i].doppelt = schonGemerkt(eintraege[i].name, l)
                eintraege[i].an = !eintraege[i].doppelt
            } else {
                eintraege[i].stand = .fehlt
                eintraege[i].an = false
            }
            try? await Task.sleep(for: .milliseconds(120))
        }
    }

    /// `ziSave` mit Ziel: jeder gewählte Ort wie `zielAdd` (Quelle als `imp`)
    private func merken() {
        guard let modell else { ohneZielMerken(); return }
        let ich = eigeneUid()
        let name = ProfilLader.shared.profil(ich)?.name
        let jetzt = Date().timeIntervalSince1970 * 1000
        var neu: [GemerktNeu] = []
        for e in gewaehlt {
            guard let l = e.lage else { continue }
            var q: [String: JSONWert] = ["n": .text(e.name), "c": .text(e.kategorie), "la": .zahl(l.breite), "lo": .zahl(l.laenge),
                                         "addr": .text(e.adresse), "note": .text(e.notiz), "imp": .text(quelle)]
            if let s = e.link { q["src"] = .text(s) }
            neu.append(GemerktNeu(id: ReiseBearbeiten.neueId("w"), eintrag: GemerktZiele.eintrag(.objekt(q), uid: ich, nutzerName: name, jetzt: jetzt)))
        }
        guard !neu.isEmpty else { return }
        laeuft = true
        Task {
            defer { laeuft = false }
            if let f = await modell.aendern(.gemerkt(.anlegen(neu))) { meldung = f; return }
            schliessen()
        }
    }
}

extension ZielImportBlatt {
    /// `ziSave` ohne Ziel über `ZieleModell.importieren`
    fileprivate func ohneZielMerken() {
        let orte: [JSONWert] = gewaehlt.compactMap { e in
            guard let l = e.lage else { return nil }
            var q: [String: JSONWert] = ["n": .text(e.name), "c": .text(e.kategorie), "la": .zahl(l.breite), "lo": .zahl(l.laenge),
                                         "addr": .text(e.adresse), "note": .text(e.notiz), "imp": .text(quelle)]
            if let s = e.link { q["src"] = .text(s) }
            return .objekt(q)
        }
        guard !orte.isEmpty else { return }
        laeuft = true
        Task {
            let t = await ZieleModell.shared.importieren(orte)
            laeuft = false
            ZielImportHinweis.shared.text = t
            schliessen()
        }
    }
}

/// Hinweis nach dem Import ohne Ziel (der Bereich ist dann schon zu): zeigt die Ziele-Seite
@MainActor @Observable final class ZielImportHinweis {
    static let shared = ZielImportHinweis()
    var text: String?
}

/// Dateiarten für „Liste importieren“ (wie Web `accept`): CSV, JSON/GeoJSON, KML, GPX
enum ZielImportDatei {
    static let arten: [UTType] = [.commaSeparatedText, .tabSeparatedText, .json, .xml, .plainText]
        + ["kml", "gpx", "geojson"].compactMap { UTType(filenameExtension: $0) }

    /// Datei lesen (höchstens 15 MB wie Web) → Ergebnis oder Fehlertext
    static func lesen(_ url: URL) -> OrteDatei.Ergebnis {
        let zugriff = url.startAccessingSecurityScopedResource()
        defer { if zugriff { url.stopAccessingSecurityScopedResource() } }
        if let g = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize, g > 15_000_000 {
            return .fehler("Die Datei ist zu groß (höchstens 15 MB).")
        }
        guard let d = try? Data(contentsOf: url) else { return .fehler("Die Datei lässt sich nicht lesen.") }
        return OrteDatei.lesen(name: url.lastPathComponent, text: String(decoding: d, as: UTF8.self))
    }
}
