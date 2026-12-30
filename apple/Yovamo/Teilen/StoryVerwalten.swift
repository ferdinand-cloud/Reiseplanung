import SwiftUI
import FirebaseFirestore
import FirebaseStorage
import YovamoKern

// Zuständig: Thread „Stories und Ankündigen in der iPhone-App bauen“.
// Alles Schreibende rund um eine Story nach dem Posten, wie die Web-App (09d-stories.js):
// Gesehen/Herz (`stMarkSeen`/`stLike` → stories/{besitzer}/items/{sid}/v/{ich} = {at, name, lk}), Antwort in den Chat (`stReply`, msg.sr),
// Gesehen-Liste der eigenen Story (`stViews`), Zu Highlight (`stHlPanel`/`stHlAdd`/`stHlNew`), Löschen (`stDel`).

enum StoryVerwalten {
    private static var db: FirebaseFirestore.Firestore { Firestore.firestore() }
    private static func items(_ u: String) -> CollectionReference { db.collection("stories").document(u).collection("items") }

    /// gesehen (einmal je Story) bzw. Herz an/aus; nur fremde Stories (Regel: vid != owner)
    static func gesehen(besitzer: String, sid: String, ich: String, herz: Bool? = nil) {
        guard !Beispielschutz.an else { return }
        guard !ich.isEmpty, besitzer != ich, !sid.isEmpty else { return }
        var d: [String: Any] = ["at": Int64(Date().timeIntervalSince1970 * 1000), "name": ProfilLader.shared.profil(ich)?.name ?? ""]
        if let herz { d["lk"] = herz; herzen[sid] = herz }
        items(besitzer).document(sid).collection("v").document(ich).setData(d, merge: true)
    }

    /// Eigenes Herz an fremden Stories (je App-Start), damit es nach Schließen/Öffnen bleibt (Ferdinand 16.12.)
    static var herzen: [String: Bool] = [:]

    /// Herz vom Server (`v/{ich}.lk`, Regeln: der Betrachter liest sein eigenes Dokument) wie `stLkLoad`
    static func herzLaden(besitzer: String, sid: String, ich: String) async -> Bool {
        if let h = herzen[sid] { return h }
        guard !ich.isEmpty, besitzer != ich, !sid.isEmpty, FirebaseStart.an else { return false }
        let ref = items(besitzer).document(sid).collection("v").document(ich)
        let an = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            ref.getDocument { s, _ in c.resume(returning: s?.data()?["lk"] as? Bool == true) }
        }
        if herzen[sid] == nil || an { herzen[sid] = an }
        return herzen[sid] ?? an
    }

    /// Antwort auf eine Story: Nachricht im Zweier-Chat mit Vorschau (`sr` = {o, s, th, n}); nur unter Freunden
    static func antworten(ich: String, besitzer: String, sid: String, vorschau: String, ort: String, text: String) async -> Bool {
        let t = ChatSenden.bereinigt(String(text.prefix(500)))
        guard !t.isEmpty, !ich.isEmpty else { return false }
        if Wortfilter.anstoessig(t) { return false }
        var m = ChatSenden.textNachricht(von: ich, text: t, at: ChatLogik.jetztMs())
        m["sr"] = ["o": besitzer, "s": sid, "th": vorschau, "n": ort]
        let g = GespraechModell(cid: ChatKennung.zweier(ich, besitzer))
        return await g.sendenRoh(m, letzteText: String(t.prefix(140)), ich: ich, meinName: ProfilLader.shared.profil(ich)?.name ?? "",
                                 partner: besitzer, partnerName: ProfilLader.shared.name(besitzer))
    }

    /// Fremde Story in der eigenen Story teilen (stRepost, Ferdinand 16.12.2026, Regeln 23): Bild kopieren, rp = {o, s, n}, fw:false (nicht weiter teilbar).
    /// Ankündigungs-Stories gehen über AnkuendigenModell.inStoryTeilen (leitet zusätzlich an alle Freunde weiter).
    static func teilen(ich: String, besitzer: String, sid: String, bild b: StoryBild) async -> String? {
        guard !ich.isEmpty, besitzer != ich, b.teilbar, b.repostVon.isEmpty else { return "Diese Story kann nicht geteilt werden" }
        guard let ui = await FotoLader.shared.bild(.story(von: besitzer, story: sid)), let jpeg = ui.jpegData(compressionQuality: 0.85) else {
            return "Story konnte nicht geteilt werden"
        }
        let name = ProfilLader.shared.profil(ich)?.name ?? ""
        let r = b.roh
        let stunden = UserDefaults.standard.integer(forKey: "rp-stdur-\(ich)") == 24 ? 24 : 48
        var a = StoryAuftrag(ich: ich, um: Date().timeIntervalSince1970 * 1000)
        a.name = name
        a.text = String((r?.text ?? "").prefix(200))
        a.stunden = stunden
        a.ort = StoryOrtLage(r?.pl).map { .init(name: r?.pl?["n"] as? String ?? "", kategorie: $0.kategorie, breite: $0.breite, laenge: $0.laenge, adresse: $0.adresse) }
        a.reise = r?.reise ?? ""
        a.vorschau = b.vorschau
        a.teilbar = false
        a.quelle = .init(besitzer: besitzer, story: sid, name: String((r?.name.isEmpty == false ? r!.name : ProfilLader.shared.name(besitzer)).prefix(60)))
        do {
            try await StorySenden.senden(a, jpeg: jpeg) { _ in }
            return nil
        } catch {
            return StorySenden.abgelehnt(error) ? "Story nicht geteilt: keine Berechtigung." : "Story nicht geteilt."
        }
    }

    /// eigene Story löschen: Dokument, großes Bild (Firestore img/0 bzw. Storage), Verzeichnis, Highlights, Markierungen
    static func loeschen(ich: String, sid: String, reisen: [ReiseKopf]) async {
        guard !Beispielschutz.an else { return }
        // noch nicht oben: nur den Auftrag verwerfen (räumt am Server selbst nach)
        if StoryHochladen.shared.verwerfen(sid) { return }
        let ref = items(ich).document(sid)
        let tg = ((try? await ref.getDocument())?.data()?["tg"] as? [String]) ?? []
        try? await ref.collection("img").document("0").delete()
        try? await ref.delete()
        try? await Storage.storage().reference(withPath: "stories/\(ich)/\(sid)").delete()
        for u in tg { try? await db.collection("tagIn").document(u).collection("items").document("s_\(ich)_\(sid)").delete() }
        let idx = db.collection("stidx").document(ich)
        let jetzt = Date().timeIntervalSince1970 * 1000
        if let alt = try? await idx.getDocument(), let l = alt.data()?["l"] as? [[String: Any]] {
            let neu = l.filter { ($0["s"] as? String) != sid && StoryEintrag.ms($0["exp"]) > jetzt }
            try? await idx.setData(["l": neu])
        }
        var r = reisen
        if r.isEmpty { r = await eigeneReisen(ich) }
        await HighlightErstellen.storyEntfernen(ich: ich, sid: sid, reisen: r)
    }

    /// eigene Reisen (für Highlights: Besitzer und Namen), einmal gelesen
    static func eigeneReisen(_ ich: String) async -> [ReiseKopf] {
        guard let q = try? await db.collection("trips").whereField("members", arrayContains: ich).getDocuments() else { return [] }
        return ReiseKopf.sichtbar(q.documents.map { ReiseKopf(id: $0.documentID, felder: $0.data()) })
    }
}

/// Wer hat meine Story gesehen (nur Besitzer), mit Herz
struct StoryGesehenListe: View {
    let ich: String
    let sid: String
    @State private var liste: [Eintrag]?

    nonisolated struct Eintrag: Identifiable, Hashable { let id: String; let at: Double; let name: String; let herz: Bool }

    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: liste.map { "\($0.count) gesehen" } ?? "Gesehen")
            List {
                if let liste {
                    if liste.isEmpty { Text("Noch hat niemand deine Story gesehen.").foregroundStyle(Farbe.leise) }
                    ForEach(liste) { v in
                        HStack(spacing: 12) {
                            ProfilBild(uid: v.id, groesse: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(ProfilLader.shared.name(v.id).isEmpty ? v.name : ProfilLader.shared.name(v.id)).foregroundStyle(Farbe.text)
                                Text(MitteilungText.vor(v.at, jetzt: Date().timeIntervalSince1970 * 1000)).font(.caption).foregroundStyle(Farbe.leise)
                            }
                            Spacer()
                            if v.herz { Image(systemName: "heart.fill").foregroundStyle(Farbe.loeschen).accessibilityLabel("Gefällt") }
                        }
                    }
                } else {
                    ProgressView().frame(maxWidth: .infinity)
                }
            }
            .listStyle(.plain)
        }
        .bereich()
        .task {
            guard FirebaseStart.an else { liste = []; return }
            let q = try? await Firestore.firestore().collection("stories").document(ich).collection("items").document(sid).collection("v").getDocuments()
            liste = (q?.documents ?? []).map { d in
                let v = d.data()
                return Eintrag(id: d.documentID, at: (v["at"] as? NSNumber)?.doubleValue ?? 0, name: v["name"] as? String ?? "", herz: v["lk"] as? Bool == true)
            }
            .sorted { $0.at > $1.at }
        }
    }
}

/// „Zu Highlight hinzufügen“ in der eigenen Story: vorhandenes Highlight wählen oder neues anlegen (Story ist vorausgewählt)
struct ZuHighlightBereich: View {
    let ich: String
    let sid: String
    @Environment(\.dismiss) private var schliessen
    @State private var modell = HighlightsModell()
    @State private var reisen: [ReiseKopf] = []
    @State private var neu = false
    @State private var arbeitet: String?
    @State private var meldung: String?

    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: "Zu Highlight hinzufügen")
            List {
                // Web: „Neues Highlight“ mit + im grauen Kreis, darunter die Highlights
                Button { neu = true } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "plus").fein(17).foregroundStyle(Farbe.text)
                            .frame(width: 44, height: 44).background(Farbe.feld, in: Circle())
                        Text("Neues Highlight").foregroundStyle(Farbe.text)
                    }
                }
                ForEach(modell.liste) { h in
                    let drin = h.bilder.contains { $0.quelle == .story(von: ich, story: sid) }
                    Button {
                        guard !drin, arbeitet == nil else { return }
                        arbeitet = h.id
                        Task {
                            var r = reisen
                            if r.isEmpty { r = await StoryVerwalten.eigeneReisen(ich) }
                            let f = await HighlightErstellen.storyHinzu(ich: ich, hid: h.id, sid: sid, reisen: r)
                            arbeitet = nil
                            if let f { meldung = f } else { schliessen() }
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Group {
                                if let q = h.titelbild { FotoFlaeche(quelle: q, kante: 44) } else {
                                    Farbe.feld.overlay { Image(systemName: "star").fein(16).foregroundStyle(Farbe.text) }
                                }
                            }
                            .frame(width: 44, height: 44).clipShape(Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                Text(h.name).foregroundStyle(Farbe.text)
                                Text("\(h.bilder.count) \(h.bilder.count == 1 ? "Foto" : "Fotos")").font(.caption).foregroundStyle(Farbe.leise)
                            }
                            Spacer()
                            if arbeitet == h.id { ProgressView() } else if drin { Image(systemName: "checkmark").foregroundStyle(Farbe.akzent) }
                        }
                    }
                    .accessibilityAddTraits(drin ? .isSelected : [])
                }
                if let meldung { Text(meldung).foregroundStyle(Farbe.loeschen) }
            }
        }
        .bereich()
        .task {
            modell.laden(uid: ich, ich: ich, freund: true)
            reisen = await StoryVerwalten.eigeneReisen(ich)
        }
        .onDisappear { modell.stoppen() }
        .sheet(isPresented: $neu, onDismiss: { schliessen() }) {
            HighlightErstellen(ich: ich, reisen: reisen, bearbeiten: nil, vorauswahl: [.story(sid)])
        }
    }
}

/// Story-Archiv (nur für dich, `stArRender`): alle eigenen Stories, auch abgelaufene; Antippen öffnet die Story
/// (dort Gesehen, Zu Highlight, Löschen)
struct StoryArchiv: View {
    let ich: String
    @State private var liste: [StoryEintrag]?
    @State private var offen: StoryOeffnen?

    var body: some View {
        ScrollView {
            if let liste {
                if liste.isEmpty {
                    ContentUnavailableView("Noch keine Stories", systemImage: "archivebox",
                                           description: Text("Abgelaufene Stories bleiben hier, nur du siehst sie."))
                } else {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 3), spacing: 3) {
                        ForEach(liste) { x in
                            Button {
                                offen = StoryOeffnen(stapel: [StoryStapel(id: x.id, person: ich, bilder: [x.bild])], start: x.id)
                            } label: {
                                ZStack(alignment: .bottomLeading) {
                                    if x.an != nil {
                                        LinearGradient(colors: [Farbe.tag(4), Farbe.tag(2)], startPoint: .topLeading, endPoint: .bottomTrailing)
                                            .overlay { Image(systemName: "airplane").font(.title2).foregroundStyle(.white) }
                                    } else {
                                        FotoFlaeche(quelle: x.bild.quelle, kante: 140)
                                    }
                                    Text(Date(timeIntervalSince1970: x.um / 1000).formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "de_DE"))))
                                        .font(.caption2.weight(.semibold)).foregroundStyle(.white).shadow(radius: 2).padding(5)
                                }
                                .aspectRatio(9 / 16, contentMode: .fill)
                                .clipped()
                                .opacity(x.laeuft ? 1 : 0.8)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Story vom \(Date(timeIntervalSince1970: x.um / 1000).formatted(date: .abbreviated, time: .omitted))\(x.laeuft ? ", läuft noch" : "")")
                        }
                    }
                    .padding(.horizontal, 3)
                }
            } else {
                ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
            }
        }
        .scrollGrundAus()
        .navigationTitle("Story-Archiv")
        .navigationBarTitleDisplayMode(.inline)
        .task { await laden() }
        .fullScreenCover(item: $offen, onDismiss: { Task { await laden() } }) { o in
            StoryAnsicht(stapel: o.stapel, aktuell: o.start)
        }
    }

    private func laden() async {
        guard FirebaseStart.an else { liste = []; return }
        let q = try? await Firestore.firestore().collection("stories").document(ich).collection("items")
            .order(by: "at", descending: true).limit(to: 200).getDocuments()
        liste = (q?.documents ?? []).map { StoryEintrag(id: $0.documentID, von: ich, felder: $0.data()) }
    }
}
