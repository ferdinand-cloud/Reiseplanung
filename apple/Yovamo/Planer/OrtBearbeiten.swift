import SwiftUI
import YovamoKern

/// Ort im Tagesplan bearbeiten (nur Mitreisende), unter dem Ort-Inhalt:
/// Bewertung je Person (7 Stufen wie `RATES`, „Overrated“ eigene Markierung), Highlight des Tages, Uhrzeit, Notiz, Fotos.
/// Jede Änderung speichert sofort über `ReiseModell.aendern` (nur `priv/data`).
struct OrtBearbeiten: View {
    let basis: Reise
    let ort: Ort
    let modell: ReiseModell
    /// immer der aktuelle Stand (auch wenn die Seite darüber einen älteren hält)
    private var reise: Reise { modell.reise ?? basis }
    @State private var meldung: String?
    @State private var notiz = ""
    @State private var zeit = Date()
    @State private var zeitAn = false
    @State private var zeitAufgabe: Task<Void, Never>?
    @FocusState private var notizFokus: Bool
    @State private var name = ""
    @FocusState private var nameFokus: Bool

    private static let utc = TimeZone(identifier: "UTC")!
    private var ich: String { modell.ich }
    private var besitzer: String { modell.personen.besitzer }
    private var stufe: Int { reise.bewertung(ort.id, von: ich, besitzer: besitzer) }
    private var over: Bool { reise.overrated(ort.id, von: ich, besitzer: besitzer) }
    private var tag: String? { reise.tag(von: ort.id) }
    private var echterOrt: Bool { ort.art != "hotel" && !ort.istPlatzhalter }

    var body: some View {
        VStack(spacing: 12) {
            if reise.kannUmbenennen(ort.id) { umbenennen }
            if echterOrt { bewerten }
            if tag != nil || echterOrt { planung }
            notizFeld
            if echterOrt {
                Insel {
                    OrtFotosKnopf(modell: modell, ort: ort.id) {
                        InselZeile(titel: "Fotos hinzufügen", unter: "Aus der Mediathek", pfeil: false) {
                            SymbolKreis(symbol: "photo.badge.plus")
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .speicherMeldung($meldung)
        .onAppear { laden() }
        .onChange(of: reise.notiz(ort.id)) { _, n in if !notizFokus { notiz = n ?? "" } }
        .onChange(of: reise.uhrzeit(ort.id)) { _, _ in if zeitAufgabe == nil { zeitLaden() } }
        .onDisappear {
            if notizFokus || notiz != (reise.notiz(ort.id) ?? "") { notizSpeichern() }
            if let z = zeitAufgabe { z.cancel(); zeitSpeichern() }
        }
    }

    private func speichern(_ a: ReiseAenderung) {
        Task { meldung = await modell.aendern(a) }
    }

    // MARK: Bewerten

    /// Eigene Orte umbenennen (`rename`, nur `canRename`): speichert beim Bestätigen oder Verlassen des Felds
    private var umbenennen: some View {
        Insel {
            HStack(spacing: 12) {
                SymbolKreis(symbol: "pencil")
                TextField("Name", text: $name)
                    .font(.system(size: 15.5))
                    .focused($nameFokus)
                    .submitLabel(.done)
                    .onSubmit(namenSpeichern)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 52)
        }
        .onAppear { name = reise.orte[ort.id]?.name ?? ort.name }
        .onChange(of: nameFokus) { _, an in if !an { namenSpeichern() } }
    }

    private func namenSpeichern() {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let alt = reise.orte[ort.id]?.name ?? ort.name
        guard !n.isEmpty else { name = alt; return }
        guard n != alt else { return }
        Task { meldung = await modell.aendern(.ortUmbenennen(ort: ort.id, name: n)) }
    }

    private var bewerten: some View {
        VStack(spacing: 6) {
            InselTitel(text: "Deine Bewertung")
            Insel {
                Menu {
                    Picker("Bewertung", selection: Binding(get: { stufe }, set: { speichern(.bewertung(ort: ort.id, uid: ich, stufe: $0)) })) {
                        ForEach(Bewertung.stufen, id: \.code) { s in Text(s.name).tag(s.code) }
                        Text("Keine Bewertung").tag(0)
                    }
                } label: {
                    InselZeile(titel: Bewertung.name(stufe == 0 ? nil : stufe) ?? "Noch nicht bewertet",
                               unter: "Nur deine Bewertung, die anderen bewerten selbst", pfeil: false) {
                        SymbolKreis(symbol: stufe == 0 ? "star" : "star.fill")
                    }
                }
                .buttonStyle(.plain)
                InselLinie()
                schalter("Overrated", symbol: "hand.thumbsdown", an: over) {
                    speichern(.overrated(ort: ort.id, uid: ich, an: $0))
                }
                if let k = tag {
                    InselLinie()
                    let hl = reise.tagesHighlight(k) == ort.name
                    schalter("Highlight des Tages", symbol: hl ? "sparkles" : "sparkle", an: hl) { _ in
                        speichern(.tagesHighlight(tag: k, name: ort.name))
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: stufe)
    }

    private func schalter(_ titel: String, symbol: String, an: Bool, setzen: @escaping (Bool) -> Void) -> some View {
        Toggle(isOn: Binding(get: { an }, set: setzen)) {
            HStack(spacing: 12) {
                SymbolKreis(symbol: symbol)
                Text(titel).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
            }
        }
        .tint(Farbe.akzent)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    // MARK: Uhrzeit

    /// Insel „Planung“ wie Web `.jp-pls` (einheitlicher Aufbau A, Ferdinand 21.12.2026): Zeilen Uhrzeit und Sichtbar für
    private var planung: some View {
        VStack(spacing: 6) {
            InselTitel(text: "Planung")
            Insel {
                if tag != nil { uhrzeitZeile }
                if tag != nil && echterOrt { InselLinie() }
                if echterOrt { sichtbarZeile }
            }
        }
    }

    private var sichtbarZeile: some View {
        HStack(spacing: 12) {
            SymbolKreis(symbol: "eye")
            Text("Sichtbar für").font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
            Spacer(minLength: 8)
            SichtbarkeitKnopf(modell: modell, ort: ort.unterortVon ?? ort.id)
                .font(.system(size: 15))
                .tint(Farbe.leise)
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 52)
    }

    private var uhrzeitZeile: some View {
            HStack(spacing: 12) {
                SymbolKreis(symbol: "clock")
                Toggle(isOn: Binding(get: { zeitAn }, set: { an in
                    zeitAn = an
                    zeitAufgabe?.cancel(); zeitAufgabe = nil
                    speichern(.uhrzeit(ort: ort.id, zeit: an ? Self.text(zeit) : nil))
                })) {
                    Text("Uhrzeit").font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                }
                .tint(Farbe.akzent)
                if zeitAn {
                    DatePicker("Uhrzeit", selection: $zeit, displayedComponents: .hourAndMinute)
                        .labelsHidden()
                        .environment(\.timeZone, Self.utc)
                        .environment(\.locale, Locale(identifier: "de_DE"))
                        .onChange(of: zeit) { _, _ in zeitVormerken() }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
    }

    /// Drehen am Rad nicht bei jedem Schritt speichern: kurz warten
    private func zeitVormerken() {
        guard zeitAn, Self.text(zeit) != reise.uhrzeit(ort.id) else { return }
        zeitAufgabe?.cancel()
        zeitAufgabe = Task {
            try? await Task.sleep(for: .milliseconds(700))
            guard !Task.isCancelled else { return }
            zeitSpeichern()
        }
    }

    private func zeitSpeichern() {
        zeitAufgabe = nil
        let t = Self.text(zeit)
        guard zeitAn, t != reise.uhrzeit(ort.id) else { return }
        speichern(.uhrzeit(ort: ort.id, zeit: t))
    }

    static func text(_ d: Date) -> String {
        let c = Calendar(identifier: .gregorian)
        var cal = c; cal.timeZone = utc
        let k = cal.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", k.hour ?? 0, k.minute ?? 0)
    }

    static func datum(_ s: String?) -> Date? {
        guard let s, s.count >= 4 else { return nil }
        let p = s.split(separator: ":").compactMap { Int($0) }
        guard p.count >= 2 else { return nil }
        var cal = Calendar(identifier: .gregorian); cal.timeZone = utc
        return cal.date(from: DateComponents(year: 2000, month: 1, day: 1, hour: p[0], minute: p[1]))
    }

    // MARK: Notiz

    private var notizFeld: some View {
        VStack(spacing: 6) {
            HStack {
                InselTitel(text: "Notiz")
                // Web jp-pv: Sichtbarkeit der Notiz (Haupt-Thread, Karte/InhaltSichtbarkeit.swift)
                if !(reise.notiz(ort.id) ?? "").isEmpty {
                    InhaltSichtbarkeit(modell: modell, inhalt: .notiz, ort: ort.id).padding(.trailing, 6).padding(.top, 6)
                }
            }
            Insel {
                TextField("Notiz hinzufügen", text: $notiz, axis: .vertical)
                    .font(.system(size: 15))
                    .lineLimit(2...10)
                    .focused($notizFokus)
                    .padding(16)
                    .onChange(of: notizFokus) { _, f in if !f { notizSpeichern() } }
                    .toolbar {
                        if notizFokus {
                            ToolbarItem(placement: .keyboard) {
                                HStack { Spacer(); Button("Fertig") { notizFokus = false } }
                            }
                        }
                    }
            }
        }
    }

    private func notizSpeichern() {
        let n = notiz.trimmingCharacters(in: .whitespacesAndNewlines)
        guard n != (reise.notiz(ort.id) ?? "").trimmingCharacters(in: .whitespacesAndNewlines) else { return }
        speichern(.notiz(ort: ort.id, text: n.isEmpty ? nil : notiz))
    }

    private func laden() {
        notiz = reise.notiz(ort.id) ?? ""
        zeitLaden()
    }

    private func zeitLaden() {
        if let d = Self.datum(reise.uhrzeit(ort.id)) { zeit = d; zeitAn = true }
        else {
            zeitAn = false
            zeit = Self.datum("12:00") ?? Date()
        }
    }
}
