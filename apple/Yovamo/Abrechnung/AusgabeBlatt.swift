import SwiftUI
import PhotosUI
import YovamoKern

// Ausgabe hinzufügen/bearbeiten (Web `kstEdRender`, #kstEd, Entwurf A, Ferdinand 19.12.2026):
// Betragsfeld mit Rechnen („62+22“) und Währung, Titel, Bezahlt von, Datum (→ Reisetag), Kategorie, Beleg (optional),
// Aufteilung Gleich · Beträge · Prozent · Anteile. Eintippen bei Beträge/Prozent fixiert die Person (Schloss),
// der Rest verteilt sich automatisch; Feld leeren = wieder automatisch. Speichern erst, wenn alles verteilt ist.
// Fremde Währung ohne Kurs: fragt den festen Kurs für die ganze Reise ab.

struct AusgabeBlatt: View {
    let reise: Reise
    let eintrag: Abrechnung.Eintrag?
    @Environment(AbrechnungModell.self) private var modell
    @Environment(\.dismiss) private var schliessen

    @State private var betragText = ""
    @State private var titel = ""
    @State private var waehrung = "EUR"
    @State private var zahler = ""
    @State private var datum = Date()
    @State private var kategorie = ""
    @State private var art: Abrechnung.Art = .gleich
    @State private var dabei: Set<String> = []
    /// Eingaben je Person als Text (fixiert, wenn nicht leer)
    @State private var eingaben: [String: String] = [:]
    @State private var belege: [String] = []
    @State private var neueBelege: [Data] = []
    @State private var fotoWahl: PhotosPickerItem?
    @State private var bereit = false
    @State private var speichert = false
    @State private var kursFrage = false
    @State private var kursText = ""
    @State private var loeschenFragen = false
    @FocusState private var fokus: String?

    private var nurLesen: Bool { !modell.darfAendern(eintrag) }
    private var betrag: Int? { Abrechnung.betragLesen(betragText) }
    private var teilnehmer: [String] {
        let ps = modell.personen
        return ps.filter { dabei.contains($0) } + dabei.filter { !ps.contains($0) }.sorted()
    }
    private var werte: [String: Double] {
        guard art != .gleich else { return [:] }
        var v: [String: Double] = [:]
        for p in teilnehmer { if let t = eingaben[p], !t.isEmpty, let x = Abrechnung.wertLesen(art, t) { v[p] = x } }
        return v
    }
    private var ergebnis: Abrechnung.Ergebnis {
        modell.aufteilen(betrag: betrag ?? 0, teilnehmer: teilnehmer, art: art, werte: werte, zahler: zahler)
    }
    private var gut: Bool {
        guard let b = betrag, b > 0 else { return false }
        let r = ergebnis
        return !teilnehmer.isEmpty && r.offen == 0 && !r.anteile.isEmpty && !titel.trimmingCharacters(in: .whitespaces).isEmpty
    }
    private var waehrungen: [String] {
        var w = [modell.konfig.waehrung] + modell.konfig.kurse.keys.sorted() + Abrechnung.waehrungen
        var gesehen = Set<String>()
        w = w.filter { gesehen.insert($0).inserted }
        return w
    }

    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: eintrag == nil ? "Ausgabe hinzufügen" : nurLesen ? "Ausgabe" : "Ausgabe bearbeiten")
            ScrollView {
                VStack(spacing: 14) {
                    betragFeld
                    feld { TextField("Wofür? z. B. Abendessen", text: $titel).textInputAutocapitalization(.sentences) }
                    angaben
                    aufteilung
                    if eintrag != nil && !nurLesen {
                        Button(role: .destructive) { loeschenFragen = true } label: {
                            Text("Ausgabe löschen").font(.system(size: 15.5, weight: .medium)).frame(maxWidth: .infinity).frame(height: 48)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Farbe.loeschen)
                        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
                .disabled(nurLesen)
            }
            .weicheKante()
            .scrollDismissesKeyboard(.interactively)
        }
        .hauptAktionUnten {
            if !nurLesen {
                VStack(spacing: 8) {
                    status.font(.system(size: 13.5)).frame(maxWidth: .infinity).padding(.horizontal, 16)
                    HauptAktion(titel: speichert ? "Speichert …" : "Speichern") { speichernPruefen() }
                        .disabled(!gut || speichert)
                        .accessibilityIdentifier("ausgabeSpeichern")
                }
            }
        }
        .bereich(nurHoch: true)
        .onAppear(perform: vorbereiten)
        .onChange(of: fotoWahl) { _, w in laden(w) }
        .alert("Kurs für \(waehrung)", isPresented: $kursFrage) {
            TextField("z. B. 0,92", text: $kursText).keyboardType(.decimalPad)
            Button("Abbrechen", role: .cancel) {}
            Button("Kurs speichern") { kursSpeichern() }
        } message: {
            Text("Fester Kurs für die ganze Reise: 1 \(waehrung) = ? \(modell.konfig.waehrung). Ändern kannst du ihn später unter „Währung, Kurse, Gäste“.")
        }
        .confirmationDialog("Ausgabe löschen?", isPresented: $loeschenFragen, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) {
                if let e = eintrag { Task { await modell.loeschen(e) } }
                schliessen()
            }
        } message: {
            Text("„\(titel.isEmpty ? "Ausgabe" : titel)“ verschwindet für alle Mitreisenden aus der Abrechnung.")
        }
    }

    // MARK: Betrag

    private var betragFeld: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                TextField("0,00", text: $betragText)
                    .font(.system(size: 34, weight: .semibold))
                    .keyboardType(.numbersAndPunctuation)
                    .focused($fokus, equals: "betrag")
                    .accessibilityIdentifier("ausgabeBetrag")
                Menu {
                    Picker("Währung", selection: $waehrung) {
                        ForEach(waehrungen, id: \.self) { w in Text("\(Abrechnung.symbol(w)) \(w)").tag(w) }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text("\(Abrechnung.symbol(waehrung)) \(waehrung)").font(.system(size: 16, weight: .semibold))
                        Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(Farbe.text)
                    .padding(.horizontal, 14).frame(height: 40)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: Capsule())
                }
            }
            .padding(.leading, 20).padding(.trailing, 8).frame(height: 70)
            .background(Farbe.feld, in: Capsule())
            if let t = umrechnung {
                Text(t).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).padding(.horizontal, 8)
            }
        }
    }

    private var umrechnung: String? {
        var t: [String] = []
        let ohneVorzeichen = betragText.hasPrefix("-") ? String(betragText.dropFirst()) : betragText
        if ohneVorzeichen.contains(where: { $0 == "+" || $0 == "-" }), let b = betrag {
            t.append("gerechnet aus \(betragText) = \(Abrechnung.geld(b, waehrung))")
        }
        let kw = modell.konfig.waehrung
        if waehrung != kw, let b = betrag, b > 0 {
            let r = modell.konfig.kurs(waehrung)
            t.append(r > 0 ? "≈ \(Abrechnung.geld(Int(sicher: (Double(b) * r).rounded()), kw)) · Kurs \(Abrechnung.kurzText(r))"
                           : "Kurs für \(waehrung) fehlt – beim Speichern eintragen")
        }
        return t.isEmpty ? nil : t.joined(separator: " · ")
    }

    // MARK: Angaben

    private var angaben: some View {
        Insel {
            HStack {
                Text("Bezahlt von").font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                Spacer()
                // Wer zahlt, nimmt teil – aber nur beim Umstellen. `onChange` griff auch beim Öffnen und nahm den Zahler
                // einer gespeicherten Ausgabe ungefragt in die Aufteilung (Analyse 31.12.2026).
                Picker("Bezahlt von", selection: Binding(get: { zahler }, set: { zahler = $0; _ = dabei.insert($0) })) {
                    ForEach(modell.personen, id: \.self) { p in Text(modell.name(p)).tag(p) }
                }
                .tint(Farbe.leise)
            }
            .padding(.leading, 16).padding(.trailing, 8).frame(minHeight: 52)
            InselLinie(einzug: 16)
            HStack(spacing: 10) {
                Text("Datum").font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                let t = Abrechnung.reisetag(datum, start: reise.start, ende: reise.ende)
                if t > 0 { TagKreis(nummer: t, groesse: 22) }
                Spacer()
                DatePicker("Datum", selection: $datum, displayedComponents: .date)
                    .labelsHidden()
                    .environment(\.locale, Locale(identifier: "de_DE"))
            }
            .padding(.leading, 16).padding(.trailing, 12).frame(minHeight: 52)
            InselLinie(einzug: 16)
            HStack(spacing: 0) {
                Menu {
                    Picker("Kategorie", selection: $kategorie) {
                        Text("Keine").tag("")
                        ForEach(Abrechnung.kategorien, id: \.id) { k in Label(k.titel, systemImage: k.symbol).tag(k.id) }
                    }
                } label: {
                    HStack(spacing: 10) {
                        SymbolKreis(symbol: Abrechnung.kategorieSymbol(kategorie))
                        Text(Abrechnung.kategorien.first { $0.id == kategorie }?.titel ?? "Kategorie")
                            .font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text).lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12).frame(minHeight: 56).contentShape(Rectangle())
                }
                Divider()
                PhotosPicker(selection: $fotoWahl, matching: .images) {
                    HStack(spacing: 10) {
                        SymbolKreis(symbol: "camera")
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Beleg").font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                            let n = belege.count + neueBelege.count
                            Text(n == 0 ? "optional" : "\(n) \(n == 1 ? "Foto" : "Fotos")").font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 12).frame(minHeight: 56).contentShape(Rectangle())
                }
                .disabled(belege.count + neueBelege.count >= 5)
            }
            .fixedSize(horizontal: false, vertical: true)
            if !belege.isEmpty || !neueBelege.isEmpty {
                InselLinie(einzug: 16)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(belege, id: \.self) { f in
                            belegBild { FotoFlaeche(quelle: .daten("st:trips/\(modell.reise)/belege/\(f)"), kante: 64) } weg: {
                                belege.removeAll { $0 == f }
                            }
                        }
                        ForEach(Array(neueBelege.enumerated()), id: \.offset) { i, d in
                            belegBild {
                                if let b = UIImage(data: d) { Image(uiImage: b).resizable().scaledToFill() }
                            } weg: { neueBelege.remove(at: i) }
                        }
                    }
                    .padding(.horizontal, 16).padding(.vertical, 10)
                }
                .scrollGrundAus()
            }
        }
    }

    private func belegBild<B: View>(@ViewBuilder _ bild: () -> B, weg: @escaping () -> Void) -> some View {
        bild()
            .frame(width: 64, height: 64)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(alignment: .topTrailing) {
                if !nurLesen {
                    Button(action: weg) {
                        Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).foregroundStyle(.white)
                            .frame(width: 20, height: 20).background(.black.opacity(0.5), in: Circle())
                    }
                    .padding(3)
                    .accessibilityLabel("Beleg entfernen")
                }
            }
    }

    // MARK: Aufteilung

    private var aufteilung: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                InselTitel(text: "Aufteilung")
                Text("\(teilnehmer.count) von \(modell.personen.count) Personen").font(.system(size: 13)).foregroundStyle(Farbe.leise).padding(.top, 6)
                    .fixedSize()
            }
            // Eingaben nur beim Umschalten leeren, fixiert wird erst durch Eintippen (wie `kstEdMode`). `onChange` griff auch
            // beim Öffnen: gespeicherte Beträge, Prozente und Anteile waren weg (Analyse 31.12.2026).
            Picker("Aufteilung", selection: Binding(get: { art }, set: { neu in
                guard neu != art else { return }
                art = neu
                eingaben = [:]
            })) {
                ForEach(Abrechnung.Art.allCases, id: \.self) { a in Text(a.titel).tag(a) }
            }
            .pickerStyle(.segmented)
            Insel {
                let r = ergebnis
                ForEach(Array(modell.personen.enumerated()), id: \.element) { i, p in
                    if i > 0 { InselLinie() }
                    personZeile(p, r)
                }
            }
        }
    }

    private func personZeile(_ p: String, _ r: Abrechnung.Ergebnis) -> some View {
        let an = dabei.contains(p)
        let text = eingaben[p] ?? ""
        let fix = art != .gleich && art != .anteile && !text.isEmpty
        let c = r.anteile[p] ?? 0
        let b = betrag ?? 0
        let auto: String = art == .prozent ? Abrechnung.eingabeText(.prozent, b > 0 ? (Double(c) * 10000 / Double(b)).rounded() : 0)
                                           : Abrechnung.eingabeText(.betraege, Double(c))
        let unter = !an ? "nimmt nicht teil"
            : art == .gleich ? "gleich · \(Abrechnung.geld(c, waehrung))"
            : art == .anteile ? "Anteile · \(Abrechnung.geld(c, waehrung))"
            : (fix ? "fixiert" : "automatisch") + (art == .prozent ? " · \(Abrechnung.geld(c, waehrung))" : "")
        return HStack(spacing: 10) {
            AbrechnungKreis(person: p)
            VStack(alignment: .leading, spacing: 1) {
                Text(modell.name(p)).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text).lineLimit(1)
                Text(unter).font(.system(size: 13)).foregroundStyle(Farbe.leise).lineLimit(1)
            }
            Spacer(minLength: 4)
            if an {
                HStack(spacing: 4) {
                    if fix { Image(systemName: "lock").font(.system(size: 11)).foregroundStyle(Farbe.akzent) }
                    TextField(art == .gleich ? auto : art == .anteile ? "1" : (b > 0 ? auto : "0"),
                              text: Binding(get: { art == .gleich ? "" : eingaben[p] ?? "" }, set: { eingaben[p] = $0 }))
                        .multilineTextAlignment(.trailing)
                        .keyboardType(.decimalPad)
                        .font(.system(size: 16, weight: .medium))
                        .disabled(art == .gleich)
                        .focused($fokus, equals: p)
                        .accessibilityLabel("Anteil \(modell.name(p))")
                    Text(art == .betraege || art == .gleich ? Abrechnung.symbol(waehrung) : art == .prozent ? "%" : "×")
                        .font(.system(size: 15)).foregroundStyle(Farbe.leise)
                }
                .padding(.horizontal, 12)
                .frame(width: 118, height: 38)
                .background(fix ? Color(uiColor: .secondarySystemGroupedBackground) : Farbe.feld, in: Capsule())
                .overlay { if fix { Capsule().stroke(Farbe.akzent, lineWidth: 1.5) } }
            } else {
                Text("–").foregroundStyle(Farbe.leise).frame(width: 118)
            }
            Button {
                if an { _ = dabei.remove(p); eingaben[p] = nil } else { _ = dabei.insert(p) }
            } label: {
                Image(systemName: an ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 24, weight: .light))
                    .foregroundStyle(an ? Farbe.akzent : Farbe.leise.opacity(0.6))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(modell.name(p)) nimmt teil")
            .accessibilityAddTraits(an ? .isSelected : [])
        }
        .padding(.leading, 16).padding(.trailing, 12).padding(.vertical, 8)
        .opacity(an ? 1 : 0.55)
    }

    @ViewBuilder private var status: some View {
        let r = ergebnis
        if (betrag ?? 0) <= 0 {
            Text("Betrag eingeben").foregroundStyle(Farbe.leise)
        } else if teilnehmer.isEmpty {
            Text("Niemand nimmt teil").foregroundStyle(Farbe.loeschen)
        } else if r.offen > 0 {
            HStack(spacing: 4) {
                Text("Noch \(Abrechnung.geld(r.offen, waehrung)) offen").foregroundStyle(Farbe.loeschen)
                Text("·").foregroundStyle(Farbe.leise)
                Button("Rest verteilen") { restVerteilen(r) }.tint(Farbe.akzent)
            }
        } else if r.offen < 0 {
            HStack(spacing: 4) {
                Text("\(Abrechnung.geld(-r.offen, waehrung)) zu viel").foregroundStyle(Farbe.loeschen)
                Text("·").foregroundStyle(Farbe.leise)
                Button("Angleichen") { restVerteilen(r) }.tint(Farbe.akzent)
            }
        } else if titel.trimmingCharacters(in: .whitespaces).isEmpty {
            Text("Verteilt ✓ · Wofür? eintragen").foregroundStyle(Farbe.leise)
        } else {
            Label("Verteilt \(Abrechnung.zahl(betrag ?? 0, waehrung)) von \(Abrechnung.geld(betrag ?? 0, waehrung))", systemImage: "checkmark")
                .foregroundStyle(Farbe.leise)
        }
    }

    /// Fehlbetrag der zuletzt fixierten Person zuschlagen (Beträge) bzw. sie wieder automatisch machen (Prozent) – wie `kstEdRest`
    private func restVerteilen(_ r: Abrechnung.Ergebnis) {
        let fx = teilnehmer.filter { !(eingaben[$0] ?? "").isEmpty }
        guard let p = fx.last else { return }
        if art == .betraege, let v = werte[p] {
            eingaben[p] = Abrechnung.eingabeText(.betraege, max(0, v + Double(r.offen)))
        } else if art == .prozent {
            eingaben[p] = nil
        }
    }

    // MARK: Laden, Speichern

    private func vorbereiten() {
        guard !bereit else { return }
        bereit = true
        let ps = modell.personen
        if let e = eintrag {
            betragText = Abrechnung.eingabeText(.betraege, Double(e.betrag))
            titel = e.titel
            waehrung = e.waehrung
            zahler = e.zahler
            datum = e.datum > 0 ? Date(timeIntervalSince1970: Double(e.datum) / 1000) : Date()
            kategorie = e.kategorie
            art = e.art
            dabei = Set(e.anteile.keys)
            belege = e.belege
            var t: [String: String] = [:]
            for (p, v) in e.werte where art != .gleich { t[p] = Abrechnung.eingabeText(art, v) }
            eingaben = t
        } else {
            waehrung = modell.konfig.waehrung
            zahler = modell.ich
            dabei = Set(ps)
            fokus = nil
        }
    }

    private func laden(_ w: PhotosPickerItem?) {
        guard let w else { return }
        Task {
            if let d = try? await w.loadTransferable(type: Data.self), let jpeg = Self.verkleinern(d) {
                if belege.count + neueBelege.count < 5 { neueBelege.append(jpeg) }
            } else {
                modell.meldung = "Bild konnte nicht gelesen werden."
            }
            fotoWahl = nil
        }
    }

    /// Beleg als JPEG < 2 MB (Storage-Regel), lange Seite höchstens 1600 px
    static func verkleinern(_ d: Data) -> Data? {
        guard let bild = UIImage(data: d) else { return nil }
        let s = bild.size, k = min(1, 1600 / max(s.width, s.height, 1))
        let ziel = CGSize(width: (s.width * k).rounded(), height: (s.height * k).rounded())
        let f = UIGraphicsImageRendererFormat.default()
        f.scale = 1
        let klein = UIGraphicsImageRenderer(size: ziel, format: f).image { _ in bild.draw(in: CGRect(origin: .zero, size: ziel)) }
        for q in [0.8, 0.6, 0.4] { if let j = klein.jpegData(compressionQuality: q), j.count < 1_900_000 { return j } }
        return nil
    }

    private func speichernPruefen() {
        guard gut else { return }
        if modell.konfig.kurs(waehrung) == 0 { kursText = ""; kursFrage = true; return }
        speichern()
    }

    private func kursSpeichern() {
        guard let r = Abrechnung.zahlLesen(kursText), r > 0 else { return }
        var k = modell.konfig
        k.kurse[waehrung] = r
        Task {
            if await modell.konfigSpeichern(k) { speichern() }
        }
    }

    private func speichern() {
        guard gut, let b = betrag else { return }
        let r = ergebnis
        var v: [String: Double] = [:]
        if art != .gleich {
            v = werte
            if art == .anteile { for p in r.anteile.keys { v[p] = v[p] ?? 1 } }
        }
        let tag = Abrechnung.reisetag(datum, start: reise.start, ende: reise.ende)
        let e = Abrechnung.Eintrag(id: eintrag?.id ?? Abrechnung.neueId(), titel: titel.trimmingCharacters(in: .whitespaces),
                                   betrag: b, waehrung: waehrung, zahler: zahler, anteile: r.anteile, art: art, werte: v,
                                   datum: Abrechnung.mittagMs(datum), tag: tag, kategorie: kategorie, belege: belege,
                                   von: eintrag?.von ?? modell.ich, angelegt: eintrag?.angelegt ?? Abrechnung.jetztMs())
        let weg = (eintrag?.belege ?? []).filter { !belege.contains($0) }
        speichert = true
        Task {
            let ok = await modell.speichern(e, neu: eintrag == nil, neueBelege: neueBelege, entfernteBelege: weg)
            speichert = false
            if ok { schliessen() }
        }
    }

    private func feld<I: View>(@ViewBuilder _ inhalt: () -> I) -> some View {
        inhalt()
            .font(.system(size: 17))
            .padding(.horizontal, 20).frame(height: 52)
            .background(Farbe.feld, in: Capsule())
    }
}

extension Abrechnung {
    /// Kurs als Text mit Komma („0,92“)
    static func kurzText(_ x: Double) -> String {
        var s = String(format: "%.6f", x)
        while s.contains(".") && (s.hasSuffix("0") || s.hasSuffix(".")) { s.removeLast() }
        return s.replacingOccurrences(of: ".", with: ",")
    }
}
