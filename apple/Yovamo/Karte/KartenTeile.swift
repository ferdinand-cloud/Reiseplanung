import SwiftUI
import MapKit
import YovamoKern

// Teile der Kartenseite, Aufbau wie die Web-App (24-karte-v1.js, Bilder Projektdateien iphone-karte/web/).
// Optik und Gesten wie Apple (Ferdinand 13.12.2026 18:49/18:51).

// MARK: Kopf (01-karte)

/// Oben: Kapsel „Reise ⌄“, Kapsel „Tag ⌄“, rechts Umschalter Planen/Unterwegs (Web: kvTop)
struct KartenKopf: View {
    let reise: ReiseKopf?
    let tagNummer: Int?
    let tagText: String
    let welt: Bool
    @Binding var unterwegs: Bool
    let reiseTippen: () -> Void
    let tagTippen: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Button(action: reiseTippen) {
                HStack(spacing: 8) {
                    if welt {
                        Image(systemName: "globe.europe.africa").fein(17)
                    } else {
                        ReiseKuerzel(name: reise?.name ?? "", groesse: 26)
                    }
                    Text(welt ? "Welt" : (reise?.name ?? "Reise"))
                        .font(.system(size: 15.5, weight: .semibold))
                        .lineLimit(1)
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(Farbe.leise)
                }
                .foregroundStyle(Farbe.text)
                .glasKapsel(hoehe: 40)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Reise: \(reise?.name ?? "keine")")

            if !welt, reise != nil {
                Button(action: tagTippen) {
                    HStack(spacing: 8) {
                        if let n = tagNummer { TagKreis(nummer: n, groesse: 24) }
                        Text(tagText).font(.system(size: 15.5, weight: .semibold)).lineLimit(1)
                        Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(Farbe.leise)
                    }
                    .foregroundStyle(Farbe.text)
                    .glasKapsel(hoehe: 40)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Tag wählen")
            }
            Spacer(minLength: 4)
            if !welt, reise != nil {
                ModusUmschalter(unterwegs: $unterwegs)
            }
        }
    }
}

/// Planen (Stift) / Unterwegs (Fußgänger) als zwei runde Felder in einer Glaskapsel (Web: kv-mode)
struct ModusUmschalter: View {
    @Binding var unterwegs: Bool
    var body: some View {
        HStack(spacing: 2) {
            feld("pencil", "Planen", an: !unterwegs) { unterwegs = false }
            feld("figure.walk", "Unterwegs", an: unterwegs) { unterwegs = true }
        }
        .padding(3)
        .glassEffect(.regular.interactive(), in: Capsule())
        .animation(Bewegung.bereich, value: unterwegs)
    }

    private func feld(_ s: String, _ t: String, an: Bool, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Image(systemName: s)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(an ? Color.white : Farbe.text)
                .frame(width: 34, height: 34)
                .background(an ? Farbe.text : Color.clear, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(t)
        .accessibilityAddTraits(an ? .isSelected : [])
    }
}

/// Kürzel der Reise im Kreis (Web: „NY“)
struct ReiseKuerzel: View {
    let name: String
    var groesse: CGFloat = 26
    var body: some View {
        Text(Self.kuerzel(name))
            .font(.system(size: groesse * 0.4, weight: .semibold))
            .foregroundStyle(Farbe.leise)
            .frame(width: groesse, height: groesse)
            .background(Farbe.feld, in: Circle())
    }
    static func kuerzel(_ n: String) -> String {
        let w = n.split(separator: " ").filter { !$0.isEmpty }
        if w.count >= 2 { return String(w[0].prefix(1) + w[1].prefix(1)).uppercased() }
        return String(n.prefix(2)).uppercased()
    }
}

// MARK: Links: Tageslinie (01-karte, 04-kompakter-plan)

/// Senkrechte Linie mit den Stopps des Tages; Tipp öffnet den kompakten Plan, „+“ fügt hinzu (nur Planen)
struct TagesLinie: View {
    let reise: Reise
    let tag: Tag
    let unterwegs: Bool
    @Binding var planOffen: Bool
    let hinzufuegen: () -> Void
    let ortTippen: (Ort) -> Void
    /// Ein Kartenpunkt wird auf die Linie gezogen: hier geht eine Lücke auf (Web kvDropHint)
    var einfuegeStelle: Int? = nil
    /// Blättern bei mehr als `sichtbar` Stopps (Web kvOff): erster gezeigter Stopp
    var versatz: Binding<Int> = .constant(0)

    /// höchstens so viele Kreise, Rest als „+n“
    static let sichtbar = 8
    /// Raster der Kreise (Höhe 30 + Abstand 10) und Rand oben, für die Einfügestelle aus der Fingerhöhe
    static let raster: CGFloat = 40
    static let randOben: CGFloat = 8

    var body: some View {
        let stopps = reise.stopps(tag.schluessel)
        let ab = Self.erster(versatz.wrappedValue, anzahl: stopps.count)
        let zeigen = Array(stopps.dropFirst(ab).prefix(Self.sichtbar))
        VStack(spacing: 10) {
            if ab > 0 { blaettern("+\(ab)", hoch: true) }
            if einfuegeStelle == 0 { luecke }
            ForEach(Array(zeigen.enumerated()), id: \.element.id) { i, o in
                Button { planOffen = true } label: {
                    TagKreis(nummer: tag.nummer, groesse: 30, erledigt: reise.erledigt(o.id), zahl: ab + i + 1)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    Button("Auf der Karte zeigen", systemImage: "map") { ortTippen(o) }
                }
                .accessibilityLabel("\(ab + i + 1). \(o.name)")
                if einfuegeStelle == i + 1 { luecke }
            }
            if stopps.count > ab + zeigen.count { blaettern("+\(stopps.count - ab - zeigen.count)", hoch: false) }
            if !unterwegs {
                Button(action: hinzufuegen) {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Farbe.leise)
                        .frame(width: 30, height: 30)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Ort hinzufügen")
            }
        }
        .padding(.vertical, Self.randOben)
        .padding(.horizontal, 5)
        .glassEffect(.regular, in: Capsule())
        .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { g in
            let n = stopps.count
            guard n > Self.sichtbar, abs(g.translation.height) > abs(g.translation.width) else { return }
            let neu = Self.erster(ab + (g.translation.height < 0 ? Self.sichtbar : -Self.sichtbar), anzahl: n)
            guard neu != ab else { return }
            withAnimation(Bewegung.bereich) { versatz.wrappedValue = neu }
            UISelectionFeedbackGenerator().selectionChanged()
        })
        .animation(Bewegung.bereich, value: einfuegeStelle)
    }

    /// Erster gezeigter Stopp: in Schritten von `sichtbar`, nie über das Ende hinaus
    static func erster(_ v: Int, anzahl: Int) -> Int {
        guard anzahl > sichtbar else { return 0 }
        return max(0, min(v, anzahl - sichtbar))
    }

    /// „+n“ oben/unten blättert die Kette (Web kvshift); Wischen hoch/runter auf der Linie tut dasselbe
    private func blaettern(_ text: String, hoch: Bool) -> some View {
        Button {
            let n = reise.stopps(tag.schluessel).count
            withAnimation(Bewegung.bereich) {
                versatz.wrappedValue = Self.erster(Self.erster(versatz.wrappedValue, anzahl: n) + (hoch ? -Self.sichtbar : Self.sichtbar), anzahl: n)
            }
            UISelectionFeedbackGenerator().selectionChanged()
        } label: {
            Text(text)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Farbe.text)
                .frame(width: 30, height: 30)
                .background(Farbe.feld, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(hoch ? "Frühere Stopps zeigen" : "Weitere Stopps zeigen")
    }

    /// Lücke an der Einfügestelle: gestrichelter Kreis in Tagesfarbe
    private var luecke: some View {
        Circle()
            .strokeBorder(Farbe.tag(tag.nummer), style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
            .frame(width: 30, height: 30)
            .transition(.scale.combined(with: .opacity))
    }
}

/// Kompakter Plan an der Linie: Tag-Kapsel „Ganzer Plan ›“, Stopps mit Etappen, Verkehrsmittel wählbar (Web: kvPlan)
struct KompakterPlan: View {
    let reise: Reise
    let tag: Tag
    let beobachter: Bool
    let unterwegs: Bool
    let ganzerPlan: () -> Void
    let ortTippen: (Ort) -> Void
    let verbindungen: (Ort, Ort) -> Void
    /// Meldung unten auf der Karte (mit Rückgängig)
    var melden: (UntenMeldung) -> Void = { _ in }
    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @Environment(\.dismiss) private var schliessen
    @State private var offen: String?
    @State private var loeschen: Ort?
    @State private var ablage: String?
    /// Tage, deren Route auf der Karte ausgeblendet ist (Web rtoggle/legHid), Komma-Liste
    @AppStorage("karte.routeAus") private var routeAus = ""
    /// Wege zwischen den Orten im Plan ausgeblendet (Web legsList, rp-legs)
    @AppStorage("karte.wegeAus") private var wegeAus = false

    /// Umsortieren und Entfernen nur beim Planen der eigenen Reise (Web kvBase + kvCanPlan)
    private var kannAendern: Bool { !unterwegs && !beobachter && modell?.darfSchreiben == true }

    var body: some View {
        let stopps = reise.stopps(tag.schluessel)
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Button(action: ganzerPlan) {
                    HStack(spacing: 6) {
                        TagKreis(nummer: tag.nummer, groesse: 20)
                        Text(kurzDatum).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Farbe.text).fixedSize()
                        Text("· Ganzer Plan").font(.system(size: 13.5)).foregroundStyle(Farbe.leise).fixedSize()
                        Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(Farbe.leise)
                    }
                    .padding(.horizontal, 8)
                    .frame(height: 28)
                    .background(Farbe.feld, in: Capsule())
                }
                .buttonStyle(.plain)
                Spacer()
                if !beobachter && stopps.count > 1 { tagMenue }
                Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.buttonStyle(.glass).buttonBorderShape(.circle).controlSize(.small)
            }
            ForEach(Array(stopps.enumerated()), id: \.element.id) { i, o in
                if i > 0 && !wegeAus { etappe(von: stopps[i - 1], nach: o) }
                Button { ortTippen(o) } label: {
                    HStack(spacing: 10) {
                        TagKreis(nummer: tag.nummer, groesse: 26, erledigt: reise.erledigt(o.id), zahl: i + 1)
                        Text(o.name).font(.system(size: 15.5, weight: .semibold)).foregroundStyle(Farbe.text).lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .background(ablage == o.id ? Farbe.akzent.opacity(0.12) : .clear, in: RoundedRectangle(cornerRadius: 8))
                // iOS: Halten hebt die Zeile an (Ziehen = umsortieren), ohne Ziehen erscheint das Menü (Web: Halten + Ziehen, Menü an der Zeile)
                .modifier(KompaktZiehen(id: o.id, an: kannAendern, ziel: $ablage) { q in verschieben(q, an: o.id) })
                .contextMenu { if kannAendern { zeilenMenue(o, stopps: stopps) } }
            }
            if !unterwegs && !beobachter {
                Button(action: ganzerPlan) {
                    Label("Ort hinzufügen", systemImage: "plus").font(.system(size: 14.5)).foregroundStyle(Farbe.leise)
                }
                .buttonStyle(.plain)
                .padding(.top, 2)
            }
        }
        .padding(14)
        .frame(width: 300, alignment: .leading)
        .confirmationDialog(loeschen.map { "„\($0.name)“ löschen?" } ?? "", isPresented: Binding(get: { loeschen != nil }, set: { if !$0 { loeschen = nil } }),
                            titleVisibility: .visible, presenting: loeschen) { o in
            Button("Löschen", role: .destructive) { aendern(.gemerkt(.loeschen(ort: o.id)), meldung: "„\(o.name)“ gelöscht") }
        } message: { _ in
            Text("Der Ort wird aus der Reise entfernt.")
        }
    }

    /// Menü des Tages (Web dayMoreItems): Route auf der Karte, Wege zwischen den Orten
    private var tagMenue: some View {
        let aus = KartenFilter.menge(routeAus).contains(tag.schluessel)
        return Menu {
            Button {
                var m = KartenFilter.menge(routeAus)
                if aus { m.remove(tag.schluessel) } else { m.insert(tag.schluessel) }
                routeAus = KartenFilter.text(m)
            } label: { Label(aus ? "Route auf der Karte zeigen" : "Route auf der Karte ausblenden", systemImage: aus ? "eye" : "eye.slash") }
            Button { wegeAus.toggle() } label: {
                Label(wegeAus ? "Wege zwischen den Orten zeigen" : "Wege ausblenden", systemImage: "figure.walk")
            }
        } label: { Image(systemName: "ellipsis") }
        .buttonStyle(.glass).buttonBorderShape(.circle).controlSize(.small)
        .accessibilityLabel("Menü des Tages")
    }

    /// Menü an der Zeile (Web „Aus Tag n entfernen“): Nach Gemerkt · Löschen, dazu Nach oben/unten
    @ViewBuilder private func zeilenMenue(_ o: Ort, stopps: [Ort]) -> some View {
        let ids = stopps.map(\.id)
        if let i = ids.firstIndex(of: o.id) {
            Section {
                Button { tauschen(ids, i, i - 1) } label: { Label("Nach oben", systemImage: "arrow.up") }.disabled(i == 0)
                Button { tauschen(ids, i, i + 1) } label: { Label("Nach unten", systemImage: "arrow.down") }.disabled(i == ids.count - 1)
            }
        }
        Section("Aus Tag \(tag.nummer) entfernen") {
            Button {
                aendern(.stoppEntfernen(ort: o.id), meldung: "„\(o.name)“ zurück in Gemerkt") { m in
                    if let f = await m.aendern(.einplanen(ort: o.id, tag: tag.schluessel)) { return f }
                    return await m.aendern(.reihenfolge(tag: tag.schluessel, ids: ids))
                }
            } label: { Label("Nach Gemerkt", systemImage: "bookmark") }
            Button(role: .destructive) { loeschen = o } label: { Label("Löschen", systemImage: "trash") }
        }
    }

    private func tauschen(_ ids: [String], _ i: Int, _ j: Int) {
        guard ids.indices.contains(j) else { return }
        var n = ids
        n.swapAt(i, j)
        neueFolge(n, alt: ids)
    }

    /// Gezogenen Stopp an die Stelle des Ziels setzen (wie Listen in iOS)
    private func verschieben(_ q: String, an z: String) {
        let alt = reise.roh["order"]?[tag.schluessel]?.textListe ?? []
        guard let i = alt.firstIndex(of: q), let j = alt.firstIndex(of: z), i != j else { return }
        var n = alt
        n.remove(at: i)
        n.insert(q, at: j)
        neueFolge(n, alt: alt)
    }

    private func neueFolge(_ n: [String], alt: [String]) {
        let t = tag.schluessel
        aendern(.reihenfolge(tag: t, ids: n), meldung: "Reihenfolge geändert") { m in await m.aendern(.reihenfolge(tag: t, ids: alt)) }
    }

    /// Speichern, danach Meldung unten auf der Karte; `zurueck` macht es rückgängig (liefert Fehlertext oder nil)
    private func aendern(_ a: ReiseAenderung, meldung text: String, zurueck: (@MainActor (ReiseModell) async -> String?)? = nil) {
        guard let m = modell else { return }
        UISelectionFeedbackGenerator().selectionChanged()
        Task {
            if let f = await m.aendern(a) { melden(UntenMeldung(f, fehler: true)); return }
            var rueck: (@MainActor () -> Void)?
            if let z = zurueck {
                rueck = { _ = Task { if let f = await z(m) { melden(UntenMeldung(f, fehler: true)) } } }
            }
            melden(UntenMeldung(text, rueckgaengig: rueck))
        }
    }

    private var kurzDatum: String {
        guard let d = tag.datum else { return "Tag \(tag.nummer)" }
        let stil = Date.FormatStyle(date: .omitted, time: .omitted, locale: Locale(identifier: "de_DE"),
                                    timeZone: TimeZone(identifier: "UTC")!).weekday(.abbreviated).day().month(.abbreviated)
        return d.formatted(stil)
    }

    @ViewBuilder private func etappe(von a: Ort, nach b: Ort) -> some View {
        if !beobachter, a.hatLage, b.hatLage {
            let w = reise.kartenWege(tag: tag.schluessel, beobachter: false).first { $0.nach.id == b.id }
            let art = w?.art ?? .fuss
            let m = Self.abstand(a, b)
            let key = "\(a.id)>\(b.id)"
            VStack(alignment: .leading, spacing: 6) {
                Button { withAnimation(Bewegung.bereich) { offen = offen == key ? nil : key } } label: {
                    HStack(spacing: 4) {
                        Image(systemName: Self.symbol(art)).font(.system(size: 11))
                        Text("\(art.minuten(m)) min").font(.system(size: 13, weight: .medium))
                        Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
                    }
                    .foregroundStyle(Farbe.text)
                    .padding(.horizontal, 8)
                    .frame(height: 24)
                    .background(Farbe.feld, in: Capsule())
                }
                .buttonStyle(.plain)
                if offen == key {
                    HStack(spacing: 6) {
                        ForEach(Wegart.umschalter, id: \.self) { x in
                            Button {
                                if x == .oepnv { verbindungen(a, b) }
                                guard let modell else { return }
                                Task { await modell.aendern(.wegart(tag: tag.schluessel, nach: b.id, art: x)) }
                            } label: {
                                VStack(spacing: 2) {
                                    Image(systemName: Self.symbol(x)).font(.system(size: 13))
                                    Text(x.name).font(.system(size: 10.5))
                                }
                                .foregroundStyle(x == art ? Color.white : Farbe.leise)
                                .frame(width: 50, height: 40)
                                .background(x == art ? Farbe.akzent : Farbe.feld, in: RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(.leading, 34)
        }
    }

    static func abstand(_ a: Ort, _ b: Ort) -> Double {
        guard let la = a.breite, let lo = a.laenge, let lb = b.breite, let lob = b.laenge else { return 0 }
        return EntdeckenListe.abstand((la, lo), (lb, lob))
    }

    static func symbol(_ a: Wegart) -> String {
        switch a {
        case .fuss: "figure.walk"
        case .oepnv: "tram"
        case .rad: "bicycle"
        case .auto: "car"
        case .faehre: "ferry"
        }
    }
}

/// Zeile im kompakten Plan ziehbar und Ablageziel (wie im Tagesplan des Planers)
private struct KompaktZiehen: ViewModifier {
    let id: String
    let an: Bool
    @Binding var ziel: String?
    let fallen: (String) -> Void

    func body(content: Content) -> some View {
        if an {
            content
                .draggable(id)
                .dropDestination(for: String.self) { ids, _ in
                    guard let q = ids.first, q != id else { return false }
                    fallen(q)
                    return true
                } isTargeted: { drin in
                    if drin { ziel = id } else if ziel == id { ziel = nil }
                }
                .sensoryFeedback(.impact(weight: .light), trigger: ziel == id) { _, neu in neu }
        } else {
            content
        }
    }
}

// MARK: Unten (01-karte, 11-plus)

/// Untere Leiste: Tavi · Kapsel [Suchen | Gemerkt | Tagebuch] · Plus (Web: k2dock)
struct KartenUnten: View {
    let gemerktZahl: Int
    let suchen: () -> Void
    let gemerkt: () -> Void
    let tagebuch: () -> Void
    @Binding var plusOffen: Bool
    var plusAktion: (PlusAktion) -> Void = { _ in }
    var tavi: () -> Void = {}

    var body: some View {
        HStack(spacing: 10) {
            Group {
            Button(action: tavi) {
                Image("tavi")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 28, height: 28)
                    .frame(width: 48, height: 48)
                    .glassEffect(.regular.interactive(), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Tavi, KI-Assistent")
            HStack(spacing: 0) {
                Button(action: suchen) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").font(.system(size: 15, weight: .medium))
                        Text("Suchen").font(.system(size: 16))
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(Farbe.leise)
                    .padding(.leading, 16)
                    .frame(maxHeight: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Button(action: gemerkt) {
                    Image(systemName: "bookmark")
                        .fein(18)
                        .foregroundStyle(Farbe.text)
                        .frame(width: 40, height: 48)
                        .overlay(alignment: .topTrailing) {
                            if gemerktZahl > 0 {
                                Text("\(gemerktZahl)")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(minWidth: 16, minHeight: 16)
                                    .background(Farbe.akzent, in: Circle())
                                    .offset(x: -2, y: 6)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Gemerkt")
                Button(action: tagebuch) {
                    Image(systemName: "book")
                        .fein(18)
                        .foregroundStyle(Farbe.text)
                        .frame(width: 44, height: 48)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Tagebuch öffnen")
            }
            .frame(height: 48)
            .glassEffect(.regular.interactive(), in: Capsule())
            }
            // Fächer offen: Rest der Leiste tritt zurück (Web: unscharf hinter dem Schleier)
            .opacity(plusOffen ? 0.35 : 1)
            .blur(radius: plusOffen ? 3 : 0)
            .allowsHitTesting(!plusOffen)
            Button { withAnimation(Bewegung.ploppen) { plusOffen.toggle() } } label: {
                Image(systemName: "plus")
                    .font(.system(size: 19, weight: .regular))
                    .rotationEffect(.degrees(plusOffen ? 45 : 0))
                    .foregroundStyle(plusOffen ? Color.white : Farbe.text)
                    .frame(width: 48, height: 48)
                    .background(plusOffen ? Farbe.text : Color.clear, in: Circle())
                    .glassEffect(plusOffen ? .identity : .regular.interactive(), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(plusOffen ? "Schließen" : "Hinzufügen: Foto, Mediathek oder Standort")
            .overlay { PlusFaecher(offen: plusOffen) { a in withAnimation(Bewegung.ploppen) { plusOffen = false }; plusAktion(a) } }
        }
    }
}

nonisolated enum PlusAktion: Equatable, Sendable { case foto, mediathek, standort }

/// Plus-Fächer (Web: #addMenu.kvfan, 24-karte-v1.js kvFan): drei runde Knöpfe gleichmäßig auf dem Viertelkreis um das Plus,
/// Foto oben, Mediathek schräg, Standort links; Beschriftung oben links neben dem Knopf (kvFanLbl). Erscheint mit Apple-Feder aus dem Plus.
struct PlusFaecher: View {
    let offen: Bool
    let aktion: (PlusAktion) -> Void
    private static let radius: CGFloat = 140
    private static let punkte: [(PlusAktion, String, String, Double)] = [
        (.foto, "camera", "Foto", 90), (.mediathek, "photo", "Mediathek", 135), (.standort, "mappin.and.ellipse", "Standort", 180)
    ]

    /// Rechter Rand / Mitte der Beschriftung ab Knopfmitte (Web: kvFanLbl)
    private static func beschriftung(_ grad: Double) -> CGSize {
        let t = (180 - grad) / 90
        return CGSize(width: -36 - 10 * sin(2 * (grad - 90) * .pi / 180), height: -(2 + 38 * t))
    }

    var body: some View {
        ZStack {
            ForEach(Array(Self.punkte.enumerated()), id: \.offset) { i, p in
                let w = p.3 * .pi / 180
                let l = Self.beschriftung(p.3)
                Button { aktion(p.0) } label: {
                    Image(systemName: p.1).fein(22).foregroundStyle(Farbe.text)
                        .frame(width: 56, height: 56)
                        .glassEffect(.regular.interactive(), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(p.2)
                .overlay {
                    // Breite 0, rechtsbündig: der Text endet an der Knopfmitte und wird dann verschoben
                    Text(p.2).font(.system(size: 16)).foregroundStyle(Farbe.text)
                        .fixedSize()
                        .frame(width: 0, height: 0, alignment: .trailing)
                        .offset(x: l.width, y: l.height)
                        .allowsHitTesting(false)
                }
                .offset(x: offen ? Self.radius * cos(w) : 0, y: offen ? -Self.radius * sin(w) : 0)
                .scaleEffect(offen ? 1 : 0.3)
                .opacity(offen ? 1 : 0)
                .animation(Bewegung.ploppen.delay(offen ? Double(i) * 0.035 : 0), value: offen)
                .allowsHitTesting(offen)
            }
        }
    }
}

// MARK: Suche · Gemerkt · Plan (07–10)

/// Bereich von unten mit Auswahl-Kapsel oben (Web: kvSel); Umschalten wechselt nur den Inhalt, Höhe bleibt
struct KartenBereich: View {
    let seite: KarteSeite
    @State var art: KartenBereichArt

    var body: some View {
        VStack(spacing: 0) {
            auswahl
                .padding(.top, 14)
                .padding(.bottom, 4)
            Group {
                switch art {
                case .suche:
                    KartenSuche(seite: seite)
                case .gemerkt:
                    if let r = seite.reiseModell.reise {
                        GemerktListe(reise: r, tag: seite.aktuellerTag, gewaehlt: { o in seite.zeigen(o) }, tagOeffnen: { k in seite.tagZeigen(k) })
                            .environment(seite.reiseModell)
                    }
                case .plan:
                    if let r = seite.reiseModell.reise {
                        NavigationStack {
                            TagesplanSeite(reise: r, start: seite.aktuellerTag ?? r.tage.first?.schluessel ?? heuteSchluessel(), beobachter: seite.istBeobachter,
                                           imKartenBereich: { seite.bereichBindung.wrappedValue = nil })
                        }
                        .environment(seite.reiseModell)
                    }
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .bereich(karteFrei: true)
    }

    private var auswahl: some View {
        HStack(spacing: 2) {
            ForEach(KartenBereichArt.allCases) { a in
                Button { art = a } label: {
                    HStack(spacing: 6) {
                        Image(systemName: symbol(a)).font(.system(size: 15, weight: .medium))
                        if art == a { Text(titel(a)).font(.system(size: 15.5, weight: .semibold)) }
                    }
                    .foregroundStyle(art == a ? Color.white : Farbe.text)
                    .padding(.horizontal, art == a ? 14 : 10)
                    .frame(height: 36)
                    .background(art == a ? Farbe.akzent : Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(titel(a))
            }
        }
        .padding(3)
        .glassEffect(.regular, in: Capsule())
        .animation(Bewegung.bereich, value: art)
    }

    private func symbol(_ a: KartenBereichArt) -> String {
        switch a { case .suche: "magnifyingglass"; case .gemerkt: "bookmark"; case .plan: "book" }
    }
    private func titel(_ a: KartenBereichArt) -> String {
        switch a { case .suche: "Suche"; case .gemerkt: "Gemerkt"; case .plan: "Plan" }
    }
}

// MARK: Reise-Menü (03)

/// Reise-Menü (Web: Tipp auf die Reise-Kapsel): Kopf mit Kürzel/Name/Zeitraum, runde Knöpfe Planer · Einstellungen ·
/// Reisechat · Ankündigen, Suche, „Wechseln“ mit Welt und den Reisen, Hauptaktion „Neue Reise“
struct ReiseMenueBlatt: View {
    let uid: String
    let reisen: [ReiseKopf]
    let aktuell: ReiseKopf?
    let beobachter: Bool
    let vorschau: Bool
    let wechseln: (String) -> Void
    let welt: () -> Void
    let oeffnen: (ReiseWeg) -> Void
    let neueReise: () -> Void
    @State private var suche = ""
    @Environment(\.dismiss) private var schliessen

    var body: some View {
        VStack(spacing: 0) {
            kopf
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let a = aktuell { knoepfe(a) }
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(Farbe.leise)
                        TextField("Reisen, Ziele, Freunde", text: $suche)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .background(Farbe.feld, in: Capsule())
                    Text("Wechseln").font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Farbe.leise).padding(.top, 4)
                    VStack(spacing: 0) {
                        if suche.isEmpty {
                            zeile(symbol: "globe", titel: "Welt", unter: "Freunde auf der Karte, Reisen anderer") { welt(); schliessen() }
                        }
                        ForEach(reisen.filter { $0.id != aktuell?.id && (suche.isEmpty || $0.name.localizedCaseInsensitiveContains(suche)) }) { r in
                            Divider().padding(.leading, 56)
                            zeile(kuerzel: r.name, titel: r.name, unter: Zeitraum.text(start: r.start, ende: r.ende) ?? "") { wechseln(r.id); schliessen() }
                        }
                    }
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }
            HauptAktion(titel: "Neue Reise", symbol: "plus") { schliessen(); neueReise() }
        }
        .background(Color(.systemGroupedBackground))
        .bereich()
    }

    private var kopf: some View {
        HStack(spacing: 12) {
            ReiseKuerzel(name: aktuell?.name ?? "", groesse: 46)
            VStack(alignment: .leading, spacing: 2) {
                Text(aktuell?.name ?? "Reise").font(.system(size: 20, weight: .semibold)).foregroundStyle(Farbe.text)
                if let a = aktuell {
                    HStack(spacing: 4) {
                        if a.status(heute: heuteSchluessel()) == .jetzt { Text("Aktuell").foregroundStyle(Farbe.akzent).fontWeight(.semibold); Text("·") }
                        Text(Zeitraum.text(start: a.start, ende: a.ende) ?? "")
                    }
                    .font(.system(size: 13.5))
                    .foregroundStyle(Farbe.leise)
                }
            }
            Spacer()
            Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.buttonStyle(.glass).buttonBorderShape(.circle)
        }
        .padding(.horizontal, 16)
        .padding(.top, 20)
        .padding(.bottom, 10)
    }

    private func knoepfe(_ a: ReiseKopf) -> some View {
        HStack(alignment: .top) {
            rund("calendar", "Planer") { schliessen(); oeffnen(.planer) }
            Spacer()
            rund("gearshape", "Einstellungen") { schliessen(); oeffnen(.einstellungen) }
            if !beobachter && !vorschau {
                Spacer()
                ReisechatKnopf(reise: a, uid: uid).labelStyle(RundBeschriftet())
                Spacer()
                AnkuendigenKnopf(reise: a).labelStyle(RundBeschriftet())
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
    }

    private func rund(_ s: String, _ t: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { Label(t, systemImage: s) }.labelStyle(RundBeschriftet()).buttonStyle(.plain)
    }

    private func zeile(symbol: String? = nil, kuerzel: String? = nil, titel: String, unter: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            HStack(spacing: 12) {
                if let symbol {
                    Image(systemName: symbol).fein(18).foregroundStyle(Farbe.akzent).frame(width: 32, height: 32).background(Farbe.feld, in: Circle())
                } else if let kuerzel { ReiseKuerzel(name: kuerzel, groesse: 32) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(titel).font(.system(size: 16, weight: .semibold)).foregroundStyle(Farbe.text)
                    if !unter.isEmpty { Text(unter).font(.system(size: 13)).foregroundStyle(Farbe.leise) }
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Farbe.leise)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Runder Knopf mit Beschriftung darunter (Web: rsp-b), für Labels
struct RundBeschriftet: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 6) {
            configuration.icon
                .font(.system(size: 19, weight: .light))
                .foregroundStyle(Farbe.text)
                .frame(width: 52, height: 52)
                .glassEffect(.regular.interactive(), in: Circle())
            configuration.title
                .font(.system(size: 13))
                .foregroundStyle(Farbe.text)
                .lineLimit(1)
        }
        .frame(minWidth: 70)
    }
}

// MARK: Tag wählen (02)

/// „Tag wählen“: runde Knöpfe Alle Tage · Rückblick · Teilen, darunter die Tage (Web: catPop .dp-isl)
struct KartenTagWahl: View {
    let reise: Reise
    @Binding var gewaehlt: String?
    let beobachter: Bool
    @Environment(\.dismiss) private var schliessen
    @State private var rueckblick = false

    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: "Tag wählen")
            HStack(alignment: .top, spacing: 30) {
                Button { gewaehlt = nil; schliessen() } label: { Label("Alle Tage", systemImage: "circle.grid.cross") }
                    .labelStyle(RundBeschriftet()).buttonStyle(.plain)
                Button { rueckblick = true } label: { Label("Rückblick", systemImage: "play") }
                    .labelStyle(RundBeschriftet()).buttonStyle(.plain)
                ShareLink(item: reise.name.isEmpty ? "Reise" : reise.name) { Label("Teilen", systemImage: "paperplane") }
                    .labelStyle(RundBeschriftet()).buttonStyle(.plain)
            }
            .padding(.vertical, 10)
            List {
                ForEach(reise.tage) { t in
                    let n = reise.echteStopps(t.schluessel).count
                    let fertig = reise.echteStopps(t.schluessel).filter { reise.erledigt($0.id) }.count
                    Button { gewaehlt = t.schluessel; schliessen() } label: {
                        HStack(spacing: 12) {
                            TagKreis(nummer: t.nummer, groesse: 32)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(TagesplanSeite.langesDatum(t)).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                                Text(n == 0 ? "noch leer" : (n == 1 ? "1 Stopp" : "\(n) Stopps") + (fertig > 0 ? " · \(fertig) erledigt" : ""))
                                    .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                            }
                            Spacer()
                            if t.schluessel == heuteSchluessel() {
                                Text("Heute").font(.system(size: 12, weight: .semibold)).foregroundStyle(Farbe.akzent)
                                    .padding(.horizontal, 8).frame(height: 22).background(Farbe.akzent.opacity(0.12), in: Capsule())
                            }
                        }
                    }
                    .listRowBackground(t.schluessel == gewaehlt ? Farbe.feld : Color.clear)
                }
            }
            .listStyle(.plain)
        }
        .bereich()
        .sheet(isPresented: $rueckblick) {
            NavigationStack { ReiseRueckblickSeite(reise: reise, beobachter: beobachter) }
        }
    }
}

// MARK: Karten-Menü (12)

/// „Karte“: oben 3D-Ansicht · Tagesroute · Privatsphäre · Freunde, darunter „Auf der Karte“ (Web: #layers)
/// Die Schalter ohne Gegenstück in der iPhone-App stehen da (Aufbau wie Web) und sagen „noch nicht verfügbar“.
struct KartenEbenenBlatt: View {
    let reise: Reise?
    let tag: String?
    /// Freunde-Werkzeug (Standort/), nur mit Firebase
    var freunde = true
    let zeigen: (Ort) -> Void
    /// Kamera der Karte (3D-Ansicht wie Web k23d)
    var steuerung: KartenSteuerung?
    /// Tagesroute ins Bild (Web k2fit, nur mit gewähltem Tag)
    var tagesroute: (() -> Void)?
    /// Bezirke des Ziels holen (Web destNeed("nb") beim Öffnen des Menüs)
    var bezirkeLaden: () -> Void = {}
    @State private var dreiD = false
    @AppStorage("karte.bezirkHervor") private var bezirkHervor = ""
    private var bezirkeModell: BezirkeModell { .shared }
    @Environment(\.dismiss) private var schliessen
    @AppStorage("karte.oepnv") private var oepnv = true
    @AppStorage("karte.gemerkt") private var gemerkt = true
    @AppStorage("karte.besucht") private var besucht = true
    @AppStorage("karte.alleOrte") private var alleOrte = false
    @AppStorage("karte.orte") private var orte = false
    @AppStorage("karte.bezirke") private var bezirke = false
    /// Leihrad-Stationen (Web „Bike Share“ in der ÖPNV-Gruppe, standardmäßig aus)
    @AppStorage("karte.leihrad") private var leihrad = false
    /// 3D gesperrt: Kippen mit zwei Fingern aus (Web k23dlock)
    @AppStorage("karte.kippenAus") private var kippenAus = false
    @AppStorage("karte.oepnvAus") private var oepnvAus = ""
    @AppStorage("karte.gemerktAus") private var gemerktAus = ""
    @AppStorage("karte.orteAus") private var orteAus = ""
    @State private var besuchtListe = false

    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: "Karte")
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top) {
                        // Privatsphäre-Modus (Web ghostBtn/k2ghost): nur angemeldet; an = Standort mit niemandem teilen
                        if freunde {
                            schalter("eye.slash", "Privatsphäre", Binding(get: { MitreisendeStandort.shared.geist },
                                                                         set: { MitreisendeStandort.shared.geistSetzen($0) }), grund: Farbe.feld)
                                .frame(maxWidth: .infinity)
                        }
                        schalter("view.3d", "3D-Ansicht", Binding(get: { dreiD }, set: { an in dreiD = an; steuerung?.dreiD(an) }), grund: Farbe.feld)
                            .overlay(alignment: .top) { schloss }
                        if tag != nil, let tagesroute {
                            werkzeug("scope", "Tagesroute") { schliessen(); tagesroute() }
                        }
                        if freunde { FreundeWerkzeug().frame(maxWidth: .infinity) } else { oben("person.2", "Freunde") }
                    }
                    .padding(12)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
                    Text("Auf der Karte").font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Farbe.leise)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .top), count: 3), spacing: 16) {
                        mitAuswahl(schalter("tram", "ÖPNV", $oepnv), titel: "Verkehrsmittel", liste: $oepnvAus,
                                   eintraege: LinienkarteEbene.arten.map { ($0.1.joined(separator: "+"), $0.0, "tram") },
                                   weitere: oepnvLinien, zusatz: ("Leihrad", "bicycle", $leihrad))
                        mitAuswahl(schalter("bookmark", "Gemerkt", $gemerkt), titel: "Kategorien", liste: $gemerktAus,
                                   eintraege: Kategorie.alle.map { ($0.0, $0.1, Kategorie.symbol($0.0)) })
                        schalter("checkmark", "Besucht & Fotospots", $besucht)
                        schalter("mappin", "Alle Orte der Reise", $alleOrte)
                        mitAuswahl(schalter("fork.knife", "Cafés, Lokale & Sehenswertes", $orte), titel: "Kategorien", liste: $orteAus,
                                   eintraege: OrteEbene.gruppen.map { ($0.0, OrteEbene.namen[$0.0] ?? $0.0, OrteEbene.symbol($0.0)) })
                        schalter("map", "Bezirke", $bezirke)
                    }
                    if reise != nil { bezirkHervorheben }
                    if reise != nil {
                        Button { besuchtListe = true } label: {
                            Label("Liste „Besucht“", systemImage: "list.bullet").font(.system(size: 15.5))
                        }
                        .padding(.top, 4)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
        }
        .background(Color(.systemGroupedBackground))
        .bereich()
        .onAppear { dreiD = steuerung?.istDreiD ?? false; bezirkeLaden() }
        .sheet(isPresented: $besuchtListe) {
            if let r = reise { BesuchtListe(reise: r) { o, _ in zeigen(o) } }
        }
    }

    /// „Bezirk hervorheben“ (Web nbAdd/nbList): Auswahl als Menü, gewählte als Kapseln mit ×, „Alle aufheben“ ab zwei
    private var bezirkHervorheben: some View {
        let gewaehlt = BezirkeModell.menge(bezirkHervor)
        let namen = bezirkeModell.stand?.bezirke.map(\.name) ?? []
        return VStack(alignment: .leading, spacing: 10) {
            Text("Bezirk hervorheben").font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Farbe.leise)
            Menu {
                ForEach(namen, id: \.self) { n in
                    Button(n) { bezirkHervor = BezirkeModell.text(gewaehlt.union([n])) }
                        .disabled(gewaehlt.contains(n))
                }
            } label: {
                HStack {
                    Text(bezirkeModell.hinweis).foregroundStyle(namen.isEmpty ? Farbe.leise : Farbe.text)
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down").fein(13).foregroundStyle(Farbe.leise)
                }
                .font(.system(size: 15.5))
                .padding(.horizontal, 14).frame(height: 44)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12))
            }
            .disabled(namen.isEmpty)
            if !gewaehlt.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(gewaehlt.sorted(), id: \.self) { n in
                            Button { bezirkHervor = BezirkeModell.text(gewaehlt.subtracting([n])) } label: {
                                HStack(spacing: 5) {
                                    Text(n).lineLimit(1)
                                    Image(systemName: "xmark").font(.system(size: 10, weight: .semibold))
                                }
                                .font(.system(size: 14))
                                .foregroundStyle(Color(red: 109 / 255, green: 40 / 255, blue: 217 / 255))
                                .padding(.horizontal, 12).frame(height: 32)
                                .background(Color(red: 109 / 255, green: 40 / 255, blue: 217 / 255).opacity(0.12), in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(n) nicht mehr hervorheben")
                        }
                        if gewaehlt.count > 1 {
                            Button("Alle aufheben") { bezirkHervor = "" }.font(.system(size: 14))
                        }
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: bezirkHervor)
    }

    /// Kleines Schloss am 3D-Knopf (Web: gesperrt = blass, Schloss blau)
    private var schloss: some View {
        Button { kippenAus.toggle() } label: {
            Image(systemName: kippenAus ? "lock.fill" : "lock.open")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(kippenAus ? Color.white : Farbe.leise)
                .frame(width: 22, height: 22)
                .background(kippenAus ? Farbe.akzent : Color(.systemBackground), in: Circle())
                .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: kippenAus)
        .accessibilityLabel(kippenAus ? "Kippen erlauben" : "Kippen sperren")
        .offset(x: 24, y: 34)
    }

    private func oben(_ s: String, _ t: String) -> some View {
        Menu {
            Text("Noch nicht verfügbar")
        } label: {
            VStack(spacing: 6) {
                Image(systemName: s).fein(19).foregroundStyle(Farbe.text).frame(width: 44, height: 44).background(Farbe.feld, in: Circle())
                Text(t).font(.system(size: 12.5)).foregroundStyle(Farbe.text).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// Schalter mit ⌄ am Knopf (Web k2lsub): Auswahl der Arten/Kategorien als Apple-Menü mit Häkchen, bleibt beim Antippen offen.
    /// `liste` hält die AUSGESCHALTETEN Schlüssel (Komma-Liste), ein Eintrag kann mehrere Schlüssel bündeln („reg+train+long“).
    /// Linien einzeln (Web Linien-Liste im ÖPNV-Menü): gerade im Bild gezeichnete und ausgeschaltete
    private var oepnvLinien: (String, [(String, String, String)])? {
        guard oepnv else { return nil }
        var l = (steuerung?.linienImBild ?? []).map { ($0.schluessel, $0.name, "circle.fill") }
        for k in KartenFilter.menge(oepnvAus) where k.contains(":") && !l.contains(where: { $0.0 == k }) {
            l.append((k, String(k.split(separator: ":", maxSplits: 1).last ?? ""), "circle.fill"))
        }
        return l.isEmpty ? nil : ("Linien im Bild", l.sorted { $0.1.localizedStandardCompare($1.1) == .orderedAscending })
    }

    private func mitAuswahl(_ knopf: some View, titel: String, liste: Binding<String>, eintraege: [(String, String, String)],
                            weitere: (String, [(String, String, String)])? = nil,
                            zusatz: (String, String, Binding<Bool>)? = nil) -> some View {
        let aus = KartenFilter.menge(liste.wrappedValue)
        return knopf.overlay(alignment: .top) {
            Menu {
                Section(titel) {
                    Button("Alle zeigen") { liste.wrappedValue = "" }
                    Button("Keine zeigen") { liste.wrappedValue = KartenFilter.text(Set(eintraege.flatMap { $0.0.split(separator: "+").map(String.init) })) }
                }
                Section {
                    ForEach(eintraege, id: \.0) { e in
                        let teile = Set(e.0.split(separator: "+").map(String.init))
                        Toggle(isOn: Binding(get: { teile.isDisjoint(with: aus) }, set: { an in
                            liste.wrappedValue = KartenFilter.text(an ? aus.subtracting(teile) : aus.union(teile))
                        })) { Label(e.1, systemImage: e.2) }
                        .menuActionDismissBehavior(.disabled)
                    }
                    if let zusatz {
                        Toggle(isOn: zusatz.2) { Label(zusatz.0, systemImage: zusatz.1) }
                            .menuActionDismissBehavior(.disabled)
                    }
                }
                if let weitere {
                    Menu(weitere.0) {
                        ForEach(weitere.1, id: \.0) { e in
                            Toggle(isOn: Binding(get: { !aus.contains(e.0) }, set: { an in
                                liste.wrappedValue = KartenFilter.text(an ? aus.subtracting([e.0]) : aus.union([e.0]))
                            })) { Text(e.1) }
                            .menuActionDismissBehavior(.disabled)
                        }
                    }
                }
            } label: {
                Image(systemName: aus.isEmpty ? "chevron.down" : "line.3.horizontal.decrease")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(aus.isEmpty ? Farbe.text : Color.white)
                    .frame(width: 22, height: 22)
                    .background(aus.isEmpty ? Color(.systemBackground) : Farbe.akzent, in: Circle())
                    .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
            }
            .accessibilityLabel("\(titel) auswählen")
            .offset(x: 24, y: 34)   // unten rechts am runden Knopf (52 pt)
        }
    }

    /// Werkzeug ohne Schalter (Tagesroute): runder Knopf, Text darunter
    private func werkzeug(_ s: String, _ t: String, _ aktion: @escaping () -> Void) -> some View {
        Button(action: aktion) {
            VStack(spacing: 6) {
                Image(systemName: s).fein(19).foregroundStyle(Farbe.text).frame(width: 52, height: 52).background(Farbe.feld, in: Circle())
                Text(t).font(.system(size: 12.5)).foregroundStyle(Farbe.text).lineLimit(1).minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }

    private func schalter(_ s: String, _ t: String, _ an: Binding<Bool>, grund: Color = Color(.secondarySystemGroupedBackground)) -> some View {
        Button { an.wrappedValue.toggle() } label: {
            VStack(spacing: 6) {
                Image(systemName: s).fein(19)
                    .foregroundStyle(an.wrappedValue ? Color.white : Farbe.text)
                    .frame(width: 52, height: 52)
                    .background(an.wrappedValue ? Farbe.akzent : grund, in: Circle())
                Text(t).font(.system(size: 12.5)).foregroundStyle(Farbe.text).multilineTextAlignment(.center).lineLimit(2)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(an.wrappedValue ? .isSelected : [])
    }
}

/// Filter des Kartenmenüs als Komma-Liste in AppStorage
nonisolated enum KartenFilter {
    static func menge(_ s: String) -> Set<String> { Set(s.split(separator: ",").map(String.init)) }
    static func text(_ m: Set<String>) -> String { m.sorted().joined(separator: ",") }
}
