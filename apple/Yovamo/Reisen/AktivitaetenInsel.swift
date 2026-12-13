import SwiftUI
import FirebaseFirestore
import YovamoKern

/// Kommentare der Reise live (neueste 20 aus `comments`, für Mitreisende zusätzlich `pcomments`), wie `aktWatch`
@Observable
final class AktivitaetenKommentare {
    private(set) var liste: [Aktivitaeten.Kommentar] = []
    @ObservationIgnored nonisolated(unsafe) private var horcher: [ListenerRegistration] = []
    @ObservationIgnored private var teile: [String: [Aktivitaeten.Kommentar]] = [:]
    @ObservationIgnored private var reise = ""

    deinit { horcher.forEach { $0.remove() } }

    func starten(reise id: String, mitPrivat: Bool) {
        guard id != reise else { return }
        horcher.forEach { $0.remove() }
        horcher = []
        reise = id
        let ref = Firestore.firestore().collection("trips").document(id)
        for col in mitPrivat ? ["comments", "pcomments"] : ["comments"] {
            horcher.append(ref.collection(col).order(by: "at", descending: true).limit(to: 20).addSnapshotListener { [weak self] s, _ in
                MainActor.assumeIsolated {
                    guard let self, let s else { return }
                    self.teile[col] = s.documents.map { d in
                        let v = d.data()
                        return Aktivitaeten.Kommentar(id: d.documentID, ort: v["pid"] as? String ?? "", text: v["text"] as? String ?? "",
                                                      von: v["by"] as? String ?? "", zeit: (v["at"] as? NSNumber)?.doubleValue ?? 0,
                                                      antwort: v["replyTo"] != nil)
                    }
                    self.liste = self.teile.values.flatMap { $0 }
                }
            })
        }
    }
}

/// Abschnitt „Letzte Aktivitäten“ unten auf der Reiseseite (`aktHTML`): fünf Einträge, „Alle anzeigen“ bis 30.
/// Antippen öffnet den Ort.
struct AktivitaetenInsel: View {
    let reise: Reise
    let beobachter: Bool
    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @State private var kommentare = AktivitaetenKommentare()
    @State private var alle = false
    @State private var ort: Ort?

    private var ich: String { modell?.ich ?? "" }

    var body: some View {
        let l = Aktivitaeten.liste(reise, kommentare: kommentare.liste, jetzt: Date().timeIntervalSince1970 * 1000)
        Group {
            if !l.isEmpty {
                VStack(spacing: 6) {
                    InselTitel(text: "Letzte Aktivitäten")
                    Insel {
                        ForEach(Array(l.prefix(alle ? 30 : 5).enumerated()), id: \.element.id) { i, e in
                            if i > 0 { InselLinie() }
                            zeile(e)
                        }
                        if l.count > 5 {
                            InselLinie()
                            Button(alle ? "Weniger anzeigen" : "Alle anzeigen") { withAnimation(.smooth(duration: 0.3)) { alle.toggle() } }
                                .font(.system(size: 14.5, weight: .medium))
                                .foregroundStyle(Farbe.akzent)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                        }
                    }
                }
            }
        }
        .task(id: reise.id) { if FirebaseStart.bereit { kommentare.starten(reise: reise.id, mitPrivat: !beobachter) } } // Vorschau ohne Firebase
        .sheet(item: $ort) { o in OrtBlatt(reise: reise, ort: o, tag: reise.tag(von: o.id) ?? "").environment(modell) }
    }

    private func zeile(_ e: Aktivitaeten.Eintrag) -> some View {
        let o = e.ort.flatMap { reise.orte[$0] }
        return Button { if let o { ort = o } } label: {
            HStack(spacing: 12) {
                if e.von.isEmpty { SymbolKreis(symbol: symbol(e.art)) } else { ProfilBild(uid: e.von, groesse: 32) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(text(e, o?.name ?? "Ort"))
                        .font(.system(size: 14.5))
                        .foregroundStyle(Farbe.text)
                        .multilineTextAlignment(.leading)
                        .lineLimit(3)
                    Text(FotoKommentareBereich.vor(e.zeit)).font(.system(size: 12.5)).foregroundStyle(Farbe.leise)
                }
                Spacer(minLength: 6)
                if e.art == .foto, let f = e.foto { FotoKachel(reise: reise.id, foto: f, kante: 40) }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(o == nil || e.art == .beitritt)
    }

    private func symbol(_ a: Aktivitaeten.Eintrag.Art) -> String {
        switch a {
        case .ort: return "mappin"
        case .foto: return "camera"
        case .besucht: return "checkmark"
        case .bewertung: return "star"
        case .beitritt: return "person.2"
        case .kommentar: return "bubble.left"
        }
    }

    private func wer(_ u: String) -> String? {
        if u.isEmpty { return nil }
        if u == ich { return "Du" }
        let n = ProfilLader.shared.name(u)
        return n.isEmpty ? nil : n
    }

    /// Satz wie `aktRowHTML`
    private func text(_ e: Aktivitaeten.Eintrag, _ name: String) -> AttributedString {
        let w = wer(e.von), du = w == "Du", on = "„\(name)“", hat = du ? " hast " : " hat "
        var a = AttributedString(w ?? "")
        a.inlinePresentationIntent = .stronglyEmphasized
        let rest: String
        switch e.art {
        case .ort: rest = w != nil ? hat + on + " hinzugefügt" : on + " hinzugefügt"
        case .foto:
            let f = e.anzahl > 1 ? "\(e.anzahl) Fotos" : "ein Foto"
            rest = w != nil ? hat + f + " zu " + on + " hinzugefügt" : (e.anzahl > 1 ? "\(e.anzahl) Fotos" : "Foto") + " zu " + on + " hinzugefügt"
        case .besucht: rest = (du ? " warst bei " : " war bei ") + on
        case .bewertung: rest = hat + on + " bewertet" + (Bewertung.name(e.stufe).map { ": \($0)" } ?? "")
        case .beitritt: rest = du ? " bist der Reise beigetreten" : " ist der Reise beigetreten"
        case .kommentar:
            rest = (e.antwort ? hat + "bei " + on + " geantwortet" : hat + (e.foto != nil ? "ein Foto von " + on : on) + " kommentiert")
                + (e.text.map { ": „\(String($0.prefix(90)))“" } ?? "")
        }
        a.append(AttributedString(w == nil ? rest.trimmingCharacters(in: .whitespaces).prefix(1).uppercased() + rest.trimmingCharacters(in: .whitespaces).dropFirst() : rest))
        return a
    }
}
