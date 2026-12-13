import SwiftUI
import FirebaseFirestore
import FirebaseStorage
import YovamoKern

// Zuständig: Thread „Stories und Ankündigen in der iPhone-App bauen“.
// Alles Schreibende rund um eine Story nach dem Posten, wie die Web-App (09d-stories.js):
// Gesehen/Herz (`stMarkSeen`/`stLike` → stories/{besitzer}/items/{sid}/v/{ich} = {at, name, lk}), Antwort in den Chat (`stReply`, msg.sr),
// Gesehen-Liste der eigenen Story (`stViews`), Zu Highlight (`stHlPanel`/`stHlAdd`/`stHlNew`), Löschen (`stDel`).

enum StoryVerwalten {
    private static var db: Firestore { Firestore.firestore() }
    private static func items(_ u: String) -> CollectionReference { db.collection("stories").document(u).collection("items") }

    /// gesehen (einmal je Story) bzw. Herz an/aus; nur fremde Stories (Regel: vid != owner)
    static func gesehen(besitzer: String, sid: String, ich: String, herz: Bool? = nil) {
        guard !ich.isEmpty, besitzer != ich, !sid.isEmpty else { return }
        var d: [String: Any] = ["at": Int64(Date().timeIntervalSince1970 * 1000), "name": ProfilLader.shared.profil(ich)?.name ?? ""]
        if let herz { d["lk"] = herz }
        items(besitzer).document(sid).collection("v").document(ich).setData(d, merge: true)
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

    /// eigene Story löschen: Dokument, großes Bild (Firestore img/0 bzw. Storage), Verzeichnis, Highlights, Markierungen
    static func loeschen(ich: String, sid: String, reisen: [ReiseKopf]) async {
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
    @Environment(\.dismiss) private var schliessen
    @State private var liste: [Eintrag]?

    nonisolated struct Eintrag: Identifiable, Hashable { let id: String; let at: Double; let name: String; let herz: Bool }

    var body: some View {
        NavigationStack {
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
            .navigationTitle(liste.map { "\($0.count) gesehen" } ?? "Gesehen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } } }
        }
        .presentationDetents([.medium, .large])
        .task {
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
        NavigationStack {
            List {
                Button { neu = true } label: {
                    Label("Neues Highlight", systemImage: "plus.circle").foregroundStyle(Farbe.akzent)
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
                                if let q = h.titelbild { FotoFlaeche(quelle: q, kante: 44) } else { Farbe.feld }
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
            .navigationTitle("Zu Highlight hinzufügen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } } }
        }
        .presentationDetents([.medium, .large])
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
