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
    let fertig: (String) -> Void

    @State private var adresse = ""
    @State private var arbeitet = false
    @State private var fehler: String?
    @State private var hotel: UnterkunftEntwurf?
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
            HStack(alignment: .top, spacing: 0) {
                let schreibt = reise != nil && modell.darfSchreiben
                if treffer.kategorie == "hotel", schreibt {
                    // Web poiStayOk: Hauptknopf „Unterkunft“ öffnet die Nächte-Wahl
                    knopf("bed.double", "Unterkunft", haupt: true) { hotelOeffnen() }
                } else if let t = tagDaten, schreibt {
                    knopf("plus", "Zur Planung", haupt: true) { Task { await anlegen(tag: t.schluessel) } }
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
            Spacer(minLength: 0)
        }
        .padding(20)
        .bereich(karteFrei: true)
        .task { if treffer.adresse.isEmpty { await adresseSuchen() } }
        .sheet(item: Binding(get: { hotel.map(TrefferHotel.init) }, set: { hotel = $0?.entwurf })) { w in
            if let r = reise {
                UnterkunftBlatt(reise: r, entwurf: w.entwurf) { e in Task { await hotelSpeichern(e) } }
            }
        }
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
                .foregroundStyle(haupt ? .white : Farbe.text)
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
    private func anlegen(tag: String?) async {
        guard let r = reise else { return }
        if let da = r.orte.values.first(where: { o in
            guard !o.istPlatzhalter, let l = Lage.aus(o.roh) else { return false }
            return l.entfernung(lage) < 120 && GemerktZiele.schluessel(o.name) == GemerktZiele.schluessel(treffer.name)
        }) {
            let wurzel = da.unterortVon ?? da.id
            fehler = r.tag(von: wurzel).map { "„\(da.name)“ ist schon am \(Datum.kurz($0)) eingeplant." } ?? "„\(da.name)“ ist schon gemerkt."
            return
        }
        arbeitet = true
        defer { arbeitet = false }
        let e = eintrag
        let a = ReiseAenderung.ortAnlegen(id: ReiseBearbeiten.neueId("w"), eintrag: e, tag: tag)
        if let f = await modell.aendern(a) {
            fehler = f
            return
        }
        fertig(tag != nil ? "„\(treffer.name)“ im Tagesplan" : "„\(treffer.name)“ gemerkt")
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
