import SwiftUI
import YovamoKern

/// Chat-Info wie die Web-App (08b-chat-info.js `chiInfoHTML`): Farbfläche oben, großes Bild, Name, Untertitel,
/// runde Knöpfe (Suchen, Profil, Orte-Karte, Stumm), dann Inseln: Geteilt (Fotos/Orte/Links/Tage) · Chat-Design ·
/// Gemeinsame Reisen/Abstimmungen · Gruppe (Name, Mitglieder) · Chat leeren und Chat löschen/Gruppe verlassen.
/// Zusätzlich (App Store): im Zweier-Chat Melden/Blockieren ganz unten.
/// Reisechat (Ferdinand 16.12.2026, Vorschlag A): Kreise Karte · Planer · Suchen · Stumm, Untertitel mit Zeitraum,
/// Zeilen „Reiseseite“ und (während der Reise) „Heute im Plan“ statt „Gemeinsame Reisen“, Liste „Mitreisende“.
struct ChatInfo: View {
    let cid: String
    let modell: ChatModell
    let g: GespraechModell
    let reisen: [ReiseKopf]
    let zurListe: () -> Void
    /// zur Nachricht im Verlauf springen (Info schließt)
    var springen: (String) -> Void = { _ in }
    /// gesetzt im Chat: Suchen führt zurück in den Chat (Suche wie WhatsApp, ChatSuche.swift)
    @Environment(\.chatSucheStarten) private var sucheStarten
    @Environment(\.colorScheme) private var schema
    @State private var name = ""
    @State private var hinzufuegen = false
    @State private var frage: Frage?
    @State private var meldung: Meldung?
    @State private var blockZiel: BlockZiel?
    @State private var fehler: String?
    /// Ziel der Kreise im Kopf. Mehrere NavigationLinks in EINER Listenzeile lösen beim Tippen alle aus
    /// (gleicher Fehler wie bei „Fixiert“, Ferdinand 14.12.2026) – daher Knöpfe + ein Ziel.
    @State private var kopfZiel: KopfZiel?
    /// Reise des Reisechats, falls sie nicht in `reisen` steht (Reisechat aus Karte/Banner ohne Reisen-Liste)
    @State private var geladeneReise: ReiseKopf?
    @Environment(\.reiseAufKarte) private var aufKarte
    /// Alle Unterseiten als Ziel statt Ansichts-Link (NavigationLink { … }): im Chat-Stapel mit Pfad poppt SwiftUI sonst
    /// beim nächsten Wert-Push (z. B. Profil) alle Ansichts-Ziele und schiebt neu (Apple „Understanding the navigation stack“, 16.12.2026)
    private enum KopfZiel: Hashable { case suchen, orte, profil(String), geteilt(ChatGeteiltSeite.Reiter), markiert, design, ton, reisen, umfragen, reise(ReiseKopf, ReiseWeg?) }
    @FocusState private var nameFokus: Bool
    private var sicherheit: Sicherheit { .shared }
    private var freunde: FreundeModell { .shared }

    nonisolated enum Frage: Identifiable { case leeren, loeschen, verlassen, entfernen(String)
        var id: String { switch self { case .leeren: "l"; case .loeschen: "d"; case .verlassen: "v"; case .entfernen(let u): "r" + u } }
    }

    var body: some View {
        if let c = modell.chat(cid) {
            inhalt(c)
        } else {
            ContentUnavailableView("Chat nicht verfügbar", systemImage: "bubble.left")
        }
    }

    private func inhalt(_ c: Chat) -> some View {
        let geteilt = ChatGeteilt.fuer(c.id, g.nachrichten, einstellung: modell.einstellung(c))
        let partner = c.gruppe ? "" : c.partner(ich: modell.ich)
        let gemeinsam = ChatInfo.gemeinsameReisen(c, ich: modell.ich, reisen: reisen)
        let offen = geteilt.umfragen.filter { !($0.umfrage?.beendet ?? true) }.count
        let stumm = modell.stumm(c)
        let reise = c.istReisechat ? reiseKopf(c) : nil
        let heute = heuteSchluessel()
        let laeuft = reise?.status(heute: heute) == .jetzt
        let aussehen = modell.einstellung(c).aussehen ?? ChatAussehen()
        return List {
            kopfAbschnitt(c, partner: partner, gemeinsam: gemeinsam.count, reise: reise, laeuft: laeuft, heute: heute, stumm: stumm)

            geteiltAbschnitt(geteilt)

            Section {
                // Favorit ist seit 20.12.2026 ein Kreis oben (statt Orte-Karte, Ferdinand IMG_3573) – keine Zeile mehr
                zeile("paintbrush", "Chat-Design", aussehen.name) { .design }
                // eigener Mitteilungston je Chat (Ferdinand 25.12.2026), wie WhatsApp „Benachrichtigungston“
                zeile("music.note", "Mitteilungston", MitteilungsTon.chatName(modell.einstellung(c).ton)) { .ton }
            }

            if c.istReisechat, let reise {
                Section {
                    zeile("suitcase", "Reiseseite", reise.name.isEmpty ? "Reise" : reise.name) { .reise(reise, nil) }
                    if laeuft {
                        zeile("sun.max", "Heute im Plan", "") { .reise(reise, .tag(heute)) }
                    }
                }
            }

            Section {
                if !c.istReisechat {
                    zeile("suitcase", "Gemeinsame Reisen", "\(gemeinsam.count)") { .reisen }
                }
                zeile("chart.bar", "Abstimmungen", offen > 0 ? "\(offen) offen" : "\(geteilt.umfragen.count)") { .umfragen }
            }

            if c.gruppe { gruppe(c) }

            Section {
                Button { frage = .leeren } label: { Label { Text("Chat leeren").foregroundStyle(Farbe.text) } icon: { ChatInfo.symbolKreis("eraser") } }
                if c.gruppe && !c.istReisechat && c.mitglieder.contains(modell.ich) {
                    Button(role: .destructive) { frage = .verlassen } label: { Label { Text("Gruppe verlassen") } icon: { ChatInfo.symbolKreis("rectangle.portrait.and.arrow.right", farbe: Farbe.loeschen) } }
                } else {
                    Button(role: .destructive) { frage = .loeschen } label: { Label { Text("Chat löschen") } icon: { ChatInfo.symbolKreis("trash", farbe: Farbe.loeschen) } }
                }
            } footer: {
                if let fehler { Text(fehler).foregroundStyle(Farbe.loeschen) }
            }

            if !partner.isEmpty {
                Section {
                    Button { meldung = .person(partner, name: modell.name(partner)) } label: {
                        Label { Text("\(modell.name(partner)) melden").foregroundStyle(Farbe.text) } icon: { ChatInfo.symbolKreis("flag") }
                    }
                    if sicherheit.istBlockiert(partner) {
                        Button { Task { do { try await sicherheit.freigeben(partner) } catch { fehler = ChatModell.fehlerText(error, "Nicht freigegeben") } } } label: {
                            Label { Text("Nicht mehr blockieren").foregroundStyle(Farbe.text) } icon: { ChatInfo.symbolKreis("hand.raised.slash") }
                        }
                    } else {
                        Button(role: .destructive) { blockZiel = BlockZiel(uid: partner, name: modell.name(partner)) } label: {
                            Label { Text("\(modell.name(partner)) blockieren") } icon: { ChatInfo.symbolKreis("hand.raised", farbe: Farbe.loeschen) }
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(alignment: .top) {
            LinearGradient(colors: [kopfFarbe(c, partner: partner, aussehen: aussehen).opacity(schema == .dark ? 0.35 : 1), Color(uiColor: .systemGroupedBackground)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 460)
                .ignoresSafeArea()
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .ohneLeiste()
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { name = c.name; freunde.starten(uid: modell.ich) }
        .sheet(isPresented: $hinzufuegen) {
            MitgliedWahl(modell: modell, chat: c) { u in
                Task { do { try await modell.gruppeHinzufuegen(c, u) } catch { fehler = ChatModell.fehlerText(error, "Nicht hinzugefügt") } }
            }
        }
        .confirmationDialog(frageTitel(frage), isPresented: Binding(get: { frage != nil }, set: { if !$0 { frage = nil } }),
                            titleVisibility: .visible, presenting: frage) { f in
            Button(frageKnopf(f), role: .destructive) { ausfuehren(f, c) }
            Button("Abbrechen", role: .cancel) {}
        } message: { f in
            Text(frageText(f))
        }
        .meldenAblauf($meldung)
        .blockierenFrage($blockZiel)
        .navigationDestination(item: $kopfZiel) { z in
            switch z {
            case .suchen: ChatInfoSuche(modell: modell, g: g, cid: cid, springen: springen)
            case .orte: ChatGeteiltSeite(titel: titel(c), geteilt: geteilt, modell: modell, start: .orte, springen: springen)
            case .profil(let u): FremdesProfil(uid: u, ich: modell.ich)
            case .geteilt(let r): ChatGeteiltSeite(titel: titel(c), geteilt: geteilt, modell: modell, start: r, springen: springen)
            case .design: ChatDesignSeite(modell: modell, cid: cid)
            case .ton: ChatTonSeite(modell: modell, cid: cid)
            case .reisen: ChatReisenSeite(reisen: ChatInfo.gemeinsameReisen(c, ich: modell.ich, reisen: reisen))
            case .umfragen: ChatUmfragenSeite(umfragen: geteilt.umfragen, springen: springen)
            case .markiert: ChatMarkiertSeite(nachrichten: geteilt.markiert, cid: cid, modell: modell, springen: springen)
            case .reise(let k, let weg): ReiseVomChat(kopf: k, uid: modell.ich, weg: weg)
            }
        }
        .task(id: c.reise) { await reiseLaden(c) }
    }

    /// Gruppe direkt auf der Info-Seite (chiGrpHTML): Name mit „Speichern“, Mitglieder (antippen = Profil), Admin fügt hinzu/entfernt
    @ViewBuilder private func gruppe(_ c: Chat) -> some View {
        let darf = ChatGruppen.darfVerwalten(c, ich: modell.ich)
        if c.mitglieder.contains(modell.ich) {
            Section {
                HStack {
                    TextField(c.istReisechat ? "Name der Reise" : "Name der Gruppe", text: $name)
                        .focused($nameFokus)
                        .submitLabel(.done)
                        .onSubmit { umbenennen(c) }
                    Button("Speichern") { umbenennen(c); nameFokus = false }
                        .buttonStyle(.bordered)
                        .buttonBorderShape(.capsule)
                        .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines) == c.name)
                }
            }
        }
        Section {
            if darf && c.mitglieder.count < ChatGruppen.mitgliederMax {
                Button { hinzufuegen = true } label: { Label("Mitglied hinzufügen", systemImage: "person.badge.plus") }
            }
            ForEach(mitgliederSortiert(c), id: \.self) { u in
                let zeile = HStack(spacing: 12) {
                    PersonBild(uid: u, personen: modell.personen, name: modell.name(u), groesse: 36)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(u == modell.ich ? "Du" : modell.name(u)).foregroundStyle(Farbe.text)
                        if !c.istReisechat && c.admin == u { Text("Admin").font(.caption).foregroundStyle(Farbe.leise) }
                    }
                    Spacer()
                }
                Group {
                    if u == modell.ich { zeile } else { NavigationLink(value: ProfilZiel(uid: u)) { zeile } }
                }
                .swipeActions {
                    if darf && u != modell.ich {
                        Button("Entfernen", role: .destructive) { frage = .entfernen(u) }
                    }
                }
            }
        } header: {
            Text(c.istReisechat ? "\(c.mitglieder.count) Mitreisende" : "\(c.mitglieder.count) Mitglieder")
        } footer: {
            if c.istReisechat {
                Text("Alle Mitreisenden von „\(modell.titel(c, reisen: reisen))“ sind automatisch dabei. Wer die Reise verlässt, ist auch hier raus. Beobachter sind nicht im Reisechat.")
            }
        }
    }

    private func titel(_ c: Chat) -> String { modell.titel(c, reisen: reisen) }

    /// Reise des Reisechats: aus der Reisen-Liste, sonst einmal nachgeladen
    /// Kopf (Bild, Name, Untertitel, Kreise) als eigene Funktion: im ganzen List-Ausdruck schafft der Compiler die Typprüfung nicht mehr (18.12.2026)
    @ViewBuilder private func kopfAbschnitt(_ c: Chat, partner: String, gemeinsam: Int, reise: ReiseKopf?, laeuft: Bool, heute: String, stumm: Bool) -> some View {
    Section {
        VStack(spacing: 6) {
            if c.gruppe && c.mitglieder.contains(modell.ich) {
                GruppenBildWahl(chat: c, modell: modell) { fehler = $0 }
            } else {
                ChatBild(chat: c, ich: modell.ich, personen: modell.personen, groesse: 96)
            }
            Text(modell.titel(c, reisen: reisen)).font(.title2.weight(.semibold)).multilineTextAlignment(.center)
                .padding(.top, 6)
            Text(untertitel(c, partner: partner, gemeinsam: gemeinsam, reise: reise)).font(.subheadline).foregroundStyle(Farbe.leise)
                .multilineTextAlignment(.center)
            HStack(spacing: 0) {
                if c.istReisechat {
                    // Reisechat: erst die Reise (Karte, Planer), dann Suchen/Stumm – keine Orte-Karte (Orte unten unter „Geteilt“)
                    Button { if let reise { aufKarte?(reise.id, laeuft ? heute : nil) } } label: { kreisBild("map", "Karte") }
                        .buttonStyle(.borderless)
                        .disabled(reise == nil || aufKarte == nil)
                    Button { if let reise { kopfZiel = .reise(reise, .planer) } } label: { kreisBild("calendar", "Planer") }
                        .buttonStyle(.borderless)
                        .disabled(reise == nil)
                }
                Button { if let s = sucheStarten { s() } else { kopfZiel = .suchen } } label: { kreisBild("magnifyingglass", "Suchen") }
                    .buttonStyle(.borderless)
                if !partner.isEmpty {
                    Button { kopfZiel = .profil(partner) } label: { kreisBild("person", "Profil") }
                        .buttonStyle(.borderless)
                }
                if !c.istReisechat {
                    // Favorit an/aus statt Orte-Karte (Ferdinand 20.12.2026, IMG_3573; Orte mit Karte unter „Geteilt“ › Orte)
                    let fav = modell.favorit(c)
                    Button { modell.favorisieren(c, !fav, hinweisen: false) } label: { kreisBild(fav ? "star.fill" : "star", "Favorit", aktiv: fav) }
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier("chat-info-favorit")
                        .accessibilityValue(fav ? "an" : "aus")
                }
                Button { modell.stummSchalten(c) } label: { kreisBild(stumm ? "bell.slash.fill" : "bell", "Stumm", aktiv: stumm) }
                    .buttonStyle(.borderless)
            }
            .padding(.top, 14)
        }
        .frame(maxWidth: .infinity)
        .listRowBackground(Color.clear)
    }
    }

    @ViewBuilder private func geteiltAbschnitt(_ geteilt: ChatGeteilt) -> some View {
    Section {
        zeile("camera", "Fotos", "\(geteilt.fotos.count)") { .geteilt(.fotos) }
        zeile("mappin", "Orte", "\(geteilt.orte.count)") { .geteilt(.orte) }
        zeile("link", "Links", "\(geteilt.links.count)") { .geteilt(.links) }
        zeile("calendar", "Tage", "\(geteilt.tage.count)") { .geteilt(.tage) }
        // Stern aus der Fotoansicht (WhatsApp „Markierte Nachrichten“, 18.12.2026)
        zeile("star", "Markierte Nachrichten", "\(geteilt.markiert.count)") { .markiert }
    }
    }

    private func reiseKopf(_ c: Chat) -> ReiseKopf? {
        ChatInfo.gemeinsameReisen(c, ich: modell.ich, reisen: reisen).first ?? geladeneReise
    }

    /// Reisechat ohne Reisen-Liste (aus Karte, Banner, Profil): Reise-Dokument einmal lesen
    private func reiseLaden(_ c: Chat) async {
        guard c.istReisechat, !c.reise.isEmpty, ChatInfo.gemeinsameReisen(c, ich: modell.ich, reisen: reisen).isEmpty,
              geladeneReise?.id != c.reise else { return }
        geladeneReise = await ChatModell.reiseKopfLaden(c.reise)
    }

    /// Untertitel: Gruppe „(Reisechat · )N Mitglieder“; Zweier-Chat gemeinsame Reisen oder Freundschaft (frStLbl)
    private func untertitel(_ c: Chat, partner: String, gemeinsam: Int, reise: ReiseKopf?) -> String {
        if c.istReisechat {
            var teile = ["Reisechat"]
            if let reise {
                let z = ChatTeilen.zeitraum(reise.start, reise.ende)
                if !z.isEmpty { teile.append(z) }
            }
            teile.append(c.mitglieder.count == 1 ? "1 Mitreisender" : "\(c.mitglieder.count) Mitreisende")
            return teile.joined(separator: " · ")
        }
        if c.gruppe { return "\(c.mitglieder.count) Mitglieder" }
        if gemeinsam > 0 { return gemeinsam == 1 ? "1 gemeinsame Reise" : "\(gemeinsam) gemeinsame Reisen" }
        switch freunde.kreis.beziehung(partner) {
        case .freund: return "Freund"
        case .angefragt: return "Anfrage gesendet"
        case .anfrageAnMich: return "möchte mit dir befreundet sein"
        case .keine: return ""
        }
    }

    /// Farbfläche oben: Chat-Design-Hintergrund, sonst die Farbe der Person (chHue)
    private func kopfFarbe(_ c: Chat, partner: String, aussehen: ChatAussehen) -> Color {
        if let f = Color(chatHex: aussehen.hintergrund.hex) { return f }
        return Color(hue: PersonBild.ton(partner.isEmpty ? c.id : partner), saturation: 0.28, brightness: 0.96)
    }

    private func kreisBild(_ symbol: String, _ text: String, aktiv: Bool = false) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .fein(19)
                .foregroundStyle(aktiv ? Farbe.akzent : Farbe.text)
                .frame(width: 50, height: 50)
                .glassEffect(.regular.interactive(), in: Circle())
            Text(text).font(.caption).foregroundStyle(Farbe.text).lineLimit(1).fixedSize()
        }
        .frame(maxWidth: .infinity)
    }

    /// Zeile mit Pfeil wie ein NavigationLink, öffnet aber ein Ziel (kopfZiel) statt eines Ansichts-Links
    private func zeile(_ symbol: String, _ text: String, _ wert: String, ziel: @escaping () -> KopfZiel) -> some View {
        Button { kopfZiel = ziel() } label: {
            HStack {
                LabeledContent { Text(wert) } label: { Label { Text(text).foregroundStyle(Farbe.text) } icon: { ChatInfo.symbolKreis(symbol) } }
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    /// Zeilen-Symbol wie die Web-App: feines graues Symbol in hellgrauem Kreis
    static func symbolKreis(_ symbol: String, farbe: Color = Farbe.leise) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 13, weight: .light))
            .foregroundStyle(farbe)
            .frame(width: 30, height: 30)
            .background(farbe.opacity(0.12), in: .circle)
    }

    /// Gemeinsame Reisen (chiTrips): alle anderen Mitglieder sind in derselben Reise (Reisechat: seine Reise)
    static func gemeinsameReisen(_ c: Chat, ich: String, reisen: [ReiseKopf]) -> [ReiseKopf] {
        if c.istReisechat { return reisen.filter { $0.id == c.reise || ChatKennung.reisechat($0.id) == c.id } }
        let andere = c.gruppe ? c.mitglieder.filter { $0 != ich } : [c.partner(ich: ich)].filter { !$0.isEmpty }
        guard !andere.isEmpty else { return [] }
        return reisen.filter { r in !r.geloescht && !r.istZiel && andere.allSatisfy { r.mitglieder.contains($0) } }
    }

    private func mitgliederSortiert(_ c: Chat) -> [String] {
        c.mitglieder.sorted { a, b in
            let ra = (a == c.admin && !c.istReisechat) ? 0 : a == modell.ich ? 1 : 2
            let rb = (b == c.admin && !c.istReisechat) ? 0 : b == modell.ich ? 1 : 2
            if ra != rb { return ra < rb }
            return modell.name(a).localizedCaseInsensitiveCompare(modell.name(b)) == .orderedAscending
        }
    }

    private func umbenennen(_ c: Chat) {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard n != c.name else { return }
        Task { do { try await modell.gruppeUmbenennen(c, n) } catch { fehler = ChatModell.fehlerText(error, "Name nicht gespeichert") } }
    }

    private func frageTitel(_ f: Frage?) -> String {
        switch f {
        case .leeren: "Chat leeren?"
        case .loeschen: "Chat löschen?"
        case .verlassen: "Gruppe verlassen?"
        case .entfernen(let u): "\(modell.name(u)) entfernen?"
        case nil: ""
        }
    }
    private func frageKnopf(_ f: Frage) -> String {
        switch f { case .leeren: "Leeren"; case .loeschen: "Löschen"; case .verlassen: "Verlassen"; case .entfernen: "Entfernen" }
    }
    private func frageText(_ f: Frage) -> String {
        switch f {
        case .leeren: "Alle bisherigen Nachrichten verschwinden nur für dich. Neue Nachrichten siehst du wie gewohnt."
        case .loeschen: "Der Chat verschwindet aus deiner Liste, alle Nachrichten nur für dich. Schreibt jemand neu, taucht er wieder auf."
        case .verlassen: "Du siehst den Verlauf danach nicht mehr. Andere müssen dich neu hinzufügen."
        case .entfernen: "Die Person sieht die Gruppe danach nicht mehr."
        }
    }
    private func ausfuehren(_ f: Frage, _ c: Chat) {
        switch f {
        case .leeren: modell.leeren(c, loeschen: false)
        case .loeschen: modell.leeren(c, loeschen: true); zurListe()
        case .verlassen:
            Task {
                do { try await modell.gruppeVerlassen(c); zurListe() }
                catch { fehler = ChatModell.fehlerText(error, "Verlassen") }
            }
        case .entfernen(let u):
            Task { do { try await modell.gruppeEntfernen(c, u) } catch { fehler = ChatModell.fehlerText(error, "Nicht entfernt") } }
        }
    }

    /// Links aus Texten (wie chiLinks: http/https), neueste zuerst, ohne Doppelte
    static func links(_ L: [ChatNachricht]) -> [String] {
        guard let d = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return [] }
        var aus: [String] = []
        for m in L.reversed() where !m.text.isEmpty {
            for r in d.matches(in: m.text, range: NSRange(m.text.startIndex..., in: m.text)) {
                if let u = r.url, ["http", "https"].contains(u.scheme ?? ""), !aus.contains(u.absoluteString) { aus.append(u.absoluteString) }
            }
        }
        return aus
    }
}

/// Freunde, die noch nicht in der Gruppe sind (chGrpAddOpen)
struct MitgliedWahl: View {
    let modell: ChatModell
    let chat: Chat
    let waehlen: (String) -> Void
    @Environment(\.dismiss) private var schliessen
    private var freunde: FreundeModell { .shared }

    var body: some View {
        let kandidaten = freunde.kreis.freunde.filter { !chat.mitglieder.contains($0) && !Sicherheit.shared.istBlockiert($0) }
        NavigationStack {
            List {
                if kandidaten.isEmpty {
                    Text("Alle deine Freunde sind schon in der Gruppe.").foregroundStyle(Farbe.leise)
                }
                ForEach(kandidaten, id: \.self) { u in
                    Button { waehlen(u); schliessen() } label: {
                        HStack(spacing: 12) {
                            PersonBild(uid: u, personen: modell.personen, name: modell.name(u), groesse: 40)
                            Text(modell.name(u)).foregroundStyle(Farbe.text)
                        }
                    }
                }
            }
            .navigationTitle("Zur Gruppe hinzufügen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }.tint(Farbe.text) } }
        }
        .presentationDetents([.medium, .large])
        .blattGrund()
        .task { freunde.starten(uid: modell.ich) }
        .onAppear { modell.personen.beobachten(freunde.kreis.freunde) }
    }
}

// Xcode-Vorschau mit Beispieldaten ohne Firebase (ChatVorschau.swift)
#Preview("Chat-Info") { ChatBeispiel.ansicht("chat-info") }
#Preview("Gruppen-Info") { ChatBeispiel.ansicht("chat-info-gruppe") }
