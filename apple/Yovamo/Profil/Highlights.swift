import SwiftUI
import Observation
import FirebaseFirestore
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“.
// Eigene Highlights wie die Web-App (09c-highlights.js, Ferdinand 07.12.2026): nur selbst erstellte Kreise, neueste links, Antippen = Story.
// Eigene: Original `users/{ich}/hls/{id}` = {n, it:[{t, p, ph}], cov, vis, at, upd} (t = Reise-ID oder „st“ für eine Story).
// Andere: veröffentlichte Kopie `hls/{uid}/items/{id}_f|_a` mit `lv` (Freunde „f“, sonst „a“) = {n, ph:[{u, n, tr, cov}], upd}.

nonisolated struct Highlight: Identifiable, Hashable {
    let id: String
    let name: String
    let bilder: [StoryBild]
    let titelbild: FotoQuelle?
    let um: Double
}

@MainActor
@Observable
final class HighlightsModell {
    private(set) var liste: [Highlight] = []
    private(set) var geladen = false
    @ObservationIgnored private var horcher: ListenerRegistration?
    @ObservationIgnored private var schluessel = ""

    func laden(uid: String, ich: String, freund: Bool) {
        let k = "\(uid)|\(freund)"
        guard k != schluessel, FirebaseStart.an else { return }
        schluessel = k
        horcher?.remove()
        let db = Firestore.firestore()
        if uid == ich {
            horcher = db.collection("users").document(ich).collection("hls").addSnapshotListener { [weak self] q, _ in
                MainActor.assumeIsolated {
                    self?.antwort(q?.documents.compactMap { Self.eigenes($0.documentID, $0.data(), ich: ich) })
                }
            }
        } else {
            horcher = db.collection("hls").document(uid).collection("items").whereField("lv", isEqualTo: freund ? "f" : "a")
                .addSnapshotListener { [weak self] q, _ in
                    MainActor.assumeIsolated {
                        self?.antwort(q?.documents.compactMap { Self.veroeffentlicht($0.documentID, $0.data()) })
                    }
                }
        }
    }

    /// Fehler (nil): letzten Stand behalten, aber nicht endlos laden
    private func antwort(_ l: [Highlight]?) {
        if let l { setzen(l) } else if !geladen { geladen = true }
    }

    private func setzen(_ l: [Highlight]) {
        liste = l.filter { !$0.bilder.isEmpty }.sorted { $0.um > $1.um }
        geladen = true
    }

    func stoppen() {
        horcher?.remove()
        horcher = nil
        schluessel = ""
    }

    private static func eigenes(_ id: String, _ v: [String: Any], ich: String) -> Highlight? {
        let it = v["it"] as? [[String: Any]] ?? []
        let cov = v["cov"] as? String ?? ""
        var titel: FotoQuelle?
        let bilder: [StoryBild] = it.compactMap { x in
            guard let t = x["t"] as? String, let ph = x["ph"] as? String, !t.isEmpty, !ph.isEmpty else { return nil }
            let p = x["p"] as? String ?? ""
            let q: FotoQuelle = t == "st" ? .story(von: ich, story: p) : .reise(reise: t, foto: ph)
            if ph == cov { titel = q }
            return StoryBild(quelle: q)
        }
        let um = (v["upd"] as? NSNumber)?.doubleValue ?? (v["at"] as? NSNumber)?.doubleValue ?? 0
        return Highlight(id: id, name: v["n"] as? String ?? "", bilder: bilder, titelbild: titel ?? bilder.first?.quelle, um: um)
    }

    private static func veroeffentlicht(_ id: String, _ v: [String: Any]) -> Highlight? {
        let ph = v["ph"] as? [[String: Any]] ?? []
        var titel: FotoQuelle?
        let bilder: [StoryBild] = ph.compactMap { x in
            guard let u = x["u"] as? String, !u.isEmpty else { return nil }
            let q = FotoQuelle.daten(u)
            if x["cov"] as? Bool == true { titel = q }
            let n = (x["n"] as? String ?? "").trimmingCharacters(in: .whitespaces)
            return StoryBild(quelle: q, text: nil, ort: n.isEmpty ? nil : n)
        }
        let um = (v["upd"] as? NSNumber)?.doubleValue ?? (v["at"] as? NSNumber)?.doubleValue ?? 0
        return Highlight(id: id, name: v["n"] as? String ?? "", bilder: bilder, titelbild: titel ?? bilder.first?.quelle, um: um)
    }
}

/// Kreis-Reihe im Profil (neueste links). Leer = nichts anzeigen.
struct HighlightsLeiste: View {
    let uid: String
    let ich: String
    let freund: Bool
    /// eigene Reisen: dann „Neu“-Kreis und Bearbeiten/Löschen (nur im eigenen Profil)
    var reisen: [ReiseKopf]?
    @State private var modell = HighlightsModell()
    @State private var offen: StoryOeffnen?
    @State private var erstellen: HighlightZiel?
    @State private var loeschen: Highlight?

    nonisolated struct HighlightZiel: Identifiable { let id: String; let bearbeiten: String? }
    private var eigen: Bool { reisen != nil && uid == ich }

    var body: some View {
        Group {
            if !modell.liste.isEmpty || eigen || AnkuendigungsKreise.vorhanden(uid: uid, ich: ich) {
                ScrollView(.horizontal) {
                    HStack(alignment: .top, spacing: 14) {
                        // Reiseankündigungen ganz links in derselben Leiste wie Web (fremdes Profil: zuerst; eigenes: nach „Neu“)
                        if !eigen { AnkuendigungsKreise(uid: uid, ich: ich, inLeiste: true) } // Teilen-Thread
                        if eigen {
                            Button { erstellen = HighlightZiel(id: "neu", bearbeiten: nil) } label: {
                                VStack(spacing: 5) {
                                    // Web .hl-new: grau gefüllt, gestrichelter Rand, Plus im Akzent
                                    Image(systemName: "plus").font(.system(size: 22, weight: .light)).foregroundStyle(Farbe.akzent)
                                        .frame(width: 64, height: 64)
                                        .background(Color(.tertiarySystemFill), in: Circle())
                                        .overlay(Circle().strokeBorder(Farbe.leise.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [3, 3])))
                                        .padding(3)
                                    Text("Neu").font(.system(size: 11.5)).foregroundStyle(Farbe.text)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Neues Highlight")
                        }
                        if eigen { AnkuendigungsKreise(uid: uid, ich: ich, inLeiste: true) } // Teilen-Thread
                        ForEach(modell.liste) { h in
                            Button {
                                let st = modell.liste.map { StoryStapel(id: $0.id, person: uid, titel: $0.name, bilder: $0.bilder) }
                                offen = StoryOeffnen(stapel: st, start: h.id)
                            } label: {
                                VStack(spacing: 5) {
                                    Group {
                                        if let q = h.titelbild {
                                            FotoFlaeche(quelle: q, kante: 64)
                                        } else {
                                            Farbe.feld
                                        }
                                    }
                                    .frame(width: 64, height: 64)
                                    .clipShape(Circle())
                                    .padding(3)
                                    .overlay(Circle().stroke(Farbe.leise.opacity(0.35), lineWidth: 1))
                                    Text(h.name).font(.system(size: 11.5)).foregroundStyle(Farbe.text).lineLimit(1).frame(width: 72)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Highlight \(h.name)")
                            .contextMenu {
                                if eigen {
                                    Button("Bearbeiten", systemImage: "pencil") { erstellen = HighlightZiel(id: h.id, bearbeiten: h.id) }
                                    Button("Löschen", systemImage: "trash", role: .destructive) { loeschen = h }
                                }
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollGrundAus()
                .scrollIndicators(.hidden)
            }
        }
        .task(id: "\(uid)|\(freund)") { modell.laden(uid: uid, ich: ich, freund: freund) }
        .onDisappear { modell.stoppen() }
        .fullScreenCover(item: $offen) { o in
            StoryAnsicht(stapel: o.stapel, aktuell: o.start)
        }
        .sheet(item: $erstellen) { z in
            HighlightErstellen(ich: ich, reisen: reisen ?? [], bearbeiten: z.bearbeiten)
        }
        .alert("Highlight „\(loeschen?.name ?? "")“ löschen?", isPresented: Binding(get: { loeschen != nil }, set: { if !$0 { loeschen = nil } })) {
            Button("Abbrechen", role: .cancel) {}
            Button("Löschen", role: .destructive) {
                if let h = loeschen { Task { await HighlightErstellen.highlightLoeschen(ich: ich, id: h.id) } }
            }
        } message: {
            Text("Die Fotos bleiben in deinen Reisen.")
        }
    }
}
