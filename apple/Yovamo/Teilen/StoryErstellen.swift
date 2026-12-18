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
    /// schon gewähltes Bild (Chat-Fotoansicht › Teilen › „Als Story posten“, Chat-Thread 18.12.2026)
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
    @State private var markiert: Set<String> = []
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
    @FocusState private var textFokus: Bool

    private var creator: Bool { ProfilLader.shared.profil(ich)?.creator == true }
    private var stunden: Int { UserDefaults.standard.integer(forKey: "rp-stdur-\(ich)") == 24 ? 24 : 48 }
    private var gruppen: [Freundesgruppe] { AnkuendigenModell.shared.gruppen.filter { !$0.mitglieder.isEmpty } }

    var body: some View {
        // Aufbau wie Web „Neue Story“ (stRender): Vollbildseite von rechts, ‹ links, „Teilen“ rechts,
        // Reiter Kamera · Mediathek / Aus meinen Reisen, Vorschau 9:14, Textfeld, Insel „Einstellungen“.
        List {
            Section {
                Picker("Quelle", selection: $quelle) {
                    Label("Kamera · Mediathek", systemImage: "camera").tag("cam")
                    Label("Aus meinen Reisen", systemImage: "suitcase").tag("trip")
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            }
            if quelle == "cam" || bild != nil {
                Section {
                    vorschau
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                }
            }
            if quelle == "trip" && bild == nil {
                reiseFotos
            }
            if bild != nil {
                Section {
                    TextField("Text hinzufügen …", text: $text, axis: .vertical)
                        .lineLimit(1...4)
                        .focused($textFokus)
                        .onChange(of: text) { _, t in if t.count > 200 { text = String(t.prefix(200)) } }
                        .accessibilityLabel("Text auf der Story")
                }
                Section("Einstellungen") { einstellungen }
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
                Button("Fertig") { textFokus = false }.fontWeight(.semibold)
            }
        }
        .fullScreenCover(isPresented: $vollbild) {
            if let bild { StoryEntwurfVoll(bild: bild, text: $text, ort: ort) }
        }
        .navigationTitle("Neue Story")
        .navigationBarTitleDisplayMode(.inline)
        .ohneLeiste()
        // Hauptaktion unten über die volle Breite (Prüfliste apple/README.md Punkt 2); Zurück über ‹ der Seite
        .hauptAktionUnten {
            HauptAktion(titel: arbeitet ? "Teilt …" : "Teilen", symbol: "paperplane") { Task { await teilen() } }
                .disabled(gross == nil || arbeitet || (stufe == "g" && gruppe.isEmpty))
        }
        .photosPicker(isPresented: $waehlen, selection: $auswahl, matching: .images)
        .fullScreenCover(isPresented: $kameraOffen) {
            // gemeinsamer Baustein aus Chat/ChatPlus.swift
            KameraAufnahme { b in
                kameraOffen = false
                if let b { setzen(b) }
            }
            .ignoresSafeArea()
        }
        .onChange(of: auswahl) { _, neu in
            guard let neu else { return }
            auswahl = nil
            Task { await laden(neu) }
        }
        .onChange(of: quelle) { _, q in if q == "trip" { Task { await reisenLaden() } } }
        .sheet(isPresented: $markieren) {
            MarkierenWahl(ich: ich, mitreisende: [], gewaehlt: $markiert, obenTitel: "Du")
        }
        .onAppear {
            stufe = creator ? "a" : "f"
            AnkuendigenModell.shared.starten(ich: ich)
            if let v = TeilenVorschau.story, bild == nil { setzen(v.bild); text = v.text; ort = v.ort }   // Bildvergleich
        }
        .task { await dauerLaden() }
    }

    @ViewBuilder private var vorschau: some View {
        if let bild {
            // Web .st-prev: Breite min(260, 66 %), Seitenverhältnis 9:14, Bild füllt, Text unten links über dem Ort
            Color.clear
                .aspectRatio(9 / 14, contentMode: .fit)
                .frame(maxWidth: 260)
                .overlay { Image(uiImage: bild).resizable().scaledToFill() }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                // Tipp aufs Bild: groß ansehen und Text direkt aufs Bild schreiben (Ferdinand 16.12.)
                .onTapGesture { textFokus = false; vollbild = true }
                .accessibilityAddTraits(.isButton)
                .accessibilityLabel("Story groß ansehen")
                .overlay(alignment: .bottomLeading) {
                    VStack(alignment: .leading, spacing: 8) {
                        if !text.isEmpty {
                            Text(text).font(.system(size: 13)).foregroundStyle(.white)
                                .shadow(color: .black.opacity(0.6), radius: 5, y: 1).lineLimit(4)
                        }
                        if let ort {
                            // wie Web (.stc-loc): Nadel und Name dunkel auf heller Kapsel, nicht Akzentblau
                            Label(ort.name, systemImage: "mappin")
                                .font(.system(size: 13, weight: .semibold)).lineLimit(1)
                                .foregroundStyle(Farbe.text)
                                .padding(.horizontal, 10).frame(height: 28)
                                .glassEffect(.regular, in: Capsule())
                        }
                    }
                    .padding(10)
                }
                .overlay(alignment: .topTrailing) {
                    Group {
                        if quelle == "cam" {
                            Menu("Ändern") { fotoQuelleMenue }
                        } else {
                            Button("Ändern") { self.bild = nil; gross = nil; klein = nil }
                        }
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.6), radius: 5)
                    .padding(12)
                }
                .frame(maxWidth: .infinity)
        } else {
            // Web .st-pick: „Foto aufnehmen oder wählen“ – iOS zeigt im Web dieselbe Auswahl Kamera/Mediathek
            Menu { fotoQuelleMenue } label: {
                VStack(spacing: 8) {
                    Image(systemName: "camera").fein(26).foregroundStyle(Farbe.leise)
                        .frame(width: 56, height: 56).background(Farbe.feld, in: Circle())
                    Text(kameraDa ? "Foto aufnehmen oder wählen" : "Foto wählen").font(.headline).foregroundStyle(Farbe.text)
                    Text(kameraDa ? "Kamera oder Mediathek" : "Aus deiner Mediathek").font(.footnote).foregroundStyle(Farbe.leise)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 28)
                .background(Farbe.feld, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            .overlay { if arbeitet { ProgressView() } }
        }
    }

    /// Kamera nur, wenn das Gerät eine hat und die Freigabe-Beschreibung in der Info.plist steht (wie ChatPlus)
    private var kameraDa: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera) && Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") != nil
    }

    @ViewBuilder private var fotoQuelleMenue: some View {
        if kameraDa { Button("Foto aufnehmen", systemImage: "camera") { kameraOffen = true } }
        Button("Aus Mediathek wählen", systemImage: "photo.on.rectangle") { Task { await MediathekZugriff.beiBedarfFragen(); waehlen = true } }
    }

    /// „Aus meinen Reisen“ (`hlAll`): Fotos je Reise, neueste Reise zuerst
    @ViewBuilder private var reiseFotos: some View {
        if laedtReisen && daten.isEmpty {
            Section { ProgressView().frame(maxWidth: .infinity).padding(.vertical, 30) }.listRowBackground(Color.clear)
        } else if reisen.allSatisfy({ fotos($0).isEmpty }) {
            Section { ContentUnavailableView("Noch keine Fotos in deinen Reisen", systemImage: "camera") }.listRowBackground(Color.clear)
        } else {
            // Web: je Reise Überschrift (Name, Zeitraum), darunter 3 Spalten
            ForEach(reisen.filter { !fotos($0).isEmpty }) { r in
                Section {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 3), spacing: 3) {
                        ForEach(fotos(r).prefix(60)) { f in
                            Button { Task { await reiseFotoWaehlen(r, f) } } label: {
                                Color.clear.aspectRatio(1, contentMode: .fit)
                                    .overlay { FotoFlaeche(quelle: .reise(reise: r.id, foto: f.foto), kante: 130) }
                                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                    .overlay(alignment: .bottomLeading) {
                                        Text(f.name).font(.caption2).foregroundStyle(.white).shadow(radius: 2).lineLimit(1).padding(5)
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(f.name)
                        }
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                } header: {
                    HStack(alignment: .firstTextBaseline) {
                        Text(r.name).font(.headline).foregroundStyle(Farbe.text).textCase(nil)
                        Spacer()
                        Text(r.start.isEmpty ? "" : Ankuendigen.wann(r.start, r.ende)).font(.footnote).foregroundStyle(Farbe.leise).textCase(nil)
                    }
                }
            }
        }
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
        Button { markieren = true } label: {
            zeile("tag", "Personen markieren",
                  markiert.isEmpty ? "Optional – Freunde, die auf dem Foto sind"
                  : markiert.map { $0 == ich ? "Du" : "@" + ProfilLader.shared.name($0) }.sorted().joined(separator: ", "), pfeil: true)
        }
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
            .scrollIndicators(.hidden)
        }
        Toggle(isOn: $teilen) { zeile("square.and.arrow.up", "Freunde dürfen teilen", "In ihrer Story erneut teilen", pfeil: false) }
        zeile("clock", "Sichtbar \(stunden) h", "Danach nur in deinem Archiv · Dauer in Konto › Privatsphäre", pfeil: false)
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
        TextField("Ort aus deinen Reisen suchen", text: $ortFrage)
            .textInputAutocapitalization(.never)
            .padding(.horizontal, 12).frame(height: 38)
            .background(Farbe.feld, in: Capsule())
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
        guard UserDefaults.standard.object(forKey: "rp-stdur-\(ich)") == nil,
              let d = try? await Firestore.firestore().collection("users").document(ich).collection("cfg").document("story").getDocument(),
              let h = (d.data()?["dur"] as? NSNumber)?.intValue else { return }
        UserDefaults.standard.set(h == 24 ? 24 : 48, forKey: "rp-stdur-\(ich)")
    }

    private func reisenLaden() async {
        guard reisen.isEmpty, !laedtReisen else { return }
        laedtReisen = true
        defer { laedtReisen = false }
        reisen = await StoryVerwalten.eigeneReisen(ich).filter { !$0.istBeobachter(ich) }.sorted { $0.start > $1.start }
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
    }

    private func setzen(_ b: UIImage) {
        guard let g = Self.jpeg(b, kante: 1440, guete: 0.82, hoechstens: 650_000), let k = Self.jpeg(b, kante: 220, guete: 0.62, hoechstens: nil) else {
            fehler = "Foto konnte nicht gelesen werden."
            return
        }
        bild = UIImage(data: g)
        gross = g; klein = k; fehler = nil
    }

    /// Foto aus einer Reise (`stTripPick`): Ort und Reisename werden angeheftet
    private func reiseFotoWaehlen(_ r: ReiseKopf, _ f: Sichtbarkeit.ReiseFoto) async {
        arbeitet = true
        defer { arbeitet = false }
        guard let b = await FotoLader.shared.bild(reise: r.id, foto: f.foto) else { fehler = "Foto konnte nicht geladen werden."; return }
        setzen(b)
        reiseName = r.name
        if let d = daten[r.id], let p = Reise(id: r.id, roh: d).orte[Sichtbarkeit.wurzel(d, f.ort)], let la = p.breite, let lo = p.laenge {
            ort = StoryOrt(name: p.name.isEmpty ? "Ort" : p.name, kategorie: p.kategorie.isEmpty ? "sight" : p.kategorie,
                           breite: la, laenge: lo, adresse: p.adresse ?? "", reise: r.name)
        }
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
        let f = await Self.posten(ich: ich, name: name, jpeg: gross, vorschau: "data:image/jpeg;base64," + klein.base64EncodedString(),
                                  text: String(tx.prefix(200)), stufe: stufe, markiert: Array(markiert.prefix(20)), stunden: stunden,
                                  ort: ort?.felder, reise: ort?.reise ?? reiseName, an: an.map { Array($0.prefix(200)) },
                                  extra: teilen ? [:] : ["fw": false])
        if let f { fehler = f } else { schliessen() }
    }

    nonisolated static func posten(ich: String, name: String, jpeg: Data, vorschau: String, text: String, stufe: String,
                                   markiert: [String], stunden: Int, ort: [String: Any]? = nil, reise: String = "", an: [String]? = nil,
                                   extra: [String: Any] = [:]) async -> String? {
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

/// Neue Story groß: so, wie andere sie sehen (Bild füllt, Text unten links wie StoryAnsicht, Ort-Kapsel),
/// „Aa“ bzw. Tipp aufs Bild schreibt den Text direkt auf das Bild; Fertig/× schließt, nach unten wischen ebenso.
struct StoryEntwurfVoll: View {
    let bild: UIImage
    @Binding var text: String
    let ort: StoryOrt?
    @Environment(\.dismiss) private var schliessen
    @State private var schreibt = false
    @State private var entwurf = ""
    @State private var zug: CGFloat = 0
    @FocusState private var fokus: Bool

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            Color.clear
                .overlay { Image(uiImage: bild).resizable().scaledToFill() }
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .ignoresSafeArea(.container, edges: .bottom)
                .overlay(alignment: .bottom) {
                    LinearGradient(colors: [.clear, .black.opacity(0.45)], startPoint: .top, endPoint: .bottom)
                        .frame(height: 220).allowsHitTesting(false)
                }
                .overlay(alignment: .bottomLeading) {
                    if !schreibt {
                        VStack(alignment: .leading, spacing: 10) {
                            if !text.isEmpty {
                                Text(text).font(.system(size: 15.5)).foregroundStyle(.white)
                                    .shadow(color: .black.opacity(0.55), radius: 6, y: 1)
                            }
                            if let ort {
                                Label(ort.name, systemImage: "mappin")
                                    .font(.system(size: 14, weight: .semibold)).lineLimit(1)
                                    .foregroundStyle(Farbe.text)
                                    .padding(.horizontal, 12).frame(height: 32)
                                    .glassEffect(.regular, in: Capsule())
                            }
                        }
                        .padding(.horizontal, 16).padding(.bottom, 40)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .contentShape(Rectangle())
                .onTapGesture { if schreibt { fertig() } else { anfangen() } }
                .offset(y: zug)
                .gesture(DragGesture(minimumDistance: 12)
                    .onChanged { g in if !schreibt { zug = max(0, g.translation.height) } }
                    .onEnded { g in
                        if !schreibt && (g.translation.height > 120 || g.predictedEndTranslation.height > 300) { schliessen() }
                        else { withAnimation(Bewegung.bereich) { zug = 0 } }
                    })
            if schreibt {
                // Schreiben direkt auf dem Bild wie Instagram „Aa“: abgedunkelt, Text weiß mittig
                Color.black.opacity(0.35).ignoresSafeArea().onTapGesture { fertig() }
                TextField("", text: $entwurf, prompt: Text("Text eingeben …").foregroundStyle(.white.opacity(0.7)), axis: .vertical)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white).tint(.white)
                    .multilineTextAlignment(.center)
                    .lineLimit(1...8)
                    .focused($fokus)
                    .shadow(color: .black.opacity(0.5), radius: 6, y: 1)
                    .padding(.horizontal, 28)
                    .onChange(of: entwurf) { _, t in if t.count > 200 { entwurf = String(t.prefix(200)) } }
                    .accessibilityLabel("Text auf der Story")
            }
        }
        .overlay(alignment: .top) {
            HStack {
                if schreibt {
                    Spacer()
                    Button("Fertig") { fertig() }
                        .font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 16).frame(height: 40)
                        .glassEffect(.regular.interactive(), in: Capsule())
                } else {
                    Button { anfangen() } label: {
                        Text("Aa").font(.system(size: 18, weight: .semibold)).frame(width: 44, height: 44)
                    }
                    .foregroundStyle(.white).glassEffect(.regular.interactive(), in: Circle())
                    .accessibilityLabel("Text schreiben")
                    Spacer()
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").font(.system(size: 17, weight: .semibold)).frame(width: 44, height: 44) }
                        .foregroundStyle(.white).tint(.white).glassEffect(.regular.interactive(), in: Circle())
                }
            }
            .padding(.horizontal, 16).padding(.top, 8)
            .offset(y: zug)
        }
        .statusBarHidden(!schreibt)
        .presentationBackground(.black)
    }

    private func anfangen() { entwurf = text; withAnimation(Bewegung.bereich) { schreibt = true }; fokus = true }
    private func fertig() {
        text = String(entwurf.trimmingCharacters(in: .whitespacesAndNewlines).prefix(200))
        fokus = false
        withAnimation(Bewegung.bereich) { schreibt = false }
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
