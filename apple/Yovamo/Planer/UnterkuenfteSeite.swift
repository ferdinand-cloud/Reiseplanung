import SwiftUI
import YovamoKern

/// Unterkünfte der Reise (Vorbild Planer › Unterkünfte, `renderStay`): Nächte als Leiste (gebucht/frei),
/// gebuchte Unterkünfte mit Check-in/-out, fehlende Nächte und gemerkte Kandidaten. Nur lesen.
struct UnterkuenfteSeite: View {
    let reise: Reise
    let beobachter: Bool

    private var naechte: [Tag] { Array(reise.tage.dropLast()) }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if !naechte.isEmpty { leiste }
                gebucht
                if !beobachter { luecken }
                if !beobachter { kandidaten }
                NurLesenHinweis(text: "Unterkünfte einplanen und Buchungsdaten gehen vorerst in der Web-App.")
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(Farbe.grund)
        .navigationTitle("Unterkünfte")
        .navigationBarTitleDisplayMode(.inline)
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
                        InselZeile(titel: h.name.isEmpty ? "Unterkunft" : h.name, unter: zeile(h), pfeil: false) {
                            SymbolKreis(symbol: "bed.double")
                        }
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
                        InselZeile(titel: s.nachtText, unter: "\(Datum.kurz(s.von)) – \(Datum.kurz(s.bis))", pfeil: false) {
                            Image(systemName: "bed.double")
                                .font(.system(size: 13)).foregroundStyle(Farbe.leise)
                                .frame(width: 32, height: 32)
                                .overlay(Circle().strokeBorder(Farbe.leise.opacity(0.5), lineWidth: 1))
                        }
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
                        InselZeile(titel: o.name, unter: zielName(o), pfeil: false) { SymbolKreis(symbol: "bed.double") }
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
