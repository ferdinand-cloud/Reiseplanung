import SwiftUI
import UIKit
import Observation
import FirebaseFirestore
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (Einstieg aus Hauptseiten: EntdeckenSeite(uid:reisen:)).
// Wie die Web-App (06-kommentare-entdecken.js, Reels-Feed seit 27.10.2026): Beiträge abonnierter Freunde (`recs`, live),
// neueste öffentliche (`pub`) und Abos (`pub` abonnierter Creator). Nur lesen: Gefällt mir, Merken, Bewerten folgen,
// sobald die App schreiben darf. Beispiele kommen von Demo-Konten (pub.demo, „Beispielkonto“, 20.12.2026), lokale Web-Beispiele gibt es hier nicht.

@MainActor
@Observable
final class EntdeckenModell {
    private(set) var freunde: [String: [Beitrag]] = [:]
    private(set) var oeffentlich: [Beitrag] = []
    private(set) var abos: [Beitrag] = []
    /// `abos/{ich}`: `c` abonnierte Creator, `off` abbestellte Freunde
    private(set) var aboCreator: [String] = []
    private(set) var aboAus: Set<String> = []
    private(set) var oeffentlichBereit = false
    private(set) var fehler: String?

    @ObservationIgnored private var freundHorcher: [String: ListenerRegistration] = [:]
    @ObservationIgnored private var pubHorcher: [ListenerRegistration] = []
    @ObservationIgnored private var pubZellen: [String: [Beitrag]] = [:]
    @ObservationIgnored private var gebietSchluessel: String?
    @ObservationIgnored private var aboHorcher: ListenerRegistration?
    @ObservationIgnored private var aboDok: ListenerRegistration?
    @ObservationIgnored private var aboSchluessel = ""
    @ObservationIgnored private var ich = ""
    /// Beispiel-Beiträge für den Bildvergleich (Vorschau ohne Firebase), nil = normale App
    static var vorschau: [String: [Beitrag]]?
    /// gemeinsam mit der Suche (Empfehlungen der Freunde, renderGs → DC.items)
    /// eigene Fassung für die Beispielreise im Rundgang, damit sich ihre Daten nie mit dem Konto mischen (Beispielschutz)
    static var shared: EntdeckenModell { Beispielschutz.an ? beispiel : echt }
    private static let echt = EntdeckenModell()
    private static let beispiel = EntdeckenModell()

    init() {
        if let v = Self.vorschau { freunde = v; oeffentlichBereit = true }
    }

    /// Beispielreise im Rundgang: Empfehlungen der Beispiel-Freunde
    func beispielFuellen() {
        guard Beispielschutz.an, let v = Self.vorschau else { return }
        freunde = v
        oeffentlichBereit = true
    }

    func starten(ich: String) {
        guard FirebaseStart.an else { return }
        if self.ich != ich { stoppen() }
        self.ich = ich
        let db = Firestore.firestore()
        if aboDok == nil {
            aboDok = db.collection("abos").document(ich).addSnapshotListener { [weak self] d, f in
                MainActor.assumeIsolated {
                    guard f == nil else { return }   // Fehler: letzten Stand behalten
                    let v = d?.data() ?? [:]
                    self?.aboCreator = (v["c"] as? [String] ?? []).filter { !$0.isEmpty }
                    self?.aboAus = Set(v["off"] as? [String] ?? [])
                    self?.abosLaden()
                }
            }
        }
        if gebietSchluessel == nil { gebiet(nil) }
    }

    /// Herunterziehen (Web: Kreisel im Entdecken): öffentliche Empfehlungen neu abfragen
    func neuLaden(_ mitte: (Double, Double)?) async {
        gebietSchluessel = nil
        gebiet(mitte)
        try? await Task.sleep(for: .milliseconds(600))
    }

    /// Öffentliche Empfehlungen: rund um die gewählte Reise über 9 Geohash-Zellen, sonst die neuesten 100 (`pubLoad`)
    func gebiet(_ mitte: (Double, Double)?) {
        let zellen = mitte.map { EntdeckenListe.zellen($0.0, $0.1) } ?? []
        let k = zellen.isEmpty ? "neu" : zellen.joined(separator: ",")
        guard k != gebietSchluessel, FirebaseStart.an else { return }
        gebietSchluessel = k
        pubHorcher.forEach { $0.remove() }
        pubHorcher = []
        pubZellen = [:]
        oeffentlichBereit = false
        let col = Firestore.firestore().collection("pub")
        let abfragen: [(String, Query)] = zellen.isEmpty ? [("neu", col.order(by: "at", descending: true).limit(to: 100))]
            : zellen.map { ($0, col.whereField("gh", isGreaterThanOrEqualTo: $0).whereField("gh", isLessThan: $0 + "~").limit(to: 80)) }
        for (z, q) in abfragen {
            pubHorcher.append(q.addSnapshotListener { [weak self] s, f in
                MainActor.assumeIsolated {
                    guard let self, self.gebietSchluessel == k else { return }
                    if f != nil { self.fehler = "Öffentliche Empfehlungen konnten nicht geladen werden." }
                    self.pubZellen[z] = (s?.documents ?? []).compactMap(Self.ausPub)
                    guard self.pubZellen.count == abfragen.count else { return }
                    var gesehen: Set<String> = []
                    self.oeffentlich = self.pubZellen.values.flatMap { $0 }.filter { gesehen.insert("\($0.von)/\($0.id)").inserted }
                    self.oeffentlichBereit = true
                }
            })
        }
    }

    /// Freunde live beobachten (je Freund `recs/{uid}/items`, neueste 150), wie `dcLoad`
    func freundeSetzen(_ uids: [String]) {
        guard FirebaseStart.an else { return }
        let db = Firestore.firestore()
        for u in uids where freundHorcher[u] == nil {
            freundHorcher[u] = db.collection("recs").document(u).collection("items")
                .order(by: "at", descending: true).limit(to: 150)
                .addSnapshotListener { [weak self] q, _ in
                    MainActor.assumeIsolated {
                        // Fehler: letzten Stand behalten; noch keiner da → leer (sonst lädt die Seite endlos)
                        if q == nil, self?.freunde[u] != nil { return }
                        self?.freunde[u] = (q?.documents ?? []).map { Beitrag(id: $0.documentID, von: u, roh: JSONWert(beliebig: $0.data())) }
                    }
                }
        }
        for (u, h) in freundHorcher where !uids.contains(u) {
            h.remove()
            freundHorcher[u] = nil
            freunde[u] = nil
        }
        abosLaden()
    }

    /// pub der abonnierten Creator, mit denen man nicht befreundet ist (`abpLoad`, `in` höchstens 30)
    private func abosLaden() {
        let us = aboCreator.filter { freundHorcher[$0] == nil }.sorted()
        let k = us.joined(separator: ",")
        guard k != aboSchluessel else { return }
        aboSchluessel = k
        aboHorcher?.remove()
        aboHorcher = nil
        guard !us.isEmpty else { abos = []; return }
        aboHorcher = Firestore.firestore().collection("pub").whereField("by", in: Array(us.prefix(30))).limit(to: 150)
            .addSnapshotListener { [weak self] q, _ in
                MainActor.assumeIsolated {
                    guard let q else { return }
                    self?.abos = q.documents.compactMap(Self.ausPub)
                }
            }
    }

    private static func ausPub(_ d: QueryDocumentSnapshot) -> Beitrag? {
        let v = d.data()
        guard let by = v["by"] as? String, !by.isEmpty, d.documentID.hasPrefix(by + "_") else { return nil }
        return Beitrag(id: String(d.documentID.dropFirst(by.count + 1)), von: by, roh: JSONWert(beliebig: v))
    }

    var freundeGeladen: Bool { freundHorcher.keys.allSatisfy { freunde[$0] != nil } }

    func stoppen() {
        freundHorcher.values.forEach { $0.remove() }
        freundHorcher = [:]
        [aboHorcher, aboDok].forEach { $0?.remove() }
        pubHorcher.forEach { $0.remove() }
        pubHorcher = []; pubZellen = [:]; gebietSchluessel = nil
        aboHorcher = nil; aboDok = nil
        aboSchluessel = ""
        freunde = [:]; oeffentlich = []; abos = []
        aboCreator = []; aboAus = []; oeffentlichBereit = false; fehler = nil
    }
}

struct EntdeckenSeite: View {
    let uid: String
    let reisen: ReisenModell
    @State private var modell = EntdeckenModell.shared
    @AppStorage("entdecken.quelle") private var quelleRoh = EntdeckenListe.Quelle.alle.rawValue
    /// gewählte Reise (Vorschläge in deren Gebiet) oder leer = „Inspiration“ (ortsunabhängig), wie dcScope
    @AppStorage("entdecken.reise") private var reiseWahl = ""
    /// „Freunde nach Tipps fragen“ (askopen) → Blatt des Chat-Threads
    @State private var tippsOffen = false
    @State private var mitte: (Double, Double)?
    @State private var kategorien: Set<String> = []
    @State private var aktuell: String?
    @State private var meldung: Meldung?
    @State private var blockZiel: BlockZiel?
    /// Filterbereich von oben (Web `fbOpen`, 27-filterbereich.js): Suche, Reiter, Reise-Kacheln, Knöpfe, Darstellung
    @State private var bereichOffen = false
    /// Planer/Einstellungen/Reiseseite aus dem Filterbereich
    @State private var reiseZiel: EntdeckenReiseZiel?
    /// Vollbild wie Web `body.dcfull` (Ferdinand 09.12./20.12.2026): Griff, Stories und Leiste weg, das Reel randlos über den ganzen
    /// Bildschirm – man scrollt darin weiter von oben nach unten durch die Beiträge. Raus nur per × oben rechts, derselbe Beitrag bleibt stehen.
    @State private var vollbild = false
    /// Beitrag, auf dem Vollbild an/aus stehen bleiben muss. Eigener Zustand, weil `aktuell` (scrollPosition) während des
    /// Größenwechsels auf den vorigen Beitrag springt, der dann kurz oben steht (Ferdinand 20.12.2026, IMG_3577/IMG_3578)
    @State private var vollbildZiel: String?
    /// erneutes Antippen des Reiters (Web tbHome → pageTop): Reel zurück zum ersten Vorschlag
    @Environment(\.reiterNochmal) private var reiterNochmal
    private var sicherheit: Sicherheit { Sicherheit.shared }

    private var quelle: EntdeckenListe.Quelle { EntdeckenListe.Quelle(rawValue: quelleRoh) ?? .alle }
    private var kreis: Freundeskreis { FreundeModell.shared.kreis }

    private var liste: [Vorschlag] { listeMit(kategorien) }

    /// Kategorien, die es in der aktuellen Auswahl gibt (Web fbViewHTML: dcList(true) ohne Kategorie-Filter)
    private var vorhandeneKategorien: Set<String> { Set(listeMit([]).map(\.beitrag.kategorie)) }

    private func listeMit(_ kategorien: Set<String>) -> [Vorschlag] {
        let eigene = reisen.reisen.map(\.id)
        let fr = modell.freunde.values.flatMap { $0 }.filter { !EntdeckenListe.ausEigenerReise($0, reisen: eigene) }
        let aus = modell.aboAus
        return EntdeckenListe.liste(quelle: quelle, freunde: fr,
                                    oeffentlich: modell.oeffentlich.filter { !EntdeckenListe.ausEigenerReise($0, reisen: eigene) },
                                    abos: modell.abos,
                                    istFreund: { kreis.freunde.contains($0) },
                                    abonniert: { u in kreis.freunde.contains(u) ? !aus.contains(u) : modell.aboCreator.contains(u) },
                                    ich: uid, kategorien: kategorien)
            // Blockierte nie (Apple 1.2, wie dcShowFriend), Gemeldetes für mich ausgeblendet (wie rp-pubhide)
            .filter { !sicherheit.istBlockiert($0.beitrag.von) && !sicherheit.schonGemeldet(Self.meldung($0)) }
            // gewählte Reise: nur Vorschläge im Umkreis von 40 km (dcList)
            .filter { v in
                guard let m = mitte else { return true }
                guard let la = v.beitrag.roh["la"]?.alsBreite, let lo = v.beitrag.roh["lo"]?.alsLaenge else { return false }
                return EntdeckenListe.abstand(m, (la, lo)) < 40_000
            }
    }

    /// Meldung für einen öffentlichen Beitrag (`pub/{uid}_{id}`, wie dcReport) bzw. Person bei Freundes-Beiträgen
    static func meldung(_ v: Vorschlag) -> Meldung {
        let b = v.beitrag, name = ProfilLader.shared.name(b.von)
        return .beitrag(id: "\(b.von)_\(b.id)", von: b.von, name: name, text: b.name)
    }

    /// Stories von abonnierten Freunden und abonnierten Creatorn (`stPeople`)
    private var storyPersonen: [String] {
        (kreis.freunde.filter { !modell.aboAus.contains($0) } + modell.aboCreator.filter { !kreis.freunde.contains($0) })
            .filter { !sicherheit.istBlockiert($0) }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Aufbau wie die Web-App: Auswahl mittig oben, Stories, darunter das Reel bis zum unteren Rand
                if !vollbild {
                    auswahl
                    StoriesLeiste(ich: uid, personen: storyPersonen)
                    FreundePlanenLeiste(ich: uid).padding(.bottom, 4) // Teilen-Thread: „Freunde planen“ (anDcHTML)
                }
                GeometryReader { geo in
                    let l = liste
                    ZStack {
                        if l.isEmpty {
                            leer.frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else {
                            ScrollViewReader { proxy in
                                ScrollView(.vertical) {
                                    LazyVStack(spacing: 0) {
                                        ForEach(l) { v in
                                            VorschlagKarte(v: v, ich: uid, mitte: mitte, meldung: $meldung, blockZiel: $blockZiel,
                                                           vollbild: vollbild, umschalten: { an in vollbildSetzen(an, auf: v.id) })
                                                .frame(width: geo.size.width, height: geo.size.height)
                                                .id(v.id)
                                        }
                                    }
                                    .scrollTargetLayout()
                                }
                                .scrollGrundAus()
                                .scrollTargetBehavior(.paging)
                                .scrollPosition(id: $aktuell, anchor: .top)
                                .refreshable { await modell.neuLaden(mitte) }
                                .scrollIndicators(.hidden)
                                .leisteScrollen()
                                // Ein seitenweise einrastendes ScrollView behält beim Ändern seiner Höhe (Vollbild an/aus) den alten
                                // Versatz in Punkten – bei neuer Seitenhöhe steht es dann zwischen zwei Beiträgen (Apple-Foren, iOS 26/27:
                                // „Paged ScrollView loses page alignment when resized“; IMG_3577/IMG_3578: × mitten im Bild, Foto oben
                                // abgeschnitten). Darum auf den gemerkten Beitrag zurück: sofort, nach dem nächsten Layout und kurz danach
                                // noch einmal, immer ohne Bewegung (ein sofortiges scrollTo allein kam vor dem Neu-Layout und wirkte nicht).
                                .onChange(of: geo.size.height) {
                                    guard let a = vollbildZiel ?? aktuell else { return }
                                    let hin = {
                                        var t = Transaction(); t.disablesAnimations = true
                                        withTransaction(t) { proxy.scrollTo(a, anchor: .top); aktuell = a }
                                    }
                                    hin()
                                    DispatchQueue.main.async {
                                        hin()
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { hin(); vollbildZiel = nil }
                                    }
                                }
                            }
                        }
                    }
                }
                // Übergang oben (Ferdinand 20.12.2026, Entwurf B, wie Web v1187): kein Verlauf mehr – das Reel ist eine Karte mit
                // runden oberen Ecken (28), links/rechts 8 eingerückt, klare Kante mit feinem Schatten, unten bis zum Rand.
                // Im Vollbild randlos über den ganzen Bildschirm (Web `body.dcfull #dcView .dc-feed{margin:0;border-radius:0}`).
                .clipShape(UnevenRoundedRectangle(topLeadingRadius: vollbild ? 0 : 28, topTrailingRadius: vollbild ? 0 : 28, style: .continuous))
                .shadow(color: .black.opacity(liste.isEmpty || vollbild ? 0 : 0.1), radius: 10, y: -3)
                .padding(.horizontal, vollbild ? 0 : 8).padding(.top, vollbild ? 0 : 8)
                .ignoresSafeArea(edges: vollbild ? .all : .bottom)
            }
            .background(vollbild ? Color.black : Color.clear)
            .toolbar(vollbild ? .hidden : .automatic, for: .tabBar)
            .toolbar(.hidden, for: .navigationBar)
            .overlay(alignment: .top) {
                if bereichOffen {
                    // Web: Bereich von oben, dahinter abgedunkelt; Tipp daneben schließt
                    Color.black.opacity(0.25).ignoresSafeArea()
                        .onTapGesture { zu() }
                        .transition(.opacity)
                        .accessibilityHidden(true)
                }
            }
            .overlay(alignment: .top) {
                if bereichOffen {
                    EntdeckenFilterBereich(uid: uid, reisen: reisen.reisen, wo: wo, reiseWahl: $reiseWahl, quelleRoh: $quelleRoh,
                                           kategorien: $kategorien, vorhanden: vorhandeneKategorien,
                                           oeffnen: { z in zu(); reiseZiel = z }, schliessen: zu)
                        // ganz hinausfahren: `.move` schiebt nur um die eigene Höhe, der Grund reicht aber bis unter die
                        // Statusleiste und wirft einen Schatten – der Rest blieb oben stehen und verschwand erst dann (Ferdinand 17.12.)
                        .transition(AnyTransition.move(edge: .top).combined(with: .offset(y: -EntdeckenFilterBereich.ueberstand)))
                }
            }
            .navigationDestination(item: $reiseZiel) { z in
                if let w = z.weg { EntdeckenReiseWegSeite(kopf: z.kopf, weg: w, uid: uid) } else { ReiseAnsicht(kopf: z.kopf, uid: uid) }
            }
            .meldenAblauf($meldung)
            .blockierenFrage($blockZiel)
            .profilZiele(uid: uid)
        }
        .task(id: uid) {
            FreundeModell.shared.starten(uid: uid)
            Sicherheit.shared.starten(uid: uid)
            modell.starten(ich: uid)
            ZieleModell.shared.starten(uid: uid)   // Ziele in der Auswahl „Wo“ (wie zielIds)
        }
        .onChange(of: reiterNochmal) {
            guard let erster = liste.first?.id, aktuell != erster else { return }
            withAnimation(Bewegung.ruhig) { aktuell = erster }
        }
        .onChange(of: kreis.freunde, initial: true) {
            modell.freundeSetzen(kreis.freunde)
        }
        .task(id: "\(reiseWahl)|\(gebietsReisen.count)") {
            // Gebiet der gewählten Reise (Mitte wie tripCenter); ohne Ort oder bei „Inspiration“ ortsunabhängig
            guard !reiseWahl.isEmpty, gebietsReisen.contains(where: { $0.id == reiseWahl }) else {
                mitte = nil; modell.gebiet(nil); return
            }
            let m = await HighlightErstellen.reiseLesen(reiseWahl).flatMap(EntdeckenListe.reiseMitte)
            mitte = m
            modell.gebiet(m)
        }
    }

    private func zu() { withAnimation(Bewegung.bereich) { bereichOffen = false } }

    /// Vollbild an/aus wie Web `dcFs`; derselbe Beitrag bleibt stehen (onChange der Höhe).
    /// Ohne Gleiten: Würde die Höhe animiert, wüchse jede Seite des einrastenden ScrollViews mit, der Versatz aber nicht –
    /// der Beitrag rutschte sichtbar zwischen zwei Seiten (Ferdinand 20.12.2026, IMG_3577/IMG_3578). Darum ein Wechsel ohne Bewegung.
    private func vollbildSetzen(_ an: Bool, auf id: String) {
        guard an != vollbild else { return }
        if an { bereichOffen = false }
        vollbildZiel = id
        var t = Transaction(); t.disablesAnimations = true
        withTransaction(t) { vollbild = an }
    }

    /// Griff oben mittig wie Web `fbGripHTML` (Name der Auswahl klein); im iPhone als „Leiser Titel“
    /// (Ferdinand 13.12. 21:03, Vorschlag D). Tipp öffnet den Filterbereich von oben wie die Web-App (Ferdinand 16.12.).
    private var auswahl: some View {
        Button {
            withAnimation(Bewegung.bereich) { bereichOffen = true }
        } label: {
            HStack(spacing: 5) {
                Text(quelleName).font(.system(size: 16, weight: .semibold)).foregroundStyle(Farbe.text).lineLimit(1)
                Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold)).foregroundStyle(Farbe.leise)
            }
            .padding(.horizontal, 12).padding(.vertical, 7)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .accessibilityLabel("Auswahl: \(quelleName)")
    }

    /// Eintrag der Auswahl „Wo“ (Reise oder Ziel)
    struct WoEintrag: Identifiable, Hashable { let id: String; let name: String; var unter: String = "" }

    /// Gruppen wie scopeNow/scopePast/scopeObs/zielIds der Web-App
    var wo: (jetzt: [WoEintrag], ziele: [WoEintrag], vergangen: [WoEintrag], beobachtet: [WoEintrag]) {
        let heute = heuteSchluessel()
        let alle = reisen.reisen.filter { !$0.geloescht && !$0.archiviert }
        let e = { (r: ReiseKopf) in WoEintrag(id: r.id, name: r.name.isEmpty ? "Reise" : r.name, unter: Zeitraum.text(start: r.start, ende: r.ende) ?? "") }
        let eigen = alle.filter { !$0.istBeobachter(uid) }
        let jetzt = eigen.filter { $0.status(heute: heute) != .vorbei }
            .sorted { ($0.status(heute: heute) == .jetzt ? 0 : 1, $0.start) < ($1.status(heute: heute) == .jetzt ? 0 : 1, $1.start) }
        let vorbei = eigen.filter { $0.status(heute: heute) == .vorbei }.sorted { $0.ende > $1.ende }
        let beob = alle.filter { $0.istBeobachter(uid) }.sorted { $0.start > $1.start }
        let ziele = ZieleModell.shared.ziele.map { WoEintrag(id: $0.id, name: $0.name.isEmpty ? "Ziel" : $0.name, unter: "\($0.orte.count) gemerkt") }
        return (jetzt.map(e), ziele, vorbei.map(e), beob.map(e))
    }

    private var gebietsReisen: [WoEintrag] {
        let w = wo
        return w.jetzt + w.ziele + w.vergangen + w.beobachtet
    }

    private var quelleName: String {
        let q: String
        switch quelle {
        case .alle: q = "Alle"
        case .freunde: q = "Freunde"
        case .abos: q = "Abos"
        }
        let ort = gebietsReisen.first { $0.id == reiseWahl }?.name ?? "Inspiration"
        let a = quelle == .alle ? ort : "\(ort) · \(q)"
        return kategorien.isEmpty ? a : "\(a) · \(kategorien.count == 1 ? Kategorie.name(kategorien.first!) : "\(kategorien.count) Kategorien")"
    }

    @ViewBuilder private var leer: some View {
        let laedt = !modell.oeffentlichBereit || !FreundeModell.shared.bereit || !modell.freundeGeladen
        VStack(spacing: 14) {
            if laedt {
                LadeUmriss(zeilen: 2).frame(width: 240)
            } else {
                Image(systemName: "safari").font(.system(size: 34, weight: .light)).foregroundStyle(Farbe.leise)
                Text(leerText).font(.system(size: 15)).foregroundStyle(Farbe.text).multilineTextAlignment(.center)
                if !kategorien.isEmpty {
                    Button("Alle Kategorien") { kategorien = [] }.buttonStyle(.glass)
                } else if let r = gebietsReisen.first(where: { $0.id == reiseWahl }) {
                    // wie die Web-App bei leerer Reise: Inspiration und „Freunde nach Tipps fragen“
                    Button("Inspiration") { reiseWahl = "" }.buttonStyle(.glass)
                    Button { tippsOffen = true } label: { Label("Freunde nach Tipps fragen", systemImage: "bubble.left.and.text.bubble.right") }
                        .buttonStyle(.glass)
                        .sheet(isPresented: $tippsOffen) { TippsHolenBlatt(name: r.name) }
                }
                if let f = modell.fehler { Text(f).font(.system(size: 13)).foregroundStyle(Farbe.leise) }
            }
        }
        .padding(32)
    }

    private var leerText: String {
        if !kategorien.isEmpty { return "Keine Vorschläge in diesen Kategorien." }
        switch quelle {
        case .abos: return "Noch keine Abos. Abonnierst du Creator, erscheinen ihre öffentlichen Beiträge hier."
        case .freunde: return kreis.freunde.isEmpty ? "Noch keine Freunde. Sind Freunde da, erscheinen ihre veröffentlichten Orte hier." : "Deine Freunde haben noch nichts veröffentlicht."
        case .alle:
            if let r = gebietsReisen.first(where: { $0.id == reiseWahl }) {
                return "Für „\(r.name)“ gibt es noch keine Vorschläge. Schau unter „Inspiration“."
            }
            return "Noch keine Vorschläge."
        }
    }
}

/// Ein Vorschlag als Reel wie `.dc-reel`: Fotos zum Wischen, oben rechts Zähler + Vollbild, rechts Gefällt mir · Merken ·
/// Bewertungen · Mehr, unten links Person, Ort, Kategorie, Ø-Bewertung, Notiz und „empfehlen das“
struct VorschlagKarte: View {
    let v: Vorschlag
    let ich: String
    /// Mitte der gewählten Reise (für „3,0 km vom Reiseziel“ wie dcInfoHTML), nil bei Inspiration
    var mitte: (Double, Double)? = nil
    @Binding var meldung: Meldung?
    @Binding var blockZiel: BlockZiel?
    /// Vollbild der Seite (Web `body.dcfull`): oben rechts × statt der zwei Pfeile, Text/Knöpfe über dem Home-Balken statt über der Leiste
    var vollbild = false
    /// Vollbild an/aus: zwei Pfeile, Tipp aufs Foto (im kleinen Modus) und × (Ferdinand 20.12.2026)
    var umschalten: (Bool) -> Void = { _ in }
    @State private var foto = 0
    @State private var auf = false
    @State private var bewertungen = false
    @State private var chatSenden = false
    private var spots: SpotModell { .shared }

    var body: some View {
        let b = v.beitrag
        let fotos = b.fotos.map { FotoQuelle.daten($0) }
        ZStack(alignment: .bottom) {
            if fotos.isEmpty {
                LinearGradient(colors: [Farbe.akzent.opacity(0.55), Farbe.akzent.opacity(0.25)], startPoint: .top, endPoint: .bottom)
                    .overlay(Image(systemName: Kategorie.symbol(b.kategorie)).font(.system(size: 64, weight: .ultraLight)).foregroundStyle(.white.opacity(0.85)))
                    .contentShape(.rect)
                    .onTapGesture { if !vollbild { umschalten(true) } }
            } else {
                TabView(selection: $foto) {
                    ForEach(Array(fotos.enumerated()), id: \.offset) { i, q in
                        Color.black.overlay(FotoFlaeche(quelle: q, kante: nil)).clipped()
                            .contentShape(.rect)
                            .onTapGesture(count: 2) { if !spots.stand(b).ich { spots.liken(b) } }
                            // ein Tipp im kleinen Modus öffnet das Vollbild (Ferdinand 20.12.2026); im Vollbild bleibt er ohne Wirkung
                            .onTapGesture { if !vollbild { umschalten(true) } }
                            .tag(i)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }
            LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .center, endPoint: .bottom)
                .allowsHitTesting(false)
            HStack(alignment: .bottom, spacing: 10) {
                info(b).frame(maxWidth: .infinity, alignment: .leading)
                seite(b)
            }
            .padding(.leading, 16).padding(.trailing, 8)
            .padding(.bottom, vollbild ? Self.rand.unten + 16 : 100)   // über der Leiste unten, im Vollbild über dem Home-Balken
        }
        .overlay(alignment: .topTrailing) {
            HStack(spacing: 8) {
                if fotos.count > 1 {
                    Text("\(foto + 1)/\(fotos.count)").font(.system(size: 12, weight: .semibold)).monospacedDigit()
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(.black.opacity(0.35), in: .capsule)
                        .contentTransition(.numericText())
                        .animation(Bewegung.ruhig, value: foto)
                }
                // Vollbild (Ferdinand 20.12.2026): zwei diagonale Pfeile; im Vollbild ein größeres × (44 pt) zum Schließen.
                // Früher öffnete der Knopf die Foto-Galerie eines einzelnen Beitrags – darin ließ sich nicht weiterscrollen.
                Button { umschalten(!vollbild) } label: {
                    Image(systemName: vollbild ? "xmark" : "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: vollbild ? 17 : 13, weight: vollbild ? .semibold : .medium))
                        .frame(width: vollbild ? 44 : 34, height: vollbild ? 44 : 34)
                        .contentShape(Circle())   // ganzer Kreis antippbar (im GitHub-Simulator war der Knopf sonst nur so groß wie das ×, 20.12.2026)
                        .glassEffect(.regular.tint(.black.opacity(0.15)).interactive(), in: .circle)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(vollbild ? "Vollbild schließen" : "Vollbild")
                .accessibilityIdentifier("entdecken.vollbild")
                // eigene Identität je Zustand: ohne Animation behielt der Bedienungshilfen-Rahmen nach dem Wechsel die alte
                // Größe 34 pt, obwohl das × 44 pt groß gezeichnet war (Mac-Prüflauf 20.12.2026, FALLEN 6)
                .id(vollbild)
            }
            .foregroundStyle(.white)
            // in der Kartenecke; im Vollbild unter der Statusleiste (Web `top: safe-area + 6px; right: 10px`)
            .padding(.top, vollbild ? Self.rand.oben + 6 : 14).padding(.trailing, vollbild ? 10 : 14)
        }
        .clipped()
        .task(id: v.id) { spots.laden(b) }
        .sheet(isPresented: $bewertungen) {
            BewertungenBlatt(v: v).bereich()
        }
        .sheet(isPresented: $chatSenden) { Group {
            AnChatSenden(uid: ich, nachricht: ["place": ChatTeilen.ort(name: b.name, kategorie: b.kategorie, breite: b.breite ?? 0, laenge: b.laenge ?? 0,
                                                                      adresse: b.adresse ?? "", reise: b.reise, bewertung: b.bewertung)],
                         vorschau: b.name)
        }.blattGrund() }
    }

    /// Statusleiste und Home-Balken des Fensters (im Vollbild liegt das Reel darunter, `ignoresSafeArea`)
    static var rand: (oben: CGFloat, unten: CGFloat) {
        guard let w = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first else { return (59, 34) }
        return (w.safeAreaInsets.top, w.safeAreaInsets.bottom)
    }

    /// rechte Spalte wie `dcSideHTML`
    private func seite(_ b: Beitrag) -> some View {
        let s = spots.stand(b)
        let kom = Self.kommentarZahl(v)
        return VStack(spacing: 16) {
            Button { spots.liken(b) } label: {
                SeitenSymbol(symbol: s.ich ? "heart.fill" : "heart", zahl: SpotModell.zahl(s.likes), an: s.ich)
            }
            .sensoryFeedback(.impact(weight: .light), trigger: s.ich)
            .accessibilityLabel(s.ich ? "Gefällt mir nicht mehr" : "Gefällt mir")
            if b.hatLage {
                MerkenKnopf(ort: Self.merkEintrag(b)) {
                    SeitenSymbol(symbol: s.ichGemerkt ? "bookmark.fill" : "bookmark", zahl: SpotModell.zahl(s.adds), an: false)
                }
                .simultaneousGesture(TapGesture().onEnded { spots.gemerkt(b) })
                .accessibilityLabel("Merken")
            }
            Button { bewertungen = true } label: {
                SeitenSymbol(symbol: "bubble.left", zahl: kom > 0 ? SpotModell.zahl(kom) : "", an: false)
            }
            .accessibilityLabel("Bewertungen und Kommentare")
            Menu {
                if !FreundeModell.shared.kreis.freunde.isEmpty {
                    Button("Im Chat schicken", systemImage: "paperplane") { chatSenden = true }
                }
                if b.von != ich {
                    if v.oeffentlich {
                        Button("Beitrag melden", systemImage: "flag") { meldung = EntdeckenSeite.meldung(v) }
                    }
                    let name = ProfilLader.shared.name(b.von)
                    Button("\(name) blockieren", systemImage: "hand.raised", role: .destructive) {
                        blockZiel = BlockZiel(uid: b.von, name: name)
                    }
                }
            } label: {
                SeitenSymbol(symbol: "ellipsis", zahl: nil, an: false)
            }
            .accessibilityLabel("Mehr")
        }
        .buttonStyle(.plain)
    }

    /// Infos unten links wie `dcInfoHTML`
    private func info(_ b: Beitrag) -> some View {
        let name = ProfilLader.shared.name(b.von)
        let schnitt = Bewertung.durchschnitt(([b] + v.auch).map(\.bewertung))
        let auch = v.auch.isEmpty ? "" : "\(v.auch.count + 1) empfehlen das · auch \(v.auch.map { "@" + ProfilLader.shared.name($0.von) }.joined(separator: ", "))"
        return VStack(alignment: .leading, spacing: 7) {
            // „Nur Schrift“ (Ferdinand 20.12.2026, Entwurf 1, wie Web v1188): auf dem Foto liegt nur Schrift – keine Kapseln,
            // Schilder oder Symbolkästchen. Großer Ortsname, eine Zeile Bewertung · Art · Adresse, Text, Person klein darunter.
            NavigationLink(value: b) {
                Text(b.name.isEmpty ? "Ort" : b.name).font(.system(size: 26, weight: .semibold)).lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            let sub = [Kategorie.name(b.kategorie), b.adresse ?? "", Self.abstandText(b, mitte: mitte)].filter { !$0.isEmpty }.joined(separator: " · ")
            HStack(spacing: 0) {
                if let a = schnitt, let r = Bewertung.name(a.code) {
                    Button { bewertungen = true } label: {
                        (Text(r).fontWeight(.semibold) + Text(a.anzahl > 1 ? " (\(a.anzahl))" : "").foregroundStyle(.white.opacity(0.85)))
                            .fixedSize()
                            .padding(.vertical, 6).contentShape(.rect)
                    }
                    .accessibilityLabel("Bewertung \(r)" + (a.anzahl > 1 ? ", \(a.anzahl) Bewertungen" : ""))
                    if !sub.isEmpty { Text(" · ") }
                }
                if !sub.isEmpty { Text(sub).lineLimit(1) }
            }
            .font(.system(size: 14))
            .padding(.vertical, schnitt == nil ? 0 : -6)   // Tippfläche der Bewertung größer als die Zeile
            // Text wie dcTxtHTML: eingeklappt Notiz + „empfehlen das“ in höchstens 2 Zeilen; aufgeklappt zusätzlich Kommentare
            // und Notizen der anderen. „mehr anzeigen“/„weniger anzeigen“ wie .dc-more (sichtbar, wenn es mehr gibt).
            if b.notiz != nil || !auch.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    if let n = b.notiz { Text("„\(n)“") }
                    if auf { Self.kommentare(b) }
                    if !auch.isEmpty { Label(auch, systemImage: "person.2").font(.system(size: 12.5, weight: .medium)) }
                    if auf {
                        ForEach(v.auch.filter { $0.notiz != nil || !($0.roh["cm"]?.liste ?? []).isEmpty }, id: \.id) { a in
                            let wer = ProfilLader.shared.name(a.von)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 5) {
                                    Text("@\(wer.isEmpty ? "Freund" : wer)").bold()
                                    if let r = Bewertung.name(a.bewertung) {
                                        Text(r).foregroundStyle(Color(hex: Bewertung.farbe(a.bewertung) ?? 0xFFFFFF))
                                    }
                                    if let n = a.notiz { Text("„\(n)“") }
                                }
                                Self.kommentare(a)
                            }
                            .font(.system(size: 13.5))
                        }
                    }
                }
                .font(.system(size: 14))
                .lineLimit(auf ? nil : 2)
                .onTapGesture { withAnimation(Bewegung.ruhig) { auf.toggle() } }
            }
            if auf || Self.hatMehr(v) {
                Button(auf ? "weniger anzeigen" : "mehr anzeigen") { withAnimation(Bewegung.ruhig) { auf.toggle() } }
                    .font(.system(size: 13, weight: .semibold))
                    .opacity(0.9)
            }
            NavigationLink(value: ProfilZiel(uid: b.von)) {
                HStack(spacing: 7) {
                    ProfilBild(uid: b.von, groesse: 22)
                    Text("@\(name.isEmpty ? "Freund" : name)").font(.system(size: 13.5, weight: .semibold)).fixedSize()
                    // „Beispielkonto“ als Text statt gelbem Schild
                    Text(([b.demo ? "Beispielkonto" : "", v.oeffentlich ? "öffentlich" : "Freund", b.reise, Self.monat(b.um)].filter { !$0.isEmpty }
                          + (b.highlight ? ["★"] : [])).joined(separator: " · "))
                        .font(.system(size: 12.5)).opacity(0.85).lineLimit(1)
                }
            }
            .padding(.top, 4)
            // Urheber · Lizenz der Fotos (Web .dc-cr, Demo-Konten mit Wikimedia-Fotos)
            if !b.fotoNachweis.isEmpty {
                Text(b.fotoNachweis.joined(separator: " / ")).font(.system(size: 10.5)).opacity(0.72).lineLimit(2)
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.35), radius: 6, y: 1)
    }

    /// „3,0 km vom Reiseziel“ wie dcInfoHTML (nur bei gewählter Reise und mehr als 2 km Abstand zur Mitte)
    static func abstandText(_ b: Beitrag, mitte: (Double, Double)?) -> String {
        guard let m = mitte, let la = b.breite, let lo = b.laenge else { return "" }
        let d = EntdeckenListe.abstand(m, (la, lo))
        return d > 2000 ? Geo.text(d) + " vom Reiseziel" : ""
    }

    /// wie `dcLong`: es gibt Kommentare oder Notizen/Kommentare der anderen → „mehr anzeigen“ zeigen
    static func hatMehr(_ v: Vorschlag) -> Bool {
        !(v.beitrag.roh["cm"]?.liste ?? []).isEmpty || v.auch.contains { $0.notiz != nil || !($0.roh["cm"]?.liste ?? []).isEmpty }
    }

    /// Kommentare eines Beitrags wie recCmHTML (Sprechblase, @Name, Text)
    @ViewBuilder static func kommentare(_ b: Beitrag) -> some View {
        ForEach(Array((b.roh["cm"]?.liste ?? []).enumerated()), id: \.offset) { _, c in
            let wer = c["name"]?.text ?? ""
            Text("\(Image(systemName: "bubble.left")) \(Text(wer.isEmpty ? "" : "@\(wer) ").bold())\(c["text"]?.text ?? "")")
                .font(.system(size: 13.5))
        }
    }

    /// Zähler am Sprechblasen-Knopf wie `dcCmN`/`dcRevs`: Notizen + Kommentare, sonst mehrere Bewertungen
    static func kommentarZahl(_ v: Vorschlag) -> Int {
        let alle = [v.beitrag] + v.auch
        let n = alle.count
        let cm = alle.reduce(0) { $0 + ($1.notiz == nil ? 0 : 1) + ($1.roh["cm"]?.liste?.count ?? 0) }
        return n + cm > 1 || cm > 0 ? max(n, cm) : 0
    }

    /// `dcQ`: Eintrag zum Merken mit Herkunft „Empfehlung von @…“
    static func merkEintrag(_ b: Beitrag) -> JSONWert {
        let name = ProfilLader.shared.name(b.von)
        let wer = name.isEmpty ? "Freund" : name
        return .objekt([
            "n": .text(b.name), "c": .text(b.kategorie), "la": .zahl(b.breite ?? 0), "lo": .zahl(b.laenge ?? 0),
            "addr": .text(b.adresse ?? ""),
            "note": .text("Empfehlung von @\(wer)" + (b.notiz.map { ": " + String($0.prefix(200)) } ?? "")),
            "rec": .objekt(["by": .text(b.von), "name": .text(name)]),
        ])
    }

    static func monat(_ ms: Double) -> String {
        guard ms > 0 else { return "" }
        return Date(timeIntervalSince1970: ms / 1000).formatted(.dateTime.month(.abbreviated).year().locale(Locale(identifier: "de_DE")))
    }
}
