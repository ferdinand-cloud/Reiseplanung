import SwiftUI
import FirebaseFirestore
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“.
// Reiter „Gemeinsam“ im Profil eines Freundes wie die Web-App (09b-profil-fremd.js `pfoGemHTML`):
// „Gemeinsame Reisen“ (meine Reisen, in denen die Person Mitreisende ist) und „Ihr beide wart hier“.

/// Eigenes Ziel statt `ReiseKopf`: das kennt nur ein Teil der Stapel, aus Chat und Entdecken tat der Tipp sonst nichts
nonisolated struct GemeinsameReiseZiel: Hashable { let kopf: ReiseKopf }

struct GemeinsamReiter: View {
    let uid: String
    let ich: String
    let beitraege: [Beitrag]
    @State private var reisen: [ReiseKopf] = []
    @State private var orte: [ProfilGemeinsam.Ort] = []
    @State private var laedt = true

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Gemeinsame Reisen").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise)
            if laedt {
                LadeUmriss(zeilen: 2)
            } else if reisen.isEmpty {
                ProfilLeer(text: "Ihr wart noch auf keiner gemeinsamen Reise.")
            } else {
                VStack(spacing: 0) {
                    ForEach(reisen) { r in
                        NavigationLink(value: GemeinsameReiseZiel(kopf: r)) {
                            HStack(spacing: 12) {
                                Image(systemName: "suitcase").fein(17).foregroundStyle(Farbe.text)
                                    .frame(width: 32, height: 32).background(Farbe.feld, in: .circle)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(r.name.isEmpty ? "Reise" : r.name).font(.system(size: 15.5, weight: .semibold)).foregroundStyle(Farbe.text)
                                    Text(reiseZeitKurz(r)).font(.system(size: 13)).foregroundStyle(Farbe.leise)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise)
                            }
                            .padding(.horizontal, 14).padding(.vertical, 10)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        if r.id != reisen.last?.id { Divider().padding(.leading, 58) }
                    }
                }
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
            }
            Text("Ihr beide wart hier").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise).padding(.top, 8)
            let beide = ProfilGemeinsam.beideHier(beitraege, meine: orte)
            if laedt {
                LadeUmriss(zeilen: 1)
            } else if beide.isEmpty {
                ProfilLeer(text: "Noch kein Ort, an dem ihr beide wart.")
            } else {
                BeitragsTipps(beitraege: beide)
            }
        }
        .task(id: uid) { await laden() }
    }

    /// meine Reisen (members enthält mich) einmal lesen, wie S.trips der Web-App
    private func laden() async {
        guard FirebaseStart.an else { laedt = false; return }
        let s = try? await Firestore.firestore().collection("trips").whereField("members", arrayContains: ich).getDocuments()
        var gem: [ReiseKopf] = []
        var o: [ProfilGemeinsam.Ort] = []
        for d in s?.documents ?? [] {
            let k = ReiseKopf(id: d.documentID, felder: d.data())
            guard !k.geloescht, !k.istZiel else { continue }
            if k.mitglieder.contains(uid) { gem.append(k) }
            if let j = d.data()["json"] as? String, let roh = try? JSONWert(jsonText: j) { o += ProfilGemeinsam.orte(roh) }
        }
        reisen = gem.sorted { $0.start > $1.start }
        orte = o
        laedt = false
    }
}
