import SwiftUI
import MapKit
import YovamoKern

/// Unterkunft je Ziel „Nacht für Nacht“ (Ferdinand 20.12.2026, Aufbau C Variante 3; Web `stayZHTML`, 10-karte.js):
/// Bereich von unten aus dem Planer. Jede Nacht des Ziels ist eine Zeile (Tageskreis, „Mo 3. → Di 4.“, Unterkunft /
/// Unterwegs / noch offen). Nächte antippen = anwählen; darunter erscheint, was die gewählten Nächte bekommen:
/// eine hier schon gebuchte Unterkunft, eine gemerkte, eine gesuchte, „Unterwegs“ (keine Unterkunft nötig) oder wieder offen.
/// So lassen sich die Nächte eines Ziels auf mehrere Unterkünfte verteilen. Ohne Auswahl: Unterkünfte des Ziels, Tipp = Aufenthalt.
/// Stil: Bereich von unten im ÖPNV-Stil (grauer Grund, weiße Blöcke, Kopf mit weicher Kante; README „Bereiche von unten“).
struct UnterkunftZielBlatt: View {
    let reise: Reise
    let zielIndex: Int
    let modell: ReiseModell?
    let beobachter: Bool
    @State private var wahl: Set<String>
    @State private var unter: Unter?
    @State private var meldung: String?
    @State private var frage: Rueckfrage?

    /// Zweiter Bereich über diesem (immer nur einer, FALLEN: nie zwei `.sheet` gleichzeitig an einer Ansicht)
    enum Unter: Identifiable {
        case suche
        case aufenthalt(UnterkunftWahl)
        var id: String {
            switch self {
            case .suche: "suche"
            case .aufenthalt(let w): w.id.uuidString
            }
        }
    }

    /// `vorwahl`: Nächte der angetippten Planer-Zeile; offene davon sind gleich angewählt (Web `stayZOpen`)
    init(reise: Reise, zielIndex: Int, modell: ReiseModell?, beobachter: Bool, vorwahl: (von: String, bis: String)? = nil) {
        self.reise = reise
        self.zielIndex = zielIndex
        self.modell = modell
        self.beobachter = beobachter
        var w = Set<String>()
        if let v = vorwahl, !beobachter, modell?.kannAendern ?? false, reise.planZiele.indices.contains(zielIndex) {
            for n in reise.zielNaechte(reise.planZiele[zielIndex]) where n.tag >= v.von && n.tag < v.bis && n.offen { w.insert(n.tag) }
        }
        _wahl = State(initialValue: w)
    }

    private var kannAendern: Bool { !beobachter && (modell?.kannAendern ?? false) }
    private var ziel: PlanZiel? { reise.planZiele.indices.contains(zielIndex) ? reise.planZiele[zielIndex] : nil }

    var body: some View {
        let z = ziel
        let naechte = z.map { reise.zielNaechte($0) } ?? []
        let gewaehlt = naechte.filter { wahl.contains($0.tag) }
        VStack(spacing: 0) {
            BereichKopf(titel: "Unterkunft in \(z?.name ?? "Ziel")", untertitel: untertitel(z, naechte))
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    titel("Nächte", zusatz: !kannAendern ? nil : gewaehlt.isEmpty ? "antippen zum Ändern" : "\(gewaehlt.count) gewählt")
                    block {
                        ForEach(Array(naechte.enumerated()), id: \.element.id) { i, n in
                            nachtZeile(n, i)
                            if i < naechte.count - 1 { Divider().padding(.leading, 56) }
                        }
                    }
                    if let z, !gewaehlt.isEmpty {
                        auswahl(z, naechte, gewaehlt)
                    } else if let z {
                        unterkuenfte(z)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 28)
            }
            .weicheKante()
        }
        .speicherMeldung($meldung)
        .rueckfrage($frage, meldung: $meldung, modell: modell)
        .sheet(item: $unter) { u in
            switch u {
            case .suche:
                OrtSucheAnsicht(titel: "Unterkunft suchen", umgebung: umgebung) { t in
                    unter = nil
                    gesuchteWaehlen(t)
                }
            case .aufenthalt(let w):
                UnterkunftBlatt(reise: reise, entwurf: w.entwurf, entfernen: w.entwurf.hotelId.map { hid in
                    { reiseAendern(.unterkunftEntfernen(id: hid, neueOrtId: ReiseBearbeiten.neueId("p")), modell, frage: $frage, meldung: $meldung) }
                }) { e in reiseAendern(.unterkunftSpeichern(e), modell, frage: $frage, meldung: $meldung) }
            }
        }
        .bereich(nurHoch: true)
    }

    // MARK: Kopf

    private func untertitel(_ z: PlanZiel?, _ naechte: [ZielNacht]) -> String {
        guard let z else { return "" }
        let gebucht = naechte.filter { $0.unterkunft != nil }.count, weg = naechte.filter(\.unterwegs).count
        let zeit = Zeitraum.text(start: z.von ?? reise.start, ende: z.bis ?? reise.ende) ?? ""
        let stand = "\(gebucht + weg) von \(naechte.count) \(naechte.count == 1 ? "Nacht" : "Nächten") \(weg > 0 ? "geklärt" : "gebucht")"
        return zeit.isEmpty ? stand : "\(zeit) · \(stand)"
    }

    private var umgebung: MKCoordinateRegion? {
        guard let l = ziel?.lage else { return nil }
        return MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: l.breite, longitude: l.laenge), latitudinalMeters: 30_000, longitudinalMeters: 30_000)
    }

    // MARK: Bausteine

    /// Graue Abschnittsüberschrift über einem Block
    private func titel(_ text: String, zusatz: String? = nil) -> some View {
        HStack(spacing: 0) {
            Text(text).font(.system(size: 12.5, weight: .semibold))
            if let zusatz { Text(" · \(zusatz)").font(.system(size: 12.5)) }
        }
        .foregroundStyle(Farbe.leise)
        .padding(.leading, 14)
        .padding(.top, 10)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    /// Weißer Block mit Zeilen
    private func block<I: View>(@ViewBuilder _ inhalt: () -> I) -> some View {
        VStack(alignment: .leading, spacing: 0) { inhalt() }.blattBlock(innen: 0)
    }

    private func zeile<L: View, R: View>(_ titel: String, _ unter: String?, farbe: Color = Farbe.text, unterFarbe: Color = Farbe.leise,
                                         @ViewBuilder links: () -> L, @ViewBuilder rechts: () -> R) -> some View {
        HStack(spacing: 12) {
            links()
            VStack(alignment: .leading, spacing: 2) {
                Text(titel).font(.system(size: 15.5, weight: .medium)).foregroundStyle(farbe).lineLimit(1)
                if let unter, !unter.isEmpty {
                    Text(unter).font(.system(size: 13.5)).foregroundStyle(unterFarbe).lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            rechts()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(minHeight: 54)
        .contentShape(Rectangle())
    }

    /// Kapsel „Wählen“ rechts in einer Unterkunft-Zeile
    private var waehlenKapsel: some View {
        Text("Wählen").font(.system(size: 14.5, weight: .semibold)).foregroundStyle(Farbe.text)
            .padding(.horizontal, 14).frame(height: 32)
            .background(Farbe.feld, in: Capsule())
    }

    private var pfeil: some View {
        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise.opacity(0.6))
    }

    // MARK: Nächte

    private func nachtZeile(_ n: ZielNacht, _ i: Int) -> some View {
        let an = wahl.contains(n.tag)
        return Button {
            withAnimation(.smooth(duration: 0.25)) { if an { wahl.remove(n.tag) } else { wahl.insert(n.tag) } }
        } label: {
            zeile(n.zeitText, n.zustandText, unterFarbe: n.offen ? Farbe.akzent : Farbe.leise) {
                TagKreis(nummer: n.nummer, groesse: 30)
            } rechts: {
                if kannAendern { NachtWahlKreis(an: an) }
            }
        }
        .buttonStyle(.plain)
        .allowsHitTesting(kannAendern)
        .accessibilityIdentifier("unterkunft-nacht-\(i)")
        .accessibilityLabel("\(n.zeitText), \(n.zustandText)")
        .accessibilityValue(an ? "gewählt" : "")
        .accessibilityAddTraits(an ? .isSelected : [])
        .sensoryFeedback(.selection, trigger: an)
    }

    // MARK: Auswahl für die gewählten Nächte

    @ViewBuilder private func auswahl(_ z: PlanZiel, _ naechte: [ZielNacht], _ gewaehlt: [ZielNacht]) -> some View {
        // hier schon gebuchte Unterkünfte, jede einmal (mehrere Einträge = dieselbe Unterkunft)
        let hier = reise.unterkuenfte(an: z)
        let kennungen = hier.map(Reise.unterkunftKennung).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        let kandidaten = reise.unterkunftKandidaten(fuer: z)
        titel(gewaehlt.count == 1 ? "Unterkunft für die gewählte Nacht" : "Unterkunft für die \(gewaehlt.count) gewählten Nächte")
        block {
            ForEach(kennungen, id: \.self) { k in
                let eintraege = hier.filter { Reise.unterkunftKennung($0) == k }
                if let h = eintraege.first {
                    let deckt = { (n: ZielNacht) -> Bool in eintraege.contains { $0.von <= n.tag && n.tag < $0.bis } }
                    let alle = gewaehlt.allSatisfy(deckt)
                    Button { belegen(.unterkunft(id: h.id)) } label: {
                        zeile(h.name.isEmpty ? "Unterkunft" : h.name, "schon \(Datum.naechteText(naechte.filter(deckt).count)) hier gebucht") {
                            SymbolKreis(symbol: "bed.double.fill")
                        } rechts: {
                            if alle { NachtWahlKreis(an: true) } else { waehlenKapsel }
                        }
                    }
                    .buttonStyle(.plain)
                    .allowsHitTesting(!alle)
                    .accessibilityLabel("\(h.name), schon hier gebucht" + (alle ? ", gewählt" : ", wählen"))
                    Divider().padding(.leading, 58)
                }
            }
            ForEach(kandidaten, id: \.ort.id) { k in
                let o = k.ort
                let ok = o.breite != nil && o.laenge != nil
                Button { belegen(.kandidat(ort: o.id)) } label: {
                    zeile(o.name.isEmpty ? "Unterkunft" : o.name, kandidatText(o, k.meter, z)) {
                        SymbolKreis(symbol: "bed.double")
                    } rechts: {
                        if ok { waehlenKapsel }
                    }
                }
                .buttonStyle(.plain)
                .disabled(!ok)
                .accessibilityLabel("\(o.name), wählen")
                Divider().padding(.leading, 58)
            }
            Button { unter = .suche } label: {
                zeile("Unterkunft suchen", nil) { SymbolKreis(symbol: "magnifyingglass") } rechts: { pfeil }
            }
            .buttonStyle(.plain)
        }
        let vonHand = gewaehlt.contains { $0.unterkunft == nil && $0.vonHand }
        let belegt = gewaehlt.contains { $0.unterkunft != nil || $0.vonHand }
        let alleWeg = gewaehlt.allSatisfy(\.unterwegs)
        let mitUnterkunft = gewaehlt.contains { $0.unterkunft != nil }
        let offenText = vonHand && !mitUnterkunft ? "Nicht mehr unterwegs" : "Unterkunft aus diesen Nächten nehmen"
        if !alleWeg || belegt {
            block {
                if !alleWeg {
                    Button { belegen(.unterwegs) } label: {
                        zeile("Unterwegs", "Keine Unterkunft nötig") {
                            SymbolKreis(symbol: "point.topleft.down.to.point.bottomright.curvepath")
                        } rechts: { EmptyView() }
                    }
                    .buttonStyle(.plain)
                    if belegt { Divider().padding(.leading, 58) }
                }
                if belegt {
                    Button { belegen(.offen) } label: {
                        zeile("Wieder offen lassen", offenText, farbe: Farbe.loeschen) {
                            Image(systemName: "xmark")
                                .font(.system(size: 13, weight: .regular))
                                .foregroundStyle(Farbe.loeschen)
                                .frame(width: 32, height: 32)
                                .background(Farbe.loeschen.opacity(0.12), in: Circle())
                        } rechts: { EmptyView() }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 4)
        }
    }

    private func kandidatText(_ o: Ort, _ meter: Double?, _ z: PlanZiel) -> String {
        var t: [String] = []
        if let meter { t.append("\(Geo.text(meter)) zu \(z.name)") }
        if let pr = reise.unterkunftBuchung(o.id)?["pr"]?.text, !pr.isEmpty { t.append("\(pr) pro Nacht") }
        if o.breite == nil || o.laenge == nil { t.append("Lage fehlt") }
        if !t.isEmpty { return t.joined(separator: " · ") }
        return o.adresse ?? "Zur Auswahl gemerkt"
    }

    // MARK: Unterkünfte des Ziels (ohne Auswahl)

    @ViewBuilder private func unterkuenfte(_ z: PlanZiel) -> some View {
        let hier = reise.unterkuenfte(an: z)
        titel("Unterkünfte")
        if hier.isEmpty {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "info.circle").font(.system(size: 14)).foregroundStyle(Farbe.leise)
                Text(kannAendern ? "Noch keine Unterkunft. Tippe die Nächte an, für die du eine wählen möchtest." : "Noch keine Unterkunft.")
                    .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
            }
            .padding(.horizontal, 14)
            .padding(.top, 2)
        } else {
            block {
                ForEach(Array(hier.enumerated()), id: \.element.id) { i, h in
                    let n = max(0, Datum.naechte(h.von, h.bis))
                    let text = "\(Datum.naechteText(n)) · \(ZielNacht.kurz(h.von)) → \(ZielNacht.kurz(h.bis))" + (h.checkIn.map { " · Check-in \($0)" } ?? "")
                    Button {
                        aufenthaltOeffnen(h)
                    } label: {
                        zeile(h.name.isEmpty ? "Unterkunft" : h.name, text) { SymbolKreis(symbol: "bed.double.fill") } rechts: {
                            if kannAendern { pfeil }
                        }
                    }
                    .buttonStyle(.plain)
                    .allowsHitTesting(kannAendern)
                    .accessibilityIdentifier("unterkunft-aufenthalt-\(i)")
                    if i < hier.count - 1 { Divider().padding(.leading, 58) }
                }
            }
        }
    }

    private func aufenthaltOeffnen(_ h: Hotel) {
        unter = .aufenthalt(UnterkunftWahl(entwurf: UnterkunftEntwurf(hotel: h, buchung: reise.unterkunftBuchung(h.id)), neuerOrt: nil))
    }

    // MARK: Speichern

    private func aenderung(_ b: NachtBelegung, _ naechte: [String]) -> ReiseAenderung {
        .naechteBelegen(naechte: naechte, belegung: b, ziel: ziel?.gespeicherteId, idStamm: ReiseBearbeiten.neueId(""))
    }

    /// Gewählte Nächte neu belegen; die Auswahl ist danach leer, die Zeilen zeigen den neuen Stand
    private func belegen(_ b: NachtBelegung) {
        guard let modell, let r = modell.reise, !wahl.isEmpty else { return }
        let a = aenderung(b, wahl.sorted())
        if let f = ReiseBearbeiten.fehler(a, in: r.roh) { meldung = f; return }
        withAnimation(.smooth(duration: 0.25)) { wahl = [] }
        Task { meldung = await modell.aendern(a) }
    }

    /// Gesuchte Unterkunft wird erst Ort der Reise (Kategorie Unterkunft, am Ziel), dann bekommt sie die gewählten Nächte
    private func gesuchteWaehlen(_ t: OrtTreffer) {
        guard let modell, !wahl.isEmpty else { return }
        let naechte = wahl.sorted()
        let id = ReiseBearbeiten.neueId("w")
        var eintrag = t.placesEintrag
        eintrag["c"] = "hotel"
        if let zo = ziel?.gespeicherteId { eintrag["zo"] = zo }
        let anlegen = ReiseAenderung.ortAnlegen(id: id, eintrag: JSONWert(beliebig: eintrag), tag: nil)
        let belegen = aenderung(.kandidat(ort: id), naechte)
        withAnimation(.smooth(duration: 0.25)) { wahl = [] }
        Task {
            if let m = await modell.aendern(anlegen) { meldung = m; return }
            meldung = await modell.aendern(belegen)
        }
    }
}

/// Auswahlkreis rechts in einer Zeile: gewählt = Akzentfläche mit Haken (Designsprache „Auswahl: runder Kreis rechts“)
private struct NachtWahlKreis: View {
    let an: Bool
    var body: some View {
        Image(systemName: "checkmark")
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(an ? Farbe.aufAkzent : .clear)
            .frame(width: 26, height: 26)
            .akzentWahl(an, sonst: .clear, in: Circle())
            .overlay(Circle().strokeBorder(Farbe.leise.opacity(an ? 0 : 0.6), lineWidth: 1.25))
            .accessibilityHidden(true)
    }
}
