import SwiftUI
import FirebaseFirestore

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (docs/funktionen/06, Hilfe und Info).
// „Eingegangenes Feedback“ und „Meldungen“ nur für den Verwalter wie die Web-App (keyAdmin: Benutzername „ferdinand“;
// die Firestore-Regeln lassen nur ihn lesen). fbInHTML/fbSetSt/fbDel (09-profil.js), repInHTML/repSetSt/repDel (09n-melden.js).

enum Verwaltung {
    static func istVerwalter(_ uid: String) -> Bool {
        (ProfilLader.shared.profil(uid)?.nameKlein ?? "") == "ferdinand"
    }
}

struct EingangSeite: View {
    enum Art { case feedback, meldungen }
    let art: Art

    struct Eintrag: Identifiable {
        let id: String
        let v: [String: Any]
        var st: String { v["st"] as? String ?? "neu" }
        var at: Double { (v["at"] as? NSNumber)?.doubleValue ?? 0 }
    }

    @State private var eintraege: [Eintrag]?
    @State private var fehler: String?
    @State private var loeschen: Eintrag?

    private var sammlung: String { art == .feedback ? "feedback" : "reports" }

    var body: some View {
        List {
            if art == .meldungen {
                Section {
                    Text("Apple verlangt: innerhalb von 24 Stunden prüfen, anstößige Inhalte entfernen und wer sie verbreitet, sperren. Entfernen geht vorerst in der Firebase-Konsole über den angezeigten Pfad.")
                        .font(.footnote).foregroundStyle(Farbe.leise)
                }
            }
            if let fehler {
                Text(fehler).foregroundStyle(Farbe.loeschen)
            } else if let l = eintraege {
                let offen = l.filter { $0.st != "ok" }, erledigt = l.filter { $0.st == "ok" }
                Section("Offen (\(offen.count))") {
                    if offen.isEmpty { Label("Alles erledigt", systemImage: "checkmark").foregroundStyle(Farbe.leise) }
                    ForEach(offen) { zeile($0) }
                }
                if !erledigt.isEmpty {
                    Section("Erledigt (\(erledigt.count))") { ForEach(erledigt) { zeile($0) } }
                }
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
        .navigationTitle(art == .feedback ? "Eingegangenes Feedback" : "Meldungen")
        .navigationBarTitleDisplayMode(.inline)
        .task { await laden() }
        .refreshable { await laden() }
        .confirmationDialog(art == .feedback ? "Feedback löschen?" : "Meldung löschen?", isPresented: Binding(get: { loeschen != nil }, set: { if !$0 { loeschen = nil } }),
                            titleVisibility: .visible, presenting: loeschen) { e in
            Button("Löschen", role: .destructive) { entfernen(e) }
            Button("Abbrechen", role: .cancel) { loeschen = nil }
        } message: { _ in Text("Es ist danach weg.") }
    }

    private func zeile(_ e: Eintrag) -> some View {
        let v = e.v
        let wann = Date(timeIntervalSince1970: e.at / 1000).formatted(date: .numeric, time: .shortened)
        let titel: String, symbol: String
        var meta = wann
        if art == .feedback {
            let k = v["kind"] as? String ?? ""
            titel = ["frage": "Frage", "fehler": "Fehler", "idee": "Idee"][k, default: "Feedback"] + " · " + ((v["name"] as? String).map { "@" + $0 } ?? "Unbekannt")
            symbol = k == "fehler" ? "flag" : k == "idee" ? "star" : "questionmark.circle"
            if let ver = v["v"] as? String, !ver.isEmpty { meta += " · " + ver }
        } else {
            let k = v["k"] as? String ?? "pub"
            titel = ["user": "Person", "msg": "Nachricht", "cmt": "Kommentar", "story": "Story", "pub": "Beitrag"][k, default: "Beitrag"] + " · " + (v["reason"] as? String ?? "")
            symbol = "flag"
            if e.st != "ok", Date().timeIntervalSince1970 * 1000 - e.at > 864e5 { meta += " · älter als 24 Std." }
            if let o = v["owner"] as? String, !o.isEmpty { meta += " · gemeldet: @" + ProfilLader.shared.name(o) }
        }
        return HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).foregroundStyle(Farbe.leise).frame(width: 24)
            VStack(alignment: .leading, spacing: 4) {
                Text(titel).font(.subheadline.weight(.semibold))
                Text(meta).font(.caption).foregroundStyle(Farbe.leise)
                if art == .feedback, let t = v["text"] as? String { Text(t).font(.subheadline).textSelection(.enabled) }
                if art == .meldungen {
                    if let n = v["n"] as? String, !n.isEmpty { Text("„\(n)“").font(.subheadline) }
                    if let r = (v["ref"] as? String) ?? (v["target"] as? String).map({ "pub/" + $0 }) {
                        Text(r).font(.caption.monospaced()).foregroundStyle(Farbe.leise).textSelection(.enabled)
                    }
                }
            }
        }
        .opacity(e.st == "ok" ? 0.6 : 1)
        .swipeActions(edge: .leading) {
            Button(e.st == "ok" ? "Wieder offen" : "Erledigt") { status(e) }.tint(Farbe.akzent)
        }
        .swipeActions(edge: .trailing) {
            Button("Löschen") { loeschen = e }.tint(Farbe.loeschen)
        }
        .contextMenu {
            if art == .meldungen, let o = v["owner"] as? String, !o.isEmpty {
                NavigationLink(value: ProfilZiel(uid: o)) { Label("Profil", systemImage: "person") }
            }
            Button(e.st == "ok" ? "Wieder offen" : "Erledigt") { status(e) }
            Button("Löschen", role: .destructive) { loeschen = e }
        }
    }

    private func laden() async {
        guard FirebaseStart.an else { eintraege = []; return }
        do {
            let qs = try await Firestore.firestore().collection(sammlung).order(by: "at", descending: true).limit(to: 200).getDocuments()
            eintraege = qs.documents.map { Eintrag(id: $0.documentID, v: $0.data()) }
            fehler = nil
        } catch {
            fehler = (error as NSError).code == FirestoreErrorCode.permissionDenied.rawValue ? "Keine Berechtigung." : "Laden fehlgeschlagen."
        }
    }

    private func status(_ e: Eintrag) {
        guard !Beispielschutz.gesperrt() else { return }
        let neu = e.st == "ok" ? "neu" : "ok"
        Firestore.firestore().collection(sammlung).document(e.id).updateData(["st": neu])
        if let i = eintraege?.firstIndex(where: { $0.id == e.id }) {
            var v = e.v; v["st"] = neu
            eintraege?[i] = Eintrag(id: e.id, v: v)
        }
    }

    private func entfernen(_ e: Eintrag) {
        guard !Beispielschutz.gesperrt() else { return }
        loeschen = nil
        Task {
            do {
                try await Firestore.firestore().collection(sammlung).document(e.id).delete()
                eintraege?.removeAll { $0.id == e.id }
            } catch { fehler = "Löschen fehlgeschlagen." }
        }
    }
}
