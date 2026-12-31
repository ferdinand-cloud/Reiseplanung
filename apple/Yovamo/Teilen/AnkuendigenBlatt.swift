import SwiftUI
import YovamoKern

// Zuständig: Thread „Stories und Ankündigen in der iPhone-App bauen“.
// „Reise ankündigen“ als Bereich von unten, Entwurf B (Ferdinand 08.12.2026, anEdHTML): Reise-Karte mit Titelbild und Zeitraum-Schalter,
// Nachricht, runde Knöpfe „Wer sieht es“ (Alle Freunde · Gruppen · Auswahl · Abonnenten nur Creator), Mitteilung/Story wählbar (beides an),
// Hauptknopf unten volle Breite. Danach öffnet sich der Tipps-Eingang.

struct AnkuendigenBlatt: View {
    let reise: ReiseKopf
    /// bestehende Ankündigung ändern
    var bearbeiten: String?
    /// nach dem Speichern: Tipps-Eingang öffnen
    var fertig: ((String) -> Void)?
    @Environment(\.dismiss) private var schliessen
    private var m: AnkuendigenModell { .shared }

    @State private var roh: Reise?
    @State private var titel: UIImage?
    @State private var titelFoto: String?
    @State private var mitDatum = true
    @State private var von = Date()
    @State private var bis = Date()
    @State private var nachricht = ""
    @State private var wer = "fr"
    @State private var waehlen = "sel"
    @State private var auswahl: Set<String> = []
    @State private var gruppen: Set<String> = []
    @State private var abonnenten = false
    @State private var mitteilung = true
    @State private var story = true
    @State private var teilen = true
    @State private var arbeitet = false
    @State private var fehler: String?
    @State private var auswahlOffen = false

    private var istZiel: Bool { reise.istZiel }
    private var freunde: [String] { FreundeModell.shared.kreis.freunde }
    private var gebiete: (name: String, orte: [JSONWert]) {
        roh.map { Ankuendigen.gebiete($0, istZiel: istZiel) } ?? (reise.name, [])
    }
    private var anzahlAuswahl: Int {
        var a = Ankuendigung(id: "x", jetzt: 0)
        a.wer = "sel"; a.auswahl = Array(auswahl); a.gruppen = Array(gruppen)
        return m.empfaenger(a, abonnenten: []).count
    }
    private var kannSenden: Bool {
        wer == "fr" ? (!freunde.isEmpty || (m.creator && abonnenten)) : (anzahlAuswahl > 0 || (m.creator && abonnenten))
    }
    private var kannDatum: Bool { istZiel || !reise.start.isEmpty }
    private var vonText: String { Self.schluessel(von) }
    private var bisText: String { Self.schluessel(bis) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    karte
                    if istZiel && mitDatum {
                        HStack {
                            DatePicker("Von", selection: $von, displayedComponents: .date)
                            DatePicker("Bis", selection: $bis, in: von..., displayedComponents: .date)
                        }
                        .labelsHidden()
                        .environment(\.locale, Locale(identifier: "de_DE"))
                        // Der Wähler zieht ein zu frühes „Bis“ nicht nach: gespeichert würde ein Ende vor dem Anfang
                        .onChange(of: von) { _, v in if bis < v { bis = v } }
                    }
                    ueberschrift("Nachricht")
                    TextField("Wo soll ich unbedingt hin? Hast du Tipps?", text: $nachricht, axis: .vertical)
                        .lineLimit(3...6)
                        .padding(12)
                        .background(Farbe.feld, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .onChange(of: nachricht) { _, t in if t.count > 300 { nachricht = String(t.prefix(300)) } }
                    ueberschrift("Wer sieht es")
                    werKnoepfe
                    if wer == "sel" {
                        Button { auswahlOffen = true } label: {
                            HStack {
                                Text(anzahlAuswahl == 0 ? "Noch niemand gewählt" : "\(anzahlAuswahl) \(anzahlAuswahl == 1 ? "Freund" : "Freunde") gewählt")
                                    .foregroundStyle(Farbe.text)
                                if !auswahlText.isEmpty { Text("· " + auswahlText).foregroundStyle(Farbe.leise).lineLimit(1) }
                                Spacer()
                                Image(systemName: "chevron.right").foregroundStyle(Farbe.leise)
                            }
                            .padding(12)
                            .background(Farbe.feld, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                    VStack(spacing: 0) {
                        Toggle(isOn: $mitteilung) {
                            Label { VStack(alignment: .leading) { Text("Mitteilung senden"); Text("Bei ihnen unter Mitteilungen").font(.caption).foregroundStyle(Farbe.leise) } }
                                icon: { Image(systemName: "bell") }
                        }
                        .padding(12)
                        Divider().padding(.leading, 48)
                        Toggle(isOn: $story) {
                            Label { VStack(alignment: .leading) { Text("Als Story teilen"); Text("\(stunden) Std. in ihrer Story-Leiste").font(.caption).foregroundStyle(Farbe.leise) } }
                                icon: { Image(systemName: "camera") }
                        }
                        .padding(12)
                        Divider().padding(.leading, 48)
                        // Ferdinand 16.12.2026: Freunde dürfen weiterleiten / in ihrer Story teilen (Standard an)
                        Toggle(isOn: $teilen) {
                            Label { VStack(alignment: .leading) { Text("Freunde dürfen teilen"); Text("Weiterleiten oder in ihrer Story").font(.caption).foregroundStyle(Farbe.leise) } }
                                icon: { Image(systemName: "square.and.arrow.up") }
                        }
                        .padding(12)
                    }
                    .background(Farbe.feld, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    if freunde.isEmpty && !m.creator {
                        Text("Du hast noch keine Freunde, die es sehen könnten.").font(.footnote).foregroundStyle(Farbe.leise)
                    }
                    if let fehler { Text(fehler).font(.footnote).foregroundStyle(Farbe.loeschen) }
                }
                .padding(16)
            }
            .scrollGrundAus()
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 0) {
                BereichKopf(titel: bearbeiten == nil ? "Reise ankündigen" : "Ankündigung ändern")
            }
            .hauptAktionUnten {   // weicher Grund: Text liegt nie auf Text
                VStack(spacing: 0) {
                    HauptAktion(titel: arbeitet ? "Sendet …" : (bearbeiten == nil ? "Ankündigen" : "Speichern"), symbol: "paperplane") {
                        Task { await speichern() }
                    }
                    .disabled(!kannSenden || arbeitet)
                    // Web .an-foot: unter der Hauptaktion
                    Text(endeText + " · Tipps siehst nur du").font(.footnote).foregroundStyle(Farbe.leise)
                        .multilineTextAlignment(.center).padding(.horizontal, 16).padding(.bottom, 6)
                }
            }
            .navigationDestination(isPresented: $auswahlOffen) {
                AnkuendigenAuswahl(auswahl: $auswahl, gruppen: $gruppen, nurGruppen: waehlen == "grp")
            }
        }
        .bereich(nurHoch: true)
        .task { await laden() }
    }

    // MARK: Teile

    private var karte: some View {
        HStack(spacing: 12) {
            Group {
                if let titel {
                    Image(uiImage: titel).resizable().scaledToFill()
                } else {
                    LinearGradient(colors: [Farbe.tag(4), Farbe.tag(2)], startPoint: .topLeading, endPoint: .bottomTrailing)
                        .overlay { Text(anfang).font(.system(size: 22, weight: .semibold)).foregroundStyle(.white.opacity(0.9)) }
                }
            }
            .frame(width: 64, height: 64)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(gebiete.name).font(.headline).foregroundStyle(Farbe.text).lineLimit(2)
                Text(wannText).font(.subheadline).foregroundStyle(Farbe.leise)
                if kannDatum { Text(istZiel ? "Datum mitschicken" : "Zeitraum mitschicken").font(.caption).foregroundStyle(Farbe.leise) }
            }
            Spacer(minLength: 0)
            if kannDatum {
                Toggle(istZiel ? "Datum mitschicken" : "Zeitraum mitschicken", isOn: $mitDatum).labelsHidden()
            }
        }
        .padding(12)
        .background(Farbe.feld, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var werKnoepfe: some View {
        HStack(alignment: .top, spacing: 14) {
            rund("Alle Freunde", "person.2", wer == "fr") { wer = "fr" }
            if !m.gruppen.isEmpty {
                rund("Gruppen", "square.grid.2x2", wer == "sel" && waehlen == "grp") { wer = "sel"; waehlen = "grp"; auswahlOffen = true }
            }
            rund("Auswahl", "person.badge.plus", wer == "sel" && waehlen == "sel") { wer = "sel"; waehlen = "sel"; auswahlOffen = true }
            if m.creator {
                rund("Abonnenten", "bell", abonnenten) { abonnenten.toggle() }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func rund(_ titel: String, _ symbol: String, _ an: Bool, _ tun: @escaping () -> Void) -> some View {
        Button(action: tun) {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 19, weight: .regular))
                    .frame(width: 56, height: 56)
                    .foregroundStyle(an ? Farbe.aufAkzent : Farbe.text)
                    .background(Circle().fill(an ? AnyShapeStyle(Farbe.akzent) : AnyShapeStyle(Farbe.feld)))
                Text(titel).font(.caption).foregroundStyle(Farbe.text).lineLimit(1).fixedSize()
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(an ? .isSelected : [])
    }

    private func ueberschrift(_ t: String) -> some View {
        Text(t).font(.subheadline.weight(.semibold)).foregroundStyle(Farbe.leise).padding(.top, 4)
    }

    private var auswahlText: String {
        let g = m.gruppen.filter { gruppen.contains($0.id) }.map(\.name)
        return (g + (auswahl.isEmpty ? [] : ["\(auswahl.count) einzeln"])).joined(separator: " · ")
    }

    private var anfang: String {
        let w = reise.name.split(whereSeparator: { $0 == " " || $0 == "-" || $0 == "–" }).prefix(2).compactMap(\.first)
        return w.isEmpty ? "?" : String(w).uppercased()
    }

    private var stunden: Int { UserDefaults.standard.integer(forKey: "rp-stdur-\(m.ich)") == 24 ? 24 : 48 }

    private var wannText: String {
        if istZiel {
            guard mitDatum else { return "ohne Datum" }
            return vonText == bisText ? Ankuendigen.kurz(vonText) : Ankuendigen.wann(vonText, bisText)
        }
        if reise.start.isEmpty { return "noch ohne Termin" }
        let t = Ankuendigen.wann(reise.start, reise.ende)
        let n = Ankuendigen.tage(reise.start, reise.ende)
        return mitDatum && n > 1 ? "\(t) · \(n) Tage" : t
    }

    private var endeText: String {
        let bis = istZiel ? (mitDatum ? bisText : "") : reise.ende
        return bis.isEmpty ? "Bleibt, bis du sie beendest" : "Endet automatisch am \(Ankuendigen.kurz(bis))"
    }

    static func schluessel(_ d: Date) -> String { heuteSchluessel(d) }
    static func datum(_ s: String) -> Date? {
        // für den DatePicker denselben Kalendertag in Ortszeit nehmen
        guard let t = Ankuendigen.teile(s) else { return nil }
        return Calendar.current.date(from: t)
    }

    // MARK: Laden, Speichern (`anEdit`/`anSave`)

    private func laden() async {
        if let w = await HighlightErstellen.reiseLesen(reise.id) {
            let r = Reise(id: reise.id, roh: w)
            roh = r
            let fotoId = r.titelbildAnzeige
            titelFoto = fotoId
            if let f = fotoId { titel = await FotoLader.shared.bild(reise: reise.id, foto: f, kante: 400) }
        }
        if let id = bearbeiten, let x = m.ankuendigung(id) {
            nachricht = x.nachricht
            wer = x.wer
            auswahl = Set(x.auswahl); gruppen = Set(x.gruppen)
            waehlen = x.gruppen.isEmpty || !x.auswahl.isEmpty ? "sel" : "grp"
            abonnenten = x.abonnenten
            mitteilung = x.mitteilung
            teilen = x.teilen
            story = m.storyLaeuft(x)
            mitDatum = !x.von.isEmpty
            if let d = Self.datum(x.von) { von = d }
            if let d = Self.datum(x.bis) { bis = d }
        } else {
            mitDatum = istZiel ? false : !reise.start.isEmpty
            if istZiel { von = Date(); bis = Date() }
        }
    }

    private func speichern() async {
        let msg = nachricht.trimmingCharacters(in: .whitespacesAndNewlines)
        if Wortfilter.anstoessig(msg) { fehler = Wortfilter.hinweis; return }
        arbeitet = true
        defer { arbeitet = false }
        var x = bearbeiten.flatMap { m.ankuendigung($0) } ?? Ankuendigung(id: FotoEinordnen.kennung("an"), jetzt: Date().timeIntervalSince1970 * 1000)
        let g = gebiete
        x.quelle = reise.id
        x.art = istZiel ? "z" : "t"
        x.ziel = g.name
        x.orte = g.orte
        x.nachricht = String(msg.prefix(300))
        if istZiel {
            x.von = mitDatum ? vonText : ""
            x.bis = mitDatum ? bisText : ""
            x.endetAm = x.bis
        } else {
            x.von = mitDatum ? reise.start : ""
            x.bis = mitDatum ? reise.ende : ""
            x.endetAm = reise.ende
        }
        x.wer = wer
        x.auswahl = wer == "sel" ? Array(auswahl).sorted() : []
        x.gruppen = wer == "sel" ? Array(gruppen).sorted() : []
        x.abonnenten = m.creator && abonnenten
        x.beendet = false
        x.mitteilung = mitteilung
        x.teilen = teilen
        x.roh["upd"] = .zahl((Date().timeIntervalSince1970 * 1000).rounded(.down))
        var abos: [String] = []
        if x.abonnenten { abos = await m.abonnentenLaden() }
        let rcp = m.empfaenger(x, abonnenten: abos)
        let hatteStory = m.storyLaeuft(x)
        if !story && hatteStory { await m.storyLoeschen(x) }
        guard let r = await m.schreiben(x, empfaenger: rcp) else {
            fehler = "Ankündigung konnte nicht gespeichert werden."
            return
        }
        if r.n > 0 && r.ok < r.n {
            fehler = r.ok > 0 ? "Ankündigung erreicht \(r.ok) von \(r.n) Personen." : "Ankündigung konnte nicht verschickt werden."
        }
        if story && !hatteStory && !rcp.isEmpty && r.ok > 0 {
            var vorschau = ""
            if let titel, let j = StoryErstellen.jpeg(titel, kante: 480, guete: 0.72, hoechstens: nil) {
                vorschau = "data:image/jpeg;base64," + j.base64EncodedString()
            }
            await m.storyAnlegen(x, empfaenger: rcp, vorschau: vorschau)
        }
        if r.ok == 0 && r.n > 0 { return }
        schliessen()
        fertig?(x.id)
    }
}

/// „Wer sieht es“ › Auswahl (`anSelHTML`): Gruppen als Chips, Freunde mit Suche; Gruppen bleiben privat
struct AnkuendigenAuswahl: View {
    @Binding var auswahl: Set<String>
    @Binding var gruppen: Set<String>
    var nurGruppen = false
    @State private var suche = ""
    private var m: AnkuendigenModell { .shared }

    private var ausGruppen: Set<String> {
        Set(m.gruppen.filter { gruppen.contains($0.id) }.flatMap(\.mitglieder))
    }
    private var freunde: [String] {
        let q = suche.trimmingCharacters(in: .whitespaces).lowercased()
        return FreundeModell.shared.kreis.freunde
            .filter { !Sicherheit.shared.istBlockiert($0) }
            .filter { q.isEmpty || ProfilLader.shared.name($0).lowercased().contains(q) }
            .sorted { ProfilLader.shared.name($0).localizedCaseInsensitiveCompare(ProfilLader.shared.name($1)) == .orderedAscending }
    }

    @Environment(\.dismiss) private var zurueck

    private var anzahl: Int { auswahl.union(ausGruppen).count }

    var body: some View {
        List {
            if !m.gruppen.isEmpty {
                // Web: Gruppen als Kapseln (gewählt = Akzent mit Haken)
                Section("Gruppen") {
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(m.gruppen) { g in
                                let an = gruppen.contains(g.id)
                                Button {
                                    if an { gruppen.remove(g.id) } else { gruppen.insert(g.id) }
                                } label: {
                                    HStack(spacing: 5) {
                                        if an { Image(systemName: "checkmark").font(.caption.weight(.semibold)) }
                                        Text(g.name)
                                    }
                                    .padding(.horizontal, 14).frame(height: 34)
                                    .foregroundStyle(an ? Farbe.aufAkzent : Farbe.text)
                                    .background(Capsule().fill(an ? AnyShapeStyle(Farbe.akzent) : AnyShapeStyle(Farbe.feld)))
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(an ? .isSelected : [])
                            }
                        }
                    }
                    .scrollGrundAus()
                    .scrollIndicators(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                }
            }
            if !nurGruppen || m.gruppen.isEmpty {
                Section("Freunde") {
                    if freunde.isEmpty {
                        Text(FreundeModell.shared.kreis.freunde.isEmpty ? "Noch keine Freunde." : "Niemand gefunden.").foregroundStyle(Farbe.leise)
                    }
                    ForEach(freunde, id: \.self) { u in
                        let ueberGruppe = ausGruppen.contains(u)
                        let an = auswahl.contains(u) || ueberGruppe
                        Button {
                            guard !ueberGruppe else { return }
                            if auswahl.contains(u) { auswahl.remove(u) } else { auswahl.insert(u) }
                        } label: {
                            HStack(spacing: 12) {
                                ProfilBild(uid: u, groesse: 34)
                                VStack(alignment: .leading, spacing: 1) {
                                    ProfilName(uid: u).foregroundStyle(Farbe.text)
                                    if ueberGruppe { Text("über Gruppe").font(.caption).foregroundStyle(Farbe.leise) }
                                }
                                Spacer()
                                Image(systemName: an ? "checkmark.circle.fill" : "circle").foregroundStyle(an ? Farbe.akzent : Farbe.leise)
                            }
                        }
                        .accessibilityAddTraits(an ? .isSelected : [])
                    }
                }
            }
            Section {
            } footer: {
                Text("Gruppen bleiben privat. Niemand sieht, wer die Ankündigung sonst bekommt.")
            }
        }
        .searchable(text: $suche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Freunde suchen")
        .navigationTitle("Wer sieht es")
        .navigationSubtitle(anzahl == 1 ? "1 Freund" : "\(anzahl) Freunde")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) { HauptAktion(titel: "Fertig") { zurueck() } }
    }
}
