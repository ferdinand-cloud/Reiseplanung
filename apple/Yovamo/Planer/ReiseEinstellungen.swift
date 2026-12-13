import SwiftUI
import YovamoKern

/// Reise-Einstellungen (Vorbild `plSetHTML`): Titelbild, Name, Personen (Mitreisende, Beobachter mit Rollen),
/// was Beobachter sehen, Status. Name (Besitzer/Admins) und Zeitraum (Mitreisende) lassen sich ändern;
/// Einladen, Rollen, Status, Verlassen und Löschen kommen als Nächstes.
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

    private var mitreisende: [String] {
        let rang: (String) -> Int = { u in u == personen.besitzer ? 0 : personen.admins.contains(u) ? 1 : 2 }
        return personen.mitglieder.filter { !personen.beobachter.contains($0) }.sorted { rang($0) < rang($1) }
    }
    private var einladungenMit: [String] { personen.einladungen.filter { !personen.beobachterEinladungen.contains($0) } }
    private var einladungenBeob: [String] { personen.einladungen.filter { personen.beobachterEinladungen.contains($0) } }

    var body: some View {
        List {
            Section {
                TitelBild(reise: reise)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            Section("Name") {
                if kannNamen {
                    TextField("Name der Reise", text: $name)
                        .font(.system(size: 15.5))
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
            if !reise.istOption || kannAendern {
                Section("Zeitraum") {
                    Button { zeitraumOffen = true } label: {
                        HStack {
                            Text(reise.istOption ? "Noch offen" : Zeitraum.text(start: reise.start, ende: reise.ende) ?? "Noch offen")
                                .font(.system(size: 15.5)).foregroundStyle(Farbe.text)
                            Spacer()
                            if !reise.istOption { Text(Datum.naechteText(reise.naechteGesamt)).font(.system(size: 13.5)).foregroundStyle(Farbe.leise) }
                            if kannAendern { Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Farbe.leise.opacity(0.6)) }
                        }
                    }
                    .disabled(!kannAendern)
                }
            }
            Section("Personen") {
                NavigationLink {
                    PersonenListe(titel: "Mitreisende", uids: mitreisende, einladungen: einladungenMit, personen: personen,
                                  hinweis: "Mitreisende planen mit. Admins verwalten zusätzlich Personen, Name und Status. Löschen kann nur der Besitzer.",
                                  reise: nil)
                } label: {
                    zeile("person.2", "Mitreisende", anzahl(mitreisende.count, einladungenMit.count))
                }
                NavigationLink {
                    PersonenListe(titel: "Beobachter", uids: personen.beobachter, einladungen: einladungenBeob, personen: personen,
                                  hinweis: "Beobachter sehen die Reise und können kommentieren, aber nichts ändern.",
                                  reise: beobachter ? nil : reise)
                } label: {
                    zeile("eye", "Beobachter",
                          personen.beobachter.isEmpty && einladungenBeob.isEmpty ? "Noch niemand" : anzahl(personen.beobachter.count, einladungenBeob.count))
                }
            }
            Section("Status") {
                Picker("Status", selection: .constant(reise.abgeschlossen)) {
                    Text("Aktiv").tag(false)
                    Text("Abgeschlossen").tag(true)
                }
                .pickerStyle(.segmented)
                .disabled(true)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
            if beobachter {
                Section {
                    Text("Du bist Beobachter: Du siehst Plan, Tagebuch und Fotos und kannst kommentieren, aber nichts ändern.")
                        .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                }
            }
            Section {
                NurLesenHinweis(text: kannAendern ? "Einladen, Rollen, Status, Verlassen und Löschen gehen vorerst in der Web-App."
                                                  : "Einladen, Rollen, Name, Zeitraum, Status, Verlassen und Löschen gehen vorerst in der Web-App.")
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Reise-Einstellungen")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { name = reise.name }
        .onChange(of: reise.name) { _, n in if !nameFokus { name = n } }
        .sheet(isPresented: $zeitraumOffen) {
            ZeitraumBlatt(start: reise.start, ende: reise.ende) { s, e in
                reiseAendern(.zeitraum(start: s, ende: e), modell, frage: $frage, meldung: $meldung)
            }
        }
        .speicherMeldung($meldung)
        .rueckfrage($frage, meldung: $meldung, modell: modell)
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

    var body: some View {
        List {
            Section {
                if uids.isEmpty && einladungen.isEmpty {
                    Text(titel == "Beobachter" ? "Noch keine Beobachter." : "Noch keine Mitreisenden.")
                        .foregroundStyle(Farbe.leise)
                }
                ForEach(uids, id: \.self) { u in
                    MitgliedZeile(name: name(u), rolle: rolle(u))
                }
                ForEach(einladungen, id: \.self) { e in
                    MitgliedZeile(name: e, rolle: "eingeladen", symbol: "envelope")
                }
            } footer: {
                Text(hinweis)
            }
            if let r = reise {
                Section("Was Beobachter sehen") {
                    auswahl("Nur Erlebtes", "Besuchte Orte, Fotos und Tagebuch. Kommende Stopps bleiben verborgen.", r.beobachterPlan == "done")
                    auswahl("Erlebtes und heute", "Dazu die Stopps von heute, ohne Uhrzeit.", r.beobachterPlan == "today")
                    auswahl("Ganzer Plan", "Auch alle kommenden Tage.", r.beobachterPlan == "all")
                }
                Section {
                    Toggle("Zuletzt aktiv", isOn: .constant(r.beobachterSieht("akt"))).disabled(true)
                    Toggle("Ort von heute", isOn: .constant(r.beobachterSieht("ort"))).disabled(true)
                } footer: {
                    Text("Private Orte und Fotos sehen Beobachter nie. Mitreisende sehen immer den ganzen Plan.")
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(titel)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func name(_ u: String) -> String { personen.emails[u] ?? "Unbekannt" }

    private func rolle(_ u: String) -> String? {
        if u == personen.besitzer { return "Besitzer" }
        if personen.admins.contains(u) { return "Admin" }
        return personen.beobachter.contains(u) ? nil : "Mitreisend"
    }

    private func auswahl(_ titel: String, _ text: String, _ an: Bool) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(titel).font(.system(size: 15.5)).foregroundStyle(Farbe.text)
                Text(text).font(.system(size: 13)).foregroundStyle(Farbe.leise)
            }
            Spacer()
            Image(systemName: an ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(an ? Farbe.akzent : Farbe.leise.opacity(0.5))
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(an ? .isSelected : [])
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
    @State private var an: Date
    @State private var ab: Date
    @Environment(\.dismiss) private var schliessen

    private static let utc = TimeZone(identifier: "UTC")!

    init(start: String, ende: String, fertig: @escaping (String, String) -> Void) {
        self.fertig = fertig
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
            }
            .environment(\.timeZone, Self.utc)
            .environment(\.locale, Locale(identifier: "de_DE"))
            .navigationTitle("Zeitraum")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } }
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
        .presentationDragIndicator(.visible)
    }
}
