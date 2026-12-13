import SwiftUI
import Observation
import FirebaseFirestore
import FirebaseAuth
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“.
// Kommentare am Foto wie die Web-App (`cmIgHTML`, 16-tagesplan-planer-fotos.js): `trips/{reise}/comments` (+ `pcomments` für
// Mitreisende) mit `pid = "ph:{foto}"`, Gefällt mir am Foto `pid = "lk:{foto}"`, Herz am Kommentar `pid = "lc:{kommentar}"`.
// Antworten (`replyTo`) als Faden unter dem ersten Kommentar, zugeklappt wie Instagram (Ferdinand 11.12.2026);
// die erste Antwort bleibt stehen, wenn sie von der Person ist, die das Foto gepostet hat (photos/{id}.by).
// NUR LESEN: Schreiben erst nach dem Privatsphäre-Filter auf dem Server (apple/ZUSTAENDIGKEIT.md).

struct FotoKommentar: Identifiable, Hashable, Sendable {
    let id: String
    let pid: String
    let text: String
    let von: String
    let um: Double
    let antwortAuf: String
    /// `comments` oder `pcomments` (für Melden: Pfad des Kommentars)
    var sammlung = "comments"

    init(id: String, felder: [String: Any], sammlung: String = "comments") {
        self.id = id
        self.sammlung = sammlung
        pid = felder["pid"] as? String ?? ""
        text = felder["text"] as? String ?? ""
        von = felder["by"] as? String ?? ""
        um = (felder["at"] as? NSNumber)?.doubleValue ?? 0
        antwortAuf = felder["replyTo"] as? String ?? ""
    }
}

/// Zähler für die Knöpfe am Foto (Herzen = verschiedene Personen, Kommentare)
@Observable
final class FotoZaehler {
    private(set) var herzen = 0
    private(set) var kommentare = 0
    @ObservationIgnored private var quelle: FotoKommentarQuelle?

    func beobachten(reise: String, foto: String) {
        stoppen()
        let q = FotoKommentarQuelle(reise: reise, pids: ["ph:\(foto)", "lk:\(foto)"]) { [weak self] alle in
            guard let self else { return }
            self.herzen = Set(alle.filter { $0.pid == "lk:\(foto)" }.map(\.von)).count
            self.kommentare = alle.filter { $0.pid == "ph:\(foto)" }.count
        }
        quelle = q
    }

    func stoppen() {
        quelle?.stoppen()
        quelle = nil
        herzen = 0
        kommentare = 0
    }
}

/// Hört auf `comments` und `pcomments` einer Reise für bestimmte pids (höchstens 30 je Abfrage).
/// `pcomments` lesen nur Mitreisende – für Beobachter schlägt die Abfrage fehl und bleibt leer (wie die Web-App).
@MainActor
final class FotoKommentarQuelle {
    private var horcher: [ListenerRegistration] = []
    private var teile: [String: [FotoKommentar]] = [:]
    private let melden: ([FotoKommentar]) -> Void

    init(reise: String, pids: [String], melden: @escaping ([FotoKommentar]) -> Void) {
        self.melden = melden
        guard !pids.isEmpty else { melden([]); return }
        let ref = Firestore.firestore().collection("trips").document(reise)
        for sammlung in ["comments", "pcomments"] {
            for (i, stueck) in stride(from: 0, to: pids.count, by: 30).map({ Array(pids[$0..<min($0 + 30, pids.count)]) }).enumerated() {
                let schluessel = "\(sammlung)#\(i)"
                horcher.append(ref.collection(sammlung).whereField("pid", in: stueck)
                    .addSnapshotListener { [weak self] s, _ in
                        MainActor.assumeIsolated {
                            guard let self else { return }
                            self.teile[schluessel] = s?.documents.map { FotoKommentar(id: $0.documentID, felder: $0.data(), sammlung: sammlung) } ?? []
                            self.melden(self.teile.values.flatMap { $0 }.sorted { $0.um < $1.um })
                        }
                    })
            }
        }
    }

    func stoppen() {
        horcher.forEach { $0.remove() }
        horcher = []
    }
}

/// Kommentare eines Fotos als Bereich von unten (Entwurf A „Bereich von unten“, 07.12.2026), nur lesen
@Observable
final class FotoKommentarModell {
    private(set) var kommentare: [FotoKommentar] = []
    private(set) var herzen: [String] = []          // uids
    private(set) var kommentarHerzen: [String: Int] = [:]
    private(set) var geladen = false
    private(set) var ersteller = ""
    @ObservationIgnored private var haupt: FotoKommentarQuelle?
    @ObservationIgnored private var herzQuelle: FotoKommentarQuelle?
    @ObservationIgnored private var herzIds: [String] = []

    func beobachten(reise: String, foto: String) {
        haupt?.stoppen()
        haupt = FotoKommentarQuelle(reise: reise, pids: ["ph:\(foto)", "lk:\(foto)"]) { [weak self] alle in
            guard let self else { return }
            self.kommentare = alle.filter { $0.pid == "ph:\(foto)" }
            var gesehen = Set<String>()
            self.herzen = alle.filter { $0.pid == "lk:\(foto)" }.map(\.von).filter { gesehen.insert($0).inserted }
            self.geladen = true
            self.herzenBeobachten(reise: reise)
        }
        Task {
            let d = try? await Firestore.firestore().collection("trips").document(reise)
                .collection("photos").document(foto).getDocument()
            ersteller = d?.data()?["by"] as? String ?? ""
        }
    }

    private func herzenBeobachten(reise: String) {
        let ids = kommentare.map(\.id)
        guard ids != herzIds else { return }
        herzIds = ids
        herzQuelle?.stoppen()
        herzQuelle = FotoKommentarQuelle(reise: reise, pids: ids.map { "lc:\($0)" }) { [weak self] alle in
            var z: [String: Set<String>] = [:]
            for c in alle { z[String(c.pid.dropFirst(3)), default: []].insert(c.von) }
            self?.kommentarHerzen = z.mapValues(\.count)
        }
    }

    func stoppen() {
        haupt?.stoppen()
        herzQuelle?.stoppen()
    }

    /// Fäden: Wurzel = erster Kommentar, auf den (über Antworten) geantwortet wurde (`cmRoot`)
    struct Faden: Identifiable {
        let wurzel: FotoKommentar
        let antworten: [FotoKommentar]
        var id: String { wurzel.id }
    }

    var faeden: [Faden] {
        let nachId = Dictionary(kommentare.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        func wurzel(_ c: FotoKommentar) -> FotoKommentar {
            var cur = c
            var gesehen = Set<String>()
            while !cur.antwortAuf.isEmpty, gesehen.insert(cur.id).inserted, let hoch = nachId[cur.antwortAuf] { cur = hoch }
            return cur
        }
        var oben: [FotoKommentar] = []
        var kinder: [String: [FotoKommentar]] = [:]
        // Kommentare Blockierter ausblenden (Apple 1.2, wie die Web-App seit v1124)
        for c in kommentare where !Sicherheit.shared.istBlockiert(c.von) {
            let w = wurzel(c)
            if w.id == c.id { oben.append(c) } else { kinder[w.id, default: []].append(c) }
        }
        return oben.map { Faden(wurzel: $0, antworten: (kinder[$0.id] ?? []).sorted { $0.um < $1.um }) }
    }
}

struct FotoKommentareBereich: View {
    let reise: String
    let foto: String
    @State private var modell = FotoKommentarModell()
    @State private var offen: Set<String> = []
    @State private var meldung: Meldung?
    @State private var blockZiel: BlockZiel?
    @Environment(\.dismiss) private var schliessen
    private var ich: String { Auth.auth().currentUser?.uid ?? "" }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 18) {
                    if !modell.herzen.isEmpty {
                        HStack(spacing: 8) {
                            HStack(spacing: -8) {
                                ForEach(modell.herzen.prefix(3), id: \.self) { u in
                                    ProfilBild(uid: u, groesse: 24)
                                        .overlay(Circle().stroke(Color(uiColor: .systemBackground), lineWidth: 1.5))
                                }
                            }
                            Text(gefaelltText).font(.system(size: 13.5)).foregroundStyle(Farbe.text)
                        }
                    }
                    if modell.geladen && modell.kommentare.isEmpty {
                        VStack(spacing: 4) {
                            Text("Noch keine Kommentare").font(.system(size: 15, weight: .semibold))
                            Text("Kommentieren geht bald auch hier. Bis dahin in der Web-App.")
                                .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                    }
                    ForEach(modell.faeden) { faden in
                        faden_(faden.wurzel, faden.antworten)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .profilZiele(uid: Auth.auth().currentUser?.uid ?? "")
            .navigationTitle("Kommentare")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() }
                }
            }
        }
        .meldenAblauf($meldung)
        .blockierenFrage($blockZiel)
        .task {
            Sicherheit.shared.starten(uid: ich)
            modell.beobachten(reise: reise, foto: foto)
        }
        .onDisappear { modell.stoppen() }
    }

    /// Gedrückt halten: Kommentar melden, Person blockieren (Apple 1.2, wie repCmt); nicht bei eigenen
    @ViewBuilder
    private func mehr(_ c: FotoKommentar) -> some View {
        if c.von != ich && !c.von.isEmpty {
            let name = ProfilLader.shared.name(c.von)
            Button("Kommentar melden", systemImage: "flag") {
                meldung = .kommentar(reise: reise, id: c.id, sammlung: c.sammlung, von: c.von, name: name, text: c.text)
            }
            Button("\(name) blockieren", systemImage: "hand.raised", role: .destructive) {
                blockZiel = BlockZiel(uid: c.von, name: name)
            }
        }
    }

    private var gefaelltText: String {
        let n = modell.herzen.count
        return n == 1 ? "Gefällt 1 Person" : "Gefällt \(n) Personen"
    }

    @ViewBuilder
    private func faden_(_ w: FotoKommentar, _ k: [FotoKommentar]) -> some View {
        let auf = offen.contains(w.id)
        let bleibt = !modell.ersteller.isEmpty && k.first?.von == modell.ersteller ? 1 : 0
        let gezeigt = auf ? k : Array(k.prefix(bleibt))
        let rest = k.count - bleibt
        VStack(alignment: .leading, spacing: 12) {
            KommentarZeile(c: w, antwort: false, herzen: modell.kommentarHerzen[w.id] ?? 0)
                .contextMenu { mehr(w) }
            ForEach(gezeigt) { c in
                KommentarZeile(c: c, antwort: true, herzen: modell.kommentarHerzen[c.id] ?? 0)
                    .contextMenu { mehr(c) }
            }
            if rest > 0 {
                Button {
                    withAnimation(.easeOut(duration: 0.25)) {
                        if auf { offen.remove(w.id) } else { offen.insert(w.id) }
                    }
                } label: {
                    Text(auf ? "Antworten ausblenden"
                         : bleibt > 0 ? (rest == 1 ? "1 weitere Antwort ansehen" : "\(rest) weitere Antworten ansehen")
                         : (rest == 1 ? "1 Antwort ansehen" : "\(rest) Antworten ansehen"))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Farbe.leise)
                }
                .buttonStyle(.plain)
                .padding(.leading, 44)
            }
        }
    }
}

private struct KommentarZeile: View {
    let c: FotoKommentar
    let antwort: Bool
    let herzen: Int

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            NavigationLink(value: ProfilZiel(uid: c.von)) {
                ProfilBild(uid: c.von, groesse: antwort ? 24 : 32)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Profil von \(ProfilLader.shared.name(c.von))")
            VStack(alignment: .leading, spacing: 3) {
                Text("\(Text(ProfilLader.shared.name(c.von)).fontWeight(.semibold)) \(c.text)")
                    .font(.system(size: 14))
                    .foregroundStyle(Farbe.text)
                HStack(spacing: 12) {
                    Text(Self.vor(c.um))
                    if herzen > 0 { Text(herzen == 1 ? "1 „Gefällt mir“" : "\(herzen) „Gefällt mir“") }
                }
                .font(.system(size: 12))
                .foregroundStyle(Farbe.leise)
            }
            Spacer(minLength: 0)
            if herzen > 0 {
                Image(systemName: "heart").font(.system(size: 12)).foregroundStyle(Farbe.leise)
            }
        }
        .padding(.leading, antwort ? 42 : 0)
    }

    /// wie `cmAgo`: Jetzt, Min., Std., T., sonst Datum
    static func vor(_ ms: Double) -> String {
        guard ms > 0 else { return "" }
        let m = max(0, Int(((Date().timeIntervalSince1970 * 1000) - ms) / 60000))
        if m < 1 { return "Jetzt" }
        if m < 60 { return "\(m) Min." }
        if m < 1440 { return "\(Int((Double(m) / 60).rounded())) Std." }
        if m < 10080 { return "\(Int((Double(m) / 1440).rounded())) T." }
        return Date(timeIntervalSince1970: ms / 1000).formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "de_DE")))
    }
}
