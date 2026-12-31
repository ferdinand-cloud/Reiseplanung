import SwiftUI
import MapKit
import YovamoKern

/// Ortskarte für einen Ort der Grundkarte (Café, Lokal, Sehenswertes …) oder einen Suchtreffer – Web poiCard (14-wege-orte.js):
/// Kopf mit Kategorie und Adresse, darunter runde Knöpfe **Zur Planung** (mit gewähltem Tag) · **Merken** · **Route** · **Mehr**.
/// Merken: nahe der Reise in deren Gemerkt-Liste, weit weg oder ohne Reise in die Ziele (Web poiadd/poimerk, 60 km).
struct OrtTrefferBlatt: View {
    let treffer: OrtTreffer
    let modell: ReiseModell
    /// gewählter Tag der Karte (nil = alle Tage)
    let tag: String?
    /// nächste gezeichnete Station (Web stationLine); nil für Beobachter oder ohne ÖPNV im Bild
    var station: (Haltestelle, Double)? = nil
    let fertig: (String) -> Void
    /// Ziel zeigen (Web zopen), wenn der Ort schon in einem Ziel gemerkt ist
    var zielOeffnen: ((String) -> Void)? = nil

    @State private var adresse = ""
    @State private var arbeitet = false
    @State private var fehler: String?
    @State private var hotel: UnterkunftEntwurf?
    @State private var hoehe: CGFloat = 250
    /// „Zur Planung“: Ort noch nicht angelegt, Frage Tag/Stelle wie Web planAsk (EinplanenBlatt des Planers)
    @State private var einplanen: Ort?
    @Environment(\.dismiss) private var schliessen

    private var reise: Reise? { modell.reise }
    private var tagDaten: Tag? { tag.flatMap { k in reise?.tage.first { $0.schluessel == k } } }
    private var lage: Lage { Lage(breite: treffer.breite, laenge: treffer.laenge) }

    /// Web far: ohne Reise oder > 60 km von der Mitte der Reiseziele
    private var weit: Bool {
        let z = (reise?.ziele ?? []).compactMap { z -> Lage? in
            guard let la = z.breite, let lo = z.laenge else { return nil }
            return Lage(breite: la, laenge: lo)
        }
        guard !z.isEmpty else { return true }
        let mitte = Lage(breite: z.map(\.breite).reduce(0, +) / Double(z.count), laenge: z.map(\.laenge).reduce(0, +) / Double(z.count))
        return mitte.entfernung(lage) > 60_000
    }

    /// Web zFind: Ziel, in dem dieser Ort schon gemerkt ist (gleicher Ort = unter 120 m, gleicher Namenskern)
    private var gemerktIn: Reise? {
        let q = JSONWert(beliebig: treffer.placesEintrag)
        return ZieleModell.shared.ziele.first { z in z.orte.values.contains { GemerktZiele.gleich($0.roh, q) } }
    }

    private var eintrag: JSONWert {
        var e = treffer.placesEintrag
        if treffer.adresse.isEmpty && !adresse.isEmpty { e["addr"] = String(adresse.prefix(120)) }
        e["note"] = ""
        return JSONWert(beliebig: e)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            BereichKopf(titel: treffer.name, untertitel: [Kategorie.name(treffer.kategorie), treffer.adresse.isEmpty ? adresse : treffer.adresse]
                .filter { !$0.isEmpty }.joined(separator: " · "))
            // Web poiCard: Freunde/Öffentlich (rvChips) und Öffnungszeiten/Webseite wie die Ortskarte (Abgleich 16.12.)
            if let r = reise {
                OrtEmpfehlungenInsel(reise: r, name: treffer.name, breite: treffer.breite, laenge: treffer.laenge, ich: modell.ich)
            }
            OrtInfosInsel(name: treffer.name, lage: lage, tag: tag, uhrzeit: nil)
            if let s = station { StationZeile(h: s.0, meter: s.1) }
            // Web zgem: schon in einem Ziel gemerkt → Kapsel „Gemerkt in „Ziel““, Tipp zeigt das Ziel
            if let z = gemerktIn {
                Button { zielOeffnen?(z.id) } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "bookmark.fill").font(.system(size: 12))
                        Text("Gemerkt in „\(z.name)“").font(.system(size: 13.5, weight: .medium)).lineLimit(1)
                    }
                    .foregroundStyle(Farbe.text)
                    .padding(.horizontal, 12).frame(height: 32)
                    .background(Farbe.feld, in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(zielOeffnen == nil)
            }
            HStack(alignment: .top, spacing: 0) {
                let schreibt = reise != nil && modell.darfSchreiben
                if treffer.kategorie == "hotel", schreibt {
                    // Web poiStayOk: Hauptknopf „Unterkunft“ öffnet die Nächte-Wahl
                    knopf("bed.double", "Unterkunft", haupt: true) { hotelOeffnen() }
                } else if let t = tagDaten, schreibt {
                    knopf("plus", "Zur Planung", haupt: true) { _ = t; planungFragen() }
                }
                if weit || !schreibt {
                    MerkenKnopf(ort: eintrag) { inhalt("bookmark", "Merken", haupt: false) }
                        .buttonStyle(.plain).frame(maxWidth: .infinity)
                } else {
                    knopf("bookmark", "Merken", haupt: tagDaten == nil) { Task { await anlegen(tag: nil) } }
                }
                knopf("location", "Route", haupt: false) {
                    NavigationModell.shared.vorschau(.init(id: treffer.id, name: treffer.name, lage: Lage(breite: treffer.breite, laenge: treffer.laenge)))
                }
                Menu {
                    if !weit && schreibt {
                        MerkenKnopf(ort: eintrag) { Label("Fürs nächste Mal merken", systemImage: "bookmark") }
                    }
                    if let u = googleLink {
                        Link(destination: u) { Label("In Google Maps öffnen", systemImage: "arrow.up.right.square") }
                    }
                } label: { inhalt("ellipsis", "Mehr", haupt: false) }
                .frame(maxWidth: .infinity)
            }
            .disabled(arbeitet)
            if let fehler {
                Text(fehler).font(.footnote).foregroundStyle(Farbe.loeschen)
            }
        }
        .padding(20)
        .fixedSize(horizontal: false, vertical: true)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { h in
            withAnimation(Bewegung.bereich) { hoehe = max(200, ceil(h)) }
        }
        .frame(maxHeight: .infinity, alignment: .top)
        // Höhe nach Inhalt wie Web poiCard (Freunde, Öffnungszeiten, ÖPNV kommen nach und nach dazu)
        .presentationDetents([.height(hoehe), .large])
        .blattGrund()
        .presentationDragIndicator(.visible)
        .presentationBackgroundInteraction(.enabled(upThrough: .height(hoehe)))
        .presentationContentInteraction(.resizes)   // wie alle Bereiche: Wischen ändert erst die Höhe (Ferdinand 18.12.2026)
        .blattObenMelden()
        .task { if treffer.adresse.isEmpty { await adresseSuchen() } }
        // Ziele für „Gemerkt in …“ (ein Horcher für die ganze App, startet nur einmal)
        .task { ZieleModell.shared.starten(uid: modell.ich) }
        .sheet(item: $einplanen) { o in
            if let r = reise {
                EinplanenBlatt(reise: r, ort: o, start: tag,
                               ende: { k in Task { await anlegen(tag: k, id: o.id) } },
                               dazwischen: { k, i in Task { await anlegen(tag: k, id: o.id, stelle: i) } },
                               alternative: { p in Task { await anlegen(tag: nil, id: o.id, alternativeFuer: p) } })
            }
        }
        .sheet(item: Binding(get: { hotel.map(TrefferHotel.init) }, set: { hotel = $0?.entwurf })) { w in
            if let r = reise {
                UnterkunftBlatt(reise: r, entwurf: w.entwurf) { e in Task { await hotelSpeichern(e) } }
            }
        }
    }

    /// Web fmtDist: unter 1 km in 10-m-Schritten, sonst km mit einer Stelle
    static func entfernung(_ m: Double) -> String {
        Einheiten.meilen ? Einheiten.meilenText(m) : m < 1000 ? "\(Int((m / 10).rounded()) * 10) m" : String(format: "%.1f km", m / 1000).replacingOccurrences(of: ".", with: ",")
    }

    /// Link „In Google Maps öffnen“ (Entscheidung E5: nur Link, keine Google-Inhalte)
    private var googleLink: URL? {
        var k = URLComponents(string: "https://www.google.com/maps/search/")
        k?.queryItems = [.init(name: "api", value: "1"), .init(name: "query", value: "\(treffer.name) \(treffer.breite),\(treffer.laenge)")]
        return k?.url
    }

    private func knopf(_ s: String, _ t: String, haupt: Bool, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { inhalt(s, t, haupt: haupt) }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity)
    }

    private func inhalt(_ s: String, _ t: String, haupt: Bool) -> some View {
        VStack(spacing: 6) {
            Image(systemName: s).fein(19)
                .foregroundStyle(haupt ? Farbe.aufAkzent : Farbe.text)
                .frame(width: 50, height: 50)
                .background(haupt ? AnyShapeStyle(Farbe.akzent) : AnyShapeStyle(Color(uiColor: .secondarySystemGroupedBackground)), in: Circle())
            Text(t).font(.footnote).foregroundStyle(Farbe.text).lineLimit(1)
        }
    }

    private func adresseSuchen() async {
        let p = try? await CLGeocoder().reverseGeocodeLocation(CLLocation(latitude: treffer.breite, longitude: treffer.laenge),
                                                               preferredLocale: Locale(identifier: "de_DE")).first
        guard let p else { return }
        let strasse = [p.thoroughfare, p.subThoroughfare].compactMap { $0 }.joined(separator: " ")
        adresse = [strasse, p.locality ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
    }

    /// Web planpick/poiadd: als Ort der Reise anlegen, am Tag oder gemerkt; schon vorhanden → Hinweis statt doppelt
    /// Schon in der Reise (gleicher Name, < 120 m)? Dann Hinweis statt doppelt anlegen
    private func schonDa() -> Bool {
        guard let r = reise else { return true }
        guard let da = r.orte.values.first(where: { o in
            guard !o.istPlatzhalter, let l = Lage.aus(o.roh) else { return false }
            return l.entfernung(lage) < 120 && GemerktZiele.schluessel(o.name) == GemerktZiele.schluessel(treffer.name)
        }) else { return false }
        let wurzel = da.unterortVon ?? da.id
        fehler = r.tag(von: wurzel).map { "„\(da.name)“ ist schon am \(Datum.kurz($0)) eingeplant." } ?? "„\(da.name)“ ist schon gemerkt."
        return true
    }

    private func planungFragen() {
        guard !schonDa() else { return }
        einplanen = Ort(id: ReiseBearbeiten.neueId("w"), roh: eintrag)
    }

    /// Ort anlegen; mit Tag am Ende des Tages, mit `stelle` an diese Stelle (Web planIns), mit `alternativeFuer` als Alternative
    /// eines Platzhalters (Web planalt)
    private func anlegen(tag: String?, id: String? = nil, stelle: Int? = nil, alternativeFuer: String? = nil) async {
        if id == nil, schonDa() { return }
        arbeitet = true
        defer { arbeitet = false }
        let neu = id ?? ReiseBearbeiten.neueId("w")
        if let f = await modell.aendern(.ortAnlegen(id: neu, eintrag: eintrag, tag: tag)) {
            fehler = f
            return
        }
        if let tag, let stelle {
            var l = modell.reise?.roh["order"]?[tag]?.textListe ?? []
            if let alt = l.firstIndex(of: neu) {
                l.remove(at: alt)
                l.insert(neu, at: min(stelle, l.count))
                if let f = await modell.aendern(.reihenfolge(tag: tag, ids: l)) { fehler = f; return }
            }
        }
        if let p = alternativeFuer {
            if let f = await modell.aendern(.platzhalterAlternative(platzhalter: p, ort: neu)) { fehler = f; return }
            fertig("„\(treffer.name)“ als Alternative")
        } else {
            fertig(tag != nil ? "„\(treffer.name)“ im Tagesplan" : "„\(treffer.name)“ gemerkt")
        }
        schliessen()
    }

    private func hotelOeffnen() {
        guard let r = reise else { return }
        let z = r.planZiele.flatMap { r.nachtAbschnitte($0) }.first { $0.unterkunft == nil }.map { ($0.von, $0.bis) } ?? (r.start, r.ende)
        hotel = UnterkunftEntwurf(neueId: ReiseBearbeiten.neueId("h"), ort: ReiseBearbeiten.neueId("w"), name: treffer.name,
                                  breite: treffer.breite, laenge: treffer.laenge,
                                  adresse: treffer.adresse.isEmpty ? adresse : treffer.adresse, von: z.0, bis: z.1)
    }

    private func hotelSpeichern(_ e: UnterkunftEntwurf) async {
        guard let id = e.ort else { return }
        let ort = eintrag
        if let f = await modell.aendernMit({ roh in
            ReiseAenderung.unterkunftSpeichern(e).anwenden(auf: ReiseAenderung.ortAnlegen(id: id, eintrag: ort, tag: nil).anwenden(auf: roh))
        }) {
            fehler = f
            return
        }
        fertig("„\(e.name)“ als Unterkunft übernommen")
        hotel = nil
        schliessen()
    }
}

private struct TrefferHotel: Identifiable {
    let entwurf: UnterkunftEntwurf
    var id: String { entwurf.neueId }
}

/// ÖPNV-Zeile wie Web stationLine (zu): Symbol, „ÖPNV · Station · 320 m“, Linien in ihrer Farbe, „Hinlaufen“
struct StationZeile: View {
    let h: Haltestelle
    let meter: Double
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: h.art == "Anleger" ? "ferry" : "tram.fill")
                .font(.system(size: 13)).foregroundStyle(Farbe.leise)
                .frame(width: 28, height: 28).background(Farbe.feld, in: Circle())
            VStack(alignment: .leading, spacing: 4) {
                Text("\(Text("ÖPNV").bold()) · \(h.name) · \(OrtTrefferBlatt.entfernung(meter))")
                    .font(.system(size: 14.5)).foregroundStyle(Farbe.text).lineLimit(1)
                if !h.linien.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(h.linien.prefix(6), id: \.name) { l in
                            Text(l.name)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(HaltestelleBlatt.hell(l.farbe) ? Color.black : Color.white)
                                .padding(.horizontal, 5).frame(minWidth: 20, minHeight: 18)
                                .background(HaltestelleBlatt.farbe(l.farbe), in: RoundedRectangle(cornerRadius: 4))
                        }
                    }
                }
            }
            Spacer(minLength: 4)
            Button("Hinlaufen") {
                NavigationModell.shared.vorschau(.init(id: "st|\(h.name)", name: h.name, lage: Lage(breite: h.breite, laenge: h.laenge)), art: .zuFuss)
            }
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(Farbe.akzent)
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12).padding(.vertical, 9)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}

extension OrtTrefferBlatt {
    /// Tipp auf „Gemerkt in …“ (Web zopen)
    func zielOeffnen(_ a: @escaping (String) -> Void) -> OrtTrefferBlatt {
        var k = self
        k.zielOeffnen = a
        return k
    }
}
