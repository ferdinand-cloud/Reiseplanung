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

    private var kannAendern: Bool { !beobachter && (modell?.kannAendern ?? false) }

    private var naechte: [Tag] { Array(reise.tage.dropLast()) }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if !naechte.isEmpty { leiste }
                gebucht
                if !beobachter { luecken }
                if !beobachter { kandidaten }
                if kannAendern {
                    Button { suche = standardZeitraum } label: { BeschrifteterKnopf(symbol: "magnifyingglass", text: "Unterkunft suchen") }
                        .buttonStyle(.plain)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 4)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(Farbe.grund)
        .navigationTitle("Unterkünfte")
        .navigationBarTitleDisplayMode(.inline)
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
        if let s = reise.planZiele.flatMap({ reise.nachtAbschnitte($0) }).first(where: { $0.unterkunft == nil }) { return (s.von, s.bis) }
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

    /// Jede Nacht ein Kreis in der Tagesfarbe; gebucht = gefüllt, frei = nur Rand
    private var leiste: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(reise.naechteGebucht) von \(reise.naechteGesamt) Nächten gebucht")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Farbe.text)
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(naechte) { t in
                        let frei = reise.unterkunft(nacht: t.schluessel) == nil
                        VStack(spacing: 4) {
                            Text("\(t.nummer)")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(frei ? Farbe.tag(t.nummer) : .white)
                                .frame(width: 30, height: 30)
                                .background(frei ? Color.clear : Farbe.tag(t.nummer), in: Circle())
                                .overlay(Circle().strokeBorder(Farbe.tag(t.nummer), lineWidth: 1.5))
                            Text(Datum.kurz(t.schluessel).split(separator: " ").first.map(String.init) ?? "")
                                .font(.system(size: 10.5)).foregroundStyle(Farbe.leise)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Nacht \(t.nummer), \(frei ? "frei" : "gebucht")")
                    }
                }
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
        }
        .padding(16)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    @ViewBuilder private var gebucht: some View {
        let hs = reise.hotels
        if !hs.isEmpty {
            VStack(spacing: 6) {
                InselTitel(text: "Gebucht")
                Insel {
                    ForEach(hs) { h in
                        Button {
                            blatt = UnterkunftWahl(entwurf: UnterkunftEntwurf(hotel: h, buchung: reise.unterkunftBuchung(h.id)), neuerOrt: nil)
                        } label: {
                            InselZeile(titel: h.name.isEmpty ? "Unterkunft" : h.name, unter: zeile(h), pfeil: kannAendern) {
                                SymbolKreis(symbol: "bed.double")
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(!kannAendern)
                        if h.id != hs.last?.id { InselLinie() }
                    }
                }
            }
        }
    }

    private func zeile(_ h: Hotel) -> String {
        var t = ["\(Datum.kurz(h.von)) – \(Datum.kurz(h.bis))", Datum.naechteText(max(0, Datum.naechte(h.von, h.bis)))]
        if let c = h.checkIn { t.append("Check-in \(c)") }
        if let c = h.checkOut { t.append("Check-out \(c)") }
        if let a = h.adresse { t.append(a) }
        return t.joined(separator: " · ")
    }

    @ViewBuilder private var luecken: some View {
        let fehlt = reise.planZiele.flatMap { reise.nachtAbschnitte($0) }.filter { $0.unterkunft == nil }
        if !fehlt.isEmpty {
            VStack(spacing: 6) {
                InselTitel(text: "Noch ohne Unterkunft")
                Insel {
                    ForEach(fehlt) { s in
                        Button {
                            if reise.unterkunftKandidaten.isEmpty { suche = (s.von, s.bis) } else { luecke = s }
                        } label: {
                            HStack(spacing: 0) {
                                InselZeile(titel: s.nachtText, unter: "\(Datum.kurz(s.von)) – \(Datum.kurz(s.bis))", pfeil: false) {
                                    Image(systemName: "bed.double")
                                        .font(.system(size: 13)).foregroundStyle(Farbe.leise)
                                        .frame(width: 32, height: 32)
                                        .overlay(Circle().strokeBorder(Farbe.leise.opacity(0.5), lineWidth: 1))
                                }
                                if kannAendern {
                                    Text("Suchen").font(.system(size: 14.5, weight: .medium)).foregroundStyle(Farbe.akzent).padding(.trailing, 16)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(!kannAendern)
                        if s.id != fehlt.last?.id { InselLinie() }
                    }
                }
            }
        }
    }

    @ViewBuilder private var kandidaten: some View {
        let k = reise.unterkunftKandidaten
        if !k.isEmpty {
            VStack(spacing: 6) {
                InselTitel(text: "Zur Auswahl gemerkt")
                Insel {
                    ForEach(k) { o in
                        Button {
                            let z = standardZeitraum
                            blatt = UnterkunftWahl(entwurf: entwurf(o, z.von, z.bis), neuerOrt: nil)
                        } label: {
                            InselZeile(titel: o.name, unter: zielName(o), pfeil: kannAendern) { SymbolKreis(symbol: "bed.double") }
                        }
                        .buttonStyle(.plain)
                        .disabled(!kannAendern)
                        if o.id != k.last?.id { InselLinie() }
                    }
                }
            }
        }
    }

    /// Ziel, zu dem der Kandidat gehört (`zo`), sonst das nächstgelegene
    private func zielName(_ o: Ort) -> String? {
        let ziele = reise.planZiele
        guard ziele.count > 1 else { return o.adresse }
        if let zo = o.roh["zo"]?.text, let z = ziele.first(where: { $0.gespeicherteId == zo }) { return z.name }
        guard let la = o.breite, let lo = o.laenge else { return o.adresse }
        let p = Lage(breite: la, laenge: lo)
        return ziele.compactMap { z in z.lage.map { (z.name, $0.entfernung(p)) } }.min { $0.1 < $1.1 }.map { "bei \($0.0)" }
    }
}

/// Unterkunft im Bereich von unten; `neuerOrt` = gesuchte Unterkunft, die erst als Ort angelegt wird
struct UnterkunftWahl: Identifiable {
    let id = UUID()
    let entwurf: UnterkunftEntwurf
    let neuerOrt: OrtTreffer?
}
