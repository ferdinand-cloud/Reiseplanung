import SwiftUI
import Network
import Observation
import UIKit
import FirebaseAuth
import YovamoKern

// Zuständig: Thread „Chats lokal speichern, Reisefotos zentral“ (Speicherkonzept, Ferdinand 17.12.2026), Bereich Fotos.
// Reisefotos später hochladen, „wenn es passt“ (Regel im Kern: HochladenRegel):
// - Fotos, die nicht sofort hochgehen dürfen (kein WLAN, Stromsparmodus, Datensparmodus, kein Netz), liegen als JPEG in
//   Application Support/Hochladen (NICHT Caches: übersteht App-Updates, iOS räumt dort nie auf, liegt im normalen
//   iPhone-iCloud-Backup; Ferdinand 17.12.2026) und gehen automatisch hoch, sobald es passt – auch nach Neustart der App.
// - Ablauf wie sonst: erst Datei + Foto-Dokument, dann Zuordnung in der Reise (`photos[ort]`). So zeigt die Reise anderen
//   nie ein Foto, das es noch nicht gibt. Ein Fotospot entsteht sofort (kleine Textänderung), seine Fotos folgen.
// - Ohne WLAN beim ersten Mal einmal fragen (System-Abfrage wie Fotozugriff/Mitteilungen): `.hochladenFrage()` an der Wurzel.
// - Einstellung „Reisefotos hochladen“ und „Jetzt hochladen“ in Einstellungen › Offline und Speicher.

/// Ein wartender Auftrag: Fotos für einen Ort einer Reise
nonisolated struct HochladenAuftrag: Codable, Sendable, Identifiable, Equatable {
    var id: String
    var reise: String
    var ort: String
    /// noch nicht hochgeladen (Foto-IDs, Datei `<id>.jpg` im Ordner)
    var fotos: [String]
    /// hochgeladen, noch nicht in der Reise zugeordnet
    var fertig: [String] = []
    /// Foto-Dokument `priv` (privat oder Ort privat)
    var privat: Bool
    /// Zuordnung `privPh` (Standard „Neues startet als Privat“)
    var zuordnenPrivat: Bool
    var teilen: [String]
    var ich: String
    var at: Double
    var versuche = 0
}

extension GeraeteEinstellung {
    /// „Reisefotos hochladen“: offen (noch nie gefragt) / erlaubt („Auch mobile Daten“) / nurWlan (Standard)
    static var mobileDaten: HochladenRegel.Mobil {
        get { HochladenRegel.Mobil(rawValue: UserDefaults.standard.string(forKey: "rp-upcell") ?? "") ?? .offen }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "rp-upcell") }
    }
}

@Observable
final class HochladenWarteschlange {
    static let shared = HochladenWarteschlange()

    private(set) var auftraege: [HochladenAuftrag] = []
    private(set) var lage = HochladenRegel.Lage(netz: .wlan)
    private(set) var laeuft = false
    /// System-Abfrage „Mobile Daten nutzen?“ zeigen
    var frage = false
    /// Bytes der wartenden Dateien (für Anzeige)
    private(set) var groesse: Int64 = 0

    @ObservationIgnored private let monitor = NWPathMonitor()
    @ObservationIgnored private var gestartet = false

    /// Wartende Fotos insgesamt (noch nicht hochgeladen oder noch nicht zugeordnet)
    var anzahl: Int { auftraege.reduce(0) { $0 + $1.fotos.count + $1.fertig.count } }

    var entscheidung: HochladenRegel.Entscheidung {
        HochladenRegel.entscheiden(lage, mobil: GeraeteEinstellung.mobileDaten)
    }

    /// Kurztext „3 Fotos warten auf WLAN“ (nil, wenn nichts wartet)
    var hinweis: String? {
        guard anzahl > 0 else { return nil }
        if laeuft { return anzahl == 1 ? "1 Foto wird hochgeladen" : "\(anzahl) Fotos werden hochgeladen" }
        switch entscheidung {
        case let .warten(g): return HochladenRegel.hinweis(anzahl: anzahl, grund: g)
        case .fragen: return HochladenRegel.hinweis(anzahl: anzahl, grund: .wlan)
        case .jetzt: return anzahl == 1 ? "1 Foto wartet" : "\(anzahl) Fotos warten"
        }
    }

    private init() {
        auftraege = Self.indexLesen()
        groesse = Self.ordnerGroesse()
    }

    /// Netz und Stromsparmodus beobachten, Wartendes abarbeiten (einmal an der Wurzel, `.hochladenFrage()`)
    func starten() {
        guard !gestartet else { return }
        gestartet = true
        monitor.pathUpdateHandler = { p in
            let netz: HochladenRegel.Netz = p.status == .satisfied ? (p.isExpensive ? .mobil : .wlan) : .keins
            let eng = p.isConstrained
            Task { @MainActor in HochladenWarteschlange.shared.netzNeu(netz, wenigDaten: eng) }
        }
        monitor.start(queue: DispatchQueue(label: "yovamo.hochladen.netz"))
        lage.stromsparen = ProcessInfo.processInfo.isLowPowerModeEnabled
        NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { _ in
            let an = ProcessInfo.processInfo.isLowPowerModeEnabled
            Task { @MainActor in HochladenWarteschlange.shared.stromNeu(an) }
        }
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in HochladenWarteschlange.shared.abarbeiten() }
        }
        abarbeiten()
    }

    private func netzNeu(_ netz: HochladenRegel.Netz, wenigDaten: Bool) {
        lage.netz = netz
        lage.wenigDaten = wenigDaten
        abarbeiten()
    }

    private func stromNeu(_ an: Bool) {
        lage.stromsparen = an
        abarbeiten()
    }

    /// Antwort auf die Abfrage bzw. Einstellung
    func mobilSetzen(_ erlaubt: Bool) {
        GeraeteEinstellung.mobileDaten = erlaubt ? .erlaubt : .nurWlan
        frage = false
        abarbeiten()
    }

    /// Fotos vormerken: Dateien sichern, Auftrag speichern; danach sofort versuchen bzw. einmal fragen
    func vormerken(reise: String, ort: String, fotos: [(id: String, jpeg: Data)], privat: Bool, zuordnenPrivat: Bool,
                   teilen: [String], ich: String) {
        guard !fotos.isEmpty else { return }
        var ids: [String] = []
        for f in fotos {
            do { try f.jpeg.write(to: Self.datei(f.id), options: .atomic); ids.append(f.id) } catch { continue }
            // eigene Ansicht zeigt das Foto sofort, sobald es zugeordnet ist (gleiche Datei wie nach dem Hochladen)
            FotoLader.shared.vormerken(reise: reise, foto: f.id, jpeg: f.jpeg)
        }
        guard !ids.isEmpty else { return }
        auftraege.append(HochladenAuftrag(id: FotoEinordnen.kennung("up"), reise: reise, ort: ort, fotos: ids, privat: privat,
                                          zuordnenPrivat: zuordnenPrivat, teilen: teilen, ich: ich,
                                          at: Date().timeIntervalSince1970 * 1000))
        sichern()
        abarbeiten()
    }

    /// Wartendes hochladen, wenn es passt (`vonHand`: „Jetzt hochladen“, nur Netz nötig)
    func abarbeiten(vonHand: Bool = false) {
        guard !laeuft, !auftraege.isEmpty, !Beispielschutz.an else { return }
        switch HochladenRegel.entscheiden(lage, mobil: GeraeteEinstellung.mobileDaten, vonHand: vonHand) {
        case .fragen:
            if UIApplication.shared.applicationState == .active { frage = true }
            return
        case .warten: return
        case .jetzt: break
        }
        laeuft = true
        // etwas Zeit, falls die App währenddessen in den Hintergrund geht (iOS gibt ~30 s)
        let marke = HintergrundMarke()
        marke.id = UIApplication.shared.beginBackgroundTask(withName: "Fotos hochladen") { marke.beenden() }
        Task {
            defer {
                laeuft = false
                groesse = Self.ordnerGroesse()
                marke.beenden()
            }
            for a in auftraege {
                guard vonHand || entscheidung == .jetzt else { return }
                await Beispielschutz.$echtesKonto.withValue(true) { await erledigen(a, vonHand: vonHand) }
            }
        }
    }

    /// Wartende Fotos eines Auftrags verwerfen (Einstellungen › „Verwerfen“, z. B. Reise gelöscht)
    func verwerfen(_ a: HochladenAuftrag) {
        (a.fotos + a.fertig).forEach { try? FileManager.default.removeItem(at: Self.datei($0)) }
        auftraege.removeAll { $0.id == a.id }
        sichern()
        groesse = Self.ordnerGroesse()
    }

    private func erledigen(_ start: HochladenAuftrag, vonHand: Bool) async {
        // anderes Konto angemeldet: liegen lassen, bis die Person wieder angemeldet ist
        guard Auth.auth().currentUser?.uid == start.ich else { return }
        var a = start
        while let foto = a.fotos.first {
            guard vonHand || entscheidung == .jetzt else { ersetzen(a); return }
            guard let jpeg = try? Data(contentsOf: Self.datei(foto)) else { a.fotos.removeFirst(); continue }
            do {
                try await FotoHochladen.hochladen(reise: a.reise, foto: foto, jpeg: jpeg, ort: a.ort, ich: a.ich,
                                                  privat: a.privat, teilenMit: a.teilen)
                a.fotos.removeFirst()
                a.fertig.append(foto)
                ersetzen(a)
            } catch {
                a.versuche += 1
                ersetzen(a)
                return
            }
        }
        if !a.fertig.isEmpty, let _ = await zuordnen(a) {
            a.versuche += 1
            ersetzen(a)
            return
        }
        verwerfen(a)   // alles oben: Dateien liegen im Foto-Zwischenspeicher (FotoLader), Auftrag weg
    }

    /// Zuordnung in der Reise über ein eigenes ReiseModell (gleicher Weg wie Planer, ReiseSpeicher mit Dreiwege-Abgleich)
    private func zuordnen(_ a: HochladenAuftrag) async -> String? {
        let m = ReiseModell()
        m.starten(id: a.reise, uid: a.ich, beobachter: false)
        defer { m.stoppen() }
        for _ in 0..<75 where m.laedt || m.reise == nil {
            try? await Task.sleep(for: .milliseconds(200))
        }
        guard !m.laedt, m.reise != nil else { return "Reise nicht geladen" }
        return await m.aendernMit { FotoEinordnen.anhaengen($0, ort: a.ort, fotos: a.fertig, privat: a.zuordnenPrivat) }
    }

    private func ersetzen(_ a: HochladenAuftrag) {
        if let i = auftraege.firstIndex(where: { $0.id == a.id }) { auftraege[i] = a }
        sichern()
    }

    // MARK: Ablage (Application Support, im iPhone-Backup)

    nonisolated private static var ordner: URL {
        let basis = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let o = basis.appendingPathComponent("Hochladen", isDirectory: true)
        try? FileManager.default.createDirectory(at: o, withIntermediateDirectories: true)
        return o
    }

    nonisolated private static func datei(_ foto: String) -> URL {
        ordner.appendingPathComponent(foto.replacingOccurrences(of: "/", with: "_") + ".jpg")
    }

    nonisolated private static var index: URL { ordner.appendingPathComponent("auftraege.json") }

    nonisolated private static func indexLesen() -> [HochladenAuftrag] {
        guard let d = try? Data(contentsOf: index) else { return [] }
        return (try? JSONDecoder().decode([HochladenAuftrag].self, from: d)) ?? []
    }

    private func sichern() {
        if let d = try? JSONEncoder().encode(auftraege) { try? d.write(to: Self.index, options: .atomic) }
    }

    nonisolated private static func ordnerGroesse() -> Int64 {
        let dateien = (try? FileManager.default.contentsOfDirectory(at: ordner, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        return dateien.reduce(0) { $0 + Int64((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0) }
    }
}

/// Kennung der Hintergrundzeit (iOS ruft den Ablauf-Block auf dem Haupt-Thread)
private final class HintergrundMarke {
    var id = UIBackgroundTaskIdentifier.invalid
    func beenden() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}

/// Einmalige Abfrage „Fotos über mobile Daten hochladen?“ (System-Hinweis wie Fotozugriff/Mitteilungen) + Start der Warteschlange.
private struct HochladenFrage: ViewModifier {
    @State private var w = HochladenWarteschlange.shared

    func body(content: Content) -> some View {
        content
            .task { w.starten() }
            .alert("Fotos über mobile Daten hochladen?",
                   isPresented: Binding(get: { w.frage }, set: { if !$0 { w.frage = false } })) {
                Button("Nur über WLAN", role: .cancel) { w.mobilSetzen(false) }
                Button("Mobile Daten nutzen") { w.mobilSetzen(true) }
            } message: {
                Text("Du bist gerade nicht im WLAN. Deine Fotos sind auf dem iPhone gespeichert und werden hochgeladen, sobald es passt. Ändern kannst du das in Einstellungen › Offline und Speicher.")
            }
    }
}

extension View {
    /// An der Wurzel der App (wie `.chatHinweis()`)
    func hochladenFrage() -> some View { modifier(HochladenFrage()) }
}

/// Einstellungen › Offline und Speicher: „Reisefotos hochladen“ + wartende Fotos
struct HochladenEinstellungen: View {
    @State private var w = HochladenWarteschlange.shared
    @State private var mobil = GeraeteEinstellung.mobileDaten == .erlaubt

    var body: some View {
        Section {
            Picker(selection: $mobil) {
                Text("Nur über WLAN").tag(false)
                Text("Auch mobile Daten").tag(true)
            } label: {
                EinstellungsZeile(titel: "Reisefotos hochladen", symbol: "arrow.up.circle")
            }
            .onChange(of: mobil) { _, neu in w.mobilSetzen(neu) }
            if let h = w.hinweis {
                HStack {
                    EinstellungsZeile(titel: h, symbol: "clock")
                    Spacer()
                    Text(SpeicherEinstellungen.mb(w.groesse)).foregroundStyle(Farbe.leise)
                }
                Button("Jetzt hochladen") { w.abarbeiten(vonHand: true) }
                    .disabled(w.laeuft || w.lage.netz == .keins)
                ForEach(w.auftraege.filter { $0.versuche >= 5 }) { a in
                    Button("\(a.fotos.count + a.fertig.count) Fotos verwerfen (Hochladen klappt nicht)", role: .destructive) { w.verwerfen(a) }
                        .foregroundStyle(Farbe.loeschen)
                }
            }
        } header: {
            Text("Hochladen")
        } footer: {
            Text("Neue Reisefotos bleiben auf dem iPhone und werden hochgeladen, sobald es passt. Im Stromsparmodus und mit „Wenig Daten“ pausiert das Hochladen.")
        }
    }
}
