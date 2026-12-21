import SwiftUI
import MapKit
import UniformTypeIdentifiers
import YovamoKern

/// Reiseseite einer eigenen nachgetragenen Reise (Web `rnpHTML`, Entwurf A „Checkliste“, Ferdinand 10.12.2026):
/// Insel „Ergänzen · x von n vollständig“ mit einer Zeile je Lücke, Erledigtes als ruhige Haken-Zeile,
/// „Freiwillig“ (Orte bewerten), darunter die Orte je Stadt mit Bewertung rechts und „Ort nachtragen“.
/// Zuständig: Thread „Wunschliste und Rückblick in der iPhone-App bauen“ (Planer hängt sie auf der Reiseseite ein).
struct NachgetragenInsel: View {
    let reise: Reise
    /// Fotos je Stadt zuordnen (Sheet der Reiseseite, Fotos/Profil-Thread)
    let zuordnen: () -> Void
    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @State private var bewerten: BewertenFolge?
    @State private var nachtragen = false
    @State private var staedteHinweis = false
    @State private var zeitHinweis = false
    @State private var meldung: String?
    @State private var taviHinweis = false
    /// „Wer war dabei?“ (Web rspgo seti → invpOpen mit Titel „Wer war dabei?“, 20.12.2026)
    @State private var werDabei = false

    nonisolated struct BewertenFolge: Identifiable { let ids: [String]; var id: String { ids.joined(separator: ",") } }

    private var ich: String { eigeneUid() }
    private var besitzer: String { modell?.personen.besitzer ?? ich }
    private var aktuell: Reise { modell?.reise ?? reise }
    private var zeitText: String {
        let t = Nachtragen.Zeit(aktuell.roh["pz"])?.text ?? ""
        return t.isEmpty ? "Monat oder Zeitraum" : "Bisher: ca. " + t
    }
    /// „Du, Anna +2“ bzw. Einladung „Warst du dabei?“ (`rnpHTML` B7)
    private var mitreisendeText: String {
        let m = (modell?.personen.mitglieder ?? []).filter { $0 != ich }
        guard !m.isEmpty else { return "Wer war dabei? Sie bekommen die Frage „Warst du dabei?“" }
        let n = m.prefix(2).map { ProfilLader.shared.name($0) }.filter { !$0.isEmpty }
        return (["Du"] + n).joined(separator: ", ") + (m.count > 2 ? " +\(m.count - 2)" : "")
    }

    var body: some View {
        let alle = NachgetragenSeite.alle(aktuell, ich: ich, besitzer: besitzer)
        let stand = NachgetragenSeite.kern.compactMap { alle[$0] }
        let offen = stand.filter { !$0.ok }, fertig = stand.filter(\.ok)
        VStack(spacing: 14) {
            VStack(spacing: 6) {
                HStack {
                    InselTitel(text: offen.isEmpty ? "Vollständig" : "Ergänzen")
                    Spacer()
                    Text("\(fertig.count) von \(stand.count) vollständig")
                        .font(.system(size: 13)).foregroundStyle(Farbe.leise).padding(.trailing, 18).padding(.top, 6)
                }
                Insel {
                    ForEach(Array(offen.enumerated()), id: \.element.id) { i, p in
                        if i > 0 { InselLinie() }
                        luecke(p)
                    }
                    if !fertig.isEmpty {
                        if !offen.isEmpty { InselLinie(einzug: 16) }
                        erledigt(fertig)
                    }
                }
            }
            // Freiwillig (zählt nicht zur Vollständigkeit): genaue Zeit, Orte bewerten, Mitreisende (`rnpHTML` fw)
            VStack(spacing: 6) {
                InselTitel(text: "Freiwillig")
                Insel {
                    if alle[.zeit]?.ok == false {
                        Button { zeitHinweis = true } label: {
                            InselZeile(titel: "Genaue Zeit", unter: zeitText) { SymbolKreis(symbol: "calendar") }
                        }
                        .buttonStyle(.plain)
                        InselLinie()
                    }
                    if let b = alle[.bewertungen], b.von > 0, !b.ok {
                        Button { bewertenStarten(nil) } label: {
                            InselZeile(titel: "Orte bewerten", unter: "\(b.anzahl) von \(b.von) bewertet") { SymbolKreis(symbol: "star") }
                        }
                        .buttonStyle(.plain)
                        InselLinie()
                    }
                    if modell?.darfVerwalten == true {
                        Button { werDabei = true } label: {
                            InselZeile(titel: "Mitreisende", unter: mitreisendeText) { SymbolKreis(symbol: "person.2") }
                        }
                        .buttonStyle(.plain)
                    } else {
                        NavigationLink(value: ReiseWeg.einstellungen) {
                            InselZeile(titel: "Mitreisende", unter: mitreisendeText) { SymbolKreis(symbol: "person.2") }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            // Tavi „Lücken füllen“ (Kommt bald)
            Button { taviHinweis = true } label: {
                HStack(spacing: 12) {
                    Image("tavi").resizable().scaledToFit().frame(width: 32, height: 32) // Web TAVI_IMG
                    Text("Lücken füllen mit Tavi").font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                    Spacer()
                    Text("Kommt bald").font(.caption).foregroundStyle(Farbe.leise)
                        .padding(.horizontal, 8).padding(.vertical, 3).background(Farbe.feld, in: Capsule())
                }
                .padding(.horizontal, 16).frame(minHeight: 56)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
            .buttonStyle(.plain)
            orteListe
        }
        .sheet(item: $bewerten) { f in
            OrteBewertenBlatt(reise: aktuell, folge: f.ids).environment(modell)
        }
        .sheet(isPresented: $nachtragen) {
            OrteNachtragenBlatt(reise: aktuell).environment(modell)
        }
        .sheet(isPresented: $werDabei) {
            if let m = modell { EinladenBlatt(modell: m, alsBeobachter: false) }
        }
        // Genaue Zeit ändern wie Web `rnpEdit(id, "zeit")` → `rnTimeOpen(-1)`, gespeichert wie `rnpEditSave`
        .sheet(isPresented: $zeitHinweis) {
            ZeitWahlBlatt(titel: "Ganze Reise", frage: "Wann war die Reise?", zeit: Nachtragen.Zeit(aktuell.roh["pz"]), reiseJahr: nil) { neu in
                let z = (neu?.gesetzt ?? false) ? neu : nil
                Task { meldung = await modell?.aendern(.nachtragZeit(z)) }
            }
        }
        .speicherMeldung($meldung)
        .alert("Kommt bald", isPresented: $taviHinweis) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Tavi schaut, was der Reise noch fehlt, und fragt nach – du bestätigst.")
        }
        // Städte ergänzen wie Web `rnpEdit(id, "staedte")`: Formular der Reise mit Name, Städten und Zeit
        .sheet(isPresented: $staedteHinweis) {
            NachtragenBlatt(uid: ich, bearbeiten: aktuell).environment(modell)
        }
    }

    // MARK: Ergänzen

    @ViewBuilder private func luecke(_ p: NachgetragenSeite.Punkt) -> some View {
        switch p.art {
        case .fotos:
            Button(action: zuordnen) {
                InselZeile(titel: "Fotos zuordnen", unter: "nach Aufnahmezeit") { SymbolKreis(symbol: "camera") }
            }.buttonStyle(.plain)
        case .orte:
            Button { nachtragen = true } label: {
                InselZeile(titel: "Orte nachtragen", unter: "Suchen, Links oder Namen") { SymbolKreis(symbol: "mappin") }
            }.buttonStyle(.plain)
        case .staedte:
            Button { staedteHinweis = true } label: {
                InselZeile(titel: "Städte ergänzen", unter: "Wo du warst – auch Regionen, Länder") { SymbolKreis(symbol: "building.2") }
            }.buttonStyle(.plain)
        case .bewertungen:
            Button { bewertenStarten(nil) } label: {
                InselZeile(titel: "Orte bewerten", unter: "\(p.anzahl) von \(p.von) bewertet") { SymbolKreis(symbol: "star") }
            }.buttonStyle(.plain)
        case .zeit:
            Button { zeitHinweis = true } label: {
                InselZeile(titel: "Genaue Zeit", unter: zeitText) { SymbolKreis(symbol: "calendar") }
            }.buttonStyle(.plain)
        }
    }

    /// Erledigtes als ruhige Haken-Zeile; jeder Haken führt trotzdem zum Ergänzen
    private func erledigt(_ l: [NachgetragenSeite.Punkt]) -> some View {
        HStack(spacing: 14) {
            ForEach(l) { p in
                Button {
                    switch p.art {
                    case .orte: nachtragen = true
                    case .fotos: zuordnen()
                    case .staedte: staedteHinweis = true
                    case .zeit: zeitHinweis = true
                    default: break
                    }
                } label: {
                    Label { Text(hakenText(p)) } icon: { Image(systemName: "checkmark") }
                        .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
    }

    private func hakenText(_ p: NachgetragenSeite.Punkt) -> String {
        switch p.art {
        case .staedte: return "\(p.anzahl) \(p.anzahl == 1 ? "Stadt" : "Städte")"
        case .orte: return "\(p.anzahl) \(p.anzahl == 1 ? "Ort" : "Orte")"
        case .fotos: return "\(p.anzahl) \(p.anzahl == 1 ? "Foto" : "Fotos")"
        case .bewertungen: return "bewertet"
        case .zeit: // Web rnLbl(t.pz)
            let t = Nachtragen.Zeit(aktuell.roh["pz"])?.text ?? ""
            return t.isEmpty ? "Zeit" : t
        }
    }

    // MARK: Orte je Stadt

    @ViewBuilder private var orteListe: some View {
        let gruppen = NachgetragenSeite.gruppen(aktuell)
        VStack(spacing: 6) {
            HStack {
                InselTitel(text: "Orte")
                Spacer()
                Button { nachtragen = true } label: {
                    Label("Ort nachtragen", systemImage: "plus").font(.system(size: 13.5, weight: .medium))
                }
                .padding(.trailing, 14).padding(.top, 6)
            }
            if gruppen.isEmpty {
                Text("Noch keine Orte. Trag ein, was du besucht hast – bewerten kannst du danach.")
                    .font(.system(size: 14)).foregroundStyle(Farbe.leise)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 18).padding(.vertical, 8)
            }
            ForEach(gruppen) { g in
                if !g.name.isEmpty {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(g.name).font(.system(size: 15, weight: .semibold)).foregroundStyle(Farbe.text)
                        if let z = g.zeit { Text(z).font(.system(size: 13)).foregroundStyle(Farbe.leise) }
                        Spacer()
                        if g.fotos > 0 { Text(g.fotos == 1 ? "1 Foto" : "\(g.fotos) Fotos").font(.system(size: 13)).foregroundStyle(Farbe.leise) }
                    }
                    .padding(.horizontal, 18).padding(.top, 8)
                }
                if !g.orte.isEmpty {
                    Insel {
                        ForEach(Array(g.orte.enumerated()), id: \.element.id) { i, o in
                            if i > 0 { InselLinie() }
                            ortZeile(o)
                        }
                    }
                }
            }
        }
    }

    private func ortZeile(_ o: Ort) -> some View {
        let stufe = aktuell.bewertung(o.id, von: ich, besitzer: besitzer)
        var teile: [String] = []
        if let k = KategorieName.text(o) { teile.append(k) }
        if let n = aktuell.notiz(o.id) {
            let erste: String = n.split(separator: "\n").first.map(String.init) ?? ""
            teile.append("„\(erste.prefix(40))“")
        }
        let unter = teile.joined(separator: " · ")
        return Button { bewertenStarten(o.id) } label: {
            HStack(spacing: 12) {
                if let f = aktuell.fotos(o.id).last {
                    FotoKachel(reise: aktuell.id, foto: f, kante: 40)
                } else {
                    SymbolKreis(symbol: Kategorie.symbol(o), groesse: 40)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(o.name.isEmpty ? "Ort" : o.name).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text).lineLimit(1)
                    if !unter.isEmpty { Text(unter).font(.system(size: 13)).foregroundStyle(Farbe.leise).lineLimit(1) }
                }
                Spacer(minLength: 6)
                if let n = Bewertung.name(stufe == 0 ? nil : stufe) {
                    Text(n).font(.system(size: 12.5, weight: .medium)).foregroundStyle(Farbe.text)
                        .padding(.horizontal, 10).padding(.vertical, 5).background(Farbe.feld, in: Capsule())
                } else {
                    Label("Bewerten", systemImage: "star").font(.system(size: 13, weight: .medium)).foregroundStyle(Farbe.akzent)
                        .padding(.horizontal, 10).padding(.vertical, 5).overlay(Capsule().stroke(Farbe.leise.opacity(0.3), lineWidth: 1))
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func bewertenStarten(_ ort: String?) {
        let f = NachgetragenSeite.bewertenFolge(aktuell, ich: ich, besitzer: besitzer, ort: ort)
        guard !f.isEmpty else { return }
        bewerten = BewertenFolge(ids: f)
    }
}

// MARK: - Orte schnell bewerten (B5)

/// Bereich von unten (`rnpRateHTML`): Skala als Kapseln, „Dein Tipp“, „Sichern und weiter“, „Überspringen“.
struct OrteBewertenBlatt: View {
    let reise: Reise
    let folge: [String]
    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @Environment(\.dismiss) private var schliessen
    @State private var index = 0
    @State private var stufe = 0
    @State private var tipp = ""
    @State private var laeuft = false
    @State private var meldung: String?

    private var ich: String { eigeneUid() }
    private var besitzer: String { modell?.personen.besitzer ?? ich }
    private var aktuell: Reise { modell?.reise ?? reise }
    private var ort: Ort? { folge.indices.contains(index) ? aktuell.orte[folge[index]] : nil }
    private var mehrere: Bool { folge.count > 1 }

    /// Aufbau wie `rnpRateHTML`: Titel = Ort mittig (darunter Kategorie · Stadt · Zeit), × rechts,
    /// „Wie war es?“ mit Kapseln, „Dein Tipp“, Punkte bei mehreren, unten „Sichern (und weiter)“ und „Überspringen“
    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: ort.map { $0.name.isEmpty ? "Ort" : $0.name } ?? "Bewerten", untertitel: untertitel)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    beschriftung("Wie war es?")
                    FlussLayout(abstand: 8) {
                        ForEach(Bewertung.stufen, id: \.code) { s in
                            Button { stufe = stufe == s.code ? 0 : s.code } label: {
                                Text(s.name).font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(stufe == s.code ? Farbe.aufAkzent : Farbe.text)
                                    .padding(.horizontal, 14).padding(.vertical, 9)
                                    .akzentWahl(stufe == s.code, sonst: Farbe.feld, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(stufe == s.code ? .isSelected : [])
                        }
                    }
                    beschriftung("Dein Tipp").padding(.top, 8)
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "pencil").fein(15).foregroundStyle(Farbe.leise).padding(.top, 2)
                        TextField("Was sollte man wissen?", text: $tipp, axis: .vertical)
                            .lineLimit(2...5)
                            .onChange(of: tipp) { _, n in if n.count > 400 { tipp = String(n.prefix(400)) } }
                    }
                    .padding(14)
                    .background(Farbe.feld, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    if mehrere {
                        HStack(spacing: 6) {
                            ForEach(folge.indices, id: \.self) { i in
                                Circle().fill(i == index ? Farbe.akzent : Farbe.leise.opacity(0.3)).frame(width: 6, height: 6)
                            }
                        }
                        .frame(maxWidth: .infinity).padding(.top, 6)
                    }
                }
                .padding(.horizontal, 20)
            }
            .weicheKante()
            HauptAktion(titel: mehrere && index < folge.count - 1 ? "Sichern und weiter" : "Sichern") { weiter(sichern: true) }
                .disabled(laeuft || ort == nil)
            if mehrere {
                Button("Überspringen") { weiter(sichern: false) }.font(.subheadline).foregroundStyle(Farbe.leise)
                    .disabled(laeuft).padding(.bottom, 8)
            }
        }
        .onAppear(perform: laden)
        .speicherMeldung($meldung)
        .bereich()
    }

    /// „Sehenswürdigkeit · Porto · Juli 2015“
    private var untertitel: String? {
        guard let o = ort else { return nil }
        let r = aktuell, sid = NachgetragenSeite.stadt(r, o)
        let st = (r.roh["orte"]?.liste ?? []).first { $0["id"]?.text == sid }
        var z = Nachtragen.Zeit(st?["pz"]) ?? Nachtragen.Zeit(r.roh["pz"])
        if z?.jahr == nil { z?.jahr = Nachtragen.Zeit(r.roh["pz"])?.jahr }
        let teile = [Kategorie.name(o.kategorie), st?["n"]?.text ?? "", z.map(\.text) ?? ""].filter { !$0.isEmpty }
        return teile.joined(separator: " · ")
    }

    private func beschriftung(_ t: String) -> some View {
        HStack {
            Text(t).font(.footnote.weight(.medium)).foregroundStyle(Farbe.leise)
            Spacer()
            Text("optional").font(.footnote).foregroundStyle(Farbe.leise)
        }
    }

    private func laden() {
        guard let o = ort else { return }
        stufe = aktuell.bewertung(o.id, von: ich, besitzer: besitzer)
        tipp = aktuell.notiz(o.id) ?? ""
    }

    private func weiter(sichern: Bool) {
        guard let o = ort else { return }
        Task {
            if sichern {
                laeuft = true
                defer { laeuft = false }
                if stufe != 0 && stufe != aktuell.bewertung(o.id, von: ich, besitzer: besitzer) {
                    if let f = await modell?.aendern(.bewertung(ort: o.id, uid: ich, stufe: stufe)) { meldung = f; return }
                }
                let t = tipp.trimmingCharacters(in: .whitespacesAndNewlines)
                if t != (aktuell.notiz(o.id) ?? "") {
                    if let f = await modell?.aendern(.notiz(ort: o.id, text: t.isEmpty ? nil : t)) { meldung = f; return }
                }
            }
            if index < folge.count - 1 { index += 1; laden() } else { schliessen() }
        }
    }
}

/// Einfacher Fließ-Umbruch für Kapseln
nonisolated struct FlussLayout: Layout {
    var abstand: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let b = proposal.width ?? 320
        var x: CGFloat = 0, y: CGFloat = 0, zeile: CGFloat = 0
        for s in subviews {
            let g = s.sizeThatFits(.unspecified)
            if x > 0 && x + g.width > b { x = 0; y += zeile + abstand; zeile = 0 }
            x += g.width + abstand; zeile = max(zeile, g.height)
        }
        return CGSize(width: b, height: y + zeile)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, zeile: CGFloat = 0
        for s in subviews {
            let g = s.sizeThatFits(.unspecified)
            if x > bounds.minX && x + g.width > bounds.maxX { x = bounds.minX; y += zeile + abstand; zeile = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(g))
            x += g.width + abstand; zeile = max(zeile, g.height)
        }
    }
}

// MARK: - Orte nachtragen (B4b)

/// Bereich von unten (`rnpPlHTML`): Apple-Suche, „Links oder Namen“ (eine Zeile je Ort) → Vorschau mit Haken.
/// „Liste aus einer Datei“: Google Takeout, KML, GPX, CSV (Kern `OrteDatei` wie `ziParse`).
struct OrteNachtragenBlatt: View {
    let reise: Reise
    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @Environment(\.dismiss) private var schliessen
    @State private var suche = false
    @State private var text = ""
    @State private var vorschau: [Kandidat] = []
    @State private var sucht = false
    @State private var laeuft = false
    @State private var meldung: String?
    @State private var datei = false
    /// Herkunft der Datei-Liste (`imp`, z. B. „KML · Porto Tipps“), nil bei Zeilen/Suche
    @State private var quelle: String?

    nonisolated struct Kandidat: Identifiable {
        let id = UUID()
        var name: String
        var adresse = ""
        var kategorie = "sight"
        var lage: Lage?
        /// Notiz aus der Datei (Web `r.note` → `notes`)
        var notiz = ""
        var an = true
        var doppelt = false
        var gefunden = true
    }

    private var aktuell: Reise { modell?.reise ?? reise }
    private var nahe: Lage? {
        (aktuell.roh["orte"]?.liste ?? []).lazy.compactMap { Lage.von($0) }.first
    }
    private var umgebung: MKCoordinateRegion? {
        nahe.map { MKCoordinateRegion(center: .init(latitude: $0.breite, longitude: $0.laenge), latitudinalMeters: 60_000, longitudinalMeters: 60_000) }
    }
    private var gewaehlt: [Kandidat] { vorschau.filter { $0.an && $0.gefunden && !$0.doppelt } }

    /// Aufbau wie `rnpPlHTML`: Titel mittig mit Reisename, × rechts; „Suchen“, „Links oder Namen“ mit „Erkennen“,
    /// darunter die erkannten Orte zum An- und Abwählen, Hauptaktion „n Orte nachtragen“
    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: "Orte nachtragen", untertitel: aktuell.name)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    beschriftung("Suchen", rechts: "Café, Museum, Strand …")
                    Button { suche = true } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "safari").fein(16)
                            Text("Ort suchen")
                            Spacer()
                        }
                        .foregroundStyle(Farbe.leise)
                        .padding(.horizontal, 16).frame(height: 46)
                        .background(Farbe.feld, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    beschriftung("Links oder Namen", rechts: "eine Zeile je Ort").padding(.top, 8)
                    TextField("Link aus Google Maps oder Apple Karten\noder einfach der Name", text: $text, axis: .vertical)
                        .lineLimit(3...8)
                        .padding(14)
                        .background(Farbe.feld, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    Button { erkennen() } label: {
                        Label("Erkennen", systemImage: "checkmark").font(.subheadline.weight(.medium))
                            .padding(.horizontal, 14).frame(height: 36)
                            .background(Farbe.feld, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Farbe.text)
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || sucht)
                    if vorschau.isEmpty {
                        beschriftung("Liste aus einer Datei", rechts: "").padding(.top, 8)
                        Button { datei = true } label: {
                            HStack(spacing: 12) {
                                SymbolKreis(symbol: "square.and.arrow.down")
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Datei wählen").foregroundStyle(Farbe.text)
                                    Text("Google Takeout (Listen, markierte Orte), KML, GPX, CSV")
                                        .font(.system(size: 13)).foregroundStyle(Farbe.leise)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").fein(13).foregroundStyle(Farbe.leise)
                            }
                            .padding(.horizontal, 14).padding(.vertical, 10)
                            .background(Farbe.feld.opacity(0.6), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(sucht)
                        Text("Apple Karten bietet keinen Export. Einzelne Orte: in Apple Karten „Teilen“ › „Kopieren“ und oben einfügen.")
                            .font(.footnote).foregroundStyle(Farbe.leise).padding(.top, 8)
                    } else {
                        beschriftung(sucht ? "Lage wird gesucht …" : vorschau.count == 1 ? "1 Ort erkannt" : "\(vorschau.count) Orte erkannt", rechts: quelle ?? "Antippen zum An- oder Abwählen")
                            .padding(.top, 8)
                        VStack(spacing: 0) {
                            ForEach($vorschau) { $k in
                                Button { if k.gefunden && !k.doppelt { k.an.toggle() } } label: {
                                    HStack(spacing: 12) {
                                        SymbolKreis(symbol: Kategorie.symbol(k.kategorie))
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(k.name).foregroundStyle(Farbe.text)
                                            Text(k.doppelt ? "schon in der Reise" : !k.gefunden ? "nicht gefunden" : k.adresse)
                                                .font(.system(size: 13)).foregroundStyle(Farbe.leise).lineLimit(1)
                                        }
                                        Spacer()
                                        Image(systemName: k.an && k.gefunden && !k.doppelt ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(k.an && k.gefunden && !k.doppelt ? Farbe.akzent : Farbe.leise.opacity(0.5))
                                    }
                                    .padding(.horizontal, 14).padding(.vertical, 10)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .disabled(!k.gefunden || k.doppelt)
                            }
                        }
                        .background(Farbe.feld.opacity(0.6), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            }
            .weicheKante()
            if !vorschau.isEmpty {
                let n = gewaehlt.count
                HauptAktion(titel: n == 1 ? "1 Ort nachtragen" : n > 0 ? "\(n) Orte nachtragen" : "Nichts ausgewählt") { sichern(gewaehlt) }
                    .disabled(n == 0 || laeuft || sucht)
            }
        }
        .sheet(isPresented: $suche) { Group {
            OrtSucheAnsicht(titel: "Ort nachtragen", umgebung: umgebung) { t in
                let k = Kandidat(name: t.name, adresse: t.adresse, kategorie: t.kategorie, lage: Lage(breite: t.breite, laenge: t.laenge))
                if NachgetragenSeite.doppelt(aktuell, name: k.name, lage: k.lage) { meldung = "„\(k.name)“ ist schon in der Reise." }
                else { sichern([k], schliessenDanach: false) }
            }
        }.blattGrund() }
        .fileImporter(isPresented: $datei, allowedContentTypes: Self.dateiArten) { r in
            if case .success(let url) = r { dateiLesen(url) }
        }
        .speicherMeldung($meldung)
        .bereich()
    }

    static let dateiArten: [UTType] = [.commaSeparatedText, .tabSeparatedText, .json, .xml, .plainText]
        + ["kml", "gpx", "geojson"].compactMap { UTType(filenameExtension: $0) }

    /// Datei lesen (`rnpFileIn` → `ziParse`) und wie „Erkennen“ in die Vorschau
    private func dateiLesen(_ url: URL) {
        let zugriff = url.startAccessingSecurityScopedResource()
        defer { if zugriff { url.stopAccessingSecurityScopedResource() } }
        guard let d = try? Data(contentsOf: url) else { meldung = "Die Datei ließ sich nicht öffnen."; return }
        let text = String(decoding: d, as: UTF8.self)
        switch OrteDatei.lesen(name: url.lastPathComponent, text: text) {
        case .fehler(let f): meldung = f
        case .orte(let q, let orte, _):
            quelle = q
            vorschau = orte.prefix(300).map { o in
                var k = Kandidat(name: o.name, adresse: o.adresse, kategorie: o.kategorie, lage: o.lage, notiz: o.notiz)
                k.gefunden = o.lage != nil
                return k
            }
            lageSuchen()
        }
    }

    private func beschriftung(_ t: String, rechts: String) -> some View {
        HStack {
            Text(t).font(.footnote.weight(.medium)).foregroundStyle(Farbe.leise)
            Spacer()
            Text(rechts).font(.footnote).foregroundStyle(Farbe.leise).lineLimit(1)
        }
    }

    /// Zeilen zerlegen, Orte ohne Lage über die Apple-Suche nahe der ersten Stadt finden (`rnpFind`)
    private func erkennen() {
        let zeilen = NachgetragenSeite.zeilen(text)
        guard !zeilen.isEmpty else { meldung = "Keine Orte erkannt."; return }
        quelle = nil
        vorschau = zeilen.map { z in
            var k = Kandidat(name: z.name, lage: z.lage)
            k.gefunden = z.lage != nil
            return k
        }
        lageSuchen()
    }

    /// Orte ohne Lage (oder ohne Adresse) nacheinander über die Apple-Suche finden (`rnpFind`)
    private func lageSuchen() {
        sucht = true
        Task {
            for i in vorschau.indices {
                if vorschau[i].lage == nil || vorschau[i].adresse.isEmpty {
                    if let t = await finden(vorschau[i].name, lage: vorschau[i].lage) {
                        if vorschau[i].lage == nil { vorschau[i].lage = Lage(breite: t.breite, laenge: t.laenge) }
                        if vorschau[i].name == "Ort" { vorschau[i].name = t.name }
                        vorschau[i].adresse = t.adresse
                        vorschau[i].kategorie = t.kategorie
                        vorschau[i].gefunden = true
                    } else if vorschau[i].lage == nil {
                        vorschau[i].an = false
                    }
                }
                vorschau[i].doppelt = NachgetragenSeite.doppelt(aktuell, name: vorschau[i].name, lage: vorschau[i].lage)
                if vorschau[i].doppelt { vorschau[i].an = false }
            }
            sucht = false
        }
    }

    private func finden(_ name: String, lage: Lage?) async -> OrtTreffer? {
        let a = MKLocalSearch.Request()
        a.naturalLanguageQuery = name
        a.resultTypes = [.pointOfInterest, .address]
        if let l = lage ?? nahe {
            a.region = MKCoordinateRegion(center: .init(latitude: l.breite, longitude: l.laenge),
                                          latitudinalMeters: lage == nil ? 60_000 : 500, longitudinalMeters: lage == nil ? 60_000 : 500)
        }
        guard let r = try? await MKLocalSearch(request: a).start(), let m = r.mapItems.first else { return nil }
        let t = OrtSucheModell.treffer(aus: m)
        // mit bekannter Lage nur übernehmen, was wirklich dort ist
        if let lage, lage.entfernung(Lage(breite: t.breite, laenge: t.laenge)) > 300 { return nil }
        return t
    }

    private func sichern(_ l: [Kandidat], schliessenDanach: Bool = true) {
        guard !l.isEmpty else { return }
        let neu = l.map { k in
            GemerktNeu(id: ReiseBearbeiten.neueId(), eintrag: NachgetragenSeite.eintrag(name: k.name, kategorie: k.kategorie, adresse: k.adresse, lage: k.lage,
                                                                                        quelle: schliessenDanach ? quelle : nil, notiz: k.notiz))
        }
        laeuft = true
        Task {
            defer { laeuft = false }
            if let f = await modell?.aendern(.gemerkt(.nachtragen(neu))) { meldung = f; return }
            if schliessenDanach { schliessen() }
        }
    }
}
