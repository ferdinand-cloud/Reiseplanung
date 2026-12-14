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
        let es = empfehlungen(q)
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
                // Ziele und gemerkte Orte (Wunschliste-Thread, `Gemerkt/GemerktSuche.swift`)
                GemerktSuchAbschnitte(anfrage: q, gewaehlt: gewaehlt)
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
                if !es.isEmpty {
                    Section("Empfehlungen von Freunden · \(es.count)") {
                        ForEach(es) { b in
                            Button {
                                if let la = b.breite, let lo = b.laenge {
                                    gewaehlt(OrtTreffer(id: b.id, name: b.name, adresse: b.adresse ?? "", breite: la, laenge: lo, kategorie: b.kategorie))
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    ProfilBild(uid: b.von, groesse: 32)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(b.name).font(.system(size: 15.5)).foregroundStyle(Farbe.text)
                                        let teile = ["@" + ProfilLader.shared.name(b.von), Bewertung.name(b.bewertung), b.reise.isEmpty ? nil : b.reise].compactMap { $0 }
                                        Text(teile.joined(separator: " · ")).font(.footnote).foregroundStyle(Farbe.leise).lineLimit(1)
                                    }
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
                                           description: Text("Suche nach Personen, deinen Reisen, Zielen, Orten aus allen Reisen und Orten auf der Karte."))
                } else if personen.isEmpty, rs.isEmpty, os.isEmpty, es.isEmpty, modell.treffer.isEmpty, GemerktSuchAbschnitte.leer(q) {
                    if modell.laedt || personenLaedt { ProgressView() }
                    else { ContentUnavailableView(modell.fehler ?? "Nichts gefunden.", systemImage: "magnifyingglass") }
                }
            }
            .navigationTitle("Suche")
            .searchable(text: $modell.text, prompt: "Personen, Reisen, Orte …")
            .onChange(of: modell.text) { modell.suchen(umgebung: nil) }
            .task(id: q) { await personenSuchen(q) }
            .task(id: uid) {
                FreundeModell.shared.starten(uid: uid)
                EntdeckenModell.shared.starten(ich: uid)
                ZieleModell.shared.starten(uid: uid)
            }
            .onChange(of: FreundeModell.shared.kreis.freunde, initial: true) {
                EntdeckenModell.shared.freundeSetzen(FreundeModell.shared.kreis.freunde)
            }
            .profilZiele(uid: uid)
            .navigationDestination(for: ReiseKopf.self) { kopf in ReiseAnsicht(kopf: kopf, uid: uid) }
            .navigationDestination(for: ZielZiel.self) { z in ZielDetail(id: z.id) }
        }
    }

    /// Empfehlungen der Freunde (DC.items): Name, Adresse, Notiz, Person, Reise, Kategorie; höchstens 30
    private func empfehlungen(_ q: String) -> [Beitrag] {
        guard !q.isEmpty else { return [] }
        let alle = EntdeckenModell.shared.freunde.values.flatMap { $0 }
            .filter { !Sicherheit.shared.istBlockiert($0.von) }
        return Array(alle.filter { b in
            AppSuche.passt([b.name, b.adresse ?? "", b.notiz ?? "", ProfilLader.shared.name(b.von), b.reise, Kategorie.name(b.kategorie)].joined(separator: " "), q)
        }.prefix(30))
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
