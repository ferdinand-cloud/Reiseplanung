import SwiftUI
import YovamoKern

/// Chat-Info wie WhatsApp (Web `08b-chat-info.js`, M2): großes Bild, Name, Geteilt (Fotos, Links, Orte),
/// Gruppe (Name, Mitglieder, Admin, Hinzufügen/Entfernen, Verlassen), Stumm, Leeren, Löschen; im Zweier-Chat Melden/Blockieren.
struct ChatInfo: View {
    let cid: String
    let modell: ChatModell
    let g: GespraechModell
    let reisen: [ReiseKopf]
    let zurListe: () -> Void
    @State private var name = ""
    @State private var hinzufuegen = false
    @State private var frage: Frage?
    @State private var meldung: Meldung?
    @State private var blockZiel: BlockZiel?
    @State private var fehler: String?
    @FocusState private var nameFokus: Bool
    private var sicherheit: Sicherheit { .shared }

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
        let e = modell.einstellung(c)
        let sichtbar = g.nachrichten.filter { !e.verborgen.contains($0.id) && !(e.geleert > 0 && $0.at <= e.geleert) && $0.system == nil }
        let fotos = sichtbar.reversed().flatMap { $0.album }
        let orte = sichtbar.reversed().compactMap { $0.ort }
        let links = ChatInfo.links(sichtbar)
        let partner = c.gruppe ? "" : c.partner(ich: modell.ich)
        return List {
            Section {
                VStack(spacing: 10) {
                    ChatBild(chat: c, ich: modell.ich, personen: modell.personen, groesse: 96)
                    Text(modell.titel(c, reisen: reisen)).font(.title2.weight(.semibold)).multilineTextAlignment(.center)
                    if c.gruppe {
                        Text((c.istReisechat ? "Reisechat · " : "Gruppe · ") + "\(c.mitglieder.count) Mitglieder")
                            .font(.subheadline).foregroundStyle(Farbe.leise)
                    }
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }

            if c.gruppe && c.mitglieder.contains(modell.ich) {
                Section("Name") {
                    TextField(c.istReisechat ? "Name der Reise" : "Gruppe", text: $name)
                        .focused($nameFokus)
                        .submitLabel(.done)
                        .onSubmit { umbenennen(c) }
                        .onChange(of: nameFokus) { if !nameFokus { umbenennen(c) } }
                }
            }

            if !fotos.isEmpty || !orte.isEmpty || !links.isEmpty {
                Section("Geteilt") {
                    if !fotos.isEmpty {
                        let spalten = Array(repeating: GridItem(.flexible(), spacing: 3), count: 4)
                        LazyVGrid(columns: spalten, spacing: 3) {
                            ForEach(fotos.prefix(24), id: \.id) { f in
                                Color.clear
                                    .aspectRatio(1, contentMode: .fit)
                                    .overlay { DatenBild(datenURL: f.vorschau) }
                                    .clipShape(.rect(cornerRadius: 6))
                            }
                        }
                        .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
                    }
                    ForEach(orte.prefix(20)) { o in
                        Label(o.name.isEmpty ? "Ort" : o.name, systemImage: "mappin.and.ellipse")
                    }
                    ForEach(links.prefix(20), id: \.self) { l in
                        if let u = URL(string: l) {
                            Link(destination: u) { Label(u.host() ?? l, systemImage: "link") }
                        }
                    }
                }
            }

            if c.gruppe {
                Section("Mitglieder") {
                    if ChatGruppen.darfVerwalten(c, ich: modell.ich) {
                        Button { hinzufuegen = true } label: { Label("Hinzufügen", systemImage: "person.badge.plus") }
                    }
                    ForEach(mitgliederSortiert(c), id: \.self) { u in
                        HStack(spacing: 12) {
                            PersonBild(uid: u, personen: modell.personen, name: modell.name(u), groesse: 36)
                            Text(u == modell.ich ? "Du" : modell.name(u))
                            Spacer()
                            if !c.istReisechat && c.admin == u {
                                Text("Admin").font(.caption).foregroundStyle(Farbe.leise)
                            }
                        }
                        .swipeActions {
                            if ChatGruppen.darfVerwalten(c, ich: modell.ich) && u != modell.ich {
                                Button("Entfernen", role: .destructive) { frage = .entfernen(u) }
                            }
                        }
                    }
                }
            }

            Section {
                Toggle(isOn: Binding(get: { modell.stumm(c) }, set: { _ in modell.stummSchalten(c) })) {
                    Label("Stumm", systemImage: "bell.slash")
                }
                Button { modell.archivieren(c, !e.archiviert) } label: {
                    Label(e.archiviert ? "Aus dem Archiv holen" : "Archivieren", systemImage: "archivebox")
                }
                Button { modell.fixieren(c, e.fixiertAt == 0) } label: {
                    Label(e.fixiertAt == 0 ? "Fixieren" : "Nicht mehr fixieren", systemImage: e.fixiertAt == 0 ? "pin" : "pin.slash")
                }
            }

            Section {
                if !partner.isEmpty {
                    Button { meldung = .person(partner, name: modell.name(partner)) } label: {
                        Label("\(modell.name(partner)) melden", systemImage: "flag")
                    }
                    if sicherheit.istBlockiert(partner) {
                        Button { Task { try? await sicherheit.freigeben(partner) } } label: {
                            Label("Nicht mehr blockieren", systemImage: "hand.raised.slash")
                        }
                    } else {
                        Button(role: .destructive) { blockZiel = BlockZiel(uid: partner, name: modell.name(partner)) } label: {
                            Label("\(modell.name(partner)) blockieren", systemImage: "hand.raised")
                        }
                    }
                }
                Button(role: .destructive) { frage = .leeren } label: { Label("Chat leeren", systemImage: "eraser") }
                Button(role: .destructive) { frage = .loeschen } label: { Label("Chat löschen", systemImage: "trash") }
                if c.gruppe && !c.istReisechat && c.mitglieder.contains(modell.ich) {
                    Button(role: .destructive) { frage = .verlassen } label: { Label("Gruppe verlassen", systemImage: "rectangle.portrait.and.arrow.right") }
                }
            } footer: {
                if let fehler { Text(fehler).foregroundStyle(Farbe.loeschen) }
            }
        }
        .ohneLeiste()
        .navigationTitle(c.gruppe ? "Gruppeninfo" : "Kontaktinfo")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { name = c.name }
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
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } } }
        }
        .presentationDetents([.medium, .large])
        .task { freunde.starten(uid: modell.ich) }
        .onAppear { modell.personen.beobachten(freunde.kreis.freunde) }
    }
}
