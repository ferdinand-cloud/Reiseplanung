import SwiftUI
import YovamoKern

/// Reise-Einstellungen (Vorbild `plSetHTML`): Titelbild, Name, Personen (Mitreisende, Beobachter mit Rollen),
/// was Beobachter sehen, Status, bei nachgetragenen Reisen „Wer sieht die Reise“ (`rnFrei`). Ändern nach Rolle
/// wie die Web-App; Titelbild wählen (Mitreisende), Reise löschen nur der Besitzer (Papierkorb, `arch`).
struct ReiseEinstellungen: View {
    let kopf: ReiseKopf
    let reise: Reise
    let personen: ReiseModell.Personen
    let beobachter: Bool
    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @State private var name = ""
    @State private var zeitraumOffen = false
    @State private var meldung: String?
    @State private var frage: Rueckfrage?
    @FocusState private var nameFokus: Bool

    private var kannAendern: Bool { !beobachter && (modell?.kannAendern ?? false) }
    private var kannNamen: Bool { kannAendern && (modell?.darfVerwalten ?? false) }
    private var fertig: Bool { ReiseBearbeiten.istAbgeschlossen(reise.roh.objekt ?? [:], heute: heuteSchluessel()) }
    @State private var verlassenFrage = false
    @State private var alleFragen = false
    @State private var titelbildOffen = false
    @State private var loeschenFrage = false
    @State private var statusFrage = false
    @State private var anfragen = MitverfolgenAnfragen.shared
    private var istBesitzer: Bool { modell.map { !$0.ich.isEmpty && $0.personen.besitzer == $0.ich } ?? false }
    private var nachgetragen: Bool { reise.roh["nach"]?.istWahr == true }
    private var frei: String { reise.roh["frei"]?.text ?? "p" }

    private var mitreisende: [String] {
        let rang: (String) -> Int = { u in u == personen.besitzer ? 0 : personen.admins.contains(u) ? 1 : 2 }
        return personen.mitglieder.filter { !personen.beobachter.contains($0) }.sorted { rang($0) < rang($1) }
    }
    private var einladungenMit: [String] { personen.einladungen.filter { !personen.beobachterEinladungen.contains($0) } }
    private var einladungenBeob: [String] { personen.einladungen.filter { personen.beobachterEinladungen.contains($0) } }

    var body: some View {
        List {
            Section {
                TitelBild(reise: reise, ohneText: true)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .overlay(alignment: .bottomTrailing) {
                        if kannAendern {
                            Button { titelbildOffen = true } label: {
                                Label("Ändern", systemImage: "camera")
                                    .font(.system(size: 13.5, weight: .semibold))
                            }
                            .buttonStyle(.glass)
                            .padding(12)
                            .accessibilityLabel("Titelbild ändern")
                        }
                    }
            }
            Section("Name") {
                if kannNamen {
                    TextField("Name der Reise", text: $name)
                        .font(.system(size: 19, weight: .bold))
                        .submitLabel(.done)
                        .focused($nameFokus)
                        .onSubmit(nameSpeichern)
                        .onChange(of: nameFokus) { _, f in if !f { nameSpeichern() } }
                } else {
                    Text(reise.name.isEmpty ? "Ohne Namen" : reise.name)
                        .font(.system(size: 15.5))
                        .foregroundStyle(Farbe.text)
                }
            }
            // Status direkt unter Bild und Name: Zeile mit Knopf, Wechsel nur nach Rückfrage (Ferdinand 20.12.2026, Web `plSetHTML` .rs-st)
            statusAbschnitt
            // Zeitraum ändern: im Planer (Knopf „Zeitraum“), wie in der Web-App
            Section("Personen") {
                NavigationLink {
                    PersonenListe(titel: "Mitreisende", uids: mitreisende, einladungen: einladungenMit, personen: personen,
                                  hinweis: "Mitreisende planen mit. Admins verwalten zusätzlich Personen, Name und Status. Löschen kann nur der Besitzer.",
                                  reise: nil)
                    .environment(modell)
                } label: {
                    zeile("person.2", "Mitreisende", anzahl(mitreisende.count, einladungenMit.count))
                }
                NavigationLink {
                    PersonenListe(titel: "Beobachter", uids: personen.beobachter, einladungen: einladungenBeob, personen: personen,
                                  hinweis: "Beobachter sehen die Reise und können kommentieren, aber nichts ändern.",
                                  reise: beobachter ? nil : reise)
                    .environment(modell)
                } label: {
                    zeile("eye", "Beobachter",
                          personen.beobachter.isEmpty && einladungenBeob.isEmpty ? "Noch niemand" : anzahl(personen.beobachter.count, einladungenBeob.count))
                }
            }
            // Web: Abschnitt „Teilen“ nur für den Besitzer (isOwnerOf), Seite „Link zum Mitverfolgen“ (16.12.2026)
            if !beobachter && istBesitzer && !nachgetragen {
                Section("Teilen") {
                    NavigationLink {
                        MitverfolgenSeite(reise: reise.id, name: reise.name)
                            .environment(modell)
                    } label: {
                        zeile("square.and.arrow.up", "Link zum Mitverfolgen",
                              Mitverfolgen.zustand(an: !(modell?.personen.vlink ?? "").isEmpty, anfragen: anfragen.fuer(reise.id).count))
                    }
                    .accessibilityIdentifier("einstellungen.mitverfolgen")
                }
            }
            if nachgetragen && kannNamen {
                Section {
                    Picker("Wer sieht die Reise", selection: Binding(get: { frei }, set: { v in
                        guard v != frei else { return }
                        if v == "a" { alleFragen = true } else { freigeben(v) }
                    })) {
                        Text("Privat").tag("p")
                        Text("Freunde").tag("f")
                        Text("Alle").tag("a")
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                } header: {
                    Text("Wer sieht die Reise")
                } footer: {
                    Text("Freigabe zeigt die ganze Reise. Einzelne Orte und Fotos können privat bleiben.")
                }
            }
            // Web: „Offline“ nach dem Status (offHTML, nur wer nicht nur liest); Haupt-Thread, Karte/OfflineKarten.swift
            if !beobachter { OfflineKarteAbschnitt(reise: reise) }
            if beobachter {
                Section {
                    Text("Du bist Beobachter: Du siehst Plan, Tagebuch und Fotos und kannst kommentieren, aber nichts ändern.")
                        .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                }
            }
            if let m = modell, m.rollen.darfVerlassen(m.ich), !m.verlassen {
                Section {
                    Button("Reise verlassen", role: .destructive) { verlassenFrage = true }
                        .foregroundStyle(Farbe.loeschen)
                        .frame(maxWidth: .infinity)
                }
            }
            if kannAendern && istBesitzer {
                Section {
                    Button("Reise löschen", role: .destructive) { loeschenFrage = true }
                        .foregroundStyle(Farbe.loeschen)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Reise-Einstellungen")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                VStack(spacing: 0) {
                    Text("Reise-Einstellungen").font(.system(size: 16, weight: .semibold)).foregroundStyle(Farbe.text)
                    Text(reise.name).font(.system(size: 12)).foregroundStyle(Farbe.leise).lineLimit(1)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .onAppear { name = reise.name; if !beobachter { anfragen.starten() } }
        .onChange(of: reise.name) { _, n in if !nameFokus { name = n } }
        .sheet(isPresented: $zeitraumOffen) {
            ZeitraumBlatt(start: reise.start, ende: reise.ende,
                          terminOffen: reise.istOption ? nil : { reiseAendern(.terminOffen, modell, frage: $frage, meldung: $meldung) }) { s, e in
                reiseAendern(.zeitraum(start: s, ende: e), modell, frage: $frage, meldung: $meldung)
            }
        }
        .speicherMeldung($meldung)
        .rueckfrage($frage, meldung: $meldung, modell: modell)
        .alert("Reise „\(reise.name)“ verlassen?", isPresented: $verlassenFrage) {
            Button("Verlassen", role: .destructive) { verlassen() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Du verlierst den Zugang zur Reise. Orte, die du hinzugefügt hast, und deine Fotos, Kommentare und Likes bleiben für die anderen bestehen.")
        }
        .sheet(isPresented: $titelbildOffen) {
            TitelbildBlatt(reise: reise) { a in reiseAendern(a, modell, frage: $frage, meldung: $meldung) }
        }
        .alert("Reise löschen?", isPresented: $loeschenFrage) {
            Button("Löschen", role: .destructive) { reiseAendern(.loeschen, modell, frage: $frage, meldung: $meldung) }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Die Reise kommt unter „Gelöschte Reisen“ (unten im Profil) und kann dort wiederhergestellt werden. Bei gemeinsamen Reisen verschwindet sie auch für alle Mitreisenden und Beobachter.")
        }
        .alert("Für alle sichtbar?", isPresented: $alleFragen) {
            Button("Abbrechen", role: .cancel) {}
            Button("Für alle") { freigeben("a") }
        } message: {
            Text("Alle Nutzer der App sehen die Orte dieser Reise mit deinen Bewertungen. Einzeln private Orte und Fotos bleiben privat. Du kannst das jederzeit zurücknehmen.")
        }
    }

    private func freigeben(_ v: String) {
        guard let m = modell else { return }
        reiseAendern(.freigabe(wert: v, uid: m.ich), m, frage: $frage, meldung: $meldung)
    }

    private func verlassen() {
        guard let m = modell else { return }
        let admin = m.personen.admins.contains(m.ich)
        Task {
            do {
                try await PersonenVerwalten.verlassen(reise: reise.id, ich: m.ich, warAdmin: admin)
                m.verlassen = true
            } catch { meldung = PersonenVerwalten.meldung(error, "Verlassen") }
        }
    }

    private func nameSpeichern() {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard n != reise.name else { return }
        if n.isEmpty { name = reise.name; meldung = "Bitte gib der Reise einen Namen."; return }
        reiseAendern(.name(n), modell, frage: $frage, meldung: $meldung)
    }

    private func zeile(_ symbol: String, _ titel: String, _ unter: String) -> some View {
        HStack(spacing: 12) {
            SymbolKreis(symbol: symbol)
            VStack(alignment: .leading, spacing: 2) {
                Text(titel).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                Text(unter).font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
            }
        }
    }

    /// Abschnitt „Status“ (eigene Eigenschaft, sonst zu groß für die Typprüfung von `body`)
    private var statusAbschnitt: some View {
        Section {
            HStack(spacing: 12) {
                Image(systemName: fertig ? "checkmark" : "airplane")
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(fertig ? Farbe.leise : Farbe.akzent)
                    .frame(width: 32, height: 32)
                    .background(fertig ? Farbe.feld : Farbe.akzent.opacity(0.15), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(fertig ? "Abgeschlossen" : "Aktiv").font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                    Text(statusUnter).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(1)
                }
                Spacer(minLength: 8)
                if kannNamen {
                    Button { statusFrage = true } label: {
                        Text(fertig ? "Wieder öffnen" : "Abschließen")
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundStyle(Farbe.akzent)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(Farbe.feld, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("einstellungen.status")
                }
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .contain)
        } header: {
            Text("Status")
        } footer: {
            if !kannNamen && !beobachter { Text("Name und Status ändern nur Admins und der Besitzer.") }
        }
        .alert(fertig ? "Reise wieder öffnen?" : "Reise abschließen?", isPresented: $statusFrage) {
            Button("Abbrechen", role: .cancel) {}
            Button(fertig ? "Wieder öffnen" : "Abschließen") {
                reiseAendern(.statusUmschalten(heute: heuteSchluessel()), modell, frage: $frage, meldung: $meldung)
            }
        } message: {
            let n = reise.name.isEmpty ? "Reise" : reise.name
            Text(fertig ? "„\(n)“ wird wieder aktiv und lässt sich weiter planen und bearbeiten."
                        : "„\(n)“ kommt zu den vergangenen Reisen und öffnet sich in der Ansicht. Du kannst sie jederzeit wieder öffnen.")
        }
    }

    /// Zweite Zeile des Status wie Web: „Läuft gerade“ / „In Planung“ / „Option“ bzw. „Bei den vergangenen Reisen“
    private var statusUnter: String {
        if fertig { return "Bei den vergangenen Reisen" }
        if reise.istOption { return "Option" }
        return reise.start > heuteSchluessel() ? "In Planung" : "Läuft gerade"
    }

    private func anzahl(_ n: Int, _ k: Int) -> String {
        (n == 1 ? "1 Person" : "\(n) Personen") + (k > 0 ? " · \(k) eingeladen" : "")
    }
}

/// Personen einer Rolle mit Anfangsbuchstabe, Name (E-Mail, bis der gemeinsame Profil-Lader steht) und Rolle
struct PersonenListe: View {
    let titel: String
    let uids: [String]
    let einladungen: [String]
    let personen: ReiseModell.Personen
    let hinweis: String
    /// gesetzt = „Was Beobachter sehen“ zeigen (nur für Mitreisende)
    let reise: Reise?
    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @State private var entfernen: String?
    @State private var meldung: String?
    @State private var frage: Rueckfrage?
    /// Bereich „Einladen“ von unten über „+“ (Entwurf B, 20.12.2026; Web `.rs-plus` → invpOpen)
    @State private var einladen = false

    private var beobachterListe: Bool { titel == "Beobachter" }
    private var p: ReiseModell.Personen { modell?.personen ?? personen }
    private var rollen: ReiseRollen? { modell?.rollen }
    private var ich: String { modell?.ich ?? "" }
    private var schreibt: Bool { modell?.kannAendern ?? false }
    /// live: Personen dieser Rolle
    private var liveUids: [String] {
        guard modell != nil else { return uids }
        if beobachterListe { return p.beobachter }
        let rang: (String) -> Int = { u in u == p.besitzer ? 0 : p.admins.contains(u) ? 1 : 2 }
        return p.mitglieder.filter { !p.beobachter.contains($0) }.sorted { rang($0) < rang($1) }
    }
    private var liveEinladungen: [String] {
        guard modell != nil else { return einladungen }
        return p.einladungen.filter { p.beobachterEinladungen.contains($0) == beobachterListe }
    }
    private var darfEinladen: Bool {
        guard schreibt, let r = rollen else { return false }
        return beobachterListe ? r.darfBeobachterEinladen(ich) : r.darfVerwalten(ich)
    }

    var body: some View {
        List {
            Section {
                if liveUids.isEmpty && liveEinladungen.isEmpty {
                    Text((beobachterListe ? "Noch keine Beobachter." : "Noch keine Mitreisenden.") + (darfEinladen ? " Mit + lädst du jemanden ein." : ""))
                        .foregroundStyle(Farbe.leise)
                }
                ForEach(liveUids, id: \.self) { u in
                    MitgliedZeile(name: name(u), rolle: rolle(u))
                        .contextMenu { personMenue(u) }
                        .swipeActions {
                            if schreibt, rollen?.darfAendern(ich, an: u) == true {
                                Button("Entfernen", role: .destructive) { entfernen = u }
                            }
                        }
                }
                ForEach(liveEinladungen, id: \.self) { e in
                    MitgliedZeile(name: e, rolle: "eingeladen", symbol: "envelope")
                        .swipeActions {
                            if darfEinladen {
                                Button("Zurückziehen", role: .destructive) { ausfuehren("Zurückziehen") { try await PersonenVerwalten.zurueckziehen(reise: $0, mail: e) } }
                            }
                        }
                }
            } footer: {
                Text(hinweis + (schreibt && !liveUids.isEmpty ? " Person gedrückt halten für Rolle und Entfernen." : ""))
            }
            if let r = modell?.reise ?? reise {
                Section("Was Beobachter sehen") {
                    auswahl("Nur Erlebtes", "Besuchte Orte, Fotos und Tagebuch. Kommende Stopps bleiben verborgen.", r.beobachterPlan == "done", "done")
                    auswahl("Erlebtes und heute", "Dazu die Stopps von heute, ohne Uhrzeit.", r.beobachterPlan == "today", "today")
                    auswahl("Ganzer Plan", "Auch alle kommenden Tage.", r.beobachterPlan == "all", "all")
                }
                Section {
                    sicht("Zuletzt aktiv", "akt", r)
                    sicht("Ort von heute", "ort", r)
                    sicht("Abends erinnern", "erin", r, "Um 19 Uhr Ortszeit, wenn Beobachter heute noch nichts sehen")
                } footer: {
                    Text("Private Orte und Fotos sehen Beobachter nie. Mitreisende sehen immer den ganzen Plan.")
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(titel)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if darfEinladen {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { einladen = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel(beobachterListe ? "Beobachter einladen" : "Mitreisende einladen")
                }
            }
        }
        .sheet(isPresented: $einladen) {
            if let m = modell { EinladenBlatt(modell: m, alsBeobachter: beobachterListe) }
        }
        .alert(entfernen.map { "\(name($0)) entfernen?" } ?? "", isPresented: Binding(get: { entfernen != nil }, set: { if !$0 { entfernen = nil } }), presenting: entfernen) { u in
            Button("Entfernen", role: .destructive) {
                let admin = p.admins.contains(u)
                ausfuehren("Entfernen") { try await PersonenVerwalten.entfernen(reise: $0, uid: u, warAdmin: admin) }
            }
            Button("Abbrechen", role: .cancel) {}
        } message: { _ in
            Text("Die Person verliert den Zugang zur Reise. Ihre Fotos und Kommentare bleiben in der Reise.")
        }
        .speicherMeldung($meldung)
        .rueckfrage($frage, meldung: $meldung, modell: modell)
    }

    @ViewBuilder private func personMenue(_ u: String) -> some View {
        if schreibt, let r = rollen {
            if r.darfAdminSetzen(ich, an: u) {
                let admin = p.admins.contains(u)
                Button { ausfuehren("Ändern") { try await PersonenVerwalten.admin(reise: $0, uid: u, an: true) } } label: {
                    Label("Admin", systemImage: admin ? "checkmark" : "person.badge.key")
                }.disabled(admin)
                Button { ausfuehren("Ändern") { try await PersonenVerwalten.admin(reise: $0, uid: u, an: false) } } label: {
                    Label("Mitreisend", systemImage: admin ? "person" : "checkmark")
                }.disabled(!admin)
            }
            if r.darfAendern(ich, an: u) {
                Button(role: .destructive) { entfernen = u } label: { Label("Aus der Reise entfernen", systemImage: "person.badge.minus") }
            }
        }
    }

    private func ausfuehren(_ was: String, _ f: @escaping (String) async throws -> Void) {
        guard let id = modell?.reise?.id else { return }
        Task {
            do { try await f(id) } catch { meldung = PersonenVerwalten.meldung(error, was) }
        }
    }

    private func name(_ u: String) -> String { u == ich ? "Du" : (FirebaseStart.an ? ProfilLader.shared.profil(u)?.name : nil).flatMap { $0.isEmpty ? nil : $0 } ?? p.emails[u] ?? "Unbekannt" }

    private func rolle(_ u: String) -> String? {
        if u == p.besitzer { return "Besitzer" }
        if p.admins.contains(u) { return "Admin" }
        return p.beobachter.contains(u) ? nil : "Mitreisend"
    }

    private func auswahl(_ titel: String, _ text: String, _ an: Bool, _ wert: String) -> some View {
        Button {
            guard !an else { return }
            reiseAendern(.beobachterSicht(schluessel: "plan", wert: .text(wert)), modell, frage: $frage, meldung: $meldung)
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(titel).font(.system(size: 15.5)).foregroundStyle(Farbe.text)
                    Text(text).font(.system(size: 13)).foregroundStyle(Farbe.leise)
                }
                Spacer()
                Image(systemName: an ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(an ? Farbe.akzent : Farbe.leise.opacity(0.5))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!schreibt)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(an ? .isSelected : [])
    }

    private func sicht(_ titel: String, _ k: String, _ r: Reise, _ unter: String? = nil) -> some View {
        Toggle(isOn: Binding(get: { r.beobachterSieht(k) }, set: { neu in
            reiseAendern(.beobachterSicht(schluessel: k, wert: .wahr(neu)), modell, frage: $frage, meldung: $meldung)
        })) {
            VStack(alignment: .leading, spacing: 2) {
                Text(titel)
                if let unter { Text(unter).font(.system(size: 13)).foregroundStyle(Farbe.leise) }
            }
        }
        .tint(Farbe.akzent)
        .disabled(!schreibt)
    }
}

struct MitgliedZeile: View {
    let name: String
    var rolle: String?
    var symbol: String?

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let symbol { Image(systemName: symbol).font(.system(size: 13)) }
                else { Text(String(name.first ?? "?").uppercased()).font(.system(size: 14, weight: .semibold)) }
            }
            .foregroundStyle(Farbe.leise)
            .frame(width: 34, height: 34)
            .background(Farbe.feld, in: Circle())
            Text(name).font(.system(size: 15.5)).foregroundStyle(Farbe.text).lineLimit(1)
            Spacer()
            if let rolle { Text(rolle).font(.system(size: 13.5)).foregroundStyle(Farbe.leise) }
        }
    }
}

/// Zeitraum ändern als Bereich von unten: An- und Abreise, Hauptaktion unten über die volle Breite, × rechts
struct ZeitraumBlatt: View {
    let fertig: (String, String) -> Void
    /// „Termin wieder offen“ (Web Bearbeiten › Option `topt`); nil = nicht anbieten (schon Option, nur lesen)
    var terminOffen: (() -> Void)? = nil
    @State private var an: Date
    @State private var offenFragen = false
    @State private var ab: Date
    @Environment(\.dismiss) private var schliessen

    private static let utc = TimeZone(identifier: "UTC")!

    init(start: String, ende: String, terminOffen: (() -> Void)? = nil, fertig: @escaping (String, String) -> Void) {
        self.fertig = fertig
        self.terminOffen = terminOffen
        let heute = Self.datum(Self.schluessel(Date(), zone: .current)) ?? Date()
        let a = Self.datum(start) ?? heute
        _an = State(initialValue: a)
        _ab = State(initialValue: Self.datum(ende) ?? a.addingTimeInterval(3 * 86_400))
    }

    /// Kalendertag als Datum um 12 Uhr UTC (der DatePicker zeigt in UTC)
    static func datum(_ s: String) -> Date? {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = utc; f.dateFormat = "yyyy-MM-dd"
        return f.date(from: s)?.addingTimeInterval(12 * 3600)
    }
    static func schluessel(_ d: Date, zone: TimeZone = utc) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = zone; f.dateFormat = "yyyy-MM-dd"
        return f.string(from: d)
    }

    private var naechte: Int { Datum.naechte(Self.schluessel(an), Self.schluessel(ab)) }
    private var fehler: String? {
        naechte < 0 ? "Die Abreise liegt vor der Anreise." : naechte > 59 ? "Eine Reise kann höchstens 60 Tage haben." : nil
    }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Anreise", selection: $an, displayedComponents: .date)
                DatePicker("Abreise", selection: $ab, in: an..., displayedComponents: .date)
                Section {
                    Text(fehler ?? Datum.naechteText(max(0, naechte)))
                        .font(.system(size: 13.5))
                        .foregroundStyle(fehler == nil ? Farbe.leise : .red.opacity(0.8))
                } footer: {
                    Text("Tagespläne und Unterkünfte wandern mit ihren Zielen. Tage außerhalb des neuen Zeitraums kommen zurück zu Gemerkt.")
                }
                if terminOffen != nil {
                    Section {
                        Button("Termin wieder offen", systemImage: "calendar.badge.minus") { offenFragen = true }
                    } footer: {
                        Text("Noch nicht fest? Die Reise wird zur Option ohne Termin.")
                    }
                }
            }
            .confirmationDialog("Termin wieder offen?", isPresented: $offenFragen, titleVisibility: .visible) {
                Button("Ohne Termin weiter") { terminOffen?(); schliessen() }
                Button("Abbrechen", role: .cancel) {}
            } message: {
                Text("Geplante Tage wandern zurück zu Gemerkt, An- und Abreise werden geleert.")
            }
            .environment(\.timeZone, Self.utc)
            .environment(\.locale, Locale(identifier: "de_DE"))
            .navigationTitle("Zeitraum")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    fertig(Self.schluessel(an), Self.schluessel(ab))
                    schliessen()
                } label: {
                    Text("Übernehmen").font(.system(size: 16.5, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 30)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .disabled(fehler != nil)
                .padding(.horizontal, 18)
                .padding(.bottom, 8)
            }
            .onChange(of: an) { _, neu in if ab < neu { ab = neu } }
        }
        .presentationDetents([.medium, .large])
        .blattGrund()
        .presentationDragIndicator(.visible)
    }
}
