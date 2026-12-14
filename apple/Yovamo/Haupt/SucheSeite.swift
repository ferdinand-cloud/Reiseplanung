import SwiftUI
import MapKit
import FirebaseFirestore
import YovamoKern

/// Such-Reiter (runder Knopf der iOS-26-Leiste). Fotos-Thread (docs/funktionen/07 Nr. 2, 7.2) nach renderGs der Web-App:
/// Personen (Benutzername), Reisen, Orte in deinen Reisen – darunter Orte über Apples Suche (Treffer auf der Karte).
struct SucheSeite: View {
    let uid: String
    let reisen: ReisenModell
    let gewaehlt: (OrtTreffer) -> Void
    @State private var modell = OrtSucheModell()
    @State private var personen: [String] = []
    @State private var personenLaedt = false
    @Environment(\.reiseAufKarte) private var reiseAufKarte

    var body: some View {
        let q = modell.text.trimmingCharacters(in: .whitespaces)
        let rs = AppSuche.reisen(reisen.reisen, q)
        let os = AppSuche.orte(reisen.reisen, q)
        NavigationStack {
            List {
                if !personen.isEmpty {
                    Section("Personen · \(personen.count)") {
                        ForEach(personen, id: \.self) { p in
                            NavigationLink(value: ProfilZiel(uid: p)) {
                                HStack(spacing: 12) {
                                    ProfilBild(uid: p, groesse: 40)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("@" + ProfilLader.shared.name(p)).font(.system(size: 15.5, weight: .medium))
                                        Text(FreundeModell.shared.kreis.freunde.contains(p) ? "Freund" : "Profil ansehen")
                                            .font(.footnote).foregroundStyle(Farbe.leise)
                                    }
                                }
                            }
                        }
                    }
                }
                if !rs.isEmpty {
                    Section("Reisen · \(rs.count)") {
                        ForEach(rs) { k in
                            NavigationLink(value: k) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(k.name.isEmpty ? "Reise" : k.name).font(.system(size: 15.5, weight: .medium))
                                    let teile = [Zeitraum.text(start: k.start, ende: k.ende), k.beobachter.contains(uid) ? "beobachtet" : nil].compactMap { $0 }
                                    if !teile.isEmpty { Text(teile.joined(separator: " · ")).font(.footnote).foregroundStyle(Farbe.leise) }
                                }
                            }
                        }
                    }
                }
                if !os.isEmpty {
                    Section("Orte in deinen Reisen · \(os.count)") {
                        ForEach(os) { t in
                            Button {
                                gewaehlt(OrtTreffer(id: t.id, name: t.ort.name, adresse: t.reiseName,
                                                    breite: t.ort.breite, laenge: t.ort.laenge, kategorie: ""))
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(t.ort.name).font(.system(size: 15.5)).foregroundStyle(Farbe.text)
                                        Text(t.reiseName).font(.footnote).foregroundStyle(Farbe.leise)
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: "map").font(.system(size: 13)).foregroundStyle(Farbe.akzent)
                                }
                            }
                        }
                    }
                }
                if !modell.treffer.isEmpty {
                    Section("Orte") {
                        ForEach(modell.treffer) { t in
                            Button { gewaehlt(t) } label: { OrtTrefferZeile(treffer: t) }
                        }
                    }
                }
            }
            .overlay {
                if q.isEmpty {
                    ContentUnavailableView("Suchen", systemImage: "magnifyingglass",
                                           description: Text("Suche nach Personen, deinen Reisen, Orten aus allen Reisen und Orten auf der Karte."))
                } else if personen.isEmpty, rs.isEmpty, os.isEmpty, modell.treffer.isEmpty {
                    if modell.laedt || personenLaedt { ProgressView() }
                    else { ContentUnavailableView(modell.fehler ?? "Nichts gefunden.", systemImage: "magnifyingglass") }
                }
            }
            .navigationTitle("Suche")
            .searchable(text: $modell.text, prompt: "Personen, Reisen, Orte …")
            .onChange(of: modell.text) { modell.suchen(umgebung: nil) }
            .task(id: q) { await personenSuchen(q) }
            .profilZiele(uid: uid)
            .navigationDestination(for: ReiseKopf.self) { kopf in ReiseAnsicht(kopf: kopf, uid: uid) }
        }
    }

    /// gsPeopleSearch: Benutzernamen ab 2 Zeichen (Präfix auf nameLower), ohne mich, gelöschte, versteckte Nicht-Freunde, Blockierte
    private func personenSuchen(_ q0: String) async {
        let q = q0.replacingOccurrences(of: "^@", with: "", options: .regularExpression).lowercased()
        guard q.count >= 2, FirebaseStart.an else { personen = []; return }
        try? await Task.sleep(for: .milliseconds(250))
        guard !Task.isCancelled else { return }
        personenLaedt = true
        defer { personenLaedt = false }
        guard let qs = try? await Firestore.firestore().collection("profiles")
            .whereField("nameLower", isGreaterThanOrEqualTo: q).whereField("nameLower", isLessThanOrEqualTo: q + "\u{f8ff}")
            .order(by: "nameLower").limit(to: 8).getDocuments(), !Task.isCancelled else { return }
        let freunde = Set(FreundeModell.shared.kreis.freunde)
        personen = qs.documents.compactMap { d in
            let v = d.data()
            guard d.documentID != uid, (v["deleted"] as? Bool) != true,
                  !((v["hide"] as? Bool) == true && !freunde.contains(d.documentID)),
                  !Sicherheit.shared.istBlockiert(d.documentID) else { return nil }
            return d.documentID
        }
    }
}
