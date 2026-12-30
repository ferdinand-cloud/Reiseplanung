import SwiftUI
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (Einstieg aus Hauptseiten, Signatur ProfilSeite(uid:reisen:)).
/// Eigenes Profil im Aufbau der fremden Profilseite (Web: `renderProfile`, Entwurf D1, Ferdinand 07.12.2026):
/// Bild links, Name, Zahlen (Freunde · Reisen · Tipps), Symbol-Reiter Reisen · Tipps · Fotos · Karte.
/// Reisen: nur für dich alle Reisen und Beobachtet. Tipps/Fotos/Karte = eigene veröffentlichte Orte, so wie Freunde sie sehen.
/// Nur lesen.
struct ProfilSeite: View {
    let uid: String
    let reisen: ReisenModell
    @Environment(KontoModell.self) private var konto
    @State private var reiter: ProfilReiter
    @State private var beitraege = BeitraegeModell()
    @State private var welt = WeltModell.geteilt
    @State private var pfad = NavigationPath()
    @State private var kontoLoeschen = false
    @State private var neueReise = false
    @State private var nachtragen = false
    @State private var highlightNeu = false
    /// Reiter „Profil“ erneut angetippt (Haupt-Thread, Web tbHome("profView") → profTab = "mine")
    @Environment(\.reiterNochmal) private var reiterNochmal
    @State private var lage = ScrollPosition(edge: .top)
    private var freunde: FreundeModell { FreundeModell.shared }

    /// startReiter: nur für Vorschau-Bilder (sonst „Reisen“ wie pfoTab der Web-App)
    init(uid: String, reisen: ReisenModell, startReiter: ProfilReiter = .reisen) {
        self.uid = uid
        self.reisen = reisen
        _reiter = State(initialValue: startReiter)
    }

    /// Navigationsleiste: links „+“ (Neue Reise, Reise nachtragen, Story, Highlight), rechts Mitteilungen und Einstellungen
    @ToolbarContentBuilder
    private var leiste: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Menu {
                Button("Neue Reise", systemImage: "suitcase") { neueReise = true }
                Button("Reise nachtragen", systemImage: "arrow.counterclockwise") { nachtragen = true }
                Divider()
                Button("Story", systemImage: "camera.circle") { pfad.append(StoryNeuZiel()) }
                Button("Highlight", systemImage: "star.circle") { highlightNeu = true }
            } label: {
                Image(systemName: "plus")
            }
            .accessibilityLabel("Neu")
        }
        ToolbarItem(placement: .topBarTrailing) {
            NavigationLink(value: MitteilungenZiel()) { MitteilungenGlocke() }
        }
        ToolbarSpacer(.fixed, placement: .topBarTrailing)
        ToolbarItem(placement: .topBarTrailing) {
            NavigationLink(value: EinstellungenZiel()) { Image(systemName: "gearshape") }
                .accessibilityLabel("Konto und Einstellungen")
        }
    }

    var body: some View {
        NavigationStack(path: $pfad) {
            ScrollView {
                // Aufbau wie die Web-App (renderProfile, .pfo-hd/.pfo-pls/.pfo-tabs): kein Seitentitel, Kopf, Knöpfe, Highlights, Symbol-Reiter
                VStack(alignment: .leading, spacing: 0) {
                    ProfilKopf(uid: uid, zahlen: zahlen)
                    // Glocke/Zahnrad stehen oben rechts, Plus-Menü oben links (Ferdinand 13.12. 21:00, Vorschlag A)
                    HStack(spacing: 8) {
                        NavigationLink(value: EinstellungenZiel(seite: .konto)) { PillText("Profil bearbeiten") }
                            .buttonStyle(.plain)
                        if let link = einladung {
                            ShareLink(item: link, message: Text("Lass uns in Yovamo Freunde sein – dann sehen wir unsere Empfehlungen und können Reisen zusammen planen.")) {
                                PillText("Profil teilen")
                            }
                            .buttonStyle(.plain)
                        } else {
                            NavigationLink(value: EinstellungenZiel(seite: .benutzername)) { PillText("Profil teilen") }
                                .buttonStyle(.plain)
                        }
                    }
                    .padding(.top, 14)
                    HighlightsLeiste(uid: uid, ich: uid, freund: true, reisen: reisen.reisen)
                        .padding(.top, 14)
                    ProfilReiterLeiste(reiter: $reiter)
                        .padding(.horizontal, -16)
                        .padding(.top, 12)
                    VStack(alignment: .leading, spacing: 12) { inhalt }
                        .padding(.top, 2)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .scrollGrundAus()
            .scrollPosition($lage)
            .leisteScrollen()
            .background(Farbe.grund)
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { leiste }
            .profilZiele(uid: uid, beitraege: beitraege.beitraege)
            .einstellungenZiele(uid: uid, abmelden: abmelden, kontoLoeschen: { kontoLoeschen = true })
            .navigationDestination(for: ReiseKopf.self) { kopf in
                ReiseAnsicht(kopf: kopf, uid: uid, vorschau: ProfilVorschau.beispielReise.flatMap { $0.id == kopf.id ? $0 : nil })
                    .profilReiseMerken(kopf.id)   // Haupt-Thread: LetzteLage
            }
            .profilReiseMerken(nil)
            // Rundgang aus Hilfe und Info gestartet: danach wieder genau dort
            .onChange(of: RundgangModell.shared.danach, initial: true) { _, d in
                guard d == .hilfe else { return }
                RundgangModell.shared.danach = nil
                pfad = NavigationPath([EinstellungenZiel(), EinstellungenZiel(seite: .hilfe)])
            }
            .profilReiseWiederholen(pfad: $pfad, reisen: reisen.reisen)
            // Hinweis einer neuen Mitteilung angetippt (Haupt-Thread, Web frToast „Ansehen“): Mitteilungen öffnen
            // initial: auch nach dem Start durch eine Push-Mitteilung, wenn diese Seite erst danach entsteht
            .onChange(of: MitteilungenModell.shared.oeffnen, initial: true) {
                if MitteilungenModell.shared.oeffnenAbholen() { pfad = NavigationPath([MitteilungenZiel()]) }
            }
            .navigationDestination(for: ZieleListeZiel.self) { _ in ZieleSeite() }
            .navigationDestination(for: GeloeschteReisenZiel.self) { _ in ReisenSeite(uid: uid, reisen: reisen, start: .archiv) }
            .navigationDestination(for: FreundeZiel.self) { _ in
                FreundeSeite(uid: uid)
            }
            .navigationDestination(for: MitteilungenZiel.self) { _ in
                MitteilungenSeite(uid: uid, koepfe: reisen.reisen) { id in
                    if let k = reisen.reisen.first(where: { $0.id == id }) { pfad.append(k) }
                }
            }
            // Teilen-Thread; als Wert im Pfad (isPresented neben einem Pfad-Stapel führt zu doppeltem Zurück, FALLEN 9)
            .navigationDestination(for: StoryNeuZiel.self) { _ in StoryErstellen(ich: uid, fertig: { pfad = NavigationPath() }) }
        }
        .sheet(isPresented: $highlightNeu) {
            HighlightErstellen(ich: uid, reisen: reisen.reisen, bearbeiten: nil) // Teilen-Thread
        }
        .sheet(isPresented: $neueReise) {
            NeueReiseBlatt(uid: uid) { _ in neueReise = false }
        }
        .sheet(isPresented: $nachtragen) {
            NachtragenBlatt(uid: uid) { _ in nachtragen = false }
        }
        .sheet(isPresented: $kontoLoeschen) {
            KontoLoeschenBereich {
                kontoLoeschen = false
                abmelden()
            }
        }
        .onChange(of: reiterNochmal) {
            // Apple setzt beim erneuten Antippen den Stapel selbst zurück; hier wie Web: Reiter „Reisen“ und nach oben
            withAnimation(.snappy) { reiter = .reisen; lage.scrollTo(edge: .top) }
        }
        .task(id: uid) {
            FreundeModell.shared.starten(uid: uid)
            LaenderDienst.shared.laden()
            welt.starten(ich: uid)
            // eigene veröffentlichte Orte: recs/{ich} (so wie Freunde sie sehen)
            if let l = ProfilVorschau.beitraege { beitraege.vorschau(l) } else { beitraege.laden(uid: uid, alsFreund: true) }
        }
    }

    private func abmelden() {
        MitteilungenModell.shared.stoppen()
        FreundeModell.shared.stoppen()
        ProfilLader.shared.allesStoppen()
        konto.abmelden()
    }

    /// Einladungslink wie `invLink` (…/?freund=name), nil ohne Benutzernamen
    private var einladung: URL? {
        let n = ProfilLader.shared.profil(uid)?.nameKlein ?? ""
        guard !n.isEmpty else { return nil }
        return URL(string: "https://ferdinand-cloud.github.io/Reiseplanung/?freund=" + (n.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? n))
    }

    private var titel: String {
        let n = ProfilLader.shared.profil(uid)?.nameKlein ?? ""
        return n.isEmpty ? "Profil" : "@\(n)"
    }

    private var zahlen: [(wert: String, name: String, aktion: (() -> Void)?)] {
        let eigene = reisen.reisen.filter { !$0.istBeobachter(uid) }.count
        let f = freunde.kreis.freunde.count
        let t = beitraege.beitraege.count
        let laender = welt.stempel(LaenderDienst.shared).count
        return [
            (freunde.bereit ? "\(f)" : "–", f == 1 ? "Freund" : "Freunde", { pfad.append(FreundeZiel()) }),
            (reisen.laedt ? "–" : "\(eigene)", eigene == 1 ? "Reise" : "Reisen", { withAnimation(.snappy) { reiter = .reisen } }),
            (LaenderDienst.shared.karte == nil ? "–" : "\(laender)", laender == 1 ? "Land" : "Länder", { withAnimation(.snappy) { reiter = .karte } }),
            (beitraege.laedt ? "–" : "\(t)", "Tipps", { withAnimation(.snappy) { reiter = .tipps } })
        ]
    }

    @ViewBuilder private var inhalt: some View {
        switch reiter {
        case .reisen:
            EigeneReisen(uid: uid, modell: reisen, siegel: welt.siegel(LaenderDienst.shared),
                         neueReise: $neueReise, nachtragen: $nachtragen, oeffnen: { pfad.append($0) }) { withAnimation(.snappy) { reiter = .karte } }
            // Web: „Gelöschte Reisen“ unten im Profil, nur wenn es welche gibt → Reisen-Seite im Reiter Archiv (opentrips data-v=arch, Seite vom Planer-Thread)
            if !reisen.geloeschte.isEmpty {
                NavigationLink(value: GeloeschteReisenZiel()) {
                    HStack(spacing: 12) {
                        Image(systemName: "trash").fein(15).foregroundStyle(Farbe.leise)
                            .frame(width: 32, height: 32).background(Farbe.feld, in: Circle())
                        Text("Gelöschte Reisen").font(.system(size: 15.5)).foregroundStyle(Farbe.text)
                        Spacer()
                        Text("\(reisen.geloeschte.count)").font(.footnote).foregroundStyle(Farbe.leise)
                        Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Farbe.leise.opacity(0.6))
                    }
                    .padding(.horizontal, 16).padding(.vertical, 14)
                }
                .buttonStyle(.plain)
            }
        case .karte:
            EigeneWeltkarte(welt: welt, beitraege: beitraege.beitraege, koepfe: reisen.reisen, ich: uid,
                            neueReise: { neueReise = true }, nachtragen: { nachtragen = true })
        case .mitmir, .gemeinsam:
            MitMirRaster(uid: uid, ich: uid) // Teilen-Thread
        case .tipps, .fotos:
            if beitraege.laedt {
                LadeUmriss()
            } else if let f = beitraege.fehler {
                ProfilLeer(text: f)
            } else if beitraege.beitraege.isEmpty {
                ProfilLeer(text: "Du hast noch keine Orte veröffentlicht. Veröffentlichte Orte (Freunde oder Alle) erscheinen hier so, wie andere sie sehen.")
            } else if reiter == .tipps {
                BeitragsTipps(beitraege: beitraege.beitraege)
            } else {
                BeitragsFotos(beitraege: beitraege.beitraege)
            }
        }
    }
}

struct FreundeZiel: Hashable {}

/// „Story“ im Plus-Menü des Profils
nonisolated struct StoryNeuZiel: Hashable {}

/// Reiter Reisen (nur für dich) wie `renderProfile`: Kapseln Alle · Beobachtet · Ziele + Umschalter Zeitleiste/Kacheln,
/// Reisepass-Leiste mit Weltkugel (ReisepassKugel.swift), Zeitleiste (.pfo-tl: Linie links, Punkt je Reise, Jahr/Gruppe, Name, Zeitraum · Rolle, Fotostreifen 76 px)
/// oder Kacheln (.pf-grid). Oben „Neue Reise“ und „Reise nachtragen“ als Kapseln (.pf-newrow).
private struct EigeneReisen: View {
    let uid: String
    let modell: ReisenModell
    let siegel: [PassSiegel]
    @Binding var neueReise: Bool
    @Binding var nachtragen: Bool
    let oeffnen: (ReiseKopf) -> Void
    let zurKarte: () -> Void
    @State private var beobachtet = false
    @State private var statusWahl: Set<ReiseKopf.Status> = []   // Web: pfStat (Mehrfachauswahl, leer = alle)
    @AppStorage("rp-pfview") private var ansicht = "tl"   // wie localStorage pfView: tl = Zeitleiste, grid = Kacheln

    var body: some View {
        let eigene = modell.reisen.filter { !$0.istBeobachter(uid) }
        let obs = modell.reisen.filter { $0.istBeobachter(uid) }
        let heute = heuteSchluessel()
        let liste = beobachtet ? obs : (statusWahl.isEmpty ? eigene : eigene.filter { statusWahl.contains($0.status(heute: heute)) })
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                // Web `.pfo-chips`: Kapseln in einer Reihe, bei zu wenig Platz seitlich wischbar statt umbrechen
                ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    // Entscheidung Ferdinand 14.12. (Karte, Entwurf A): Status steckt im Alle-Knopf – „Alle 11 ⌄“ / „Aktuell 2 ⌄“
                    if eigene.count > 1 || !statusWahl.isEmpty {
                        statusMenue(eigene, heute: heute)
                    } else {
                        Kapsel(text: "Alle", zahl: eigene.count, an: !beobachtet) { beobachtet = false }
                    }
                    Kapsel(text: "Beobachtet", zahl: obs.isEmpty ? nil : obs.count, an: beobachtet) { beobachtet = true }
                    NavigationLink(value: ZieleListeZiel()) { KapselText(text: "Ziele") }
                        .buttonStyle(.plain)
                }
                }
                .scrollGrundAus()
                .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
                AnsichtUmschalter(ansicht: $ansicht)
            }
            .frame(minHeight: 52)
            if !beobachtet && statusWahl.isEmpty && !siegel.isEmpty {
                PassLeiste(siegel: siegel, koepfe: modell.reisen, oeffnen: oeffnen, nachtragen: { nachtragen = true }, zurKarte: zurKarte)
                    .padding(.top, 4).padding(.bottom, 14)
            }
            if modell.laedt && modell.reisen.isEmpty {
                LadeUmriss()
            } else if let f = modell.fehler {
                ProfilLeer(text: f)
            } else if !beobachtet && !statusWahl.isEmpty && liste.isEmpty {
                ProfilLeer(text: "Keine Reisen mit diesem Status.")
            } else if beobachtet && liste.isEmpty {
                ProfilLeer(text: "Du beobachtest noch keine Reise. Wenn dich jemand als Beobachter einlädt, erscheint sie hier.")
            } else if ansicht == "grid" {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(Self.gruppen(liste).flatMap(\.reisen), id: \.id) { r in
                        NavigationLink(value: r) { ReiseKachel(reise: r, uid: uid) }.buttonStyle(.plain)
                    }
                    if !beobachtet && liste.isEmpty {
                        NeuKachel(symbol: "plus", titel: "Neue Reise", unter: "Ziel, Zeitraum, Hotel") { neueReise = true }
                        NeuKachel(symbol: "arrow.counterclockwise", titel: "Reise nachtragen", unter: "Vergangene Reise", akzent: true) { nachtragen = true }
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    // „Neue Reise“/„Reise nachtragen“ stehen im Plus-Menü oben links (Ferdinand 13.12. 21:00); ohne Reise zusätzlich hier
                    if !beobachtet && liste.isEmpty {
                        HStack(spacing: 8) {
                            NeuKapsel(symbol: "plus", titel: "Neue Reise") { neueReise = true }
                            NeuKapsel(symbol: "arrow.counterclockwise", titel: "Reise nachtragen", akzent: true) { nachtragen = true }
                        }
                    }
                    ForEach(Self.gruppen(liste), id: \.titel) { g in
                        Text(g.titel).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Farbe.leise)
                            .padding(.leading, 22).padding(.bottom, 8)
                        ForEach(g.reisen, id: \.id) { r in
                            NavigationLink(value: r) { ZeitleisteEintrag(reise: r, uid: uid) }.buttonStyle(.plain)
                        }
                    }
                }
                .background(alignment: .topLeading) {
                    // Linie der Zeitleiste (.pfo-tl::before: links 6 px, 2 px breit)
                    Capsule().fill(Farbe.feld).frame(width: 2).padding(.top, 6).padding(.bottom, 4).padding(.leading, 6)
                }
            }
        }
    }

    /// Alle-Knopf mit Status-Filter wie `pfStatMenu` (Mehrfachauswahl Aktuell · In Planung · Option · Abgeschlossen, je mit Zahl).
    /// Beschriftung: „Alle 11“, ein Status „Aktuell 2“, mehrere „2 Status 5“; Wahl schaltet von Beobachtet zurück auf eigene Reisen.
    private func statusMenue(_ eigene: [ReiseKopf], heute: String) -> some View {
        let arten: [(ReiseKopf.Status, String)] = [(.jetzt, "Aktuell"), (.geplant, "In Planung"), (.option, "Option"), (.vorbei, "Abgeschlossen")]
        let zahl: (ReiseKopf.Status) -> Int = { st in eigene.filter { $0.status(heute: heute) == st }.count }
        let titel = statusWahl.isEmpty ? "Alle" : statusWahl.count == 1 ? (arten.first { statusWahl.contains($0.0) }?.1 ?? "Alle") : "\(statusWahl.count) Status"
        let n = statusWahl.isEmpty ? eigene.count : statusWahl.reduce(0) { $0 + zahl($1) }
        let an = !beobachtet
        return Menu {
            Button { statusWahl = []; beobachtet = false } label: {
                if statusWahl.isEmpty { Label("Alle (\(eigene.count))", systemImage: "checkmark") } else { Text("Alle (\(eigene.count))") }
            }
            Divider()
            ForEach(arten, id: \.0) { a in
                let k = zahl(a.0)
                Button {
                    beobachtet = false
                    if statusWahl.contains(a.0) { statusWahl.remove(a.0) } else { statusWahl.insert(a.0) }
                } label: {
                    if statusWahl.contains(a.0) { Label("\(a.1) (\(k))", systemImage: "checkmark") } else { Text("\(a.1) (\(k))") }
                }
            }
        } label: {
            HStack(spacing: 5) {
                Text(titel)
                Text("\(n)").opacity(0.7)
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
            }
            .lineLimit(1)
            .fixedSize()
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(an ? Color(uiColor: .systemBackground) : Farbe.text)
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(an ? AnyShapeStyle(Farbe.text) : AnyShapeStyle(Farbe.feld), in: Capsule())
        }
        .menuActionDismissBehavior(.disabled)
        .accessibilityLabel("Eigene Reisen, Status: \(titel)")
    }

    struct Gruppe { let titel: String; let reisen: [ReiseKopf] }

    /// wie `grp`/`gLbl` in `renderProfile`
    static func gruppen(_ l: [ReiseKopf]) -> [Gruppe] {
        let heute = heuteSchluessel()
        func rang(_ r: ReiseKopf) -> Int {
            switch r.status(heute: heute) {
            case .jetzt: 0
            case .geplant: r.start.isEmpty ? 2 : 1
            case .option: 2
            case .vorbei: 3
            }
        }
        // nachgetragene Reisen ohne Zeitraum: Jahr der ungefähren Zeit (`rnKey`)
        func jahr(_ r: ReiseKopf) -> String {
            let d = String((r.start.isEmpty ? r.ende : r.start).prefix(4))
            return d.isEmpty ? r.ungefaehrJahr : d
        }
        func titel(_ r: ReiseKopf) -> String {
            switch rang(r) {
            case 0: "Unterwegs"
            case 1: "Geplant"
            case 2: "Ohne Termin"
            default: jahr(r).isEmpty ? "Abgeschlossen" : jahr(r)
            }
        }
        let sortiert = l.sorted { a, b in
            let ra = rang(a), rb = rang(b)
            if ra != rb { return ra < rb }
            if ra == 3 { let ja = jahr(a), jb = jahr(b); if ja != jb { return ja > jb } }
            return ra == 1 ? a.start < b.start : a.start > b.start
        }
        var r: [Gruppe] = []
        for x in sortiert {
            let t = titel(x)
            if let i = r.firstIndex(where: { $0.titel == t }) {
                r[i] = Gruppe(titel: t, reisen: r[i].reisen + [x])
            } else {
                r.append(Gruppe(titel: t, reisen: [x]))
            }
        }
        return r
    }
}

/// Navigationsziel „Ziele“ im eigenen Profil
struct ZieleListeZiel: Hashable {}

/// Ziel „Gelöschte Reisen“ im Profil-Stapel
nonisolated struct GeloeschteReisenZiel: Hashable {}
