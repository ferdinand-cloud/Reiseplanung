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
    @Environment(\.dismiss) private var schliessen
    @State private var quelle = "cam"
    @State private var auswahl: PhotosPickerItem?
    @State private var waehlen = false
    @State private var bild: UIImage?
    @State private var gross: Data?
    @State private var klein: Data?
    @State private var text = ""
    @State private var stufe = "f"
    @State private var gruppe = ""
    @State private var markiert: Set<String> = []
    @State private var markieren = false
    @State private var ort: StoryOrt?
    @State private var reiseName = ""
    @State private var ortWahl = false
    @State private var arbeitet = false
    @State private var fehler: String?
    @State private var reisen: [ReiseKopf] = []
    @State private var daten: [String: JSONWert] = [:]
    @State private var laedtReisen = false

    private var creator: Bool { ProfilLader.shared.profil(ich)?.creator == true }
    private var stunden: Int { UserDefaults.standard.integer(forKey: "rp-stdur-\(ich)") == 24 ? 24 : 48 }
    private var gruppen: [Freundesgruppe] { AnkuendigenModell.shared.gruppen.filter { !$0.mitglieder.isEmpty } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if bild == nil {
                        Picker("Quelle", selection: $quelle) {
                            Label("Mediathek", systemImage: "photo").tag("cam")
                            Label("Aus meinen Reisen", systemImage: "suitcase").tag("trip")
                        }
                        .pickerStyle(.segmented)
                    }
                    if quelle == "trip" && bild == nil { reiseFotos } else { vorschau }
                    if bild != nil {
                        TextField("Text hinzufügen …", text: $text, axis: .vertical)
                            .lineLimit(1...4)
                            .padding(12)
                            .glassEffect(.regular, in: .rect(cornerRadius: 16))
                            .onChange(of: text) { _, t in if t.count > 200 { text = String(t.prefix(200)) } }
                        einstellungen
                    }
                    if let fehler { Text(fehler).font(.footnote).foregroundStyle(Farbe.loeschen) }
                }
                .padding(16)
            }
            .background(Farbe.grund)
            .navigationTitle("Neue Story")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } }
            }
            .safeAreaInset(edge: .bottom) {
                Button { Task { await teilen() } } label: {
                    Group { if arbeitet { ProgressView() } else { Text("Teilen") } }
                        .frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.glassProminent)
                .disabled(gross == nil || arbeitet || (stufe == "g" && gruppe.isEmpty))
                .padding(.horizontal, 16).padding(.bottom, 8)
            }
            .photosPicker(isPresented: $waehlen, selection: $auswahl, matching: .images)
            .onChange(of: auswahl) { _, neu in
                guard let neu else { return }
                auswahl = nil
                Task { await laden(neu) }
            }
            .onChange(of: quelle) { _, q in if q == "trip" { Task { await reisenLaden() } } }
            .sheet(isPresented: $markieren) {
                PersonenWahl(ich: ich, gewaehlt: $markiert, titel: "Personen markieren", hoechstens: 20)
            }
            .sheet(isPresented: $ortWahl) {
                StoryOrtWahl(orte: orteAusReisen, gewaehlt: $ort)
            }
        }
        .onAppear {
            stufe = creator ? "a" : "f"
            AnkuendigenModell.shared.starten(ich: ich)
            if bild == nil && quelle == "cam" { waehlen = true }
        }
        .task { await dauerLaden() }
    }

    @ViewBuilder private var vorschau: some View {
        if let bild {
            Image(uiImage: bild)
                .resizable().scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: 420)
                .clipShape(RoundedRectangle(cornerRadius: 18))
                .overlay(alignment: .bottomLeading) {
                    VStack(alignment: .leading, spacing: 4) {
                        if let ort { Label(ort.name, systemImage: "mappin").font(.system(size: 13, weight: .semibold)) }
                        if !text.isEmpty { Text(text).font(.system(size: 15)) }
                    }
                    .foregroundStyle(.white).shadow(color: .black.opacity(0.55), radius: 5).padding(12)
                }
                .overlay(alignment: .topTrailing) {
                    Button("Ändern") {
                        if quelle == "cam" { waehlen = true } else { self.bild = nil; gross = nil; klein = nil }
                    }
                    .buttonStyle(.glass).padding(10)
                }
        } else {
            Button { waehlen = true } label: {
                VStack(spacing: 8) {
                    Image(systemName: "photo.on.rectangle").font(.largeTitle)
                    Text("Foto wählen").font(.headline)
                    Text("Aus deiner Mediathek").font(.footnote).foregroundStyle(Farbe.leise)
                }
                .frame(maxWidth: .infinity, minHeight: 260)
                .glassEffect(.regular, in: .rect(cornerRadius: 18))
            }
            .buttonStyle(.plain)
        }
    }

    /// „Aus meinen Reisen“ (`hlAll`): Fotos je Reise, neueste Reise zuerst
    @ViewBuilder private var reiseFotos: some View {
        if laedtReisen && daten.isEmpty {
            ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
        } else if reisen.allSatisfy({ fotos($0).isEmpty }) {
            ContentUnavailableView("Noch keine Fotos in deinen Reisen", systemImage: "camera")
        } else {
            LazyVStack(alignment: .leading, spacing: 14) {
                ForEach(reisen) { r in
                    let l = fotos(r)
                    if !l.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(r.name).font(.headline)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 4)], spacing: 4) {
                                ForEach(l.prefix(60)) { f in
                                    Button { Task { await reiseFotoWaehlen(r, f) } } label: {
                                        FotoFlaeche(quelle: .reise(reise: r.id, foto: f.foto), kante: 110)
                                            .aspectRatio(1, contentMode: .fit)
                                            .clipShape(RoundedRectangle(cornerRadius: 8))
                                            .overlay(alignment: .bottomLeading) {
                                                Text(f.name).font(.caption2).foregroundStyle(.white).shadow(radius: 2).lineLimit(1).padding(5)
                                            }
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(f.name)
                                }
                            }
                        }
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

    private var einstellungen: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                Task { await reisenLaden() }
                ortWahl = true
            } label: {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Ort anheften").foregroundStyle(Farbe.text)
                        Text(ort.map { $0.name + ($0.reise.isEmpty ? "" : " · " + $0.reise) } ?? "Optional – andere können ihn antippen")
                            .font(.footnote).foregroundStyle(Farbe.leise).lineLimit(1)
                    }
                } icon: { Image(systemName: "mappin") }
            }
            Divider()
            Button { markieren = true } label: {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Personen markieren").foregroundStyle(Farbe.text)
                        Text(markiert.isEmpty ? "Optional – Freunde, die auf dem Foto sind"
                             : markiert.map { "@" + ProfilLader.shared.name($0) }.sorted().joined(separator: ", "))
                            .font(.footnote).foregroundStyle(Farbe.leise).lineLimit(2)
                    }
                } icon: { Image(systemName: "person.crop.square") }
            }
            Divider()
            Text("Wer sieht die Story").font(.subheadline.weight(.semibold))
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    kapsel("Freunde", stufe == "f") { stufe = "f" }
                    if creator { kapsel("Freunde + Abonnenten", stufe == "a") { stufe = "a" } }
                    ForEach(gruppen) { g in
                        kapsel(g.name, stufe == "g" && gruppe == g.id) { stufe = "g"; gruppe = g.id }
                    }
                }
            }
            .scrollIndicators(.hidden)
            Label("Sichtbar \(stunden) h · danach nur in deinem Archiv", systemImage: "clock")
                .font(.footnote).foregroundStyle(Farbe.leise)
        }
        .padding(14)
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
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
                                  ort: ort?.felder, reise: ort?.reise ?? reiseName, an: an.map { Array($0.prefix(200)) })
        if let f { fehler = f } else { schliessen() }
    }

    nonisolated static func posten(ich: String, name: String, jpeg: Data, vorschau: String, text: String, stufe: String,
                                   markiert: [String], stunden: Int, ort: [String: Any]? = nil, reise: String = "", an: [String]? = nil) async -> String? {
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

/// Ort anheften: Orte aus eigenen Reisen mit Suche (`stPlResHTML`)
struct StoryOrtWahl: View {
    let orte: [StoryOrt]
    @Binding var gewaehlt: StoryOrt?
    @Environment(\.dismiss) private var schliessen
    @State private var suche = ""

    var body: some View {
        let q = suche.trimmingCharacters(in: .whitespaces).lowercased()
        let l = orte.filter { q.isEmpty || $0.name.lowercased().contains(q) }.prefix(80)
        NavigationStack {
            List {
                if gewaehlt != nil {
                    Button { gewaehlt = nil; schliessen() } label: { Label("Keinen Ort anheften", systemImage: "xmark") }
                }
                if l.isEmpty { Text(orte.isEmpty ? "Lädt deine Orte …" : "Kein Ort gefunden.").foregroundStyle(Farbe.leise) }
                ForEach(Array(l)) { o in
                    Button { gewaehlt = o; schliessen() } label: {
                        HStack(spacing: 10) {
                            Image(systemName: Kategorie.symbol(o.kategorie)).foregroundStyle(Farbe.leise).frame(width: 24)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(o.name).foregroundStyle(Farbe.text)
                                if !o.reise.isEmpty { Text(o.reise).font(.caption).foregroundStyle(Farbe.leise) }
                            }
                            Spacer()
                            if gewaehlt?.id == o.id { Image(systemName: "checkmark").foregroundStyle(Farbe.akzent) }
                        }
                    }
                }
            }
            .searchable(text: $suche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Ort aus deinen Reisen suchen")
            .navigationTitle("Ort anheften")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } } }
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
                ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } }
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
