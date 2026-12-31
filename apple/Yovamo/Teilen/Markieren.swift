import SwiftUI
import Observation
import FirebaseFirestore
import YovamoKern

// Zuständig: Thread „Stories und Ankündigen in der iPhone-App bauen“.
// Personen auf Reisefotos markieren wie die Web-App (09k-markieren.js, Entwurf B, Ferdinand 10.12.2026):
// markierbar Freunde und Mitreisende (≤ 20) · sofort sichtbar, Markierte entfernen sich selbst · Markierte sehen genau dieses Foto ·
// Zeile „mit Hannah, Max und dir“ · Profil-Reiter „Mit mir“, je Foto zeigen/verbergen (Start verborgen).
// Daten (Regeln (19)): trips/{reise}/photos/{foto}.tg = uid[], Verzeichnis tagIn/{uid}/items/{reise}_{foto} bzw. s_{owner}_{sid}
// = {k 'p'|'s', t, p, by, byn, pl, at, sh}.

/// Eintrag in `tagIn/{uid}/items`
nonisolated struct MarkierEintrag: Identifiable, Hashable, Sendable {
    let id: String
    let istStory: Bool
    let reise: String      // t: Reise bzw. Besitzer der Story
    let foto: String       // p: Foto bzw. Story
    let von: String
    let vonName: String
    let ort: String
    let um: Double
    var zeigen: Bool

    init(id: String, felder v: [String: Any]) {
        self.id = id
        istStory = v["k"] as? String == "s"
        reise = v["t"] as? String ?? ""
        foto = v["p"] as? String ?? ""
        von = v["by"] as? String ?? ""
        vonName = v["byn"] as? String ?? ""
        ort = v["pl"] as? String ?? ""
        um = (v["at"] as? NSNumber)?.doubleValue ?? 0
        zeigen = v["sh"] as? Bool == true
    }

    var quelle: FotoQuelle { istStory ? .story(von: reise, story: foto) : .reise(reise: reise, foto: foto) }
}

/// Mein Verzeichnis `tagIn/{ich}` (Profil „Mit mir“) und Schreibwege
@MainActor
@Observable
final class MarkierenModell {
    /// eigene Fassung für die Beispielreise im Rundgang, damit sich ihre Daten nie mit dem Konto mischen (Beispielschutz)
    static var shared: MarkierenModell { Beispielschutz.an ? beispiel : echt }
    private static let echt = MarkierenModell()
    private static let beispiel = MarkierenModell()
    private(set) var meine: [MarkierEintrag] = []
    private(set) var geladen = false
    /// markierte Personen je Reisefoto (einmal je Sitzung gelesen)
    private(set) var aufFoto: [String: [String]] = [:]
    private(set) var privat: Set<String> = []
    /// Meldung „Du bist nicht mehr markiert“ mit Rückgängig (Web tgMeOff/tgUndo)
    var meldung: UntenMeldung?
    @ObservationIgnored private var horcher: ListenerRegistration?
    @ObservationIgnored private var ich = ""
    @ObservationIgnored private var ausstehend: (schreiben: Task<Void, Never>, sofort: @MainActor () async -> Void)?

    private init() {}

    private static func verzeichnis(_ u: String) -> CollectionReference {
        Firestore.firestore().collection("tagIn").document(u).collection("items")
    }

    func starten(ich: String) {
        guard FirebaseStart.an, !ich.isEmpty, self.ich != ich else { return }
        horcher?.remove()
        self.ich = ich
        horcher = Self.verzeichnis(ich).order(by: "at", descending: true).limit(to: 300).addSnapshotListener { [weak self] q, _ in
            MainActor.assumeIsolated {
                guard let self, let q else { return }
                self.meine = q.documents.map { MarkierEintrag(id: $0.documentID, felder: $0.data()) }
                self.geladen = true
            }
        }
    }

    func stoppen() {
        horcher?.remove()
        horcher = nil
        ich = ""
        meine = []
        aufFoto = [:]
        privat = []
        meldung = nil
        geladen = false
    }

    private static func k(_ r: String, _ f: String) -> String { "\(r)|\(f)" }
    func markiert(reise: String, foto: String) -> [String] { aufFoto[Self.k(reise, foto)] ?? [] }
    func istPrivat(reise: String, foto: String) -> Bool { privat.contains(Self.k(reise, foto)) }

    /// Foto-Dokument lesen (`tgLoad`)
    func laden(reise: String, foto: String, neu: Bool = false) async {
        let key = Self.k(reise, foto)
        guard neu || aufFoto[key] == nil else { return }
        aufFoto[key] = aufFoto[key] ?? []
        guard FirebaseStart.an, Kennung.gueltig(reise), Kennung.gueltig(foto),
              let d = try? await Firestore.firestore().collection("trips").document(reise).collection("photos").document(foto).getDocument() else { return }
        let v = d.data() ?? [:]
        aufFoto[key] = v["tg"] as? [String] ?? []
        if v["priv"] as? Bool == true { privat.insert(key) } else { privat.remove(key) }
    }

    /// Markierungen speichern (`tgWrite`): tg am Foto, Verzeichnis je neu Markiertem anlegen, je Entferntem löschen
    func speichern(reise: String, foto: String, ort: String, neu: [String], alt: [String]) async -> String? {
        if Beispielschutz.an { return Beispielschutz.text }
        let me = ich
        let sel = Array(neu.prefix(20))
        let dazu = sel.filter { !alt.contains($0) }, weg = alt.filter { !sel.contains($0) }
        guard !dazu.isEmpty || !weg.isEmpty else { return nil }
        let db = Firestore.firestore()
        let b = db.batch()
        b.setData(["tg": sel], forDocument: db.collection("trips").document(reise).collection("photos").document(foto), merge: true)
        let at = Int64(Date().timeIntervalSince1970 * 1000)
        let name = String((ProfilLader.shared.profil(me)?.name ?? "").prefix(60))
        for u in dazu {
            b.setData(["k": "p", "t": reise, "p": foto, "by": me, "byn": name, "pl": String(ort.prefix(120)), "at": at, "sh": false],
                      forDocument: Self.verzeichnis(u).document("\(reise)_\(foto)"))
        }
        for u in weg { b.deleteDocument(Self.verzeichnis(u).document("\(reise)_\(foto)")) }
        do {
            try await b.commit()
            aufFoto[Self.k(reise, foto)] = sel
            return nil
        } catch {
            return (error as NSError).code == FirestoreErrorCode.permissionDenied.rawValue
                ? "Nicht gespeichert: keine Berechtigung." : "Nicht gespeichert."
        }
    }

    /// Mich entfernen wie im Web (ohne Rückfrage): sofort ausgeblendet, 5 s „Rückgängig“, erst danach wird geschrieben.
    /// Ein zweites Entfernen schreibt das vorige sofort.
    func michEntfernenSpaeter(istStory: Bool, reise: String, foto: String) {
        Task { await ausstehendSchreiben() }
        let id = istStory ? "s_\(reise)_\(foto)" : "\(reise)_\(foto)"
        let k = Self.k(reise, foto)
        let altMeine = meine, altAuf = aufFoto[k]
        meine.removeAll { $0.id == id }
        if !istStory, let l = altAuf { aufFoto[k] = l.filter { $0 != ich } }
        let sofort: @MainActor () async -> Void = { [weak self] in await self?.michEntfernen(istStory: istStory, reise: reise, foto: foto) }
        let t = Task { [weak self] in
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            self?.ausstehend = nil
            await sofort()
        }
        ausstehend = (t, sofort)
        meldung = UntenMeldung("Du bist nicht mehr markiert", symbol: "person.crop.square") { [weak self] in
            guard let self else { return }
            self.ausstehend?.schreiben.cancel()
            self.ausstehend = nil
            self.meine = altMeine
            if let altAuf { self.aufFoto[k] = altAuf }
        }
    }

    /// noch nicht geschriebenes Entfernen jetzt schreiben (z. B. App geht in den Hintergrund)
    func ausstehendSchreiben() async {
        guard let a = ausstehend else { return }
        ausstehend = nil
        a.schreiben.cancel()
        await a.sofort()
    }

    /// Mich entfernen (Foto oder Story): nur mich aus tg, Verzeichnis-Eintrag weg
    func michEntfernen(istStory: Bool, reise: String, foto: String) async {
        guard !Beispielschutz.an, Kennung.gueltig(reise), Kennung.gueltig(foto) else { return }
        let me = ich
        let db = Firestore.firestore()
        let ref = istStory ? db.collection("stories").document(reise).collection("items").document(foto)
                           : db.collection("trips").document(reise).collection("photos").document(foto)
        try? await ref.updateData(["tg": FieldValue.arrayRemove([me])])
        let id = istStory ? "s_\(reise)_\(foto)" : "\(reise)_\(foto)"
        try? await Self.verzeichnis(me).document(id).delete()
        meine.removeAll { $0.id == id }
        if !istStory { aufFoto[Self.k(reise, foto)] = (aufFoto[Self.k(reise, foto)] ?? []).filter { $0 != me } }
    }

    /// „In meinem Profil zeigen“ (`tgShSet`)
    func zeigen(_ id: String, _ an: Bool) {
        guard !Beispielschutz.an else { return }
        if let i = meine.firstIndex(where: { $0.id == id }) { meine[i].zeigen = an }
        Self.verzeichnis(ich).document(id).updateData(["sh": an])
    }

    /// fremdes Profil: nur, was die Person zeigt (`tgFLoad`)
    nonisolated static func gezeigt(_ u: String) async -> [MarkierEintrag] {
        guard let q = try? await verzeichnis(u).whereField("sh", isEqualTo: true).limit(to: 60).getDocuments() else { return [] }
        return q.documents.map { MarkierEintrag(id: $0.documentID, felder: $0.data()) }.sorted { $0.um > $1.um }
    }
}

/// „mit Hannah, Max und dir“ (`tgWhoTxt`)
enum MarkierText {
    @MainActor static func wer(_ l: [String], ich: String) -> String {
        let andere = l.filter { $0 != ich }
        var n = andere.prefix(2).map { ProfilLader.shared.name($0).isEmpty ? "Jemand" : ProfilLader.shared.name($0) }
        let rest = andere.count - n.count
        if rest > 0 { n.append(rest == 1 ? "1 weiteren Person" : "\(rest) weiteren") }
        if l.contains(ich) { n.append("dir") }
        guard n.count > 1 else { return n.first ?? "" }
        return n.dropLast().joined(separator: ", ") + " und " + n.last!
    }
}

// MARK: - Zeile im Foto-Vollbild

/// Im Foto-Vollbild unter dem Text: „mit …“ bzw. „Personen markieren“ (nur Mitreisende ohne Beobachter-Rolle)
struct FotoMarkiertZeile: View {
    let reise: String
    let foto: String
    var ort = ""
    @State private var bereich = false
    @State private var mitglieder: [String] = []
    @State private var beobachter: [String] = []
    private var m: MarkierenModell { .shared }
    private var ich: String { AngemeldetesKonto.uid ?? "" }

    var body: some View {
        let l = m.markiert(reise: reise, foto: foto)
        let darf = mitglieder.contains(ich) && !beobachter.contains(ich)
        Group {
            if !l.isEmpty {
                Button { bereich = true } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "person.crop.square")
                        Text("mit " + MarkierText.wer(l, ich: ich)).lineLimit(1)
                    }
                    .font(.system(size: 13.5, weight: .medium))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Markierte Personen")
            } else if darf {
                Button { bereich = true } label: {
                    Label("Personen markieren", systemImage: "person.crop.square").font(.system(size: 13, weight: .medium))
                }
                .buttonStyle(.plain)
                .opacity(0.85)
            }
        }
        .task(id: "\(reise)|\(foto)") {
            m.starten(ich: ich)
            await m.laden(reise: reise, foto: foto)
            if FirebaseStart.an, mitglieder.isEmpty, let d = try? await Firestore.firestore().collection("trips").document(reise).getDocument(), let v = d.data() {
                mitglieder = v["members"] as? [String] ?? []
                beobachter = v["viewers"] as? [String] ?? []
            }
        }
        .sheet(isPresented: $bereich) {
            AufDiesemFoto(reise: reise, foto: foto, ort: ort, mitglieder: mitglieder, beobachter: beobachter)
        }
    }
}

/// Bereich „Auf diesem Foto“ (`tgShowRender`) mit „Personen markieren“ (`tgPick`) und „Mich entfernen“
struct AufDiesemFoto: View {
    let reise: String
    let foto: String
    let ort: String
    let mitglieder: [String]
    let beobachter: [String]
    @Environment(\.dismiss) private var schliessen
    @State private var waehlen = false
    @State private var auswahl: Set<String> = []
    @State private var fehler: String?
    @State private var privatFrage = false
    private var m: MarkierenModell { .shared }
    private var ich: String { AngemeldetesKonto.uid ?? "" }
    private var darf: Bool { mitglieder.contains(ich) && !beobachter.contains(ich) }

    var body: some View {
        let l = m.markiert(reise: reise, foto: foto)
        let mein = m.meine.first { $0.id == "\(reise)_\(foto)" }
        NavigationStack {
            List {
                let andere = l.filter { $0 != ich }
                if !andere.isEmpty {
                    Section {
                        ForEach(andere, id: \.self) { u in
                            NavigationLink(value: ProfilZiel(uid: u)) {
                                HStack(spacing: 12) {
                                    ProfilBild(uid: u, groesse: 36)
                                    VStack(alignment: .leading, spacing: 1) {
                                        ProfilName(uid: u).foregroundStyle(Farbe.text)
                                        Text(FreundeModell.shared.kreis.freunde.contains(u) ? "Freund" : mitglieder.contains(u) ? "Mitreisende/r" : "markiert")
                                            .font(.caption).foregroundStyle(Farbe.leise)
                                    }
                                }
                            }
                        }
                    }
                }
                if l.isEmpty { Text("Noch niemand markiert.").foregroundStyle(Farbe.leise) }
                if l.contains(ich) {
                    Section("Du") {
                        if let mein {
                            Toggle(isOn: Binding(get: { m.meine.first { $0.id == mein.id }?.zeigen ?? false }, set: { m.zeigen(mein.id, $0) })) {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("In meinem Profil zeigen")
                                    Text("Freunde sehen es unter „Mit mir“").font(.caption).foregroundStyle(Farbe.leise)
                                }
                            }
                        }
                        Button("Mich entfernen", role: .destructive) {
                            m.michEntfernenSpaeter(istStory: false, reise: reise, foto: foto)
                        }
                    }
                }
                if darf {
                    Section {
                        Button {
                            auswahl = Set(l)
                            waehlen = true
                        } label: {
                            Label(l.isEmpty ? "Personen markieren" : "Markierungen ändern", systemImage: "person.crop.square")
                        }
                    }
                }
                if let fehler { Text(fehler).foregroundStyle(Farbe.loeschen) }
            }
            .navigationTitle("Auf diesem Foto")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) } }
            .profilZiele(uid: ich)
        }
        .untenMeldung(Binding(get: { m.meldung }, set: { m.meldung = $0 }))
        .presentationDetents([.medium, .large])
        .blattGrund()
        .sheet(isPresented: $waehlen, onDismiss: { pruefen() }) {
            MarkierenWahl(ich: ich, mitreisende: mitglieder.filter { !beobachter.contains($0) }, gewaehlt: $auswahl)
        }
        .alert("Privates Foto", isPresented: $privatFrage) {
            Button("Abbrechen", role: .cancel) {}
            Button("Markieren") { Task { await speichern() } }
        } message: {
            Text("Markierte außerhalb der Reise sehen genau dieses Foto, sonst nichts aus der Reise.")
        }
    }

    /// nach der Auswahl: privates Foto und Markierte außerhalb der Reise → erst fragen (Ferdinand 10.12.)
    private func pruefen() {
        let alt = m.markiert(reise: reise, foto: foto)
        guard Set(alt) != auswahl else { return }
        let draussen = auswahl.filter { !alt.contains($0) && !mitglieder.contains($0) }
        if !draussen.isEmpty && m.istPrivat(reise: reise, foto: foto) { privatFrage = true } else { Task { await speichern() } }
    }

    private func speichern() async {
        let alt = m.markiert(reise: reise, foto: foto)
        fehler = await m.speichern(reise: reise, foto: foto, ort: ort, neu: Array(auswahl).sorted(), alt: alt)
    }
}

/// Auswahl wie „Neue Gruppe“: Du + Mitreisende oben, Freunde darunter, Suche, höchstens 20
struct MarkierenWahl: View {
    let ich: String
    let mitreisende: [String]
    @Binding var gewaehlt: Set<String>
    /// Überschrift über „Du + Mitreisende“ (Web: „Mitreisende“ bei Fotos, „Du“ bei einer neuen Story)
    var obenTitel = "Mitreisende"
    @Environment(\.dismiss) private var schliessen
    @State private var suche = ""
    @State private var hinweis: String?

    private func passt(_ u: String) -> Bool {
        let q = suche.trimmingCharacters(in: .whitespaces).lowercased().replacingOccurrences(of: "@", with: "")
        return q.isEmpty || ProfilLader.shared.name(u).lowercased().contains(q)
    }
    private var oben: [String] { ([ich] + mitreisende.filter { $0 != ich }).filter(passt) }
    private var freunde: [String] {
        FreundeModell.shared.kreis.freunde.filter { !mitreisende.contains($0) && $0 != ich && !Sicherheit.shared.istBlockiert($0) }.filter(passt)
            .sorted { ProfilLader.shared.name($0).localizedCaseInsensitiveCompare(ProfilLader.shared.name($1)) == .orderedAscending }
    }

    var body: some View {
        NavigationStack {
            List {
                Section(obenTitel) { ForEach(oben, id: \.self) { u in zeile(u, unter: u == ich ? "Du" : "Mitreisende/r") } }
                Section("Freunde") {
                    if FreundeModell.shared.kreis.freunde.isEmpty { Text("Freunde kannst du markieren, sobald ihr befreundet seid.").foregroundStyle(Farbe.leise) }
                    ForEach(freunde, id: \.self) { u in zeile(u, unter: "") }
                }
                if let hinweis { Text(hinweis).foregroundStyle(Farbe.leise) }
            }
            .searchable(text: $suche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Suchen")
            .navigationTitle("Personen markieren")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) } }
            .safeAreaInset(edge: .bottom) {
                HauptAktion(titel: gewaehlt.isEmpty ? "Fertig" : "Fertig · \(gewaehlt.count) markiert") { schliessen() }
            }
        }
        .bereich(nurHoch: true)
    }

    private func zeile(_ u: String, unter: String) -> some View {
        let an = gewaehlt.contains(u)
        return Button {
            if an { gewaehlt.remove(u) } else if gewaehlt.count < 20 { gewaehlt.insert(u) } else { hinweis = "Höchstens 20 Personen je Foto" }
        } label: {
            HStack(spacing: 12) {
                ProfilBild(uid: u, groesse: 36)
                VStack(alignment: .leading, spacing: 1) {
                    Text(u == ich ? (ProfilLader.shared.profil(ich)?.name ?? "Du") : ProfilLader.shared.name(u)).foregroundStyle(Farbe.text)
                    if !unter.isEmpty { Text(unter).font(.caption).foregroundStyle(Farbe.leise) }
                }
                Spacer()
                Image(systemName: an ? "checkmark.circle.fill" : "circle").foregroundStyle(an ? Farbe.akzent : Farbe.leise)
            }
        }
        .accessibilityAddTraits(an ? .isSelected : [])
    }
}

// MARK: - Profil › Mit mir

/// Raster „Mit mir“: im eigenen Profil alle (verborgene blass, Antippen = Bereich), im fremden nur gezeigte
struct MitMirRaster: View {
    let uid: String
    let ich: String
    @State private var fremde: [MarkierEintrag]?
    @State private var offen: MarkierEintrag?
    @State private var ansehen: StoryOeffnen?
    private var m: MarkierenModell { .shared }

    var body: some View {
        let eigen = uid == ich
        let l = eigen ? m.meine : (fremde ?? [])
        VStack(alignment: .leading, spacing: 10) {
            if eigen && !l.isEmpty {
                Label("Verborgene Fotos siehst nur du. Antippen zum Zeigen.", systemImage: "eye.slash").font(.footnote).foregroundStyle(Farbe.leise)
            }
            if (eigen && !m.geladen) || (!eigen && fremde == nil) {
                ProgressView().frame(maxWidth: .infinity).padding(.top, 30)
            } else if l.isEmpty {
                ContentUnavailableView(eigen ? "Noch keine Fotos mit dir" : "Noch nichts gezeigt", systemImage: "person.crop.square",
                                       description: Text(eigen ? "Wenn dich jemand auf einem Foto oder in einer Story markiert, erscheint es hier."
                                                         : "\(ProfilLader.shared.name(uid)) zeigt noch keine Fotos, auf denen sie markiert ist."))
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 3), spacing: 3) {
                    ForEach(l) { x in
                        Button {
                            if eigen { offen = x } else { ansehen = Self.story(x) }
                        } label: {
                            FotoFlaeche(quelle: x.quelle, kante: 140)
                                .aspectRatio(1, contentMode: .fill)
                                .clipped()
                                .opacity(eigen && !x.zeigen ? 0.45 : 1)
                                .overlay(alignment: .topTrailing) {
                                    if eigen && !x.zeigen { Image(systemName: "eye.slash").font(.caption).foregroundStyle(.white).padding(6) }
                                }
                                .overlay(alignment: .bottomLeading) {
                                    if x.istStory { Text("Story").font(.caption2.weight(.semibold)).foregroundStyle(.white).padding(5) }
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(x.ort.isEmpty ? (x.istStory ? "Story" : "Foto") : x.ort), von \(x.vonName)\(eigen && !x.zeigen ? ", verborgen" : "")")
                    }
                }
            }
        }
        .task(id: uid) {
            if eigen { m.starten(ich: ich) } else { fremde = await MarkierenModell.gezeigt(uid) }
        }
        .sheet(item: $offen) { x in MitMirEintrag(eintrag: x) }
        .untenMeldung(Binding(get: { m.meldung }, set: { m.meldung = $0 }))
        .fullScreenCover(item: $ansehen) { o in StoryAnsicht(stapel: o.stapel, aktuell: o.start) }
    }

    static func story(_ x: MarkierEintrag) -> StoryOeffnen {
        let t = x.ort.isEmpty ? (x.istStory ? "Story" : "Foto") : x.ort
        return StoryOeffnen(stapel: [StoryStapel(id: x.id, person: x.von, titel: t, bilder: [StoryBild(quelle: x.quelle, text: "von " + x.vonName, um: x.um)])], start: x.id)
    }
}

/// Eintrag antippen (`tgItemRender`): Bild, „In meinem Profil zeigen“, Ansehen, Mich entfernen
struct MitMirEintrag: View {
    let eintrag: MarkierEintrag
    @Environment(\.dismiss) private var schliessen
    @State private var ansehen: StoryOeffnen?
    private var m: MarkierenModell { .shared }

    var body: some View {
        let x = m.meine.first { $0.id == eintrag.id } ?? eintrag
        NavigationStack {
            List {
                Section {
                    Button { ansehen = MitMirRaster.story(x) } label: {
                        FotoFlaeche(quelle: x.quelle, kante: 400)
                            .frame(maxWidth: .infinity).frame(height: 240).clipped()
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets())
                    .accessibilityLabel("Ansehen")
                }
                Section {
                    HStack(spacing: 12) {
                        ProfilBild(uid: x.von, groesse: 34)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(x.ort.isEmpty ? (x.istStory ? "Story" : "Foto") : x.ort).foregroundStyle(Farbe.text)
                            Text("von \(x.vonName.isEmpty ? ProfilLader.shared.name(x.von) : x.vonName) · "
                                 + Date(timeIntervalSince1970: x.um / 1000).formatted(.dateTime.day().month(.abbreviated).year().locale(Locale(identifier: "de_DE"))))
                                .font(.caption).foregroundStyle(Farbe.leise)
                        }
                    }
                    Toggle(isOn: Binding(get: { x.zeigen }, set: { m.zeigen(x.id, $0) })) {
                        VStack(alignment: .leading, spacing: 1) {
                            Text("In meinem Profil zeigen")
                            Text(x.zeigen ? "An: Freunde sehen es unter „Mit mir“" : "Aus: nur du siehst es").font(.caption).foregroundStyle(Farbe.leise)
                        }
                    }
                }
                Section {
                    Button("Mich entfernen", role: .destructive) {
                        m.michEntfernenSpaeter(istStory: x.istStory, reise: x.reise, foto: x.foto); schliessen()
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .navigationTitle(x.istStory ? "Story mit dir" : "Foto mit dir")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) } }
        }
        .presentationDetents([.large])
        .blattGrund()
        .fullScreenCover(item: $ansehen) { o in StoryAnsicht(stapel: o.stapel, aktuell: o.start) }
    }
}
