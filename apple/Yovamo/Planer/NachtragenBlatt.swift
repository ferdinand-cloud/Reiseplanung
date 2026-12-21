import SwiftUI
import FirebaseAuth
import YovamoKern

/// Alte Reise nachtragen als Bereich von unten (Vorbild Web-App `rnOpen`, Entwurf A2 „Ein Blatt“, 09.12.2026):
/// Name (einzige Pflicht), besuchte Städte/Regionen/Länder über die Apple-Suche, ungefähre Zeit (Jahr genügt,
/// genauer: Jahreszeit · Monate · Zeitraum) für die ganze Reise und je Stadt. Die Reise ist abgeschlossen (`fin`)
/// und erst nur für dich sichtbar; die Freigabe lässt sich hier und später in den Reise-Einstellungen ändern.
/// × rechts, Hauptaktion „Reise anlegen“ unten über die volle Breite.
struct NachtragenBlatt: View {
    let uid: String
    var fertig: (String) -> Void = { _ in }
    /// Vorhandene nachgetragene Reise bearbeiten (Web `rnpEdit`: Name, Städte, Zeit; „Sichern“ statt „Reise anlegen“)
    var bearbeiten: Reise? = nil
    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @State private var name = ""
    @State private var ziele: [Nachtragen.Ziel] = []
    /// ids parallel zu `ziele` (nur beim Bearbeiten: vorhandene Ziele behalten ihre id)
    @State private var zielIds: [String] = []
    @State private var geladen = false
    @State private var jahr: Int?
    /// von Hand genauer gewählte Zeit der ganzen Reise (Jahreszeit, Monate oder Zeitraum)
    @State private var genauer: Nachtragen.Zeit?
    @State private var frei = "p"
    @State private var suche = false
    @State private var zeitFuer: ZeitZiel?
    @State private var alleFragen = false
    @State private var laeuft = false
    @State private var meldung: String?
    @FocusState private var nameFokus: Bool
    @Environment(\.dismiss) private var schliessen

    struct ZeitZiel: Identifiable { let index: Int; var id: Int { index } }   // -1 = ganze Reise

    private var handZeit: Nachtragen.Zeit? {
        var z = genauer ?? Nachtragen.Zeit()
        if z.jahr == nil && z.von == nil { z.jahr = jahr }
        return z.gesetzt ? z : nil
    }
    private var reiseZeit: Nachtragen.Zeit? { Nachtragen.reiseZeit(handZeit: handZeit, ziele: ziele) }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name der Reise") {
                    TextField("z. B. Roadtrip USA 2024", text: $name)
                        .focused($nameFokus)
                        .submitLabel(.done)
                }
                Section {
                    ForEach(Array(ziele.enumerated()), id: \.offset) { i, z in
                        Button { zeitFuer = ZeitZiel(index: i) } label: {
                            HStack {
                                Label(z.name, systemImage: "mappin").foregroundStyle(.primary)
                                Spacer()
                                Text(zeitText(z.zeit, mitJahr: jahr) ?? "Zeit wählen")
                                    .foregroundStyle(z.zeit == nil ? Farbe.akzent : Farbe.leise)
                                    .font(.subheadline)
                            }
                        }
                    }
                    .onDelete { ziele.remove(atOffsets: $0); if zielIds.count > ziele.count { zielIds.remove(atOffsets: $0) } }
                    .onMove { ziele.move(fromOffsets: $0, toOffset: $1); if bearbeiten != nil { zielIds.move(fromOffsets: $0, toOffset: $1) } }
                    Button { suche = true } label: { Label("Stadt, Region oder Land", systemImage: "plus") }
                } header: {
                    Text("Besuchte Städte")
                } footer: {
                    Text("Optional. Je Stadt lässt sich eine eigene Zeit wählen.")
                }
                if bearbeiten == nil {
                    Section {
                        // Web „Mehrere auf einmal“ (rnlist): eine Zeile je Reise
                        NavigationLink {
                            NachtragenListeSeite(uid: uid) { fertig(""); schliessen() }
                        } label: {
                            Label("Mehrere auf einmal", systemImage: "list.bullet")
                        }
                    }
                }
                Section {
                    Picker("Jahr", selection: $jahr) {
                        Text("Weiß ich nicht").tag(Int?.none)
                        ForEach(Self.jahre, id: \.self) { Text(String($0)).tag(Int?.some($0)) }
                    }
                    .pickerStyle(.menu)
                    Button { zeitFuer = ZeitZiel(index: -1) } label: {
                        HStack {
                            Text(ziele.isEmpty ? "Genauer" : "Ganze Reise").foregroundStyle(.primary)
                            Spacer()
                            Text(ganzeReiseText).foregroundStyle(Farbe.leise).font(.subheadline)
                            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Farbe.leise)
                        }
                    }
                } header: {
                    Text("Wann?")
                } footer: {
                    Text("Optional – das Jahr genügt.")
                }
                if bearbeiten == nil {
                Section {
                    Picker("Wer sieht die Reise", selection: Binding(get: { frei }, set: { v in
                        if v == "a" { alleFragen = true } else { frei = v }
                    })) {
                        Text("Privat").tag("p")
                        Text("Freunde").tag("f")
                        Text("Alle").tag("a")
                    }
                    .pickerStyle(.segmented)
                } header: {
                    Text("Wer sieht die Reise")
                } footer: {
                    Text(frei == "p" ? "Erst nur für dich sichtbar. Freigeben kannst du später – je Reise."
                                     : "Freigabe zeigt die ganze Reise. Einzelne Orte und Fotos können privat bleiben.")
                }
                }
            }
            .environment(\.timeZone, ZeitWahlBlatt.utc)
            .environment(\.locale, Locale(identifier: "de_DE"))
            .navigationTitle(bearbeiten == nil ? "Reise nachtragen" : "Reise bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) } }
            .safeAreaInset(edge: .bottom) {
                Button(action: anlegen) {
                    Group {
                        if laeuft { ProgressView() } else { Text(bearbeiten == nil ? "Reise anlegen" : "Sichern") }
                    }
                    .font(.system(size: 16.5, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 30)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .disabled(Nachtragen.fehler(name: name) != nil || laeuft)
                .padding(.horizontal, 18)
                .padding(.bottom, 8)
            }
            .onAppear { if let r = bearbeiten { laden(r) } else { nameFokus = true } }
            .sheet(isPresented: $suche) { Group {
                OrtSucheAnsicht(titel: "Stadt, Region oder Land") { t in
                    ziele.append(.init(name: t.name, breite: t.breite, laenge: t.laenge))
                    if bearbeiten != nil { zielIds.append(ReiseBearbeiten.neueId("o")) }
                }
            }.blattGrund() }
            .sheet(item: $zeitFuer) { ziel in
                zeitBlatt(ziel.index)
            }
            .alert("Für alle sichtbar?", isPresented: $alleFragen) {
                Button("Abbrechen", role: .cancel) {}
                Button("Für alle") { frei = "a" }
            } message: {
                Text("Alle Nutzer der App sehen die Orte dieser Reise mit deinen Bewertungen. Einzeln private Orte und Fotos bleiben privat. Du kannst das jederzeit zurücknehmen.")
            }
            .alert(meldung ?? "", isPresented: Binding(get: { meldung != nil }, set: { if !$0 { meldung = nil } })) {
                Button("OK", role: .cancel) {}
            }
        }
        .presentationDetents([.large])
        .blattGrund()
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(bearbeiten == nil && (!name.isEmpty || !ziele.isEmpty))
    }

    static var jahre: [Int] {
        let y = Calendar(identifier: .gregorian).component(.year, from: Date())
        return Array(stride(from: y, through: y - 60, by: -1))
    }

    private var ganzeReiseText: String {
        if let g = genauer, g.genau { return zeitText(g, mitJahr: jahr) ?? "" }
        if let z = reiseZeit, z.auto, !z.text.isEmpty { return z.text }
        return "Jahreszeit, Monate oder Zeitraum"
    }

    private func zeitText(_ z: Nachtragen.Zeit?, mitJahr: Int?) -> String? {
        guard var z, z.gesetzt else { return nil }
        if z.jahr == nil && z.von == nil { z.jahr = mitJahr }
        return z.text
    }

    @ViewBuilder private func zeitBlatt(_ i: Int) -> some View {
        if i >= 0, i < ziele.count {
            ZeitWahlBlatt(titel: ziele[i].name, frage: "Wann warst du dort?", zeit: ziele[i].zeit, reiseJahr: jahr) { neu in
                guard i < ziele.count else { return }
                // gleiches Jahr wie die Reise nicht doppelt merken (`rnTimeOk`)
                var z = neu
                if let y = z?.jahr, y == jahr, z?.von == nil { z?.jahr = nil }
                ziele[i].zeit = (z?.gesetzt ?? false) ? z : nil
            }
        } else {
            ZeitWahlBlatt(titel: "Ganze Reise", frage: "Wann war die Reise?", zeit: genauer ?? jahr.map { Nachtragen.Zeit(jahr: $0) },
                          reiseJahr: nil) { neu in
                if let z = neu, z.gesetzt {
                    jahr = z.jahr ?? z.von.flatMap { Int($0.prefix(4)) } ?? jahr
                    genauer = z.genau ? z : nil
                } else {
                    genauer = nil
                }
            }
        }
    }

    /// Felder aus der Reise füllen (Web `rnpEdit`)
    private func laden(_ r: Reise) {
        guard !geladen else { return }
        geladen = true
        name = r.name
        let pz = Nachtragen.Zeit(r.roh["pz"])
        jahr = pz?.jahr ?? pz?.von.flatMap { Int($0.prefix(4)) }
        genauer = (pz?.genau ?? false) ? pz : nil
        var zs: [Nachtragen.Ziel] = [], ids: [String] = []
        for w in r.roh["orte"]?.liste ?? [] {
            guard let n = w["n"]?.text, !n.isEmpty else { continue }
            var z = Nachtragen.Zeit(w["pz"])
            // gleiches Jahr wie die Reise nicht doppelt merken (wie beim Anlegen)
            if let y = z?.jahr, y == jahr, z?.von == nil { z?.jahr = nil }
            zs.append(.init(name: n, breite: w["la"]?.zahl, laenge: w["lo"]?.zahl, zeit: (z?.gesetzt == true || z?.genau == true) ? z : nil))
            ids.append(w["id"]?.text ?? ReiseBearbeiten.neueId("o"))
        }
        ziele = zs; zielIds = ids
    }

    private func anlegen() {
        if let f = Nachtragen.fehler(name: name) { meldung = f; return }
        if bearbeiten != nil {
            guard let modell else { return }
            laeuft = true
            Task {
                defer { laeuft = false }
                if let f = await modell.aendern(.nachtragBearbeiten(name: name, ziele: ziele, zielIds: zielIds, handZeit: handZeit)) {
                    meldung = f
                } else {
                    schliessen()
                }
            }
            return
        }
        var roh = Nachtragen.reise(id: ReiseBearbeiten.neueId("t"), name: name, ziele: ziele, handZeit: handZeit)
        if frei != "p" { roh = ReiseAenderung.freigabe(wert: frei, uid: uid).anwenden(auf: roh) }
        let mail = Auth.auth().currentUser?.email ?? ""
        laeuft = true
        Task {
            defer { laeuft = false }
            do {
                let id = try await ReiseSpeicher.anlegen(roh, uid: uid, mail: mail, heute: heuteSchluessel(),
                                                         minutenOst: TimeZone.current.secondsFromGMT() / 60)
                fertig(id)
                schliessen()
            } catch {
                meldung = (error as? LocalizedError)?.errorDescription ?? "Nachtragen hat nicht geklappt. Nichts gespeichert."
            }
        }
    }
}

/// Ungefähre Zeit wählen (Web-App `rnTimeHTML`): Jahr, dazu genauer Jahreszeit · Monate (mehrere) · Zeitraum.
/// `fertig(nil)` = Zeit entfernen.
struct ZeitWahlBlatt: View {
    let titel: String
    let frage: String
    let reiseJahr: Int?
    let fertig: (Nachtragen.Zeit?) -> Void
    @State private var z: Nachtragen.Zeit
    @State private var art: Art
    @State private var von: Date
    @State private var bis: Date
    /// im Reiter Zeitraum schon ein Datum gewählt
    @State private var mitZeitraum: Bool
    @State private var meldung: String?
    private let hatteZeit: Bool
    @Environment(\.dismiss) private var schliessen

    static let utc = TimeZone(identifier: "UTC")!
    enum Art: String, CaseIterable { case jahreszeit = "Jahreszeit", monate = "Monate", zeitraum = "Zeitraum" }

    init(titel: String, frage: String, zeit: Nachtragen.Zeit?, reiseJahr: Int?, fertig: @escaping (Nachtragen.Zeit?) -> Void) {
        self.titel = titel; self.frage = frage; self.reiseJahr = reiseJahr; self.fertig = fertig
        let start = zeit ?? Nachtragen.Zeit()
        _z = State(initialValue: start)
        _art = State(initialValue: start.von != nil ? .zeitraum : start.jahreszeit != nil ? .jahreszeit : .monate)
        let y = start.jahr ?? reiseJahr ?? Calendar(identifier: .gregorian).component(.year, from: Date())
        let a = start.von.flatMap(ZeitraumBlatt.datum) ?? ZeitraumBlatt.datum(String(format: "%04d-07-01", y)) ?? Date()
        _von = State(initialValue: a)
        _bis = State(initialValue: start.bis.flatMap(ZeitraumBlatt.datum) ?? a)
        _mitZeitraum = State(initialValue: start.von != nil)
        hatteZeit = zeit?.gesetzt ?? false
    }

    private var ergebnis: Nachtragen.Zeit {
        var r = Nachtragen.Zeit(jahr: z.jahr)
        switch art {
        case .jahreszeit: r.jahreszeit = z.jahreszeit
        case .monate: r.monate = z.monate.sorted()
        case .zeitraum:
            if mitZeitraum {
                r.von = ZeitraumBlatt.schluessel(von); r.bis = ZeitraumBlatt.schluessel(max(von, bis))
                r.jahr = Int(r.von!.prefix(4))
            }
        }
        return r
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Jahr") {
                    Picker("Jahr", selection: $z.jahr) {
                        Text(reiseJahr.map { "Wie die Reise (\($0))" } ?? "Weiß ich nicht").tag(Int?.none)
                        ForEach(NachtragenBlatt.jahre, id: \.self) { Text(String($0)).tag(Int?.some($0)) }
                    }
                    .pickerStyle(.menu)
                }
                Section {
                    Picker("Genauer", selection: $art) {
                        ForEach(Art.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                    switch art {
                    case .jahreszeit:
                        raster(Nachtragen.jahreszeiten.map { ($0.schluessel, $0.name) }, spalten: 2,
                               an: { z.jahreszeit == $0 }) { k in z.jahreszeit = z.jahreszeit == k ? nil : k }
                    case .monate:
                        raster((1...12).map { (String($0), Self.monatKurz($0)) }, spalten: 4,
                               an: { z.monate.contains(Int($0) ?? 0) }) { k in
                            let m = Int(k) ?? 0
                            if let i = z.monate.firstIndex(of: m) { z.monate.remove(at: i) } else { z.monate.append(m) }
                        }
                    case .zeitraum:
                        DatePicker("Von", selection: Binding(get: { von }, set: { von = $0; mitZeitraum = true; if bis < $0 { bis = $0 } }),
                                   displayedComponents: .date)
                        DatePicker("Bis", selection: Binding(get: { bis }, set: { bis = $0; mitZeitraum = true }), in: von...,
                                   displayedComponents: .date)
                    }
                } header: {
                    Text(art == .monate ? "Genauer · mehrere möglich" : "Genauer · optional")
                } footer: {
                    Text(zusammenfassung).font(.subheadline.weight(.semibold)).foregroundStyle(.primary).padding(.top, 6)
                }
                if hatteZeit {
                    Section {
                        Button("Zeit entfernen", role: .destructive) { fertig(nil); schliessen() }
                            .foregroundStyle(Farbe.loeschen)   // Löschen gedämpft rot (Regel)
                    }
                }
            }
            .environment(\.timeZone, Self.utc)
            .environment(\.locale, Locale(identifier: "de_DE"))
            .navigationTitle(titel)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    VStack(spacing: 0) {
                        Text(titel).font(.headline)
                        Text(frage).font(.caption).foregroundStyle(Farbe.leise)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) }
            }
            .safeAreaInset(edge: .bottom) {
                Button(action: uebernehmen) {
                    Text("Übernehmen").font(.system(size: 16.5, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 30)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .padding(.horizontal, 18)
                .padding(.bottom, 8)
            }
            .alert(meldung ?? "", isPresented: Binding(get: { meldung != nil }, set: { if !$0 { meldung = nil } })) {
                Button("OK", role: .cancel) {}
            }
        }
        .presentationDetents([.large])
        .blattGrund()
        .presentationDragIndicator(.visible)
    }

    private var zusammenfassung: String {
        var e = ergebnis
        if e.jahr == nil && e.von == nil { e.jahr = reiseJahr }
        let t = e.text
        return t.isEmpty ? "Noch keine Zeit" : t
    }

    private func uebernehmen() {
        let e = ergebnis
        if let f = Nachtragen.zeitFehler(e, reiseJahr: reiseJahr) { meldung = f; return }
        fertig(e)
        schliessen()
    }

    static func monatKurz(_ m: Int) -> String {
        ["Jan", "Feb", "März", "Apr", "Mai", "Juni", "Juli", "Aug", "Sep", "Okt", "Nov", "Dez"][m - 1]
    }

    private func raster(_ werte: [(String, String)], spalten: Int, an: @escaping (String) -> Bool,
                        tippen: @escaping (String) -> Void) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: spalten), spacing: 8) {
            ForEach(werte, id: \.0) { w in
                let ein = an(w.0)
                Button { tippen(w.0) } label: {
                    Text(w.1).font(.system(size: 15, weight: ein ? .semibold : .regular))
                        .frame(maxWidth: .infinity).frame(height: 40)
                        .foregroundStyle(ein ? Farbe.aufAkzent : Color.primary)
                        .akzentWahl(ein, sonst: Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(ein ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }
}
