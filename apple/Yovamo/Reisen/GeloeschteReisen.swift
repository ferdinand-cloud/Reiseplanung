import SwiftUI
import YovamoKern

/// „Gelöschte Reisen“ (Web Reisen-Seite › Archiv): eigene gelöschte Reisen mit „Wiederherstellen“.
/// Seite von rechts (Zurück oben links, kein ×). Endgültig löschen gibt es am iPhone vorerst nicht.
struct GeloeschteReisenSeite: View {
    let uid: String
    let reisen: ReisenModell

    var body: some View {
        List { GeloeschteReisenAbschnitt(uid: uid, reisen: reisen) }
            .listStyle(.insetGrouped)
            .navigationTitle("Gelöschte Reisen")
            .navigationBarTitleDisplayMode(.inline)
    }
}

/// Inhalt „Gelöschte Reisen“ – auch Reiter „Archiv“ der Seite „Reisen“
struct GeloeschteReisenAbschnitt: View {
    let uid: String
    let reisen: ReisenModell
    @State private var arbeitet: String?
    @State private var meldung: String?

    var body: some View {
        Group {
            if reisen.geloeschte.isEmpty {
                Section {
                    Text("Keine gelöschten Reisen. Gelöschte Reisen landen hier und können wiederhergestellt werden.")
                        .font(.subheadline).foregroundStyle(Farbe.leise)
                }
            } else {
                Section {
                    ForEach(reisen.geloeschte) { r in
                        HStack(spacing: 12) {
                            ReiseZeile(reise: r, uid: uid)
                            if arbeitet == r.id {
                                ProgressView()
                            } else {
                                Button("Wiederherstellen") { wiederherstellen(r) }
                                    .font(.system(size: 14.5, weight: .semibold))
                                    .buttonStyle(.bordered)
                                    .buttonBorderShape(.capsule)
                                    .disabled(arbeitet != nil)
                            }
                        }
                    }
                } footer: {
                    Text("Wiederhergestellte Reisen erscheinen wieder in deiner Reiseliste – bei gemeinsamen Reisen auch für alle Mitreisenden.")
                }
            }
        }
        .speicherMeldung($meldung)
    }

    /// Wie Web `triprestore`: `arch` entfernen, über den Schreibweg der Reise (nur priv/data)
    private func wiederherstellen(_ r: ReiseKopf) {
        guard FirebaseStart.an else { return }
        arbeitet = r.id
        let modell = ReiseModell()
        modell.starten(id: r.id, uid: uid, beobachter: false)
        Task {
            for _ in 0..<50 where modell.reise == nil { try? await Task.sleep(for: .milliseconds(100)) }
            if modell.reise == nil {
                meldung = "Reise konnte nicht geladen werden."
            } else {
                // Erfolg: die Reise verschwindet aus dieser Liste und steht wieder in der Reiseliste
                meldung = await modell.aendern(.wiederherstellen)
            }
            modell.stoppen()
            arbeitet = nil
        }
    }
}
