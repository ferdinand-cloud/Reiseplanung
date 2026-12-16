import SwiftUI
import YovamoKern

/// Neuer Chat bzw. neue Gruppe als Bereich von unten (Web: „Neuer Chat“, chGrpNew – Entwurf B):
/// Freunde mit Suche; im Gruppen-Modus Kreis-Häkchen, Gewählte als Bilder oben, Name optional, Hauptaktion unten volle Breite.
struct NeuerChat: View {
    let modell: ChatModell
    let gruppe: Bool
    /// geöffnet werden soll diese Chat-ID
    let oeffnen: (String) -> Void
    @Environment(\.dismiss) private var schliessen
    @State private var suche = ""
    @State private var gewaehlt: [String] = []
    @State private var name = ""
    @State private var erstellt = false
    @State private var fehler: String?
    /// Umschalter Freunde | Gruppen (chgrptab): Freundesgruppe ganz an/ab (chgrpfg)
    @State private var reiterGruppen = false
    private var freunde: FreundeModell { .shared }
    private var freundesgruppen: [Freundesgruppe] {
        let f = Set(freunde.kreis.freunde)
        return AnkuendigenModell.shared.gruppen.compactMap { g in
            let m = g.mitglieder.filter { f.contains($0) }
            return m.isEmpty ? nil : Freundesgruppe(id: g.id, name: g.name, mitglieder: m)
        }
    }

    var body: some View {
        let alle = freunde.kreis.freunde.filter { $0 != modell.ich && !Sicherheit.shared.istBlockiert($0) }
            .sorted { modell.name($0).localizedCaseInsensitiveCompare(modell.name($1)) == .orderedAscending }
        let q = suche.trimmingCharacters(in: .whitespaces)
        let liste = q.isEmpty ? alle : alle.filter { ChatLogik.passt(modell.name($0), suche: q) }
        NavigationStack {
            List {
                if gruppe {
                    Section {
                        TextField("Name der Gruppe (optional)", text: $name)
                            .onChange(of: name) { if name.count > ChatGruppen.nameMax { name = String(name.prefix(ChatGruppen.nameMax)) } }
                        if !gewaehlt.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 14) {
                                    ForEach(gewaehlt, id: \.self) { u in
                                        Button { umschalten(u) } label: {
                                            VStack(spacing: 4) {
                                                PersonBild(uid: u, personen: modell.personen, name: modell.name(u), groesse: 48)
                                                    .overlay(alignment: .topTrailing) {
                                                        Image(systemName: "xmark.circle.fill")
                                                            .symbolRenderingMode(.palette)
                                                            .foregroundStyle(.white, Farbe.leise)
                                                    }
                                                Text(modell.name(u)).font(.caption2).lineLimit(1).frame(width: 56)
                                            }
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel("\(modell.name(u)) entfernen")
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    } footer: {
                        Text("\(gewaehlt.count) gewählt")
                    }
                }
                if gruppe && !freundesgruppen.isEmpty {
                    Picker("Auswahl", selection: $reiterGruppen) {
                        Text("Freunde").tag(false)
                        Text("Gruppen").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                if gruppe && reiterGruppen && !freundesgruppen.isEmpty {
                    Section {
                        ForEach(freundesgruppen) { g in
                            let an = g.mitglieder.allSatisfy { gewaehlt.contains($0) }
                            Button {
                                if an { gewaehlt.removeAll { g.mitglieder.contains($0) } }
                                else { for u in g.mitglieder where !gewaehlt.contains(u) { gewaehlt.append(u) } }
                            } label: {
                                HStack(spacing: 12) {
                                    ZStack(alignment: .bottomTrailing) {
                                        PersonBild(uid: g.mitglieder[0], personen: modell.personen, name: modell.name(g.mitglieder[0]), groesse: 40)
                                        if g.mitglieder.count > 1 {
                                            Text("+\(g.mitglieder.count - 1)").font(.caption2.weight(.semibold))
                                                .padding(3).background(Farbe.feld, in: .circle).offset(x: 6, y: 4)
                                        }
                                    }
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(g.name).foregroundStyle(Farbe.text)
                                        Text(g.mitglieder.map { modell.name($0) }.joined(separator: ", "))
                                            .font(.caption).foregroundStyle(Farbe.leise).lineLimit(1)
                                    }
                                    Spacer()
                                    Image(systemName: an ? "checkmark.circle.fill" : "circle")
                                        .font(.title3.weight(.light))
                                        .foregroundStyle(an ? Farbe.akzent : Farbe.leise)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(an ? .isSelected : [])
                        }
                    }
                } else {
                Section {
                    if !freunde.bereit {
                        ProgressView()
                    } else if alle.isEmpty {
                        Text("Chatten kannst du mit Freunden. Sobald ihr befreundet seid, erscheinen sie hier.")
                            .foregroundStyle(Farbe.leise)
                    }
                    ForEach(liste, id: \.self) { u in
                        Button { gruppe ? umschalten(u) : oeffne(u) } label: {
                            HStack(spacing: 12) {
                                PersonBild(uid: u, personen: modell.personen, name: modell.name(u), groesse: 40)
                                Text(modell.name(u)).foregroundStyle(Farbe.text)
                                Spacer()
                                if gruppe {
                                    Image(systemName: gewaehlt.contains(u) ? "checkmark.circle.fill" : "circle")
                                        .font(.title3.weight(.light))
                                        .foregroundStyle(gewaehlt.contains(u) ? Farbe.akzent : Farbe.leise)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(gruppe && gewaehlt.contains(u) ? .isSelected : [])
                    }
                }
                }
            }
            .searchable(text: $suche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Freunde suchen")
            .navigationTitle(gruppe ? "Neue Gruppe" : "Neuer Chat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }.tint(Farbe.text)
                }
            }
            .safeAreaBar(edge: .bottom) {
                if gruppe {
                    VStack(spacing: 6) {
                        if let fehler { Text(fehler).font(.caption).foregroundStyle(Farbe.loeschen) }
                        Button { erstellen() } label: {
                            Text(gewaehlt.count >= 2 ? "Gruppe mit \(gewaehlt.count) Freunden erstellen" : "Mindestens 2 Freunde auswählen")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.glassProminent)
                        .disabled(gewaehlt.count < 2 || gewaehlt.count >= ChatGruppen.mitgliederMax || erstellt)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
                }
            }
        }
        .task {
            freunde.starten(uid: modell.ich)
        }
        .onChange(of: freunde.kreis.freunde) { modell.personen.beobachten(freunde.kreis.freunde) }
        .onAppear { modell.personen.beobachten(freunde.kreis.freunde) }
    }

    private func umschalten(_ u: String) {
        withAnimation(.smooth(duration: 0.3)) {
            if let i = gewaehlt.firstIndex(of: u) { gewaehlt.remove(at: i) } else { gewaehlt.append(u) }
        }
    }

    private func oeffne(_ u: String) {
        let cid = ChatKennung.zweier(modell.ich, u)
        schliessen()
        oeffnen(cid)
    }

    private func erstellen() {
        erstellt = true
        fehler = nil
        Task {
            do {
                let cid = try await modell.gruppeErstellen(auswahl: gewaehlt, name: name)
                schliessen()
                oeffnen(cid)
            } catch {
                erstellt = false
                fehler = ChatModell.fehlerText(error, "Gruppe nicht erstellt")
            }
        }
    }
}

/// „+“ in der Übersicht wie die Web-App (chNewStart): Seite von rechts mit Feld „An: Name“, Zeile „Neue Gruppe“,
/// Hinweis; beim Tippen erscheinen passende Freunde und bisherige Chatpartner (chCands/chNewMatch), antippen öffnet den Chat.
struct NeuerChatSeite: View {
    let modell: ChatModell
    /// „Leute finden“, solange es noch keine Freunde gibt (Web: openfriends)
    var leuteFinden: () -> Void = {}
    let oeffnen: (String) -> Void
    @State private var name = ""
    @State private var gruppe = false
    /// gewählter Freund (chNewU) und erste Nachricht
    @State private var gewaehlt: String?
    @State private var text = ""
    @State private var sendet = false
    @State private var fehler: String?
    @FocusState private var textFokus: Bool
    /// Breite der Seite: das Feld „An:“ füllt die Zeile neben Zurück wie die Web-App (feste Breite; links als topBarLeading
    /// rutschte es zu breit ins „…“-Menü, Bild 13.12.)
    @State private var breite: CGFloat = 390
    @State private var hinweis: String?
    @FocusState private var fokus: Bool
    private var freunde: FreundeModell { .shared }

    /// Freunde und alle, mit denen es schon einen Zweier-Chat gibt
    private var kandidaten: [String] {
        var L: [String] = []
        for u in freunde.kreis.freunde where !L.contains(u) { L.append(u) }
        for c in modell.chats where !c.gruppe {
            let u = c.partner(ich: modell.ich)
            if !u.isEmpty && !L.contains(u) { L.append(u) }
        }
        return L.filter { $0 != modell.ich && !Sicherheit.shared.istBlockiert($0) }
    }

    var body: some View {
        let q = name.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "@", with: "")
        let treffer = q.isEmpty ? [] : kandidaten.filter { ChatLogik.passt(modell.name($0), suche: q) }
            .sorted { modell.name($0).localizedCaseInsensitiveCompare(modell.name($1)) == .orderedAscending }
        List {
            if kandidaten.isEmpty {
                // wie renderChNew ohne Kandidaten
                Section {
                    Text("Du hast noch keine Freunde. Chatten kannst du nur mit Freunden.")
                        .foregroundStyle(Farbe.leise)
                    Button("Leute finden", action: leuteFinden)
                }
            } else if q.isEmpty {
                Section {
                    // „Neue Gruppe“ erst ab zwei Freunden (Web: FR.friends.length >= 2)
                    if freunde.kreis.freunde.count >= 2 {
                        Button { gruppe = true } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "person.2").fein(17).foregroundStyle(Farbe.akzent)
                                    .frame(width: 38, height: 38).background(Farbe.akzent.opacity(0.12), in: Circle())
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("Neue Gruppe").foregroundStyle(Farbe.text)
                                    Text("Mit mehreren Freunden chatten").font(.caption).foregroundStyle(Farbe.leise)
                                }
                            }
                        }
                    }
                } footer: {
                    Text("Gib den Namen eines Freundes ein.")
                }
            } else {
                Section {
                    if treffer.isEmpty { Text("Kein Freund mit diesem Namen. Chatten kannst du nur mit Freunden.").foregroundStyle(Farbe.leise) }
                    ForEach(treffer.prefix(30), id: \.self) { u in
                        // wie chNewPick: Name ins Feld, weiter zur Nachricht unten (besteht der Chat schon, direkt öffnen)
                        Button {
                            if modell.chat(ChatKennung.zweier(modell.ich, u)) != nil { oeffnen(ChatKennung.zweier(modell.ich, u)); return }
                            gewaehlt = u; name = modell.name(u); textFokus = true
                        } label: {
                            HStack(spacing: 12) {
                                PersonBild(uid: u, personen: modell.personen, name: modell.name(u), groesse: 38)
                                // Unterzeile wie Web: besteht der Chat schon, „Chat öffnen“, sonst „Neuer Chat“
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(modell.name(u)).foregroundStyle(Farbe.text)
                                    Text(modell.chat(ChatKennung.zweier(modell.ich, u)) != nil ? "Chat öffnen" : "Neuer Chat")
                                        .font(.caption).foregroundStyle(Farbe.leise)
                                }
                            }
                        }
                    }
                }
            }
        }
        .ohneLeiste()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                HStack(spacing: 6) {
                    Text("An:").foregroundStyle(Farbe.leise)
                    TextField("Name", text: $name)
                        .focused($fokus)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.next)
                        .onSubmit { if treffer.count == 1 { oeffnen(ChatKennung.zweier(modell.ich, treffer[0])) } }
                }
                .padding(.horizontal, 14)
                .frame(width: max(160, breite - 120), height: 38, alignment: .leading)
                .glassEffect(.regular.interactive(), in: Capsule())
            }
            .sharedBackgroundVisibility(.hidden)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { breite = $0 }
        .onChange(of: name) { _, n in if let g = gewaehlt, n != modell.name(g) { gewaehlt = nil } }
        // Nachrichtenleiste wie im Chat (Web: chIn unter „Neuer Chat“), Senden legt den Chat an und öffnet ihn
        .safeAreaBar(edge: .bottom) {
                // gleiche Leiste wie im Chat (+ · Feld · Mikrofon/Senden); + und Mikrofon brauchen einen offenen Chat (Web: Toast)
                HStack(spacing: 8) {
                    Button { erstFreund() } label: {
                        Image(systemName: "plus").font(.system(size: 17, weight: .regular)).frame(width: 38, height: 38)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .accessibilityLabel("Mehr: Fotos, Ort, Abstimmung …")
                    TextField(gewaehlt == nil ? "Nachricht" : "Nachricht an \(name)", text: $text, axis: .vertical)
                        .lineLimit(1...5)
                        .focused($textFokus)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .glassEffect(.regular, in: .rect(cornerRadius: 20))
                    if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Button { erstFreund() } label: {
                            Image(systemName: "mic").font(.system(size: 17, weight: .regular)).frame(width: 38, height: 38)
                        }
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                        .accessibilityLabel("Sprachnachricht")
                    } else {
                        Button { gewaehlt == nil ? erstFreund() : ersteSenden() } label: {
                            Image(systemName: "arrow.up").font(.system(size: 16, weight: .semibold))
                                .frame(width: 38, height: 38)
                        }
                        .buttonStyle(.glassProminent)
                        .buttonBorderShape(.circle)
                        .disabled(sendet)
                        .accessibilityLabel("Senden")
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 8)
            // Hinweis über der Leiste als Auflage: die Leiste behält ihre Höhe (kein Nachrechnen der Seite)
            .overlay(alignment: .top) {
                if let h = hinweis {
                    Text(h)
                        .font(.footnote)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .glassEffect(.regular, in: Capsule())
                        .fixedSize()
                        .offset(y: -44)
                        .allowsHitTesting(false)
                }
            }
        }
        .alert(fehler ?? "", isPresented: Binding(get: { fehler != nil }, set: { if !$0 { fehler = nil } })) {
            Button("OK", role: .cancel) {}
        }
        .sheet(isPresented: $gruppe) { NeuerChat(modell: modell, gruppe: true, oeffnen: oeffnen) }
        .task { freunde.starten(uid: modell.ich) }
        .onChange(of: freunde.kreis.freunde, initial: true) { modell.personen.beobachten(freunde.kreis.freunde) }
        .onAppear { fokus = true }
    }

    /// wie chSend/chPlus im Web bei „Neuer Chat“ ohne offenen Chat: Hinweis, Fokus ins Feld „An:“
    private func erstFreund() {
        let h = gewaehlt == nil ? "Gib zuerst oben den Namen eines Freundes ein" : "Schick zuerst eine Nachricht, dann ist der Chat offen"
        hinweis = h
        if gewaehlt == nil { fokus = true }
        Task {
            try? await Task.sleep(for: .seconds(2.6))
            if hinweis == h { hinweis = nil }
        }
    }

    private func ersteSenden() {
        guard let u = gewaehlt, FirebaseStart.an else { return }
        if Wortfilter.anstoessig(text) { fehler = Wortfilter.hinweis; return }
        sendet = true
        Task {
            defer { sendet = false }
            do { let cid = try await modell.ersteNachricht(an: u, text: text); text = ""; oeffnen(cid) }
            catch { fehler = "Nachricht nicht gesendet" }
        }
    }
}

// Xcode-Vorschau mit Beispieldaten ohne Firebase (ChatVorschau.swift)
#Preview("Neuer Chat") { ChatBeispiel.ansicht("chat-neu") }
