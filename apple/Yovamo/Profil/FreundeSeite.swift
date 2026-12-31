import SwiftUI
import FirebaseFirestore
import YovamoKern

// Zuständig: Fotos/Profil-Thread (Abgleich 16.12.2026). Freunde-Seite wie Web `friendsPageHTML` (05-export-offline.js):
// oben Umschalter Freunde | Gruppen, „Leute hinzufügen“ bzw. „Neue Gruppe“; Freunde mit Reitern Freunde · Abos · Anfragen,
// Suchfeld, je Freund Knopf „Gruppen“ (blau = in einer Gruppe) und ⋯ (Abonniert, Freundschaft beenden); Gruppen privat
// in `users/{ich}/fgroups/{id}` {n, m, at} (gelesen über AnkuendigenModell.shared.gruppen).
// Seite mit Zurück (Push) → kein × (Ferdinand 13.12. 20:44); Hinzufügen steht deshalb rechts statt links.

/// Leute suchen (Web searchHTML, accview search): Benutzername-Präfix, „Per Link einladen“
struct LeuteSuchenZiel: Hashable {}

/// Freundesgruppe bearbeiten bzw. neu (id leer); `mit` = Vorauswahl („Neue Gruppe mit @x“)
struct GruppeZiel: Identifiable, Hashable {
    let id: String
    var mit: [String] = []
}

struct FreundeSeite: View {
    let uid: String
    enum Haupt: Hashable { case freunde, gruppen }
    /// Start auf „Gruppen“ (Chat-Filter › Gruppen bearbeiten, 19.12.2026)
    var start: Haupt = .freunde
    @State private var gestartet = false
    enum Reiter: Hashable { case freunde, abos, anfragen }
    @State private var haupt = Haupt.freunde
    @State private var reiter = Reiter.freunde
    @State private var filter = ""
    @State private var gruppe: GruppeZiel?
    @State private var beenden: String?
    @State private var fehler: String?
    private var m: FreundeModell { .shared }
    private var abo: AboModell { .shared }
    /// „Enge Freunde“ immer zuerst, auch ohne Mitglieder (Ferdinand 19.12.2026, Web fgAll)
    private var gruppen: [Freundesgruppe] { GruppenSpeicher.mitEngen(AnkuendigenModell.shared.gruppen) }

    var body: some View {
        List {
            if haupt == .freunde { freundeTeil } else { gruppenTeil }
        }
        .listStyle(.insetGrouped)
        .onAppear { if !gestartet { gestartet = true; haupt = start } }
        .animation(.snappy, value: haupt)
        .animation(.snappy, value: reiter)
        .navigationTitle(haupt == .freunde ? "Freunde" : "Gruppen")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                Picker("Ansicht", selection: $haupt) {
                    Text("Freunde").tag(Haupt.freunde)
                    Text("Gruppen").tag(Haupt.gruppen)
                }
                .pickerStyle(.segmented)
                .fixedSize()
            }
            ToolbarItem(placement: .topBarTrailing) {
                if haupt == .freunde {
                    NavigationLink(value: LeuteSuchenZiel()) {
                        Image(systemName: "person.badge.plus").foregroundStyle(Farbe.text)
                    }
                    .accessibilityLabel("Leute hinzufügen")
                } else if !m.kreis.freunde.isEmpty {
                    Button { gruppe = GruppeZiel(id: "") } label: { Image(systemName: "plus").foregroundStyle(Farbe.text) }
                        .accessibilityLabel("Neue Gruppe")
                }
            }
        }
        .searchable(text: $filter, prompt: reiter == .abos ? "Abos durchsuchen" : reiter == .anfragen ? "Anfragen durchsuchen" : "Freunde durchsuchen")
        .textInputAutocapitalization(.never)
        .navigationDestination(for: LeuteSuchenZiel.self) { _ in LeuteSuchen(uid: uid) }
        .sheet(item: $gruppe) { g in Group { GruppeBearbeiten(ich: uid, ziel: g) }.blattGrund() }
        .confirmationDialog("Freundschaft beenden?", isPresented: Binding(get: { beenden != nil }, set: { if !$0 { beenden = nil } }), titleVisibility: .visible) {
            Button("Freundschaft beenden", role: .destructive) {
                if let u = beenden { Task { fehler = await m.beenden(u) } }
            }
        } message: {
            Text("Ihr seht danach keine Inhalte mit der Sichtbarkeit „Freunde“ mehr voneinander und könnt nicht mehr chatten.")
        }
        .alert("Freunde", isPresented: Binding(get: { fehler != nil }, set: { if !$0 { fehler = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(fehler ?? "") }
        .task { AnkuendigenModell.shared.starten(ich: uid) }
    }

    // MARK: Freunde · Abos · Anfragen (frTilesHTML/friendsHTML)

    private var abos: [String] {
        let f = Set(m.kreis.freunde)
        return abo.abos.creator.filter { !f.contains($0) }.sorted(by: Self.nachName)
    }

    private func liste(_ r: Reiter) -> [String] {
        switch r {
        case .freunde: m.kreis.freunde.sorted(by: Self.nachName)
        case .abos: abos
        case .anfragen: m.kreis.anMich
        }
    }

    private func passt(_ u: String) -> Bool {
        let q = Gemerkt.norm(filter.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "^@", with: "", options: .regularExpression))
        return q.isEmpty || Gemerkt.norm(ProfilLader.shared.name(u)).contains(q)
    }

    static func nachName(_ a: String, _ b: String) -> Bool {
        ProfilLader.shared.name(a).localizedCaseInsensitiveCompare(ProfilLader.shared.name(b)) == .orderedAscending
    }

    @ViewBuilder private var freundeTeil: some View {
        Section {
            Picker("Liste", selection: $reiter) {
                Text("Freunde \(m.kreis.freunde.count)").tag(Reiter.freunde)
                Text("Abos \(abos.count)").tag(Reiter.abos)
                Text(m.kreis.anMich.isEmpty ? "Anfragen" : "Anfragen \(m.kreis.anMich.count)").tag(Reiter.anfragen)
            }
            .pickerStyle(.segmented)
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets())
        }
        let l = liste(reiter).filter(passt)
        Section {
            if liste(reiter).isEmpty {
                Text(leerText).font(.subheadline).foregroundStyle(Farbe.leise)
            } else if l.isEmpty {
                Text("Niemand mit diesem Namen.").font(.subheadline).foregroundStyle(Farbe.leise)
            }
            ForEach(l, id: \.self) { u in
                switch reiter {
                case .freunde: freundZeile(u)
                case .abos: aboZeile(u)
                case .anfragen: anfrageZeile(u)
                }
            }
        } footer: {
            if reiter != .anfragen {
                Text(reiter == .abos
                     ? "Wen du abonniert hast, sieht nur du. Abonnierte siehst du in Entdecken, ihr könnt aber nicht zusammen Reisen planen oder chatten."
                     : "Nur Freunde sehen Inhalte mit der Sichtbarkeit „Freunde“, können mit dir chatten und zu Reisen eingeladen werden. Abonnierte Freunde erscheinen in Entdecken – ob du jemanden abonniert hast, sieht nur du.")
            }
        }
    }

    private var leerText: String {
        switch reiter {
        case .freunde: "Noch keine Freunde. Such Leute über ihren Benutzernamen oder schick deinen Einladungslink."
        case .abos: "Du hast noch keine Creator abonniert. Creator findest du über die Suche – ihre öffentlichen Beiträge erscheinen dann in Entdecken."
        case .anfragen: "Keine offenen Anfragen. Wer mit dir befreundet sein möchte, erscheint hier."
        }
    }

    private func person(_ u: String, _ unter: String) -> some View {
        NavigationLink(value: ProfilZiel(uid: u)) {
            HStack(spacing: 12) {
                ProfilBild(uid: u, groesse: 44)
                VStack(alignment: .leading, spacing: 1) {
                    let n = ProfilLader.shared.name(u)
                    Text(n.isEmpty ? "…" : "@\(n)").font(.system(size: 16, weight: .medium)).foregroundStyle(Farbe.text).lineLimit(1)
                    Text(unter).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(1)
                }
                Spacer(minLength: 0)
            }
        }
        .buttonStyle(.plain)
    }

    private func rundKnopf(_ symbol: String, an: Bool = false) -> some View {
        Image(systemName: symbol).font(.system(size: 14, weight: .medium))
            .foregroundStyle(an ? Farbe.akzent : Farbe.text)
            .frame(width: 34, height: 34)
            .background(an ? Farbe.akzent.opacity(0.14) : Farbe.feld, in: Circle())
    }

    /// Freund: Name, „Freund · nicht abonniert“; Knopf Gruppen (fgfor, blau = in einer Gruppe) und ⋯ (frmenu)
    private func freundZeile(_ u: String) -> some View {
        let drin = gruppen.filter { $0.mitglieder.contains(u) }
        let aboAn = abo.an(u)
        return HStack(spacing: 8) {
            person(u, aboAn ? "Freund" : "Freund · nicht abonniert")
            Menu {
                Section("Gruppen für @\(ProfilLader.shared.name(u))") {
                    ForEach(gruppen) { g in
                        Toggle(g.name, isOn: Binding(get: { g.mitglieder.contains(u) }, set: { an in
                            Task { fehler = await GruppenSpeicher.mitglied(ich: uid, gruppe: g, person: u, an: an) }
                        }))
                    }
                }
                Button("Neue Gruppe", systemImage: "plus") { gruppe = GruppeZiel(id: "", mit: [u]) }
            } label: { rundKnopf("person.2", an: !drin.isEmpty) }
            .menuActionDismissBehavior(.disabled)
            .accessibilityLabel("Gruppen für @\(ProfilLader.shared.name(u))")
            Menu {
                Toggle("Abonniert", isOn: Binding(get: { aboAn }, set: { an in Task { fehler = await abo.setzen(u, an: an) } }))
                Toggle("Enger Freund", isOn: Binding(get: { GruppenSpeicher.istEngerFreund(u) },
                                                     set: { an in Task { fehler = await GruppenSpeicher.engerFreund(ich: uid, person: u, an: an) } }))
                Button("Freundschaft beenden", systemImage: "person.badge.minus", role: .destructive) { beenden = u }
            } label: { rundKnopf("ellipsis") }
            .accessibilityLabel("Mehr zu @\(ProfilLader.shared.name(u))")
        }
        .buttonStyle(.borderless)
    }

    private func aboZeile(_ u: String) -> some View {
        HStack(spacing: 8) {
            person(u, "Creator · abonniert")
            AboKnopf(uid: u).controlSize(.small)
        }
        .buttonStyle(.borderless)
    }

    /// Anfrage: ✕ ablehnen, ✓ annehmen (fr-yn)
    private func anfrageZeile(_ u: String) -> some View {
        HStack(spacing: 8) {
            person(u, "möchte mit dir befreundet sein")
            Button { Task { fehler = await m.ablehnen(u) } } label: { rundKnopf("xmark") }
                .accessibilityLabel("Anfrage ablehnen")
            Button { Task { fehler = await m.annehmen(u) } } label: {
                Image(systemName: "checkmark").font(.system(size: 14, weight: .semibold)).foregroundStyle(Farbe.aufAkzent)
                    .frame(width: 34, height: 34).akzentFlaeche(Circle())
            }
            .accessibilityLabel("Anfrage annehmen")
        }
        .buttonStyle(.borderless)
    }

    // MARK: Gruppen (fgListHTML)

    @ViewBuilder private var gruppenTeil: some View {
        Section {
            if m.kreis.freunde.isEmpty {
                Text("Gruppen gibt es für Freunde.").font(.subheadline).foregroundStyle(Farbe.leise)
            } else if gruppen.count <= 1 {
                Text("Noch keine Gruppen. Mit + legst du eine an, z. B. Familie oder enger Freundeskreis.").font(.subheadline).foregroundStyle(Farbe.leise)
            }
            ForEach(gruppen) { g in
                let n = g.mitglieder.filter { m.kreis.freunde.contains($0) }.count
                Button { gruppe = GruppeZiel(id: g.id) } label: {
                    HStack(spacing: 12) {
                        Image(systemName: g.id == ChatFilterListe.engeID ? "person.crop.circle.badge.checkmark" : "person.2").font(.system(size: 15)).foregroundStyle(Farbe.text)
                            .frame(width: 40, height: 40).background(Farbe.feld, in: Circle())
                        VStack(alignment: .leading, spacing: 1) {
                            Text(g.name).font(.system(size: 16, weight: .medium)).foregroundStyle(Farbe.text)
                            Text(n == 1 ? "1 Person" : "\(n) Personen").font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(.tertiary)
                    }
                }
                .buttonStyle(.plain)
            }
        } footer: {
            Text("Gruppen sind nur für dich sichtbar.")
        }
    }
}

/// Schreiben der Freundesgruppen wie `fgPut`/`fgDel`
enum GruppenSpeicher {
    /// „Enge Freunde“ (feste ID `enge`) zuerst, auch wenn es noch kein Dokument gibt (Web fgAll, 19.12.2026)
    static func mitEngen(_ g: [Freundesgruppe]) -> [Freundesgruppe] {
        let enge = g.first { $0.id == ChatFilterListe.engeID }
        return [Freundesgruppe(id: ChatFilterListe.engeID, name: ChatFilterListe.engeName, mitglieder: enge?.mitglieder ?? [])]
            + g.filter { $0.id != ChatFilterListe.engeID }
    }
    @MainActor static func istEngerFreund(_ u: String) -> Bool {
        AnkuendigenModell.shared.gruppen.first { $0.id == ChatFilterListe.engeID }?.mitglieder.contains(u) ?? false
    }
    @MainActor static func engerFreund(ich: String, person u: String, an: Bool) async -> String? {
        let g = mitEngen(AnkuendigenModell.shared.gruppen)[0]
        return await mitglied(ich: ich, gruppe: g, person: u, an: an)
    }

    @MainActor static func ref(_ ich: String) -> CollectionReference {
        Firestore.firestore().collection("users").document(ich).collection("fgroups")
    }

    @MainActor static func speichern(ich: String, id: String, name: String, mitglieder: [String]) async -> String? {
        guard FirebaseStart.an else { return nil }
        let jetzt = Int64(Date().timeIntervalSince1970 * 1000)
        do { try await ref(ich).document(id).setData(["n": name, "m": mitglieder, "at": jetzt]); return nil }
        catch { return "Gruppe nicht gespeichert." }
    }

    @MainActor static func mitglied(ich: String, gruppe g: Freundesgruppe, person u: String, an: Bool) async -> String? {
        var m = g.mitglieder.filter { $0 != u }
        if an { m.append(u) }
        return await speichern(ich: ich, id: g.id, name: g.name, mitglieder: m)
    }

    @MainActor static func loeschen(ich: String, id: String) async -> String? {
        guard FirebaseStart.an else { return nil }
        do { try await ref(ich).document(id).delete(); return nil } catch { return "Gruppe nicht gelöscht." }
    }

    /// neue ID wie Web (Zeit in Basis 36 + Zufall)
    static func neueID() -> String {
        String(Int64(Date().timeIntervalSince1970 * 1000), radix: 36) + String(Int.random(in: 0..<1_296), radix: 36)
    }
}

/// „Gruppe bearbeiten“ wie Web Entwurf B „Mitglieder zuerst“ (Ferdinand 11.12.2026): überlappende Profilbilder, Name als Feld,
/// „Personen hinzufügen ›“, nur Mitglieder mit − , „Gruppe löschen“ leise rot mit Rückfrage, „Fertig“ unten volle Breite
struct GruppeBearbeiten: View {
    let ich: String
    let ziel: GruppeZiel
    @Environment(\.dismiss) private var schliessen
    @State private var name = ""
    @State private var mitglieder: [String] = []
    @State private var loeschenFrage = false
    @State private var fehler: String?
    @State private var geladen = false
    @State private var arbeitet = false
    /// Eine Kennung je geöffnetem Blatt: ein zweiter Tipp auf „Fertig“ (langsames Netz) legte sonst eine zweite Gruppe an
    @State private var neueID = GruppenSpeicher.neueID()
    @FocusState private var nameFokus: Bool
    private var freunde: [String] { FreundeModell.shared.kreis.freunde }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 10) {
                        HStack(spacing: -12) {
                            ForEach(mitglieder.prefix(5), id: \.self) { u in
                                ProfilBild(uid: u, groesse: 46).overlay(Circle().stroke(Color(.systemGroupedBackground), lineWidth: 2.5))
                            }
                            if mitglieder.isEmpty {
                                Image(systemName: "person.2").font(.system(size: 20)).foregroundStyle(Farbe.leise)
                                    .frame(width: 46, height: 46).background(Farbe.feld, in: Circle())
                            }
                        }
                        TextField("Name der Gruppe", text: $name)
                            .font(.system(size: 22, weight: .semibold)).multilineTextAlignment(.center)
                            .focused($nameFokus)
                            .submitLabel(.done)
                        Text("\(mitglieder.count == 1 ? "1 Person" : "\(mitglieder.count) Personen") · nur für dich sichtbar")
                            .font(.footnote).foregroundStyle(Farbe.leise)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                }
                Section {
                    NavigationLink {
                        PersonenAuswahl(freunde: freunde, gewaehlt: $mitglieder)
                    } label: {
                        Label("Personen hinzufügen", systemImage: "person.badge.plus")
                    }
                    ForEach(mitglieder, id: \.self) { u in
                        HStack(spacing: 12) {
                            ProfilBild(uid: u, groesse: 36)
                            Text("@\(ProfilLader.shared.name(u))").font(.system(size: 16))
                            Spacer()
                            Button { withAnimation(.snappy) { mitglieder.removeAll { $0 == u } } } label: {
                                Image(systemName: "minus").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.loeschen)
                                    .frame(width: 28, height: 28).background(Farbe.loeschen.opacity(0.12), in: Circle())
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("@\(ProfilLader.shared.name(u)) entfernen")
                        }
                    }
                }
                if !ziel.id.isEmpty {
                    Section {
                        Button(role: .destructive) { loeschenFrage = true } label: {
                            Label("Gruppe löschen", systemImage: "trash").frame(maxWidth: .infinity)
                        }
                        .foregroundStyle(Farbe.loeschen)
                    }
                }
            }
            .navigationTitle(ziel.id.isEmpty ? "Neue Gruppe" : "Gruppe")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text)
                }
            }
            .safeAreaInset(edge: .bottom) {
                HauptAktion(titel: "Fertig") { Task { await fertig() } }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || arbeitet)
                    .padding(.horizontal, 16).padding(.bottom, 8)
            }
            .confirmationDialog("Gruppe löschen?", isPresented: $loeschenFrage, titleVisibility: .visible) {
                Button("Gruppe löschen", role: .destructive) {
                    Task {
                        fehler = await GruppenSpeicher.loeschen(ich: ich, id: ziel.id)
                        if fehler == nil { schliessen() }
                    }
                }
            } message: { Text("Die Personen bleiben deine Freunde.") }
            .alert("Gruppe", isPresented: Binding(get: { fehler != nil }, set: { if !$0 { fehler = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(fehler ?? "") }
        }
        .onAppear {
            guard !geladen else { return }
            geladen = true
            if let g = AnkuendigenModell.shared.gruppen.first(where: { $0.id == ziel.id }) {
                name = g.name
                // Freunde noch nicht geladen: niemanden herausnehmen, „Fertig“ schriebe sonst eine leere Gruppe
                mitglieder = FreundeModell.shared.bereit ? g.mitglieder.filter { freunde.contains($0) } : g.mitglieder
            } else {
                mitglieder = ziel.mit
                nameFokus = true
            }
        }
    }

    private func fertig() async {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return }
        arbeitet = true
        defer { arbeitet = false }
        fehler = await GruppenSpeicher.speichern(ich: ich, id: ziel.id.isEmpty ? neueID : ziel.id, name: n, mitglieder: mitglieder)
        if fehler == nil { schliessen() }
    }
}

/// Freunde auswählen (gbAdd): Haken je Person, Suche
private struct PersonenAuswahl: View {
    let freunde: [String]
    @Binding var gewaehlt: [String]
    @State private var suche = ""

    var body: some View {
        let q = Gemerkt.norm(suche.trimmingCharacters(in: .whitespaces))
        List {
            ForEach(freunde.sorted(by: FreundeSeite.nachName).filter { q.isEmpty || Gemerkt.norm(ProfilLader.shared.name($0)).contains(q) }, id: \.self) { u in
                let an = gewaehlt.contains(u)
                Button {
                    if an { gewaehlt.removeAll { $0 == u } } else { gewaehlt.append(u) }
                } label: {
                    HStack(spacing: 12) {
                        ProfilBild(uid: u, groesse: 36)
                        Text("@\(ProfilLader.shared.name(u))").foregroundStyle(Farbe.text)
                        Spacer()
                        Image(systemName: an ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 20)).foregroundStyle(an ? Farbe.akzent : Farbe.leise)
                    }
                }
                .sensoryFeedback(.selection, trigger: an)
            }
        }
        .navigationTitle("Personen hinzufügen")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $suche, prompt: "Freunde durchsuchen")
    }
}

/// Leute suchen (searchHTML): Benutzername eingeben, Treffer mit Beziehung, „Per Link einladen“
struct LeuteSuchen: View {
    let uid: String
    @State private var suche = ""
    @State private var treffer: [String] = []
    @State private var sucht = false
    private var m: FreundeModell { .shared }

    private var einladung: URL? {
        let n = ProfilLader.shared.profil(uid)?.nameKlein ?? ""
        guard !n.isEmpty else { return nil }
        return URL(string: "https://ferdinand-cloud.github.io/Reiseplanung/?freund=" + (n.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? n))
    }

    var body: some View {
        List {
            if suche.trimmingCharacters(in: .whitespaces).count >= 2 {
                Section {
                    if sucht && treffer.isEmpty {
                        ProgressView().frame(maxWidth: .infinity)
                    } else if treffer.isEmpty {
                        Text("Niemand mit diesem Namen gefunden.").foregroundStyle(Farbe.leise)
                    }
                    ForEach(treffer, id: \.self) { u in PersonZeile(uid: u, zusatz: zusatz(u)) }
                }
            }
            if let einladung {
                Section {
                    ShareLink(item: einladung, message: Text("Lass uns in Yovamo Freunde sein – dann sehen wir unsere Empfehlungen und können Reisen zusammen planen.")) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Per Link einladen").font(.system(size: 16, weight: .medium)).foregroundStyle(Farbe.text)
                            Text("Wer den Link öffnet, kann dir gleich eine Freundschaftsanfrage schicken").font(.footnote).foregroundStyle(Farbe.leise)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Leute suchen")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $suche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Benutzername eingeben")
        .textInputAutocapitalization(.never)
        .autocorrectionDisabled()
        .task(id: suche) {
            // Web frDoSearch: Präfix auf nameLower, 8 Treffer; Unauffindbare (außer Freunden) und Blockierte nicht
            let q = suche.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "^@", with: "", options: .regularExpression).lowercased()
            guard q.count >= 2, FirebaseStart.an else { treffer = []; return }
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
