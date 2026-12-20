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
    /// Tage fürs Menü an der Kapsel (Ferdinand 14.12.2026, Vorschlag 1: Apple-Menü statt Bereich von unten)
    var plan: Reise?
    var gewaehlt: String?
    var tagWaehlen: (String?) -> Void = { _ in }
    var rueckblick: () -> Void = {}
    /// nur Vorschau (karte-tag): Menü gleich offen
    var tagStartOffen = false

    var body: some View {
        HStack(spacing: 8) {
            Button(action: reiseTippen) {
                HStack(spacing: 8) {
                    if welt {
                        Image(systemName: "globe.europe.africa").fein(17)
                    } else if let r = reise {
                        // Web k2th: Titelbild bzw. Buchstaben in der Reisefarbe auf Pastell
                        ReiseBildKreis(reise: r, groesse: 28, stil: .kapsel)
                    } else {
                        Image(systemName: "suitcase").fein(15).foregroundStyle(Farbe.leise)
                            .frame(width: 28, height: 28).background(Farbe.feld, in: Circle())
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
                Button { tagOffen = true } label: {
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
                .accessibilityValue(tagText)
                .popover(isPresented: $tagOffen, attachmentAnchor: .rect(.bounds), arrowEdge: .top) {
                    if let r = plan {
                        TagWahlMenue(reise: r, gewaehlt: gewaehlt,
                                     waehlen: { t in tagOffen = false; tagWaehlen(t) },
                                     rueckblick: { tagOffen = false; rueckblick() })
                            .presentationCompactAdaptation(.popover)
                    }
                }
            }
            Spacer(minLength: 4)
            if !welt, reise != nil {
                ModusUmschalter(unterwegs: $unterwegs)
            }
        }
        .task(id: tagStartOffen) {
            guard tagStartOffen else { return }
            try? await Task.sleep(for: .milliseconds(900))
            tagOffen = true
        }
    }

    @State private var tagOffen = false
}

/// „Tag wählen“ an der Tageskapsel (Web daypop/Zeitleiste C v780, Ferdinand 14.12.2026 Vorschlag 1 Bild v-tag; nach IMG_3468:
/// eigener Baustein statt Apple-Menü, kompakt einzeilig): Glas-Insel unter der Kapsel, oben Alle Tage · Rückblick · Teilen,
/// abgesetzt die Tage mit farbigem Tageskreis, kurzem Datum, Stopps/„Heute“ und Haken rechts; bei mehreren Zielen
/// Abschnitte „Ziel · n Tage“.
struct TagWahlMenue: View {
    let reise: Reise
    let gewaehlt: String?
    let waehlen: (String?) -> Void
    let rueckblick: () -> Void

    private struct Abschnitt: Identifiable { let id: Int; let titel: String?; let tage: [Tag] }

    /// Tage nach Ziel (von…bis), nur bei mehr als einem Ziel mit Überschrift
    private var abschnitte: [Abschnitt] {
        let ziele = reise.ziele.filter { !$0.von.isEmpty && !$0.bis.isEmpty }
        guard ziele.count > 1 else { return [Abschnitt(id: 0, titel: nil, tage: reise.tage)] }
        var r: [Abschnitt] = []
        var rest = reise.tage
        for (i, z) in ziele.enumerated() {
            let tage = rest.filter { $0.schluessel >= z.von && $0.schluessel <= z.bis }
            guard !tage.isEmpty else { continue }
            rest.removeAll { t in tage.contains { $0.schluessel == t.schluessel } }
            r.append(Abschnitt(id: i + 1, titel: "\(z.name) · \(tage.count == 1 ? "1 Tag" : "\(tage.count) Tage")", tage: tage))
        }
        if !rest.isEmpty { r.append(Abschnitt(id: 999, titel: r.isEmpty ? nil : "Weitere Tage", tage: rest)) }
        return r.sorted { ($0.tage.first?.nummer ?? 0) < ($1.tage.first?.nummer ?? 0) }
    }

    private var hoehe: CGFloat {
        let a = abschnitte
        return min(3 * 44 + 8 + CGFloat(reise.tage.count) * 52 + CGFloat(a.filter { $0.titel != nil }.count) * 30, 520)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                // vier Tageskreise als Linien-Symbol (Ferdinand 19.12.2026, Wahl B; Web IC.days)
                zeile(symbol: "circle.grid.2x2", "Alle Tage", haken: gewaehlt == nil) { waehlen(nil) }
                trenner
                zeile(symbol: "play", "Rückblick", haken: false, rueckblick)
                trenner
                ShareLink(item: reise.name.isEmpty ? "Reise" : reise.name) {
                    // Teilen-Symbol von Apple (Ferdinand 19.12.2026, IMG_3513), wie überall sonst beim Teilen
                    zeilenInhalt(symbol: "square.and.arrow.up", "Teilen", haken: false)
                }
                .buttonStyle(.plain)
                Rectangle().fill(Farbe.leise.opacity(0.12)).frame(height: 8)
                ForEach(abschnitte) { a in
                    if let t = a.titel {
                        Text(t).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Farbe.leise).lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 16).frame(height: 30)
                    }
                    ForEach(Array(a.tage.enumerated()), id: \.element.id) { i, t in
                        if i > 0 { Divider().padding(.leading, 50) }
                        Button { waehlen(t.schluessel) } label: { tagZeile(t) }.buttonStyle(.plain)
                    }
                }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: 248, height: hoehe)
    }

    private var trenner: some View { Divider().padding(.leading, 16) }

    private func zeile(symbol: String, _ text: String, haken: Bool, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { zeilenInhalt(symbol: symbol, text, haken: haken) }.buttonStyle(.plain)
    }

    private func zeilenInhalt(symbol: String, _ text: String, haken: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).fein(15).frame(width: 22)
            Text(text).font(.system(size: 16)).lineLimit(1)
            Spacer(minLength: 0)
            if haken { Image(systemName: "checkmark").font(.system(size: 14, weight: .semibold)).foregroundStyle(Farbe.akzent) }
        }
        .foregroundStyle(Farbe.text)
        .padding(.horizontal, 16)
        .frame(height: 44)
        .contentShape(Rectangle())
    }

    private func tagZeile(_ t: Tag) -> some View {
        let stopps = reise.echteStopps(t.schluessel)
        let fertig = stopps.filter { reise.erledigt($0.id) }.count
        var teile: [String] = []
        if t.schluessel == heuteSchluessel() { teile.append("Heute") }
        teile.append(stopps.isEmpty ? "noch leer" : (stopps.count == 1 ? "1 Stopp" : "\(stopps.count) Stopps"))
        if fertig > 0 { teile.append("\(fertig) erledigt") }
        return HStack(spacing: 12) {
            TagKreis(nummer: t.nummer, groesse: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text(Self.kurzesDatum(t)).font(.system(size: 16)).foregroundStyle(Farbe.text).lineLimit(1)
                Text(teile.joined(separator: " · ")).font(.system(size: 13)).foregroundStyle(Farbe.leise).lineLimit(1)
            }
            Spacer(minLength: 0)
            if t.schluessel == gewaehlt { Image(systemName: "checkmark").font(.system(size: 14, weight: .semibold)).foregroundStyle(Farbe.akzent) }
        }
        .padding(.horizontal, 12)
        .frame(height: 52)
        // vergangene Tage blass wie Web (dp-row.past)
        .opacity(t.schluessel < heuteSchluessel() && t.schluessel != gewaehlt ? 0.55 : 1)
        .contentShape(Rectangle())
    }

    /// „Sa 12. Dez.“ (einzeilig, Web daypop)
    static func kurzesDatum(_ t: Tag) -> String {
        guard let d = t.datum else { return "Tag \(t.nummer)" }
        let stil = Date.FormatStyle(date: .omitted, time: .omitted, locale: Locale(identifier: "de_DE"), timeZone: TimeZone(identifier: "UTC")!)
        let w = d.formatted(stil.weekday(.abbreviated)).replacingOccurrences(of: ".", with: "")
        return "\(w) \(d.formatted(stil.day().month(.abbreviated)))"
    }
}

/// Planen (Stift) / Unterwegs (Fußgänger) als Schieberegler in einer Glaskapsel (Web: kv-mode).
/// Ferdinand 16.12.2026: ein Tipp irgendwo auf den Regler wechselt, Wischen nach links/rechts setzt die Seite –
/// nicht mehr zwei Knöpfe, bei denen man den richtigen treffen muss.
struct ModusUmschalter: View {
    @Binding var unterwegs: Bool
    var body: some View {
        HStack(spacing: 2) {
            feld("pencil", an: !unterwegs)
            feld("figure.walk", an: unterwegs)
        }
        .padding(3)
        .background(alignment: unterwegs ? .trailing : .leading) {
            Circle().fill(Farbe.text).frame(width: 34, height: 34).padding(3)
        }
        .glassEffect(.regular.interactive(), in: Capsule())
        .contentShape(Capsule())
        .onTapGesture { unterwegs.toggle() }
        .gesture(DragGesture(minimumDistance: 8).onEnded { g in
            if g.translation.width > 8 { unterwegs = true } else if g.translation.width < -8 { unterwegs = false }
        })
        .animation(Bewegung.bereich, value: unterwegs)
        .sensoryFeedback(.selection, trigger: unterwegs)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Unterwegs")
        .accessibilityValue(unterwegs ? "An (Unterwegs)" : "Aus (Planen)")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { unterwegs.toggle() }
    }

    private func feld(_ s: String, an: Bool) -> some View {
        Image(systemName: s)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(an ? Color.white : Farbe.text)
            .frame(width: 34, height: 34)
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
    /// `tripInitials` (Web: ein Wort → ein Buchstabe)
    static func kuerzel(_ n: String) -> String { ReiseMenue.kuerzel(n) }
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
    /// Bei mehr als `sichtbar` Stopps rollt die Linie flüssig (Ferdinand 20.12.2026, vorher Blättern in Achterschritten):
    /// Rollstand in Punkten, damit die Kartenseite beim Hineinziehen die Einfügestelle findet
    var rollen: Binding<CGFloat> = .constant(0)
    /// Dauer der Wege (Sekunden je Weg-ID) für „Name · 12 min“ am nächsten Stopp (Unterwegs, Web kv-nxl)
    var dauer: [String: Double] = [:]

    /// Nächster offener Stopp, nur heute (Web kvNext): Ring um den Kreis, unterwegs mit Name und Wegzeit daneben
    private func naechster(_ stopps: [Ort]) -> Int? {
        guard tag.schluessel == heuteSchluessel() else { return nil }
        return stopps.firstIndex { !reise.erledigt($0.id) && !$0.istPlatzhalter }
    }

    /// Erledigte Stopps (ohne Platzhalter) stehen nicht einzeln in der Linie, sondern oben als ein blasser Stapel
    /// (Ferdinand 20.12.2026, Entwurf A „Gestapelt“, Web kv-dg). Liefert alle Stopps, die erledigten und die Kreise der Linie.
    static func teile(_ reise: Reise, _ t: String) -> (alle: [Ort], erledigt: [Ort], linie: [Ort]) {
        let alle = reise.stopps(t)
        let dn = alle.filter { reise.erledigt($0.id) && !$0.istPlatzhalter }
        let ids = Set(dn.map(\.id))
        return (alle, dn, alle.filter { !ids.contains($0.id) })
    }

    /// Zeile der Linie (0 = erster Kreis unter dem Stapel) → Stelle in allen Stopps des Tages (für Hineinziehen)
    static func stelle(zeile: Int, _ reise: Reise, _ t: String) -> Int {
        let tl = teile(reise, t), alle = tl.alle, linie = tl.linie
        guard zeile < linie.count else { return alle.count }
        return alle.firstIndex { $0.id == linie[max(0, zeile)].id } ?? alle.count
    }

    /// Fächer der erledigten Stopps rechts neben dem Stapel (Web #kvDf)
    @State private var faecher = false

    /// „Name · 🚶 12 min“ neben dem nächsten Stopp (Web kv-nxl), Zeit aus dem Weg dorthin
    private func naechsterHinweis(_ o: Ort) -> some View {
        let w = reise.kartenWege(tag: tag.schluessel, beobachter: false).first { $0.nach.id == o.id }
        let zeit: String? = {
            guard let w else { return nil }
            if let sek = dauer[w.id] { return "\(max(1, Int((sek / 60).rounded()))) min" }
            let von = w.von
            guard von.hatLage, o.hatLage else { return nil }
            return "\(w.art.minuten(KompakterPlan.abstand(von, o))) min"
        }()
        return HStack(spacing: 5) {
            Text(o.name).font(.system(size: 14, weight: .semibold)).foregroundStyle(Farbe.text).lineLimit(1)
            if let w, let zeit {
                Image(systemName: KompakterPlan.symbol(w.art)).font(.system(size: 10)).foregroundStyle(Farbe.leise)
                Text(zeit).font(.system(size: 12.5)).foregroundStyle(Farbe.leise).monospacedDigit()
            }
        }
        .padding(.horizontal, 10).frame(height: 28)
        .glassEffect(.regular, in: Capsule())
        .fixedSize()
        .allowsHitTesting(false)
    }

    /// höchstens so viele Kreise, Rest als „+n“
    static let sichtbar = 8
    /// Raster der Kreise (Höhe 30 + Abstand 10) und Rand oben, für die Einfügestelle aus der Fingerhöhe
    static let raster: CGFloat = 40
    static let randOben: CGFloat = 8

    /// Platz über und unter den Kreisen im Rollbereich, damit der Ring des nächsten Stopps (38 pt) nicht abgeschnitten wird
    static let ringRand: CGFloat = 4
    /// Rollstand und Inhaltshöhe nur für diese kleine View (Hinweis am nächsten Stopp, weiche Kanten) – nie in der Kartenseite lesen (FALLEN 2)
    @State private var rollY: CGFloat = 0
    @State private var inhaltH: CGFloat = 0

    var body: some View {
        let teile = Self.teile(reise, tag.schluessel)
        let alle = teile.alle, erledigte = teile.erledigt, stopps = teile.linie
        let nx = naechster(alle).flatMap { n in stopps.firstIndex { $0.id == alle[n].id } }
        // Einfügestelle kommt als Stelle in allen Stopps: in der Linie vor dem ersten sichtbaren Kreis ab dort
        let luecke = einfuegeStelle.map { e in stopps.filter { o in (alle.firstIndex { $0.id == o.id } ?? 0) < e }.count }
        let zeilen = stopps.count + (luecke != nil ? 1 : 0)
        let rollbar = zeilen > Self.sichtbar
        let hoehe = CGFloat(min(zeilen, Self.sichtbar)) * Self.raster - 10 + 2 * Self.ringRand
        VStack(spacing: 10) {
            if !erledigte.isEmpty { stapel(erledigte.count) }
            if zeilen > 0 {
                ScrollViewReader { proxy in
                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 10) {
                            if luecke == 0 { lueckeKreis }
                            ForEach(Array(stopps.enumerated()), id: \.element.id) { i, o in
                                kreis(o, i: i, stopps: stopps, alle: alle, nx: nx)
                                if luecke == i + 1 { lueckeKreis }
                            }
                        }
                        .padding(.vertical, Self.ringRand)
                        .padding(.horizontal, 5)
                    }
                    .frame(width: 40, height: hoehe)
                    .scrollDisabled(!rollbar)
                    .scrollBounceBehavior(.basedOnSize)
                    .onScrollGeometryChange(for: CGSize.self) { CGSize(width: $0.contentSize.height, height: $0.contentOffset.y) } action: { _, g in
                        rollY = g.height; inhaltH = g.width; rollen.wrappedValue = g.height
                    }
                    // weiche Kanten nur dort, wo noch etwas kommt
                    .mask {
                        VStack(spacing: 0) {
                            LinearGradient(colors: [rollY > 1 ? .clear : .black, .black], startPoint: .top, endPoint: .bottom).frame(height: 16)
                            Rectangle()
                            LinearGradient(colors: [.black, rollbar && rollY < inhaltH - hoehe - 1 ? .clear : .black], startPoint: .top, endPoint: .bottom).frame(height: 16)
                        }
                    }
                    // beim Öffnen und Tagwechsel: um den nächsten Stopp (Web kvOff)
                    .onAppear { if rollbar, let nx, nx > 0 { proxy.scrollTo(stopps[nx - 1].id, anchor: .top) } }
                }
                .id(tag.schluessel)
                .overlay(alignment: .topLeading) {
                    // Unterwegs: Name und Wegzeit neben dem nächsten Stopp (Web kv-nxl), außerhalb des Rollbereichs, folgt ihm
                    if unterwegs, let nx {
                        let y = Self.ringRand + CGFloat(nx) * Self.raster - rollY
                        if y > -10, y < hoehe - 20 { naechsterHinweis(stopps[nx]).offset(x: 46, y: y + 1) }
                    }
                }
            }
            if !unterwegs {
                Button(action: hinzufuegen) {
                    // Web kv-add: „+“ im hellgrauen Kreis wie die Tageskreise
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Farbe.leise)
                        .frame(width: 30, height: 30)
                        .background(Farbe.feld, in: Circle())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 5)
                .accessibilityLabel("Ort hinzufügen")
            }
        }
        .padding(.vertical, Self.randOben - Self.ringRand)
        .glassEffect(.regular, in: Capsule())
        .overlay(alignment: .topLeading) {
            // Fächer: kleine Glaskapsel rechts neben dem Stapel, blasse Kreise mit Stoppnummer, „‹“ klappt zu
            if faecher, !erledigte.isEmpty {
                HStack(spacing: 8) {
                    ForEach(erledigte, id: \.id) { o in
                        Button { faecher = false; ortTippen(o) } label: {
                            Text(nummer(o, alle: alle))
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Farbe.tag(tag.nummer).opacity(0.85))
                                .frame(width: 30, height: 30)
                                .background(Farbe.tag(tag.nummer).opacity(0.2), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Stopp \(nummer(o, alle: alle)): \(o.name) (erledigt)")
                    }
                    Button { faecher = false } label: {
                        Image(systemName: "chevron.left").font(.system(size: 14, weight: .regular))
                            .foregroundStyle(Farbe.leise).frame(width: 26, height: 30)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Erledigte zuklappen")
                }
                .padding(.vertical, 5).padding(.leading, 7).padding(.trailing, 5)
                .glassEffect(.regular, in: Capsule())
                .fixedSize()
                .offset(x: 48, y: Self.randOben - 5)
                .transition(.scale(scale: 0.3, anchor: .leading).combined(with: .opacity))
                .accessibilityIdentifier("tageslinie-erledigt-faecher")
            }
        }
        .animation(Bewegung.ploppen, value: faecher)
        .animation(Bewegung.bereich, value: einfuegeStelle)
        .onChange(of: tag.schluessel) { faecher = false }
        .onChange(of: erledigte.count) { if erledigte.isEmpty { faecher = false } }
    }

    /// Stoppnummer wie in der Linie (Platzhalter zählen nicht)
    private func nummer(_ o: Ort, alle: [Ort]) -> String {
        guard let i = alle.firstIndex(where: { $0.id == o.id }) else { return "" }
        return "\(alle[...i].filter { !$0.istPlatzhalter }.count)"
    }

    /// Blasser Stapel der erledigten Stopps: Kreis mit Haken, zwei angedeutete Kreise dahinter, kleine Zahl oben rechts
    private func stapel(_ n: Int) -> some View {
        let f = Farbe.tag(tag.nummer)
        return Button { faecher.toggle() } label: {
            ZStack {
                Circle().fill(f.opacity(0.09)).frame(width: 26, height: 26).offset(y: -6)
                Circle().fill(f.opacity(0.14)).frame(width: 28, height: 28).offset(y: -3)
                Circle().fill(faecher ? Color(.systemBackground) : f.opacity(0.22))
                    .background(Circle().fill(Color(.systemBackground)))
                    .overlay { if faecher { Circle().strokeBorder(f.opacity(0.7), lineWidth: 1.6) } }
                    .frame(width: 30, height: 30)
                Image(systemName: "checkmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(f)
                Text("\(n)")
                    .font(.system(size: 10, weight: .semibold)).foregroundStyle(Farbe.leise).monospacedDigit()
                    .padding(.horizontal, 3).frame(minWidth: 15, minHeight: 15)
                    .background(Color(.systemBackground), in: Capsule())
                    .shadow(color: .black.opacity(0.14), radius: 1.5, y: 1)
                    .offset(x: 13, y: -13)
            }
            .frame(width: 30, height: 30)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 5)
        .accessibilityLabel("\(n) erledigte \(n == 1 ? "Stopp" : "Stopps") zeigen")
        .accessibilityIdentifier("tageslinie-erledigt")
    }

    /// Kreis eines Stopps; Tipp öffnet den kompakten Plan, Halten zeigt „Auf der Karte zeigen“
    @ViewBuilder private func kreis(_ o: Ort, i: Int, stopps: [Ort], alle: [Ort], nx: Int?) -> some View {
        // Platzhalter (Abendessen …) wie Web kv-st.slot: Kreis in Tagesfarbe mit Punkt, ohne Nummer
        let zahl = Int(nummer(o, alle: alle)) ?? (i + 1)
        Button { planOffen = true } label: {
            Group {
                if o.istPlatzhalter {
                    Circle().fill(Color(.systemBackground))
                        .overlay(Circle().strokeBorder(Farbe.tag(tag.nummer), lineWidth: 1.5))
                        .overlay(Circle().fill(Farbe.tag(tag.nummer)).frame(width: 3, height: 3))
                        .frame(width: 30, height: 30)
                } else {
                    TagKreis(nummer: tag.nummer, groesse: 30, erledigt: reise.erledigt(o.id), zahl: zahl)
                }
            }
            .overlay {
                // nächster Stopp heute: Ring in Tagesfarbe (Web .kv-st.nx)
                if nx == i { Circle().strokeBorder(Farbe.tag(tag.nummer), lineWidth: 2).frame(width: 38, height: 38) }
            }
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button("Auf der Karte zeigen", systemImage: "map") { ortTippen(o) }
        }
        .accessibilityLabel(o.istPlatzhalter ? "Platzhalter \(o.name)" : "\(zahl). \(o.name)")
    }

    /// Lücke an der Einfügestelle: gestrichelter Kreis in Tagesfarbe
    private var lueckeKreis: some View {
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
    /// echte Fahrzeiten der Tageswege (Weg-ID → Sekunden) und Wege ohne Ergebnis (dann Schätzung)
    var dauer: [String: Double] = [:]
    var ohneWeg: Set<String> = []
    /// Insel schließen (wächst aus der Tagesleiste, Web kvPlan)
    var schliessen: () -> Void = {}
    /// Etappe aufgeklappt (a, b) bzw. wieder zu (nil): Karte zeigt die Etappe bzw. den Tag (Web legsel: fitPoints/fitDay)
    var etappeGewaehlt: ((Ort, Ort)?) -> Void = { _ in }
    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @State private var offen: String?
    /// Halten + Ziehen wie Web (KVLP/kvDropHint): 0,3 s halten hebt den Ort an, er schwebt als Karte über dem Finger,
    /// die anderen Einträge gleiten an der Lücke beiseite; herausgezogen = „Loslassen: zurück in Gemerkt“ (ohne Menü, Ferdinand 20.12.2026)
    @State private var gehoben: String?
    /// Finger in der Insel (für die schwebende Karte und „draußen“)
    @State private var finger: CGPoint = .zero
    /// Finger im Listeninhalt beim letzten Ereignis und Scrollstand dazu (Liste kann beim Ziehen am Rand mitrollen)
    @State private var fingerInhaltY: CGFloat = 0
    /// Abstand Finger → Oberkante der Zeile beim Anheben: die Karte hebt genau an der Stelle der Zeile ab (Ferdinand 19.12. IMG_3531)
    @State private var griffY: CGFloat = 0
    /// Rahmen je Stopp samt Etappe davor (Höhe = Platz, den die gehobene Zeile frei macht)
    @State private var gruppen: [String: CGRect] = [:]
    @State private var kartenHoehe: CGFloat = 0
    @State private var scrollBeiFinger: CGFloat = 0
    /// Einfügestelle unter den übrigen Stopps (Web kvG.g)
    @State private var luecke: Int?
    @State private var draussen = false
    /// Rahmen der Zeilen im Listeninhalt, nur ohne Ziehen gemessen (die Verschiebung beim Beiseitegleiten zählt nicht)
    @State private var rahmen: [String: CGRect] = [:]
    @State private var inselGroesse: CGSize = .zero
    @State private var listenRahmen: CGRect = .zero
    @State private var scrollPos = ScrollPosition(idType: String.self)
    @State private var scrollY: CGFloat = 0
    @State private var scrollMax: CGFloat = 0
    @State private var randRollen: Task<Void, Never>?
    /// neue Reihenfolge sofort zeigen, bis das Speichern zurückkommt (sonst gleitet die Zeile erst zurück und springt dann)
    @State private var lokaleFolge: [String]?
    /// kurz nach dem Ziehen/Wischen keine Tipps (Web eat)
    @State private var gestenEnde = Date.distantPast
    /// Wischen wie im Tagesplan, ohne Menü (Ferdinand 20.12.2026, Web swMove): rechts → links Löschen, links → rechts zurück in Gemerkt
    @State private var wischId: String?
    @State private var wischX: CGFloat = 0
    /// kurze Rückfrage „Ort löschen?“ wie im Tagesplan (iPhone hat beim Löschen kein Rückgängig)
    @State private var loeschFrage: Ort?

    static let inhaltRaum = "kplan"
    static let inselRaum = "kinsel"
    /// Ruhezone beim Wechsel der Lücke (Web KVHYS)
    private static let ruhe: CGFloat = 10
    /// Tage, deren Route auf der Karte ausgeblendet ist (Web rtoggle/legHid), Komma-Liste
    @AppStorage("karte.routeAus") private var routeAus = ""
    /// Wege zwischen den Orten im Plan ausgeblendet (Web legsList, rp-legs)
    @AppStorage("karte.wegeAus") private var wegeAus = false
    /// Auge je Etappe (Web legHid, nur dieses Gerät)
    @AppStorage(EtappenAus.speicher) private var etappenAus = ""

    /// Umsortieren und Entfernen nur beim Planen der eigenen Reise (Web kvBase + kvCanPlan)
    private var kannAendern: Bool { !unterwegs && !beobachter && modell?.darfSchreiben == true }

    /// Stopps des Tages; nach dem Ablegen gleich in der neuen Reihenfolge
    private var stoppsAngezeigt: [Ort] {
        let s = reise.stopps(tag.schluessel)
        guard let f = lokaleFolge, Set(f) == Set(s.map(\.id)) else { return s }
        return s.sorted { (f.firstIndex(of: $0.id) ?? 0) < (f.firstIndex(of: $1.id) ?? 0) }
    }

    var body: some View {
        let stopps = stoppsAngezeigt
        VStack(alignment: .leading, spacing: 8) {
            kopf(stopps)
            ViewThatFits(in: .vertical) {
                liste(stopps)
                ScrollView { liste(stopps) }
                    .scrollIndicators(.hidden)
                    .scrollPosition($scrollPos)
                    .scrollDisabled(gehoben != nil)
                    .onScrollGeometryChange(for: CGPoint.self) { g in
                        CGPoint(x: max(0, g.contentSize.height - g.containerSize.height), y: g.contentOffset.y + g.contentInsets.top)
                    } action: { _, n in scrollMax = n.x; scrollY = n.y }
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.inselRaum)) } action: { listenRahmen = $0 }
        }
        .padding(.horizontal, 14).padding(.top, 12).padding(.bottom, 10)
        .frame(width: 300, alignment: .leading)
        .overlay(alignment: .topLeading) { schwebendeKarte(stopps) }
        .coordinateSpace(.named(Self.inselRaum))
        .onGeometryChange(for: CGSize.self) { $0.size } action: { inselGroesse = $0 }
        .onChange(of: reise.stopps(tag.schluessel).map(\.id)) { _, _ in lokaleFolge = nil }
        .sensoryFeedback(.selection, trigger: luecke) { a, b in a != nil && b != nil }
        .confirmationDialog("Ort löschen?", isPresented: Binding(get: { loeschFrage != nil }, set: { if !$0 { loeschFrage = nil } }),
                            titleVisibility: .visible, presenting: loeschFrage) { o in
            Button("Löschen", role: .destructive) {
                aendern(o.istPlatzhalter ? .platzhalterLoeschen(platzhalter: o.id) : .gemerkt(.loeschen(ort: o.id)),
                        meldung: "„\(o.name)“ gelöscht")
            }
        } message: { o in
            Text(o.istPlatzhalter ? "Der Platzhalter „\(o.name)“ wird entfernt." : "„\(o.name)“ wird aus der Reise entfernt.")
        }
    }

    /// Kopf: Tag-Kapsel „Sa 12. Dez · Ganzer Plan ›“ (kürzt sich), rechts ⋯ und × als gleich große runde Knöpfe – nichts ragt über den Rand
    private func kopf(_ stopps: [Ort]) -> some View {
        HStack(spacing: 8) {
            Button(action: ganzerPlan) {
                HStack(spacing: 6) {
                    TagKreis(nummer: tag.nummer, groesse: 20)
                    Text(kurzDatum).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Farbe.text).lineLimit(1).layoutPriority(1)
                    // Web kvPlan: nur lesen (Beobachter) „Tagebuch“, sonst „Ganzer Plan“
                    Text(beobachter ? "· Tagebuch" : "· Ganzer Plan").font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(1)
                    Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(Farbe.leise)
                }
                .padding(.horizontal, 8)
                .frame(height: 30)
                .background(Farbe.feld, in: Capsule())
            }
            .buttonStyle(.plain)
            Spacer(minLength: 0)
            if !beobachter && stopps.count > 1 { tagMenue }
            Button(action: schliessen) {
                Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(Farbe.text)
                    .frame(width: 30, height: 30).background(Farbe.feld, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Plan schließen")
        }
    }

    /// Stopps mit gestrichelter Linie, Wege als Kapseln, Platzhalter mit „n Alternativen“ (Web kvPlan)
    private func liste(_ stopps: [Ort]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(stopps.enumerated()), id: \.element.id) { i, o in
                VStack(alignment: .leading, spacing: 4) {
                    if i > 0 && !wegeAus { etappe(von: stopps[i - 1], nach: o) }
                    zeile(o, nummer: stopps[...i].filter { !$0.istPlatzhalter }.count, stopps: stopps)
                }
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.inhaltRaum)) } action: { r in
                    if gehoben == nil { gruppen[o.id] = r }
                }
                // der eigene Platz bleibt leer (die Karte schwebt darüber), die anderen gleiten in ihn bzw. machen Platz
                .opacity(o.id == gehoben && !draussen ? 0 : o.id == gehoben ? 0.28 : 1)
                .offset(y: versatz(i, stopps: stopps))
                .animation(.smooth(duration: 0.3), value: versatz(i, stopps: stopps))
            }
            if !unterwegs && !beobachter {
                Button(action: ganzerPlan) {
                    Label("Ort hinzufügen", systemImage: "plus").font(.system(size: 15)).foregroundStyle(Farbe.leise)
                        .padding(.leading, 3).frame(height: 36)
                }
                .buttonStyle(.plain)
            }
        }
        .coordinateSpace(.named(Self.inhaltRaum))
    }

    /// Verschiebung beim Ziehen wie Listen in iOS: Einträge zwischen alter Stelle und Lücke rücken um die Höhe
    /// der gehobenen Zeile nach oben bzw. unten; die gehobene selbst und alles andere bleibt stehen
    private func versatz(_ i: Int, stopps: [Ort]) -> CGFloat {
        guard let g = luecke, let q = gehoben, !draussen, let qi = stopps.firstIndex(where: { $0.id == q }), i != qi else { return 0 }
        let h = (gruppen[q]?.height ?? 0) + 4
        if i < qi && i >= g { return h }
        if i > qi && i - 1 < g { return -h }
        return 0
    }

    private func zeile(_ o: Ort, nummer: Int, stopps: [Ort]) -> some View {
        let hoch = gehoben == o.id
        return HStack(spacing: 10) {
            if o.istPlatzhalter {
                Circle().strokeBorder(Farbe.tag(tag.nummer), lineWidth: 1.5)
                    .overlay(Circle().fill(Farbe.tag(tag.nummer)).frame(width: 3, height: 3))
                    .frame(width: 26, height: 26)
            } else {
                TagKreis(nummer: tag.nummer, groesse: 26, erledigt: reise.erledigt(o.id), zahl: nummer)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(o.name).font(.system(size: 15.5, weight: .semibold)).foregroundStyle(Farbe.text).lineLimit(1)
                    .accessibilityIdentifier("kplan-name")
                // Web kvSub: Uhrzeit, bei Platzhaltern dazu die Zahl der Alternativen
                let uhr = reise.uhrzeit(o.id)
                if o.istPlatzhalter {
                    let n = reise.alternativen(o.id).count
                    Text(([uhr].compactMap { $0 } + [n == 1 ? "1 Alternative" : "\(n) Alternativen"]).joined(separator: " · "))
                        .font(.system(size: 13)).foregroundStyle(Farbe.leise)
                } else if let uhr {
                    Text(uhr).font(.system(size: 13)).foregroundStyle(Farbe.leise).monospacedDigit()
                }
            }
            Spacer(minLength: 0)
            // Unterwegs: Navigation je Stopp (Web kvnav → Vorschau mit Los)
            if unterwegs, !o.istPlatzhalter, let la = o.breite, let lo = o.laenge {
                // Web kvp-go: grau, der nächste offene Stopp blau gefüllt (.nx)
                let nx = stopps.first { !$0.istPlatzhalter && !reise.erledigt($0.id) }?.id == o.id
                Button {
                    schliessen()
                    NavigationModell.shared.vorschau(.init(id: o.id, name: o.name, lage: Lage(breite: la, laenge: lo), ortId: o.id))
                } label: {
                    Image(systemName: "location.fill").font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(nx ? Color.white : Farbe.text)
                        .frame(width: 34, height: 34)
                        .background(nx ? AnyShapeStyle(Farbe.akzent) : AnyShapeStyle(Color(.tertiarySystemFill)), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Navigation zu \(o.name)")
            }
        }
        .padding(.vertical, 4).padding(.horizontal, 4)
        .offset(x: wischId == o.id ? wischX : 0)
        .background(alignment: .trailing) {
            // Web kvsw: in der frei werdenden Fläche gedämpft rot „Löschen“, nur während des Wischens
            if wischId == o.id, wischX < 0 {
                RoundedRectangle(cornerRadius: 14)
                    .fill(Farbe.loeschen.opacity(-wischX > 150 ? 1 : 0.75))
                    .overlay(alignment: .trailing) {
                        Text("Löschen").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                            .fixedSize().padding(.horizontal, 12)
                    }
                    .clipped()
                    .frame(width: -wischX)
            }
        }
        .background(alignment: .leading) {
            // Web kvsw-r: nach rechts blau „Gemerkt“ (zurück in Gemerkt)
            if wischId == o.id, wischX > 0 {
                Color.clear
                    .akzentFlaeche(RoundedRectangle(cornerRadius: 14))
                    .opacity(wischX > 150 ? 1 : 0.75)
                    .overlay(alignment: .leading) {
                        Text("Gemerkt").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.aufAkzent)
                            .fixedSize().padding(.horizontal, 12)
                    }
                    .clipped()
                    .frame(width: wischX)
            }
        }
        .padding(.horizontal, -4)
        .contentShape(Rectangle())
        // Web .kv-dragged: der eigene Platz bleibt blass stehen, die schwebende Karte zeigt den Ort
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.inhaltRaum)) } action: { r in
            if gehoben == nil { rahmen[o.id] = r }
        }
        .onTapGesture {
            guard gehoben == nil, wischId == nil, Date().timeIntervalSince(gestenEnde) > 0.4 else { return }
            ortTippen(o)
        }
        .gesture(ZeileHaltenZiehen(aktiv: kannAendern, beginn: { a, b in anheben(o, inhalt: a, insel: b) },
                                   bewegt: { a, b in ziehen(inhalt: a, insel: b) },
                                   ende: { abgebrochen in ablegen(abgebrochen: abgebrochen, stopps: stopps) }))
        .gesture(ZeileLinksWischen(aktiv: kannAendern && gehoben == nil, rechts: kannMerken(o), aenderung: { x in
            if wischId != o.id { wischId = o.id }
            wischX = kannMerken(o) ? x : min(0, x)
        }, ende: { x, v in
            // Web wischGo: über die Hälfte der Zeile oder mit Schwung; links = Löschen, rechts = zurück in Gemerkt, sonst zurückgleiten
            if wischId == o.id {
                if -x > 150 || (v < -700 && -x > 30) { loeschFrage = o }
                else if kannMerken(o), x > 150 || (v > 700 && x > 30) { zurueckInGemerkt(id: o.id, name: o.name) }
            }
            gestenEnde = Date()
            withAnimation(.smooth(duration: 0.3)) { wischX = 0 } completion: { if wischX == 0 { wischId = nil } }
        }))
        .accessibilityAction(named: "Löschen") { if kannAendern { loeschFrage = o } }
        .accessibilityAction(named: "Zurück in Gemerkt") { if kannAendern, kannMerken(o) { zurueckInGemerkt(id: o.id, name: o.name) } }
        .sensoryFeedback(.impact(weight: .medium), trigger: hoch) { _, neu in neu }
    }

    // MARK: Halten + Ziehen (Web KVLP/KVRD, kvDropHint, kvDropAt)

    private func anheben(_ o: Ort, inhalt: CGPoint, insel: CGPoint) {
        wischId = nil; wischX = 0
        gehoben = o.id
        draussen = false
        finger = insel
        fingerInhaltY = inhalt.y
        scrollBeiFinger = scrollY
        griffY = inhalt.y - (rahmen[o.id]?.minY ?? inhalt.y)
        luecke = nil
        lueckeNeu()
    }

    private func ziehen(inhalt: CGPoint, insel: CGPoint) {
        guard gehoben != nil else { return }
        finger = insel
        fingerInhaltY = inhalt.y
        scrollBeiFinger = scrollY
        // Web kvIn: außerhalb der Insel = herausgezogen
        draussen = !CGRect(origin: .zero, size: inselGroesse).contains(insel)
        lueckeNeu()
        randPruefen()
    }

    /// Lücke unter der Mitte der schwebenden Karte mit Ruhezone, damit nichts hin und her springt (Web KVHYS).
    /// Beim Anheben liegt sie genau auf der eigenen Stelle: nichts rückt.
    private func lueckeNeu() {
        guard let q = gehoben, !draussen else { return }
        let y = fingerInhaltY + (scrollY - scrollBeiFinger) - griffY + (rahmen[q]?.height ?? 0) / 2
        let mitten = stoppsAngezeigt.filter { $0.id != q }.compactMap { rahmen[$0.id].map { Double($0.midY) } }
        let g = TagesleisteZiehen.luecke(y: Double(y), mitten: mitten, bisher: luecke, ruhe: Double(Self.ruhe))
        if luecke != g { luecke = g }
    }

    /// Am oberen/unteren Rand der Liste rollt sie mit, wenn der Finger dort kurz verweilt (Web kvEdge, 280 ms)
    private func randPruefen() {
        guard randRollen == nil, scrollMax > 0 else { return }
        randRollen = Task { @MainActor in
            var seit: Date?
            while gehoben != nil, !Task.isCancelled {
                let y = finger.y - griffY + (gehoben.flatMap { rahmen[$0]?.height } ?? 0) / 2
                let rand: CGFloat = draussen ? 0 : y < listenRahmen.minY + 22 ? -1 : y > listenRahmen.maxY - 22 ? 1 : 0
                if rand == 0 { break }
                if seit == nil { seit = Date() }
                if let s = seit, Date().timeIntervalSince(s) > 0.28 {
                    let neu = min(scrollMax, max(0, scrollY + rand * 5))
                    if neu != scrollY { scrollPos.scrollTo(y: neu); scrollY = neu; lueckeNeu() }
                }
                try? await Task.sleep(for: .milliseconds(16))
            }
            randRollen = nil
        }
    }

    private func ablegen(abgebrochen: Bool, stopps: [Ort]) {
        guard let q = gehoben else { return }
        randRollen?.cancel(); randRollen = nil
        let g = luecke, raus = draussen
        gestenEnde = Date()
        var neu: [String]?
        if !abgebrochen, !raus, let g { neu = TagesleisteZiehen.folge(ids: stopps.map(\.id), gezogen: q, luecke: g) }
        withAnimation(.smooth(duration: 0.3)) {
            if let neu { lokaleFolge = neu }
            gehoben = nil; luecke = nil; draussen = false
        }
        if abgebrochen { return }
        if raus {
            // herausgezogen: ohne Menü zurück in Gemerkt; Platzhalter können nicht nach Gemerkt → Löschen (mit Rückfrage)
            guard let o = stopps.first(where: { $0.id == q }) else { return }
            if o.istPlatzhalter { loeschFrage = o } else { zurueckInGemerkt(id: o.id, name: o.name) }
            return
        }
        if let neu { verschieben(q, folge: neu) }
    }

    private func kartenOben(zeilenHoehe: CGFloat) -> CGFloat {
        let oben = finger.y - griffY - (kartenHoehe - zeilenHoehe) / 2
        return draussen ? oben : min(max(oben, -30), inselGroesse.height - 14)
    }

    /// Schwebende Karte über dem Finger (Web #kvLift): Kreis mit künftiger Nummer, Name, „wird Stopp n“;
    /// draußen blau „Loslassen: zurück in Gemerkt“ (Platzhalter: gedämpft rot „Loslassen zum Löschen“)
    @ViewBuilder private func schwebendeKarte(_ stopps: [Ort]) -> some View {
        if let q = gehoben, let o = stopps.first(where: { $0.id == q }) {
            let zeile = rahmen[q] ?? CGRect(x: -4, y: 0, width: 280, height: 34)
            let breite = zeile.width
            let rausFarbe = o.istPlatzhalter ? Farbe.loeschen : Farbe.akzent
            let farbe = draussen ? rausFarbe : Farbe.tag(tag.nummer)
            // wie die Zeilen gezählt: Platzhalter tragen keine Nummer (Ferdinand 19.12. IMG_3540)
            let n = TagesleisteZiehen.nummer(luecke: luecke ?? 0, gezaehlt: stopps.filter { $0.id != q }.map { !$0.istPlatzhalter })
            let ohneNummer = o.istPlatzhalter
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(farbe)
                    if draussen {
                        Image(systemName: "minus").font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                    } else if ohneNummer {
                        Circle().fill(.white).frame(width: 4, height: 4)
                    } else {
                        Text("\(n)").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white).monospacedDigit()
                    }
                }
                .frame(width: 26, height: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text(o.name).font(.system(size: 15.5, weight: .semibold)).foregroundStyle(Farbe.text).lineLimit(1)
                    Text(draussen ? (o.istPlatzhalter ? "Loslassen zum Löschen" : "Loslassen: zurück in Gemerkt") : ohneNummer ? "Umsortieren" : "wird Stopp \(n)")
                        .font(.system(size: 12.5)).foregroundStyle(draussen ? rausFarbe : Farbe.leise)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 4).padding(.vertical, 4)
            .frame(width: breite, alignment: .leading)
            .frame(minHeight: zeile.height)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(rausFarbe.opacity(draussen ? 0.55 : 0), lineWidth: 1.5))
            .shadow(color: .black.opacity(0.16), radius: 12, y: 8)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { kartenHoehe = $0 }
            .scaleEffect(1.03)
            // hebt genau an der Stelle der Zeile ab (Mitte auf Mitte) und folgt dem Finger 1:1 ohne Übergang (Web kvl-on);
            // in der Insel nur grob in ihr gehalten, draußen mittig unter dem Finger
            .offset(x: draussen ? finger.x - breite / 2 : 14 + zeile.minX,
                    y: kartenOben(zeilenHoehe: zeile.height))
            .allowsHitTesting(false)
            .transaction { $0.animation = nil }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("kplan-schwebend")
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
        } label: {
            // wie das × daneben: grauer Kreis, dunkles Zeichen (vorher Glas mit App-Blau)
            Image(systemName: "ellipsis").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.text)
                .frame(width: 30, height: 30).background(Farbe.feld, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Menü des Tages")
    }

    /// Nach rechts wischen geht wie im Tagesplan nicht bei erledigten Stopps und Platzhaltern
    private func kannMerken(_ o: Ort) -> Bool { !o.istPlatzhalter && !reise.erledigt(o.id) }

    /// „Zurück in Gemerkt“: aus dem Tag nehmen, Meldung mit Rückgängig (wieder einplanen an derselben Stelle)
    private func zurueckInGemerkt(id: String, name: String) {
        let t = tag.schluessel, ids = reise.stopps(t).map(\.id)
        aendern(.stoppEntfernen(ort: id), meldung: "„\(name)“ zurück in Gemerkt") { m in
            if let f = await m.aendern(.einplanen(ort: id, tag: t)) { return f }
            return await m.aendern(.reihenfolge(tag: t, ids: ids))
        }
    }

    /// Gezogenen Stopp in die Lücke setzen (Web kvDropAt). `folge` = angezeigte Stopps in neuer Reihenfolge;
    /// `order[tag]` kann mehr enthalten (z. B. Unterkunft), dort vor den Nachfolger bzw. hinter den letzten Stopp setzen.
    private func verschieben(_ q: String, folge: [String]) {
        let alt = reise.roh["order"]?[tag.schluessel]?.textListe ?? []
        guard let n = TagesleisteZiehen.einsetzen(order: alt, gezogen: q, folge: folge) else { lokaleFolge = nil; return }
        neueFolge(n, alt: alt)
        // Rückfall: kommt die neue Reihenfolge nicht an (Fehler), wieder die gespeicherte zeigen
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            lokaleFolge = nil
        }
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
        // Web kvPlanRender: „So 13. Dez“ (Wochentag ohne Punkt, Monat dreibuchstabig)
        let stil = Date.FormatStyle(date: .omitted, time: .omitted, locale: Locale(identifier: "de_DE"), timeZone: TimeZone(identifier: "UTC")!)
        let w = d.formatted(stil.weekday(.abbreviated)).replacingOccurrences(of: ".", with: "")
        return "\(w) \(d.formatted(stil.day())). \(d.formatted(stil.month(.wide)).prefix(3))"
    }

    @ViewBuilder private func etappe(von a: Ort, nach b: Ort) -> some View {
        if !beobachter, a.hatLage, b.hatLage {
            let w = reise.kartenWege(tag: tag.schluessel, beobachter: false).first { $0.nach.id == b.id }
            let art = w?.art ?? .fuss
            let m = Self.abstand(a, b)
            let key = "\(a.id)>\(b.id)"
            // echte Dauer aus dem Weg (Valhalla/OSRM); solange er lädt „…“ wie Web, ohne Weg/ÖPNV die Schätzung
            let zeit: String = {
                if let w, let sek = dauer[w.id] { return "\(max(1, Int((sek / 60).rounded()))) min" }
                if let w, art != .oepnv, art != .faehre, !ohneWeg.contains(w.id) { return "…" }
                return "\(art.minuten(m)) min"
            }()
            VStack(alignment: .leading, spacing: 6) {
                Button {
                    // Unterwegs: Etappen-Menü als Bereich von unten (Web kvlegm → openLegModes); Planen: Umschalter aufklappen
                    if unterwegs { verbindungen(a, b) } else {
                        let neu: String? = offen == key ? nil : key
                        withAnimation(Bewegung.bereich) { offen = neu }
                        etappeGewaehlt(neu == nil ? nil : (a, b))
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: Self.symbol(art)).font(.system(size: 11))
                        Text(zeit).font(.system(size: 13, weight: .medium)).monospacedDigit()
                        Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
                    }
                    .foregroundStyle(Farbe.text)
                    .padding(.horizontal, 8)
                    .frame(height: 24)
                    .background(Farbe.feld, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Etappe \(art.name), \(zeit)")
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
                                .foregroundStyle(x == art ? Farbe.aufAkzent : Farbe.leise)
                                .frame(width: 50, height: 40)
                                .akzentWahl(x == art, sonst: Farbe.feld, in: RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    etappenKnoepfe(von: a, nach: b, art: art, weg: w)
                    // Web Tagesplan bikeRoute: Rad holen/abgeben an Leihrad-Stationen
                    if art == .rad { LeihradEtappe(reise: reise, von: a, nach: b).padding(.top, 2) }
                }
            }
            .padding(.leading, 36)
            .padding(.vertical, 2)
            .background(alignment: .leading) {
                // gestrichelte Linie zwischen den Stopps (Web kv-leg)
                Path { p in p.move(to: CGPoint(x: 13, y: -4)); p.addLine(to: CGPoint(x: 13, y: 200)) }
                    .stroke(Farbe.leise.opacity(0.55), style: StrokeStyle(lineWidth: 1.5, dash: [2, 4]))
                    .frame(width: 26)
                    .clipped()
            }
        }
    }

    /// Wegpunkte (Web viaBtn), Auge (legvis) und Vorschläge auf dem Weg (sugBtn, nur zu Fuß) unter dem Umschalter
    @ViewBuilder private func etappenKnoepfe(von a: Ort, nach b: Ort, art: Wegart, weg w: KartenWeg?) -> some View {
        let s = EtappenAus.schluessel(tag: tag.schluessel, nach: b.id)
        let aus = KartenFilter.menge(etappenAus).contains(s)
        let n = w?.wegpunkte.count ?? 0
        HStack(spacing: 6) {
            if kannAendern, art != .oepnv, art != .faehre {
                kleinerKnopf(symbol: "point.topleft.down.to.point.bottomright.curvepath", text: n > 0 ? "\(n)" : nil, an: n > 0,
                             label: n > 0 ? "Wegpunkte setzen, \(n) gesetzt" : "Wegpunkte setzen") {
                    WegpunkteWahl.shared.etappe = .init(tag: tag.schluessel, von: a, nach: b, art: art)
                    schliessen()
                }
            }
            if kannAendern, art == .fuss {
                let z = vorschlagZahl(w)
                kleinerKnopf(symbol: "star", text: z > 0 ? (z > 9 ? "9+" : "\(z)") : nil, an: false,
                             label: z > 0 ? "Vorschläge auf diesem Weg: \(z) in der Nähe" : "Vorschläge auf diesem Weg") {
                    if let w { WegVorschlaegeWahl.shared.weg = .init(tag: tag.schluessel, weg: w) }
                }
            }
            kleinerKnopf(symbol: aus ? "eye.slash" : "eye", text: nil, an: false,
                         label: aus ? "Etappe auf der Karte einblenden" : "Etappe auf der Karte ausblenden") {
                var m = KartenFilter.menge(etappenAus)
                if aus { m.remove(s) } else { m.insert(s) }
                etappenAus = KartenFilter.text(m)
            }
        }
    }

    private func vorschlagZahl(_ w: KartenWeg?) -> Int {
        guard let w else { return 0 }
        // Web sugCount: Gemerkt + in Zielen gemerkt + Freunde (Ziele/Freunde nur, wenn schon geladen)
        let p = WegVorschlaege.pfad(w)
        let z = WegVorschlaege.inZielen(ZieleModell.shared.ziele, reise: reise, pfad: p)
        let f = WegVorschlaege.vonFreunden(EntdeckenModell.shared.freunde.values.flatMap { $0 }, name: { _ in "" }, reise: reise, pfad: p)
        return (WegVorschlaege.gemerkt(reise, weg: w) + z + f).filter { !$0.inReise }.count
    }

    private func kleinerKnopf(symbol: String, text: String?, an: Bool, label: String, aktion: @escaping () -> Void) -> some View {
        Button(action: aktion) {
            HStack(spacing: 3) {
                Image(systemName: symbol).font(.system(size: 12))
                if let text { Text(text).font(.system(size: 12, weight: .semibold)).monospacedDigit() }
            }
            .foregroundStyle(an ? Farbe.akzent : Farbe.leise)
            .padding(.horizontal, 9)
            .frame(height: 28)
            .background(Farbe.feld, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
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
    /// Web kvBarRender canW: nur mit eigener Reise (nicht Welt, nicht Ziel-Ansicht, nicht Beobachter)
    var gemerktZeigen = true
    let suchen: () -> Void
    let gemerkt: () -> Void
    let tagebuch: () -> Void
    var plusAktion: (PlusAktion) -> Void = { _ in }
    var tavi: () -> Void = {}

    var body: some View {
        HStack(spacing: 10) {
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
                                    .foregroundStyle(Farbe.aufAkzent)
                                    .frame(minWidth: 16, minHeight: 16)
                                    .akzentFlaeche(Circle())
                                    .offset(x: -2, y: 6)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Gemerkt")
                .opacity(gemerktZeigen ? 1 : 0)
                .frame(width: gemerktZeigen ? nil : 0)
                .allowsHitTesting(gemerktZeigen)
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
            // Plus als Apple-Menü (Ferdinand 14.12.2026, Vorschlag 2): Karte bleibt sichtbar, kein Schleier/Fächer mehr
            Menu {
                Button { plusAktion(.foto) } label: { Label("Foto aufnehmen", systemImage: "camera") }
                Button { plusAktion(.mediathek) } label: { Label("Aus Mediathek", systemImage: "photo") }
                Button { plusAktion(.standort) } label: { Label("Standort setzen", systemImage: "mappin.and.ellipse") }
                Button(action: suchen) { Label("Ort suchen", systemImage: "magnifyingglass") }
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 19, weight: .regular))
                    .foregroundStyle(Farbe.text)
                    .frame(width: 48, height: 48)
                    .glassEffect(.regular.interactive(), in: Circle())
            }
            .menuOrder(.fixed)
            .buttonStyle(.plain)   // sonst legt iOS den Standard-Knopfstil (Farbfläche) unter das Glas (FALLEN 11)
            .tint(Farbe.text)
            .accessibilityLabel("Hinzufügen: Foto, Mediathek, Standort oder Ort")
        }
    }
}

nonisolated enum PlusAktion: Equatable, Sendable { case foto, mediathek, standort }


// MARK: Suche · Gemerkt · Plan (07–10)

/// Bereich von unten mit Auswahl-Kapsel oben (Web: kvSel); Umschalten wechselt nur den Inhalt, Höhe bleibt
struct KartenBereich: View {
    let seite: KarteSeite
    @State var art: KartenBereichArt

    var body: some View {
        #if DEBUG
        let _ = ZiehLog.aenderungen { Self._printChanges() }
        #endif
        VStack(spacing: 0) {
            // Ferdinand 20.12.2026 (IMG_3556): × oben rechts neben dem Umschalter, gleich für Suche, Gemerkt und Plan –
            // die Inhalte zeigen dann kein eigenes × mehr (`xImKopf`)
            auswahl
                .frame(maxWidth: .infinity)
                .overlay(alignment: .trailing) {
                    SchliessenKnopf { seite.bereichBindung.wrappedValue = nil }
                        .padding(.trailing, 16)
                }
                .padding(.top, 14)
                .padding(.bottom, 4)
            Group {
                switch art {
                case .suche:
                    KartenSuche(seite: seite)
                case .gemerkt:
                    if let r = seite.reiseModell.reise {
                        GemerktListe(reise: r, tag: seite.aktuellerTag, gewaehlt: { o in seite.zeigen(o) }, tagOeffnen: { k in seite.tagZeigen(k) },
                                     startBezirk: seite.gemerktBezirkBindung.wrappedValue)
                            .environment(seite.reiseModell)
                            .onDisappear { seite.gemerktBezirkBindung.wrappedValue = nil }
                    }
                case .plan:
                    if let r = seite.reiseModell.reise {
                        NavigationStack {
                            if seite.aktuellerTag == nil {
                                // „Alle Tage“ gewählt: Übersicht aller Tage wie Web (Planer-Thread, AlleTageSeite)
                                AlleTageSeite(reise: r, beobachter: seite.istBeobachter, tagOeffnen: { seite.tagZeigen($0) },
                                              schliessen: { seite.bereichBindung.wrappedValue = nil })
                            } else {
                                TagesplanSeite(reise: r, start: seite.aktuellerTag ?? r.tage.first?.schluessel ?? heuteSchluessel(), beobachter: seite.istBeobachter,
                                               imKartenBereich: { seite.bereichBindung.wrappedValue = nil })
                            }
                        }
                        .environment(seite.reiseModell)
                    }
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .environment(\.xImKopf, true)
            // Ferdinand 20.12.2026 (Ziehen hakelig, Mac-Messung: Gemerkt/Plan verlieren bei ~585 pt in jedem Zug 1–2 Bilder in
            // UICollectionView-Layout, Breite bleibt gleich): beim Wechsel zwischen schwebendem und randlosem Sheet ändert
            // sich der untere sichere Bereich, die Listen legen dann alle Zellen neu aus. Der Inhalt nimmt den unteren
            // sicheren Bereich darum nicht mehr vom Sheet, sondern hält einen festen Abstand (Höhe der Home-Leiste).
            .safeAreaPadding(.bottom, Self.untenSicher)
            .ignoresSafeArea(.container, edges: .bottom)
        }
        #if DEBUG
        // Messung am Mac (Startargument -ziehlog): Größe und sicherer Bereich des Bereichsinhalts je Bild beim Ziehen
        .onGeometryChange(for: [CGFloat].self) { [$0.size.width, $0.size.height, $0.safeAreaInsets.top, $0.safeAreaInsets.bottom] } action: { g in
            if ZiehLog.an { print(String(format: "ZIEHLOG %.3f groesse %.1f x %.1f sicher oben %.1f unten %.1f", CACurrentMediaTime(), g[0], g[1], g[2], g[3])) }
        }
        #endif
        .bereich(karteFrei: true, stufe: seite.bereichHoeheStufe)
    }

    /// Unterer sicherer Bereich des Fensters (Home-Leiste), einmal gelesen
    private static let untenSicher: CGFloat = {
        let w = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first { $0.isKeyWindow }
        return w.map { max($0.safeAreaInsets.bottom, 8) } ?? 34
    }()

    private var auswahl: some View {
        HStack(spacing: 2) {
            ForEach(KartenBereichArt.allCases) { a in
                Button { art = a } label: {
                    HStack(spacing: 6) {
                        Image(systemName: symbol(a)).font(.system(size: 15, weight: .medium))
                        if art == a { Text(titel(a)).font(.system(size: 15.5, weight: .semibold)) }
                    }
                    .foregroundStyle(art == a ? Farbe.aufAkzent : Farbe.text)
                    .padding(.horizontal, art == a ? 14 : 10)
                    .frame(height: 36)
                    .akzentWahl(art == a, sonst: Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(titel(a))
            }
        }
        .padding(3)
        .glassEffect(.regular, in: Capsule())
        .animation(Bewegung.bereich, value: art)
        .sensoryFeedback(.selection, trigger: art)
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
    @State private var filter: KartenFilterDaten?

    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: "Karte")
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top) {
                        // gleich breite Spalten wie Web (.k2tools flex:1); Symbol 3D wie Web: gefaltete Karte (Abgleich 16.12.)
                        schalter("map", "3D-Ansicht", Binding(get: { dreiD }, set: { an in dreiD = an; steuerung?.dreiD(an) }), grund: Farbe.feld)
                            .overlay(alignment: .top) { schloss }
                            .frame(maxWidth: .infinity)
                        if tag != nil, let tagesroute {
                            werkzeug("scope", "Tagesroute") { schliessen(); tagesroute() }
                                .frame(maxWidth: .infinity)
                        }
                        // Privatsphäre-Modus (Web ghostBtn/k2ghost): nur angemeldet; an = Standort mit niemandem teilen
                        if freunde {
                            schalter("eye.slash", "Privatsphäre", Binding(get: { MitreisendeStandort.shared.geist },
                                                                         set: { MitreisendeStandort.shared.geistSetzen($0) }), grund: Farbe.feld)
                                .frame(maxWidth: .infinity)
                        }
                        if freunde { FreundeWerkzeug().frame(maxWidth: .infinity) } else { oben("person.2", "Freunde") }
                    }
                    .padding(12)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
                    Text("Auf der Karte").font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Farbe.leise)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .top), count: 3), spacing: 16) {
                        mitAuswahl(oepnvKnopf, titel: "Verkehrsmittel", liste: $oepnvAus,
                                   eintraege: LinienkarteEbene.arten.map { ($0.1.joined(separator: "+"), $0.0, "tram") },
                                   weitere: oepnvLinien, zusatz: ("Leihrad", "bicycle", $leihrad), knopfTitel: "ÖPNV", alsSchalter: true)
                        mitAuswahl(schalter("bookmark", "Gemerkt", $gemerkt), titel: "Kategorien", liste: $gemerktAus,
                                   eintraege: Kategorie.alle.map { ($0.0, $0.1, Kategorie.symbol($0.0)) }, knopfTitel: "Gemerkt",
                                   anzahl: Dictionary(grouping: reise?.gemerkt ?? [], by: \.kategorie).mapValues(\.count), sichtbar: gemerkt, alsSchalter: true)
                        schalter("checkmark", "Besucht & Fotospots", $besucht)
                        schalter("yv.nadel", "Alle Orte der Reise", $alleOrte)
                        mitAuswahl(schalter("fork.knife", "Cafés, Lokale & Sehenswertes", $orte), titel: "Kategorien", liste: $orteAus,
                                   eintraege: OrteEbene.gruppen.map { ($0.0, OrteEbene.namen[$0.0] ?? $0.0, OrteEbene.symbol($0.0)) },
                                   knopfTitel: "Cafés, Lokale & Sehenswertes", sichtbar: orte, alsSchalter: true)
                        schalter("map", "Bezirke", $bezirke)
                    }
                    if reise != nil { bezirkHervorheben }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
        }
        .background(Color(.systemGroupedBackground))
        .bereich()
        .onAppear { dreiD = steuerung?.istDreiD ?? false; bezirkeLaden() }
        .sheet(item: $filter) { KartenFilterBlatt(d: $0) }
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
            Image(systemName: kippenAus ? "lock.fill" : "lock")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(kippenAus ? Farbe.aufAkzent : Farbe.leise)
                .frame(width: 22, height: 22)
                .akzentWahl(kippenAus, sonst: Color(.systemBackground), in: Circle(), schatten: true)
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
                            zusatz: (String, String, Binding<Bool>)? = nil, knopfTitel: String, hinweis: String? = nil,
                            anzahl: [String: Int] = [:], sichtbar: Bool = true, alsSchalter: Bool = false) -> some View {
        let aus = KartenFilter.menge(liste.wrappedValue)
        // ⌄ nur, wenn die Ebene an ist (Web k2LayKbs: Gemerkt/Cafés nur eingeschaltet, ÖPNV immer)
        return knopf.overlay(alignment: .top) { if sichtbar {
            // ⌄ öffnet wie Web (lfOpen) einen zweiten Bereich von unten statt eines Apple-Menüs (Abgleich 16.12.)
            Button {
                let farben = Dictionary((steuerung?.linienImBild ?? []).map { ($0.schluessel, $0.farbe) }, uniquingKeysWith: { a, _ in a })
                filter = KartenFilterDaten(
                    id: titel + knopfTitel, titel: knopfTitel, abschnitt: titel, hinweis: hinweis, liste: liste,
                    eintraege: eintraege.map { e in
                        // Verkehrsmittel mit ihrer Linienfarbe (LinienkarteEbene.farben), sonst grau
                        let f = alsSchalter ? LinienkarteEbene.farben[String(e.0.split(separator: "+").first ?? "")].flatMap(Self.farbe) : nil
                        // Kategorien (Gemerkt, Cafés …) mit ihrem Symbol, Verkehrsmittel mit Farbpunkt
                        return .init(schluessel: e.0, name: e.1, farbe: f ?? Farbe.leise, anzahl: anzahl[e.0], symbol: f == nil ? e.2 : nil)
                    },
                    alsSchalter: alsSchalter,
                    weitereTitel: weitere?.0,
                    weitere: (weitere?.1 ?? []).map { e in
                        .init(schluessel: e.0, name: e.1, farbe: farben[e.0].flatMap(Self.farbe) ?? Farbe.leise)
                    },
                    zusatz: zusatz.map { (titel: $0.0, symbol: $0.1, an: $0.2) })
            } label: {
                Image(systemName: aus.isEmpty ? "chevron.down" : "line.3.horizontal.decrease")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(aus.isEmpty ? Farbe.text : Color.white)
                    .frame(width: 22, height: 22)
                    .background(aus.isEmpty ? Color(.systemBackground) : Farbe.akzent, in: Circle())
                    .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                    .frame(width: 34, height: 34)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(titel) auswählen")
            .offset(x: 24, y: 30)   // unten rechts am runden Knopf (52 pt)
        } }
    }

    /// ÖPNV-Knopf mit „2 von 7“, wenn nur ein Teil der Verkehrsmittel an ist (Web lTrN)
    private var oepnvKnopf: some View {
        let arten = LinienkarteEbene.arten.map { $0.1.joined(separator: "+") }
        let aus = KartenFilter.menge(oepnvAus)
        let an = arten.filter { !aus.contains($0) }.count
        return VStack(spacing: 1) {
            schalter("tram", "ÖPNV", $oepnv)
            if oepnv && an > 0 && an < arten.count {
                Text("\(an) von \(arten.count)").font(.system(size: 11.5)).foregroundStyle(Farbe.leise).monospacedDigit()
            }
        }
    }

    /// Linienfarbe „#RRGGBB“ aus der Linienkarte
    private static func farbe(_ hex: String) -> Color? {
        let h = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard h.count == 6, let v = UInt32(h, radix: 16) else { return nil }
        return Color(hex: v)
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
                Group {
                    if s == "yv.nadel" { OrtNadelSymbol().frame(width: 19, height: 19) } else { Image(systemName: s).fein(19) }
                }
                    .foregroundStyle(an.wrappedValue ? Farbe.aufAkzent : Farbe.text)
                    .frame(width: 52, height: 52)
                    .akzentWahl(an.wrappedValue, sonst: grund, in: Circle(), schatten: true)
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


/// Ortsnadel wie Web lAllP (Tropfen mit Kreis, 24er-Raster); SF Symbols hat keine Tropfen-Nadel
struct OrtNadelSymbol: View {
    var body: some View {
        OrtNadelForm().stroke(style: StrokeStyle(lineWidth: 1.25, lineCap: .round, lineJoin: .round))
    }
}

nonisolated struct OrtNadelForm: Shape {
    func path(in r: CGRect) -> Path {
        let k = min(r.width, r.height) / 24
        let x0 = r.midX - 12 * k, y0 = r.midY - 12 * k
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x0 + x * k, y: y0 + y * k) }
        var w = Path()
        // M12 21 s-7-6.1-7-11 a7 7 0 0 1 14 0 c0 4.9-7 11-7 11z
        w.move(to: p(12, 21))
        w.addCurve(to: p(5, 10), control1: p(12, 21), control2: p(5, 14.9))
        w.addArc(center: p(12, 10), radius: 7 * k, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
        w.addCurve(to: p(12, 21), control1: p(19, 14.9), control2: p(12, 21))
        w.closeSubpath()
        w.addEllipse(in: CGRect(origin: p(9, 7), size: CGSize(width: 6 * k, height: 6 * k)))
        return w
    }
}

