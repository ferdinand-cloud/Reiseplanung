import SwiftUI
import MapLibre
import YovamoKern

// Zuständig: Haupt-Thread (Karte). Offline-Karte je Reise wie Web 05-export-offline.js `offStart`/`offStop`/`offDel`/`offHTML`.
// Nativ lädt MapLibre die Kacheln, Schriften und Symbole des Kartenstils als Offline-Paket (MLNOfflineStorage) in seine
// Datenbank; die Karte nimmt sie ohne Netz von dort, auch wenn sie den Stil sonst als JSON setzt (gleiche Adressen).
// ÖPNV wie Web (Ferdinand 16.12.2026): die Länder-Dateien der Linienkarte (PMTiles, Linien + Haltestellen), die das Gebiet
// berühren, werden ganz aufs Gerät geladen (LinienkarteEbene liest sie dann als pmtiles://file://…), Bezirke der Ziele
// werden neu geholt und gespeichert. Verbindungen (Transitous) und Leihrad-Stand brauchen weiter Internet.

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

    /// ÖPNV-Teil je Reise (Linienkarte-Länder + Bezirke)
    struct OepnvStand: Equatable {
        var laeuft = false
        var laender: [String] = []
        var bytes = 0
        var fehler = false
    }
    private(set) var oepnv: [String: OepnvStand] = [:]
    /// Reise → geladene Länder (im Gerät gemerkt, damit Löschen nur nicht mehr gebrauchte Dateien entfernt)
    private var laenderJeReise: [String: [String]] {
        get { UserDefaults.standard.dictionary(forKey: "rp-offlk") as? [String: [String]] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: "rp-offlk") }
    }
    /// Stand (index.json `at`) je geladener Länder-Datei
    private var dateiStand: [String: String] {
        get { UserDefaults.standard.dictionary(forKey: "rp-offlk-at") as? [String: String] ?? [:] }
        set { UserDefaults.standard.set(newValue, forKey: "rp-offlk-at") }
    }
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

    /// Liegt die Stelle in einer fertig geladenen Offline-Karte (irgendeiner Reise/eines Ziels)? Für den Hinweis
    /// „Keine Internetverbindung“ (Haupt/Netz.swift): ohne Netz zeigt die Karte dort die gespeicherten Kacheln.
    func deckt(breite: Double, laenge: Double) -> Bool {
        packs.contains { e in
            guard staende[e.key]?.am != nil, let r = e.value.region as? MLNTilePyramidOfflineRegion else { return false }
            let b = r.bounds
            return breite >= b.sw.latitude && breite <= b.ne.latitude && laenge >= b.sw.longitude && laenge <= b.ne.longitude
        }
    }

    /// Alle gespeicherten Pakete (Einstellungen › Offline und Speicher), neueste zuerst
    struct Eintrag: Identifiable { let id: String; let stand: Stand }
    var alle: [Eintrag] {
        staende.map { Eintrag(id: $0.key, stand: $0.value) }.sorted { ($0.stand.am ?? .distantFuture) > ($1.stand.am ?? .distantFuture) }
    }

    /// Laden oder Aktualisieren (Web `offStart`): altes Paket der Reise weg, neues Gebiet anlegen und laden.
    /// Rückmeldungen von MapLibre kommen als @Sendable-Schließungen; über die Grenze gehen nur Werte, die Pakete
    /// holt der Hauptfaden selbst aus `MLNOfflineStorage.shared.packs` (Swift 6: kein Paket über Isolationsgrenzen reichen).
    func starten(_ reise: Reise) {
        guard !Beispielschutz.gesperrt() else { return }
        guard let g = reise.offlineGebiet, staende[reise.id]?.laeuft != true else { return }
        let id = reise.id, name = reise.name
        // Aktualisieren löscht erst das alte Paket: ohne Netz stünde man danach ganz ohne Karte da
        if staende[id]?.am != nil, !Netz.shared.online { return }
        staende[id] = Stand(laeuft: true, gesamt: g.kacheln, bisZoom: g.bisZoom, name: name)
        oepnvLaden(id: id, gebiet: g, ziele: reise.ziele.compactMap { z in
            guard let la = z.breite, let lo = z.laenge else { return nil }
            return (z.name, la, lo)
        })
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
        oepnvLoeschen(reiseId)
        guard let p = packs.removeValue(forKey: reiseId) else { return }
        p.suspend()
        MLNOfflineStorage.shared.removePack(p, withCompletionHandler: nil)
    }

    // MARK: ÖPNV offline

    /// Länder-Dateien der Linienkarte im Gebiet laden (nur neu, wenn sich ihr Stand geändert hat), dann Bezirke je Ziel
    private func oepnvLaden(id: String, gebiet g: OfflineGebiet, ziele: [(String, Double, Double)]) {
        guard oepnv[id]?.laeuft != true else { return }
        oepnv[id] = OepnvStand(laeuft: true)
        Task {
            let index = await LinienkarteEbene.index().filter { g.schneidet($0.bb) }
            var ok = true
            for e in index {
                guard oepnv[id]?.laeuft == true else { return }   // abgebrochen/gelöscht
                if LinienkarteEbene.lokal(e.id) == nil || dateiStand[e.id] != e.am {
                    if await Self.datei(e.id) { dateiStand[e.id] = e.am } else { ok = false; continue }
                }
                oepnv[id]?.laender.append(e.name)
                oepnv[id]?.bytes += e.bytes
            }
            var gemerkt = laenderJeReise
            gemerkt[id] = index.map(\.id).filter { LinienkarteEbene.lokal($0) != nil }
            laenderJeReise = gemerkt
            for z in ziele {
                guard oepnv[id]?.laeuft == true else { return }
                _ = await BezirkeModell.vorladen(schluessel: BezirkeModell.schluessel(z.0, z.1, z.2), la: z.1, lo: z.2)
            }
            oepnv[id]?.laeuft = false
            oepnv[id]?.fehler = !ok
        }
    }

    /// Eine Länder-Datei herunterladen und in den Ordner legen (erst fertig geladen ersetzen)
    nonisolated private static func datei(_ land: String) async -> Bool {
        guard let von = URL(string: LinienkarteEbene.basis + land + ".pmtiles"), let ordner = LinienkarteEbene.ordner,
              let geladen = try? await URLSession.shared.download(from: von),
              (geladen.1 as? HTTPURLResponse)?.statusCode == 200 else { return false }
        let tmp = geladen.0
        let ziel = ordner.appendingPathComponent(land + ".pmtiles")
        try? FileManager.default.removeItem(at: ziel)
        return (try? FileManager.default.moveItem(at: tmp, to: ziel)) != nil
    }

    /// Länder-Dateien entfernen, die keine andere Offline-Karte mehr braucht
    private func oepnvLoeschen(_ reiseId: String) {
        oepnv[reiseId] = nil
        var gemerkt = laenderJeReise
        let weg = gemerkt.removeValue(forKey: reiseId) ?? []
        laenderJeReise = gemerkt
        let gebraucht = Set(gemerkt.values.flatMap { $0 })
        var st = dateiStand
        for l in weg where !gebraucht.contains(l) {
            if let u = LinienkarteEbene.lokal(l) { try? FileManager.default.removeItem(at: u) }
            st[l] = nil
        }
        dateiStand = st
    }

    /// Zeile unter dem Kartenstand: ÖPNV-Teil
    func oepnvText(_ reiseId: String) -> String? {
        guard let o = oepnv[reiseId] else {
            let l = laenderJeReise[reiseId] ?? []
            return l.isEmpty ? nil : "ÖPNV-Linien und Haltestellen gespeichert"
        }
        if o.laeuft { return "Lädt ÖPNV-Linien, Haltestellen und Bezirke …" }
        if o.laender.isEmpty { return o.fehler ? "ÖPNV konnte nicht geladen werden" : "Keine ÖPNV-Linienkarte für dieses Gebiet" }
        let mb = String(format: "%.1f", Double(o.bytes) / 1e6).replacingOccurrences(of: ".", with: ",")
        return "ÖPNV \(o.laender.joined(separator: ", ")) · \(mb) MB" + (o.fehler ? " · nicht alles geladen" : "")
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

/// Reise-Einstellungen › Offline (Web `offHTML`/`offToggle`): Zeile „Offline verfügbar“ mit Schalter (Ferdinand 20.12.2026, Entwurf A).
/// Der Schalter steht an, solange ein Paket gespeichert ist oder lädt, und springt erst nach der Rückfrage um:
/// Einschalten „Offline verfügbar machen?“ → „Jetzt laden“, Ausschalten „Offline-Daten entfernen?“ → „Entfernen“ (rot).
/// Beim Laden Balken mit „Abbrechen“, gespeichert zweite Zeile „Aktualisieren“.
struct OfflineKarteAbschnitt: View {
    let reise: Reise
    @State private var einFrage = false
    @State private var ausFrage = false
    private var karten: OfflineKarten { .shared }

    var body: some View {
        let g = reise.offlineGebiet, s = karten.stand(reise.id)
        let laeuft = s?.laeuft == true, an = laeuft || s?.am != nil
        Section {
            Toggle(isOn: Binding(get: { an }, set: { neu in
                if neu { einFrage = true } else { ausFrage = true }
            })) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Offline verfügbar")
                    Text(unterzeile(s, g, laeuft: laeuft))
                        .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                        .contentTransition(.numericText())
                }
            }
            .tint(Farbe.akzent)
            .disabled(!an && g == nil)
            .accessibilityIdentifier("offlineSchalter")
            .id("offlineSchalter")   // Sprungziel des Rundgangs
            if laeuft {
                HStack(spacing: 12) {
                    ProgressView(value: Double(s?.fertig ?? 0), total: Double(max(s?.gesamt ?? 1, 1)))
                        .tint(Farbe.akzent)
                    Button("Abbrechen") { karten.abbrechen(reise.id) }
                        .buttonStyle(.borderless)
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundStyle(Farbe.akzent)
                }
            } else if let s, s.am != nil, g != nil {
                Button { karten.starten(reise) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Aktualisieren").foregroundStyle(Farbe.text)
                        Text(!Netz.shared.online ? "Geht nur mit Internet" : "\(s.kacheln) Kacheln" + (s.bisZoom > 0 ? " · bis Zoom \(s.bisZoom)" : "")
                             + (karten.oepnvText(reise.id).map { " · " + $0 } ?? ""))
                            .font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(1)
                    }
                }
                .disabled(!Netz.shared.online)
            }
        } header: {
            Text("Offline")
        } footer: {
            Text("Plan, Orte und Fotos funktionieren immer ohne Netz. Mit dem Schalter kommen Karte und ÖPNV dazu (Linien, Haltestellen, Bezirke; Verbindungen und Wege brauchen Internet). Die Karte lädt weiter, solange die App offen ist.")
        }
        .offlineRueckfragen(reise: reise, ein: $einFrage, aus: $ausFrage)
    }

    private func unterzeile(_ s: OfflineKarten.Stand?, _ g: OfflineGebiet?, laeuft: Bool) -> String {
        if let s, laeuft || s.am != nil {
            if laeuft {
                let p = Int((Double(s.fertig) * 100 / Double(max(s.gesamt, 1))).rounded())
                return "Lädt Karte … \(p) % · \(s.fertig) von \(s.gesamt)"
            }
            let mb = Double(s.bytes) / 1e6
            return "Gespeichert am \(s.am!.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "de_DE"))))"
                + (mb >= 0.1 ? " · " + String(format: "%.1f MB", mb).replacingOccurrences(of: ".", with: ",") : "")
        }
        guard let g else { return "Erst Orte mit Adresse anlegen" }
        return "Karte und ÖPNV · ca. \(g.megabyte) MB"
    }
}

/// Reiseseite › Reise › „Offline-Karte“ (Web `rspOffRow`/`offToggle`): Zeile mit Schalter wie in den Reise-Einstellungen
/// (Ferdinand 20.12.2026). Tipp auf Zeile oder Schalter fragt erst nach; der Schalter springt erst danach um.
struct OfflineKarteZeile<Symbol: View>: View {
    let reise: Reise
    @ViewBuilder let symbol: () -> Symbol
    @State private var einFrage = false
    @State private var ausFrage = false
    private var karten: OfflineKarten { .shared }

    var body: some View {
        let s = karten.stand(reise.id), g = reise.offlineGebiet
        let an = s?.laeuft == true || s?.am != nil
        let unter: String = {
            if let s, s.laeuft {
                return "Lädt Karte … \(Int((Double(s.fertig) * 100 / Double(max(s.gesamt, 1))).rounded())) %"
            }
            if let s, let am = s.am {
                let mb = Double(s.bytes) / 1e6
                return "Gespeichert am \(am.formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "de_DE"))))"
                    + (mb >= 0.1 ? " · " + String(format: "%.1f MB", mb).replacingOccurrences(of: ".", with: ",") : "")
            }
            return g == nil ? "Erst Orte mit Adresse anlegen" : "Karte und ÖPNV ohne Netz"
        }()
        InselZeile(titel: "Offline-Karte", unter: unter, pfeil: false) { symbol() }
            .padding(.trailing, 64)
            .overlay(alignment: .trailing) {
                Toggle("Offline-Karte", isOn: Binding(get: { an }, set: { _ in fragen(an) }))
                    .labelsHidden()
                    .tint(Farbe.akzent)
                    .padding(.trailing, 16)
                    .accessibilityIdentifier("offlineZeileSchalter")
            }
            .onTapGesture { fragen(an) }
            .disabled(!an && g == nil)
            .offlineRueckfragen(reise: reise, ein: $einFrage, aus: $ausFrage)
    }

    private func fragen(_ an: Bool) {
        if an { ausFrage = true } else { einFrage = true }
    }
}

extension View {
    /// Rückfragen beim Ein- und Ausschalten der Offline-Karte (Web `offToggle`, askConfirm)
    func offlineRueckfragen(reise: Reise, ein: Binding<Bool>, aus: Binding<Bool>) -> some View {
        let karten = OfflineKarten.shared, s = karten.stand(reise.id), g = reise.offlineGebiet
        let fuer = reise.name.isEmpty ? "" : " für \(reise.name)"
        let frei = (s?.bytes ?? 0) > 0
            ? ", " + String(format: "%.1f", Double(s?.bytes ?? 0) / 1e6).replacingOccurrences(of: ".", with: ",") + " MB werden frei" : ""
        return self
            .confirmationDialog("Offline verfügbar machen?", isPresented: ein, titleVisibility: .visible) {
                Button("Jetzt laden") { karten.starten(reise) }
                Button("Abbrechen", role: .cancel) {}
            } message: {
                Text("Karte und ÖPNV\(fuer) werden auf diesem Gerät gespeichert" + (g.map { ": ca. \($0.kacheln) Kacheln, etwa \($0.megabyte) MB" } ?? "") + ". WLAN empfohlen.")
            }
            .confirmationDialog("Offline-Daten entfernen?", isPresented: aus, titleVisibility: .visible) {
                Button("Entfernen", role: .destructive) { karten.loeschen(reise.id) }
                Button("Abbrechen", role: .cancel) {}
            } message: {
                Text("Karte und ÖPNV\(fuer) werden von diesem Gerät gelöscht" + frei + ". Plan, Orte und Fotos bleiben.")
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
