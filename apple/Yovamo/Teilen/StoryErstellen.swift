import SwiftUI
import PhotosUI
import FirebaseFirestore
import FirebaseStorage
import YovamoKern

// Zuständig: Thread „Stories und Ankündigen in der iPhone-App bauen“ (übernommen vom Fotos/Profil-Thread, 22935e87).
// Wie die Web-App (09d-stories.js stNew/stFile/stPost):
// Bild lange Seite 1440 px (JPEG 0,82, ≤ 650 KB) als Datei `stories/{ich}/{sid}` in Storage mit Sichtbarkeit in den Metadaten
// (by, lv, exp, to, tg – Storage-Regeln lesen höchstens 2 Dokumente), Vorschau 220 px als `th` im Dokument.
// Dann in einem Schritt: `stories/{ich}/items/{sid}` {by, lv, at, tx, exp, th, pl, tr, name, st: 1, tg?},
// Verzeichnis `stidx/{ich}` {l: [{s, exp, lv}]} (nur laufende) und je Markierter `tagIn/{u}/items/s_{ich}_{sid}`.
// Wer sieht sie: Freunde („f“) oder bei Creator-Konten Freunde + Abonnenten („a“). Dauer 24/48 h aus Einstellungen › Privatsphäre.

struct StoryErstellen: View {
    let ich: String
    @Environment(\.dismiss) private var schliessen
    @State private var auswahl: PhotosPickerItem?
    @State private var waehlen = false
    @State private var bild: UIImage?
    @State private var gross: Data?
    @State private var klein: Data?
    @State private var text = ""
    @State private var stufe = "f"
    @State private var markiert: Set<String> = []
    @State private var markieren = false
    @State private var arbeitet = false
    @State private var fehler: String?

    private var creator: Bool { ProfilLader.shared.profil(ich)?.creator == true }
    private var stunden: Int { UserDefaults.standard.integer(forKey: "rp-stdur-\(ich)") == 24 ? 24 : 48 }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    vorschau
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
                .disabled(gross == nil || arbeitet)
                .padding(.horizontal, 16).padding(.bottom, 8)
            }
            .photosPicker(isPresented: $waehlen, selection: $auswahl, matching: .images)
            .onChange(of: auswahl) { _, neu in
                guard let neu else { return }
                auswahl = nil
                Task { await laden(neu) }
            }
            .sheet(isPresented: $markieren) {
                PersonenWahl(ich: ich, gewaehlt: $markiert, titel: "Personen markieren", hoechstens: 20)
            }
        }
        .onAppear { stufe = creator ? "a" : "f"; if bild == nil { waehlen = true } }
    }

    @ViewBuilder private var vorschau: some View {
        if let bild {
            Image(uiImage: bild)
                .resizable().scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: 420)
                .clipShape(RoundedRectangle(cornerRadius: 18))
                .overlay(alignment: .bottom) {
                    if !text.isEmpty {
                        Text(text).font(.headline).foregroundStyle(.white).shadow(radius: 3).padding(12)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    Button("Ändern") { waehlen = true }.buttonStyle(.glass).padding(10)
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

    private var einstellungen: some View {
        VStack(alignment: .leading, spacing: 12) {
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
            Picker("Wer sieht die Story", selection: $stufe) {
                Text("Freunde").tag("f")
                if creator { Text("Freunde + Abonnenten").tag("a") }
            }
            .pickerStyle(.segmented)
            Label("Sichtbar \(stunden) h · danach nur in deinem Archiv", systemImage: "clock")
                .font(.footnote).foregroundStyle(Farbe.leise)
        }
        .padding(14)
        .glassEffect(.regular, in: .rect(cornerRadius: 18))
    }

    private func laden(_ item: PhotosPickerItem) async {
        arbeitet = true
        defer { arbeitet = false }
        guard let d = try? await item.loadTransferable(type: Data.self), let b = UIImage(data: d),
              let g = Self.jpeg(b, kante: 1440, guete: 0.82, hoechstens: 650_000), let k = Self.jpeg(b, kante: 220, guete: 0.62, hoechstens: nil) else {
            fehler = "Foto konnte nicht gelesen werden."
            return
        }
        bild = UIImage(data: g)
        gross = g; klein = k; fehler = nil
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

    private func teilen() async {
        guard let gross, let klein else { return }
        let tx = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if Wortfilter.anstoessig(tx) { fehler = Wortfilter.hinweis; return }
        arbeitet = true
        defer { arbeitet = false }
        let name = ProfilLader.shared.profil(ich)?.name ?? ""
        let f = await Self.posten(ich: ich, name: name, jpeg: gross, vorschau: "data:image/jpeg;base64," + klein.base64EncodedString(),
                                  text: String(tx.prefix(200)), stufe: stufe, markiert: Array(markiert.prefix(20)), stunden: stunden)
        if let f { fehler = f } else { schliessen() }
    }

    nonisolated static func posten(ich: String, name: String, jpeg: Data, vorschau: String, text: String, stufe: String,
                                   markiert: [String], stunden: Int) async -> String? {
        let db = Firestore.firestore()
        let ref = db.collection("stories").document(ich).collection("items").document()
        let jetzt = Date().timeIntervalSince1970 * 1000
        let ablauf = jetzt + Double(stunden) * 3_600_000
        let pfad = "stories/\(ich)/\(ref.documentID)"
        let m = StorageMetadata()
        m.contentType = "image/jpeg"
        var md = ["by": ich, "lv": stufe, "exp": String(Int64(ablauf))]
        if !markiert.isEmpty { md["tg"] = markiert.joined(separator: ",") }
        m.customMetadata = md
        do { _ = try await Storage.storage().reference(withPath: pfad).putDataAsync(jpeg, metadata: m) }
        catch { return "Story nicht geteilt: Foto konnte nicht hochgeladen werden." }
        let exp = Timestamp(date: Date(timeIntervalSince1970: ablauf / 1000))
        var d: [String: Any] = ["by": ich, "lv": stufe, "at": Int64(jetzt), "tx": text, "exp": exp, "th": vorschau,
                                "pl": NSNull(), "tr": "", "name": name, "st": 1]
        if !markiert.isEmpty { d["tg"] = markiert }
        // laufende eigene Stories im Verzeichnis behalten, neue anhängen
        let idx = db.collection("stidx").document(ich)
        var l: [[String: Any]] = []
        if let alt = try? await idx.getDocument(), let liste = alt.data()?["l"] as? [[String: Any]] {
            l = liste.filter { (($0["exp"] as? Timestamp)?.dateValue().timeIntervalSince1970 ?? 0) * 1000 > jetzt }
        }
        l.append(["s": ref.documentID, "exp": exp, "lv": stufe])
        let b = db.batch()
        b.setData(d, forDocument: ref)
        b.setData(["l": l], forDocument: idx)
        for u in markiert {
            b.setData(["k": "s", "t": ich, "p": ref.documentID, "by": ich, "byn": String(name.prefix(60)), "pl": "", "at": Int64(jetzt), "sh": false],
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
