import SwiftUI
import Observation
import FirebaseFirestore
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“.
// Stories wie die Web-App (09d-stories.js, Entscheidungen 07.12.2026): je Person ein Zuhörer auf `stidx/{uid}` (kleines Verzeichnis
// laufender Stories), neue Einträge einzeln aus `stories/{uid}/items/{sid}` nachladen. Personen = abonnierte Freunde + abonnierte Creator.
// Eigene Stories live aus `stories/{ich}/items`. „Gesehen“ nur auf dem Gerät (die App schreibt noch nichts).

nonisolated struct StoryEintrag: Identifiable, Hashable {
    let id: String
    let von: String
    let um: Double
    let ablauf: Double
    let text: String?
    let ort: String?
    let ortLage: StoryOrtLage?
    /// Ankündigung als Story und Vorschaubild (Teilen-Thread)
    let an: StoryAnkuendigung?
    let vorschau: String
    /// Teilen-Thread (16.12.2026): fw:false = Freunde dürfen nicht teilen; rp = {o, s, n} geteilte Story einer anderen Person
    let teilbar: Bool
    let repostVon: String, repostName: String
    let roh: StoryRoh

    init(id: String, von: String, felder v: [String: Any]) {
        self.id = id
        self.von = (v["by"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? von
        um = (v["at"] as? NSNumber)?.doubleValue ?? 0
        ablauf = StoryEintrag.ms(v["exp"])
        let t = (v["tx"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        text = t.isEmpty ? nil : String(t.prefix(200))
        let o = ((v["pl"] as? [String: Any])?["n"] as? String ?? "").trimmingCharacters(in: .whitespaces)
        ort = o.isEmpty ? nil : o
        ortLage = StoryOrtLage(v["pl"])
        an = StoryAnkuendigung(v["an"])
        vorschau = v["th"] as? String ?? ""
        teilbar = (v["fw"] as? Bool) != false
        let rp = v["rp"] as? [String: Any]
        repostVon = rp?["o"] as? String ?? ""
        repostName = rp?["n"] as? String ?? ""
        roh = StoryRoh(text: text ?? "", pl: v["pl"] as? [String: Any], reise: v["tr"] as? String ?? "", name: v["name"] as? String ?? "")
    }

    /// Timestamp oder Zahl → ms (`stMs`)
    static func ms(_ x: Any?) -> Double {
        if let t = x as? Timestamp { return t.dateValue().timeIntervalSince1970 * 1000 }
        if let n = x as? NSNumber { return n.doubleValue }
        return 0
    }

    var laeuft: Bool { ablauf > Date().timeIntervalSince1970 * 1000 }

    var bild: StoryBild { StoryBild(quelle: .story(von: von, story: id), text: text, ort: ort, ortLage: ortLage, um: um, ablauf: ablauf, an: an, vorschau: vorschau,
                                  teilbar: teilbar, repostVon: repostVon, repostName: repostName, roh: roh) }
}

@MainActor
@Observable
final class StoriesModell {
    /// eigene Fassung für die Beispielreise im Rundgang, damit sich ihre Daten nie mit dem Konto mischen (Beispielschutz)
    static var shared: StoriesModell { Beispielschutz.an ? beispiel : echt }
    private static let echt = StoriesModell()
    private static let beispiel = StoriesModell()

    private(set) var eigene: [StoryEintrag] = []
    private(set) var je: [String: [StoryEintrag]] = [:]
    private(set) var gesehen: Set<String> = []

    @ObservationIgnored private var ich = ""
    @ObservationIgnored private var eigeneHorcher: ListenerRegistration?
    @ObservationIgnored private var horcher: [String: ListenerRegistration] = [:]
    @ObservationIgnored private var signatur: [String: String] = [:]
    private let speicherSchluessel = "stories.gesehen"

    private init() {
        let alt = UserDefaults.standard.dictionary(forKey: speicherSchluessel) as? [String: Double] ?? [:]
        let grenze = Date().timeIntervalSince1970 - 3 * 86400
        gesehen = Set(alt.filter { $0.value > grenze }.keys)
    }

    func starten(ich: String) {
        guard FirebaseStart.an, self.ich != ich else { return }
        stoppen()
        self.ich = ich
        eigeneHorcher = Firestore.firestore().collection("stories").document(ich).collection("items")
            .order(by: "at", descending: true).limit(to: 120)
            .addSnapshotListener { [weak self] q, _ in
                MainActor.assumeIsolated {
                    guard let q else { return }   // Fehler: letzten Stand behalten
                    self?.eigene = q.documents.map { StoryEintrag(id: $0.documentID, von: ich, felder: $0.data()) }
                        .filter(\.laeuft).sorted { $0.um < $1.um }
                }
            }
    }

    /// eigene Stories samt denen, die gerade geteilt werden (jede einmal, der Server-Stand gilt)
    func eigeneMitUnterwegs(_ ich: String) -> [StoryEintrag] {
        let da = Set(eigene.map(\.id))
        return (eigene + StoryHochladen.shared.eintraege(ich).filter { !da.contains($0.id) }).sorted { $0.um < $1.um }
    }

    /// Personen, deren Stories man sieht (`stPeople`)
    func personenSetzen(_ uids: [String]) {
        guard FirebaseStart.an else { return }
        let db = Firestore.firestore()
        for u in uids where horcher[u] == nil && u != ich {
            horcher[u] = db.collection("stidx").document(u).addSnapshotListener { [weak self] d, _ in
                MainActor.assumeIsolated {
                    guard let d else { return }   // Fehler: letzten Stand behalten
                    self?.index(u, d.data()?["l"] as? [[String: Any]] ?? [])
                }
            }
        }
        for (u, h) in horcher where !uids.contains(u) {
            h.remove()
            horcher[u] = nil
            je[u] = nil
            signatur[u] = nil
        }
    }

    private func index(_ u: String, _ l: [[String: Any]]) {
        let jetzt = Date().timeIntervalSince1970 * 1000
        let laufend = l.compactMap { e -> (String, Double)? in
            guard let s = e["s"] as? String, !s.isEmpty else { return nil }
            let x = StoryEintrag.ms(e["exp"])
            return x > jetzt ? (s, x) : nil
        }
        let sig = laufend.map { "\($0.0):\($0.1)" }.joined(separator: ",")
        guard sig != signatur[u] else { return }
        signatur[u] = sig
        let schon = Dictionary((je[u] ?? []).map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        Task {
            var neu: [StoryEintrag] = []
            for (s, x) in laufend {
                if let e = schon[s], e.ablauf == x { neu.append(e); continue }
                let d = try? await Firestore.firestore().collection("stories").document(u).collection("items").document(s).getDocument()
                if let d, d.exists { neu.append(StoryEintrag(id: s, von: u, felder: d.data() ?? [:])) }
            }
            guard signatur[u] == sig else { return }
            je[u] = neu.filter(\.laeuft).sorted { $0.um < $1.um }
        }
    }

    /// Reihe wie `stRowList`: ungesehene zuerst, dann neueste
    struct Reihe: Identifiable {
        let uid: String
        let eintraege: [StoryEintrag]
        let alleGesehen: Bool
        var id: String { uid }
    }

    func reihe(_ uids: [String]) -> [Reihe] {
        uids.compactMap { u in
            let l = (je[u] ?? []).filter(\.laeuft)
            return l.isEmpty ? nil : Reihe(uid: u, eintraege: l, alleGesehen: l.allSatisfy { gesehen.contains($0.id) })
        }
        .sorted { a, b in a.alleGesehen != b.alleGesehen ? !a.alleGesehen : (a.eintraege.last?.um ?? 0) > (b.eintraege.last?.um ?? 0) }
    }

    func alsGesehen(_ id: String) {
        guard gesehen.insert(id).inserted else { return }
        var alt = UserDefaults.standard.dictionary(forKey: speicherSchluessel) as? [String: Double] ?? [:]
        alt[id] = Date().timeIntervalSince1970
        UserDefaults.standard.set(alt, forKey: speicherSchluessel)
    }

    func stoppen() {
        eigeneHorcher?.remove()
        eigeneHorcher = nil
        horcher.values.forEach { $0.remove() }
        horcher = [:]
        signatur = [:]
        je = [:]
        eigene = []
        ich = ""
    }
}

/// Stories-Leiste oben im Entdecken (wie Instagram): eigener Kreis zuerst, dann Personen mit Ring (ungesehen = Akzent, gesehen = grau)
struct StoriesLeiste: View {
    let ich: String
    let personen: [String]
    @State private var offen: StoryOeffnen?
    @State private var neu = false
    /// Tipp auf „Nicht geteilt“: Erneut versuchen · Ansehen · Verwerfen
    @State private var frage: StoryAuftrag?
    private var m: StoriesModell { StoriesModell.shared }

    var body: some View {
        let reihe = m.reihe(personen)
        let eigene = m.eigeneMitUnterwegs(ich)
        let unterwegs = StoryHochladen.shared.liste.anzeige(ich: ich)
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 14) {
                Group {
                    if let u = unterwegs {
                        unterwegsKreis(u, eigene: eigene)
                    } else {
                        kreis(uid: ich, name: "Deine Story", hat: true,
                              gesehen: eigene.isEmpty || eigene.allSatisfy { m.gesehen.contains($0.id) }, ring: !eigene.isEmpty) {
                            guard !eigene.isEmpty else { neu = true; return }
                            oeffnen(eigene)
                        }
                    }
                }
                .overlay(alignment: .topLeading) {
                    // „+“ wie Instagram (19.12.2026, Web .st-plus): dunkler Kreis bündig unten rechts am Bild, Rand in Hintergrundfarbe, keine Kapsel
                    StoryPlus { neu = true }
                        .offset(x: 1 + 3 + 58 - StoryPlus.groesse, y: 3 + 58 - StoryPlus.groesse) // Bild 64 mittig in 66 breiter Spalte
                }
                ForEach(reihe) { x in
                    kreis(uid: x.uid, name: ProfilLader.shared.name(x.uid), hat: true, gesehen: x.alleGesehen) {
                        let st = reihe.map { r in StoryStapel(id: r.uid, person: r.uid, bilder: r.eintraege.map(\.bild)) }
                        offen = StoryOeffnen(stapel: st, start: x.uid)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
        }
        .scrollGrundAus()
        .scrollIndicators(.hidden)
        .onChange(of: personen, initial: true) { m.personenSetzen(personen) }
        .task(id: ich) { m.starten(ich: ich) }
        .navigationDestination(isPresented: $neu) { StoryErstellen(ich: ich, melden: false, fertig: { neu = false }) } // Teilen-Thread: Vollbildseite mit Zurückwischen wie Web
        .fullScreenCover(item: $offen) { o in
            StoryAnsicht(stapel: o.stapel, aktuell: o.start, gesehen: { b in
                if case let .story(_, sid) = b.quelle { m.alsGesehen(sid) }
            })
        }
    }

    private func oeffnen(_ l: [StoryEintrag]) {
        offen = StoryOeffnen(stapel: [StoryStapel(id: ich, person: ich, titel: "Deine Story", bilder: l.map(\.bild))], start: ich)
    }

    /// eigener Kreis, solange eine Story geteilt wird (Ferdinand 25.12.2026)
    private func unterwegsKreis(_ u: StoryAuftrag, eigene: [StoryEintrag]) -> some View {
        let fehler = u.zustand.nichtGeteilt
        let text = StoryUnterwegsKreis.text(u)
        let anteil = StoryHochladen.shared.fortschritt[u.id] ?? 0
        return Button {
            if fehler || u.zustand == .wartet { frage = u } else { oeffnen(eigene) }
        } label: {
            VStack(spacing: 5) {
                StoryUnterwegsKreis(auftrag: u, anteil: anteil)
                Text(text).font(.system(size: 11.5)).foregroundStyle(fehler ? Farbe.loeschen : Farbe.text)
                    .lineLimit(1).minimumScaleFactor(0.8).frame(width: 66)   // „Nicht geteilt“ passt sonst nicht ganz
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Deine Story: \(text)")
        .accessibilityValue(u.zustand == .laeuft ? "\(Int(anteil * 100)) Prozent" : "")
        .accessibilityIdentifier("story-unterwegs")
        .confirmationDialog(fehler ? "Story nicht geteilt" : "Story wartet auf Internet", isPresented: Binding(get: { frage != nil }, set: { if !$0 { frage = nil } }),
                            titleVisibility: .visible, presenting: frage) { f in
            Button("Erneut versuchen") { StoryHochladen.shared.losschicken(f.id, vonHand: true) }
            Button("Story ansehen") { oeffnen(eigene.filter { $0.id == f.id }) }
            Button("Story verwerfen", role: .destructive) { StoryHochladen.shared.verwerfen(f.id) }
            Button("Abbrechen", role: .cancel) {}
        } message: { _ in Text("Sie ist auf deinem iPhone gespeichert.") }
    }

    private func kreis(uid: String, name: String, hat: Bool, gesehen: Bool, ring: Bool = true, tippen: @escaping () -> Void) -> some View {
        Button(action: tippen) {
            VStack(spacing: 5) {
                ProfilBild(uid: uid, groesse: 58)
                    .padding(3)
                    .overlay(Circle().stroke(hat && ring ? (gesehen ? AnyShapeStyle(Farbe.leise.opacity(0.4)) : AnyShapeStyle(Farbe.akzent)) : AnyShapeStyle(Color.clear),
                                             lineWidth: 2.5))
                Text(name).font(.system(size: 11.5)).foregroundStyle(Farbe.text).lineLimit(1).frame(width: 66)
            }
        }
        .buttonStyle(.plain)
        .disabled(!hat)
        .accessibilityLabel(hat && ring ? "Story von \(name)\(gesehen ? "" : ", neu")" : name)
    }
}

/// Plus-Abzeichen an „Deine Story“ (wie Instagram): Tippfläche größer als der sichtbare Kreis
struct StoryPlus: View {
    static let groesse: CGFloat = 22
    let tippen: () -> Void

    var body: some View {
        Button(action: tippen) {
            Image(systemName: "plus")
                .font(.system(size: 11.5, weight: .bold))
                .foregroundStyle(Color(uiColor: .systemBackground))
                .frame(width: Self.groesse, height: Self.groesse)
                .background(Farbe.text, in: Circle())
                .padding(3) // Rand außen in Hintergrundfarbe (Web: box-shadow 0 0 0 3px var(--sheet))
                .background(Color(uiColor: .systemBackground), in: Circle())
                .padding(-3)
                .padding(9)
                .contentShape(Circle())
                .padding(-9)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Neue Story")
    }
}

struct StoryOeffnen: Identifiable {
    let stapel: [StoryStapel]
    let start: String
    var id: String { start }
}
