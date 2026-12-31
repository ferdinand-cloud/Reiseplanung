import SwiftUI
import PhotosUI
import ImageIO
import UIKit
import FirebaseAuth
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (apple/LUECKEN.md „Fotos zuordnen“).
// Wie die Web-App (src/teile/09l-fotos-zuordnen.js): viele Fotos einer alten (nachgetragenen) Reise auf einmal wählen,
// Aufnahmezeit/-ort lesen, je Stadt vorsortieren (Kern FotoZuordnen), prüfen (Haken je Foto), übernehmen.
// Speicher wie die Web-App: beim Lesen nur Vorschaubilder (200 px); die großen Bilder (1280 px) erst beim Übernehmen,
// eins nach dem anderen. Hochladen wie FotoHochladen (erst Datei + Foto-Dokument, dann Zuordnung in der Reise).
// Einhängen: `.fotosZuordnen(modell, offen: $offen)` an der Reiseseite bzw. nach „Reise nachtragen“.

/// Gelesenes Foto: Vorschau (JPEG 200 px) + Metadaten; das Original wird beim Übernehmen neu geladen
nonisolated struct ZuordnenVorschau: Sendable {
    let vorschau: Data?
    let breite: Double?
    let laenge: Double?
    let wann: Date?

    static func aus(_ original: Data) -> ZuordnenVorschau? {
        guard let src = CGImageSourceCreateWithData(original as CFData, nil) else { return nil }
        let (la, lo, wann) = FotoDatei.metadaten(src)
        let opt: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                    kCGImageSourceCreateThumbnailWithTransform: true,
                                    kCGImageSourceThumbnailMaxPixelSize: 300]
        let klein = CGImageSourceCreateThumbnailAtIndex(src, 0, opt as CFDictionary).flatMap { UIImage(cgImage: $0).jpegData(compressionQuality: 0.7) }
        return ZuordnenVorschau(vorschau: klein, breite: la, laenge: lo, wann: wann)
    }
}

private struct ZuordnenOeffnen: ViewModifier {
    let modell: ReiseModell
    @Binding var offen: Bool
    @State private var auswahl: [PhotosPickerItem] = []
    @State private var gewaehlt: [PhotosPickerItem] = []
    @State private var blatt = false
    @State private var stand: FotoFortschritt?

    func body(content: Content) -> some View {
        content
            .mediathekAuswahl(offen: $offen, auswahl: $auswahl, hoechstens: FotoZuordnen.hoechstens)
            .onChange(of: auswahl) { _, neu in
                guard !neu.isEmpty else { return }
                gewaehlt = neu
                auswahl = []
                blatt = true
            }
            .sheet(isPresented: $blatt) { Group {
                FotosZuordnenBlatt(modell: modell, items: gewaehlt) { text, fehler in
                    stand = FotoFortschritt(text: text, fertig: true, fehler: fehler)
                }
                .interactiveDismissDisabled()
            }.blattGrund() }
            .fotoFortschritt($stand)
    }
}

extension View {
    /// Mediathek öffnen (bis 200 Fotos) und die Fotos den Städten einer nachgetragenen Reise zuordnen (`rnPhStart`)
    func fotosZuordnen(_ modell: ReiseModell, offen: Binding<Bool>) -> some View {
        modifier(ZuordnenOeffnen(modell: modell, offen: offen))
    }
}

struct FotosZuordnenBlatt: View {
    let modell: ReiseModell
    let items: [PhotosPickerItem]
    let fertig: (String, Bool) -> Void

    private enum Schritt { case lesen, pruefen, speichern }
    @State private var schritt = Schritt.lesen
    @State private var gelesen = 0
    @State private var gespeichert = 0
    @State private var gesamt = 0
    @State private var fotos: [FotoZuordnen.Foto] = []
    @State private var bilder: [Int: UIImage] = [:]
    @State private var fehler: String?
    @Environment(\.dismiss) private var schliessen

    private var roh: JSONWert { modell.reise?.roh ?? .objekt([:]) }
    private var anzahlAn: Int { fotos.filter(\.an).count }

    var body: some View {
        NavigationStack {
            Group {
                switch schritt {
                case .lesen: warten(gelesen, "gelesen", "Aufnahmezeit und -ort werden aus den Fotos gelesen.")
                case .speichern: warten(gespeichert, "gespeichert", "Gleich fertig – die Fotos werden in dein Konto hochgeladen.")
                case .pruefen: pruefen
                }
            }
            .navigationTitle(schritt == .speichern ? "Fotos werden gespeichert" : "Fotos zuordnen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if schritt != .speichern {
                    ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) }
                }
            }
        }
        .task { await lesen() }
    }

    private func warten(_ n: Int, _ was: String, _ hinweis: String) -> some View {
        VStack(spacing: 12) {
            ProgressView(value: Double(n), total: Double(max(gesamt, 1)))
                .frame(maxWidth: 240)
            Text("\(n) von \(gesamt) \(was)").font(.system(size: 15, weight: .medium)).monospacedDigit()
            Text(hinweis).font(.system(size: 13)).foregroundStyle(Farbe.leise).multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var pruefen: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 6) {
                if let name = modell.reise?.name, !name.isEmpty {
                    Text(name).font(.system(size: 13)).foregroundStyle(Farbe.leise).padding(.bottom, 4)
                }
                ForEach(FotoZuordnen.abschnitte(roh, fotos), id: \.schluessel) { a in
                    HStack(alignment: .firstTextBaseline) {
                        Text(a.titel).font(.system(size: 15.5, weight: .semibold))
                        Spacer()
                        Text(a.fotos.count == 1 ? "1 Foto" : "\(a.fotos.count) Fotos").font(.system(size: 13)).foregroundStyle(Farbe.leise)
                    }
                    .padding(.top, 14)
                    if !a.unter.isEmpty {
                        Text(a.unter).font(.system(size: 12.5)).foregroundStyle(Farbe.leise)
                    }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 4), spacing: 3) {
                        ForEach(a.fotos, id: \.self) { i in kachel(i) }
                    }
                    .padding(.top, 4)
                    .opacity(a.schluessel == FotoZuordnen.passtNicht ? 0.85 : 1)
                }
                Text(hinweis).font(.system(size: 12.5)).foregroundStyle(Farbe.leise).padding(.top, 16)
                if let fehler { Text(fehler).font(.system(size: 13)).foregroundStyle(Farbe.loeschen).padding(.top, 6) }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .scrollGrundAus()
        .safeAreaInset(edge: .bottom) {
            HauptAktion(titel: anzahlAn == 1 ? "1 Foto übernehmen" : "\(anzahlAn) Fotos übernehmen") { Task { await uebernehmen() } }
                .disabled(anzahlAn == 0 || !modell.darfSchreiben)
        }
    }

    private var hinweis: String {
        let mitOrt = fotos.filter { $0.breite != nil }.count
        return (mitOrt > 0 ? "\(mitOrt) von \(fotos.count) mit Aufnahmeort. " : "")
            + "Zugeordnet wird nach Aufnahmeort und -zeit. Antippen wählt ein Foto ab oder an."
            + (items.count >= FotoZuordnen.hoechstens ? " Höchstens \(FotoZuordnen.hoechstens) Fotos auf einmal." : "")
    }

    private func kachel(_ i: Int) -> some View {
        let f = fotos[i]
        return Button {
            fotos[i].an.toggle()
        } label: {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    if let b = bilder[f.index] {
                        Image(uiImage: b).resizable().scaledToFill()
                    } else {
                        Image(systemName: "camera").font(.system(size: 18, weight: .light)).foregroundStyle(Farbe.leise)
                    }
                }
                .clipped()
                .contentShape(Rectangle())
                .background(Farbe.feld)
                .opacity(f.an ? 1 : 0.45)
                .overlay(alignment: .topTrailing) {
                    Image(systemName: f.an ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 20, weight: .regular))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, f.an ? Farbe.akzent : .black.opacity(0.25))
                        .padding(5)
                }
                .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Foto" + (f.wann.map { " vom " + $0.formatted(date: .numeric, time: .omitted) } ?? "") + (f.an ? ", ausgewählt" : ""))
        .accessibilityAddTraits(f.an ? .isSelected : [])
    }

    // MARK: - Lesen

    private func lesen() async {
        guard schritt == .lesen, fotos.isEmpty else { return }
        gesamt = items.count
        var gelesenListe: [FotoZuordnen.Foto] = []
        for (i, item) in items.enumerated() {
            let kennung = item.itemIdentifier
            if let d = try? await item.loadTransferable(type: Data.self),
               let v = await Task.detached(priority: .userInitiated, operation: { ZuordnenVorschau.aus(d)?.ergaenzt(kennung) }).value {
                gelesenListe.append(FotoZuordnen.Foto(index: i, wann: v.wann, breite: v.breite, laenge: v.laenge))
                if let k = v.vorschau, let b = UIImage(data: k) { bilder[i] = b }
            }
            gelesen = i + 1
        }
        fotos = FotoZuordnen.sortieren(roh, gelesenListe)
        if fotos.isEmpty {
            fertig(FotoHochladen.Fehler.nichtLesbar.errorDescription ?? "Fotos konnten nicht gelesen werden", true)
            schliessen()
            return
        }
        schritt = .pruefen
    }

    // MARK: - Übernehmen (`rnPhApply`)

    private func uebernehmen() async {
        guard modell.darfSchreiben, let r = modell.reise else { fehler = FotoHochladen.Fehler.beobachter.errorDescription; return }
        let ziele = FotoZuordnen.ziele(fotos)
        guard !ziele.isEmpty else { return }
        gesamt = ziele.reduce(0) { $0 + $1.fotos.count }
        gespeichert = 0
        schritt = .speichern
        let ich = Auth.auth().currentUser?.uid ?? ""
        let neuPrivat = GeraeteEinstellung.neuPrivat
        var ok = 0, schlecht = 0, ungesichert = 0
        var meldung: String?
        for z in ziele {
            // Ziel-Ort: vorhandener Fotospot der Stadt oder neuer
            let vorhanden = z.stadt.flatMap { FotoZuordnen.stadtSpot(modell.reise?.roh ?? r.roh, stadt: $0) }
            let spot = vorhanden ?? FotoEinordnen.kennung("w")
            var ids: [String] = []
            for i in z.fotos {
                defer { gespeichert += 1 }
                guard let d = try? await items[fotos[i].index].loadTransferable(type: Data.self),
                      let datei = await Task.detached(priority: .userInitiated, operation: { FotoDatei.aus(d) }).value else { schlecht += 1; continue }
                let id = FotoEinordnen.kennung("ph")
                do {
                    try await FotoHochladen.hochladen(reise: r.id, foto: id, jpeg: datei.jpeg, ort: spot, ich: ich, privat: neuPrivat)
                    FotoLader.shared.vormerken(reise: r.id, foto: id, jpeg: datei.jpeg)
                    ids.append(id)
                } catch {
                    ungesichert += 1   // lesbar, aber nicht hochgeladen
                }
            }
            guard !ids.isEmpty else { continue }   // leerer Fotospot wird gar nicht erst angelegt
            var name = "Fotospot", notiz = ""
            if z.stadt == nil, let la = z.breite, let lo = z.laenge {
                if let v = await FotoHochladen.viertel(la, lo) { name = "Fotospot \(v)" }
                if let w = z.wann {
                    let de = Locale(identifier: "de_DE")
                    notiz = "Foto vom \(w.formatted(.dateTime.day().month(.defaultDigits).year().locale(de))), "
                        + "\(w.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(de))) Uhr"
                }
            }
            let neu = vorhanden == nil
            let f = await modell.aendernMit { roh in
                var x = roh
                if let s = z.stadt { x = FotoZuordnen.stadtSpotAnlegen(x, id: spot, stadt: s) }
                else if let la = z.breite, let lo = z.laenge {
                    x = FotoZuordnen.ortSpotAnlegen(x, id: spot, breite: la, laenge: lo, name: name, notiz: notiz)
                }
                x = FotoEinordnen.anhaengen(x, ort: spot, fotos: ids, privat: neuPrivat)
                // Standard „Privat“ (Einstellungen › Privatsphäre): neuer Fotospot startet privat
                return neu && neuPrivat ? Sichtbarkeit.setzen(x, ort: spot, neu: .privat, von: ich) : x
            }
            if let f { meldung = f; break }
            ok += ids.count
        }
        let text: String
        if let meldung { text = meldung }
        else if ok == 0 { text = ungesichert > 0 ? "Fotos konnten nicht hochgeladen werden" : "Fotos konnten nicht gelesen werden" }
        else { text = (ok == 1 ? "1 Foto zugeordnet" : "\(ok) Fotos zugeordnet") + (schlecht > 0 ? ", \(schlecht) nicht lesbar" : "")
            + (ungesichert > 0 ? ", \(ungesichert) nicht hochgeladen" : "") }
        fertig(text, meldung != nil || ok == 0)
        schliessen()
    }
}
