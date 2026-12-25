import SwiftUI
import Network
import Observation
import UIKit
import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage
import YovamoKern

// Zuständig: Thread „Geteilte Story sofort sichtbar zeigen“ (Ferdinand 25.12.2026).
// „Teilen“ legt die Story sofort auf dem Gerät ab und schließt die Seite. Sie steht gleich im eigenen Kreis der Stories-Leiste
// (Foto, Ring füllt sich nach Dateigröße, „Wird geteilt“), danach kurz „Geteilt“ und eine Meldung mit „Ansehen“.
// Fehler: roter Ring mit „!“ und „Nicht geteilt“, Tipp = Erneut versuchen · Ansehen · Verwerfen. Nichts geht verloren: Bild und Angaben
// liegen in Application Support/story-postausgang (wie Chat/ChatPostausgang), weiter geht es bei Netz, App vorn und nach Neustart.
// Ausnahme Absturz mitten im Versuch: dann „Nicht geteilt“ und nur von Hand erneut (nie eine Absturzschleife beim Start).
// Nie doppelt: Kennung steht vor dem ersten Versuch fest (Kern StoryPostausgang), geschrieben wird in einer Transaktion, die eine schon
// vorhandene Story erkennt. Ein Batch wäre falsch: er wartet ohne Netz still in Firestore und käme später zusätzlich an.

/// Schreibweg zum Server (Storage-Datei, dann Story + Verzeichnis, dann Markierte)
nonisolated enum StorySenden {
    static func senden(_ a: StoryAuftrag, jpeg: Data, fortschritt: @escaping @Sendable (Double) -> Void) async throws {
        try Beispielschutz.pruefen()
        // Ein früherer Versuch kann angekommen sein, obwohl die Antwort verloren ging
        let da = try await Firestore.firestore().collection("stories").document(a.ich).collection("items").document(a.id)
            .getDocument(source: .server).exists
        if !da {
            let m = StorageMetadata()
            m.contentType = "image/jpeg"
            // Sichtbarkeit in den Metadaten: Storage-Regeln lesen höchstens 2 Dokumente
            var md = ["by": a.ich, "lv": a.stufe, "exp": String(Int64(a.ablauf))]
            if let an = a.an { md["to"] = an.joined(separator: ",") }
            if !a.markiert.isEmpty { md["tg"] = a.markiert.joined(separator: ",") }
            m.customMetadata = md
            _ = try await Storage.storage().reference(withPath: "stories/\(a.ich)/\(a.id)").putDataAsync(jpeg, metadata: m) { p in
                if let p, p.totalUnitCount > 0 { fortschritt(Double(p.completedUnitCount) / Double(p.totalUnitCount)) }
            }
            try await eintragen(a)
        }
        markierteEintragen(a)
    }

    private static func eintragen(_ a: StoryAuftrag) async throws {
        try Beispielschutz.pruefen()
        try await withCheckedThrowingContinuation { (fort: CheckedContinuation<Void, Error>) in
            let db = Firestore.firestore()
            db.runTransaction({ (tx, fehler) -> Any? in
                let ref = db.collection("stories").document(a.ich).collection("items").document(a.id)
                let idx = db.collection("stidx").document(a.ich)
                do {
                    if try tx.getDocument(ref).exists { return true }
                    let alt = try tx.getDocument(idx).data()?["l"] as? [[String: Any]] ?? []
                    let exp = Timestamp(date: Date(timeIntervalSince1970: a.ablauf / 1000))
                    // laufende eigene Stories im Verzeichnis behalten, neue anhängen
                    var l = alt.filter { (($0["exp"] as? Timestamp)?.dateValue().timeIntervalSince1970 ?? 0) * 1000 > a.um && ($0["s"] as? String) != a.id }
                    l.append(["s": a.id, "exp": exp, "lv": a.stufe])
                    tx.setData(felder(a, exp: exp), forDocument: ref)
                    tx.setData(["l": l], forDocument: idx)
                    return true
                } catch {
                    fehler?.pointee = error as NSError
                    return nil
                }
            }, completion: { _, f in
                if let f { fort.resume(throwing: f) } else { fort.resume() }
            })
        }
    }

    /// Story-Dokument (docs/DATENMODELL.md, Web stPost)
    static func felder(_ a: StoryAuftrag, exp: Any) -> [String: Any] {
        var d: [String: Any] = ["by": a.ich, "lv": a.stufe, "at": Int64(a.um), "tx": a.text, "exp": exp, "th": a.vorschau,
                                "tr": a.reise, "name": a.name, "st": 1]
        if let o = a.ort {
            d["pl"] = ["n": o.name, "c": o.kategorie, "la": o.breite, "lo": o.laenge, "addr": o.adresse] as [String: Any]
        } else {
            d["pl"] = NSNull()
        }
        if let an = a.an { d["to"] = an }
        if !a.markiert.isEmpty { d["tg"] = a.markiert }
        // fw:false (Freunde dürfen nicht teilen), rp (geteilte fremde Story) – Ferdinand 16.12.2026, Regeln 23
        if !a.teilbar { d["fw"] = false }
        // Enge Freunde (19.12.2026): nur Anzeige-Merkmal wie Web `cf`, Rechte laufen über `to`
        if a.engeFreunde { d["cf"] = true }
        if let q = a.quelle { d["rp"] = ["o": q.besitzer, "s": q.story, "n": q.name] }
        return d
    }

    /// Verzeichnis der Markierten (Mitteilung + Push), je Person einzeln: die Regeln schlagen je Person nach, ein gemeinsames
    /// Schreiben stößt an die Grenze von 20 Zugriffen (Fehler 08.12.). Feste Kennung, also nie doppelt.
    private static func markierteEintragen(_ a: StoryAuftrag) {
        guard !Beispielschutz.an else { return }
        for u in a.markiert {
            Firestore.firestore().collection("tagIn").document(u).collection("items").document("s_\(a.ich)_\(a.id)")
                .setData(["k": "s", "t": a.ich, "p": a.id, "by": a.ich, "byn": String(a.name.prefix(60)),
                          "pl": String((a.ort?.name ?? "").prefix(120)), "at": Int64(a.um), "sh": false])
        }
    }

    /// Lehnt der Server ab (Rechte)? Dann hilft Warten nicht.
    static func abgelehnt(_ e: Error) -> Bool {
        let n = e as NSError
        return (n.domain == FirestoreErrorDomain && n.code == FirestoreErrorCode.Code.permissionDenied.rawValue)
            || (n.domain == StorageErrorDomain && n.code == StorageErrorCode.unauthorized.rawValue)
    }
}

@Observable
final class StoryHochladen {
    typealias Weg = @Sendable (StoryAuftrag, Data, @escaping @Sendable (Double) -> Void) async throws -> Void

    /// eigene Fassung für die Beispielreise im Rundgang (Beispielschutz)
    static var shared: StoryHochladen { Beispielschutz.an ? beispiel : echt }
    private static let echt = StoryHochladen(ordner: Vorschau.name == nil ? StoryHochladen.standardOrdner : nil,
                                             weg: Vorschau.name == nil ? StoryHochladen.serverWeg : StoryHochladen.vorschauWeg)
    private static let beispiel = StoryHochladen(ordner: nil, weg: { _, _, _ in throw Beispielschutz.Fehler() })

    private static let serverWeg: Weg = { a, jpeg, fortschritt in try await StorySenden.senden(a, jpeg: jpeg, fortschritt: fortschritt) }

    private(set) var liste: StoryPostausgang
    /// Anteil 0…1 je Kennung
    private(set) var fortschritt: [String: Double] = [:]
    /// Meldung unten (`.storyMeldung()` an der Wurzel und über Bereichen, aus denen geteilt wird)
    var meldung: UntenMeldung?
    /// Bereiche, die die Meldung zeigen können: nur der oberste zeigt sie (sonst öffnet „Ansehen“ zweimal)
    var plaetze: [UUID] = []
    /// „Ansehen“ in der Meldung
    var ansehen: StoryOeffnen?

    /// ohne neuen Fortschritt so lange (s) → „nicht geteilt“ (Storage versucht es sonst 10 Minuten still weiter)
    @ObservationIgnored var geduld: Double = 45
    @ObservationIgnored private let ordner: URL?
    @ObservationIgnored private let weg: Weg
    @ObservationIgnored private var bilder: [String: Data] = [:]
    /// Sekunden ohne neuen Fortschritt, gezählt nur, während die App läuft (im Hintergrund angehalten zählt nicht)
    @ObservationIgnored private var stille: [String: Double] = [:]
    /// Nummer des laufenden Versuchs (ein verspäteter alter Fehler darf den neuen Versuch nicht stören)
    @ObservationIgnored private var versuch: [String: Int] = [:]
    @ObservationIgnored private var verworfen: Set<String> = []
    @ObservationIgnored private let monitor = NWPathMonitor()
    @ObservationIgnored private var gestartet = false
    @ObservationIgnored private var imHintergrund = false

    init(ordner: URL?, weg: @escaping Weg) {
        self.ordner = ordner
        self.weg = weg
        liste = StoryPostausgang(Self.lesen(ordner))
        for a in liste.auftraege {
            guard let d = Self.bildLesen(ordner, a.id) else { liste.entfernen(a.id); Self.ordnerWeg(ordner, a.id); continue }
            bilder[a.id] = d
            FotoLader.shared.vormerken(story: a.id, von: a.ich, jpeg: d)
        }
    }

    /// Netz und App-Rückkehr beobachten, Wartendes weiterschicken (an der Wurzel, `.storyMeldung(wurzel: true)`)
    func starten() {
        guard FirebaseStart.an, !gestartet else { return }
        gestartet = true
        monitor.pathUpdateHandler = Self.netzRuf()
        monitor.start(queue: DispatchQueue(label: "yovamo.story.netz"))
        NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in StoryHochladen.shared.weiter() }
        }
        // Sofort im Aufruf ablegen (kein Task): danach darf iOS die App jederzeit anhalten oder beenden
        for (n, hinten) in [(UIApplication.didEnterBackgroundNotification, true), (UIApplication.willTerminateNotification, true),
                            (UIApplication.willEnterForegroundNotification, false)] {
            NotificationCenter.default.addObserver(forName: n, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { StoryHochladen.echt.hintergrund(hinten) }
            }
        }
        weiter()
    }

    nonisolated private static func netzRuf() -> @Sendable (NWPath) -> Void {
        { p in
            guard p.status == .satisfied else { return }
            Task { @MainActor in StoryHochladen.shared.weiter() }
        }
    }

    /// Laufendes gilt im Hintergrund als wartend (Beenden dort ist normal), im Vordergrund als laufend (Ende = Absturz)
    func hintergrund(_ ja: Bool) {
        imHintergrund = ja
        for a in liste.ablage(imHintergrund: ja) { sichern(a) }
    }

    func weiter() {
        guard FirebaseStart.an, let ich = Auth.auth().currentUser?.uid else { return }
        for id in liste.vonSelbst(ich: ich, jetzt: Self.jetzt) { losschicken(id, vonHand: false) }
    }

    // MARK: Teilen

    /// „Teilen“ getippt: ablegen, sofort zeigen, hochladen. Dieselbe Kennung ein zweites Mal ändert nichts.
    /// false = konnte nicht auf dem Gerät abgelegt werden (Speicher voll), dann bleibt die Seite offen.
    func teilen(_ a: StoryAuftrag, jpeg: Data, melden: Bool) -> Bool {
        if liste[a.id] != nil { return true }
        guard ablegen(a, jpeg: jpeg), liste.aufnehmen(a) else { return false }
        bilder[a.id] = jpeg
        FotoLader.shared.vormerken(story: a.id, von: a.ich, jpeg: jpeg)
        if melden { meldung = UntenMeldung("Story wird geteilt", symbol: "arrow.up.circle", unter: "Du kannst die App weiter benutzen") }
        hochladen(a, vonHand: true)
        return true
    }

    /// Erneut versuchen (von Hand oder von selbst); läuft schon einer, passiert nichts
    func losschicken(_ id: String, vonHand: Bool) {
        guard let a = liste.beginnen(id, jetzt: Self.jetzt) else { return }
        // Ohne diesen Vermerk würde ein Absturz beim nächsten Start nicht erkannt: dann nicht von selbst beginnen
        guard sichern(StoryPostausgang.ablage(a, imHintergrund: imHintergrund)) || vonHand else { liste.setzen(id, .fehler); return }
        hochladen(a, vonHand: vonHand)
    }

    /// Verwerfen (auch „Löschen“ in der Story, solange sie noch nicht oben ist). true = sie war noch nicht beim Server
    @discardableResult
    func verwerfen(_ id: String) -> Bool {
        guard let a = liste.entfernen(id) else { return false }
        aufraeumen(id)
        guard a.zustand != .fertig else { return false }
        verworfen.insert(id)
        // schon angekommen (Antwort verloren) oder Datei schon oben: am Server wegräumen
        if FirebaseStart.an, a.zustand != .laeuft { Task { await StoryVerwalten.loeschen(ich: a.ich, sid: id, reisen: []) } }
        return true
    }

    private func hochladen(_ a: StoryAuftrag, vonHand: Bool) {
        guard let jpeg = bilder[a.id] else { liste.setzen(a.id, .fehler); return }
        let nr = (versuch[a.id] ?? 0) + 1
        versuch[a.id] = nr
        fortschritt[a.id] = 0
        stille[a.id] = 0
        // etwas Zeit, falls die App währenddessen in den Hintergrund geht (iOS gibt ~30 s)
        let marke = StoryHintergrundMarke()
        marke.id = UIApplication.shared.beginBackgroundTask(withName: "Story teilen") { marke.beenden() }
        let weg = weg, id = a.id
        Task {
            defer { marke.beenden() }
            do {
                // läuft weiter mit dem echten Konto, auch wenn inzwischen der Rundgang aufgeht
                try await Beispielschutz.$echtesKonto.withValue(!Beispielschutz.an) {
                    try await weg(a, jpeg) { f in Task { @MainActor in self.regung(id, nr, f) } }
                }
                angekommen(a)
            } catch {
                gescheitert(id, nr, abgelehnt: StorySenden.abgelehnt(error), vonHand: vonHand)
            }
        }
        Task {
            while versuch[id] == nr, liste[id]?.zustand == .laeuft {
                let takt = min(1, geduld / 4)
                try? await Task.sleep(for: .seconds(takt))
                guard versuch[id] == nr, let s = stille[id] else { return }
                stille[id] = s + takt
                if s + takt > geduld { gescheitert(id, nr, abgelehnt: false, vonHand: vonHand) }
            }
        }
    }

    private func regung(_ id: String, _ nr: Int, _ f: Double) {
        guard versuch[id] == nr, liste[id]?.zustand == .laeuft, f > fortschritt[id] ?? 0 else { return }
        fortschritt[id] = f
        stille[id] = 0
    }

    private func angekommen(_ a: StoryAuftrag) {
        if verworfen.contains(a.id) {   // während des Hochladens verworfen: wieder entfernen
            if FirebaseStart.an { Task { await StoryVerwalten.loeschen(ich: a.ich, sid: a.id, reisen: []) } }
            return
        }
        guard let z = liste[a.id]?.zustand, z != .fertig else { return }
        withAnimation(Bewegung.ruhig) { liste.setzen(a.id, .fertig) }
        let bild = eintrag(a).bild
        aufraeumen(a.id)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        meldung = UntenMeldung("Story geteilt", symbol: "checkmark", unter: "\(a.stunden) h sichtbar", aktion: "Ansehen") { [weak self] in
            self?.ansehen = StoryOeffnen(stapel: [StoryStapel(id: a.ich, person: a.ich, titel: "Deine Story", bilder: [bild])], start: a.ich)
        }
        // „Geteilt“ am Kreis stehen lassen, bis die Story auch über den Horcher da ist (sonst verschwände sie kurz)
        Task {
            for _ in 1...10 {
                try? await Task.sleep(for: .seconds(3))
                if StoriesModell.shared.eigene.contains(where: { $0.id == a.id }) { break }
            }
            withAnimation(Bewegung.ruhig) { _ = liste.entfernen(a.id) }
        }
    }

    private func gescheitert(_ id: String, _ nr: Int, abgelehnt: Bool, vonHand: Bool) {
        guard versuch[id] == nr, liste[id]?.zustand == .laeuft else { return }
        let ohneNetz = !Netz.shared.online && !abgelehnt
        withAnimation(Bewegung.ruhig) { liste.setzen(id, abgelehnt ? .abgelehnt : ohneNetz ? .wartet : .fehler) }
        fortschritt[id] = nil
        if let a = liste[id] { sichern(a) }
        guard vonHand else { return }   // von selbst gestartete Versuche melden sich nur am Kreis
        if ohneNetz {
            meldung = UntenMeldung("Kein Internet", symbol: "wifi.slash", unter: "Deine Story wird geteilt, sobald du online bist")
        } else {
            var m = UntenMeldung("Story nicht geteilt", symbol: "exclamationmark.triangle", unter: abgelehnt ? "Keine Berechtigung" : "Sie bleibt auf dem iPhone",
                                 aktion: "Erneut") { [weak self] in self?.losschicken(id, vonHand: true) }
            m.fehler = true
            meldung = m
        }
    }

    // MARK: Anzeige

    /// eigene Stories, die (noch) nicht vom Server kommen
    func eintraege(_ ich: String) -> [StoryEintrag] { liste.auftraege.filter { $0.ich == ich }.map { eintrag($0) } }

    private func eintrag(_ a: StoryAuftrag) -> StoryEintrag {
        StoryEintrag(id: a.id, von: a.ich, felder: StorySenden.felder(a, exp: a.ablauf))
    }

    // MARK: Ablage

    nonisolated private static var jetzt: Double { Date().timeIntervalSince1970 * 1000 }

    nonisolated static var standardOrdner: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("story-postausgang", isDirectory: true)
    }

    private func ablegen(_ a: StoryAuftrag, jpeg: Data) -> Bool {
        guard let o = ordner?.appendingPathComponent(a.id, isDirectory: true) else { return true }
        do {
            try FileManager.default.createDirectory(at: o, withIntermediateDirectories: true)
            try jpeg.write(to: o.appendingPathComponent("bild.jpg"), options: .atomic)
            try JSONEncoder().encode(a).write(to: o.appendingPathComponent("meta.json"), options: .atomic)
            return true
        } catch {
            try? FileManager.default.removeItem(at: o)
            return false
        }
    }

    @discardableResult
    private func sichern(_ a: StoryAuftrag) -> Bool {
        guard let o = ordner?.appendingPathComponent(a.id, isDirectory: true) else { return true }
        do {
            try JSONEncoder().encode(a).write(to: o.appendingPathComponent("meta.json"), options: .atomic)
            return true
        } catch { return false }
    }

    private func aufraeumen(_ id: String) {
        bilder[id] = nil
        fortschritt[id] = nil
        stille[id] = nil
        Self.ordnerWeg(ordner, id)
    }

    private static func ordnerWeg(_ ordner: URL?, _ id: String) {
        guard let ordner, !id.isEmpty else { return }
        try? FileManager.default.removeItem(at: ordner.appendingPathComponent(id, isDirectory: true))
    }

    private static func lesen(_ ordner: URL?) -> [StoryAuftrag] {
        guard let ordner, let l = try? FileManager.default.contentsOfDirectory(at: ordner, includingPropertiesForKeys: nil) else { return [] }
        return l.compactMap { u in (try? Data(contentsOf: u.appendingPathComponent("meta.json"))).flatMap { try? JSONDecoder().decode(StoryAuftrag.self, from: $0) } }
    }

    private static func bildLesen(_ ordner: URL?, _ id: String) -> Data? {
        ordner.flatMap { try? Data(contentsOf: $0.appendingPathComponent(id, isDirectory: true).appendingPathComponent("bild.jpg")) }
    }

    /// Vorschau/Oberflächentest ohne Firebase: Ring füllt sich in rund 2 s, mit `-story-langsam` in 10 s
    /// (sonst ist er im Oberflächentest schon fertig, bevor der Test hinsieht); mit `-story-fehler` scheitert der erste Versuch
    private static let vorschauWeg: Weg = { a, _, fortschritt in
        let takt = ProcessInfo.processInfo.arguments.contains("-story-langsam") ? 1250 : 250
        for i in 1...8 {
            try await Task.sleep(for: .milliseconds(takt))
            fortschritt(Double(i) / 8)
        }
        if ProcessInfo.processInfo.arguments.contains("-story-fehler"), await VorschauVersuche.shared.erster(a.id) {
            throw URLError(.networkConnectionLost)
        }
    }

    private actor VorschauVersuche {
        static let shared = VorschauVersuche()
        private var gesehen: Set<String> = []
        func erster(_ id: String) -> Bool { gesehen.insert(id).inserted }
    }
}

/// Kennung der Hintergrundzeit (iOS ruft den Ablauf-Block auf dem Haupt-Thread)
private final class StoryHintergrundMarke {
    var id = UIBackgroundTaskIdentifier.invalid
    func beenden() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}

/// Meldung „Story wird geteilt / geteilt / nicht geteilt“ und „Ansehen“
private struct StoryMeldung: ViewModifier {
    let wurzel: Bool
    @State private var platz = UUID()
    private var h: StoryHochladen { StoryHochladen.shared }
    private var oben: Bool { h.plaetze.last == platz }

    func body(content: Content) -> some View {
        content
            .untenMeldung(Binding(get: { oben ? h.meldung : nil }, set: { h.meldung = $0 }), abstandUnten: wurzel ? 62 : 12)
            .fullScreenCover(item: Binding(get: { oben ? h.ansehen : nil }, set: { h.ansehen = $0 })) { o in
                StoryAnsicht(stapel: o.stapel, aktuell: o.start, gesehen: { b in
                    if case let .story(_, sid) = b.quelle { StoriesModell.shared.alsGesehen(sid) }
                })
            }
            .onAppear { if !h.plaetze.contains(platz) { h.plaetze.append(platz) } }
            .onDisappear { if !wurzel { h.plaetze.removeAll { $0 == platz } } }
            .task { if wurzel { h.starten() } }
    }
}

extension View {
    /// An der Wurzel (`wurzel: true`, über der Leiste) und an Bereichen, die über der Wurzel liegen und Stories teilen
    func storyMeldung(wurzel: Bool = false) -> some View { modifier(StoryMeldung(wurzel: wurzel)) }
}

/// Eigener Kreis, solange eine Story unterwegs ist: Foto der Story mit Ring (füllt sich, fertig = Akzent, Fehler = rot)
struct StoryUnterwegsKreis: View {
    let auftrag: StoryAuftrag
    let anteil: Double

    private var fehler: Bool { auftrag.zustand.nichtGeteilt }

    private var fuellung: CGFloat {
        switch auftrag.zustand {
        case .fehler, .abgelehnt, .unterbrochen, .fertig: 1
        case .wartet: 0
        case .laeuft: CGFloat(max(0.04, anteil))
        }
    }

    static func text(_ a: StoryAuftrag) -> String {
        switch a.zustand {
        case .laeuft: "Wird geteilt"
        case .wartet: "Wartet"
        case .fehler, .abgelehnt, .unterbrochen: "Nicht geteilt"
        case .fertig: "Geteilt"
        }
    }

    var body: some View {
        FotoFlaeche(quelle: .story(von: auftrag.ich, story: auftrag.id), kante: nil)
            .frame(width: 58, height: 58)
            .clipShape(Circle())
            .padding(3)
            .overlay {
                Circle().stroke(Farbe.leise.opacity(0.3), lineWidth: 2.5)
                Circle()
                    .trim(from: 0, to: fuellung)
                    .stroke(fehler ? AnyShapeStyle(Farbe.loeschen) : AnyShapeStyle(Farbe.akzent), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(Bewegung.ruhig, value: anteil)
            }
            .overlay(alignment: .topTrailing) {
                if fehler || auftrag.zustand == .wartet || auftrag.zustand == .fertig {
                    Image(systemName: fehler ? "exclamationmark" : auftrag.zustand == .wartet ? "clock" : "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color(uiColor: .systemBackground))
                        .frame(width: 20, height: 20)
                        .background(fehler ? AnyShapeStyle(Farbe.loeschen) : AnyShapeStyle(Farbe.text), in: Circle())
                        .transition(.opacity)
                }
            }
    }
}
