import SwiftUI
import PhotosUI
import FirebaseFirestore
import FirebaseStorage
import YovamoKern

// Zuständig: Thread „Stories und Ankündigen in der iPhone-App bauen“ (übernommen vom Fotos/Profil-Thread, 22935e87).
// Wie die Web-App (09d-stories.js stNew/stRender/stFile/stTripPick/stPost, Entscheidungen F1/F2 vom 07.12.2026):
// Quelle Mediathek oder „Aus meinen Reisen“, Text ≤ 200, Ort anheften (aus eigenen Reisen), Personen markieren,
// Wer sieht es: Freunde („f“), Creator Freunde + Abonnenten („a“) oder eine Freundesgruppe („g“, `to` = Mitglieder).
// Bild lange Seite 1440 px (JPEG 0,82, ≤ 650 KB) als Datei `stories/{ich}/{sid}` in Storage mit Sichtbarkeit in den Metadaten
// (by, lv, exp, to, tg – Storage-Regeln lesen höchstens 2 Dokumente), Vorschau 220 px als `th` im Dokument.
// Dann in einem Schritt: `stories/{ich}/items/{sid}` {by, lv, at, tx, exp, th, pl, tr, name, st: 1, tg?, to?},
// Verzeichnis `stidx/{ich}` {l: [{s, exp, lv}]} (nur laufende) und je Markierter `tagIn/{u}/items/s_{ich}_{sid}`.
// Dauer 24/48 h aus Einstellungen › Privatsphäre (`users/{ich}/cfg/story`).

/// angehefteter Ort (`pl`) mit Reisename (`tr`)
nonisolated struct StoryOrt: Hashable, Sendable, Identifiable {
    let name: String, kategorie: String, breite: Double, laenge: Double, adresse: String, reise: String
    var id: String { "\(name)|\(Int((breite * 1000).rounded()))" }
    var felder: [String: Any] { ["n": name, "c": kategorie, "la": breite, "lo": laenge, "addr": adresse] }
}

struct StoryErstellen: View {
    let ich: String
    /// schon gewähltes Bild (Chat-Fotoansicht › Teilen › „Als Story posten“, Chat-Thread 18.12.2026): direkt das Formular
    var startBild: UIImage? = nil
    @Environment(\.dismiss) private var schliessen
    @State private var quelle = "cam"
    @State private var auswahl: PhotosPickerItem?
    @State private var waehlen = false
    @State private var kameraOffen = false
    @State private var bild: UIImage?
    @State private var gross: Data?
    @State private var klein: Data?
    @State private var text = ""
    @State private var stufe = "f"
    /// „Freunde dürfen teilen“ (Ferdinand 16.12.2026, Standard an; aus = fw:false)
    @State private var teilen = true
    @State private var gruppe = ""
    /// im Menü „Personen markieren“ gewählt; dazu kommen die @Sticker auf dem Foto (`alleMarkierten`)
    @State private var markiert: Set<String> = []
    /// Auswahl, solange das Menü offen ist (gilt beim Schließen)
    @State private var wahl: Set<String> = []
    /// Bild wird nach dem Abwählen im Menü ohne den Sticker neu gerechnet
    @State private var rechnet = false
    @State private var markieren = false
    @State private var ort: StoryOrt?
    @State private var reiseName = ""
    @State private var ortOffen = false
    @State private var ortFrage = ""
    @State private var arbeitet = false
    @State private var fehler: String?
    @State private var reisen: [ReiseKopf] = []
    @State private var daten: [String: JSONWert] = [:]
    @State private var laedtReisen = false
    @State private var vollbild = false
    /// Foto gewählt → Seite „Neue Story“ mit Vorschau und Einstellungen (von rechts, Entwurf 3)
    @State private var formOffen = false
    /// Reise im Reiter „Aus meinen Reisen“ (Vorauswahl: laufende Reise)
    @State private var reiseId = ""
    @State private var mediathek = StoryMediathekModell()
    /// unbearbeitetes Foto (Grundlage fürs Vollbild) und Bearbeitungsstand; `bild` ist das, was geteilt wird
    @State private var original: UIImage?
    @State private var entwurf = StoryEntwurf()
    /// Aufnahmezeit des gewählten Fotos (Sticker Tag/Uhrzeit/Route)
    @State private var aufnahme: Date?
    /// Aufnahmeort des gewählten Fotos (Wetter-Sticker)
    @State private var aufnahmeLage: Lage?
    /// Reisetag eines Fotos aus „Aus meinen Reisen“ (dort gibt es keine Aufnahmezeit)
    @State private var reiseTag: String?
    @FocusState private var textFokus: Bool

    private var creator: Bool { ProfilLader.shared.profil(ich)?.creator == true }
    private var stunden: Int { UserDefaults.standard.integer(forKey: "rp-stdur-\(ich)") == 24 ? 24 : 48 }
    /// „Enge Freunde“ zuerst (19.12.2026), leere Gruppen nicht wählbar
    private var gruppen: [Freundesgruppe] { GruppenSpeicher.mitEngen(AnkuendigenModell.shared.gruppen).filter { !$0.mitglieder.isEmpty } }

    /// Reise, nach der das Mediathek-Raster gruppiert (laufende bzw. zuletzt begonnene)
    private var rahmen: StoryReiseRahmen? {
        guard let r = StoryFotoAuswahl.vorauswahl(reisen, heute: StoryFotoAuswahl.tagSchluessel(Date())), let d = daten[r.id] else { return nil }
        return StoryReiseRahmen(Reise(id: r.id, roh: d))
    }

    var body: some View {
        Group {
            if startBild != nil {
                formular
            } else {
                auswahlSeite
                    .navigationDestination(isPresented: $formOffen) { formular }
            }
        }
        .photosPicker(isPresented: $waehlen, selection: $auswahl, matching: .images)
        .fullScreenCover(isPresented: $kameraOffen) {
            // gemeinsamer Baustein aus Chat/ChatPlus.swift
            KameraAufnahme { b in
                kameraOffen = false
                if let b { setzen(b, aufgenommen: Date()); ortAusReisen(nil, nil); formOffen = true }
            }
            .ignoresSafeArea()
        }
        .onChange(of: auswahl) { _, neu in
            guard let neu else { return }
            auswahl = nil
            Task { await laden(neu) }
        }
        .sheet(isPresented: $markieren, onDismiss: { Task { await wahlUebernehmen() } }) {
            MarkierenWahl(ich: ich, mitreisende: [], gewaehlt: $wahl, obenTitel: "Du")
        }
        .onAppear {
            stufe = creator ? "a" : "f"
            AnkuendigenModell.shared.starten(ich: ich)
            if let s = startBild, bild == nil { setzen(s) }
            if let v = TeilenVorschau.story, bild == nil { setzen(v.bild); text = v.text; ort = v.ort; formOffen = true }   // Bildvergleich
        }
        .onDisappear { if !formOffen { mediathek.stoppen() } }
        .task { await dauerLaden() }
        .task { await reisenLaden() }
    }

    // MARK: Fotoauswahl (Entwurf 1/1b/2)

    /// Seite 1: Reiter Kamera · Mediathek / Aus meinen Reisen, darunter das Raster
    private var auswahlSeite: some View {
        ScrollView {
            VStack(spacing: 0) {
                Picker("Quelle", selection: $quelle) {
                    Label("Kamera · Mediathek", systemImage: "photo").tag("cam")
                    Label("Aus meinen Reisen", systemImage: "suitcase").tag("trip")
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16).padding(.top, 4)
                .accessibilityIdentifier("story-quelle")
                if quelle == "cam" {
                    StoryMediathekReiter(modell: mediathek, reise: rahmen, kameraDa: kameraDa,
                                         kamera: { kameraOffen = true },
                                         auswahlOeffnen: { waehlen = true },
                                         gewaehlt: { f in Task { await mediathekFotoWaehlen(f) } })
                } else {
                    StoryReisenReiter(ich: ich, reisen: reisen.filter { r in daten[r.id].map { !Sichtbarkeit.reiseFotos($0, ich: ich, besitzer: r.besitzer).isEmpty } ?? true },
                                      daten: daten, laedt: laedtReisen, reiseId: $reiseId,
                                      gewaehlt: { r, f in Task { await reiseFotoWaehlen(r, f) } })
                }
                if let fehler, !formOffen {
                    Text(fehler).font(.footnote).foregroundStyle(Farbe.loeschen).padding(16)
                }
            }
        }
        .scrollGrundAus()
        .background(Farbe.grund)
        .overlay { if arbeitet && !formOffen { ProgressView().controlSize(.large) } }
        .navigationTitle("Neue Story")
        .navigationBarTitleDisplayMode(.inline)
        .ohneLeiste()
        .task { await mediathek.starten(fragen: TeilenVorschau.reisen == nil) }
    }

    // MARK: Seite „Neue Story“ (Entwurf 3)

    private var formular: some View {
        // Vorschau wie die fertige Story, darunter Insel mit Ort, Unterschrift, Personen, Sichtbarkeit; „Teilen“ unten
        List {
            if bild != nil {
                Section {
                    vorschau
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                } footer: {
                    Text("So sehen es deine Freunde · Tippen für Vollbild")
                        .font(.footnote).foregroundStyle(Farbe.leise).frame(maxWidth: .infinity)
                }
                Section { einstellungen }
            }
            if let fehler {
                Section { Text(fehler).font(.footnote).foregroundStyle(Farbe.loeschen) }.listRowBackground(Color.clear)
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(12)
        // Tastatur zu: nach unten ziehen oder „Fertig“ über der Tastatur (mehrzeiliges Feld hat kein Return-Ende)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Fertig") { tastaturZu() }.fontWeight(.semibold)
            }
        }
        .fullScreenCover(isPresented: $vollbild) {
            if let original {
                StoryBearbeiten(original: original, entwurf: $entwurf, unterschrift: $text, ort: ort?.name, quellen: stickerQuellen, ich: ich) { neu in
                    uebernehmen(neu ?? original)
                }
            }
        }
        .navigationTitle("Neue Story")
        .navigationBarTitleDisplayMode(.inline)
        .ohneLeiste()
        // Hauptaktion unten über die volle Breite (Prüfliste apple/README.md Punkt 2); Zurück über ‹ der Seite
        .hauptAktionUnten {
            HauptAktion(titel: arbeitet ? "Teilt …" : "Teilen", symbol: "paperplane") { Task { await teilen() } }
                .disabled(gross == nil || arbeitet || rechnet || (stufe == "g" && gruppe.isEmpty))
        }
    }

    @ViewBuilder private var vorschau: some View {
        if let bild {
            // Web .st-prev: Breite min(260, 66 %), Seitenverhältnis 9:14, Bild füllt; Ort unten links, darunter die Unterschrift
            Color.clear
                .aspectRatio(9 / 14, contentMode: .fit)
                .frame(maxWidth: 260)
                .overlay { Image(uiImage: bild).resizable().scaledToFill() }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                // Tipp auf die Vorschau: Vollbild mit Bearbeitung (Entwurf 4)
                .onTapGesture { if !rechnet { tastaturZu(); vollbild = true } }
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel("Story im Vollbild bearbeiten")
                .overlay(alignment: .bottomLeading) {
                    StoryOrtUnterschrift(ort: ort?.name, unterschrift: text, gross: false)
                        .padding(10)
                        .allowsHitTesting(false)
                }
                .overlay(alignment: .topTrailing) {
                    Button { if !rechnet { tastaturZu(); vollbild = true } } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right").font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white).frame(width: 32, height: 32)
                    }
                    .glassEffect(.clear.interactive(), in: Circle())
                    .padding(10)
                    .accessibilityLabel("Vollbild")
                    .accessibilityIdentifier("story-vollbild")
                }
                .frame(maxWidth: .infinity)
        }
    }

    /// Sticker-Angebot: angehefteter Ort, Tag der Reise am Aufnahmetag, Uhrzeit, Stopps des Tages
    private var stickerQuellen: StoryStickerQuellen {
        var q = StoryStickerQuellen(ort: ort?.name)
        if let d = aufnahme {
            if Date().timeIntervalSince(d) < 3 * 3600, let l = aufnahmeLage ?? ort.map({ Lage(breite: $0.breite, laenge: $0.laenge) }) {
                q.wetterLage = (l.breite, l.laenge)
            }
            let f = DateFormatter(); f.locale = Locale(identifier: "de_DE"); f.dateFormat = "HH:mm"
            q.zeit = f.string(from: d)
        }
        guard let k = reiseTag ?? aufnahme.map({ StoryFotoAuswahl.tagSchluessel($0) }) else { return q }
        q.tag = StoryFotoAuswahl.kurzDatum(k)
        for r in reisen {
            guard let roh = daten[r.id] else { continue }
            let reise = Reise(id: r.id, roh: roh)
            guard let t = reise.tage.first(where: { $0.schluessel == k }) else { continue }
            q.tag = "Tag \(t.nummer) · " + StoryFotoAuswahl.kurzDatum(k)
            q.route = reise.stopps(k).filter { !$0.istPlatzhalter && !$0.name.isEmpty }.map(\.name)
            break
        }
        return q
    }

    /// Tastatur schließen. `textFokus = false` allein reicht nicht: das Formular steht in `navigationDestination`, dort
    /// wirkt der `@FocusState` dieser Ansicht nicht zuverlässig (Oberflächentest 19.12.2026: Tastatur blieb offen).
    private func tastaturZu() {
        textFokus = false
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    /// Kamera nur, wenn das Gerät eine hat und die Freigabe-Beschreibung in der Info.plist steht (wie ChatPlus)
    private var kameraDa: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera) && Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") != nil
    }

    private func fotos(_ r: ReiseKopf) -> [Sichtbarkeit.ReiseFoto] {
        guard let d = daten[r.id] else { return [] }
        return Sichtbarkeit.reiseFotos(d, ich: ich, besitzer: r.besitzer)
    }

    /// Orte aus eigenen Reisen zum Anheften (`stPlaces`)
    private var orteAusReisen: [StoryOrt] {
        var aus: [StoryOrt] = [], gesehen = Set<String>()
        for r in reisen {
            guard let d = daten[r.id] else { continue }
            for (_, p) in Reise(id: r.id, roh: d).orte {
                guard p.unterortVon == nil, !p.name.isEmpty, p.art != "hotel", let la = p.breite, let lo = p.laenge else { continue }
                let o = StoryOrt(name: p.name, kategorie: p.kategorie.isEmpty ? "sight" : p.kategorie, breite: la, laenge: lo, adresse: p.adresse ?? "", reise: r.name)
                if gesehen.insert(o.id).inserted { aus.append(o) }
            }
        }
        return aus.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Insel „Einstellungen“ wie Web: Ort anheften (klappt mit Suche auf), Personen markieren, Wer sieht die Story, Sichtbar 48 h
    @ViewBuilder private var einstellungen: some View {
        Button {
            Task { await reisenLaden() }
            withAnimation(Bewegung.bereich) { ortOffen.toggle() }
        } label: {
            zeile("mappin.and.ellipse", "Ort anheften",
                  ort.map { $0.name + ($0.reise.isEmpty ? "" : " · " + $0.reise) } ?? "Optional – andere können ihn antippen", pfeil: true)
        }
        .accessibilityAddTraits(ortOffen ? .isSelected : [])
        if ortOffen { ortSuche }
        // „Unterschrift“ (früher „Text aufs Bild“, Ferdinand 19.12.2026): steht in der Story unten links unter dem Ort
        HStack(spacing: 12) {
            Image(systemName: "textformat").fein(16).foregroundStyle(Farbe.text)
                .frame(width: 32, height: 32).background(Farbe.feld, in: Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text("Unterschrift").foregroundStyle(Farbe.text)
                TextField("Optional – steht unter dem Ort", text: $text, axis: .vertical)
                    .font(.subheadline)
                    .lineLimit(1...4)
                    .focused($textFokus)
                    .onChange(of: text) { _, t in if t.count > 200 { text = String(t.prefix(200)) } }
                    .accessibilityLabel("Unterschrift")
                    .accessibilityIdentifier("story-unterschrift")
            }
        }
        Button { wahl = Set(alleMarkierten); markieren = true } label: {
            zeile("tag", "Personen markieren",
                  alleMarkierten.isEmpty ? "Optional – Freunde, die auf dem Foto sind"
                  : alleMarkierten.map { $0 == ich ? "Du" : "@" + ProfilLader.shared.name($0) }.sorted().joined(separator: ", "), pfeil: true)
        }
        .disabled(rechnet)
        .accessibilityIdentifier("story-personen")
        VStack(alignment: .leading, spacing: 8) {
            zeile("person.2", "Wer sieht die Story", sichtbarText, pfeil: false)
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    kapsel("Freunde", stufe == "f") { stufe = "f" }
                    if creator { kapsel("Freunde + Abonnenten", stufe == "a") { stufe = "a" } }
                    ForEach(gruppen) { g in
                        kapsel(g.name, stufe == "g" && gruppe == g.id) { stufe = "g"; gruppe = g.id }
                    }
                }
                .padding(.leading, 44)
            }
            .scrollGrundAus()
            .scrollIndicators(.hidden)
        }
        Toggle(isOn: $teilen) { zeile("square.and.arrow.up", "Freunde dürfen teilen", "In ihrer Story erneut teilen", pfeil: false) }
        zeile("clock", "Sichtbar \(stunden) h", "Danach nur in deinem Archiv · Dauer in Konto › Privatsphäre", pfeil: false)
    }

    /// Markierte der Story: @Sticker auf dem Foto und Auswahl im Menü, jede Person einmal (wie Instagram: Sticker = Markierung)
    private var alleMarkierten: [String] { StoryMarkierung.alle(sticker: entwurf.personen, menue: markiert) }

    /// Menü geschlossen: Auswahl übernehmen; wer abgewählt ist, verliert auch seinen Sticker, das Bild wird neu gerechnet
    private func wahlUebernehmen() async {
        let e = StoryMarkierung.nachWahl(wahl, sticker: entwurf.personen, menue: markiert)
        guard !e.stickerWeg.isEmpty, let original else { markiert = e.menue; return }
        rechnet = true
        defer { rechnet = false }
        let neu = entwurf.ohne(e.stickerWeg)
        guard let b = await StoryBearbeiten.rechnen(original: original, entwurf: neu) else {
            fehler = "Markierung nicht entfernt: Das Foto konnte nicht neu gerechnet werden."
            return
        }
        markiert = e.menue
        entwurf = neu
        uebernehmen(b)
    }

    private var sichtbarText: String {
        switch stufe {
        case "g": gruppen.first { $0.id == gruppe }?.name ?? "Gruppe"
        case "a": "Freunde + Abonnenten"
        default: "Freunde"
        }
    }

    /// Zeile der Insel: Symbol im grauen Kreis, Titel, Untertitel, optional ›
    private func zeile(_ symbol: String, _ titel: String, _ unter: String, pfeil: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).fein(16).foregroundStyle(Farbe.text)
                .frame(width: 32, height: 32).background(Farbe.feld, in: Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text(titel).foregroundStyle(Farbe.text)
                Text(unter).font(.subheadline).foregroundStyle(Farbe.leise).lineLimit(2)
            }
            Spacer(minLength: 0)
            if pfeil { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Farbe.leise.opacity(0.7)) }
        }
        .contentShape(Rectangle())
    }

    /// aufgeklappte Ortssuche (Web .st-plbox / stPlResHTML)
    @ViewBuilder private var ortSuche: some View {
        let q = ortFrage.trimmingCharacters(in: .whitespaces).lowercased()
        let l = orteAusReisen.filter { q.isEmpty || $0.name.lowercased().contains(q) }.prefix(40)
        Suchfeld(prompt: "Ort aus deinen Reisen suchen", text: $ortFrage)
        if ort != nil {
            Button { ort = nil } label: { Label("Keinen Ort anheften", systemImage: "xmark").foregroundStyle(Farbe.text) }
        }
        if l.isEmpty {
            Text(laedtReisen ? "Lädt deine Orte …" : "Kein Ort gefunden.").font(.subheadline).foregroundStyle(Farbe.leise)
        }
        ForEach(Array(l)) { o in
            Button {
                ort = o
                withAnimation(Bewegung.bereich) { ortOffen = false }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: Kategorie.symbol(o.kategorie)).fein(15).foregroundStyle(Farbe.leise).frame(width: 32)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(o.name).foregroundStyle(Farbe.text)
                        if !o.reise.isEmpty { Text(o.reise).font(.caption).foregroundStyle(Farbe.leise) }
                    }
                    Spacer()
                    if ort?.id == o.id { Image(systemName: "checkmark").foregroundStyle(Farbe.akzent) }
                }
            }
        }
    }

    private func kapsel(_ t: String, _ an: Bool, _ tun: @escaping () -> Void) -> some View {
        Button(action: tun) {
            HStack(spacing: 4) {
                if an { Image(systemName: "checkmark").font(.caption.weight(.semibold)) }
                Text(t).font(.subheadline)
            }
            .padding(.horizontal, 12).padding(.vertical, 7)
            .foregroundStyle(an ? .white : Farbe.text)
            .background(Capsule().fill(an ? AnyShapeStyle(Farbe.akzent) : AnyShapeStyle(Farbe.feld)))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(an ? .isSelected : [])
    }

    // MARK: Laden

    private func dauerLaden() async {
        guard FirebaseStart.an, UserDefaults.standard.object(forKey: "rp-stdur-\(ich)") == nil,
              let d = try? await Firestore.firestore().collection("users").document(ich).collection("cfg").document("story").getDocument(),
              let h = (d.data()?["dur"] as? NSNumber)?.intValue else { return }
        UserDefaults.standard.set(h == 24 ? 24 : 48, forKey: "rp-stdur-\(ich)")
    }

    private func reisenLaden() async {
        guard reisen.isEmpty, !laedtReisen else { return }
        laedtReisen = true
        defer { laedtReisen = false }
        // Bildvergleich/Oberflächentests ohne Firebase: Beispielreise aus TeilenVorschau
        let alle = TeilenVorschau.reisen != nil ? [TeilenVorschau.reiseKopf] : (FirebaseStart.an ? await StoryVerwalten.eigeneReisen(ich) : [])
        reisen = alle.filter { !$0.istBeobachter(ich) }.sorted { $0.start > $1.start }
        if reiseId.isEmpty { reiseId = StoryFotoAuswahl.vorauswahl(reisen, heute: StoryFotoAuswahl.tagSchluessel(Date()))?.id ?? "" }
        for r in reisen {
            if let w = await HighlightErstellen.reiseLesen(r.id) { daten[r.id] = w }
        }
    }

    private func laden(_ item: PhotosPickerItem) async {
        arbeitet = true
        defer { arbeitet = false }
        guard let d = try? await item.loadTransferable(type: Data.self), let b = UIImage(data: d) else {
            fehler = "Foto konnte nicht gelesen werden."
            return
        }
        setzen(b)
        ortAusReisen(nil, nil)
        formOffen = true
    }

    /// Foto aus dem Raster: Ausgangsdatei laden, Ort aus dem Aufnahmeort vorschlagen, dann Seite „Neue Story“
    private func mediathekFotoWaehlen(_ f: StoryMediathekFoto) async {
        guard !arbeitet else { return }
        arbeitet = true
        defer { arbeitet = false }
        guard let d = await MediathekDaten.daten(f.kennung), let b = UIImage(data: d) else {
            fehler = "Foto konnte nicht geladen werden."
            return
        }
        setzen(b, aufgenommen: f.datum)
        if let la = f.breite, let lo = f.laenge { aufnahmeLage = Lage(breite: la, laenge: lo) }
        ortAusReisen(f.breite, f.laenge)
        formOffen = true
    }

    /// Ort anheften aus dem Aufnahmeort: nächster Ort einer eigenen Reise im Umkreis (sonst keiner)
    private func ortAusReisen(_ breite: Double?, _ laenge: Double?) {
        reiseName = ""
        let lagen = orteAusReisen.map { StoryReiseRahmen.OrtLage(name: $0.id, breite: $0.breite, laenge: $0.laenge) }
        if let id = StoryFotoAuswahl.naechsterOrt(breite: breite, laenge: laenge, orte: lagen) {
            ort = orteAusReisen.first { $0.id == id }
        } else {
            ort = nil
        }
    }

    /// neues Foto gewählt: Grundlage fürs Bearbeiten, Bearbeitung von vorn
    private func setzen(_ b: UIImage, aufgenommen: Date? = nil) {
        original = b
        entwurf = StoryEntwurf()
        aufnahme = aufgenommen
        aufnahmeLage = nil
        reiseTag = nil
        uebernehmen(b)
    }

    /// Bild, das geteilt wird (Foto oder fertig bearbeitetes Bild 1080 × 1920)
    private func uebernehmen(_ b: UIImage) {
        guard let g = Self.jpeg(b, kante: 1440, guete: 0.82, hoechstens: 650_000), let k = Self.jpeg(b, kante: 220, guete: 0.62, hoechstens: nil) else {
            fehler = "Foto konnte nicht gelesen werden."
            return
        }
        bild = UIImage(data: g)
        gross = g; klein = k; fehler = nil
    }

    /// Foto aus einer Reise (`stTripPick`): Ort und Reisename werden angeheftet
    private func reiseFotoWaehlen(_ r: ReiseKopf, _ f: Sichtbarkeit.ReiseFoto) async {
        guard !arbeitet else { return }
        arbeitet = true
        defer { arbeitet = false }
        guard let b = await FotoLader.shared.bild(reise: r.id, foto: f.foto) else { fehler = "Foto konnte nicht geladen werden."; return }
        setzen(b)
        if let d = daten[r.id] {
            reiseTag = StoryFotoAuswahl.reiseTage(Reise(id: r.id, roh: d), fotos: [f]).first?.tag?.schluessel
        }
        reiseName = r.name
        if let d = daten[r.id], let p = Reise(id: r.id, roh: d).orte[Sichtbarkeit.wurzel(d, f.ort)], let la = p.breite, let lo = p.laenge {
            ort = StoryOrt(name: p.name.isEmpty ? "Ort" : p.name, kategorie: p.kategorie.isEmpty ? "sight" : p.kategorie,
                           breite: la, laenge: lo, adresse: p.adresse ?? "", reise: r.name)
        } else {
            ort = nil
        }
        formOffen = true
    }

    /// lange Seite höchstens `kante` px; über `hoechstens` Bytes schrittweise kleinere Güte (wie chImgData)
    static func jpeg(_ b: UIImage, kante: CGFloat, guete: CGFloat, hoechstens: Int?) -> Data? {
        let k = min(1, kante / max(b.size.width, b.size.height))
        let g = CGSize(width: (b.size.width * k).rounded(), height: (b.size.height * k).rounded())
        let f = UIGraphicsImageRendererFormat.default(); f.scale = 1
        let bild = UIGraphicsImageRenderer(size: g, format: f).image { _ in b.draw(in: CGRect(origin: .zero, size: g)) }
        var q = guete
        var d = bild.jpegData(compressionQuality: q)
        if let h = hoechstens { while let x = d, x.count > h, q > 0.4 { q -= 0.1; d = bild.jpegData(compressionQuality: q) } }
        return d
    }

    // MARK: Teilen

    private func teilen() async {
        guard let gross, let klein else { return }
        let tx = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if Wortfilter.anstoessig(tx) { fehler = Wortfilter.hinweis; return }
        let an: [String]? = stufe == "g" ? AnkuendigenModell.shared.gruppen.first { $0.id == gruppe }?.mitglieder : nil
        if stufe == "g" && (an ?? []).isEmpty { fehler = "Wähle eine Gruppe"; return }
        arbeitet = true
        defer { arbeitet = false }
        let name = ProfilLader.shared.profil(ich)?.name ?? ""
        var extra: [String: Any] = teilen ? [:] : ["fw": false]
        // Enge Freunde (19.12.2026): nur Anzeige-Merkmal wie Web `cf`, Rechte laufen über `to`
        if stufe == "g" && gruppe == ChatFilterListe.engeID { extra["cf"] = true }
        let f = await Self.posten(ich: ich, name: name, jpeg: gross, vorschau: "data:image/jpeg;base64," + klein.base64EncodedString(),
                                  text: String(tx.prefix(200)), stufe: stufe, markiert: Array(alleMarkierten.prefix(StoryMarkierung.hoechstens)), stunden: stunden,
                                  ort: ort?.felder, reise: ort?.reise ?? reiseName, an: an.map { Array($0.prefix(200)) },
                                  extra: extra)
        if let f { fehler = f } else { schliessen() }
    }

    nonisolated static func posten(ich: String, name: String, jpeg: Data, vorschau: String, text: String, stufe: String,
                                   markiert: [String], stunden: Int, ort: [String: Any]? = nil, reise: String = "", an: [String]? = nil,
                                   extra: [String: Any] = [:]) async -> String? {
        if Beispielschutz.an { return Beispielschutz.text }
        let db = Firestore.firestore()
        let ref = db.collection("stories").document(ich).collection("items").document()
        let jetzt = Date().timeIntervalSince1970 * 1000
        let ablauf = jetzt + Double(stunden) * 3_600_000
        let pfad = "stories/\(ich)/\(ref.documentID)"
        let m = StorageMetadata()
        m.contentType = "image/jpeg"
        var md = ["by": ich, "lv": stufe, "exp": String(Int64(ablauf))]
        if let an { md["to"] = an.joined(separator: ",") }
        if !markiert.isEmpty { md["tg"] = markiert.joined(separator: ",") }
        m.customMetadata = md
        do { _ = try await Storage.storage().reference(withPath: pfad).putDataAsync(jpeg, metadata: m) }
        catch { return "Story nicht geteilt: Foto konnte nicht hochgeladen werden." }
        let exp = Timestamp(date: Date(timeIntervalSince1970: ablauf / 1000))
        var d: [String: Any] = ["by": ich, "lv": stufe, "at": Int64(jetzt), "tx": text, "exp": exp, "th": vorschau,
                                "pl": ort ?? NSNull(), "tr": reise, "name": name, "st": 1]
        if let an { d["to"] = an }
        if !markiert.isEmpty { d["tg"] = markiert }
        // fw:false (Freunde dürfen nicht teilen), rp (Repost einer fremden Story) – Ferdinand 16.12.2026, Regeln 23
        for (k, v) in extra { d[k] = v }
        // laufende eigene Stories im Verzeichnis behalten, neue anhängen
        let idx = db.collection("stidx").document(ich)
        var l: [[String: Any]] = []
        if let alt = try? await idx.getDocument(), let liste = alt.data()?["l"] as? [[String: Any]] {
            l = liste.filter { (($0["exp"] as? Timestamp)?.dateValue().timeIntervalSince1970 ?? 0) * 1000 > jetzt }
        }
        l.append(["s": ref.documentID, "exp": exp, "lv": stufe])
        let ortName = String(((ort?["n"] as? String) ?? "").prefix(120))
        let b = db.batch()
        b.setData(d, forDocument: ref)
        b.setData(["l": l], forDocument: idx)
        for u in markiert {
            b.setData(["k": "s", "t": ich, "p": ref.documentID, "by": ich, "byn": String(name.prefix(60)), "pl": ortName, "at": Int64(jetzt), "sh": false],
                      forDocument: db.collection("tagIn").document(u).collection("items").document("s_\(ich)_\(ref.documentID)"))
        }
        do {
            try await b.commit()
            return nil
        } catch {
            try? await Storage.storage().reference(withPath: pfad).delete()
            return (error as NSError).code == FirestoreErrorCode.permissionDenied.rawValue
                ? "Story nicht geteilt: keine Berechtigung." : "Story nicht geteilt."
        }
    }
}

/// Freunde auswählen (Markieren, Highlights teilen …): Liste mit Suche, Haken, höchstens `hoechstens`
struct PersonenWahl: View {
    let ich: String
    @Binding var gewaehlt: Set<String>
    let titel: String
    var hoechstens = 20
    @Environment(\.dismiss) private var schliessen
    @State private var suche = ""

    private var freunde: [String] {
        let q = suche.trimmingCharacters(in: .whitespaces).lowercased().replacingOccurrences(of: "@", with: "")
        return FreundeModell.shared.kreis.freunde
            .filter { !Sicherheit.shared.istBlockiert($0) }
            .filter { q.isEmpty || ProfilLader.shared.name($0).lowercased().contains(q) }
            .sorted { ProfilLader.shared.name($0).localizedCaseInsensitiveCompare(ProfilLader.shared.name($1)) == .orderedAscending }
    }

    var body: some View {
        NavigationStack {
            List {
                if freunde.isEmpty {
                    Text(suche.isEmpty ? "Noch keine Freunde." : "Niemand gefunden.").foregroundStyle(Farbe.leise)
                }
                ForEach(freunde, id: \.self) { u in
                    let an = gewaehlt.contains(u)
                    Button {
                        if an { gewaehlt.remove(u) } else if gewaehlt.count < hoechstens { gewaehlt.insert(u) }
                    } label: {
                        HStack(spacing: 12) {
                            ProfilBild(uid: u, groesse: 36)
                            ProfilName(uid: u).foregroundStyle(Farbe.text)
                            Spacer()
                            Image(systemName: an ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(an ? Farbe.akzent : Farbe.leise)
                        }
                    }
                    .accessibilityAddTraits(an ? .isSelected : [])
                }
            }
            .searchable(text: $suche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Suchen")
            .navigationTitle(titel)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) }
            }
            .safeAreaInset(edge: .bottom) {
                Button { schliessen() } label: {
                    Text(gewaehlt.isEmpty ? "Fertig" : "Fertig (\(gewaehlt.count))").frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.glassProminent)
                .padding(.horizontal, 16).padding(.bottom, 8)
            }
        }
    }
}
