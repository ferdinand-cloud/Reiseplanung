import SwiftUI
import MapLibre
import YovamoKern

// Zuständig: Haupt-Thread (Karte). Offline-Karte je Reise wie Web 05-export-offline.js `offStart`/`offStop`/`offDel`/`offHTML`.
// Nativ lädt MapLibre die Kacheln, Schriften und Symbole des Kartenstils als Offline-Paket (MLNOfflineStorage) in seine
// Datenbank; die Karte nimmt sie ohne Netz von dort, auch wenn sie den Stil sonst als JSON setzt (gleiche Adressen).
// Abweichung zur Web-App: die ÖPNV-Linien (Linienkarte, PMTiles) kommen nicht mit, sie brauchen weiter Internet.

/// Offline-Pakete aller Reisen auf diesem Gerät
@MainActor @Observable
final class OfflineKarten {
    static let shared = OfflineKarten()

    struct Stand: Equatable {
        var laeuft = false
        var fertig = 0
        var gesamt = 0
        var bytes: UInt64 = 0
        var kacheln: UInt64 = 0
        /// gespeichert am (nil = noch nicht fertig)
        var am: Date?
        var bisZoom = 0
        var name = ""
        var fehler = false
    }

    private(set) var staende: [String: Stand] = [:]
    @ObservationIgnored private var packs: [String: MLNOfflinePack] = [:]
    @ObservationIgnored private var beobachter: [NSObjectProtocol] = []
    @ObservationIgnored private var packsBeobachtung: NSKeyValueObservation?

    private init() {
        // Meldungen kommen auf dem Hauptfaden; nur Werte (keine Pakete) über die Grenze reichen
        let nc = NotificationCenter.default
        beobachter.append(nc.addObserver(forName: .MLNOfflinePackProgressChanged, object: nil, queue: .main) { @Sendable n in
            guard let p = n.object as? MLNOfflinePack, let id = OfflineKarten.reiseId(p) else { return }
            let f = p.progress, fertig = p.state == .complete, aktiv = p.state == .active
            Task { @MainActor in OfflineKarten.shared.fortschritt(id, f, fertig: fertig, aktiv: aktiv) }
        })
        beobachter.append(nc.addObserver(forName: .MLNOfflinePackError, object: nil, queue: .main) { @Sendable n in
            guard let p = n.object as? MLNOfflinePack, let id = OfflineKarten.reiseId(p) else { return }
            Task { @MainActor in OfflineKarten.shared.staende[id]?.fehler = true }
        })
        // Gespeicherte Pakete werden beim Start aus der Datenbank gelesen (packs ist erst danach gefüllt)
        packsBeobachtung = MLNOfflineStorage.shared.observe(\.packs, options: [.initial, .new]) { @Sendable _, _ in
            Task { @MainActor in OfflineKarten.shared.einlesen() }
        }
    }

    func stand(_ reiseId: String) -> Stand? { staende[reiseId] }

    /// Alle gespeicherten Pakete (Einstellungen › Offline und Speicher), neueste zuerst
    struct Eintrag: Identifiable { let id: String; let stand: Stand }
    var alle: [Eintrag] {
        staende.map { Eintrag(id: $0.key, stand: $0.value) }.sorted { ($0.stand.am ?? .distantFuture) > ($1.stand.am ?? .distantFuture) }
    }

    /// Laden oder Aktualisieren (Web `offStart`): altes Paket der Reise weg, neues Gebiet anlegen und laden.
    /// Rückmeldungen von MapLibre kommen als @Sendable-Schließungen; über die Grenze gehen nur Werte, die Pakete
    /// holt der Hauptfaden selbst aus `MLNOfflineStorage.shared.packs` (Swift 6: kein Paket über Isolationsgrenzen reichen).
    func starten(_ reise: Reise) {
        guard let g = reise.offlineGebiet, staende[reise.id]?.laeuft != true else { return }
        let id = reise.id, name = reise.name
        staende[id] = Stand(laeuft: true, gesamt: g.kacheln, bisZoom: g.bisZoom, name: name)
        if let alt = packs.removeValue(forKey: id) {
            alt.suspend()
            MLNOfflineStorage.shared.removePack(alt) { @Sendable _ in
                Task { @MainActor in OfflineKarten.shared.anlegen(id: id, name: name, gebiet: g) }
            }
        } else {
            anlegen(id: id, name: name, gebiet: g)
        }
    }

    private func anlegen(id: String, name: String, gebiet g: OfflineGebiet) {
        guard staende[id]?.laeuft == true else { return }   // inzwischen abgebrochen
        let gebiet = MLNCoordinateBounds(sw: CLLocationCoordinate2D(latitude: g.sued, longitude: g.west),
                                         ne: CLLocationCoordinate2D(latitude: g.nord, longitude: g.ost))
        let region = MLNTilePyramidOfflineRegion(styleURL: MapLibreKarte.stilAdresse, bounds: gebiet,
                                                 fromZoomLevel: Double(OfflineGebiet.vonZoom), toZoomLevel: Double(g.bisZoom))
        MLNOfflineStorage.shared.addPack(for: region, withContext: Self.inhalt(id: id, name: name, am: nil, z: g.bisZoom)) { @Sendable _, fehler in
            let ok = fehler == nil
            Task { @MainActor in OfflineKarten.shared.angelegt(id: id, ok: ok) }
        }
    }

    private func angelegt(id: String, ok: Bool) {
        guard ok, staende[id]?.laeuft == true,
              let p = (MLNOfflineStorage.shared.packs ?? []).last(where: { $0.state != .invalid && Self.reiseId($0) == id }) else {
            if !ok { staende[id] = nil }
            return
        }
        packs[id] = p
        p.resume()
    }

    /// Abbrechen (Web `offStop`): Laden anhalten und das halbe Paket verwerfen
    func abbrechen(_ reiseId: String) {
        loeschen(reiseId)
    }

    /// Löschen (Web `offDel`)
    func loeschen(_ reiseId: String) {
        staende[reiseId] = nil
        guard let p = packs.removeValue(forKey: reiseId) else { return }
        p.suspend()
        MLNOfflineStorage.shared.removePack(p, withCompletionHandler: nil)
    }

    // MARK: intern

    private func einlesen() {
        for p in MLNOfflineStorage.shared.packs ?? [] {
            // entfernte Pakete sind „invalid“, bis die Liste nachzieht
            guard p.state != .invalid, let id = Self.reiseId(p), packs[id] == nil else { continue }
            packs[id] = p
            let k = Self.kontext(p)
            staende[id] = Stand(laeuft: k.am == nil, am: k.am, bisZoom: k.z, name: k.name)
            // beim Beenden der App halb geladen: weiterladen
            if k.am == nil { p.resume() } else { p.requestProgress() }
        }
    }

    private func fortschritt(_ id: String, _ f: MLNOfflinePackProgress, fertig: Bool, aktiv: Bool) {
        guard staende[id] != nil || packs[id] != nil else { return }   // gelöscht/abgebrochen
        var s = staende[id] ?? Stand()
        s.fertig = Int(f.countOfResourcesCompleted)
        s.gesamt = Int(max(f.countOfResourcesExpected, 1))
        s.bytes = f.countOfBytesCompleted
        s.kacheln = f.countOfTilesCompleted
        if fertig {
            if s.laeuft || s.am == nil {
                s.laeuft = false
                s.am = Date()
                if let p = packs[id] {
                    p.setContext(Self.inhalt(id: id, name: s.name, am: s.am, z: s.bisZoom), completionHandler: nil)
                }
            }
        } else if aktiv {
            s.laeuft = true
        }
        staende[id] = s
    }

    private static func inhalt(id: String, name: String, am: Date?, z: Int) -> Data {
        var o: [String: Any] = ["tid": id, "n": name, "z": z]
        if let am { o["at"] = Int(am.timeIntervalSince1970 * 1000) }
        return (try? JSONSerialization.data(withJSONObject: o)) ?? Data()
    }

    private static func kontext(_ p: MLNOfflinePack) -> (name: String, am: Date?, z: Int) {
        let o = (try? JSONSerialization.jsonObject(with: p.context)) as? [String: Any] ?? [:]
        let am = (o["at"] as? Double).map { Date(timeIntervalSince1970: $0 / 1000) }
        return (o["n"] as? String ?? "", am, o["z"] as? Int ?? 0)
    }

    nonisolated static func reiseId(_ p: MLNOfflinePack) -> String? {
        ((try? JSONSerialization.jsonObject(with: p.context)) as? [String: Any])?["tid"] as? String
    }
}

extension OfflineKarten.Stand {
    /// Zeile wie Web `offHTML` (sub)
    func text(gebiet: OfflineGebiet?) -> String {
        if laeuft {
            let p = Int((Double(fertig) * 100 / Double(max(gesamt, 1))).rounded())
            return "Lädt Karte … \(p) % (\(fertig) von \(gesamt))"
        }
        if let am {
            let mb = Double(bytes) / 1e6
            return "Gespeichert am \(am.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "de_DE"))))"
                + " · \(kacheln) Kacheln" + (mb >= 0.1 ? " · " + String(format: "%.1f MB", mb).replacingOccurrences(of: ".", with: ",") : "")
                + (bisZoom > 0 ? " · bis Zoom \(bisZoom)" : "")
        }
        return OfflineKarten.Stand.leer(gebiet)
    }

    static func leer(_ g: OfflineGebiet?) -> String {
        guard let g else { return "Erst Orte mit Adresse anlegen" }
        return "Karte des Reisegebiets ohne Netz nutzen · ca. \(g.kacheln) Kacheln (~\(g.megabyte) MB)"
    }
}

/// Reise-Einstellungen › Offline (Web `offHTML` unter „Offline“): Stand, Laden/Aktualisieren, Abbrechen, Löschen
struct OfflineKarteAbschnitt: View {
    let reise: Reise
    @State private var loeschenFrage = false
    private var karten: OfflineKarten { .shared }

    var body: some View {
        let g = reise.offlineGebiet, s = karten.stand(reise.id)
        Section {
            VStack(alignment: .leading, spacing: 3) {
                Text("Offline verfügbar").font(.system(size: 15.5, weight: .semibold))
                Text(s?.text(gebiet: g) ?? OfflineKarten.Stand.leer(g))
                    .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                    .contentTransition(.numericText())
                if s?.laeuft == true {
                    ProgressView(value: Double(s?.fertig ?? 0), total: Double(max(s?.gesamt ?? 1, 1)))
                        .padding(.top, 4)
                }
            }
            if s?.laeuft == true {
                Button("Abbrechen") { karten.abbrechen(reise.id) }
            } else if g != nil {
                Button(s?.am != nil ? "Aktualisieren" : "Laden") { karten.starten(reise) }
            }
            if s?.am != nil, s?.laeuft != true {
                Button("Löschen", role: .destructive) { loeschenFrage = true }
                    .foregroundStyle(Farbe.loeschen)
            }
        } header: {
            Text("Offline")
        } footer: {
            Text("Ohne Netz gehen Plan, GPS-Standort, Fotospots und Fotos weiter; Fotos werden hochgeladen, sobald wieder Internet da ist. ÖPNV-Linien und Wege brauchen Internet. Die Karte lädt weiter, solange die App offen ist.")
        }
        .confirmationDialog("Offline-Karte löschen?", isPresented: $loeschenFrage, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) { karten.loeschen(reise.id) }
        }
    }
}

/// Reiseseite › Reise › „Offline-Karte“ (Web rspoff: Tipp startet das Laden); nativ zeigt die Zeile den Stand
/// und bietet bei laufendem oder gespeichertem Paket ein Menü
struct OfflineKarteZeile<Symbol: View>: View {
    let reise: Reise
    @ViewBuilder let symbol: () -> Symbol
    private var karten: OfflineKarten { .shared }

    var body: some View {
        let s = karten.stand(reise.id), g = reise.offlineGebiet
        let unter = s.map { $0.text(gebiet: g) } ?? "Karte und Orte ohne Netz"
        if let s, s.laeuft || s.am != nil {
            Menu {
                if s.laeuft {
                    Button("Abbrechen", systemImage: "xmark") { karten.abbrechen(reise.id) }
                } else {
                    Button("Aktualisieren", systemImage: "arrow.clockwise") { karten.starten(reise) }
                    Button("Löschen", systemImage: "trash", role: .destructive) { karten.loeschen(reise.id) }
                }
            } label: {
                InselZeile(titel: "Offline-Karte", unter: unter) { symbol() }
            }
            .buttonStyle(.plain)
        } else {
            Button { karten.starten(reise) } label: {
                InselZeile(titel: "Offline-Karte", unter: g == nil ? "Erst Orte mit Adresse anlegen" : unter) { symbol() }
            }
            .buttonStyle(.plain)
            .disabled(g == nil)
        }
    }
}

/// Einstellungen › Offline und Speicher › „Offline-Karten je Reise“ (Web accOffHTML): jedes Paket mit Löschen
struct OfflineKartenListe: View {
    @State private var loeschen: String?
    private var karten: OfflineKarten { .shared }

    var body: some View {
        Section {
            if karten.alle.isEmpty {
                Text("Noch keine. Laden geht auf der Reiseseite unter „Offline-Karte“.")
                    .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
            }
            ForEach(karten.alle) { p in
                HStack {
                    EinstellungsZeile(titel: p.stand.name.isEmpty ? "Reise" : p.stand.name, symbol: "map",
                                      unter: p.stand.text(gebiet: nil))
                    Spacer()
                    Button("Löschen") { loeschen = p.id }
                        .buttonStyle(.borderless)
                        .foregroundStyle(Farbe.loeschen)
                }
            }
        } header: {
            Text("Offline-Karten je Reise")
        }
        .confirmationDialog("Offline-Karte löschen?", isPresented: Binding(get: { loeschen != nil }, set: { if !$0 { loeschen = nil } }),
                            titleVisibility: .visible) {
            Button("Löschen", role: .destructive) { if let l = loeschen { karten.loeschen(l) } }
        }
    }
}
