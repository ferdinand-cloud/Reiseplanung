import SwiftUI
import YovamoKern

/// Reise-Einstellungen (Vorbild `plSetHTML`): Titelbild, Name, Personen (Mitreisende, Beobachter mit Rollen),
/// was Beobachter sehen, Status. Nur lesen: Einladen, Rollen, Status, Verlassen und Löschen kommen mit dem Schreiben.
struct ReiseEinstellungen: View {
    let kopf: ReiseKopf
    let reise: Reise
    let personen: ReiseModell.Personen
    let beobachter: Bool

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
                Text(reise.name.isEmpty ? "Ohne Namen" : reise.name)
                    .font(.system(size: 15.5))
                    .foregroundStyle(Farbe.text)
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
                NurLesenHinweis(text: "Einladen, Rollen, Name, Status, Verlassen und Löschen gehen vorerst in der Web-App.")
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Reise-Einstellungen")
        .navigationBarTitleDisplayMode(.inline)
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
