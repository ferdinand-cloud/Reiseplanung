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
    @State private var reiter: ProfilReiter = .reisen
    @State private var beitraege = BeitraegeModell()
    @State private var welt = WeltModell()
    @State private var pfad = NavigationPath()
    @State private var kontoLoeschen = false
    @State private var neueReise = false
    private var freunde: FreundeModell { FreundeModell.shared }

    var body: some View {
        NavigationStack(path: $pfad) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ProfilKopf(uid: uid, zahlen: zahlen)
                    HighlightsLeiste(uid: uid, ich: uid, freund: true)
                    ProfilReiterLeiste(reiter: $reiter)
                    inhalt
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .leisteScrollen()
            .background(Farbe.grund)
            .navigationTitle(titel)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { neueReise = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Neue Reise")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(value: MitteilungenZiel()) { MitteilungenGlocke() }
                }
                ToolbarSpacer(.fixed, placement: .topBarTrailing)
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        if let mail = konto.email { Text(mail) }
                        // Rechtliches wie Web-App (Hilfe und Info › Rechtliches); Pflicht im App Store (docs/STORE.md 1.2, 5.1.1)
                        Section("Rechtliches") {
                            Link(destination: Recht.nutzungsbedingungen) { Label("Nutzungsbedingungen", systemImage: "doc.text") }
                            Link(destination: Recht.datenschutz) { Label("Datenschutz", systemImage: "hand.raised") }
                            Link(destination: Recht.impressum) { Label("Impressum und Kontakt", systemImage: "info.circle") }
                        }
                        Button("Konto löschen", systemImage: "trash", role: .destructive) { kontoLoeschen = true }
                        Button("Abmelden", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                            MitteilungenModell.shared.stoppen()
                            FreundeModell.shared.stoppen()
                            ProfilLader.shared.allesStoppen()
                            konto.abmelden()
                        }
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Konto und Einstellungen")
                }
            }
            .profilZiele(uid: uid, beitraege: beitraege.beitraege)
            .navigationDestination(for: ReiseKopf.self) { kopf in
                ReiseAnsicht(kopf: kopf, uid: uid)
            }
            .navigationDestination(for: FreundeZiel.self) { _ in
                FreundeListe(uid: uid)
            }
            .navigationDestination(for: MitteilungenZiel.self) { _ in
                MitteilungenSeite(uid: uid) { id in
                    if let k = reisen.reisen.first(where: { $0.id == id }) { pfad.append(k) }
                }
            }
            .mitteilungen(uid: uid, email: konto.email, reisen: reisen.reisen)
        }
        .sheet(isPresented: $neueReise) {
            NeueReiseBlatt(uid: uid) { _ in neueReise = false }
        }
        .sheet(isPresented: $kontoLoeschen) {
            KontoLoeschenBereich {
                kontoLoeschen = false
                MitteilungenModell.shared.stoppen()
                FreundeModell.shared.stoppen()
                ProfilLader.shared.allesStoppen()
                konto.abmelden()
            }
        }
        .task(id: uid) {
            FreundeModell.shared.starten(uid: uid)
            LaenderDienst.shared.laden()
            welt.starten(ich: uid)
            // eigene veröffentlichte Orte: recs/{ich} (so wie Freunde sie sehen)
            beitraege.laden(uid: uid, alsFreund: true)
        }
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
            ReisepassLeiste(stempel: welt.stempel(LaenderDienst.shared)) { withAnimation(.snappy) { reiter = .karte } }
            EigeneReisen(uid: uid, modell: reisen)
        case .karte:
            EigeneWeltkarte(welt: welt, beitraege: beitraege.beitraege)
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

/// Reiter Reisen (nur für dich): Kapseln Alle · Beobachtet, Zeitleiste Unterwegs · Geplant · Ohne Termin · Jahre (neueste zuerst)
private struct EigeneReisen: View {
    let uid: String
    let modell: ReisenModell
    @State private var beobachtet = false

    var body: some View {
        let eigene = modell.reisen.filter { !$0.istBeobachter(uid) }
        let obs = modell.reisen.filter { $0.istBeobachter(uid) }
        let liste = beobachtet ? obs : eigene
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Kapsel(text: "Alle", zahl: eigene.count, an: !beobachtet) { beobachtet = false }
                if !obs.isEmpty {
                    Kapsel(text: "Beobachtet", zahl: obs.count, an: beobachtet) { beobachtet = true }
                }
            }
            if modell.laedt && modell.reisen.isEmpty {
                LadeUmriss()
            } else if let f = modell.fehler {
                ProfilLeer(text: f)
            } else if liste.isEmpty {
                ProfilLeer(text: beobachtet ? "Du beobachtest noch keine Reise." : "Noch keine eigene Reise. Lege sie vorerst in der Web-App an.")
            } else {
                ForEach(Self.gruppen(liste), id: \.titel) { g in
                    Text(g.titel).font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise).padding(.top, 4)
                    VStack(spacing: 0) {
                        ForEach(Array(g.reisen.enumerated()), id: \.element.id) { i, r in
                            NavigationLink(value: r) {
                                HStack {
                                    ReiseZeile(reise: r, uid: uid)
                                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Farbe.leise)
                                }
                                .padding(.horizontal, 14).padding(.vertical, 9)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if i < g.reisen.count - 1 { Divider().padding(.leading, 60) }
                        }
                    }
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                }
            }
        }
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
        func titel(_ r: ReiseKopf) -> String {
            switch rang(r) {
            case 0: "Unterwegs"
            case 1: "Geplant"
            case 2: "Ohne Termin"
            default: String((r.start.isEmpty ? r.ende : r.start).prefix(4)).isEmpty ? "Abgeschlossen" : String((r.start.isEmpty ? r.ende : r.start).prefix(4))
            }
        }
        let sortiert = l.sorted { a, b in
            let ra = rang(a), rb = rang(b)
            if ra != rb { return ra < rb }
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

