import SwiftUI
import FirebaseFirestore
import FirebaseAuth
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (apple/LUECKEN.md, Mitteilungen; Glocke im Profil oben rechts).
// Wie die Web-App entstehen Mitteilungen auf dem Gerät aus Beobachtern und werden je Konto gespeichert (UserDefaults
// „rp-notif-{uid}“, höchstens 100). Quellen: Kommentare/Gefällt mir in gemeinsamen Reisen (nur neue, von anderen),
// neue Mitreisende in eigenen Reisen, Freundschaftsanfragen/-annahmen, Einladungen, Anfragen zum Mitverfolgen,
// Markierungen (tagIn), Ankündigungen (planIn) und Tipps (planTips). Texte im Kern (`MitteilungText`).

@Observable
final class MitteilungenModell {
    /// eigene Fassung für die Beispielreise im Rundgang, damit sich ihre Daten nie mit dem Konto mischen (Beispielschutz)
    static var shared: MitteilungenModell { Beispielschutz.an ? beispiel : echt }
    private static let echt = MitteilungenModell()
    private static let beispiel = MitteilungenModell()

    private(set) var liste = MitteilungenListe()
    /// Zahl an der Glocke
    var ungelesen: Int { liste.ungelesen }

    @ObservationIgnored private var uid = ""
    @ObservationIgnored private var email = ""
    @ObservationIgnored nonisolated(unsafe) private var horcher: [ListenerRegistration] = []
    @ObservationIgnored nonisolated(unsafe) private var reiseHorcher: [String: [ListenerRegistration]] = [:]
    /// Herzen an meinen laufenden Stories (je Story ein Horcher auf v, wie Web stLkWatch)
    @ObservationIgnored nonisolated(unsafe) private var storyHorcher: [String: ListenerRegistration] = [:]
    @ObservationIgnored private var gemeinsame: [String: ReiseKopf] = [:]
    /// Ort-/Fotonamen je Reise aus dem gespeicherten Reise-Text (für „von „Museum““)
    @ObservationIgnored private var reiseTexte: [String: JSONWert] = [:]
    @ObservationIgnored private var erstFreunde = true

    private init() {}

    private var schluessel: String { "rp-notif-" + uid }
    private func merker(_ k: String) -> String { "rp-\(k)-\(uid)" }

    func starten(uid: String, email: String?) {
        guard uid != self.uid, !uid.isEmpty, FirebaseStart.an else { return }
        stoppen()
        self.uid = uid
        startZeit = Date().timeIntervalSince1970 * 1000
        self.email = (email ?? "").lowercased()
        if let d = UserDefaults.standard.data(forKey: schluessel), let l = try? JSONDecoder().decode(MitteilungenListe.self, from: d) { liste = l }
        let db = Firestore.firestore()
        // Einladungen zu Reisen (invites enthält meine E-Mail)
        if !self.email.isEmpty {
            horcher.append(db.collection("trips").whereField("invites", arrayContains: self.email).addSnapshotListener { [weak self] s, _ in
                MainActor.assumeIsolated { self?.einladungen(s?.documents.map { ($0.documentID, JSONWert(beliebig: $0.data())) } ?? []) }
            })
        }
        // Anfragen, eigene Reisen mitzuverfolgen
        horcher.append(db.collection("vreqs").whereField("owner", isEqualTo: uid).addSnapshotListener { [weak self] s, _ in
            MainActor.assumeIsolated { self?.mitverfolgen(s?.documents.map { ($0.documentID, JSONWert(beliebig: $0.data())) } ?? []) }
        })
        // Markierungen, Ankündigungen, Tipps (je nur Neues seit dem ersten Start)
        let tg = seit("tgsince")
        horcher.append(db.collection("tagIn").document(uid).collection("items").order(by: "at", descending: true).limit(to: 300)
            .addSnapshotListener { [weak self] s, _ in
                MainActor.assumeIsolated {
                    for ch in s?.documentChanges ?? [] where ch.type == .added {
                        let v = JSONWert(beliebig: ch.document.data())
                        guard (v["at"]?.zahl ?? 0) > tg, v["by"]?.text != uid else { continue }
                        self?.neu(MitteilungText.markierung(id: ch.document.documentID, felder: v.objekt ?? [:]))
                    }
                }
            })
        // Herz an meiner Story → „… gefällt deine Story“ (Ferdinand 16.12.): laufende eigene Stories, darin v mit lk
        let lk = seit("stlk")
        horcher.append(db.collection("stories").document(uid).collection("items")
            .whereField("exp", isGreaterThan: Timestamp(date: Date()))
            .addSnapshotListener { [weak self] s, _ in
                MainActor.assumeIsolated { self?.eigeneStories(s?.documents.map(\.documentID) ?? [], seit: lk) }
            })
        let an = seit("an-in", zurueck: 21 * 86_400_000)
        horcher.append(db.collection("planIn").document(uid).collection("items").addSnapshotListener { [weak self] s, _ in
            MainActor.assumeIsolated {
                for ch in s?.documentChanges ?? [] where ch.type == .added {
                    let v = JSONWert(beliebig: ch.document.data())
                    guard (v["at"]?.zahl ?? 0) > an, Self.aktiv(v), v["nt"] != .wahr(false) else { continue }
                    self?.neu(MitteilungText.ankuendigung(id: ch.document.documentID, felder: v.objekt ?? [:], wann: Self.wann(v)))
                }
            }
        })
        let tp = seit("an-tip", zurueck: 21 * 86_400_000)
        horcher.append(db.collection("planTips").document(uid).collection("items").addSnapshotListener { [weak self] s, _ in
            MainActor.assumeIsolated {
                for ch in s?.documentChanges ?? [] where ch.type == .added {
                    let v = JSONWert(beliebig: ch.document.data())
                    guard (v["at"]?.zahl ?? 0) > tp else { continue }
                    self?.neu(MitteilungText.tipp(id: ch.document.documentID, felder: v.objekt ?? [:], ziel: nil))
                }
            }
        })
    }

    func stoppen() {
        horcher.forEach { $0.remove() }
        horcher = []
        storyHorcher.values.forEach { $0.remove() }
        storyHorcher = [:]
        reiseHorcher.values.flatMap { $0 }.forEach { $0.remove() }
        reiseHorcher = [:]
        gemeinsame = [:]
        reiseTexte = [:]
        uid = ""
        erstFreunde = true
        liste = MitteilungenListe()
    }

    deinit {
        horcher.forEach { $0.remove() }
        storyHorcher.values.forEach { $0.remove() }
        reiseHorcher.values.flatMap { $0 }.forEach { $0.remove() }
    }

    private func eigeneStories(_ ids: [String], seit: Double) {
        guard !uid.isEmpty else { return }
        for (id, h) in storyHorcher where !ids.contains(id) { h.remove(); storyHorcher[id] = nil }
        let ich = uid
        for id in ids where storyHorcher[id] == nil {
            storyHorcher[id] = Firestore.firestore().collection("stories").document(ich).collection("items").document(id)
                .collection("v").whereField("lk", isEqualTo: true)
                .addSnapshotListener { [weak self] s, _ in
                    MainActor.assumeIsolated {
                        for ch in s?.documentChanges ?? [] where ch.type != .removed {
                            let v = JSONWert(beliebig: ch.document.data())
                            let von = ch.document.documentID
                            guard von != ich, (v["at"]?.zahl ?? 0) > seit else { continue }
                            self?.neu(MitteilungText.storyHerz(sid: id, von: von, felder: v.objekt ?? [:]))
                        }
                    }
                }
        }
    }

    // MARK: Reisen (Kommentare in gemeinsamen Reisen, neue Mitreisende)

    /// Reisen aus dem ReisenModell (members enthält mich) – beobachtet Kommentare gemeinsamer Reisen
    func reisen(_ l: [ReiseKopf]) {
        guard !uid.isEmpty else { return }
        mitreisende(l)
        let gemeinsam = l.filter { !$0.geloescht && ($0.mitglieder.count > 1 || !$0.beobachter.isEmpty) }
        gemeinsame = Dictionary(gemeinsam.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for id in reiseHorcher.keys where gemeinsame[id] == nil {
            reiseHorcher[id]?.forEach { $0.remove() }
            reiseHorcher[id] = nil
        }
        let t = Firestore.firestore().collection("trips")
        for k in gemeinsam where reiseHorcher[k.id] == nil {
            let since = seit("ntcm-\(k.id)")
            let ref = t.document(k.id)
            var h = [ref.collection("comments").whereField("at", isGreaterThan: since).addSnapshotListener { [weak self] s, _ in
                MainActor.assumeIsolated { self?.kommentare(k.id, s) }
            }]
            if !k.istBeobachter(uid) {
                h.append(ref.collection("pcomments").whereField("at", isGreaterThan: since).addSnapshotListener { [weak self] s, _ in
                    MainActor.assumeIsolated { self?.kommentare(k.id, s) }
                })
                // Namen von Orten/Fotos holt `kommentare` erst, wenn ein Kommentar kommt (vorher hielt jede gemeinsame Reise
                // einen Dauer-Horcher auf priv/data offen und entpackte bei jeder Änderung den ganzen Reise-Text auf dem
                // Haupt-Thread – Akku und Ruckeln ab App-Start, Fehlerprotokoll 16.12.2026 Apple-Leistungsregeln)
            }
            reiseHorcher[k.id] = h
        }
    }

    private func kommentare(_ reise: String, _ s: QuerySnapshot?) {
        guard let s, let k = gemeinsame[reise] else { return }
        if !s.metadata.isFromCache { merkerZiehen("ntcm-\(reise)", s.documents.map { JSONWert(beliebig: $0.data())["at"]?.zahl ?? 0 }) }
        let neue = s.documentChanges.filter { $0.type == .added }
            .map { (id: $0.document.documentID, felder: JSONWert(beliebig: $0.document.data()).objekt ?? [:]) }
        guard !neue.isEmpty else { return }
        // Beobachter lesen priv/data nicht: Namen fehlen dann wie bisher
        guard !k.istBeobachter(uid) else { kommentareZeigen(neue, k: k, roh: .objekt([:])); return }
        Task { [weak self] in
            let d = try? await Firestore.firestore().collection("trips").document(reise).collection("priv").document("data").getDocument()
            let text = d?.data()?["json"] as? String
            let roh = await Task.detached(priority: .utility) { text.flatMap { try? JSONWert(jsonText: $0) } }.value
            guard let self else { return }
            if let roh { self.reiseTexte[reise] = roh }
            self.kommentareZeigen(neue, k: k, roh: self.reiseTexte[reise] ?? .objekt([:]))
        }
    }

    private func kommentareZeigen(_ neue: [(id: String, felder: [String: JSONWert])], k: ReiseKopf, roh: JSONWert) {
        let reise = k.id
        for ch in neue {
            let v = ch.felder
            if let m = MitteilungText.kommentar(docId: ch.id, felder: v, ich: uid, reise: reise, reiseName: k.name,
                                                fotoOrt: { Sichtbarkeit.fotoOrt(roh, foto: $0) },
                                                ortName: { roh["places"]?[$0]?["n"]?.text }) {
                neu(m)
            }
        }
    }

    /// neue Mitreisende in eigenen Reisen (`ntMembers`): Vergleich mit der zuletzt bekannten Liste
    private func mitreisende(_ l: [ReiseKopf]) {
        let k = merker("ntmem")
        let alt = UserDefaults.standard.dictionary(forKey: k) as? [String: [String]]
        var bekannt = alt ?? [:]
        for r in l {
            if let vorher = bekannt[r.id], r.besitzer == uid {
                for u in r.mitglieder where u != uid && !vorher.contains(u) {
                    neu(MitteilungText.beigetreten(reise: r.id, reiseName: r.name, von: u, ersatz: "",
                                                   beobachter: r.beobachter.contains(u), at: Date().timeIntervalSince1970 * 1000))
                }
            }
            bekannt[r.id] = r.mitglieder
        }
        UserDefaults.standard.set(bekannt, forKey: k)
    }

    // MARK: Freunde (aus FreundeModell)

    func folgen(rein: [Folgen], raus: [Folgen]) {
        guard !uid.isEmpty else { return }
        let k = merker("folseen2")
        let alt = UserDefaults.standard.stringArray(forKey: k)
        var g = Set(alt ?? [])
        let erstes = alt == nil && erstFreunde
        erstFreunde = false
        let neue = MitteilungText.freunde(rein: rein, raus: raus, gesehen: &g, erstesMal: erstes, jetzt: Date().timeIntervalSince1970 * 1000)
        UserDefaults.standard.set(Array(g), forKey: k)
        neue.forEach(neu)
    }

    private func einladungen(_ l: [(String, JSONWert)]) {
        let k = merker("invseen")
        var g = Set(UserDefaults.standard.stringArray(forKey: k) ?? [])
        for (id, v) in l {
            guard v["deleted"]?.istWahr != true, !(v["members"]?.textListe ?? []).contains(uid), !g.contains(id) else { continue }
            g.insert(id)
            let j = (v["json"]?.text).flatMap { try? JSONWert(jsonText: $0) }
            let owner = v["owner"]?.text ?? ""
            neu(MitteilungText.einladung(reise: id, name: v["name"]?.text ?? j?["name"]?.text ?? "Reise", von: owner,
                                         ersatz: v["memberEmails"]?[owner]?.text ?? "", ziel: j?["ziel"]?.istWahr ?? false,
                                         nachtraeglich: j?["nach"]?.istWahr ?? false,
                                         beobachter: (v["viewInvites"]?.textListe ?? []).contains(email),
                                         at: Date().timeIntervalSince1970 * 1000))
        }
        UserDefaults.standard.set(Array(g), forKey: k)
    }

    private func mitverfolgen(_ l: [(String, JSONWert)]) {
        for (id, v) in l {
            guard let t = v["trip"]?.text, let von = v["from"]?.text else { continue }
            neu(MitteilungText.mitverfolgen(id: id, reise: t, reiseName: v["tname"]?.text ?? "Reise", von: von,
                                            name: v["name"]?.text ?? "", at: v["at"]?.zahl ?? Date().timeIntervalSince1970 * 1000))
        }
    }

    // MARK: Liste

    private func neu(_ m: Mitteilung) {
        guard !uid.isEmpty, !Sicherheit.shared.istBlockiert(m.von) else { return }
        if liste.hinzu(m) {
            sichern()
            // Hinweis oben wie Web ntAdd → frToast, nur für wirklich Neues seit dem Start und wenn die Art an ist (Einstellungen › Mitteilungen)
            if m.at >= startZeit - 60_000, MitteilungsArt.an(m.gruppe) { hinweis = m }
        }
    }

    /// kurzer Hinweis oben für eine neue Mitteilung (Web frToast), nil = keiner
    var hinweis: Mitteilung?
    /// Zähler: Hinweis angetippt (Web frToast „Ansehen“ → ntgo) – Hauptseiten wechseln ins Profil, das Profil öffnet die Mitteilungen
    private(set) var oeffnen = 0
    /// Öffnen steht noch aus: Beim Start durch Antippen einer Push-Mitteilung (oder wenn das Profil noch nie offen war) gibt es die
    /// Profilseite noch nicht, `onChange(of: oeffnen)` käme dort nie an. Das Profil holt es beim Erscheinen nach und löscht es.
    @ObservationIgnored private(set) var oeffnenOffen = false
    func seiteOeffnen() { oeffnenOffen = true; oeffnen += 1 }
    /// einmal abholen (Profilseite)
    func oeffnenAbholen() -> Bool { defer { oeffnenOffen = false }; return oeffnenOffen }
    /// Mitteilung, deren Inhalt die Mitteilungen-Seite gleich öffnen soll (Hinweis angetippt, Ferdinand 18.12.2026 „öffnet den Inhalt“)
    var zuOeffnen: String?
    @ObservationIgnored private var startZeit: Double = Date().timeIntervalSince1970 * 1000

    #if DEBUG
    /// nur Vorschau (Bildvergleich): feste Liste ohne Firebase
    func vorschau(_ items: [Mitteilung]) { liste = MitteilungenListe(items: items) }
    #endif

    func gelesen(_ id: String, _ an: Bool) { liste.gelesen(id, an); sichern() }
    func alleGelesen() { liste.alleGelesen(); sichern() }
    /// zuletzt per Wischen entfernt – „Rückgängig“ wie die Web-App
    private(set) var zuletztEntfernt: Mitteilung?
    func entfernen(_ id: String) {
        zuletztEntfernt = liste.items.first { $0.id == id }
        liste.entfernen(id); sichern()
    }
    func rueckgaengig() {
        guard let m = zuletztEntfernt else { return }
        liste.zurueckholen(m); zuletztEntfernt = nil; sichern()
    }
    func rueckgaengigVerwerfen() { zuletztEntfernt = nil }
    func alleEntfernen() { liste.alleEntfernen(); sichern() }

    private func sichern() {
        guard !uid.isEmpty, let d = try? JSONEncoder().encode(liste) else { return }
        UserDefaults.standard.set(d, forKey: schluessel)
    }

    /// Zeitpunkt ab dem gemeldet wird (beim ersten Mal: jetzt bzw. `zurueck` ms in die Vergangenheit)
    private func seit(_ k: String, zurueck: Double = 0) -> Double {
        let key = merker(k)
        let v = UserDefaults.standard.double(forKey: key)
        if v > 0 { return v }
        let jetzt = Date().timeIntervalSince1970 * 1000 - zurueck
        UserDefaults.standard.set(jetzt, forKey: key)
        return jetzt
    }

    /// Merker mitziehen (wie Web v1261): Er blieb beim ersten Start stehen, jeder Start las alle Kommentare seither neu.
    /// Ein Tag Reserve, weil `at` die Uhr des Absenders ist und ohne Netz Geschriebenes später ankommt.
    private func merkerZiehen(_ k: String, _ zeiten: [Double]) {
        guard !uid.isEmpty else { return }
        let jetzt = Date().timeIntervalSince1970 * 1000
        guard let neu = zeiten.filter({ $0 <= jetzt }).max().map({ $0 - 86_400_000 }) else { return }
        if neu > UserDefaults.standard.double(forKey: merker(k)) { UserDefaults.standard.set(neu, forKey: merker(k)) }
    }

    private static func aktiv(_ v: JSONWert) -> Bool {
        if v["end"]?.istWahr == true { return false }
        guard let bis = v["until"]?.text, !bis.isEmpty else { return true }
        return bis >= heuteSchluessel()
    }

    private static func wann(_ v: JSONWert) -> String {
        let von = v["from"]?.text ?? "", bis = v["to"]?.text ?? ""
        func kurz(_ s: String) -> String {
            let p = s.split(separator: "-")
            return p.count == 3 ? "\(Int(p[2]) ?? 0).\(Int(p[1]) ?? 0)." : s
        }
        if !von.isEmpty && !bis.isEmpty { return "\(kurz(von))–\(kurz(bis))" }
        if !von.isEmpty { return "ab \(kurz(von))" }
        return "ohne Datum"
    }
}

extension View {
    /// Mitteilungen für die angemeldete Person starten und mit den Reisen versorgen (einmal an der Wurzel)
    func mitteilungen(uid: String, email: String?, reisen: [ReiseKopf]) -> some View {
        self
            .task(id: uid) { MitteilungenModell.shared.starten(uid: uid, email: email) }
            .onChange(of: reisen, initial: true) { _, l in MitteilungenModell.shared.reisen(l) }
            .overlay(alignment: .top) { MitteilungHinweis() }
    }
}

/// Glas-Kapsel oben bei neuer Mitteilung (Web frToast): Profilbild + Text, verschwindet nach 4 s, Wischen nach oben schließt,
/// Tipp öffnet die Mitteilungen im Profil und darüber gleich den Inhalt der Mitteilung (Web „Ansehen“ → ntOpen, 18.12.2026)
struct MitteilungHinweis: View {
    private var modell: MitteilungenModell { MitteilungenModell.shared }

    var body: some View {
        ZStack {
            if let m = modell.hinweis {
                HStack(spacing: 10) {
                    ProfilBild(uid: m.von, groesse: 30)
                    Text(m.text(name: ProfilLader.shared.profil(m.von)?.name))
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Farbe.text)
                        .lineLimit(2)
                }
                .padding(.leading, 6).padding(.trailing, 14).padding(.vertical, 6)
                .glassEffect(.regular.interactive(), in: Capsule())
                .padding(.horizontal, 16)
                // Tipp = ansehen (Web frToast „Ansehen“), nach oben wischen = nur schließen
                .onTapGesture { modell.zuOeffnen = m.id; modell.seiteOeffnen(); schliessen() }
                .gesture(DragGesture(minimumDistance: 8).onEnded { if $0.translation.height < -10 { schliessen() } })
                .transition(.move(edge: .top).combined(with: .opacity))
                .task(id: m.id) {
                    try? await Task.sleep(for: .seconds(4))
                    if modell.hinweis?.id == m.id { schliessen() }
                }
                .accessibilityAddTraits(.isButton)
            }
        }
        .animation(.spring(duration: 0.4, bounce: 0.15), value: modell.hinweis?.id)
    }

    private func schliessen() { modell.hinweis = nil }
}

/// Glocke oben rechts im Profil mit Zahl ungelesener Mitteilungen
struct MitteilungenGlocke: View {
    private var n: Int { MitteilungenModell.shared.ungelesen }
    var body: some View {
        Image(systemName: n > 0 ? "bell.badge" : "bell")
            .symbolRenderingMode(n > 0 ? .palette : .monochrome)
            .foregroundStyle(n > 0 ? AnyShapeStyle(Farbe.loeschen) : AnyShapeStyle(.primary), .primary)
            .accessibilityLabel(n > 0 ? "Mitteilungen, \(n) neu" : "Mitteilungen")
    }
}

nonisolated struct MitteilungenZiel: Hashable {}

/// Seite „Mitteilungen“ (Web: renderNt): oben offene Freundschaftsanfragen mit Annehmen/Ablehnen, darunter die Liste.
/// Wischen nach rechts = gelesen/ungelesen, nach links = löschen (wie die Web-App).
struct MitteilungenSeite: View {
    let uid: String
    /// Reisen des Kontos (Rolle für Ort/Foto aus Kommentar/Like)
    var koepfe: [ReiseKopf] = []
    /// Reise öffnen (Einladung, Mitreisende …); nil = nicht möglich
    var reiseOeffnen: ((String) -> Void)?

    private var modell: MitteilungenModell { MitteilungenModell.shared }
    private var anfragen: [String] { FreundeModell.shared.kreis.anMich.filter { !Sicherheit.shared.istBlockiert($0) } }
    @State private var ablehnen: String?
    @State private var leeren = false
    @State private var meldung: UntenMeldung?
    @State private var ankuendigung: StoryBereich? // Teilen-Thread: Ankündigung/Tipps öffnen
    @State private var art: Mitteilung.Art?
    /// Kommentar/Like/Erwähnung/Antwort: Ort bzw. Foto öffnet ÜBER den Mitteilungen (ntOpen), Schließen führt hierher zurück
    @State private var ortZiel: MitteilungOrt?
    @State private var fotoZiel: MitteilungOrt?
    /// Anfrage zum Mitverfolgen annehmen/ablehnen (Planer/MitverfolgenSeite, 16.12.2026 wie Web vlyes/vlno)
    @State private var anfrageZiel: AnfrageZiel?
    /// Story (Herz an eigener Story) bzw. Foto/Story mit dir (Markierung) direkt ansehen (Web stOpen/tgView, 18.12.2026)
    @State private var ansehen: StoryOeffnen?
    /// Profil der Person, wenn der Hinweis oben angetippt wurde (Zeilen nutzen NavigationLink)
    @State private var profilZiel: ProfilZiel?

    var body: some View {
        List {
            if !anfragen.isEmpty {
                Section("Freundschaftsanfragen") {
                    ForEach(anfragen, id: \.self) { u in
                        HStack(spacing: 12) {
                            NavigationLink(value: ProfilZiel(uid: u)) {
                                HStack(spacing: 12) {
                                    ProfilBild(uid: u, groesse: 40)
                                    ProfilName(uid: u).lineLimit(1)
                                }
                            }
                            .buttonStyle(.plain)
                            Spacer(minLength: 4)
                            Button("Annehmen") { Task { await FreundeModell.shared.annehmen(u) } }
                                .buttonStyle(.glassProminent)
                            Button {
                                ablehnen = u
                            } label: {
                                Image(systemName: "xmark")
                            }
                            .buttonStyle(.glass)
                            .tint(Farbe.text)   // dunkles ×, nicht Akzentblau
                            .accessibilityLabel("Ablehnen")
                        }
                    }
                }
            }
            if modell.liste.items.isEmpty {
                ContentUnavailableView("Noch keine Mitteilungen", systemImage: "bell",
                                       description: Text("Hier erscheinen Kommentare in gemeinsamen Reisen, neue Freunde, Einladungen und neue Mitreisende."))
                    .listRowBackground(Color.clear)
            } else {
                let reiter = MitteilungReiter.reiter(modell.liste.items)
                if !reiter.isEmpty {
                    // Reiter nach Art (Web: .nt-kinds/ntkind)
                    ScrollView(.horizontal) {
                        HStack(spacing: 6) {
                            ForEach(reiter, id: \.titel) { r in
                                Kapsel(text: r.titel, zahl: r.ungelesen > 0 ? r.ungelesen : nil, an: art == r.art) {
                                    withAnimation(.snappy) { art = r.art }
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    .scrollGrundAus()
                    .scrollIndicators(.hidden)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
                let liste = MitteilungReiter.filtern(modell.liste.items, art: art)
                if liste.isEmpty {
                    Text("Keine Mitteilungen dieser Art.").font(.subheadline).foregroundStyle(Farbe.leise)
                        .listRowBackground(Color.clear)
                }
                // Abschnitte Heute · Gestern · Diese Woche · Früher wie .nt-sec
                ForEach(MitteilungAbschnitte.teilen(liste, jetzt: Date().timeIntervalSince1970 * 1000), id: \.titel) { abschnitt in
                Section(abschnitt.titel) {
                    ForEach(abschnitt.items) { m in
                        zeile(m)
                            .swipeActions(edge: .leading) {
                                Button(m.gelesen ? "Ungelesen" : "Gelesen", systemImage: m.gelesen ? "circle.fill" : "checkmark") {
                                    modell.gelesen(m.id, !m.gelesen)
                                }
                                .tint(Farbe.akzent)
                            }
                            .swipeActions(edge: .trailing) {
                                Button("Löschen", systemImage: "trash", role: .destructive) {
                                    withAnimation { modell.entfernen(m.id) }
                                    meldung = UntenMeldung("Mitteilung entfernt", symbol: "trash") { withAnimation { modell.rueckgaengig() } }
                                }
                            }
                    }
                }
                }
                // wie .pf-acts unter der Liste: „Alle als gelesen markieren“ (nur mit Ungelesenen) und „Alle entfernen“
                HStack(spacing: 8) {
                    if modell.ungelesen > 0 {
                        Button("Alle als gelesen markieren") { withAnimation(.snappy) { modell.alleGelesen() } }
                            .buttonStyle(.glass)
                    }
                    Button("Alle entfernen", role: .destructive) { leeren = true }
                        .buttonStyle(.glass)
                        .tint(Farbe.loeschen)
                }
                .font(.system(size: 14.5, weight: .medium))
                .frame(maxWidth: .infinity, alignment: .leading)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 12, trailing: 16))
            }
        }
        .navigationTitle("Mitteilungen")
        .navigationBarTitleDisplayMode(.large)
        .sheet(item: $ortZiel) { z in Group {
            MitteilungOrtAnsicht(ziel: z, uid: uid, beobachter: koepfe.first { $0.id == z.reise }?.istBeobachter(uid) ?? false)
        }.blattGrund() }
        .fullScreenCover(item: $fotoZiel) { z in
            MitteilungOrtAnsicht(ziel: z, uid: uid, beobachter: koepfe.first { $0.id == z.reise }?.istBeobachter(uid) ?? false)
        }
        .sheet(item: $anfrageZiel) { z in MitverfolgenAnfrageBlatt(anfrageId: z.id, reiseName: "") }
        .fullScreenCover(item: $ansehen) { o in StoryAnsicht(stapel: o.stapel, aktuell: o.start) }
        .navigationDestination(item: $profilZiel) { z in FremdesProfil(uid: z.uid, ich: uid) }
        // Hinweis oben angetippt: Inhalt dieser Mitteilung über den Mitteilungen öffnen (Schließen führt hierher zurück)
        .task { hinweisOeffnen() }
        .onChange(of: modell.oeffnen) { hinweisOeffnen() }
        .ankuendigungOeffnen($ankuendigung)
        .untenMeldung($meldung)   // gemeinsame Meldung mit Rückgängig (Gestaltung/UntenMeldung, 01 Nr. 4)
        .onDisappear { modell.rueckgaengigVerwerfen() }
        .confirmationDialog("Alle Mitteilungen entfernen?", isPresented: $leeren, titleVisibility: .visible) {
            Button("Alle entfernen", role: .destructive) { modell.alleEntfernen() }
        }
        .alert("Anfrage ablehnen?", isPresented: Binding(get: { ablehnen != nil }, set: { if !$0 { ablehnen = nil } })) {
            Button("Abbrechen", role: .cancel) {}
            Button("Ablehnen", role: .destructive) {
                if let u = ablehnen { Task { await FreundeModell.shared.ablehnen(u) } }
            }
        } message: {
            Text("Die Person erfährt davon nichts.")
        }
    }

    @ViewBuilder
    private func zeile(_ m: Mitteilung) -> some View {
        let inhalt = HStack(alignment: .top, spacing: 12) {
            ZStack {
                if m.von.isEmpty {
                    Image(systemName: m.symbol).frame(width: 40, height: 40).glassEffect(.regular, in: .circle)
                } else {
                    ProfilBild(uid: m.von, groesse: 40)
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: m.symbol)
                                .font(.system(size: 10, weight: .semibold))
                                .frame(width: 18, height: 18)
                                .background(.regularMaterial, in: .circle)
                                .offset(x: 3, y: 3)
                        }
                }
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(m.text(name: m.von.isEmpty ? nil : ProfilLader.shared.name(m.von)))
                    .font(.subheadline.weight(m.gelesen ? .regular : .semibold))
                    .foregroundStyle(Farbe.text)
                if !m.sub.isEmpty {
                    Text("„\(m.sub)“").font(.footnote).foregroundStyle(Farbe.leise).lineLimit(2)
                }
                TimelineView(.periodic(from: .now, by: 60)) { t in
                    Text(MitteilungText.vor(m.at, jetzt: t.date.timeIntervalSince1970 * 1000))
                        .font(.caption).foregroundStyle(Farbe.leise)
                }
            }
            Spacer(minLength: 0)
            if !m.gelesen {
                AkzentGlas(form: Circle()).frame(width: 8, height: 8).padding(.top, 6)
                    .accessibilityLabel("neu")
            }
        }
        .contentShape(Rectangle())
        if Self.zumProfil(m) {
            NavigationLink(value: ProfilZiel(uid: m.von)) { inhalt }
                .simultaneousGesture(TapGesture().onEnded { modell.gelesen(m.id, true) })
        } else {
            Button { antippen(m) } label: { inhalt }
                .buttonStyle(.plain)
        }
    }

    /// Freund/Mitreisende/Einladung ohne Reise öffnen das Profil der Person (Zeile = NavigationLink)
    private static func zumProfil(_ m: Mitteilung) -> Bool {
        [.friend, .join, .vreq].contains(m.art) && !m.von.isEmpty && !(m.art == .vreq && m.id.hasPrefix("vreq:"))
    }

    /// Tipp auf eine Mitteilung öffnet ihren Inhalt (wie Web ntOpen, Ferdinand 18.12.2026): Story, Foto/Story mit dir,
    /// Ankündigung/Tipps, Anfrage zum Mitverfolgen, Ort bzw. Foto eines Kommentars/Herzens, sonst Reise oder Profil
    private func antippen(_ m: Mitteilung) {
        modell.gelesen(m.id, true)
        if m.art == .like, m.reise == nil, let sid = m.schluessel, !sid.isEmpty {
            Task { await eigeneStory(sid) }
        } else if m.art == .tag, let k = m.schluessel, !k.isEmpty {
            if let x = MarkierenModell.shared.meine.first(where: { $0.id == k }) {
                ansehen = MitMirRaster.story(x)
            } else if MarkierenModell.shared.geladen {
                meldung = UntenMeldung("Das Foto ist nicht mehr verfügbar.", symbol: "photo")
            } else {
                MarkierenModell.shared.starten(ich: uid)
                Task {
                    for _ in 0..<20 where !MarkierenModell.shared.geladen { try? await Task.sleep(for: .milliseconds(250)) }
                    if let x = MarkierenModell.shared.meine.first(where: { $0.id == k }) { ansehen = MitMirRaster.story(x) }
                    else { meldung = UntenMeldung("Das Foto ist nicht mehr verfügbar.", symbol: "photo") }
                }
            }
        } else if m.art == .plan || m.art == .tip, let k = m.schluessel, !k.isEmpty {
            // Teilen-Thread: Ankündigung → „Tipp schicken“, Tipp → Tipps-Eingang
            ankuendigung = m.art == .plan ? .ansehen(k) : .tipps(k)
        } else if m.art == .vreq, m.id.hasPrefix("vreq:") {
            anfrageZiel = AnfrageZiel(id: String(m.id.dropFirst(5)))
        } else if [.comment, .like, .mention, .reply].contains(m.art), let r = m.reise, let o = m.ort, !o.isEmpty {
            // wie ntOpen: Ort-Karte bzw. Foto über den Mitteilungen öffnen
            let z = MitteilungOrt(reise: r, ort: o, foto: m.foto)
            if m.foto?.isEmpty == false { fotoZiel = z } else { ortZiel = z }
        } else if Self.zumProfil(m) {
            profilZiel = ProfilZiel(uid: m.von)
        } else if let r = m.reise, let oeffnen = reiseOeffnen {
            oeffnen(r)
        } else if !m.von.isEmpty, m.art != .like {
            profilZiel = ProfilZiel(uid: m.von)
        }
    }

    /// Herz an eigener Story: die Story öffnen, solange es sie gibt (auch abgelaufen, wie das Story-Archiv)
    private func eigeneStory(_ sid: String) async {
        guard Kennung.gueltig(sid) else { return }
        let d = try? await Firestore.firestore().collection("stories").document(uid).collection("items").document(sid).getDocument()
        guard let v = d?.data() else {
            meldung = UntenMeldung("Diese Story ist nicht mehr da", symbol: "circle.dashed")
            return
        }
        let x = StoryEintrag(id: sid, von: uid, felder: v)
        ansehen = StoryOeffnen(stapel: [StoryStapel(id: x.id, person: uid, bilder: [x.bild])], start: x.id)
    }

    /// Hinweis oben angetippt: gemerkte Mitteilung einmal öffnen
    private func hinweisOeffnen() {
        guard let id = modell.zuOeffnen else { return }
        modell.zuOeffnen = nil
        if let m = modell.liste.items.first(where: { $0.id == id }) { antippen(m) }
    }
}


/// Anfrage zum Mitverfolgen (`vreqs/{id}`) aus einer Mitteilung
struct AnfrageZiel: Identifiable, Hashable { let id: String }

/// Ziel einer Mitteilung zu Ort/Foto (Kommentar, Gefällt mir, Erwähnung, Antwort)
struct MitteilungOrt: Identifiable, Hashable {
    let reise: String
    let ort: String
    let foto: String?
    var id: String { reise + "/" + ort + "/" + (foto ?? "") }
}

/// Lädt die Reise und zeigt den Ort (OrtBlatt des Planer-Threads) bzw. das Foto in der Fotoansicht – wie `ntOpen`
/// (openJPop mit Foto). Ist der Ort/das Foto nicht mehr da: Hinweis statt leerer Seite.
struct MitteilungOrtAnsicht: View {
    let ziel: MitteilungOrt
    let uid: String
    let beobachter: Bool
    @State private var modell = ReiseModell()
    @Environment(\.dismiss) private var schliessen

    var body: some View {
        Group {
            if let r = modell.reise {
                if let o = r.orte[ziel.ort] {
                    let fotos = r.fotos(o.id)
                    if let f = ziel.foto, fotos.contains(f) {
                        FotoGalerie(reise: r.id, fotos: fotos, aktuell: f, modell: modell)
                    } else {
                        OrtBlatt(reise: r, ort: o, tag: r.tag(von: o.id) ?? "")
                    }
                } else {
                    weg("Dieser Ort ist nicht mehr in der Reise.")
                }
            } else if modell.verlassen || modell.fehler != nil {
                weg("Diese Reise ist nicht mehr verfügbar.")
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .environment(modell)
        .task(id: ziel.reise) {
            if FirebaseStart.an { modell.starten(id: ziel.reise, uid: uid, beobachter: beobachter) }
        }
    }

    private func weg(_ text: String) -> some View {
        NavigationStack {
            ContentUnavailableView(text, systemImage: "mappin.slash")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text)
                    }
                }
        }
    }
}
