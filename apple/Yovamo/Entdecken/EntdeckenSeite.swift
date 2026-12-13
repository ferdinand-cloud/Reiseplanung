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

    func starten(ich: String) {
        guard FirebaseStart.bereit else { return }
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

    /// Öffentliche Empfehlungen: rund um die gewählte Reise über 9 Geohash-Zellen, sonst die neuesten 100 (`pubLoad`)
    func gebiet(_ mitte: (Double, Double)?) {
        let zellen = mitte.map { EntdeckenListe.zellen($0.0, $0.1) } ?? []
        let k = zellen.isEmpty ? "neu" : zellen.joined(separator: ",")
        guard k != gebietSchluessel, FirebaseStart.bereit else { return }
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
    @State private var modell = EntdeckenModell()
    @AppStorage("entdecken.quelle") private var quelleRoh = EntdeckenListe.Quelle.alle.rawValue
    /// gewählte Reise (Vorschläge in deren Gebiet) oder leer = „Inspiration“ (ortsunabhängig), wie dcScope
    @AppStorage("entdecken.reise") private var reiseWahl = ""
    @State private var mitte: (Double, Double)?
    @State private var kategorien: Set<String> = []
    @State private var aktuell: String?
    @State private var meldung: Meldung?
    @State private var blockZiel: BlockZiel?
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
            StoriesLeiste(ich: uid, personen: storyPersonen)
            FreundePlanenLeiste(ich: uid).padding(.bottom, 8) // Teilen-Thread: „Freunde planen“ (anDcHTML)
            GeometryReader { geo in
                let l = liste
                ZStack {
                    if l.isEmpty {
                        leer.frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        ScrollView(.vertical) {
                            LazyVStack(spacing: 0) {
                                ForEach(l) { v in
                                    VorschlagKarte(v: v)
                                        .frame(width: geo.size.width, height: geo.size.height)
                                        .id(v.id)
                                }
                            }
                            .scrollTargetLayout()
                        }
                        .scrollTargetBehavior(.paging)
                        .scrollPosition(id: $aktuell)
                        .scrollIndicators(.hidden)
                        .leisteScrollen()
                    }
                }
            }
            }
            .background(Color.black)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Picker("Wo", selection: $reiseWahl) {
                            Label("Inspiration", systemImage: "sparkles").tag("")
                            ForEach(gebietsReisen) { r in Text(r.name.isEmpty ? "Reise" : r.name).tag(r.id) }
                        }
                        Picker("Quelle", selection: $quelleRoh) {
                            Text("Alle").tag(EntdeckenListe.Quelle.alle.rawValue)
                            Text("Freunde").tag(EntdeckenListe.Quelle.freunde.rawValue)
                            Text("Abos").tag(EntdeckenListe.Quelle.abos.rawValue)
                        }
                        Section("Kategorien") {
                            Button { kategorien = [] } label: {
                                if kategorien.isEmpty {
                                    Label("Alle Kategorien", systemImage: "checkmark")
                                } else {
                                    Text("Alle Kategorien")
                                }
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
                        HStack(spacing: 4) {
                            Text(quelleName).font(.system(size: 15, weight: .semibold))
                            Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold))
                        }
                    }
                    .accessibilityLabel("Auswahl: \(quelleName)")
                }
                // Melden/Blockieren für den sichtbaren Beitrag (Apple 1.2, docs/STORE.md 2)
                ToolbarItem(placement: .topBarTrailing) {
                    let l = liste
                    if let v = l.first(where: { $0.id == aktuell }) ?? l.first, v.beitrag.von != uid {
                        Menu {
                            if v.oeffentlich {
                                Button("Beitrag melden", systemImage: "flag") { meldung = Self.meldung(v) }
                            }
                            Button("\(ProfilLader.shared.name(v.beitrag.von)) blockieren", systemImage: "hand.raised", role: .destructive) {
                                blockZiel = BlockZiel(uid: v.beitrag.von, name: ProfilLader.shared.name(v.beitrag.von))
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                        }
                        .accessibilityLabel("Mehr zum Beitrag")
                    }
                }
            }
            .toolbarBackground(.hidden, for: .navigationBar)
            .meldenAblauf($meldung)
            .blockierenFrage($blockZiel)
            .profilZiele(uid: uid)
        }
        .task(id: uid) {
            FreundeModell.shared.starten(uid: uid)
            Sicherheit.shared.starten(uid: uid)
            modell.starten(ich: uid)
        }
        .onChange(of: kreis.freunde, initial: true) {
            modell.freundeSetzen(kreis.freunde)
        }
        .task(id: reiseWahl) {
            // Gebiet der gewählten Reise (Mitte wie tripCenter); ohne Ort oder bei „Inspiration“ ortsunabhängig
            guard !reiseWahl.isEmpty, gebietsReisen.contains(where: { $0.id == reiseWahl }) else {
                mitte = nil; modell.gebiet(nil); return
            }
            let m = await HighlightErstellen.reiseLesen(reiseWahl).flatMap(EntdeckenListe.reiseMitte)
            mitte = m
            modell.gebiet(m)
        }
    }

    /// eigene Reisen (Mitreisende), laufende/geplante zuerst
    private var gebietsReisen: [ReiseKopf] {
        reisen.reisen.filter { !$0.istBeobachter(uid) && !$0.geloescht && !$0.archiviert }.sorted { $0.start > $1.start }
    }

    private var quelleName: String {
        let q: String
        switch quelle {
        case .alle: q = "Alle"
        case .freunde: q = "Freunde"
        case .abos: q = "Abos"
        }
        let wo = gebietsReisen.first { $0.id == reiseWahl }.map { $0.name.isEmpty ? "Reise" : $0.name }
        let a = wo.map { "\($0) · \(q)" } ?? q
        return kategorien.isEmpty ? a : "\(a) · \(kategorien.count == 1 ? Kategorie.name(kategorien.first!) : "\(kategorien.count) Kategorien")"
    }

    @ViewBuilder private var leer: some View {
        let laedt = !modell.oeffentlichBereit || !FreundeModell.shared.bereit || !modell.freundeGeladen
        VStack(spacing: 14) {
            if laedt {
                LadeUmriss(zeilen: 2).frame(width: 240)
            } else {
                Image(systemName: "safari").font(.system(size: 34, weight: .light)).foregroundStyle(.white.opacity(0.7))
                Text(leerText).font(.system(size: 15)).foregroundStyle(.white.opacity(0.85)).multilineTextAlignment(.center)
                if !kategorien.isEmpty {
                    Button("Alle Kategorien") { kategorien = [] }.buttonStyle(.glass)
                }
                if let f = modell.fehler { Text(f).font(.system(size: 13)).foregroundStyle(.white.opacity(0.6)) }
            }
        }
        .padding(32)
    }

    private var leerText: String {
        if !kategorien.isEmpty { return "Keine Vorschläge in diesen Kategorien." }
        switch quelle {
        case .abos: return "Noch keine Abos. Abonnierst du Creator, erscheinen ihre öffentlichen Beiträge hier."
        case .freunde: return kreis.freunde.isEmpty ? "Noch keine Freunde. Sind Freunde da, erscheinen ihre veröffentlichten Orte hier." : "Deine Freunde haben noch nichts veröffentlicht."
        case .alle: return "Noch keine Vorschläge."
        }
    }
}

/// Ein Vorschlag als Reel: Fotos nebeneinander zum Wischen, unten Person, Ort, Bewertung, Notiz, „auch empfohlen von“
private struct VorschlagKarte: View {
    let v: Vorschlag
    @State private var foto = 0
    @State private var auf = false
    @State private var galerie: FotoQuelle?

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
                        Button { galerie = q } label: {
                            Color.black.overlay(FotoFlaeche(quelle: q, kante: nil)).clipped()
                        }
                        .buttonStyle(.plain)
                        .tag(i)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
            }
            LinearGradient(colors: [.clear, .black.opacity(0.65)], startPoint: .center, endPoint: .bottom)
                .allowsHitTesting(false)
            VStack(alignment: .leading, spacing: 8) {
                NavigationLink(value: ProfilZiel(uid: b.von)) {
                    HStack(spacing: 8) {
                        ProfilBild(uid: b.von, groesse: 30)
                        VStack(alignment: .leading, spacing: 0) {
                            ProfilName(uid: b.von).font(.system(size: 14.5, weight: .semibold))
                            Text([v.oeffentlich ? "öffentlich" : "Freund", b.reise, Self.monat(b.um)].filter { !$0.isEmpty }.joined(separator: " · "))
                                .font(.system(size: 12)).opacity(0.85)
                        }
                        if b.highlight { Image(systemName: "star.fill").font(.system(size: 12)) }
                    }
                }
                .buttonStyle(.plain)
                NavigationLink(value: b) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 7) {
                            Image(systemName: Kategorie.symbol(b.kategorie)).font(.system(size: 14))
                            Text(b.name.isEmpty ? "Ort" : b.name).font(.system(size: 20, weight: .semibold))
                        }
                        Text([Kategorie.name(b.kategorie), b.adresse ?? ""].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.system(size: 12.5)).opacity(0.85).lineLimit(1)
                    }
                }
                .buttonStyle(.plain)
                if let r = Bewertung.name(b.bewertung) {
                    Text(r).font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 9).padding(.vertical, 4)
                        .glassEffect(.regular.tint(.white.opacity(0.12)), in: .capsule)
                }
                let auch = v.auch.isEmpty ? "" : "\(v.auch.count + 1) empfehlen das · auch \(v.auch.map { ProfilLader.shared.name($0.von) }.filter { !$0.isEmpty }.joined(separator: ", "))"
                if b.notiz != nil || !auch.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        if let n = b.notiz { Text("„\(n)“") }
                        if !auch.isEmpty { Label(auch, systemImage: "person.2").font(.system(size: 12.5, weight: .medium)) }
                    }
                    .font(.system(size: 14))
                    .lineLimit(auf ? nil : 2)
                    .onTapGesture { withAnimation(.easeOut(duration: 0.25)) { auf.toggle() } }
                }
                if fotos.count > 1 {
                    HStack(spacing: 5) {
                        ForEach(0..<min(fotos.count, 6), id: \.self) { i in
                            Capsule().fill(.white.opacity(i == foto ? 0.95 : 0.4)).frame(width: i == foto ? 16 : 6, height: 6)
                        }
                    }
                    .animation(.snappy(duration: 0.25), value: foto)
                }
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.35), radius: 6, y: 1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.bottom, 110)   // über der Leiste unten
        }
        .overlay(alignment: .bottomTrailing) {
            // Merken wie dcTake bei „Inspiration“ (dcQ → merken: passendes oder neues gemerktes Ziel, Gemerkt-Thread)
            if b.hatLage {
                MerkenKnopf(ort: Self.merkEintrag(b)) {
                    Image(systemName: "bookmark").font(.system(size: 20, weight: .regular))
                        .frame(width: 48, height: 48)
                        .glassEffect(.regular.tint(.white.opacity(0.08)).interactive(), in: .circle)
                        .foregroundStyle(.white)
                }
                .accessibilityLabel("Merken")
                .padding(.trailing, 14)
                .padding(.bottom, 116)
            }
        }
        .clipped()
        .fullScreenCover(item: $galerie) { start in
            FotoGalerie(fotos: fotos, aktuell: start,
                        texte: Dictionary(fotos.map { ($0, FotoText(ort: b.name, text: b.notiz, person: b.von)) }, uniquingKeysWith: { a, _ in a }))
        }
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
