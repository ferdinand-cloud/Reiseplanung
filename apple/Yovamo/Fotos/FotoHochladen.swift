import SwiftUI
import PhotosUI
import ImageIO
import UIKit
import CoreLocation
import FirebaseFirestore
import FirebaseStorage
import FirebaseAuth
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (apple/LUECKEN.md A „Fotos zur Reise hochladen“).
// Wie die Web-App (16-tagesplan-planer-fotos.js addPhotos/phFlush/libImport/libApply/camTarget):
// 1. Bild verkleinern (lange Seite 1280 px, JPEG 0,8, über 900 KB 0,6). Die hochgeladene Datei enthält KEINE Metadaten
//    (Aufnahmeort bleibt auf dem Gerät; nur der gewählte Ort steht in der Reise).
// 2. Datei nach Storage `trips/{reise}/fotos/{foto}` (nur Mitreisende, JPEG < 2 MB, Regeln), danach Dokument
//    `trips/{reise}/photos/{foto}` {st: 1, place, trip, by, at, shareTo: [], priv}. Nie downloadURL.
// 2b. Passt es gerade nicht (kein WLAN, Stromsparmodus …, HochladenRegel), bleibt das Foto auf dem iPhone und geht später
//    hoch (HochladenWarteschlange, Speicherkonzept 17.12.2026).
// 3. Zuordnung in der Reise (`photos[ort]`) über ReiseSpeicher (Dreiwege-Abgleich, nur priv/data; den öffentlichen Teil
//    schreibt der Server). Erst hochladen, dann zuordnen: so zeigt die Reise nie ein Foto, das es noch nicht gibt.
// Mediathek: Auswahl „Aufnahmeort aus Metadaten“ (Gruppen nach Tag + < 75 m, je Gruppe ein Fotospot) oder „Aktueller Standort“.

/// Ein aufbereitetes Foto: JPEG ohne Metadaten + Aufnahmeort/-zeit aus den Metadaten des Originals
nonisolated struct FotoDatei: Sendable {
    let jpeg: Data
    let breite: Double?
    let laenge: Double?
    let wann: Date?

    /// Aufnahmeort und -zeit aus den Metadaten (GPS, EXIF DateTimeOriginal + OffsetTimeOriginal)
    static func metadaten(_ src: CGImageSource) -> (Double?, Double?, Date?) {
        let p = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any] ?? [:]
        var la: Double?, lo: Double?
        if let g = p[kCGImagePropertyGPSDictionary] as? [CFString: Any],
           let b = (g[kCGImagePropertyGPSLatitude] as? NSNumber)?.doubleValue,
           let l = (g[kCGImagePropertyGPSLongitude] as? NSNumber)?.doubleValue, b != 0 || l != 0 {
            la = (g[kCGImagePropertyGPSLatitudeRef] as? String) == "S" ? -b : b
            lo = (g[kCGImagePropertyGPSLongitudeRef] as? String) == "W" ? -l : l
        }
        var wann: Date?
        if let e = p[kCGImagePropertyExifDictionary] as? [CFString: Any], let t = e[kCGImagePropertyExifDateTimeOriginal] as? String {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            if let off = e["OffsetTimeOriginal" as CFString] as? String {
                f.dateFormat = "yyyy:MM:dd HH:mm:ssZZZZZ"
                wann = f.date(from: t + off)
            }
            if wann == nil {
                f.dateFormat = "yyyy:MM:dd HH:mm:ss"
                f.timeZone = .current
                wann = f.date(from: t)
            }
        }
        return (la, lo, wann)
    }

    static func aus(_ original: Data) -> FotoDatei? {
        guard let src = CGImageSourceCreateWithData(original as CFData, nil) else { return nil }
        let (la, lo, wann) = metadaten(src)
        let opt: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                    kCGImageSourceCreateThumbnailWithTransform: true,
                                    kCGImageSourceThumbnailMaxPixelSize: 1280]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opt as CFDictionary) else { return nil }
        let bild = UIImage(cgImage: cg)
        var jpeg = bild.jpegData(compressionQuality: 0.8)
        if let j = jpeg, j.count > 900_000 { jpeg = bild.jpegData(compressionQuality: 0.6) }
        guard let jpeg, jpeg.count < 2_000_000 else { return nil }
        return FotoDatei(jpeg: jpeg, breite: la, laenge: lo, wann: wann)
    }
}

enum FotoHochladen {
    enum Fehler: LocalizedError {
        case beobachter, nichtLesbar, reise(String)
        var errorDescription: String? {
            switch self {
            case .beobachter: "Als Beobachter kannst du keine Fotos hinzufügen."
            case .nichtLesbar: "Foto konnte nicht gelesen werden. Bitte ein anderes Foto wählen."
            case let .reise(t): t
            }
        }
    }

    /// Datei + Foto-Dokument (außerhalb des MainActor: Storage-Typen sind nicht Sendable)
    nonisolated static func hochladen(reise: String, foto: String, jpeg: Data, ort: String, ich: String, privat: Bool,
                                      teilenMit: [String] = []) async throws {
        try Beispielschutz.pruefen()
        let m = StorageMetadata()
        m.contentType = "image/jpeg"
        _ = try await Storage.storage().reference(withPath: "trips/\(reise)/fotos/\(foto)").putDataAsync(jpeg, metadata: m)
        try await Firestore.firestore().collection("trips").document(reise).collection("photos").document(foto).setData([
            "st": 1, "place": ort, "trip": reise, "by": ich, "at": Int64(Date().timeIntervalSince1970 * 1000),
            "shareTo": teilenMit, "priv": privat,
        ])
    }

    /// Sofort hochladen, wenn es passt (WLAN …, HochladenRegel); sonst – oder wenn ein Hochladen scheitert – auf dem iPhone
    /// vormerken (HochladenWarteschlange), die Zuordnung folgt dann später. Liefert die schon hochgeladenen Foto-IDs.
    static func hochladenOderVormerken(reise: String, ort: String, dateien: [Data], ich: String, privat: Bool,
                                       zuordnenPrivat: Bool, teilen: [String]) async -> [String] {
        let w = HochladenWarteschlange.shared
        var oben: [String] = []
        var warten: [(id: String, jpeg: Data)] = []
        for jpeg in dateien {
            let id = FotoEinordnen.kennung("ph")
            if warten.isEmpty, w.entscheidung == .jetzt {
                do {
                    try await hochladen(reise: reise, foto: id, jpeg: jpeg, ort: ort, ich: ich, privat: privat, teilenMit: teilen)
                    FotoLader.shared.vormerken(reise: reise, foto: id, jpeg: jpeg)
                    oben.append(id)
                    continue
                } catch {}   // z. B. Netz weg: dieses und alle weiteren Fotos warten auf dem iPhone
            }
            warten.append((id, jpeg))
        }
        w.vormerken(reise: reise, ort: ort, fotos: warten, privat: privat, zuordnenPrivat: zuordnenPrivat, teilen: teilen, ich: ich)
        return oben
    }

    /// Zusatz für Meldungen: „ · 3 warten auf WLAN“, wenn seit `vorher` Fotos vorgemerkt wurden
    static func wartetZusatz(vorher: Int) -> String {
        let w = HochladenWarteschlange.shared
        guard w.anzahl > vorher else { return "" }
        let n = w.anzahl - vorher
        if case let .warten(g) = w.entscheidung { return " · " + HochladenRegel.hinweis(anzahl: n, grund: g) }
        return " · " + HochladenRegel.hinweis(anzahl: n, grund: .wlan)
    }

    /// Fotos an einen bestehenden Ort (`addPhotos`). Liefert die Zahl der hinzugefügten Fotos.
    static func anOrt(_ modell: ReiseModell, ort: String, dateien: [FotoDatei], privat: Bool = GeraeteEinstellung.neuPrivat) async throws -> Int {
        guard modell.darfSchreiben, let r = modell.reise else { throw Fehler.beobachter }
        let ich = Auth.auth().currentUser?.uid ?? ""
        // Foto-Dokument wie phFlush: privat auch, wenn der Ort privat ist; dann für die Beobachter des Orts freigegeben (privTo)
        let ortPrivat = Sichtbarkeit.istPrivat(r.roh, ort: ort)
        let teilen = privat ? [] : ortPrivat ? (r.roh["privTo"]?["p:" + Sichtbarkeit.wurzel(r.roh, ort)]?.textListe ?? []) : []
        let ids = await hochladenOderVormerken(reise: r.id, ort: ort, dateien: dateien.map(\.jpeg), ich: ich,
                                               privat: privat || ortPrivat, zuordnenPrivat: privat, teilen: teilen)
        if !ids.isEmpty, let f = await modell.aendernMit({ FotoEinordnen.anhaengen($0, ort: ort, fotos: ids, privat: privat) }) { throw Fehler.reise(f) }
        return dateien.count
    }

    /// Mediathek: je Gruppe ein Fotospot (`libApply`/`camTarget`). Liefert die angelegten Fotospots.
    static func alsFotospots(_ modell: ReiseModell, dateien: [FotoDatei], mitMetadaten: Bool, standort: CLLocation?) async throws -> Int {
        guard modell.darfSchreiben, let r = modell.reise else { throw Fehler.beobachter }
        let tagF = DateFormatter()
        tagF.locale = Locale(identifier: "en_US_POSIX"); tagF.dateFormat = "yyyy-MM-dd"; tagF.timeZone = .current
        let aufn = dateien.map {
            FotoEinordnen.Aufnahme(breite: $0.breite, laenge: $0.laenge, tag: $0.wann.map(tagF.string) ?? "",
                                   wann: $0.wann.map { $0.timeIntervalSince1970 * 1000 })
        }
        let reiseTage = r.tage.map(\.schluessel)
        let neuPrivat = GeraeteEinstellung.neuPrivat
        var n = 0
        for g in FotoEinordnen.gruppen(aufn, mitMetadaten: mitMetadaten) {
            let wann = g.aktuell ? nil : g.wann.map { Date(timeIntervalSince1970: $0 / 1000) }
            let w = wann ?? Date()
            let zeit = w.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(Locale(identifier: "de_DE")))
            let datum = wann.map { $0.formatted(.dateTime.day().month(.defaultDigits).locale(Locale(identifier: "de_DE"))) }
            let la = g.aktuell ? standort?.coordinate.latitude : g.breite
            let lo = g.aktuell ? standort?.coordinate.longitude : g.laenge
            let name = await viertel(la, lo).map { "Fotospot \($0)" } ?? "Fotospot"
            let spot = FotoEinordnen.kennung("w")
            let notiz = FotoEinordnen.notiz(datum: datum, zeit: zeit, mediathek: true)
            // erst Fotos hochladen, dann Fotospot samt Zuordnung in einem Schritt speichern
            let ich = Auth.auth().currentUser?.uid ?? ""
            // nicht hochladbare (kein WLAN …) wartet auf dem iPhone; der Fotospot entsteht trotzdem sofort
            let ids = await hochladenOderVormerken(reise: r.id, ort: spot, dateien: g.indizes.map { dateien[$0].jpeg }, ich: ich,
                                                   privat: neuPrivat, zuordnenPrivat: neuPrivat, teilen: [])
            let tag = wann.map(tagF.string) ?? tagF.string(from: Date())
            if let f = await modell.aendernMit({ roh in
                let mitSpot = FotoEinordnen.fotospot(roh, id: spot, breite: la, laenge: lo, name: name, notiz: notiz,
                                                     tag: tag, reiseTage: reiseTage, zeit: zeit)
                // Standard „Privat“ (Einstellungen › Privatsphäre, wie defVisApply): neuer Ort und Fotos starten privat
                let mitFotos = FotoEinordnen.anhaengen(mitSpot, ort: spot, fotos: ids, privat: neuPrivat)
                return neuPrivat ? Sichtbarkeit.setzen(mitFotos, ort: spot, neu: .privat, von: ich) : mitFotos
            }) { throw Fehler.reise(f) }
            n += 1
        }
        return n
    }

    /// Viertel/Ort für den Namen („Fotospot Kreuzberg“, wie nbOf); Apple-Geocoder, ohne Netz einfach „Fotospot“
    static func viertel(_ la: Double?, _ lo: Double?) async -> String? {
        guard let la, let lo else { return nil }
        let p = try? await CLGeocoder().reverseGeocodeLocation(CLLocation(latitude: la, longitude: lo),
                                                               preferredLocale: Locale(identifier: "de_DE")).first
        return p?.subLocality ?? p?.locality
    }
}

extension ReiseModell {
    /// Beliebige Änderung an der Reise (wie `aendern(_:)` des Planers, gleicher Weg über ReiseSpeicher).
    /// Sofort zeigen, speichern, bei Fehler zurück. Liefert eine Fehlermeldung oder nil.
    func aendernMit(_ aenderung: (JSONWert) -> JSONWert) async -> String? {
        // nacheinander mit allen anderen Änderungen (speicherKette, siehe ReiseSpeicher.swift)
        let ende = speicherReihe()
        await ende.vorher?.value
        defer { ende.fertig() }
        return await aendernMitJetzt(aenderung)
    }

    private func aendernMitJetzt(_ aenderung: (JSONWert) -> JSONWert) async -> String? {
        guard ReiseSpeicher.freigegeben, darfSchreiben, let r = reise else { return "Ändern geht vorerst in der Web-App." }
        let basis = r.roh
        let lokal = Nachtragen.freigabeBehalten(Aktivitaeten.erfassen(basis: basis, neu: aenderung(basis), ich: ich, jetzt: Date().timeIntervalSince1970 * 1000), uid: ich)
        guard lokal != basis else { return nil }
        zeigen(lokal)
        do {
            let m = try await ReiseSpeicher.speichern(id: r.id, basis: basis, lokal: lokal, heute: Self.heute(),
                                                      minutenOst: TimeZone.current.secondsFromGMT() / 60)
            zeigen(m)
            return nil
        } catch {
            zuruecknehmen(basis)
            return (error as? LocalizedError)?.errorDescription ?? "Speichern hat nicht geklappt (\((error as NSError).code))."
        }
    }

    private static func heute() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"; f.timeZone = .current
        return f.string(from: Date())
    }
}

/// Einmal den aktuellen Standort holen (für Fotos ohne Ortsdaten, wie camWhere: höchstens 10 s warten)
@MainActor
final class EinmalStandort: NSObject, CLLocationManagerDelegate {
    private let lm = CLLocationManager()
    private var fort: CheckedContinuation<CLLocation?, Never>?

    func holen() async -> CLLocation? {
        lm.delegate = self
        lm.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        if lm.authorizationStatus == .notDetermined { lm.requestWhenInUseAuthorization() }
        guard lm.authorizationStatus != .denied, lm.authorizationStatus != .restricted else { return nil }
        if let l = lm.location, -l.timestamp.timeIntervalSinceNow < 60, l.horizontalAccuracy < 100 { return l }
        return await withCheckedContinuation { (c: CheckedContinuation<CLLocation?, Never>) in
            fort = c
            lm.requestLocation()
            Task { try? await Task.sleep(for: .seconds(10)); self.fertig(self.lm.location) }
        }
    }

    private func fertig(_ l: CLLocation?) {
        fort?.resume(returning: l)
        fort = nil
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let l = locations.last
        MainActor.assumeIsolated { fertig(l) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        MainActor.assumeIsolated { fertig(nil) }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        // nur den Status mitnehmen (CLLocationManager ist nicht Sendable), angefragt wird über die eigene Instanz
        let status = manager.authorizationStatus
        MainActor.assumeIsolated {
            if fort != nil, status == .authorizedWhenInUse || status == .authorizedAlways {
                lm.requestLocation()
            } else if fort != nil, status == .denied {
                fertig(nil)
            }
        }
    }
}

/// Knopf „Fotos hinzufügen“ an einem Ort (Ortskarte/Tagesplan): Mediathek, mehrere Fotos, hängt sie an diesen Ort
struct OrtFotosKnopf<Inhalt: View>: View {
    let modell: ReiseModell
    let ort: String
    @ViewBuilder var inhalt: () -> Inhalt
    @State private var auswahl: [PhotosPickerItem] = []
    @State private var stand: FotoFortschritt?
    @State private var offen = false

    var body: some View {
        // Knopf statt PhotosPicker: beim ersten Mal erst nach Fotozugriff fragen, dann die Auswahl (MediathekZugriff)
        Button { offen = true } label: { inhalt() }
        .mediathekAuswahl(offen: $offen, auswahl: $auswahl, hoechstens: 20)
        .disabled(!modell.darfSchreiben || stand != nil)
        .onChange(of: auswahl) { _, neu in
            guard !neu.isEmpty else { return }
            Task { await laden(neu) }
        }
        .fotoFortschritt($stand)
    }

    private func laden(_ items: [PhotosPickerItem]) async {
        auswahl = []
        stand = FotoFortschritt(text: items.count == 1 ? "Foto wird hinzugefügt …" : "\(items.count) Fotos werden hinzugefügt …")
        let dateien = await FotoFortschritt.lesen(items)
        do {
            guard !dateien.isEmpty else { throw FotoHochladen.Fehler.nichtLesbar }
            let vorher = HochladenWarteschlange.shared.anzahl
            let n = try await FotoHochladen.anOrt(modell, ort: ort, dateien: dateien)
            let rest = items.count - dateien.count
            stand = FotoFortschritt(text: (n == 1 ? "Foto hinzugefügt" : "\(n) Fotos hinzugefügt") + (rest > 0 ? ", \(rest) nicht lesbar" : "")
                                    + FotoHochladen.wartetZusatz(vorher: vorher), fertig: true)
        } catch {
            stand = FotoFortschritt(text: (error as? LocalizedError)?.errorDescription ?? "Fotos nicht gespeichert.", fertig: true, fehler: true)
        }
    }
}

/// „Foto aus Mediathek“ für die ganze Reise: nach der Auswahl fragen, wohin (Bereich von unten wie libImport)
struct MediathekImport: ViewModifier {
    let modell: ReiseModell
    @Binding var offen: Bool
    @State private var auswahl: [PhotosPickerItem] = []
    @State private var dateien: [FotoDatei] = []
    @State private var fragen = false
    @State private var stand: FotoFortschritt?

    func body(content: Content) -> some View {
        content
            .mediathekAuswahl(offen: $offen, auswahl: $auswahl, hoechstens: 30)
            .onChange(of: auswahl) { _, neu in
                guard !neu.isEmpty else { return }
                Task {
                    auswahl = []
                    stand = FotoFortschritt(text: "Fotos werden gelesen …")
                    dateien = await FotoFortschritt.lesen(neu)
                    stand = nil
                    if dateien.isEmpty { stand = FotoFortschritt(text: FotoHochladen.Fehler.nichtLesbar.errorDescription ?? "", fertig: true, fehler: true) }
                    else { fragen = true }
                }
            }
            .sheet(isPresented: $fragen) {
                EinordnenBereich(anzahl: dateien.count, mitOrt: dateien.filter { $0.breite != nil }.count) { mitMetadaten in
                    fragen = false
                    Task { await einordnen(mitMetadaten) }
                }
                .presentationDetents([.height(300)])
                .blattGrund()
            }
            .fotoFortschritt($stand)
    }

    private func einordnen(_ mitMetadaten: Bool) async {
        let d = dateien
        dateien = []
        stand = FotoFortschritt(text: (d.count > 1 ? "Fotos werden" : "Foto wird") + " eingeordnet …")
        let brauchtStandort = !mitMetadaten || d.contains { $0.breite == nil }
        let ort = brauchtStandort ? await EinmalStandort().holen() : nil
        do {
            let vorher = HochladenWarteschlange.shared.anzahl
            let n = try await FotoHochladen.alsFotospots(modell, dateien: d, mitMetadaten: mitMetadaten, standort: ort)
            stand = FotoFortschritt(text: (n == 1 ? "Fotospot angelegt" : "\(n) Fotospots angelegt") + FotoHochladen.wartetZusatz(vorher: vorher), fertig: true)
        } catch {
            stand = FotoFortschritt(text: (error as? LocalizedError)?.errorDescription ?? "Fotos nicht gespeichert.", fertig: true, fehler: true)
        }
    }
}

extension View {
    /// Mediathek öffnen und Fotos als Fotospots einordnen (`libPick`)
    func mediathekImport(_ modell: ReiseModell, offen: Binding<Bool>) -> some View {
        modifier(MediathekImport(modell: modell, offen: offen))
    }
}

/// Auswahl wie libImport: „Aktueller Standort“ oder „Aufnahmeort aus Metadaten“
private struct EinordnenBereich: View {
    let anzahl: Int
    let mitOrt: Int
    let waehlen: (Bool) -> Void
    @Environment(\.dismiss) private var schliessen

    var body: some View {
        NavigationStack {
            VStack(spacing: 10) {
                zeile("location", "Aktueller Standort", anzahl == 1 ? "Fotospot hier, im Plan von heute" : "Ein Fotospot hier, im Plan von heute") { waehlen(false) }
                zeile("photo.on.rectangle", "Aufnahmeort aus Metadaten",
                      mitOrt == 0 ? "Keine Ortsdaten im Foto" : anzahl == 1 ? "Ort und Zeit aus dem Foto"
                      : "\(mitOrt) von \(anzahl) mit Ortsdaten" + (mitOrt < anzahl ? ", Rest an deinen Standort" : "")) { waehlen(true) }
                    .disabled(mitOrt == 0)
            }
            .padding(16)
            .frame(maxHeight: .infinity, alignment: .top)
            .navigationTitle(anzahl == 1 ? "Foto einordnen" : "\(anzahl) Fotos einordnen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) } }
        }
    }

    private func zeile(_ symbol: String, _ titel: String, _ unter: String, aktion: @escaping () -> Void) -> some View {
        Button(action: aktion) {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.system(size: 18, weight: .light)).frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(titel).font(.system(size: 15.5, weight: .medium))
                    Text(unter).font(.system(size: 12.5)).foregroundStyle(Farbe.leise)
                }
                Spacer()
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(Farbe.feld, in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .foregroundStyle(Farbe.text)
    }
}

/// Kurze Meldung unten (wie toast): läuft, fertig oder Fehler; verschwindet nach 2,5 s
struct FotoFortschritt: Equatable {
    var text: String
    var fertig = false
    var fehler = false

    /// PhotosPicker-Auswahl lesen und aufbereiten (nicht lesbare werden übersprungen)
    static func lesen(_ items: [PhotosPickerItem]) async -> [FotoDatei] {
        var aus: [FotoDatei] = []
        for i in items {
            guard let d = try? await i.loadTransferable(type: Data.self) else { continue }
            let kennung = i.itemIdentifier
            // fehlende Ortsdaten aus der Mediathek, wenn Fotozugriff erlaubt (MediathekZugriff)
            if let f = await Task.detached(priority: .userInitiated, operation: { FotoDatei.aus(d)?.ergaenzt(kennung) }).value { aus.append(f) }
        }
        return aus
    }
}

private struct FortschrittAnzeige: ViewModifier {
    @Binding var stand: FotoFortschritt?

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let s = stand {
                Label(s.text, systemImage: s.fehler ? "exclamationmark.circle" : s.fertig ? "checkmark" : "arrow.up.circle")
                    .font(.system(size: 14, weight: .medium))
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .glassEffect(.regular, in: .capsule)
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .task(id: s) {
                        guard s.fertig else { return }
                        try? await Task.sleep(for: .seconds(2.5))
                        withAnimation(.easeOut(duration: 0.25)) { stand = nil }
                    }
            }
        }
        .animation(.easeOut(duration: 0.25), value: stand)
    }
}

extension View {
    func fotoFortschritt(_ stand: Binding<FotoFortschritt?>) -> some View { modifier(FortschrittAnzeige(stand: stand)) }
}
