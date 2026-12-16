import SwiftUI
import MapKit
import FirebaseFirestore
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“.
// Einhängen in einen anderen NavigationStack (z. B. Chat): an dessen Wurzel `.profilZiele(uid: ich)` setzen,
// dann öffnet `NavigationLink(value: ProfilZiel(uid: …))` das Profil einer Person.

extension View {
    /// Ziele für Profile, veröffentlichte Orte und deren Reisen – einmal je NavigationStack an der Wurzel
    func profilZiele(uid ich: String, beitraege _: [Beitrag] = []) -> some View {
        self
            .navigationDestination(for: ProfilZiel.self) { z in
                if z.uid == ich { EigenesProfilKurz(uid: ich) } else { FremdesProfil(uid: z.uid, ich: ich) }
            }
            .navigationDestination(for: Beitrag.self) { b in
                BeitragAnsicht(b: b)
            }
            .navigationDestination(for: BeitragsReiseZiel.self) { z in
                BeitragsReiseSeite(ziel: z, ich: ich)
            }
            .navigationDestination(for: ZweierChatZiel.self) { z in
                GespraechAnsicht(cid: ChatKennung.zweier(z.ich, z.uid), modell: .shared, reisen: [])
                    .task { ChatModell.shared.starten(uid: z.ich) }
            }
    }
}

/// „Nachricht“ auf dem fremden Profil (pfochat): Zweier-Chat als Wert im Stapel
nonisolated struct ZweierChatZiel: Hashable { let ich: String; let uid: String }

/// Profilseite einer anderen Person (Web: 09b-profil-fremd.js, Entwurf D1 „Symbol-Reiter“). Zeigt NUR Veröffentlichtes:
/// Freunde → recs (Freunde + Alle), sonst → pub (nur „Alle“). Kopfzahlen: Freunde (bzw. bei Creatorn Abonnenten) · Reisen · Tipps.
struct FremdesProfil: View {
    let uid: String
    let ich: String
    @State private var reiter: ProfilReiter = .reisen
    @State private var beitraege = BeitraegeModell()
    @State private var meldung: Meldung?
    @State private var blockZiel: BlockZiel?
    @State private var freigabeFehler: String?
    @State private var abonnenten: Int?

    private var beziehung: Freundeskreis.Beziehung { FreundeModell.shared.beziehung(uid) }
    private var blockiert: Bool { Sicherheit.shared.istBlockiert(uid) }

    var body: some View {
        let p = ProfilLader.shared.profil(uid)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if p?.geloescht == true {
                    ProfilKopf(uid: uid, zahlen: [])
                    ProfilLeer(text: "Dieses Konto wurde gelöscht.")
                } else if blockiert {
                    // Inhalte Blockierter ausblenden (Apple 1.2); Freigeben wie in der Web-App
                    ProfilKopf(uid: uid, zahlen: [])
                    ProfilLeer(text: "Du hast diese Person blockiert. Ihr seht eure Inhalte nicht mehr und könnt euch nicht schreiben.")
                    Button("Blockierung aufheben") {
                        Task {
                            do { try await Sicherheit.shared.freigeben(uid) } catch { freigabeFehler = Sicherheit.text(error) }
                        }
                    }
                    .buttonStyle(.glass)
                    .frame(maxWidth: .infinity)
                    if let f = freigabeFehler { Text(f).font(.footnote).foregroundStyle(Farbe.leise) }
                } else {
                    ProfilKopf(uid: uid, zahlen: zahlen(p), unterzeile: beziehungText)
                    if uid != ich && p?.geloescht != true {
                        FreundschaftKnopf(uid: uid, ich: ich)
                    }
                    if FreundeModell.shared.bereit {
                        HighlightsLeiste(uid: uid, ich: ich, freund: beziehung == .freund)
                        AnkuendigungsKreise(uid: uid, ich: ich) // Teilen-Thread: Ankündigungen dieser Person an mich
                    }
                    // wie PFOTABS: „Markiert“ und „Gemeinsam“ nur bei Freunden
                    ProfilReiterLeiste(reiter: $reiter, auswahl: beziehung == .freund ? ProfilReiter.allCases : [.reisen, .tipps, .fotos, .karte])
                    inhalt
                    if beitraege.quelle == .oeffentlich && !beitraege.laedt {
                        Label(beziehung == .freund ? "Nur öffentliche Orte." : "Nur öffentliche Orte. Werdet Freunde, um mehr zu sehen.",
                              systemImage: "globe")
                            .font(.system(size: 12.5)).foregroundStyle(Farbe.leise)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(Farbe.grund)
        // Tavi-Hinweis unter dem Kopf statt Popover am Toolbar-Knopf (iOS 26: Popover sitzt falsch und sperrt Zurück, FALLEN 4)
        .overlay(alignment: .topTrailing) {
            if uid != ich && p?.geloescht != true { TaviHinweisBlase(kontext: .profil(p?.name ?? "", creator: p?.creator ?? false)) }
        }
        // wie die Web-App ohne Titel: Name steht im Kopf
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Melden/Blockieren auf fremden Profilen (Apple 1.2, docs/STORE.md 2)
            if uid != ich && p?.geloescht != true {
                // Tavi im Kopf des fremden Profils (Web 28-tavi-bereiche.js, docs/funktionen/08 Nr. 1)
                ToolbarItem(placement: .topBarTrailing) {
                    TaviKnopf(kontext: .profil(p?.name ?? "", creator: p?.creator ?? false), mitBlase: false)
                }
                ToolbarSpacer(.fixed, placement: .topBarTrailing)
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Melden", systemImage: "flag") { meldung = .person(uid, name: p?.name ?? "") }
                        if !blockiert {
                            Button("Blockieren", systemImage: "hand.raised", role: .destructive) {
                                blockZiel = BlockZiel(uid: uid, name: p?.name ?? "")
                            }
                        }
                    } label: {
                        // Web: ⋯ in Textfarbe wie die übrigen Kopf-Knöpfe, nicht im Akzent
                        Image(systemName: "ellipsis").foregroundStyle(Farbe.text)
                    }
                    .accessibilityLabel("Mehr")
                }
            }
        }
        .meldenAblauf($meldung)
        .blockierenFrage($blockZiel)
        .task(id: ProfilLader.shared.profil(uid)?.creator == true) {
            guard ProfilLader.shared.profil(uid)?.creator == true else { return }
            abonnenten = await AboModell.abonnenten(uid)
        }
        .task(id: beziehung == .freund) {
            FreundeModell.shared.starten(uid: ich)
            Sicherheit.shared.starten(uid: ich)
            LaenderDienst.shared.laden()
            // erst laden, wenn die Freundschaft bekannt ist – sonst einmal pub und gleich danach recs
            guard FreundeModell.shared.bereit || FreundeModell.shared.fehler else { return }
            if let l = ProfilVorschau.beitraege { beitraege.vorschau(l) } else { beitraege.laden(uid: uid, alsFreund: beziehung == .freund) }
        }
        .onChange(of: FreundeModell.shared.bereit) {
            if FreundeModell.shared.bereit { beitraege.laden(uid: uid, alsFreund: beziehung == .freund) }
        }
        .onDisappear { beitraege.stoppen() }
    }

    private var beziehungText: String? {
        switch beziehung {
        case .angefragt: "Anfrage gesendet"
        case .anfrageAnMich: "Möchte mit dir befreundet sein"
        default: nil
        }
    }

    private func zahlen(_ p: Profil?) -> [(wert: String, name: String, aktion: (() -> Void)?)] {
        let reisen = Beitraege.reisen(beitraege.beitraege).filter { !$0.name.isEmpty }.count
        let n = p?.freunde
        let laender = Beitraege.stempel(beitraege.beitraege, LaenderDienst.shared).count
        // Creator: Abonnenten-Zahl = Freunde + Abos ohne Freundschaft (`subCount`)
        let erste: (wert: String, name: String, aktion: (() -> Void)?) = p?.creator == true
            ? (abonnenten.map { String($0) } ?? "–", abonnenten == 1 ? "Abonnent" : "Abonnenten", nil)
            : (n.map { String($0) } ?? "–", n == 1 ? "Freund" : "Freunde", nil)
        return [
            erste,
            (beitraege.laedt ? "–" : "\(reisen)", reisen == 1 ? "Reise" : "Reisen", { withAnimation(.snappy) { reiter = .reisen } }),
            (beitraege.laedt || LaenderDienst.shared.karte == nil ? "–" : "\(laender)", laender == 1 ? "Land" : "Länder", { withAnimation(.snappy) { reiter = .karte } }),
            (beitraege.laedt ? "–" : "\(beitraege.beitraege.count)", "Tipps", { withAnimation(.snappy) { reiter = .tipps } })
        ]
    }

    @ViewBuilder private var inhalt: some View {
        if reiter == .mitmir {
            MitMirRaster(uid: uid, ich: ich) // Teilen-Thread: nur, was die Person zeigt
        } else if reiter == .gemeinsam {
            GemeinsamReiter(uid: uid, ich: ich, beitraege: beitraege.beitraege)
        } else if beitraege.laedt {
            LadeUmriss()
        } else if let f = beitraege.fehler {
            ProfilLeer(text: f)
        } else if beitraege.beitraege.isEmpty {
            ProfilLeer(text: "\(ProfilLader.shared.name(uid).isEmpty ? "Diese Person" : ProfilLader.shared.name(uid)) hat noch keine Orte veröffentlicht.")
        } else {
            switch reiter {
            case .reisen:
                ReisepassLeiste(stempel: Beitraege.stempel(beitraege.beitraege, LaenderDienst.shared)) { withAnimation(.snappy) { reiter = .karte } }
                BeitragsReisenListe(reisen: Beitraege.reisen(beitraege.beitraege))
            case .tipps: BeitragsTipps(beitraege: beitraege.beitraege)
            case .fotos: BeitragsFotos(beitraege: beitraege.beitraege)
            case .karte: BeitragsKarte(beitraege: beitraege.beitraege)
            case .mitmir, .gemeinsam: EmptyView()
            }
        }
    }
}

/// Eigenes Profil aus einem fremden Zusammenhang (z. B. eigener Kommentar): nur Kopf und Hinweis, das volle Profil ist der Reiter
private struct EigenesProfilKurz: View {
    let uid: String
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ProfilKopf(uid: uid, zahlen: [])
                ProfilLeer(text: "Dein ganzes Profil findest du unten im Reiter Profil.")
            }
            .padding(16)
        }
        .background(Farbe.grund)
    }
}

/// Orte einer Reise der Person (`pfoTripHTML`)
struct BeitragsReiseSeite: View {
    let ziel: BeitragsReiseZiel
    let ich: String
    @State private var beitraege = BeitraegeModell()

    var body: some View {
        let liste = beitraege.beitraege.filter { $0.reise == ziel.name }
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if beitraege.laedt {
                    LadeUmriss()
                } else if liste.isEmpty {
                    ProfilLeer(text: "Keine Orte.")
                } else {
                    BeitragsTipps(beitraege: liste)
                }
            }
            .padding(16)
        }
        .background(Farbe.grund)
        .navigationTitle(ziel.name.isEmpty ? "Weitere Orte" : ziel.name)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            let freund = ziel.person == ich || FreundeModell.shared.beziehung(ziel.person) == .freund
            beitraege.laden(uid: ziel.person, alsFreund: freund)
        }
        .onDisappear { beitraege.stoppen() }
    }
}

/// Ein veröffentlichter Ort: Fotos nebeneinander, Bewertung, Notiz, Adresse, kleine Karte, wer ihn empfiehlt
struct BeitragAnsicht: View {
    let b: Beitrag
    @State private var galerie: FotoQuelle?

    var body: some View {
        let fotos = b.fotos.map { FotoQuelle.daten($0) }
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if !fotos.isEmpty {
                    // Fotos NUR nebeneinander (BEWEGUNG.md 7.11): bis drei Spalten, ab dem vierten „+N“ auf dem dritten
                    HStack(spacing: 4) {
                        ForEach(Array(fotos.prefix(3).enumerated()), id: \.offset) { i, q in
                            Button { galerie = q } label: {
                                Color.clear.frame(height: fotos.count == 1 ? 260 : 180)
                                    .overlay(FotoFlaeche(quelle: q, kante: 240))
                                    .overlay {
                                        if i == 2 && fotos.count > 3 {
                                            ZStack {
                                                Color.black.opacity(0.35)
                                                Text("+\(fotos.count - 3)").font(.system(size: 20, weight: .semibold)).foregroundStyle(.white)
                                            }
                                        }
                                    }
                                    .clipped()
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(b.name.isEmpty ? "Ort" : b.name).font(.system(size: 22, weight: .semibold)).foregroundStyle(Farbe.text)
                    HStack(spacing: 8) {
                        Label(Kategorie.name(b.kategorie), systemImage: Kategorie.symbol(b.kategorie))
                        if let r = b.highlight ? "Highlight" : Bewertung.name(b.bewertung) {
                            Text("·")
                            Text(r).fontWeight(.medium)
                        }
                    }
                    .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                }
                NavigationLink(value: ProfilZiel(uid: b.von)) {
                    HStack(spacing: 10) {
                        ProfilBild(uid: b.von, groesse: 32)
                        VStack(alignment: .leading, spacing: 1) {
                            ProfilName(uid: b.von).font(.system(size: 14.5, weight: .medium)).foregroundStyle(Farbe.text)
                            if !b.reise.isEmpty { Text(b.reise).font(.system(size: 12.5)).foregroundStyle(Farbe.leise) }
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Farbe.leise)
                    }
                }
                .buttonStyle(.plain)
                if let n = b.notiz {
                    Text(n).font(.system(size: 15)).foregroundStyle(Farbe.text)
                }
                if let a = b.adresse {
                    Label(a, systemImage: "mappin.and.ellipse").font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                }
                if let la = b.breite, let lo = b.laenge {
                    let c = CLLocationCoordinate2D(latitude: la, longitude: lo)
                    Map(initialPosition: .region(MKCoordinateRegion(center: c, latitudinalMeters: 900, longitudinalMeters: 900)), interactionModes: []) {
                        Marker(b.name, systemImage: Kategorie.symbol(b.kategorie), coordinate: c).tint(Farbe.akzent)
                    }
                    .frame(height: 170)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
            }
            .padding(16)
        }
        .background(Farbe.grund)
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $galerie) { start in
            FotoGalerie(fotos: fotos, aktuell: start, texte: Dictionary(fotos.map { ($0, FotoText(ort: b.name, text: b.notiz)) }, uniquingKeysWith: { a, _ in a }))
        }
    }
}

/// Freunde und offene Anfragen (nur lesen). Antippen öffnet das Profil.
struct ProfilFreundeListe: View {
    let uid: String
    private var m: FreundeModell { FreundeModell.shared }
    @State private var suche = ""
    @State private var treffer: [String] = []
    @State private var sucht = false

    var body: some View {
        List {
            if suche.trimmingCharacters(in: .whitespaces).count >= 2 {
                Section("Suche") {
                    if sucht && treffer.isEmpty {
                        ProgressView().frame(maxWidth: .infinity)
                    } else if treffer.isEmpty {
                        Text("Niemand mit diesem Namen gefunden.").foregroundStyle(Farbe.leise)
                    }
                    ForEach(treffer, id: \.self) { u in
                        PersonZeile(uid: u, zusatz: zusatz(u))
                    }
                }
            }
            if !m.kreis.anMich.isEmpty {
                Section("Anfragen") {
                    ForEach(m.kreis.anMich, id: \.self) { u in PersonZeile(uid: u, zusatz: "Möchte mit dir befreundet sein") }
                }
            }
            Section(m.kreis.freunde.isEmpty ? "" : "Freunde") {
                if m.bereit && m.kreis.freunde.isEmpty {
                    Text("Noch keine Freunde.").foregroundStyle(Farbe.leise)
                }
                ForEach(m.kreis.freunde.sorted { ProfilLader.shared.name($0).localizedCaseInsensitiveCompare(ProfilLader.shared.name($1)) == .orderedAscending }, id: \.self) { u in
                    PersonZeile(uid: u, zusatz: nil)
                }
            }
            if !m.kreis.vonMir.isEmpty {
                Section("Angefragt") {
                    ForEach(m.kreis.vonMir, id: \.self) { u in PersonZeile(uid: u, zusatz: "Anfrage gesendet") }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Freunde")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $suche, prompt: "Freunde finden")
        .textInputAutocapitalization(.never)
        .task(id: suche) {
            // Web frDoSearch: Präfix auf nameLower, 8 Treffer; Unauffindbare (außer Freunden) und Blockierte nicht
            let q = suche.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "^@", with: "", options: .regularExpression).lowercased()
            guard q.count >= 2 else { treffer = []; return }
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            sucht = true
            let r = await Self.suchen(q)
            guard !Task.isCancelled else { return }
            treffer = r.filter { $0.uid != uid && !Sicherheit.shared.istBlockiert($0.uid) && (!$0.versteckt || m.beziehung($0.uid) == .freund) }.map(\.uid)
            sucht = false
        }
    }

    private func zusatz(_ u: String) -> String? {
        switch m.beziehung(u) {
        case .freund: "Freund"
        case .angefragt: "Anfrage gesendet"
        case .anfrageAnMich: "Möchte mit dir befreundet sein"
        case .keine: nil
        }
    }

    nonisolated static func suchen(_ q: String) async -> [(uid: String, versteckt: Bool)] {
        let col = Firestore.firestore().collection("profiles")
        guard let qs = try? await col.whereField("nameLower", isGreaterThanOrEqualTo: q).whereField("nameLower", isLessThanOrEqualTo: q + "\u{f8ff}")
            .order(by: "nameLower").limit(to: 8).getDocuments() else { return [] }
        return qs.documents.filter { ($0.data()["deleted"] as? Bool) != true }.map { ($0.documentID, ($0.data()["hide"] as? Bool) == true) }
    }
}

struct PersonZeile: View {
    let uid: String
    let zusatz: String?
    var body: some View {
        NavigationLink(value: ProfilZiel(uid: uid)) {
            HStack(spacing: 12) {
                ProfilBild(uid: uid, groesse: 40)
                VStack(alignment: .leading, spacing: 1) {
                    ProfilName(uid: uid).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                    let p = ProfilLader.shared.profil(uid)
                    let z = [p.map { $0.nameKlein.isEmpty ? "" : "@\($0.nameKlein)" } ?? "", zusatz ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
                    if !z.isEmpty { Text(z).font(.system(size: 13)).foregroundStyle(Farbe.leise) }
                }
            }
        }
    }
}

/// Freundschaft auf fremden Profilen (Web: folBtn/folFollow/folAccept/folDecline/folUnfollow)
struct FreundschaftKnopf: View {
    let uid: String
    let ich: String
    @State private var frage: Frage?
    @State private var fehler: String?

    enum Frage: Identifiable {
        case ablehnen, zurueckziehen, beenden
        var id: Self { self }
    }

    @State private var bald = false
    private var m: FreundeModell { FreundeModell.shared }
    private var name: String { let n = ProfilLader.shared.name(uid); return n.isEmpty ? "diese Person" : "@\(n)" }
    private var ohneName: Bool { (ProfilLader.shared.profil(ich)?.name ?? "").isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                // Knöpfe wie `pfoBtns`: gleich breite Kapseln, die wichtigste gefüllt
                switch m.beziehung(uid) {
                case .keine:
                    Button { tun { await m.anfragen(uid) } } label: {
                        PillText(ProfilLader.shared.profil(uid)?.creator == true ? "Freund +" : "Anfragen", symbol: "person.badge.plus",
                                 betont: ProfilLader.shared.profil(uid)?.creator != true)
                    }
                    .disabled(ohneName || !m.bereit)
                case .anfrageAnMich:
                    Button { tun { await m.annehmen(uid) } } label: { PillText("Annehmen", symbol: "checkmark", betont: true) }
                    Button { frage = .ablehnen } label: { PillText("Ablehnen", symbol: "xmark") }
                case .angefragt:
                    Button { frage = .zurueckziehen } label: { PillText("Angefragt", symbol: "person.badge.clock") }
                case .freund:
                    Menu {
                        // `frMenuHTML`: Abonniert = Beiträge in Entdecken, nur ich sehe das
                        Toggle(isOn: Binding(get: { AboModell.shared.an(uid) },
                                             set: { v in tun { await AboModell.shared.setzen(uid, an: v) } })) {
                            Label("Abonniert", systemImage: "rectangle.stack.badge.person.crop")
                            Text("Beiträge in Entdecken – nur du siehst das")
                        }
                        Button("Freundschaft beenden", systemImage: "person.badge.minus", role: .destructive) { frage = .beenden }
                    } label: {
                        PillText("Freunde", betont: true)
                    }
                    // „Nachricht“ öffnet den Zweier-Chat (pfochat); angelegt wird er mit der ersten Nachricht
                    // Wert-Link statt Ansichts-Link: im Stapel mit Pfad poppt ein Wert-Push sonst alle Ansichts-Ziele (doppeltes Zurück)
                    NavigationLink(value: ZweierChatZiel(ich: ich, uid: uid)) {
                        PillText("Nachricht", symbol: "bubble.left")
                    }
                    // „Zu einer Reise einladen“ (pfoinv): in der Web-App ebenfalls noch nicht verfügbar
                    Button { bald = true } label: { PillRund { Image(systemName: "suitcase") } }
                        .accessibilityLabel("Zu einer Reise einladen")
                }
                // `aboBtn`: Abonnieren ohne Freundschaft nur bei Creator-Konten
                if m.beziehung(uid) != .freund && ProfilLader.shared.profil(uid)?.creator == true {
                    AboKnopf(uid: uid)
                }
            }
            .buttonStyle(.plain)
            .font(.system(size: 14, weight: .medium))
            if ohneName && m.beziehung(uid) == .keine {
                Text("Lege zuerst einen Benutzernamen fest (Einstellungen › Konto).").font(.footnote).foregroundStyle(Farbe.leise)
            }
            if let fehler { Text(fehler).font(.footnote).foregroundStyle(Farbe.loeschen) }
        }
        .alert("Noch nicht verfügbar", isPresented: $bald) {
            Button("OK", role: .cancel) {}
        } message: { Text("Zu einer Reise einladen kommt bald – bis dahin über die Reise › Personen.") }
        .alert(titel, isPresented: Binding(get: { frage != nil }, set: { if !$0 { frage = nil } }), presenting: frage) { f in
            Button("Abbrechen", role: .cancel) {}
            switch f {
            case .ablehnen: Button("Ablehnen", role: .destructive) { tun { await m.ablehnen(uid) } }
            case .zurueckziehen: Button("Zurückziehen", role: .destructive) { tun { await m.zurueckziehen(uid) } }
            case .beenden: Button("Beenden", role: .destructive) { tun { await m.beenden(uid) } }
            }
        } message: { f in
            switch f {
            case .ablehnen: Text("\(name) erfährt davon nichts.")
            case .zurueckziehen: Text("")
            case .beenden: Text("Kein Chat, keine Einladungen und keine „Freunde“-Inhalte mehr. Gemeinsame Reisen bleiben. \(name) wird nicht benachrichtigt.")
            }
        }
    }

    private var titel: String {
        switch frage {
        case .ablehnen: "Anfrage von \(name) ablehnen?"
        case .zurueckziehen: "Anfrage an \(name) zurückziehen?"
        case .beenden: "Freundschaft mit \(name) beenden?"
        case nil: ""
        }
    }

    private func tun(_ a: @escaping () async -> String?) {
        Task { fehler = await a() }
    }
}
