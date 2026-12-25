import SwiftUI
import UIKit
import PhotosUI
import FirebaseFirestore
import YovamoKern

// Plus im Chat wie die Web-App (08j-chat-plus.js `cxOpen`): Bereich von unten mit acht runden Kacheln
// Fotos · Kamera · Ort teilen · Live-Standort · Abstimmung · Reise teilen · Kontakt · Dokument, darunter das Fotoraster.
// Ort/Reise/Kontakt öffnen eine zweite Seite im selben Bereich (von rechts), der Rest schließt den Bereich und startet das Passende.
// Fotos hochwischen wie WhatsApp (Ferdinand 19.12.2026): Wischen im Raster zieht den Bereich hoch, das Raster steigt
// schneller als die Oberkante und legt sich über die Kacheln, in der Restlücke blendet der Kopf × · Fotos|Alben · HD ein
// (`PlusAufzug`, Kern `ChatPlusAufzug`). Die Kachel „Fotos“ zieht den Bereich hoch auf das Raster.

nonisolated enum PlusWahl: Sendable { case fotos, kamera, abstimmung, dokument }

/// Reisefoto als Chat-Nachricht (cxPhotoObj/chPhotoFrom): Ort und Reise aus dem öffentlichen Reise-Dokument,
/// Vorschaubild ≤560 px als JPEG im Feld `th`. Auch für „Im Chat schicken“ der Foto-Ansicht (FotoAnChatSenden).
enum ChatFotoNachricht {
    static func bauen(reise: String, foto: String) async -> (nachricht: [String: Any], vorschau: String)? {
        guard FirebaseStart.an,
              let d = try? await Firestore.firestore().collection("trips").document(reise).getDocument(),
              let j = d.data()?["json"] as? String, let r = try? Reise(id: reise, jsonText: j),
              var p = ChatTeilen.foto(r, foto: foto) else { return nil }
        if let b = await FotoLader.shared.bild(reise: reise, foto: foto, kante: 280), let th = vorschau(b) { p["th"] = th }
        return (["t": "", "photo": p], ChatTeilen.fotoLetzte(p["n"] as? String ?? ""))
    }

    /// wie recThumb: längste Seite höchstens 560 px, JPEG 0,72, als data-URL
    static func vorschau(_ b: UIImage) -> String? {
        let m: CGFloat = 560, k = min(1, m / max(b.size.width * b.scale, b.size.height * b.scale))
        let groesse = CGSize(width: (b.size.width * b.scale * k).rounded(), height: (b.size.height * b.scale * k).rounded())
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        let klein = UIGraphicsImageRenderer(size: groesse, format: f).image { _ in b.draw(in: CGRect(origin: .zero, size: groesse)) }
        return klein.jpegData(compressionQuality: 0.72).map { "data:image/jpeg;base64," + $0.base64EncodedString() }
    }
}

/// Reiter im Kopf der hohen Stufe (WhatsApp: Fotos | Alben)
enum PlusReiter: Hashable { case fotos, alben }

/// Gewähltes Album im Reiter „Alben“: ein Album der Mediathek oder die eigenen Reisefotos (Jovamo)
enum PlusAlbum: Hashable {
    case mediathek(id: String, name: String)
    case reisefotos
}

/// Zweite Stufe im selben Bereich (Web `cxOpen` Stufe 2 mit Titel): Ort teilen, Reise teilen, Kontakt.
/// Früher als Seite von rechts im Bereich – das sah unschön aus und sprang nach dem Hereinschieben kurz nach unten
/// (Ferdinand 20.12.2026, IMG_3550: die Seite brachte ihre eigene Kopfleiste mit Suche, die erst nach dem Übergang erschien).
enum PlusSeite: Hashable {
    case ort, reise, kontakt
    var titel: String {
        switch self {
        case .ort: "Ort teilen"
        case .reise: "Reise teilen"
        case .kontakt: "Kontakt teilen"
        }
    }
}

/// Beispiel-Raster für Vorschau und Oberflächentests (ohne Fotozugriff, ohne Rückfrage von iOS)
enum ChatPlusVorschau {
    static var beispiel = false
    /// Nummer eines Beispiel-Fotos („beispiel-7“ → 7), sonst nil
    static func beispielNummer(_ kennung: String) -> Int? {
        guard beispiel, kennung.hasPrefix("beispiel-") else { return nil }
        return Int(kennung.dropFirst(9))
    }
}

struct ChatPlusBereich: View {
    let modell: ChatModell
    let reisen: [ReiseKopf]
    let chatMitglieder: [String]
    /// HD wie im Entwurf über dem Feld (Kopf der hohen Stufe, wie WhatsApp)
    var hd = false
    var hdUmschalten: () -> Void = {}
    /// Schalter „1“ = Einmalansicht (nur bei genau einem gewählten Foto, ChatEinmal.swift)
    var einmal: Binding<Bool> = .constant(false)
    /// Bereich schließt, danach startet die Wahl (Auswahl, Kamera, Abstimmung, Datei)
    let waehlen: (PlusWahl) -> Void
    /// fertige Nachricht senden: Nachricht, letzte Zeile, Ort-Zeile der Übersicht
    let senden: ([String: Any], String, String) -> Void
    /// Fotos aus der Mediathek (Raster im Bereich) – Vorschlag 1, Ferdinand 13.12.2026 20:39; seit 19.12.2026 wie WhatsApp:
    /// Quelle, Bildunterschrift (leer = Text im Feld), bearbeiten (Stift) statt gleich senden
    var mediathek: (MediathekQuelle, String, Bool) -> Void = { _, _, _ in }
    @Environment(\.dismiss) private var schliessen
    @State private var reiter: PlusReiter = .fotos
    @State private var album: PlusAlbum?
    @State private var seite: PlusSeite?
    @State private var auswahl: [PhotosPickerItem] = []
    /// gewählte Fotos im eigenen Raster (Kennungen der Mediathek, in Reihenfolge)
    @State private var gewaehlt: [String] = []
    @State private var unterschrift = ""
    @State private var zugriff = MediathekZugriff.stand
    /// eigenes Raster, sobald die App die Mediathek lesen darf (auch „Eingeschränkt“)
    private var mitRaster: Bool { ChatPlusVorschau.beispiel || zugriff == .authorized || zugriff == .limited }
    private var anzahl: Int { mitRaster ? gewaehlt.count : auswahl.count }
    /// Höhe des Bereichs (halbhoch: Kacheln + Raster; hoch: Raster über den Kacheln, Kopf × · Fotos|Alben · HD)
    @State private var hoehe: PresentationDetent = .medium

    private var kamera: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera) && Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") != nil
    }

    var body: some View {
        NavigationStack {
            // Fotos hochwischen wie WhatsApp (Ferdinand 19.12.2026, IMG_3546/3547): das Raster steigt im wachsenden Bereich
            // schneller als dessen Oberkante, legt sich über die Kacheln, in der Restlücke blendet der Kopf ein
            PlusAufzug(stufe: hoehe, stufeZwei: seite != nil) {
                kacheln
            } raster: {
                rasterFlaeche
            } kopf: {
                kopf
            }
            // bis an den unteren Rand des Bereichs (Mac-Prüflauf 20.12.2026: sonst blieb unter dem Raster ein leerer
            // Streifen in Höhe des Home-Balkens); die letzte Reihe hält per contentMargins Abstand zum Home-Balken
            .ignoresSafeArea(.container, edges: .bottom)
            .toolbar(.hidden, for: .navigationBar)
            // Fotozugriff beim ersten Öffnen des Plus-Bereichs (MediathekZugriff, 17.12.2026), danach Raster oder Auswahl
            .task {
                guard !ChatPlusVorschau.beispiel else { return }
                await MediathekZugriff.beiBedarfFragen()
                zugriff = MediathekZugriff.stand
            }
            // Untere Zeile wie WhatsApp (19.12.2026): Bearbeiten · Bildunterschrift · Senden mit Anzahl
            .safeAreaInset(edge: .bottom) {
                if anzahl > 0 && album != .reisefotos && seite == nil {
                    MediathekSendeLeiste(anzahl: anzahl, unterschrift: $unterschrift, einmal: anzahl == 1 ? einmal : nil,
                                         bearbeiten: { weiter(bearbeiten: true) },
                                         senden: { weiter(bearbeiten: false) })
                        .background(.regularMaterial)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.snappy(duration: 0.25), value: anzahl > 0)
        }
        .bereich(hoehe: $hoehe)
        .alert(fotoFehler ?? "", isPresented: Binding(get: { fotoFehler != nil }, set: { if !$0 { fotoFehler = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    // MARK: Teile

    /// Erste Stufe oben: acht runde Kacheln (wie Web `cxOpen`)
    private var kacheln: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 18) {
            kachel("photo", "Fotos") { fotosOeffnen() }
            kachel("camera", "Kamera", aus: !kamera) { fertig(.kamera) }
            kachel("mappin.and.ellipse", "Ort teilen") { seiteOeffnen(.ort) }
            kachel("dot.radiowaves.left.and.right", "Live-Standort", aus: true, bald: true) {}
            kachel("chart.bar", "Abstimmung") { fertig(.abstimmung) }
            kachel("suitcase", "Reise teilen") { seiteOeffnen(.reise) }
            kachel("person.crop.circle", "Kontakt") { seiteOeffnen(.kontakt) }
            kachel("doc", "Dokument") { fertig(.dokument) }
        }
        .padding(.horizontal, 12)
        .padding(.top, 24)
        .padding(.bottom, 14)
    }

    /// × des Plus-Bereichs
    private var schliessenKnopf: some View {
        Button(role: .close) { schliessen() } label: {
            Image(systemName: "xmark").fein(17).foregroundStyle(Farbe.text)
                .frame(width: 44, height: 44)
                .glassEffect(.regular.interactive(), in: Circle())
        }
        .buttonStyle(FlaechenStil())
        .accessibilityLabel("Schließen")
        .accessibilityIdentifier("chat-plus-schliessen")
    }

    /// Kopf der hohen Stufe wie WhatsApp: × links · Fotos | Alben · HD rechts (Ausnahme nur für die Fotos, Ferdinand 19.12.2026).
    /// Teilen-Stufen (Ort, Reise, Kontakt): Titel mittig, × rechts wie überall (Regel 08.12., Mac-Prüfung 20.12.2026)
    private var kopf: some View {
        HStack(spacing: 0) {
            if seite == nil { schliessenKnopf } else { Color.clear.frame(width: 44, height: 44) }
            Spacer(minLength: 12)
            if let seite {
                // Stufe 2 mit Titel statt Umschalter (Web: „Reise teilen“/„Kontakt teilen“ als Titel)
                Text(seite.titel).font(.headline).foregroundStyle(Farbe.text)
                    .accessibilityIdentifier("chat-plus-titel")
            } else {
                Picker("Ansicht", selection: Binding(get: { reiter }, set: { r in reiter = r; album = nil })) {
                    Text("Fotos").tag(PlusReiter.fotos)
                    Text("Alben").tag(PlusReiter.alben)
                }
                .pickerStyle(.segmented)
                .frame(width: 180)
                .accessibilityIdentifier("chat-plus-reiter")
            }
            Spacer(minLength: 12)
            // HD wie beim Entwurf über dem Feld (2048 statt 1600 px), gilt bis zum Senden; auf den Teilen-Stufen ohne
            if seite != nil {
                schliessenKnopf
            } else {
            Button { hdUmschalten() } label: {
                Text("HD").font(.system(size: 13, weight: .bold))
                    .foregroundStyle(hd ? Farbe.aufAkzent : Farbe.text)
                    .frame(width: 44, height: 44)
                    .akzentWahl(hd, sonst: .clear, in: Circle())
                    .glassEffect(.regular.interactive(), in: Circle())
            }
            .buttonStyle(FlaechenStil())
            .sensoryFeedback(.selection, trigger: hd)
            .accessibilityLabel(hd ? "HD an" : "HD aus")
            .accessibilityIdentifier("chat-plus-hd")
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 14)
    }

    /// Fotoraster unter den Kacheln (halbhoch) bzw. unter dem Kopf (hoch)
    @ViewBuilder private var rasterFlaeche: some View {
        if let seite {
            // Teilen-Stufe im selben Bereich, ohne eigene Kopfleiste (kein Sprung nach dem Öffnen)
            Group {
                switch seite {
                case .ort: OrtTeilenListe(reisen: reisen, ich: modell.ich, eingebettet: true, senden: gesendet)
                case .reise:
                    ReiseTeilenListe(reisen: reisen, ich: modell.ich, chatMitglieder: chatMitglieder, name: { modell.name($0) },
                                     eingebettet: true) { m, l in gesendet(m, l, l) }
                case .kontakt: KontaktTeilenListe(modell: modell, eingebettet: true, senden: gesendet)
                }
            }
            .transition(.opacity)
            // Tippen ins Suchfeld zieht den Bereich hoch, damit die Tastatur die Liste nicht verdeckt (Web: Stufe 3)
            .environment(\.plusSucheFokus, PlusSucheFokus { withAnimation(Bewegung.bereich) { hoehe = .large } })
        } else if reiter == .fotos && !mitRaster && !(zugriff == .notDetermined && MediathekZugriff.moeglich) {
            // ohne Fotozugriff: Auswahl von Apple (braucht keinen Zugriff), scrollt selbst
            PhotosPicker(selection: $auswahl, maxSelectionCount: ChatSenden.albumMax, selectionBehavior: .ordered,
                         matching: .images, photoLibrary: .shared()) {
                Text("Fotos wählen")
            }
            .photosPickerStyle(.inline)
            .photosPickerDisabledCapabilities([.selectionActions, .search, .collectionNavigation, .stagingArea])
            .photosPickerAccessoryVisibility(.hidden, edges: .all)
        } else {
            ScrollView {
                switch (reiter, album) {
                case (.fotos, _):
                    if mitRaster { MediathekRaster(gewaehlt: $gewaehlt) } else { ProgressView().padding(24) }
                case (.alben, nil):
                    MediathekAlben(reiseTitelbild: fotos.first) { a in withAnimation(Bewegung.ruhig) { album = a } }
                case (.alben, .reisefotos?):
                    albumKopf("Reisefotos")
                    reisefotosRaster
                case (.alben, .mediathek(let id, let name)?):
                    albumKopf(name)
                    MediathekRaster(gewaehlt: $gewaehlt, album: id)
                }
            }
            .scrollGrundAus()
            .scrollIndicators(.hidden)
            .contentMargins(.bottom, anzahl > 0 ? 96 : 34, for: .scrollContent)
            .accessibilityIdentifier("chat-plus-raster")
        }
    }

    /// Zeile über einem geöffneten Album: ‹ Alben · Name
    private func albumKopf(_ name: String) -> some View {
        HStack(spacing: 6) {
            Button { withAnimation(Bewegung.ruhig) { album = nil } } label: {
                HStack(spacing: 3) { Image(systemName: "chevron.left").fein(15); Text("Alben") }
                    .foregroundStyle(Farbe.akzent)
            }
            .buttonStyle(.plain)
            Spacer()
            Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(Farbe.text).lineLimit(1)
            Spacer()
            Color.clear.frame(width: 60, height: 1)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    /// Reisefotos (cxPhotosHTML): Tipp schickt sofort
    @ViewBuilder private var reisefotosRaster: some View {
        if fotos.isEmpty {
            Text("Noch keine Fotos in deinen Reisen. Neue Fotos nimmst du mit der Kamera auf.")
                .font(.footnote).foregroundStyle(Farbe.leise)
                .multilineTextAlignment(.center)
                .padding(24)
        } else {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 3), spacing: 3) {
                ForEach(fotos, id: \.foto) { f in
                    Button { fotoSenden(f.reise, f.foto) } label: {
                        Color.clear
                            .aspectRatio(1, contentMode: .fit)
                            .overlay { FotoFlaeche(quelle: .reise(reise: f.reise, foto: f.foto), kante: 140) }
                            .clipped()
                            .overlay { if fotoLaeuft == f.foto { ProgressView().tint(.white) } }
                    }
                    .buttonStyle(.plain)
                    .disabled(fotoLaeuft != nil)
                    .accessibilityLabel("Foto schicken")
                }
            }
        }
    }

    @State private var fotoLaeuft: String?
    @State private var fotoFehler: String?

    /// eigene Reisen (nicht als Beobachter), Fotos aus dem öffentlichen Reise-Dokument
    private var fotos: [(reise: String, foto: String)] {
        let eigene = reisen.filter { !$0.geloescht && !$0.istZiel && $0.mitglieder.contains(modell.ich) && !$0.beobachter.contains(modell.ich) }
        return ChatTeilen.neuesteFotos(eigene.map { ($0.id, $0.fotos) })
    }

    /// Ort/Reise/Kontakt: zweite Stufe im selben Bereich (Web: Stufe 2 mit Titel), nie eine Seite von rechts.
    /// Die Höhe bleibt (Ferdinand 20.12.2026, IMG_3553: „direkt groß ist falsch“): Kopf mit Titel und Liste ersetzen
    /// Kacheln und Fotos in derselben Höhe; erst Tippen ins Suchfeld oder Hochwischen zieht den Bereich hoch.
    private func seiteOeffnen(_ s: PlusSeite) {
        withAnimation(Bewegung.ruhig) { seite = s }
    }

    /// Kachel „Fotos“ wie WhatsApp: zieht den Bereich hoch auf das Raster (Reiter Fotos); ohne Fotozugriff die Auswahl von Apple
    private func fotosOeffnen() {
        seite = nil
        if mitRaster || (zugriff == .notDetermined && MediathekZugriff.moeglich) {
            reiter = .fotos
            album = nil
            withAnimation(Bewegung.bereich) { hoehe = .large }
        } else {
            fertig(.fotos)
        }
    }

    /// Foto schicken (cxPhotoObj): Nachricht bauen lassen, dann wie die anderen Kacheln senden
    private func fotoSenden(_ reise: String, _ foto: String) {
        fotoLaeuft = foto
        Task {
            defer { fotoLaeuft = nil }
            guard let n = await ChatFotoNachricht.bauen(reise: reise, foto: foto) else { fotoFehler = "Foto nicht gefunden"; return }
            gesendet(n.nachricht, "", n.vorschau)
        }
    }

    /// Gewählte Mediathek-Fotos weitergeben: Bereich schließt, das Gespräch bereitet vor und sendet bzw. öffnet Bearbeiten
    private func weiter(bearbeiten: Bool) {
        let q: MediathekQuelle = mitRaster ? .kennungen(gewaehlt) : .auswahl(auswahl)
        let t = ChatMediathekAuswahl.unterschrift(unterschrift) ?? ""
        schliessen()
        mediathek(q, t, bearbeiten)
    }

    private func gesendet(_ m: [String: Any], _ letzte: String, _ ort: String) {
        senden(m, letzte, ort)
        schliessen()
    }

    private func fertig(_ w: PlusWahl) {
        schliessen()
        // erst nach dem Schließen öffnen (zwei Bereiche gleichzeitig zeigt iOS nicht)
        Task { try? await Task.sleep(for: .milliseconds(350)); waehlen(w) }
    }

    private func kachelBild(_ symbol: String, _ text: String, aus: Bool = false, bald: Bool = false) -> some View {
        VStack(spacing: 7) {
            Image(systemName: symbol)
                .fein(21)
                .foregroundStyle(aus ? Farbe.leise : Farbe.text)
                .frame(width: 58, height: 58)
                .glassEffect(.regular.interactive(), in: Circle())
            Text(text).font(.caption).foregroundStyle(aus ? Farbe.leise : Farbe.text).lineLimit(1).minimumScaleFactor(0.8)
            if bald { Text("bald").font(.caption2).foregroundStyle(Farbe.leise) }
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    private func kachel(_ symbol: String, _ text: String, aus: Bool = false, bald: Bool = false, aktion: @escaping () -> Void) -> some View {
        Button(action: aktion) { kachelBild(symbol, text, aus: aus, bald: bald) }
            .buttonStyle(.plain)
            .disabled(aus)
            .accessibilityHint(bald ? "noch nicht verfügbar" : "")
            .accessibilityIdentifier("chat-plus-" + text)
    }
}

/// Aufbau des Plus-Bereichs, der der Höhe des Bereichs folgt (Fotos hochwischen wie WhatsApp, Ferdinand 19.12.2026).
/// Apples Blatt wächst mit dem Finger (`.bereich()`, `.resizes`); gemessen wird nur seine Höhe, daraus ergeben sich
/// Lage des Rasters, Kopf und Kacheln (Kern `ChatPlusAufzug`). Nur diese kleine View rechnet beim Ziehen je Bild neu
/// (BEWEGUNG 2 Nr. 21: Werte, die sich je Bild ändern, nie im body einer ganzen Seite lesen). Raster, Kacheln und Kopf
/// werden einmal gebaut und hier nur verschoben bzw. ein-/ausgeblendet (`offset`/`opacity`), ihre Größe bleibt fest.
struct PlusAufzug<Kacheln: View, Raster: View, Kopf: View>: View {
    let stufe: PresentationDetent
    /// Stufe 2 (Ort/Reise/Kontakt): Kopf und Liste stehen wie in der hohen Stufe, in jeder Höhe
    var stufeZwei = false
    @ViewBuilder let kacheln: Kacheln
    @ViewBuilder let raster: Raster
    @ViewBuilder let kopf: Kopf
    /// Höhe des Kopfs (× · Fotos|Alben · HD): oben 14 + 44 Knöpfe + 12 Luft
    static var kopfHoehe: CGFloat { 70 }

    @State private var p: Double = 0
    @State private var hoehe: CGFloat = 0
    @State private var halb: CGFloat = 0
    @State private var hoch: CGFloat = 0
    @State private var kachelnUnten: CGFloat = 220
    /// Tastatur offen: Höhe nicht auswerten (das Blatt meldet dann eine kleinere Höhe – Kacheln kamen zurück und der
    /// Kopf verschwand, Ferdinand 20.12.2026, IMG_3554); nach dem Schließen gilt die letzte Messung
    @State private var tastatur = false
    @State private var letzte: CGFloat = 0

    var body: some View {
        let k = Self.kopfHoehe
        let p = stufeZwei ? 1 : self.p
        let oben = ChatPlusAufzug.rasterOben(p, kachelnUnten: Double(kachelnUnten), kopf: Double(k))
        let kopfSicht = ChatPlusAufzug.kopfDeckkraft(p)
        Color.clear
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // gemessen wird die ganze Höhe des Bereichs: die Zeile „Senden“ unten und die Tastatur (Bildunterschrift)
            // verändern sie nicht, sonst rückte das Raster beim ersten gewählten Foto
            .ignoresSafeArea(.all, edges: .bottom)
            .overlay(alignment: .top) {
                kacheln
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { kachelnUnten = $0 }
                    .opacity(ChatPlusAufzug.kachelDeckkraft(p))
                    .allowsHitTesting(p < 0.3)
                    .accessibilityHidden(p > 0.5)
            }
            .overlay(alignment: .top) {
                // feste Größe (hoch minus Kopf): beim Ziehen ändert sich nur die Lage, nie das Raster selbst
                raster
                    .frame(height: max(1, (hoch > 0 ? hoch : hoehe) - k))
                    .background(Color(uiColor: .systemBackground))
                    .offset(y: CGFloat(oben))
            }
            .overlay(alignment: .top) {
                kopf
                    .frame(height: k, alignment: .top)
                    .opacity(kopfSicht)
                    .offset(y: CGFloat(kopfSicht - 1) * 8)
                    .allowsHitTesting(p > 0.8)
                    .accessibilityHidden(kopfSicht < 0.5)
            }
            .clipped()
            // Prüfstelle für den Oberflächentest: Oberkante des Bereichs und Fortschritt halbhoch (0) → hoch (100)
            .overlay(alignment: .topLeading) {
                Color.clear.frame(width: 1, height: 1)
                    .accessibilityElement()
                    .accessibilityLabel("Plus-Bereich")
                    .accessibilityIdentifier("chat-plus-aufzug")
                    .accessibilityValue(Text(verbatim: String(Int((self.p * 100).rounded()))))
                    .allowsHitTesting(false)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { messen($0) }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in tastatur = true }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidHideNotification)) { _ in
                tastatur = false
                messen(letzte)
            }
            .onChange(of: stufe) { _, s in
                // hohe Stufe eingerastet: echte Höhe merken (Schätzung aus dem Fenster ersetzen)
                guard s == .large else { return }
                Task {
                    try? await Task.sleep(for: .milliseconds(700))
                    if stufe == .large, hoehe > halb + 40 { hoch = hoehe; messen(hoehe) }
                }
            }
    }

    private func messen(_ h: CGFloat) {
        guard h > 0 else { return }
        letzte = h
        guard !tastatur else { return }
        hoehe = h
        // Halbhoch nicht aus der ersten Messung nehmen: beim Einfahren meldet SwiftUI zuerst eine kleinere Höhe
        // (Mac-Prüflauf 20.12.2026: erst 314, dann 436 pt → p blieb in Ruhe 0,25 und das Raster verdeckte die
        // Kachel-Beschriftungen). Apples Stufe „halbhoch“ ist die halbe Fensterhöhe; gemessen wird bis an den unteren
        // Rand (ignoresSafeArea), also kommt der Home-Balken dazu. Nie aus laufenden Messungen nachführen (wanderte beim
        // langsamen Ziehen mit) – ohne Zeitgeber, ohne Sprung; auf dem 18 Pro gemessen (Mac 20.12.2026).
        if halb == 0 { halb = Self.fenster().map { $0.height / 2 + $0.unten } ?? h }
        if hoch == 0 { hoch = Self.fenster().map { $0.height - $0.oben - 10 } ?? h }
        if h > hoch { hoch = h }
        let neu = ChatPlusAufzug.fortschritt(hoehe: Double(h), halb: Double(halb), hoch: Double(hoch))
        if ChatPlusAufzug.istSprung(p, neu) {
            withAnimation(Bewegung.bereich) { p = neu }
        } else {
            p = neu
        }
    }

    /// Fensterhöhe und Statusleiste: daraus halbhoch (halbe Höhe) und hoch (bis knapp unter die Statusleiste), bevor
    /// die hohe Stufe einmal erreicht und gemessen wurde
    private static func fenster() -> (height: CGFloat, oben: CGFloat, unten: CGFloat)? {
        guard let w = UIApplication.shared.connectedScenes.compactMap({ ($0 as? UIWindowScene)?.keyWindow }).first else { return nil }
        return (w.bounds.height, w.safeAreaInsets.top, w.safeAreaInsets.bottom)
    }
}

/// Ort teilen (cxList): Orte aus den eigenen Reisen, ohne Unterkünfte, Platzhalter und Unterorte; Suche „Orte in deinen Reisen suchen“.
/// Gelesen wird die öffentliche Fassung der Reise (`trips/{id}.json`), private Orte stehen dort nicht drin.
struct OrtTeilenListe: View {
    let reisen: [ReiseKopf]
    let ich: String
    /// im Plus-Bereich ohne eigene Kopfleiste: Suchfeld steht im Inhalt
    var eingebettet = false
    let senden: ([String: Any], String, String) -> Void
    @State private var orte: [(reise: ReiseKopf, ort: Ort)] = []
    @State private var laedt = true
    @State private var suche = ""

    var body: some View {
        let q = suche.trimmingCharacters(in: .whitespaces).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        let L = q.isEmpty ? orte : orte.filter { $0.ort.name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current).contains(q) }
        let liste = List {
            if eingebettet { PlusSuchfeld(text: $suche, prompt: "Orte in deinen Reisen suchen") }
            if laedt { ProgressView().frame(maxWidth: .infinity) }
            if !laedt && L.isEmpty { Text(q.isEmpty ? "Noch keine Orte in deinen Reisen." : "Keine Treffer.").foregroundStyle(Farbe.leise) }
            ForEach(Array(L.enumerated()), id: \.offset) { _, x in
                Button { teilen(x.reise, x.ort) } label: {
                    HStack(spacing: 12) {
                        Image(systemName: kategorieSymbol(x.ort.kategorie)).fein(17).foregroundStyle(Farbe.leise).frame(width: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(x.ort.name).foregroundStyle(Farbe.text)
                            Text(x.reise.name.isEmpty ? "Reise" : x.reise.name).font(.caption).foregroundStyle(Farbe.leise)
                        }
                    }
                }
            }
        }
        Group {
            if eingebettet {
                liste
            } else {
                liste
                    .searchable(text: $suche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Orte in deinen Reisen suchen")
                    .navigationTitle("Ort teilen")
                    .navigationBarTitleDisplayMode(.inline)
            }
        }
        .task { await laden() }
    }

    private func teilen(_ k: ReiseKopf, _ o: Ort) {
        guard let la = o.breite, let lo = o.laenge else { return }
        let p = ChatTeilen.ort(name: o.name, kategorie: o.kategorie, breite: la, laenge: lo, adresse: o.adresse ?? "",
                               reise: k.name, ortId: o.id, reiseId: k.id)
        senden(["t": "", "place": p], "", o.name)
    }

    private func laden() async {
        guard FirebaseStart.an else { laedt = false; return }
        let eigene = reisen.filter { !$0.geloescht && !$0.istZiel && $0.mitglieder.contains(ich) && !$0.beobachter.contains(ich) }
            .sorted { $0.start > $1.start }
        var aus: [(ReiseKopf, Ort)] = []
        for k in eigene {
            guard let d = try? await Firestore.firestore().collection("trips").document(k.id).getDocument(),
                  let j = d.data()?["json"] as? String, let r = try? Reise(id: k.id, jsonText: j) else { continue }
            for o in r.orte.values.sorted(by: { $0.name < $1.name })
            where o.hatLage && !o.name.isEmpty && o.art != "hotel" && !o.istPlatzhalter && o.unterortVon == nil {
                aus.append((k, o))
            }
        }
        orte = aus.map { (reise: $0.0, ort: $0.1) }
        laedt = false
    }
}

/// Kontakt teilen (cxCtBox): Freunde, antippen schickt die Profilkarte `ct`
struct KontaktTeilenListe: View {
    let modell: ChatModell
    var eingebettet = false
    let senden: ([String: Any], String, String) -> Void

    var body: some View {
        FreundWahlListe(modell: modell, eingebettet: eingebettet) { u in
            let n = modell.name(u)
            senden(ChatTeilen.kontakt(uid: u, name: n), "", ChatTeilen.kontaktLetzte(n))
        }
        .navigationTitle("Kontakt teilen")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Kamera (cpCam): ein Foto aufnehmen, geht danach wie ein ausgewähltes Foto in den Entwurf
struct KameraAufnahme: UIViewControllerRepresentable {
    let fertig: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController()
        p.sourceType = .camera
        p.delegate = context.coordinator
        return p
    }
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Koordinator { Koordinator(fertig: fertig) }

    final class Koordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let fertig: (UIImage?) -> Void
        init(fertig: @escaping (UIImage?) -> Void) { self.fertig = fertig }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            fertig(info[.originalImage] as? UIImage)
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { fertig(nil) }
    }
}

/// Weiterleiten an (chFwdOpen): Freund wählen, Nachricht geht in dessen Chat
struct WeiterleitenWahl: View {
    let modell: ChatModell
    /// mehrere aus der Auswahl: „N Nachrichten weiterleiten an“ (wie Web chSelFwd)
    var titel = "Weiterleiten an"
    let waehlen: (String) -> Void
    @Environment(\.dismiss) private var schliessen

    var body: some View {
        NavigationStack {
            FreundWahlListe(modell: modell, prompt: "Freunde suchen") { u in waehlen(u); schliessen() }
                .navigationTitle(titel)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }.tint(Farbe.text) } }
        }
        .bereich()
    }
}

/// Freunde mit Suche (frSearchHTML), antippen wählt
struct FreundWahlListe: View {
    let modell: ChatModell
    var prompt = "Freunde suchen"
    /// im Plus-Bereich ohne eigene Kopfleiste: Suchfeld steht im Inhalt
    var eingebettet = false
    let waehlen: (String) -> Void
    @State private var suche = ""
    private var freunde: FreundeModell { .shared }

    var body: some View {
        let q = suche.trimmingCharacters(in: .whitespaces)
        let L = freunde.kreis.freunde.filter { !Sicherheit.shared.istBlockiert($0) }
            .filter { q.isEmpty || ChatLogik.passt(modell.name($0), suche: q) }
            .sorted { modell.name($0).localizedCaseInsensitiveCompare(modell.name($1)) == .orderedAscending }
        let liste = List {
            if eingebettet { PlusSuchfeld(text: $suche, prompt: prompt) }
            if L.isEmpty {
                Text(q.isEmpty ? "Werdet zuerst Freunde (Freundschaftsanfrage)." : "Keine Treffer.").foregroundStyle(Farbe.leise)
            }
            ForEach(L, id: \.self) { u in
                Button { waehlen(u) } label: {
                    HStack(spacing: 12) {
                        PersonBild(uid: u, personen: modell.personen, name: modell.name(u), groesse: 38)
                        Text(modell.name(u)).foregroundStyle(Farbe.text)
                    }
                }
            }
        }
        Group {
            if eingebettet { liste } else { liste.searchable(text: $suche, placement: .navigationBarDrawer(displayMode: .always), prompt: prompt) }
        }
        .task { freunde.starten(uid: modell.ich) }
        .onChange(of: freunde.kreis.freunde, initial: true) { modell.personen.beobachten(freunde.kreis.freunde) }
    }
}

/// Suchfeld im Inhalt einer Teilen-Stufe des Plus-Bereichs (dort gibt es keine Kopfleiste für `.searchable`)
struct PlusSuchfeld: View {
    @Binding var text: String
    let prompt: String
    @Environment(\.plusSucheFokus) private var fokusMelden
    @FocusState private var fokus: Bool

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").fein(15).foregroundStyle(Farbe.leise)
            TextField(prompt, text: $text)
                .focused($fokus)
                .onChange(of: fokus) { _, f in if f { fokusMelden?.aktion() } }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityIdentifier("chat-plus-suche")
            if !text.isEmpty {
                Button { text = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Farbe.leise) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Suche leeren")
            }
        }
        .suchfeldKapsel()
        .listRowSeparator(.hidden)
    }
}

/// Tippen ins Suchfeld einer Teilen-Stufe: Bereich hochziehen (als Klasse, damit sich die Umgebung nicht bei jedem
/// Neuzeichnen ändert – BEWEGUNG 2 Nr. 21)
final class PlusSucheFokus {
    let aktion: () -> Void
    init(_ aktion: @escaping () -> Void) { self.aktion = aktion }
}

extension EnvironmentValues {
    @Entry var plusSucheFokus: PlusSucheFokus? = nil
}
