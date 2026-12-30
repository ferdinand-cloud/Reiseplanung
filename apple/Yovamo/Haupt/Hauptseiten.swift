import SwiftUI
import YovamoKern

/// Hauptseiten in Apples Glas-Leiste. ENTSCHIEDEN Ferdinand 13.12.2026 16:31: 5 Plätze wie von Apple
/// (iPhone zeigt höchstens 5 inkl. Suche, sonst „Mehr“): Karte, Entdecken, Chats, Profil + runde Suche.
/// Die Liste „Besucht“ liegt in der Karte, Mitteilungen als Knopf im Profil.
struct Hauptseiten: View {
    let uid: String
    @State private var reisen = ReisenModell()
    @State private var reiter: Reiter = .karte
    @State private var startVorbei = false
    /// zuletzt offener Reiter, der nach dem Logo-Start geöffnet wird (bis dahin baut sich die Karte auf)
    @State private var reiterNachStart: Reiter?
    @State private var suchZiel: OrtTreffer?
    @State private var kartenZiel: ReiseAufKarteZiel?
    @State private var kartenZielId: String?
    /// Zähler: Reiter Karte erneut angetippt (Web tbHome) → Karte schließt Ortskarte, Bereiche, Menüs
    @State private var karteNochmal = 0
    /// Zähler je Reiter für erneutes Antippen (Web tbHome/pfHome): Seiten lesen `\.reiterNochmal` (z. B. Profil → „Meine“)
    @State private var nochmalZaehler: [Reiter: Int] = [:]
    @Environment(KontoModell.self) private var konto

    @State private var neueReise = false

    private func rundgangDanach(_ d: RundgangModell.Danach?) {
        switch d {
        case .neueReise:
            RundgangModell.shared.danach = nil
            // erst wenn der Rundgang weggefahren ist, sonst verwirft iOS den Bereich
            Task { try? await Task.sleep(for: .milliseconds(500)); neueReise = true }
        case .hilfe: reiter = .profil   // öffnet dort die Hilfe (ProfilSeite)
        case nil: break
        }
    }

    nonisolated enum Reiter: String, Hashable, Sendable { case karte, entdecken, chats, profil, suche }
    @Environment(\.scenePhase) private var phase

    /// Leiste nur mit Symbolen, ohne Beschriftung (Ferdinand 16.12.2026); Name bleibt für VoiceOver.
    /// Umriss, gewählt gefüllt (Ferdinand 19.12.2026, wie Web `.tabbar .tb.on`, Regel Symbole filigran):
    /// iOS setzt in der Leiste sonst für ALLE Reiter die `.fill`-Variante → `symbolVariants .none` und die
    /// gefüllte Form nur beim gewählten Reiter selbst wählen. Lupe bleibt Linie (hat bei Apple keine gefüllte Form).
    static func reiter(_ symbol: String, _ name: String, gewaehlt: Bool, fuellbar: Bool = true) -> some View {
        Label { Text("") } icon: {
            Image(systemName: gewaehlt && fuellbar ? symbol + ".fill" : symbol)
                .environment(\.symbolVariants, .none)
        }
        .accessibilityLabel(name)
    }

    var body: some View {
        // Erneut antippen des offenen Reiters kommt als Setzen desselben Werts an
        TabView(selection: Binding(get: { reiter }, set: { neu in
            if neu == reiter {
                if neu == .karte { karteNochmal += 1 }
                nochmalZaehler[neu, default: 0] += 1
            }
            reiter = neu
        })) {
            Tab(value: .karte) {
                KarteSeite(uid: uid, reisen: reisen, suchZiel: $suchZiel, reiseZiel: $kartenZiel, zielKarte: $kartenZielId, nochmal: karteNochmal)
                    .tint(Farbe.akzent)
            } label: { Self.reiter("map", "Karte", gewaehlt: reiter == .karte) }
            Tab(value: .entdecken) {
                EntdeckenSeite(uid: uid, reisen: reisen)
                    .tint(Farbe.akzent)
                    .environment(\.reiterNochmal, nochmalZaehler[.entdecken, default: 0])
            } label: { Self.reiter("safari", "Entdecken", gewaehlt: reiter == .entdecken) }
            // Suche als normaler Reiter in der Mitte (Ferdinand 14.12. 12:48): mit role: .search setzt iOS 26 sie fest
            // als eigenen Kreis ganz rechts, die Reihenfolge lässt sich dann nicht ändern
            Tab(value: .suche) {
                SucheSeite(uid: uid, reisen: reisen) { treffer in   // Fotos-Thread: Personen/Reisen/Orte wie renderGs
                    suchZiel = treffer
                    reiter = .karte
                }
                .tint(Farbe.akzent)
            } label: { Self.reiter("magnifyingglass", "Suchen", gewaehlt: reiter == .suche, fuellbar: false) }
            Tab(value: .chats) {
                ChatSeite(uid: uid, reisen: reisen)
                    .tint(Farbe.akzent)
                    .environment(\.reiterNochmal, nochmalZaehler[.chats, default: 0])
            } label: { Self.reiter("bubble.left", "Chats", gewaehlt: reiter == .chats) }
            .badge(ChatModell.shared.reiterZahl)   // ungelesene Chats ohne Archiv/Gelöschte (Web chBadge, Chat-Thread)
            // Fotos-Thread (docs/funktionen/01 Nr. 9): eigenes Profilbild im Reiter wie navAv der Web-App
            Tab(value: .profil) {
                ProfilSeite(uid: uid, reisen: reisen)
                    .tint(Farbe.akzent)
                    .environment(\.reiterNochmal, nochmalZaehler[.profil, default: 0])
            } label: {
                Label { Text("") } icon: { ProfilReiterSymbol(gewaehlt: reiter == .profil) }.accessibilityLabel("Profil")
            }
            .badge(MitteilungenModell.shared.ungelesen)
        }
        // nicht zum Kreis zusammenfahren (Ferdinand 14.12.), sondern nur etwas kleiner wie Web: LeisteGroesse (Haupt/Leiste.swift)
        .tabBarMinimizeBehavior(.never)
        // gewählter Reiter schwarz, im Dunkelmodus hell (Ferdinand 19.12.2026) statt Akzentblau; die Seiten
        // oben setzen Akzentblau für ihren Inhalt selbst wieder
        .tint(Farbe.text)
        .offlineInsel()   // ohne Netz „Offline“ oben, bei Rückkehr kurz „Wieder online“ (Haupt/Netz.swift, BEWEGUNG 8 Nr. 6)
        .onChange(of: reiter) { LeisteGroesse.shared.gross() }
        // „Route“ aus Ortskarten anderer Reiter (Profil, Entdecken, Chat): Vorschau läuft auf der Karte → dorthin wechseln
        .onChange(of: NavigationModell.shared.ziel) { _, z in if z != nil, reiter != .karte { reiter = .karte } }
        .task { try? await Task.sleep(for: .milliseconds(400)); LeisteGroesse.shared.einrichten() }
        // Reiseseite: Knopf „Karte“, Tageskreise, Heute-Insel öffnen die Karte an der Reise/dem Tag (wie Web)
        .environment(\.reiseAufKarte, { @MainActor @Sendable id, tag in
            kartenZiel = ReiseAufKarteZiel(reise: id, tag: tag)
            reiter = .karte
        })
        // Ort aus anderen Reitern (Story, Profil) auf der Karte: wie ein Suchtreffer anfliegen und Ortskarte zeigen
        .environment(\.ortAufKarte, { @MainActor @Sendable t in
            suchZiel = t
            reiter = .karte
        })
        // Zielseite: Knopf „Karte“ (Web zmap) zeigt das Ziel auf der Karte (Gebiet + gemerkte Orte)
        .environment(\.zielAufKarte, { @MainActor @Sendable id in
            kartenZielId = id
            reiter = .karte
        })
        .mitteilungen(uid: uid, email: konto.email, reisen: reisen.reisen)
        // Hinweis einer neuen Mitteilung angetippt (Web frToast „Ansehen“): ins Profil, dort öffnen sich die Mitteilungen
        .onChange(of: MitteilungenModell.shared.oeffnen, initial: true) { alt, neu in
            // initial (alt == neu): nur beim Start durch Antippen einer Push-Mitteilung; der zuletzt offene Reiter darf danach nicht
            // mehr dazwischenkommen
            guard alt != neu || MitteilungenModell.shared.oeffnenOffen else { return }
            reiterNachStart = nil
            reiter = .profil
        }
        // „Dort weiter, wo ich aufgehört habe“ (Web rp-last): Reiter merken und nach kurzer Pause wieder öffnen
        .onChange(of: phase) { _, p in if p == .background { let r = reiter.rawValue; LetzteLage.merken { $0.reiter = r } } }
        // Rundgang (Rundgang/RundgangModell.swift): einmal nach der ersten Anmeldung; danach „Erste Reise anlegen“ bzw. zurück zur Hilfe
        .onChange(of: reisen.laedt, initial: true) { _, laedt in
            if !laedt { RundgangModell.shared.nachAnmeldung(uid: uid, reisen: reisen.reisen) }
        }
        .onChange(of: RundgangModell.shared.danach, initial: true) { _, d in rundgangDanach(d) }
        .sheet(isPresented: $neueReise) { NeueReiseBlatt(uid: uid) { _ in neueReise = false } }
        .onAppear {
            if RundgangModell.shared.danach != nil || neueReise { return }   // Rundgang bestimmt den Reiter
            if MitteilungenModell.shared.oeffnenOffen { reiter = .profil; return }   // Start durch eine Push-Mitteilung
            guard let r = LetzteLage.beimStart?.reiter.flatMap(Reiter.init(rawValue:)), r != .suche else { return }
            // Karte vorladen wie die Web-App (dort steht die Karte immer): unter dem Logo-Start bleibt der Kartenreiter
            // gewählt, damit Apple ihn einmal aufbaut (Stil, Kacheln, Reise); erst wenn das Logo geht, der zuletzt offene Reiter
            if r != .karte, reisen.laedt, !startVorbei { reiterNachStart = r } else { reiter = r }
        }
        .onChange(of: reisen.laedt && !startVorbei) { _, logo in
            guard !logo, let r = reiterNachStart else { return }
            reiterNachStart = nil
            reiter = r
        }
        // Erst laden, dann zeigen (Web acct.boot/BOOTMAX): der Logo-Start bleibt stehen, bis die Reisen da sind,
        // höchstens 8 s – sonst zeigt die Karte kurz „Noch keine Reise“ bzw. die Welt und springt dann zur Reise
        .overlay {
            // Animation nur am Logo, nicht an der ganzen Leiste (sonst blenden Karte und Seiten mit)
            ZStack {
                if reisen.laedt && !startVorbei {
                    LogoStart(mitName: true).transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.25), value: reisen.laedt && !startVorbei)
        }
        .task { try? await Task.sleep(for: .seconds(8)); startVorbei = true }
        .task(id: uid) { reisen.starten(uid: uid) }
        // Live-Anzeige „Nächster Stopp“ und Widget „Nächste Reise“ (Unterwegs/UnterwegsModell.swift, 21.12.2026)
        .unterwegs(uid: uid, reisen: reisen)
        .onOpenURL { u in
            guard let id = WidgetAblage.reise(aus: u) else { return }
            reiterNachStart = nil   // Tipp auf Widget/Live-Anzeige geht vor „dort weiter, wo ich aufgehört habe“
            kartenZiel = ReiseAufKarteZiel(reise: id, tag: nil)
            reiter = .karte
        }
        // Chats, Freunde, Entdecken und neueste Chat-Verläufe nach dem Start leise vorladen (Leistung/Vorladen.swift)
        .vorladen(uid: uid)
        .task(id: ProfilLader.shared.profil(uid)) {   // Fotos-Thread: Profilbild für den Reiter
            await ProfilReiterBild.shared.laden(uid: uid, profil: ProfilLader.shared.profil(uid))
        }
    }
}

/// Platzhalter „noch nicht verfügbar“ (wie Vorschau-Funktionen in der Web-App)
struct BaldSeite: View {
    let titel: String
    let symbol: String
    let text: String

    var body: some View {
        NavigationStack {
            ContentUnavailableView {
                Label("Noch nicht verfügbar", systemImage: symbol)
            } description: {
                Text(text)
            }
            .navigationTitle(titel)
        }
    }
}
