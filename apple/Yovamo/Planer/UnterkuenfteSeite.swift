import SwiftUI
import YovamoKern

/// Unterkünfte der Reise (Vorbild Planer › Unterkünfte, `renderStay`): Nächte als Leiste (gebucht/frei),
/// gebuchte Unterkünfte mit Check-in/-out, fehlende Nächte und gemerkte Kandidaten.
/// Mitreisende: Kandidat oder Suche einplanen, Aufenthalt ändern/entfernen, fehlende Nächte antippen (`stayGapOpen`).
struct UnterkuenfteSeite: View {
    let reise: Reise
    let beobachter: Bool
    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @State private var blatt: UnterkunftWahl?
    @State private var luecke: NachtAbschnitt?
    @State private var suche: (von: String, bis: String)?
    @State private var wartend: UnterkunftWahl?
    @State private var meldung: String?
    @State private var frage: Rueckfrage?
    @Environment(\.openURL) private var oeffnen
    @Environment(\.reiseAufKarte) private var aufKarte

    private var kannAendern: Bool { !beobachter && (modell?.kannAendern ?? false) }

    private var naechte: [Tag] { Array(reise.tage.dropLast()) }

    var body: some View {
        ScrollView {
            // Aufbau wie Web `renderStay`: Nächte-Balken, Gebucht (mit Lücken dazwischen), Kandidaten je Ziel.
            // Vorschlag 3 (Ferdinand): Zeitraum im Untertitel, „+“ oben rechts in der Leiste statt eigener Zeile
            VStack(alignment: .leading, spacing: 12) {
                if !naechte.isEmpty { leiste.padding(.top, 6) }
                gebuchtUndLuecken
                if !beobachter { kandidaten }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .scrollGrundAus()
        .background(Farbe.grund)
        .navigationTitle("Unterkünfte")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) {
                VStack(spacing: 0) {
                    Text("Unterkünfte").font(.system(size: 16, weight: .semibold)).foregroundStyle(Farbe.text)
                    Text(untertitel).font(.system(size: 12)).foregroundStyle(Farbe.leise).lineLimit(1)
                }
                .accessibilityElement(children: .combine)
            }
            if kannAendern {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { suche = standardZeitraum } label: { Image(systemName: "plus") }
                        .tint(Farbe.text) // Web `.sy-add`: dunkles + im Kreis
                        .accessibilityLabel("Unterkunft suchen")
                }
            }
        }
        .speicherMeldung($meldung)
        .rueckfrage($frage, meldung: $meldung, modell: modell)
        .sheet(item: $blatt) { w in
            UnterkunftBlatt(reise: reise, entwurf: w.entwurf, entfernen: w.entwurf.hotelId.map { hid in
                { reiseAendern(.unterkunftEntfernen(id: hid, neueOrtId: ReiseBearbeiten.neueId("p")), modell, frage: $frage, meldung: $meldung) }
            }) { e in speichern(e, neuerOrt: w.neuerOrt) }
        }
        .sheet(isPresented: Binding(get: { suche != nil }, set: { if !$0 { suche = nil } }), onDismiss: {
            if let w = wartend { wartend = nil; blatt = w }
        }) {
            let z = suche ?? standardZeitraum
            OrtSucheAnsicht(titel: "Unterkunft suchen", umgebung: GemerktBlatt.umgebung(reise, z.von)) { t in
                let e = UnterkunftEntwurf(neueId: ReiseBearbeiten.neueId("h"), ort: ReiseBearbeiten.neueId("w"), name: t.name,
                                          breite: t.breite, laenge: t.laenge, adresse: t.adresse, von: z.von, bis: z.bis)
                wartend = UnterkunftWahl(entwurf: e, neuerOrt: t)   // öffnet nach dem Schließen der Suche
                suche = nil
            }
        }
        .confirmationDialog("Unterkunft für \(luecke?.nachtText ?? "")", isPresented: Binding(get: { luecke != nil }, set: { if !$0 { luecke = nil } }),
                            titleVisibility: .visible, presenting: luecke) { s in
            ForEach(reise.unterkunftKandidaten.prefix(6)) { o in
                Button(o.name.isEmpty ? "Unterkunft" : o.name) { blatt = UnterkunftWahl(entwurf: entwurf(o, s.von, s.bis), neuerOrt: nil) }
            }
            Button("Unterkunft suchen") { suche = (s.von, s.bis) }
            Button("Abbrechen", role: .cancel) {}
        }
    }

    /// erste Lücke, sonst die ganze Reise
    private var standardZeitraum: (von: String, bis: String) {
        if let s = reise.offeneNachtAbschnitte.first { return (s.von, s.bis) }
        return (reise.start, reise.ende)
    }

    private func entwurf(_ o: Ort, _ von: String, _ bis: String) -> UnterkunftEntwurf {
        var e = UnterkunftEntwurf(neueId: ReiseBearbeiten.neueId("h"), ort: o.id, name: o.name, breite: o.breite, laenge: o.laenge,
                                  adresse: o.adresse ?? "", von: von, bis: bis)
        e.preis = reise.unterkunftBuchung(o.id)?["pr"]?.text ?? ""
        return e
    }

    /// Gesuchte Unterkunft wird erst Ort der Reise (Kategorie Unterkunft, `stayPoiPlace`), dann eingeplant
    private func speichern(_ e: UnterkunftEntwurf, neuerOrt t: OrtTreffer?) {
        guard let modell else { return }
        guard let t, let id = e.ort else {
            reiseAendern(.unterkunftSpeichern(e), modell, frage: $frage, meldung: $meldung)
            return
        }
        var eintrag = t.placesEintrag
        eintrag["c"] = "hotel"
        let anlegen = ReiseAenderung.ortAnlegen(id: id, eintrag: JSONWert(beliebig: eintrag), tag: nil)
        Task {
            if let m = await modell.aendern(anlegen) { meldung = m; return }
            meldung = await modell.aendern(.unterkunftSpeichern(e))
        }
    }

    /// Web `bkUrl`: Suche bei Booking.com nach Name + Ort (letzter Teil der Adresse), mit Zeitraum und Personenzahl
    private func bookingLink(_ name: String, _ adresse: String?, _ z: (von: String, bis: String)) -> URL? {
        let n = name.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty else { return nil }
        let teile = (adresse ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let suche = ([n] + (teile.count > 1 ? [teile[teile.count - 1]] : [])).joined(separator: ", ")
        var c = URLComponents(string: "https://www.booking.com/searchresults.html")
        var q = [URLQueryItem(name: "ss", value: suche)]
        if !reise.istOption, Datum.naechte(z.von, z.bis) > 0 {
            q += [URLQueryItem(name: "checkin", value: z.von), URLQueryItem(name: "checkout", value: z.bis)]
        }
        let personen = max(1, modell?.personen.mitglieder.count ?? 1)
        q += [URLQueryItem(name: "group_adults", value: "\(personen)"), URLQueryItem(name: "no_rooms", value: "1"),
              URLQueryItem(name: "group_children", value: "0")]
        c?.queryItems = q
        return c?.url
    }

    private var untertitel: String {
        let zeit = reise.istOption ? "Termin noch offen" : (Zeitraum.text(start: reise.start, ende: reise.ende) ?? "")
        return zeit.isEmpty ? reise.name : "\(reise.name) · \(zeit)"
    }

    /// Nächte als Balken (Web `.sy-bar`): gebucht = Akzent, frei = schraffiert; Wochentag darunter; Zusammenfassung
    private var leiste: some View {
        let offen = reise.offeneNachtAbschnitte
        let offenText = offen.prefix(2).map { "\(Datum.kurz($0.von))–\(Datum.kurz($0.bis))" }.joined(separator: ", ")
        return VStack(spacing: 6) {
            HStack(alignment: .top, spacing: 3) {
                ForEach(naechte) { t in
                    let frei = reise.unterkunft(nacht: t.schluessel) == nil
                    VStack(spacing: 4) {
                        Group {
                            if frei { FreiBalken() }
                            else { RoundedRectangle(cornerRadius: 7, style: .continuous).fill(Farbe.akzent.opacity(0.85)) }
                        }
                        .frame(height: 24)
                        // viele Nächte: nur der erste Buchstabe, nie umbrechen (23 Nächte brachen „S|a“ und versetzten die
                        // Balken, Rundgang 21.12.2026)
                        let tag = Datum.kurz(t.schluessel).split(separator: " ").first.map(String.init) ?? ""
                        Text(naechte.count > 12 ? String(tag.prefix(1)) : tag)
                            .font(.system(size: 11)).foregroundStyle(Farbe.leise)
                            .lineLimit(1).minimumScaleFactor(0.7)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Nacht \(t.nummer), \(frei ? "frei" : "gebucht")")
                }
            }
            Text("\(reise.naechteGebucht) von \(reise.naechteGesamt) Nächten gebucht" + (offen.isEmpty || beobachter ? "" : " · \(offenText) noch offen"))
                .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                .frame(maxWidth: .infinity, alignment: .center)
                .multilineTextAlignment(.center)
        }
    }

    /// Gebuchte Unterkünfte in Zeitfolge, fehlende Nächte als gestrichelte Karte dazwischen
    @ViewBuilder private var gebuchtUndLuecken: some View {
        let hs = reise.hotels.sorted { $0.von < $1.von }
        let fehlt = beobachter ? [] : reise.offeneNachtAbschnitte
        if !hs.isEmpty || !fehlt.isEmpty {
            Ueberschrift(text: "Gebucht")
            let eintraege: [(String, Hotel?, NachtAbschnitt?)] = (hs.map { ($0.von, $0, nil) } + fehlt.map { ($0.von, nil, $0) }).sorted { $0.0 < $1.0 }
            ForEach(Array(eintraege.enumerated()), id: \.offset) { _, e in
                if let h = e.1 { hotelKarte(h) } else if let l = e.2 { lueckeKarte(l) }
            }
        }
    }

    private func hotelKarte(_ h: Hotel) -> some View {
        let url = reise.unterkunftBuchung(h.id)?["url"]?.text.flatMap { URL(string: $0) }
        return HStack(spacing: 8) {
            Button {
                blatt = UnterkunftWahl(entwurf: UnterkunftEntwurf(hotel: h, buchung: reise.unterkunftBuchung(h.id)), neuerOrt: nil)
            } label: {
                HStack(spacing: 10) {
                    Quadrat(symbol: "bed.double", farbe: Farbe.akzent.opacity(0.85))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(h.name.isEmpty ? "Unterkunft" : h.name).font(.system(size: 16.5, weight: .semibold)).foregroundStyle(Farbe.text)
                        Text("\(Datum.kurz(h.von)) – \(Datum.kurz(h.bis)) · \(Datum.naechteText(max(0, Datum.naechte(h.von, h.bis))))")
                            .font(.system(size: 14)).foregroundStyle(Farbe.leise)
                            .lineLimit(1).minimumScaleFactor(0.8) // Web: eine Zeile
                        let ci = [h.checkIn.map { "Check-in \($0)" }, h.checkOut.map { "Check-out \($0)" }].compactMap { $0 }
                        if !ci.isEmpty { Text(ci.joined(separator: " · ")).font(.system(size: 14)).foregroundStyle(Farbe.leise).lineLimit(1).minimumScaleFactor(0.8) }
                    }
                    .layoutPriority(1)
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!kannAendern)
            if let url { kreisKnopf("arrow.up.right.square", "Link öffnen") { oeffnen(url) } }
            else if let b = bookingLink(h.name, h.adresse, (h.von, h.bis)) {
                kreisKnopf("arrow.up.right.square", "Bei Booking.com ansehen") { oeffnen(b) }
            }
            if let l = h.lage { kreisKnopf("map", "Auf der Karte zeigen") { karte(h.name, l, tag: h.von) } }
        }
        .padding(.horizontal, 11).padding(.vertical, 14) // Web `.sy-card`: schmaler Rand, damit Zeitraum und Check-in/-out ganz passen
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func lueckeKarte(_ s: NachtAbschnitt) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(Datum.kurz(s.von)) → \(Datum.kurz(s.bis)): noch keine Unterkunft")
                    .font(.system(size: 15.5)).foregroundStyle(Farbe.leise)
                Text(Datum.naechteText(s.naechte)).font(.system(size: 13)).foregroundStyle(Farbe.leise)
            }
            Spacer(minLength: 6)
            if kannAendern {
                Button {
                    if reise.unterkunftKandidaten.isEmpty { suche = (s.von, s.bis) } else { luecke = s }
                } label: {
                    Text("Wählen").font(.system(size: 15, weight: .semibold)).foregroundStyle(Farbe.text)
                        .padding(.horizontal, 16).frame(height: 34)
                        .background(Farbe.feld, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Farbe.leise.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
    }

    /// Kandidaten je Ziel (Web: Überschrift „Kandidaten“, darunter Zielname, Karte mit Entfernung, Link und „Einplanen“)
    @ViewBuilder private var kandidaten: some View {
        let k = reise.unterkunftKandidaten
        if !k.isEmpty {
            Ueberschrift(text: "Kandidaten")
            let gruppen = Dictionary(grouping: k) { zielBezug($0)?.name ?? "" }
            ForEach(gruppen.keys.sorted(), id: \.self) { g in
                if !g.isEmpty {
                    Text(g).font(.system(size: 15, weight: .semibold)).foregroundStyle(Farbe.text).padding(.leading, 4).padding(.top, 2)
                }
                ForEach(gruppen[g] ?? []) { o in kandidatKarte(o) }
            }
        }
    }

    private func kandidatKarte(_ o: Ort) -> some View {
        let url = reise.unterkunftBuchung(o.id)?["url"]?.text.flatMap { URL(string: $0) }
        let bezug = zielBezug(o)
        return HStack(spacing: 12) {
            Quadrat(symbol: "bed.double", farbe: Farbe.leise.opacity(0.75))
            VStack(alignment: .leading, spacing: 2) {
                Text(o.name.isEmpty ? "Unterkunft" : o.name).font(.system(size: 16.5, weight: .semibold)).foregroundStyle(Farbe.text)
                if let b = bezug, let m = b.meter {
                    Text("\(Geo.text(m)) zu \(b.name)").font(.system(size: 14)).foregroundStyle(Farbe.leise)
                } else if let a = o.adresse {
                    Text(a).font(.system(size: 14)).foregroundStyle(Farbe.leise).lineLimit(1)
                }
            }
            Spacer(minLength: 4)
            if let url { kreisKnopf("arrow.up.right.square", "Link öffnen") { oeffnen(url) } }
            else if let b = bookingLink(o.name, o.adresse, standardZeitraum) {
                kreisKnopf("arrow.up.right.square", "Bei Booking.com ansehen") { oeffnen(b) }
            }
            if kannAendern {
                Button {
                    let z = standardZeitraum
                    blatt = UnterkunftWahl(entwurf: entwurf(o, z.von, z.bis), neuerOrt: nil)
                } label: {
                    // nie kürzen (SE zeigte „Einpla…“, Rundgang 21.12.2026): der Name links weicht
                    Text("Einplanen").font(.system(size: 15, weight: .semibold)).foregroundStyle(Farbe.aufAkzent)
                        .lineLimit(1).fixedSize()
                        .padding(.horizontal, 16).frame(height: 34)
                        .akzentFlaeche(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func kreisKnopf(_ symbol: String, _ text: String, _ aktion: @escaping () -> Void) -> some View {
        Button(action: aktion) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(Farbe.text)
                .frame(width: 40, height: 40)
                .background(Farbe.feld, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(text)
    }

    /// Web `stayshow`: in der App-Karte zeigen (Reise am ersten Tag der Unterkunft); ohne Karte (Vorschau) Apple Karten
    private func karte(_ name: String, _ l: Lage, tag: String? = nil) {
        if let aufKarte {
            let k = tag.flatMap { t in reise.tage.first { $0.schluessel >= t }?.schluessel }
            aufKarte(reise.id, k)
            return
        }
        let q = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        if let u = URL(string: "maps://?q=\(q)&ll=\(l.breite),\(l.laenge)") { oeffnen(u) }
    }

    /// Ziel, zu dem der Kandidat gehört (`zo`, sonst das nächstgelegene), mit Entfernung
    private func zielBezug(_ o: Ort) -> (name: String, meter: Double?)? {
        let ziele = reise.planZiele
        guard !ziele.isEmpty else { return nil }
        let p = o.breite.flatMap { la in o.laenge.map { Lage(breite: la, laenge: $0) } }
        if let zo = o.roh["zo"]?.text, let z = ziele.first(where: { $0.gespeicherteId == zo }) {
            return (z.name, p.flatMap { pp in z.lage.map { $0.entfernung(pp) } })
        }
        guard let p else { return ziele.count == 1 ? (ziele[0].name, nil) : nil }
        return ziele.compactMap { z in z.lage.map { (z.name, Optional($0.entfernung(p))) } }.min { ($0.1 ?? 0) < ($1.1 ?? 0) }
    }

}

/// Unterkunft im Bereich von unten; `neuerOrt` = gesuchte Unterkunft, die erst als Ort angelegt wird
struct UnterkunftWahl: Identifiable {
    let id = UUID()
    let entwurf: UnterkunftEntwurf
    let neuerOrt: OrtTreffer?
}

/// Großbuchstaben-Überschrift wie Web `.sy-h` („GEBUCHT“, „KANDIDATEN“)
private struct Ueberschrift: View {
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 13, weight: .semibold))
            .tracking(0.6)
            .foregroundStyle(Farbe.leise)
            .padding(.leading, 4)
            .padding(.top, 8)
    }
}

/// Abgerundetes Quadrat mit weißem Symbol (Unterkunft-Karten)
private struct Quadrat: View {
    let symbol: String
    let farbe: Color
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 16, weight: .regular))
            .foregroundStyle(.white)
            .frame(width: 36, height: 36)
            .background(farbe, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// Freie Nacht: grau mit schrägen Streifen (Web: schraffiert)
private struct FreiBalken: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 7, style: .continuous)
            .fill(Color(uiColor: .systemGray5))
            .overlay {
                GeometryReader { g in
                    HStack(spacing: 6) {
                        ForEach(0..<(Int(g.size.width / 9) + 8), id: \.self) { _ in
                            Rectangle().fill(Color(uiColor: .systemGray4)).frame(width: 3)
                        }
                    }
                    .frame(height: g.size.height * 4)
                    .rotationEffect(.degrees(40))
                    .offset(x: -g.size.height * 1.5, y: -g.size.height * 1.5)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
    }
}
