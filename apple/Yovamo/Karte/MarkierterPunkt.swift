import SwiftUI
import PhotosUI
import CoreLocation
import YovamoKern

/// Lange gehaltene Stelle der Karte (Web lpPt)
struct MarkierterPunkt: Identifiable, Equatable {
    let breite: Double
    let laenge: Double
    var id: String { "\(breite)|\(laenge)" }
}

/// „Markierter Punkt“ wie Web lpRender (10-karte.js): Adresse, darunter die Übernahmen
/// Zum Tagesplan … hinzufügen · Merken · Als Fotospot – Fotos hinzufügen · Als Hotel übernehmen.
/// Beobachter sehen nur den Hinweis. × schließt, die Nadel verschwindet mit dem Bereich.
struct MarkierterPunktBlatt: View {
    let punkt: MarkierterPunkt
    let modell: ReiseModell
    /// gewählter Tag der Karte (nil = alle Tage)
    let tag: String?
    /// Reise in der Ansicht (Unterwegs, Web finRO): nichts übernehmen, Hinweis aufs Planen
    var nurAnsicht = false
    let fertig: (FotoFortschritt) -> Void

    @State private var name: String?
    @State private var adresse = ""
    @State private var sucht = true
    /// Ohne Netz (Web lpPt.off): „Offline – Adresse folgt mit Internet“
    @State private var offline = false
    @State private var arbeitet = false
    @State private var fehler: String?
    @State private var fotosWaehlen = false
    @State private var auswahl: [PhotosPickerItem] = []
    @State private var hotel: UnterkunftEntwurf?
    @Environment(\.dismiss) private var schliessen

    private var reise: Reise? { modell.reise }
    private var tagDaten: Tag? { tag.flatMap { k in reise?.tage.first { $0.schluessel == k } } }
    private var titel: String { name ?? (adresse.isEmpty ? (offline ? "Offline – Adresse folgt mit Internet" : "Unbenannter Ort") : adresse) }

    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: "Markierter Punkt")
            List {
                Section {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(sucht ? "Adresse wird gesucht …" : titel)
                            .font(.headline)
                            .foregroundStyle(Farbe.text)
                        Text(([adresse != titel ? adresse : ""].filter { !$0.isEmpty }
                              + [String(format: "%.5f, %.5f", punkt.breite, punkt.laenge)]).joined(separator: " · "))
                            .font(.footnote)
                            .foregroundStyle(Farbe.leise)
                    }
                }
                if reise == nil {
                    // Web lpRender ohne Reise: nur „Für später merken“ (merken → passendes oder neues Ziel)
                    Section { spaeterMerken }
                } else if !modell.darfSchreiben {
                    Section { Text("Als Beobachter kannst du nichts übernehmen.").foregroundStyle(Farbe.leise) }
                } else if nurAnsicht {
                    Section { Text("Ansicht: Zum Übernehmen erst oben auf den Stift (Planen) tippen.").foregroundStyle(Farbe.leise) }
                } else {
                    Section {
                        if let t = tagDaten {
                            aktion("Zum Tagesplan Tag \(t.nummer) hinzufügen", "calendar.badge.plus") { Task { await anlegen(tag: t.schluessel) } }
                        }
                        // Web lpvia (viaAt): Wegpunkt in die Etappe mit dem kleinsten Umweg
                        if let t = tagDaten, let r = reise, r.kartenWege(tag: t.schluessel, beobachter: false).isEmpty == false {
                            aktion("Als Wegpunkt für die Gehroute", "point.topleft.down.to.point.bottomright.curvepath") {
                                Task { await alsWegpunkt(tag: t.schluessel) }
                            }
                        }
                        aktion("Merken", "bookmark") { Task { await anlegen(tag: nil) } }
                        aktion("Als Fotospot – Fotos hinzufügen", "camera") { fotosWaehlen = true }
                        aktion("Als Hotel übernehmen", "bed.double") { hotelOeffnen() }
                        spaeterMerken
                    }
                }
                if let fehler {
                    Section { Text(fehler).font(.footnote).foregroundStyle(Farbe.loeschen) }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .disabled(arbeitet)
        }
        .background(Farbe.grund)
        .bereich(karteFrei: true)
        .task { await adresseSuchen() }
        .photosPicker(isPresented: $fotosWaehlen, selection: $auswahl, matching: .images)
        .onChange(of: auswahl) { _, neu in
            guard !neu.isEmpty else { return }
            let items = neu
            auswahl = []
            Task { await fotospot(items) }
        }
        .sheet(item: Binding(get: { hotel.map(HotelWahl.init) }, set: { hotel = $0?.entwurf })) { w in
            if let r = reise {
                UnterkunftBlatt(reise: r, entwurf: w.entwurf) { e in Task { await hotelSpeichern(e) } }
            }
        }
    }

    /// Web lpmerk: in die Ziele merken (fürs nächste Mal), unabhängig von der gewählten Reise
    private var spaeterMerken: some View {
        MerkenKnopf(ort: .objekt(["n": .text(ortName), "c": .text("sight"), "addr": .text(String(adresse.prefix(120))),
                                  "la": .zahl((punkt.breite * 1e6).rounded() / 1e6), "lo": .zahl((punkt.laenge * 1e6).rounded() / 1e6)])) {
            Label("Für später merken", systemImage: "bookmark").foregroundStyle(Farbe.text)
        }
        .disabled(sucht)
    }

    private func aktion(_ t: String, _ s: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Label(t, systemImage: s).foregroundStyle(Farbe.text)
        }
    }

    // MARK: Abläufe

    private func adresseSuchen() async {
        defer { sucht = false }
        let p: CLPlacemark?
        do {
            p = try await CLGeocoder().reverseGeocodeLocation(CLLocation(latitude: punkt.breite, longitude: punkt.laenge),
                                                              preferredLocale: Locale(identifier: "de_DE")).first
        } catch {
            offline = (error as? CLError)?.code == .network
            return
        }
        guard let p else { return }
        let strasse = [p.thoroughfare, p.subThoroughfare].compactMap { $0 }.joined(separator: " ")
        adresse = [strasse, p.locality ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
        // Name nur, wenn er mehr ist als die Straße (Apple liefert sonst „Straße Nr.“ als Name)
        if let n = p.name, !n.isEmpty, n != strasse, p.areasOfInterest?.contains(n) == true || p.thoroughfare == nil { name = n }
    }

    private var ortName: String { String((name ?? (adresse.isEmpty ? "Markierter Ort" : adresse)).prefix(80)) }

    private func eintrag(kategorie: String) -> JSONWert {
        .objekt(["own": .zahl(1), "n": .text(ortName), "c": .text(kategorie), "note": .text(""),
                 "addr": .text(String(adresse.prefix(120))),
                 "la": .zahl((punkt.breite * 1e6).rounded() / 1e6), "lo": .zahl((punkt.laenge * 1e6).rounded() / 1e6)])
    }

    /// Web lpToDay / Merken: eigener Ort (own), Kategorie Sehenswertes
    private func anlegen(tag: String?) async {
        arbeitet = true
        defer { arbeitet = false }
        let id = ReiseBearbeiten.neueId("w")
        let e = eintrag(kategorie: "sight")
        if let f = await modell.aendernMit({ ReiseAenderung.ortAnlegen(id: id, eintrag: e, tag: tag).anwenden(auf: $0) }) {
            fehler = f
            return
        }
        fertig(FotoFortschritt(text: tag != nil ? "„\(ortName)“ im Tagesplan" : "„\(ortName)“ gemerkt", fertig: true))
        schliessen()
    }

    private func alsWegpunkt(tag: String) async {
        let q = Lage(breite: punkt.breite, laenge: punkt.laenge)
        guard let r = reise, let w = r.besteEtappe(fuer: q, tag: tag), let a = WegVorschlaege.pfad(w).first, let b = WegVorschlaege.pfad(w).last else {
            fehler = "Kein passender Weg an diesem Tag gefunden."
            return
        }
        arbeitet = true
        defer { arbeitet = false }
        let neu = Reise.wegpunktEinfuegen(q, in: w.wegpunkte, von: a, nach: b)
        if let f = await modell.aendern(.wegpunkte(tag: tag, nach: w.nach.id, punkte: neu)) { fehler = f; return }
        fertig(FotoFortschritt(text: "Wegpunkt zwischen „\(w.von.name.isEmpty ? "Hotel" : w.von.name)“ und „\(w.nach.name.isEmpty ? "Hotel" : w.nach.name)“ gesetzt", fertig: true))
        schliessen()
    }

    /// Web lpphoto: Fotos an genau diese Stelle (nicht nach Aufnahmeort)
    private func fotospot(_ items: [PhotosPickerItem]) async {
        arbeitet = true
        defer { arbeitet = false }
        let dateien = await FotoFortschritt.lesen(items)
        guard !dateien.isEmpty else { fehler = FotoHochladen.Fehler.nichtLesbar.errorDescription; return }
        do {
            _ = try await FotoHochladen.alsFotospots(modell, dateien: dateien, mitMetadaten: false,
                                                     standort: CLLocation(latitude: punkt.breite, longitude: punkt.laenge))
            fertig(FotoFortschritt(text: "Fotospot angelegt", fertig: true))
            schliessen()
        } catch {
            fehler = (error as? LocalizedError)?.errorDescription ?? "Fotos nicht gespeichert."
        }
    }

    /// Web lpToHotel: Unterkunft für die erste Nacht ohne Unterkunft (sonst ganze Reise), Formular wie im Planer
    private func hotelOeffnen() {
        guard let r = reise else { return }
        let z = r.planZiele.flatMap { r.nachtAbschnitte($0) }.first { $0.unterkunft == nil }.map { ($0.von, $0.bis) } ?? (r.start, r.ende)
        hotel = UnterkunftEntwurf(neueId: ReiseBearbeiten.neueId("h"), ort: ReiseBearbeiten.neueId("w"), name: ortName,
                                  breite: punkt.breite, laenge: punkt.laenge, adresse: adresse, von: z.0, bis: z.1)
    }

    private func hotelSpeichern(_ e: UnterkunftEntwurf) async {
        guard let id = e.ort else { return }
        let ort = eintrag(kategorie: "hotel")
        if let f = await modell.aendernMit({ roh in
            ReiseAenderung.unterkunftSpeichern(e).anwenden(auf: ReiseAenderung.ortAnlegen(id: id, eintrag: ort, tag: nil).anwenden(auf: roh))
        }) {
            fehler = f
            return
        }
        fertig(FotoFortschritt(text: "„\(e.name)“ als Unterkunft übernommen", fertig: true))
        hotel = nil
        schliessen()
    }
}

private struct HotelWahl: Identifiable {
    let entwurf: UnterkunftEntwurf
    var id: String { entwurf.neueId }
}
