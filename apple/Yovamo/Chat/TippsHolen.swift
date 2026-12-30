import SwiftUI
import YovamoKern

/// „Freunde nach Tipps fragen“ (Web openAsk/askHTML in 08-chat.js, Aufbau wie „Reise ankündigen“ Entwurf B):
/// Bereich von unten mit Zielkarte, Nachricht, Wahl Alle Freunde · Gruppen · Auswahl und Hauptknopf „An n Freunde senden“.
/// Geht als Chatnachricht an jeden einzeln (Zweier-Chat), Antworten kommen in den Chat.
/// Einstieg für andere Bereiche: `.sheet { TippsHolenBlatt(name: "Rom", untertitel: "Ziel · 4 Orte gemerkt") }`
struct TippsHolenBlatt: View {
    /// Name der Reise bzw. des Ziels („Ich plane gerade „Name“ …“)
    let name: String
    /// zweite Zeile der Zielkarte, z. B. „Ziel · 4 Orte gemerkt“
    var untertitel: String? = nil

    enum Wen: Hashable { case alle, gruppen, auswahl }

    @Environment(\.dismiss) private var schliessen
    @State private var text = ""
    @State private var wen = Wen.alle
    @State private var gruppenWahl: Set<String> = []
    @State private var auswahl: Set<String> = []
    @State private var suche = ""
    @State private var sendet = false
    @State private var fehler: String?
    /// schon verschickt: beim erneuten Senden nach einem Fehler bekommt niemand die Nachricht doppelt (Nachtprüfung 25.12.2026)
    @State private var fertigAn: Set<String> = []
    private let modell = ChatModell.shared

    private var freunde: [String] { FreundeModell.shared.kreis.freunde.filter { !Sicherheit.shared.istBlockiert($0) } }
    private var gruppen: [Freundesgruppe] {
        let f = Set(freunde)
        return AnkuendigenModell.shared.gruppen.compactMap { g in
            let m = g.mitglieder.filter { f.contains($0) }
            return m.isEmpty ? nil : Freundesgruppe(id: g.id, name: g.name, mitglieder: m)
        }
    }
    private var empfaenger: [String] { gewaehlte.filter { !fertigAn.contains($0) } }
    private var gewaehlte: [String] {
        switch wen {
        case .alle: return freunde
        case .gruppen: return Array(Set(gruppen.filter { gruppenWahl.contains($0.id) }.flatMap(\.mitglieder))).sorted()
        case .auswahl: return auswahl.sorted()
        }
    }

    var body: some View {
        let n = empfaenger.count
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 12) {
                        Text(Self.kuerzel(name))
                            .font(.headline).foregroundStyle(Farbe.aufAkzent)
                            .frame(width: 52, height: 52)
                            .akzentFlaeche(.rect(cornerRadius: 14))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(name).font(.headline).lineLimit(2)
                            if let untertitel { Text(untertitel).font(.footnote).foregroundStyle(Farbe.leise) }
                            Text("Antworten kommen in den Chat").font(.footnote).foregroundStyle(Farbe.leise)
                        }
                    }
                }
                Section("Nachricht") {
                    TextField("Nachricht", text: $text, axis: .vertical)
                        .lineLimit(3...8)
                        .onChange(of: text) { if text.count > 1000 { text = String(text.prefix(1000)) } }
                }
                Section("Wen fragen") {
                    Picker("Wen fragen", selection: $wen) {
                        Label("Alle Freunde", systemImage: "person.2").tag(Wen.alle)
                        if !gruppen.isEmpty { Label("Gruppen", systemImage: "person.3").tag(Wen.gruppen) }
                        Label("Auswahl", systemImage: "person.badge.plus").tag(Wen.auswahl)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                if wen == .gruppen {
                    Section {
                        ForEach(gruppen) { g in
                            wahlZeile(gruppenWahl.contains(g.id), symbol: "person.3", titel: g.name,
                                      unter: g.mitglieder.count == 1 ? "1 Freund" : "\(g.mitglieder.count) Freunde") {
                                if gruppenWahl.contains(g.id) { gruppenWahl.remove(g.id) } else { gruppenWahl.insert(g.id) }
                            }
                        }
                    }
                }
                if wen == .auswahl {
                    Section {
                        Suchfeld(prompt: "Freunde suchen", text: $suche)
                        let q = suche.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "@", with: "")
                        ForEach(freunde.map { ($0, modell.name($0)) }.sorted { $0.1.localizedCompare($1.1) == .orderedAscending }
                                    .filter { q.isEmpty || ChatLogik.passt($0.1, suche: q) }, id: \.0) { u, nm in
                            wahlZeile(auswahl.contains(u), bild: u, titel: nm) {
                                if auswahl.contains(u) { auswahl.remove(u) } else { auswahl.insert(u) }
                            }
                        }
                    }
                }
                if let fehler {
                    Text(fehler).font(.footnote).foregroundStyle(Farbe.loeschen)
                }
                Section {} footer: {
                    Text("Geht als Chatnachricht an jeden einzeln · Tipps siehst nur du")
                }
            }
            .navigationTitle("Tipps holen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }.tint(Farbe.text)
                }
            }
            .safeAreaBar(edge: .bottom) {
                Button { Task { await senden() } } label: {
                    Label(n > 0 ? "An \(n) \(n == 1 ? "Freund" : "Freunde") senden" : (wen == .gruppen ? "Gruppe wählen" : "Freunde wählen"),
                          systemImage: "paperplane")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.glassProminent)
                .disabled(n == 0 || sendet || ChatSenden.bereinigt(text).isEmpty)
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
            .overlay { if freunde.isEmpty { ContentUnavailableView("Noch keine Freunde", systemImage: "person.2",
                                                                    description: Text("Werdet zuerst Freunde (Freundschaftsanfrage).")) } }
        }
        .bereich(nurHoch: true)
        .onAppear {
            modell.personen.beobachten(freunde)
            if text.isEmpty { text = "Ich plane gerade „\(name)“ – hast du Tipps für mich? Schick mir gern Orte hier im Chat, ich merke sie mir direkt. 🙏" }
        }
    }

    static func kuerzel(_ s: String) -> String {
        let w = s.split(whereSeparator: { $0 == " " || $0 == "-" }).prefix(2)
        return w.compactMap { $0.first.map { String($0).uppercased() } }.joined()
    }

    @ViewBuilder
    private func wahlZeile(_ an: Bool, symbol: String? = nil, bild: String? = nil, titel: String, unter: String? = nil,
                           tippen: @escaping () -> Void) -> some View {
        Button(action: tippen) {
            HStack(spacing: 12) {
                if let bild {
                    PersonBild(uid: bild, personen: modell.personen, groesse: 36)
                } else if let symbol {
                    Image(systemName: symbol).foregroundStyle(Farbe.leise).frame(width: 36, height: 36)
                        .background(Farbe.feld, in: .circle)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(titel).foregroundStyle(Farbe.text)
                    if let unter { Text(unter).font(.caption).foregroundStyle(Farbe.leise) }
                }
                Spacer()
                Image(systemName: an ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(an ? Farbe.akzent : Farbe.leise.opacity(0.6))
            }
        }
        .accessibilityAddTraits(an ? .isSelected : [])
    }

    private func senden() async {
        let t = ChatSenden.bereinigt(text)
        if Wortfilter.anstoessig(t) { fehler = Wortfilter.hinweis; return }
        guard FirebaseStart.an else { fehler = "Noch nicht verfügbar"; return }
        sendet = true
        defer { sendet = false }
        var fehlt = 0
        for u in empfaenger {
            do { _ = try await modell.ersteNachricht(an: u, text: t); fertigAn.insert(u) } catch { fehlt += 1 }
        }
        if fehlt > 0 { fehler = "An \(fehlt) \(fehlt == 1 ? "Freund" : "Freunde") nicht gesendet. Erneutes Senden geht nur noch dorthin." } else { schliessen() }
    }
}
