import SwiftUI
import UIKit
import Photos
import Vision
import CoreImage
import CoreLocation
import FirebaseAuth
import YovamoKern

// Teilen-Bereich der Chat-Fotoansicht (Ferdinand 18.12.2026, Design wie WhatsApp IMG_3500), Bereich von unten:
// Kopf mit Vorschaubild, Name und Datum/Uhrzeit, × rechts. Drei Kacheln Speichern (Mediathek) · Teilen (iOS) · Weiterleiten.
// Darunter gruppiert: Als Story posten · Kopieren | Sticker erstellen (Motiv freistellen) | Reise: Zur Reise hinzufügen ·
// Zu Ort hinzufügen · Als Titelbild der Reise · Ort als Ziel übernehmen (ohne Ort am Foto ausgegraut).
// Bewusst NICHT (Ferdinand): Instagram, Als Profilbild, Im Web suchen, Als Hintergrund, Melden.
//
// iOS-Eigenheiten (vorher nachgelesen):
// - Speichern nur mit „Hinzufügen“-Recht (PHAccessLevel.addOnly, NSPhotoLibraryAddUsageDescription steht in project.yml);
//   kein Lesezugriff auf die Mediathek nötig.
// - Freistellen mit Vision `VNGenerateForegroundInstanceMaskRequest` (iOS 17, wie „Motiv anheben“ in Fotos); braucht die
//   Neural Engine – im Simulator liefert es oft nichts, dann ein Hinweis statt eines leeren Stickers.
//   Ein Sticker ist ein PNG mit durchsichtigem Rand: Kopieren/Sichern/Teilen behalten die Durchsicht; ins Chat-Album
//   ginge er nur als JPEG (schwarzer Rand), deshalb dort nicht.

struct ChatFotoTeilen: View {
    let cid: String
    let eintrag: ChatFotoEintrag
    let wer: String
    let modell: ChatModell
    let reisen: [ReiseKopf]
    let weiterleiten: () -> Void

    @Environment(\.dismiss) private var schliessen
    @State private var gross: UIImage?
    @State private var meldung: String?
    @State private var arbeitet: String?
    @State private var story = false
    @State private var sticker: StickerBild?
    @State private var pfad: [ReiseZiel] = []

    private var bild: AlbumBild { eintrag.bild }
    private var ich: String { modell.ich }
    /// eigene Reisen, in die ich schreiben darf (keine Ziele, nicht als Beobachter, nicht gelöscht)
    private var meineReisen: [ReiseKopf] {
        reisen.filter { $0.mitglieder.contains(ich) && !$0.beobachter.contains(ich) && !$0.istZiel && !$0.geloescht }
    }

    var body: some View {
        NavigationStack(path: $pfad) {
            List {
                Section {
                    HStack(spacing: 10) {
                        kachel("square.and.arrow.down", "Speichern") { Task { await speichern() } }
                        if let g = gross {
                            ShareLink(item: Image(uiImage: g), preview: SharePreview("Foto", image: Image(uiImage: g))) {
                                kachelInhalt("square.and.arrow.up", "Teilen")
                            }
                            .buttonStyle(.plain)
                        } else {
                            kachelInhalt("square.and.arrow.up", "Teilen").opacity(0.4)
                        }
                        kachel("arrowshape.turn.up.right", "Weiterleiten") { weiterleiten() }
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                }
                Section {
                    zeile("plus.circle.dashed", "Als Story posten") { story = true }
                        .disabled(gross == nil)
                    zeile("doc.on.doc", "Kopieren") {
                        guard let g = gross else { return }
                        UIPasteboard.general.image = g
                        meldung = "Foto kopiert"
                    }
                    .disabled(gross == nil)
                }
                Section {
                    zeile("scissors", arbeitet == "sticker" ? "Motiv wird freigestellt …" : "Sticker erstellen") { Task { await stickerErstellen() } }
                        .disabled(gross == nil || arbeitet != nil)
                }
                Section {
                    zeile("suitcase", "Zur Reise hinzufügen", pfeil: true) { pfad.append(.reisen(.hinzufuegen)) }
                    zeile("mappin.and.ellipse", "Zu Ort hinzufügen", pfeil: true) { pfad.append(.reisen(.ort)) }
                    zeile("photo.on.rectangle", "Als Titelbild der Reise", pfeil: true) { pfad.append(.reisen(.titelbild)) }
                    zeile("flag", "Ort als Ziel übernehmen") { Task { await alsZiel() } }
                        .disabled(!bild.hatOrt || arbeitet != nil)
                } header: {
                    Text("Reise")
                } footer: {
                    if !bild.hatOrt { Text("Dieses Foto wurde ohne Ort geschickt.") }
                }
                .disabled(arbeitet != nil)
            }
            .listStyle(.insetGrouped)
            .listSectionSpacing(12)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { kopf.fixedSize() }
                    .sharedBackgroundVisibility(.hidden)
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }.tint(Farbe.text)
                }
            }
            .navigationDestination(for: ReiseZiel.self) { z in
                switch z {
                case .reisen(let zweck): reiseWahl(zweck)
                case .orte(let reise): ortWahl(reise)
                }
            }
        }
        .presentationDetents([.fraction(0.8), .large])
        .blattGrund()
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("chat-foto-teilen-bereich")
        .alert(meldung ?? "", isPresented: Binding(get: { meldung != nil }, set: { if !$0 { meldung = nil } })) {
            Button("OK", role: .cancel) { meldung = nil }
        }
        .sheet(isPresented: $story) { Group {
            if let g = gross { NavigationStack { StoryErstellen(ich: ich, startBild: g) } }
        }.blattGrund() }
        .storyMeldung()   // liegt über der Wurzel, zeigt die Meldung nach „Teilen“ selbst
        .sheet(item: $sticker) { s in StickerVorschau(sticker: s.bild) }
        .task(id: bild.id) {
            guard FirebaseStart.an else { gross = ChatBilder.shared.vorschau(bild.vorschau); return }
            gross = await ChatBilder.shared.gross(cid: cid, foto: bild.id, imSpeicher: bild.imSpeicher)
        }
    }

    // MARK: Bausteine

    /// Kopf wie WhatsApp: Vorschaubild links, Name fett, darunter Datum/Uhrzeit
    private var kopf: some View {
        HStack(spacing: 10) {
            DatenBild(datenURL: bild.vorschau)
                .frame(width: 44, height: 34)
                .clipShape(.rect(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 1) {
                Text(wer).font(.subheadline.weight(.semibold)).foregroundStyle(Farbe.text).lineLimit(1)
                Text(ChatFotoAnsicht.zeit(eintrag.nachricht.at)).font(.caption).foregroundStyle(Farbe.leise)
            }
        }
    }

    private func kachelInhalt(_ symbol: String, _ titel: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol).font(.system(size: 20))
            Text(titel).font(.subheadline)
        }
        .foregroundStyle(Farbe.text)
        .frame(maxWidth: .infinity, minHeight: 72)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 18))
        .contentShape(.rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }

    private func kachel(_ symbol: String, _ titel: String, _ tun: @escaping () -> Void) -> some View {
        Button(action: tun) { kachelInhalt(symbol, titel) }
            .buttonStyle(.plain)
            .disabled(gross == nil && titel == "Speichern")
            .accessibilityIdentifier("chat-foto-kachel-\(titel)")
    }

    private func zeile(_ symbol: String, _ titel: String, pfeil: Bool = false, _ tun: @escaping () -> Void) -> some View {
        Button(action: tun) {
            HStack(spacing: 14) {
                Image(systemName: symbol).font(.system(size: 18)).frame(width: 26)
                Text(titel)
                Spacer(minLength: 0)
                if pfeil { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Farbe.leise) }
            }
            .foregroundStyle(Farbe.text)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(titel)
    }

    // MARK: Speichern, Sticker

    private func speichern() async {
        guard let g = gross else { return }
        guard FotoSichern.moeglich else { meldung = "Speichern ist auf diesem Gerät nicht möglich."; return }
        meldung = await FotoSichern.inMediathek(g) ? "In Fotos gesichert" : "Nicht gesichert. Erlaube Yovamo in den Einstellungen, Fotos hinzuzufügen."
    }

    private func stickerErstellen() async {
        guard let g = gross else { return }
        arbeitet = "sticker"
        defer { arbeitet = nil }
        if let s = await Freisteller.motiv(g) { sticker = StickerBild(bild: s) }
        else { meldung = "Auf diesem Foto wurde kein Motiv gefunden." }
    }

    // MARK: Reise

    enum Zweck: Hashable { case hinzufuegen, ort, titelbild }
    enum ReiseZiel: Hashable { case reisen(Zweck), orte(String) }

    @ViewBuilder
    private func reiseWahl(_ zweck: Zweck) -> some View {
        List {
            if meineReisen.isEmpty {
                Text("Du hast noch keine eigene Reise.").foregroundStyle(Farbe.leise)
            }
            ForEach(meineReisen, id: \.id) { r in
                Button {
                    switch zweck {
                    case .ort: pfad.append(.orte(r.id))
                    case .hinzufuegen, .titelbild: Task { await inReise(r, titelbild: zweck == .titelbild) }
                    }
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.name).foregroundStyle(Farbe.text)
                            if !r.start.isEmpty { Text(ChatTeilen.zeitraum(r.start, r.ende)).font(.caption).foregroundStyle(Farbe.leise) }
                        }
                        Spacer(minLength: 0)
                        if arbeitet == r.id { ProgressView() }
                        else if zweck == .ort { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Farbe.leise) }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .disabled(arbeitet != nil)
            }
        }
        .navigationTitle(zweck == .titelbild ? "Titelbild für …" : zweck == .ort ? "Reise wählen" : "Zur Reise hinzufügen")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func ortWahl(_ reiseId: String) -> some View {
        let r = meineReisen.first { $0.id == reiseId }
        // Orte mit Lage; hat das Foto einen Ort, stehen die nächsten zuerst
        let orte: [ReiseKopf.OrtPunkt] = {
            let alle = r?.ortPunkte ?? []
            guard let la = bild.ortBreite, let lo = bild.ortLaenge else { return alle.sorted { $0.name < $1.name } }
            let p = CLLocation(latitude: la, longitude: lo)
            return alle.sorted { p.distance(from: CLLocation(latitude: $0.breite, longitude: $0.laenge))
                < p.distance(from: CLLocation(latitude: $1.breite, longitude: $1.laenge)) }
        }()
        List {
            if orte.isEmpty { Text("Diese Reise hat noch keine Orte.").foregroundStyle(Farbe.leise) }
            ForEach(orte, id: \.id) { o in
                Button { Task { await anOrt(reiseId, o) } } label: {
                    HStack {
                        Text(o.name).foregroundStyle(Farbe.text)
                        Spacer(minLength: 0)
                        if arbeitet == o.id { ProgressView() }
                        else if let la = bild.ortBreite, let lo = bild.ortLaenge {
                            Text(Self.abstand(CLLocation(latitude: la, longitude: lo).distance(from: CLLocation(latitude: o.breite, longitude: o.laenge))))
                                .font(.caption).foregroundStyle(Farbe.leise)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .disabled(arbeitet != nil)
            }
        }
        .navigationTitle(r?.name ?? "Ort wählen")
        .navigationBarTitleDisplayMode(.inline)
    }

    static func abstand(_ m: Double) -> String { Einheiten.meilen ? Einheiten.meilenText(m) : m < 1000 ? "\(Int(m.rounded())) m" : String(format: "%.1f km", m / 1000).replacingOccurrences(of: ".", with: ",") }

    /// Foto als Datei für die Reise: aus dem Chat-JPEG (ohne Metadaten), Ort und Zeit aus der Nachricht
    private func datei() -> FotoDatei? {
        guard let g = gross, let j = g.jpegData(compressionQuality: 0.9), let f = FotoDatei.aus(j) else { return nil }
        return FotoDatei(jpeg: f.jpeg, breite: bild.ortBreite, laenge: bild.ortLaenge,
                         wann: Date(timeIntervalSince1970: Double(eintrag.nachricht.at) / 1000))
    }

    /// Reise laden (gleicher Schreibweg wie Planer: ReiseSpeicher über ReiseModell)
    private func mitReise(_ id: String, _ tun: (ReiseModell) async -> String?) async -> String? {
        guard FirebaseStart.an else { return "In der Vorschau wird nichts gespeichert." }
        let m = ReiseModell()
        m.starten(id: id, uid: ich, beobachter: false)
        defer { m.stoppen() }
        for _ in 0..<75 where m.laedt || m.reise == nil { try? await Task.sleep(for: .milliseconds(200)) }
        guard !m.laedt, m.reise != nil else { return "Reise nicht geladen" }
        return await tun(m)
    }

    private func inReise(_ r: ReiseKopf, titelbild: Bool) async {
        guard let d = datei() else { meldung = "Foto konnte nicht gelesen werden."; return }
        arbeitet = r.id
        defer { arbeitet = nil }
        let f = await mitReise(r.id) { m in await ChatFotoInReise.alsFotospot(m, datei: d, titelbild: titelbild) }
        if let f { meldung = f; return }
        meldung = titelbild ? "Titelbild von „\(r.name)“ gesetzt" : "Zu „\(r.name)“ hinzugefügt"
        pfad = []
    }

    private func anOrt(_ reise: String, _ o: ReiseKopf.OrtPunkt) async {
        guard let d = datei() else { meldung = "Foto konnte nicht gelesen werden."; return }
        arbeitet = o.id
        defer { arbeitet = nil }
        let f = await mitReise(reise) { m in
            do { _ = try await FotoHochladen.anOrt(m, ort: o.id, dateien: [d]); return nil }
            catch { return error.localizedDescription }
        }
        if let f { meldung = f; return }
        meldung = "Zu „\(o.name)“ hinzugefügt"
        pfad = []
    }

    /// Aufnahmeort als Ort merken (Gemerkt › Ziele, wie „Merken“ im Entdecken); Name aus dem Viertel
    private func alsZiel() async {
        guard let la = bild.ortBreite, let lo = bild.ortLaenge else { return }
        arbeitet = "ziel"
        defer { arbeitet = nil }
        let name = await FotoHochladen.viertel(la, lo).map { "Fotoort \($0)" } ?? "Fotoort"
        let q: JSONWert = .objekt(["n": .text(name), "c": .text("sight"), "la": .zahl(la), "lo": .zahl(lo), "addr": .text(""),
                                   "note": .text("Aus einem Chat-Foto von \(wer == "Du" ? "dir" : wer), \(ChatFotoAnsicht.zeit(eintrag.nachricht.at))")])
        let z = ZieleModell.shared
        z.starten(uid: ich)
        for _ in 0..<30 where z.laedt || z.modelle.values.contains(where: { $0.laedt }) { try? await Task.sleep(for: .milliseconds(100)) }
        meldung = await z.merken(q)
    }
}

/// Ein Foto als neuer Fotospot in eine Reise (wie `FotoHochladen.alsFotospots` für ein Foto), wahlweise als Titelbild
enum ChatFotoInReise {
    static func alsFotospot(_ m: ReiseModell, datei d: FotoDatei, titelbild: Bool) async -> String? {
        guard m.darfSchreiben, let r = m.reise else { return FotoHochladen.Fehler.beobachter.localizedDescription }
        let ich = Auth.auth().currentUser?.uid ?? ""
        let tagF = DateFormatter()
        tagF.locale = Locale(identifier: "en_US_POSIX"); tagF.dateFormat = "yyyy-MM-dd"; tagF.timeZone = .current
        let w = d.wann ?? Date()
        let zeit = w.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(Locale(identifier: "de_DE")))
        let datum = w.formatted(.dateTime.day().month(.defaultDigits).locale(Locale(identifier: "de_DE")))
        let name = await FotoHochladen.viertel(d.breite, d.laenge).map { "Fotospot \($0)" } ?? "Fotospot"
        let spot = FotoEinordnen.kennung("w")
        let neuPrivat = GeraeteEinstellung.neuPrivat
        let ids = await FotoHochladen.hochladenOderVormerken(reise: r.id, ort: spot, dateien: [d.jpeg], ich: ich, privat: neuPrivat,
                                                            zuordnenPrivat: neuPrivat, teilen: [])
        let reiseTage = r.tage.map(\.schluessel)
        if let f = await m.aendernMit({ roh in
            let mitSpot = FotoEinordnen.fotospot(roh, id: spot, breite: d.breite, laenge: d.laenge, name: name,
                                                 notiz: FotoEinordnen.notiz(datum: datum, zeit: zeit, mediathek: true),
                                                 tag: tagF.string(from: w), reiseTage: reiseTage, zeit: zeit)
            let mitFotos = FotoEinordnen.anhaengen(mitSpot, ort: spot, fotos: ids, privat: neuPrivat)
            return neuPrivat ? Sichtbarkeit.setzen(mitFotos, ort: spot, neu: .privat, von: ich) : mitFotos
        }) { return f }
        guard titelbild else { return nil }
        // Titelbild braucht das hochgeladene Foto; ohne Netz/WLAN wartet es auf dem iPhone, dann später im Planer wählen
        guard let f = ids.first else { return "Foto ist vorgemerkt und wird später hochgeladen. Das Titelbild kannst du danach in der Reise wählen." }
        return await m.aendern(.titelbild(foto: f, buchstaben: false))
    }
}

// MARK: - Sticker

struct StickerBild: Identifiable {
    let id = UUID()
    let bild: UIImage
}

/// Motiv freistellen (Vision, iOS 17): alle erkannten Vordergrund-Motive, auf ihren Rand zugeschnitten, als Bild mit Durchsicht
nonisolated enum Freisteller {
    static func motiv(_ b: UIImage) async -> UIImage? {
        await Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let cg = b.cgImage else { return nil }
            let anfrage = VNGenerateForegroundInstanceMaskRequest()
            let h = VNImageRequestHandler(cgImage: cg, options: [:])
            do {
                try h.perform([anfrage])
                guard let e = anfrage.results?.first, !e.allInstances.isEmpty else { return nil }
                let pb = try e.generateMaskedImage(ofInstances: e.allInstances, from: h, croppedToInstancesExtent: true)
                let ci = CIImage(cvPixelBuffer: pb)
                guard let aus = CIContext().createCGImage(ci, from: ci.extent) else { return nil }
                return UIImage(cgImage: aus)
            } catch {
                return nil
            }
        }.value
    }

    /// Sticker als PNG in die Mediathek (behält die Durchsicht; nur „Hinzufügen“-Recht)
    static func sichern(_ b: UIImage) async -> Bool {
        guard let png = b.pngData() else { return false }
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return false }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: png, options: nil)
            }
            return true
        } catch { return false }
    }
}

/// Fertiger Sticker auf Schachbrett-Grund: Kopieren (in iMessage/WhatsApp als Sticker einfügen), Sichern, Teilen
private struct StickerVorschau: View {
    let sticker: UIImage
    @Environment(\.dismiss) private var schliessen
    @State private var meldung: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(uiImage: sticker).resizable().scaledToFit()
                    .shadow(color: .black.opacity(0.18), radius: 8, y: 2)
                    .padding(28)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Farbe.feld, in: .rect(cornerRadius: 20))
                    .padding(.horizontal, 20)
                HStack(spacing: 10) {
                    knopf("doc.on.doc", "Kopieren") { UIPasteboard.general.image = sticker; meldung = "Sticker kopiert" }
                    knopf("square.and.arrow.down", "Sichern") {
                        Task { meldung = await Freisteller.sichern(sticker) ? "In Fotos gesichert" : "Nicht gesichert" }
                    }
                    ShareLink(item: Image(uiImage: sticker), preview: SharePreview("Sticker", image: Image(uiImage: sticker))) {
                        inhalt("square.and.arrow.up", "Teilen")
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
            }
            .padding(.bottom, 12)
            .navigationTitle("Sticker")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }.tint(Farbe.text)
                }
            }
            .alert(meldung ?? "", isPresented: Binding(get: { meldung != nil }, set: { if !$0 { meldung = nil } })) {
                Button("OK", role: .cancel) { meldung = nil }
            }
        }
        .presentationDetents([.medium, .large])
        .blattGrund()
        .presentationDragIndicator(.visible)
    }

    private func inhalt(_ s: String, _ t: String) -> some View {
        VStack(spacing: 6) { Image(systemName: s).font(.system(size: 20)); Text(t).font(.subheadline) }
            .foregroundStyle(Farbe.text)
            .frame(maxWidth: .infinity, minHeight: 72)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 18))
    }

    private func knopf(_ s: String, _ t: String, _ tun: @escaping () -> Void) -> some View {
        Button(action: tun) { inhalt(s, t) }.buttonStyle(.plain)
    }
}
