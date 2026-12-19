import SwiftUI
import UIKit
import PhotosUI
import FirebaseFirestore
import YovamoKern

// Plus im Chat wie die Web-App (08j-chat-plus.js `cxOpen`): Bereich von unten mit acht runden Kacheln
// Fotos · Kamera · Ort teilen · Live-Standort · Abstimmung · Reise teilen · Kontakt · Dokument.
// Ort/Reise/Kontakt öffnen eine zweite Seite im selben Bereich (von rechts), der Rest schließt den Bereich und startet das Passende.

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

struct ChatPlusBereich: View {
    let modell: ChatModell
    let reisen: [ReiseKopf]
    let chatMitglieder: [String]
    /// Bereich schließt, danach startet die Wahl (Auswahl, Kamera, Abstimmung, Datei)
    let waehlen: (PlusWahl) -> Void
    /// fertige Nachricht senden: Nachricht, letzte Zeile, Ort-Zeile der Übersicht
    let senden: ([String: Any], String, String) -> Void
    /// Fotos aus der Mediathek (Raster im Bereich) – Vorschlag 1, Ferdinand 13.12.2026 20:39; seit 19.12.2026 wie WhatsApp:
    /// Quelle, Bildunterschrift (leer = Text im Feld), bearbeiten (Stift) statt gleich senden
    var mediathek: (MediathekQuelle, String, Bool) -> Void = { _, _, _ in }
    @Environment(\.dismiss) private var schliessen
    @State private var quelle = 0
    @State private var auswahl: [PhotosPickerItem] = []
    /// gewählte Fotos im eigenen Raster (Kennungen der Mediathek, in Reihenfolge)
    @State private var gewaehlt: [String] = []
    @State private var unterschrift = ""
    @State private var zugriff = MediathekZugriff.stand
    /// eigenes Raster, sobald die App die Mediathek lesen darf (auch „Eingeschränkt“)
    private var mitRaster: Bool { zugriff == .authorized || zugriff == .limited }
    private var anzahl: Int { mitRaster ? gewaehlt.count : auswahl.count }
    /// Höhe des Bereichs: Hochwischen im Inhalt zieht ihn auf volle Höhe (die Mediathek von Apple läuft in einem eigenen
    /// Prozess und gibt das Wischen nicht an den Bereich weiter – Ferdinand 17.12.2026 „kann nicht nach oben swipen“)
    @State private var hoehe: PresentationDetent = .medium

    private var kamera: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera) && Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") != nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 18) {
                    kachel("photo", "Fotos") { fertig(.fotos) }
                    kachel("camera", "Kamera", aus: !kamera) { fertig(.kamera) }
                    NavigationLink { OrtTeilenListe(reisen: reisen, ich: modell.ich, senden: gesendet) } label: { kachelBild("mappin.and.ellipse", "Ort teilen") }
                        .buttonStyle(.plain)
                    kachel("dot.radiowaves.left.and.right", "Live-Standort", aus: true, bald: true) {}
                    kachel("chart.bar", "Abstimmung") { fertig(.abstimmung) }
                    NavigationLink {
                        ReiseTeilenListe(reisen: reisen, ich: modell.ich, chatMitglieder: chatMitglieder, name: { modell.name($0) }) { m, l in gesendet(m, l, l) }
                    } label: { kachelBild("suitcase", "Reise teilen") }
                        .buttonStyle(.plain)
                    NavigationLink { KontaktTeilenListe(modell: modell, senden: gesendet) } label: { kachelBild("person.crop.circle", "Kontakt") }
                        .buttonStyle(.plain)
                    kachel("doc", "Dokument") { fertig(.dokument) }
                }
                .padding(.horizontal, 12)
                .padding(.top, 24)

                // Umschalter wie iMessage: Mediathek des iPhones (Mehrfachauswahl, unten „Senden“) oder Reisefotos (cxPhotosHTML)
                Picker("Quelle", selection: $quelle) {
                    Text("Mediathek").tag(0)
                    Text("Reisefotos").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 12)
                .padding(.top, 18)

                if quelle == 0 && mitRaster {
                    MediathekRaster(gewaehlt: $gewaehlt)
                        .padding(.top, 8)
                } else if quelle == 0 && zugriff == .notDetermined && MediathekZugriff.moeglich {
                    ProgressView().padding(24)
                } else if quelle == 0 {
                    // ohne Fotozugriff: Auswahl von Apple (braucht keinen Zugriff)
                    PhotosPicker(selection: $auswahl, maxSelectionCount: ChatSenden.albumMax, selectionBehavior: .ordered,
                                 matching: .images, photoLibrary: .shared()) {
                        Text("Fotos wählen")
                    }
                    .photosPickerStyle(.inline)
                    .photosPickerDisabledCapabilities([.selectionActions, .search, .collectionNavigation, .stagingArea])
                    .photosPickerAccessoryVisibility(.hidden, edges: .all)
                    .frame(height: hoehe == .large ? 620 : 440)
                    .padding(.top, 8)
                } else if !fotos.isEmpty {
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
                    .padding(.top, 8)
                } else {
                    Text("Noch keine Fotos in deinen Reisen. Neue Fotos nimmst du mit der Kamera auf.")
                        .font(.footnote).foregroundStyle(Farbe.leise)
                        .multilineTextAlignment(.center)
                        .padding(24)
                }
            }
            .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.y + $0.contentInsets.top }) { _, y in
                if y > 12, hoehe != .large { withAnimation(.snappy) { hoehe = .large } }
            }
            .toolbar(.hidden, for: .navigationBar)
            // Fotozugriff beim ersten Öffnen des Plus-Bereichs (MediathekZugriff, 17.12.2026), danach Raster oder Auswahl
            .task {
                await MediathekZugriff.beiBedarfFragen()
                zugriff = MediathekZugriff.stand
            }
            // Untere Zeile wie WhatsApp (19.12.2026): Bearbeiten · Bildunterschrift · Senden mit Anzahl
            .safeAreaInset(edge: .bottom) {
                if quelle == 0 && anzahl > 0 {
                    MediathekSendeLeiste(anzahl: anzahl, unterschrift: $unterschrift,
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

    @State private var fotoLaeuft: String?
    @State private var fotoFehler: String?

    /// eigene Reisen (nicht als Beobachter), Fotos aus dem öffentlichen Reise-Dokument
    private var fotos: [(reise: String, foto: String)] {
        let eigene = reisen.filter { !$0.geloescht && !$0.istZiel && $0.mitglieder.contains(modell.ich) && !$0.beobachter.contains(modell.ich) }
        return ChatTeilen.neuesteFotos(eigene.map { ($0.id, $0.fotos) })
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
    }
}

/// Ort teilen (cxList): Orte aus den eigenen Reisen, ohne Unterkünfte, Platzhalter und Unterorte; Suche „Orte in deinen Reisen suchen“.
/// Gelesen wird die öffentliche Fassung der Reise (`trips/{id}.json`), private Orte stehen dort nicht drin.
struct OrtTeilenListe: View {
    let reisen: [ReiseKopf]
    let ich: String
    let senden: ([String: Any], String, String) -> Void
    @State private var orte: [(reise: ReiseKopf, ort: Ort)] = []
    @State private var laedt = true
    @State private var suche = ""

    var body: some View {
        let q = suche.trimmingCharacters(in: .whitespaces).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        let L = q.isEmpty ? orte : orte.filter { $0.ort.name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current).contains(q) }
        List {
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
        .searchable(text: $suche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Orte in deinen Reisen suchen")
        .navigationTitle("Ort teilen")
        .navigationBarTitleDisplayMode(.inline)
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
    let senden: ([String: Any], String, String) -> Void

    var body: some View {
        FreundWahlListe(modell: modell) { u in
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
    let waehlen: (String) -> Void
    @Environment(\.dismiss) private var schliessen

    var body: some View {
        NavigationStack {
            FreundWahlListe(modell: modell, prompt: "Freunde suchen") { u in waehlen(u); schliessen() }
                .navigationTitle("Weiterleiten an")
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
    let waehlen: (String) -> Void
    @State private var suche = ""
    private var freunde: FreundeModell { .shared }

    var body: some View {
        let q = suche.trimmingCharacters(in: .whitespaces)
        let L = freunde.kreis.freunde.filter { !Sicherheit.shared.istBlockiert($0) }
            .filter { q.isEmpty || ChatLogik.passt(modell.name($0), suche: q) }
            .sorted { modell.name($0).localizedCaseInsensitiveCompare(modell.name($1)) == .orderedAscending }
        List {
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
        .searchable(text: $suche, placement: .navigationBarDrawer(displayMode: .always), prompt: prompt)
        .task { freunde.starten(uid: modell.ich) }
        .onChange(of: freunde.kreis.freunde, initial: true) { modell.personen.beobachten(freunde.kreis.freunde) }
    }
}
