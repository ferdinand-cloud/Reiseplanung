import SwiftUI
import YovamoKern

/// Flughafenliste der Web-App (`airports.json`, OurAirports, gemeinfrei), einmal je Sitzung geladen (`apLoad`)
@MainActor @Observable
final class FlughafenListe {
    static let shared = FlughafenListe()
    private(set) var zeilen: [JSONWert]?
    private(set) var fehler = false
    @ObservationIgnored private var laeuft = false

    func laden() async {
        guard zeilen == nil, !laeuft, let url = URL(string: Flughaefen.adresse) else { return }
        laeuft = true
        defer { laeuft = false }
        do {
            let (d, a) = try await URLSession.shared.data(from: url)
            guard (a as? HTTPURLResponse)?.statusCode == 200 else { fehler = true; return }
            zeilen = try JSONWert(jsonText: String(decoding: d, as: UTF8.self)).liste
            fehler = zeilen == nil
        } catch { fehler = true }
    }
}

/// Flug eintragen oder ändern (Vorbild `flFormBlk`) als Bereich von unten: Von/Nach mit Flughafen-Suche,
/// Abflug/Ankunft mit Uhrzeit (Ortszeit), Flugnummer, Buchungscode und Sitz (nur Mitreisende sehen sie).
struct FlugBlatt: View {
    let reise: Reise
    let bestehend: Bool
    let speichern: (ReiseAenderung) -> Void
    @Environment(\.dismiss) private var schliessen
    @State private var e: FlugEntwurf
    @State private var ab: Date
    @State private var an: Date
    @State private var abUhr: Date
    @State private var anUhr: Date
    @State private var mitAbUhr: Bool
    @State private var mitAnUhr: Bool
    @State private var anderesAnDatum: Bool
    @State private var fehler: String?
    @State private var loeschenFrage = false

    private static let utc = TimeZone(identifier: "UTC")!

    /// neuer Flug: ab dem letzten Zielflughafen, am Reisebeginn bzw. beim zweiten Flug am Reiseende (`flAdd`)
    init(reise: Reise, flug: Flug?, speichern: @escaping (ReiseAenderung) -> Void) {
        self.reise = reise
        self.speichern = speichern
        bestehend = flug != nil
        var ent: FlugEntwurf
        if let flug {
            ent = FlugEntwurf(flug: flug, buchung: reise.flugBuchung(flug.id))
        } else {
            let letzter = reise.fluege.last
            ent = FlugEntwurf(id: ReiseBearbeiten.neueId("f"), von: letzter?.roh["b"], nach: nil,
                              abTag: letzter == nil ? reise.start : reise.ende)
        }
        let heute = ZeitraumBlatt.datum(ZeitraumBlatt.schluessel(Date(), zone: .current)) ?? Date()
        let abD = ZeitraumBlatt.datum(ent.abTag) ?? heute
        _e = State(initialValue: ent)
        _ab = State(initialValue: abD)
        _an = State(initialValue: ZeitraumBlatt.datum(ent.anTag) ?? abD)
        _abUhr = State(initialValue: Self.uhrDatum(ent.abZeit) ?? Self.uhrDatum("10:00")!)
        _anUhr = State(initialValue: Self.uhrDatum(ent.anZeit) ?? Self.uhrDatum("12:00")!)
        _mitAbUhr = State(initialValue: !ent.abZeit.isEmpty)
        _mitAnUhr = State(initialValue: !ent.anZeit.isEmpty)
        _anderesAnDatum = State(initialValue: !ent.anTag.isEmpty && ent.anTag != ent.abTag)
    }

    static func uhrDatum(_ s: String) -> Date? {
        let t = s.split(separator: ":").compactMap { Int($0) }
        guard t.count == 2 else { return nil }
        return Date(timeIntervalSince1970: Double(t[0] * 3600 + t[1] * 60))
    }
    static func uhrText(_ d: Date) -> String {
        var k = Calendar(identifier: .gregorian)
        k.timeZone = utc
        let c = k.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Von") { FlughafenFeld(wahl: $e.von, platzhalter: "Flughafen, Stadt oder Code") }
                Section("Nach") { FlughafenFeld(wahl: $e.nach, platzhalter: "Flughafen, Stadt oder Code") }
                Section {
                    DatePicker("Abflug", selection: $ab, displayedComponents: .date)
                    Toggle("Uhrzeit (Ortszeit)", isOn: $mitAbUhr.animation())
                    if mitAbUhr { DatePicker("Um", selection: $abUhr, displayedComponents: .hourAndMinute) }
                }
                Section {
                    Toggle("Ankunft an einem anderen Tag", isOn: $anderesAnDatum.animation())
                    if anderesAnDatum { DatePicker("Ankunft", selection: $an, in: ab..., displayedComponents: .date) }
                    Toggle("Ankunftszeit (Ortszeit)", isOn: $mitAnUhr.animation())
                    if mitAnUhr { DatePicker("Um", selection: $anUhr, displayedComponents: .hourAndMinute) }
                }
                Section {
                    TextField("Flugnummer, z. B. LH 400", text: $e.nummer)
                        .textInputAutocapitalization(.characters).autocorrectionDisabled()
                }
                Section {
                    TextField("Buchungscode", text: $e.buchung)
                        .textInputAutocapitalization(.characters).autocorrectionDisabled()
                    TextField("Sitzplatz", text: $e.sitz)
                        .textInputAutocapitalization(.characters).autocorrectionDisabled()
                } footer: {
                    Label("Buchungscode und Sitzplatz sehen nur Mitreisende, nie Beobachter.", systemImage: "lock")
                }
                if bestehend {
                    Section {
                        Button("Flug entfernen", role: .destructive) { loeschenFrage = true }
                            .foregroundStyle(Farbe.loeschen)   // Löschen gedämpft rot (Regel)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .environment(\.timeZone, Self.utc)
            .environment(\.locale, Locale(identifier: "de_DE"))
            .navigationTitle(bestehend ? "Flug" : "Flug hinzufügen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) } }
            .safeAreaInset(edge: .bottom) {
                Button(action: sichern) {
                    Text("Speichern").font(.system(size: 16.5, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 30)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .padding(.horizontal, 18)
                .padding(.bottom, 8)
            }
            .alert("Flug prüfen", isPresented: Binding(get: { fehler != nil }, set: { if !$0 { fehler = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(fehler ?? "") }
            .alert("Flug entfernen?", isPresented: $loeschenFrage) {
                Button("Entfernen", role: .destructive) {
                    speichern(.flugLoeschen(id: e.id))
                    schliessen()
                }
                Button("Abbrechen", role: .cancel) {}
            }
        }
        .presentationDetents([.large])
        .blattGrund()
        .presentationDragIndicator(.visible)
        .onChange(of: ab) { _, v in if an < v { an = v } } // Wähler zieht ein zu frühes Datum nicht nach
        .task { await FlughafenListe.shared.laden() }
    }

    private func sichern() {
        var x = e
        x.abTag = ZeitraumBlatt.schluessel(ab)
        x.anTag = anderesAnDatum ? ZeitraumBlatt.schluessel(an) : ""
        x.abZeit = mitAbUhr ? Self.uhrText(abUhr) : ""
        x.anZeit = mitAnUhr ? Self.uhrText(anUhr) : ""
        switch x.eintrag() {
        case .failure(let f): fehler = f.text
        case .success(let r):
            speichern(.flugSpeichern(flug: r.flug, buchung: r.buchung))
            schliessen()
        }
    }
}

/// Gewählter Flughafen mit „Ändern“, sonst Suchfeld mit bis zu 6 Treffern (`apField`/`apInput`)
struct FlughafenFeld: View {
    @Binding var wahl: JSONWert?
    let platzhalter: String
    @State private var frage = ""
    private var liste: FlughafenListe { .shared }

    var body: some View {
        if let w = wahl {
            HStack {
                Text(w["c"]?.text ?? "").font(.system(size: 15.5, weight: .semibold)).foregroundStyle(Farbe.text)
                Text(name(w)).font(.system(size: 14.5)).foregroundStyle(Farbe.leise).lineLimit(1)
                Spacer()
                Button("Ändern") { wahl = nil; frage = "" }
                    .font(.system(size: 14.5, weight: .medium))
                    .buttonStyle(.borderless)
            }
        } else {
            TextField(platzhalter, text: $frage)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            if let z = liste.zeilen {
                let t = Flughaefen.finden(frage, in: z)
                ForEach(Array(t.enumerated()), id: \.offset) { _, a in
                    Button { wahl = a } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(a["c"]?.text ?? "") · \(a["n"]?.text ?? "")").font(.system(size: 15, weight: .medium)).foregroundStyle(Farbe.text)
                            Text([a["ci"]?.text, a["cc"]?.text].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ", "))
                                .font(.system(size: 13)).foregroundStyle(Farbe.leise)
                        }
                    }
                }
                if t.isEmpty && frage.trimmingCharacters(in: .whitespaces).count >= 2 {
                    Text("Kein Flughafen gefunden. Versuch den Code (z. B. FRA) oder die Stadt.")
                        .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                }
            } else if liste.fehler {
                Text("Flughafenliste gerade nicht ladbar (keine Verbindung?).").font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
            }
        }
    }

    private func name(_ w: JSONWert) -> String {
        let n = w["n"]?.text ?? "", ci = w["ci"]?.text ?? ""
        return !ci.isEmpty && !n.contains(ci) ? "\(n), \(ci)" : n
    }
}
