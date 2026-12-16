import SwiftUI
import Observation
import FirebaseFirestore
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (Einstieg aus Hauptseiten: EntdeckenSeite(uid:reisen:)).
// Wie die Web-App (06-kommentare-entdecken.js, Reels-Feed seit 27.10.2026): Beiträge abonnierter Freunde (`recs`, live),
// neueste öffentliche (`pub`) und Abos (`pub` abonnierter Creator). Nur lesen: Gefällt mir, Merken, Bewerten folgen,
// sobald die App schreiben darf. Beispiel-Vorschläge der Web-App gibt es hier nicht (nur lokal dort).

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
    static let shared = EntdeckenModell()

    init() {
        if let v = Self.vorschau { freunde = v; oeffentlichBereit = true }
    }

    func starten(ich: String) {
        guard FirebaseStart.an else { return }
        if self.ich != ich { stoppen() }
        self.ich = ich
        let db = Firestore.firestore()
        if aboDok == nil {
            aboDok = db.collection("abos").document(ich).addSnapshotListener { [weak self] d, _ in
                MainActor.assumeIsolated {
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
                    self?.abos = (q?.documents ?? []).compactMap(Self.ausPub)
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
    /// Bereich „Ziele“ / „Vergangene Reisen“ / „Beobachtete Reisen“ mit Suche (Web scopePop)
    @State private var woBlatt: WoBlattInhalt?
    /// erneutes Antippen des Reiters (Web tbHome → pageTop): Reel zurück zum ersten Vorschlag
    @Environment(\.reiterNochmal) private var reiterNochmal
    private var sicherheit: Sicherheit { Sicherheit.shared }

    private var quelle: EntdeckenListe.Quelle { EntdeckenListe.Quelle(rawValue: quelleRoh) ?? .alle }
    private var kreis: Freundeskreis { FreundeModell.shared.kreis }

    private var liste: [Vorschlag] {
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
                guard let la = v.beitrag.roh["la"]?.zahl, let lo = v.beitrag.roh["lo"]?.zahl else { return false }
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
                auswahl
                StoriesLeiste(ich: uid, personen: storyPersonen)
                FreundePlanenLeiste(ich: uid).padding(.bottom, 4) // Teilen-Thread: „Freunde planen“ (anDcHTML)
                GeometryReader { geo in
                    let l = liste
                    ZStack {
                        if l.isEmpty {
                            leer.frame(maxWidth: .infinity, maxHeight: .infinity)
                        } else {
                            ScrollView(.vertical) {
                                LazyVStack(spacing: 0) {
                                    ForEach(l) { v in
                                        VorschlagKarte(v: v, ich: uid, mitte: mitte, meldung: $meldung, blockZiel: $blockZiel)
                                            .frame(width: geo.size.width, height: geo.size.height)
                                            .id(v.id)
                                    }
                                }
                                .scrollTargetLayout()
                            }
                            .scrollTargetBehavior(.paging)
                            .scrollPosition(id: $aktuell)
                            .refreshable { await modell.neuLaden(mitte) }
                            .scrollIndicators(.hidden)
                            .leisteScrollen()
                        }
                    }
                }
                // Reel läuft oben weich in den hellen Kopf über (wie .dc-feed mit Verlauf)
                .overlay(alignment: .top) {
                    LinearGradient(colors: [Color(uiColor: .systemBackground), Color(uiColor: .systemBackground).opacity(0)],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: 36).allowsHitTesting(false)
                }
                .ignoresSafeArea(edges: .bottom)
            }
            .toolbar(.hidden, for: .navigationBar)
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
        .sheet(item: $woBlatt) { b in
            WoAuswahlBlatt(inhalt: b, gewaehlt: reiseWahl) { id in reiseWahl = id }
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

    /// Auswahl oben mittig wie `dcScope`-Knopf der Web-App: Reise/„Inspiration“, Quelle, Kategorien
    private var auswahl: some View {
        Menu {
            // wie scopeBtns("dc") der Web-App: Inspiration, laufende/kommende Reisen direkt,
            // Ziele · Vergangene Reisen · Beobachtete Reisen je als eigene Auswahl
            Picker("Wo", selection: $reiseWahl) {
                Label("Inspiration", systemImage: "sparkles").tag("")
                ForEach(wo.jetzt) { r in Text(r.name).tag(r.id) }
            }
            woGruppe("Ziele", symbol: "mappin.and.ellipse", wo.ziele)
            woGruppe("Vergangene Reisen", symbol: "suitcase", wo.vergangen)
            woGruppe("Beobachtete Reisen", symbol: "eye", wo.beobachtet)
            Picker("Quelle", selection: $quelleRoh) {
                Text("Alle").tag(EntdeckenListe.Quelle.alle.rawValue)
                Text("Freunde").tag(EntdeckenListe.Quelle.freunde.rawValue)
                Text("Abos").tag(EntdeckenListe.Quelle.abos.rawValue)
            }
            Section("Kategorien") {
                Button { kategorien = [] } label: {
                    if kategorien.isEmpty { Label("Alle Kategorien", systemImage: "checkmark") } else { Text("Alle Kategorien") }
                }
                ForEach(Kategorie.alle.indices, id: \.self) { i in
                    let k = Kategorie.alle[i]
                    Button {
                        if kategorien.contains(k.0) { kategorien.remove(k.0) } else { kategorien.insert(k.0) }
                    } label: {
                        Label(k.1, systemImage: kategorien.contains(k.0) ? "checkmark" : Kategorie.symbol(k.0))
                    }
                }
            }
        } label: {
            // „Leiser Titel“ (Ferdinand 13.12. 21:03, Vorschlag D): wie Titelmenüs in Apple-Apps, ohne Kapsel
            HStack(spacing: 5) {
                Text(quelleName).font(.system(size: 16, weight: .semibold)).foregroundStyle(Farbe.text).lineLimit(1)
                Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold)).foregroundStyle(Farbe.leise)
            }
            .padding(.horizontal, 12).padding(.vertical, 7)
            .contentShape(.rect)
        }
        .frame(maxWidth: .infinity)
        .accessibilityLabel("Auswahl: \(quelleName)")
    }

    /// Eintrag der Auswahl „Wo“ (Reise oder Ziel)
    struct WoEintrag: Identifiable, Hashable { let id: String; let name: String; var unter: String = "" }

    /// Gruppen wie scopeNow/scopePast/scopeObs/zielIds der Web-App
    private var wo: (jetzt: [WoEintrag], ziele: [WoEintrag], vergangen: [WoEintrag], beobachtet: [WoEintrag]) {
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

    /// Knopf je Gruppe wie scopeBtns: öffnet einen Bereich von unten mit Suche (Web scopePop; Ferdinand 16.12. 14:48);
    /// rechts die gewählte Reise der Gruppe (wie .sc-cur) oder die Anzahl
    @ViewBuilder private func woGruppe(_ titel: String, symbol: String, _ liste: [WoEintrag]) -> some View {
        if !liste.isEmpty {
            Button {
                woBlatt = WoBlattInhalt(titel: titel, symbol: symbol, liste: liste)
            } label: {
                Label(titel, systemImage: symbol)
                if let g = liste.first(where: { $0.id == reiseWahl }) { Text(g.name) } else { Text("\(liste.count)") }
            }
        }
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
private struct VorschlagKarte: View {
    let v: Vorschlag
    let ich: String
    /// Mitte der gewählten Reise (für „3,0 km vom Reiseziel“ wie dcInfoHTML), nil bei Inspiration
    var mitte: (Double, Double)? = nil
    @Binding var meldung: Meldung?
    @Binding var blockZiel: BlockZiel?
    @State private var foto = 0
    @State private var auf = false
    @State private var galerie: FotoQuelle?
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
            } else {
                TabView(selection: $foto) {
                    ForEach(Array(fotos.enumerated()), id: \.offset) { i, q in
                        Color.black.overlay(FotoFlaeche(quelle: q, kante: nil)).clipped()
                            .contentShape(.rect)
                            .onTapGesture(count: 2) { if !spots.stand(b).ich { spots.liken(b) } }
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
            .padding(.bottom, 100)   // über der Leiste unten
        }
        .overlay(alignment: .topTrailing) {
            if !fotos.isEmpty {
                HStack(spacing: 8) {
                    if fotos.count > 1 {
                        Text("\(foto + 1)/\(fotos.count)").font(.system(size: 12, weight: .semibold)).monospacedDigit()
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(.black.opacity(0.35), in: .capsule)
                            .contentTransition(.numericText())
                            .animation(Bewegung.ruhig, value: foto)
                    }
                    Button { galerie = fotos[min(foto, fotos.count - 1)] } label: {
                        Image(systemName: "viewfinder").font(.system(size: 13, weight: .medium))
                            .frame(width: 34, height: 34)
                            .glassEffect(.regular.tint(.black.opacity(0.15)).interactive(), in: .circle)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Vollbild")
                }
                .foregroundStyle(.white)
                .padding(.top, 44).padding(.trailing, 12)
            }
        }
        .clipped()
        .task(id: v.id) { spots.laden(b) }
        .fullScreenCover(item: $galerie) { start in
            FotoGalerie(fotos: fotos, aktuell: start,
                        texte: Dictionary(fotos.map { ($0, FotoText(ort: b.name, text: b.notiz, person: b.von)) }, uniquingKeysWith: { a, _ in a }))
        }
        .sheet(isPresented: $bewertungen) {
            BewertungenBlatt(v: v).bereich()
        }
        .sheet(isPresented: $chatSenden) {
            AnChatSenden(uid: ich, nachricht: ["place": ChatTeilen.ort(name: b.name, kategorie: b.kategorie, breite: b.breite ?? 0, laenge: b.laenge ?? 0,
                                                                      adresse: b.adresse ?? "", reise: b.reise, bewertung: b.bewertung)],
                         vorschau: b.name)
        }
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
            NavigationLink(value: ProfilZiel(uid: b.von)) {
                HStack(spacing: 7) {
                    ProfilBild(uid: b.von, groesse: 26)
                    Text("@\(name.isEmpty ? "Freund" : name)").font(.system(size: 14.5, weight: .semibold))
                    Text([v.oeffentlich ? "öffentlich" : "Freund", b.reise, Self.monat(b.um)].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.system(size: 12)).opacity(0.85).lineLimit(1)
                    if b.highlight { Image(systemName: "star.fill").font(.system(size: 11)) }
                }
            }
            NavigationLink(value: b) {
                HStack(spacing: 9) {
                    Image(systemName: Kategorie.symbol(b.kategorie)).font(.system(size: 15))
                        .frame(width: 30, height: 30)
                        .background(.white.opacity(0.2), in: .rect(cornerRadius: 8))
                    Text(b.name.isEmpty ? "Ort" : b.name).font(.system(size: 24, weight: .bold)).lineLimit(2)
                }
            }
            let sub = [Kategorie.name(b.kategorie), b.adresse ?? "", Self.abstandText(b, mitte: mitte)].filter { !$0.isEmpty }.joined(separator: " · ")
            if !sub.isEmpty { Text(sub).font(.system(size: 13)).opacity(0.85).lineLimit(1) }
            if let a = schnitt, let r = Bewertung.name(a.code) {
                Button { bewertungen = true } label: {
                    HStack(spacing: 6) {
                        Text("Ø").font(.system(size: 13, weight: .bold))
                        // Web .dc-rt: Bewertungsfarbe zu 55 % mit Weiß gemischt, auf hellem Glas (.dc-avg rgba(255,255,255,.18))
                        Text(r).font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color(hex: Bewertung.farbe(a.code) ?? 0xFFFFFF).mix(with: .white, by: 0.45))
                        if a.anzahl > 1 { Text("\(a.anzahl) Bewertungen").font(.system(size: 11.5)).opacity(0.85) }
                    }
                    .frame(height: 28)
                    .padding(.horizontal, 10)
                    .glassEffect(.regular.tint(.white.opacity(0.18)), in: .capsule)
                }
            }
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


/// Inhalt des Bereichs „Wo“ (eine Gruppe aus der Auswahl)
struct WoBlattInhalt: Identifiable {
    let titel: String
    let symbol: String
    let liste: [EntdeckenSeite.WoEintrag]
    var id: String { titel }
}

/// Bereich von unten wie scopePop der Web-App: Titel, ×, Suchfeld, Liste; Tipp wählt und schließt
struct WoAuswahlBlatt: View {
    let inhalt: WoBlattInhalt
    let gewaehlt: String
    let waehlen: (String) -> Void
    @State private var suche = ""
    @Environment(\.dismiss) private var schliessen

    private var ziele: Bool { inhalt.titel == "Ziele" }
    private var treffer: [EntdeckenSeite.WoEintrag] {
        let q = suche.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return inhalt.liste }
        return inhalt.liste.filter { "\($0.name) \($0.unter)".lowercased().contains(q) }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(treffer) { e in
                    Button {
                        waehlen(e.id)
                        schliessen()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: inhalt.symbol).fein(15).foregroundStyle(Farbe.text)
                                .frame(width: 30, height: 30)
                                .background(Farbe.feld, in: .circle)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(e.name).font(.system(size: 16, weight: .medium)).foregroundStyle(Farbe.text)
                                if !e.unter.isEmpty { Text(e.unter).font(.footnote).foregroundStyle(Farbe.leise) }
                            }
                            Spacer(minLength: 8)
                            if e.id == gewaehlt { Image(systemName: "checkmark").foregroundStyle(Farbe.akzent) }
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(e.id == gewaehlt ? .isSelected : [])
                }
                if treffer.isEmpty {
                    Text(ziele ? "Kein Ziel gefunden" : "Keine Reise gefunden")
                        .font(.subheadline).foregroundStyle(Farbe.leise)
                        .listRowBackground(Color.clear)
                }
            }
            .searchable(text: $suche, placement: .navigationBarDrawer(displayMode: .always), prompt: ziele ? "Ziel suchen" : "Reise suchen")
            .navigationTitle(inhalt.titel)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
