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

nonisolated struct FotoKommentar: Identifiable, Hashable, Sendable {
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
    /// eigenes „Gefällt mir“ (sofort umgeschaltet, Server bestätigt über den Horcher)
    private(set) var meins = false
    private(set) var rechte = FotoRechte()
    var fehler: String?
    @ObservationIgnored private var quelle: FotoKommentarQuelle?
    @ObservationIgnored private var ort: (reise: String, foto: String)?

    func beobachten(reise: String, foto: String) {
        stoppen()
        guard FirebaseStart.an else { return }   // Vorschau ohne Firebase
        ort = (reise, foto)
        let ich = Auth.auth().currentUser?.uid ?? ""
        let q = FotoKommentarQuelle(reise: reise, pids: ["ph:\(foto)", "lk:\(foto)"]) { [weak self] alle in
            guard let self else { return }
            let von = Set(alle.filter { $0.pid == "lk:\(foto)" }.map(\.von).filter { !Sicherheit.shared.istBlockiert($0) })
            self.herzen = von.count
            self.meins = von.contains(ich)
            self.kommentare = alle.filter { $0.pid == "ph:\(foto)" && !Sicherheit.shared.istBlockiert($0.von) }.count
        }
        quelle = q
        Task { rechte = await FotoRechte.laden(reise: reise, foto: foto) }
    }

    var darfSchreiben: Bool { FirebaseStart.an && rechte.darfSchreiben(Auth.auth().currentUser?.uid ?? "") }

    /// Herz am Foto umschalten (wie phLike): sofort anzeigen, bei Fehler zurück
    func herzUmschalten() {
        guard let ort, darfSchreiben else { return }
        let an = !meins
        meins = an
        herzen = max(0, herzen + (an ? 1 : -1))
        Task {
            do { try await FotoSozial.fotoHerz(reise: ort.reise, foto: ort.foto, rechte: rechte, an: an) } catch {
                meins = !an
                herzen = max(0, herzen + (an ? -1 : 1))
                fehler = "Gefällt mir nicht gespeichert."
            }
        }
    }

    func stoppen() {
        quelle?.stoppen()
        quelle = nil
        herzen = 0
        kommentare = 0
        meins = false
        rechte = FotoRechte()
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
                            if s == nil, self.teile[schluessel] != nil { return }   // Fehler: letzten Stand behalten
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

/// Kommentare eines Fotos als Bereich von unten (Entwurf A „Bereich von unten“, 07.12.2026); Schreiben über FotoSozial
@Observable
final class FotoKommentarModell {
    private(set) var kommentare: [FotoKommentar] = []
    private(set) var herzen: [String] = []          // uids
    private(set) var kommentarHerzen: [String: Int] = [:]
    /// Kommentare, denen ich ein Herz gegeben habe
    private(set) var meineHerzen: Set<String> = []
    private(set) var geladen = false
    private(set) var rechte = FotoRechte()
    var ersteller: String { rechte.ersteller }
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
        Task { rechte = await FotoRechte.laden(reise: reise, foto: foto) }
    }

    private func herzenBeobachten(reise: String) {
        let ids = kommentare.map(\.id)
        guard ids != herzIds else { return }
        herzIds = ids
        herzQuelle?.stoppen()
        let ich = Auth.auth().currentUser?.uid ?? ""
        herzQuelle = FotoKommentarQuelle(reise: reise, pids: ids.map { "lc:\($0)" }) { [weak self] alle in
            var z: [String: Set<String>] = [:]
            for c in alle { z[String(c.pid.dropFirst(3)), default: []].insert(c.von) }
            self?.kommentarHerzen = z.mapValues(\.count)
            self?.meineHerzen = Set(z.filter { $0.value.contains(ich) }.keys)
        }
    }

    func stoppen() {
        haupt?.stoppen()
        herzQuelle?.stoppen()
    }

    /// Herz am Kommentar umschalten (wie cmLike), sofort anzeigen
    func kommentarHerz(_ k: FotoKommentar, reise: String) async throws {
        let an = !meineHerzen.contains(k.id)
        if an { meineHerzen.insert(k.id) } else { meineHerzen.remove(k.id) }
        kommentarHerzen[k.id] = max(0, (kommentarHerzen[k.id] ?? 0) + (an ? 1 : -1))
        do { try await FotoSozial.kommentarHerz(reise: reise, kommentar: k, rechte: rechte, an: an) } catch {
            if an { meineHerzen.remove(k.id) } else { meineHerzen.insert(k.id) }
            kommentarHerzen[k.id] = max(0, (kommentarHerzen[k.id] ?? 0) + (an ? -1 : 1))
            throw error
        }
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
    @State private var entwurf = ""
    @State private var antwortAuf: FotoKommentar?
    @State private var sendet = false
    @State private var fehler: String?
    @FocusState private var feld: Bool
    @Environment(\.dismiss) private var schliessen
    private var ich: String { AngemeldetesKonto.uid ?? "" }
    private var darf: Bool { modell.rechte.darfSchreiben(ich) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if !modell.herzen.isEmpty {
                        HStack(spacing: 8) {
                            HStack(spacing: -8) {
                                ForEach(modell.herzen.prefix(3), id: \.self) { u in
                                    ProfilBild(uid: u, groesse: 24)
                                        .overlay(Circle().stroke(Color(.secondarySystemGroupedBackground), lineWidth: 1.5))
                                }
                            }
                            Text(gefaelltText).font(.system(size: 13.5)).foregroundStyle(Farbe.text)
                        }
                        .blattBlock(innen: 12)
                    }
                    if modell.geladen && modell.kommentare.isEmpty {
                        VStack(spacing: 4) {
                            Text("Noch keine Kommentare").font(.system(size: 15, weight: .semibold))
                            Text(darf ? "Schreib den ersten Kommentar." : "Kommentieren können hier nur Mitreisende.")
                                .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                    }
                    // ÖPNV-Stil (Ferdinand 20./21.12.2026): Kommentare als weißer Block auf dem grauen Grund
                    if !modell.faeden.isEmpty {
                        LazyVStack(alignment: .leading, spacing: 18) {
                            ForEach(modell.faeden) { faden in
                                faden_(faden.wurzel, faden.antworten)
                            }
                        }
                        .blattBlock()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
            .weicheKante()
            .profilZiele(uid: AngemeldetesKonto.uid ?? "")
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .top, spacing: 0) { BereichKopf(titel: "Kommentare") }
            .safeAreaInset(edge: .bottom, spacing: 0) { if darf { eingabe } }
            .toolbar(.hidden, for: .navigationBar)
            .background(Farbe.grund)
        }
        // nur EINE Höhe, Kommentare scrollen darin; das Foto darüber verkleinert sich (FotoGalerie.kommentarMass)
        .bereich(nurMittel: true)
        .meldenAblauf($meldung)
        .blockierenFrage($blockZiel)
        .task {
            Sicherheit.shared.starten(uid: ich)
            modell.beobachten(reise: reise, foto: foto)
        }
        .onDisappear { modell.stoppen() }
    }

    private func zeile(_ c: FotoKommentar, antwort: Bool) -> some View {
        var herz: (() -> Void)?
        var antworten: (() -> Void)?
        if darf {
            herz = {
                Task {
                    do { try await modell.kommentarHerz(c, reise: reise) } catch { fehler = "Gefällt mir nicht gespeichert." }
                }
            }
            antworten = {
                antwortAuf = c
                feld = true
            }
        }
        return KommentarZeile(c: c, antwort: antwort, herzen: modell.kommentarHerzen[c.id] ?? 0,
                              meins: modell.meineHerzen.contains(c.id), herz: herz, antworten: antworten)
            .contextMenu { mehr(c) }
    }

    /// Eingabe unten wie Instagram: eigenes Profilbild, Feld, Senden-Pfeil; darüber „Antwort an …“ mit ×
    private var eingabe: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let a = antwortAuf {
                HStack {
                    Text(a.von == ich ? "Antwort auf deinen Kommentar" : "Antwort an \(ProfilLader.shared.name(a.von))")
                    Spacer()
                    Button { antwortAuf = nil } label: { Image(systemName: "xmark").frame(width: 28, height: 28) }
                        .buttonStyle(FlaechenStil())
                        .accessibilityLabel("Antwort abbrechen")
                }
                .font(.system(size: 12.5))
                .foregroundStyle(Farbe.leise)
            }
            if let fehler {
                Text(fehler).font(.system(size: 12.5)).foregroundStyle(.red.opacity(0.8))
            }
            // Schnell-Emojis wie im Web (PVEMO): fügen ins Feld ein, senden nicht
            HStack(spacing: 0) {
                ForEach(["❤️", "😍", "😋", "🔥", "👏", "😮"], id: \.self) { e in
                    Button { entwurf += e } label: {
                        Text(e).font(.system(size: 24)).frame(maxWidth: .infinity, minHeight: 36)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Emoji \(e) einfügen")
                }
            }
            HStack(alignment: .bottom, spacing: 10) {
                ProfilBild(uid: ich, groesse: 32)
                TextField("Kommentieren …", text: $entwurf, axis: .vertical)
                    .lineLimit(1...5)
                    .focused($feld)
                    .font(.system(size: 15))
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    // ÖPNV-Stil: weißes Feld auf grauem Grund, kein Glas (wie Web `--chip` im Bereich)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
                let leer = sendet || entwurf.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                Button { Task { await senden() } } label: {
                    Image(systemName: "arrow.up").font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(leer ? Farbe.leise : Farbe.aufAkzent)
                        .frame(width: 36, height: 36)
                        .akzentWahl(!leer, sonst: Color(.tertiarySystemFill), in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(leer)
                .accessibilityLabel("Senden")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Farbe.grund)
        .onChange(of: entwurf) { if fehler != nil { fehler = nil } }
    }

    private func senden() async {
        guard !sendet else { return }
        sendet = true
        defer { sendet = false }
        do {
            try await FotoSozial.kommentieren(reise: reise, foto: foto, text: entwurf, antwortAuf: antwortAuf, rechte: modell.rechte)
            entwurf = ""
            if let a = antwortAuf { offen.insert(wurzelId(a)) }   // eigene Antwort klappt den Faden auf
            antwortAuf = nil
        } catch {
            fehler = (error as? LocalizedError)?.errorDescription ?? "Kommentar nicht gespeichert."
        }
    }

    private func wurzelId(_ c: FotoKommentar) -> String {
        modell.faeden.first { $0.wurzel.id == c.id || $0.antworten.contains { $0.id == c.id } }?.wurzel.id ?? c.id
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
            zeile(w, antwort: false)
            ForEach(gezeigt) { c in
                zeile(c, antwort: true)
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
    var meins = false
    /// nil = nur lesen (Beobachter bei privaten Fotos, Reise ohne Mitglied)
    var herz: (() -> Void)?
    var antworten: (() -> Void)?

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
                    if let antworten {
                        Button("Antworten", action: antworten).fontWeight(.semibold).buttonStyle(.plain)
                    }
                }
                .font(.system(size: 12))
                .foregroundStyle(Farbe.leise)
            }
            Spacer(minLength: 0)
            if let herz {
                Button(action: herz) {
                    Image(systemName: meins ? "heart.fill" : "heart")
                        .font(.system(size: 13))
                        .foregroundStyle(meins ? Color.red.opacity(0.85) : Farbe.leise)
                        .contentTransition(.symbolEffect(.replace))
                        .frame(width: 30, height: 30)
                }
                .buttonStyle(FlaechenStil())
                .sensoryFeedback(.impact(weight: .light), trigger: meins)
                .accessibilityLabel(meins ? "Gefällt mir nicht mehr" : "Gefällt mir")
            } else if herzen > 0 {
                Image(systemName: "heart").font(.system(size: 12)).foregroundStyle(Farbe.leise)
            }
        }
        .padding(.leading, antwort ? 42 : 0)
    }

    /// wie `cmAgo`: Jetzt, Min., Std., T., sonst Datum
    static func vor(_ ms: Double) -> String {
        guard ms > 0 else { return "" }
        let m = max(0, Int(sicher: ((Date().timeIntervalSince1970 * 1000) - ms) / 60000))
        if m < 1 { return "Jetzt" }
        if m < 60 { return "\(m) Min." }
        if m < 1440 { return "\(Int((Double(m) / 60).rounded())) Std." }
        if m < 10080 { return "\(Int((Double(m) / 1440).rounded())) T." }
        return Date(timeIntervalSince1970: ms / 1000).formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "de_DE")))
    }
}

extension FotoKommentareBereich {
    /// Zeit wie `cmAgo` („Jetzt“, „5 Min.“, „3 Std.“, „2 T.“, sonst Datum) – auch für andere Bereiche (z. B. Aktivitäten)
    static func vor(_ ms: Double) -> String { KommentarZeile.vor(ms) }
}
