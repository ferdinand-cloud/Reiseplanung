import SwiftUI
import FirebaseFirestore
import YovamoKern

// Chat-Übersicht, Ergänzungen 14.12.2026 (Ferdinand): ⋯-Menü oben links (Vorschlag A), Auswählen mehrerer Chats,
// Chat-Einstellungen, Haken vor der letzten eigenen Nachricht in Zweier-Chats (wie WhatsApp).

// MARK: - Haken in der Übersicht

/// Lesestellen der Partner für Zweier-Chats, deren letzte Nachricht von mir ist (höchstens 25 Horcher)
@Observable
final class UebersichtLesen {
    static let shared = UebersichtLesen()
    private(set) var gelesen: [String: Int64] = [:]
    @ObservationIgnored private var horcher: [String: ListenerRegistration] = [:]

    /// Gewollte Chats → (Chat-ID, Partner); alte Horcher fallen weg, neue kommen dazu
    func beobachten(_ ziele: [(cid: String, partner: String)]) {
        guard FirebaseStart.an else { return }
        let gewollt = Dictionary(ziele.prefix(25).map { ($0.cid, $0.partner) }, uniquingKeysWith: { a, _ in a })
        for (cid, h) in horcher where gewollt[cid] == nil {
            h.remove()
            horcher[cid] = nil
        }
        for (cid, p) in gewollt where horcher[cid] == nil {
            horcher[cid] = Firestore.firestore().collection("chats").document(cid).collection("rd").document(p)
                .addSnapshotListener { [weak self] d, f in
                    MainActor.assumeIsolated {
                        self?.gelesen[cid] = f != nil ? -1 : ChatModell.ms(d?.data()?["r"])
                    }
                }
        }
    }

    func haken(_ c: Chat, modell: ChatModell) -> ChatLogik.Haken {
        ChatLogik.listenHaken(c, ich: modell.ich, partnerGelesen: gelesen[c.id], lesebestaetigungAn: modell.lesebestaetigungAn)
    }
}

// MARK: - ⋯-Menü oben links

/// Glas-Knopf ⋯ oben links: Auswählen · Alle als gelesen markieren · Archivierte Chats · Neue Gruppe · Chat-Einstellungen
struct ChatUebersichtMenue: View {
    let modell: ChatModell
    let auswaehlen: () -> Void
    let oeffnen: (ChatZiel) -> Void

    var body: some View {
        let l = modell.liste
        let ungelesen = (l.fixiert + l.haupt).filter { modell.ungelesen($0) }
        Menu {
            Button("Auswählen", systemImage: "checkmark.circle", action: auswaehlen)
            Button("Alle als gelesen markieren", systemImage: "envelope.open") {
                for c in ungelesen { modell.ungelesenMarkieren(c, false) }
            }
            .disabled(ungelesen.isEmpty)
            Divider()
            Button { oeffnen(.archiv) } label: {
                Label(l.archiviert.isEmpty ? "Archivierte Chats" : "Archivierte Chats (\(l.archiviert.count))", systemImage: "archivebox")
            }
            Button("Neue Gruppe", systemImage: "person.2") { oeffnen(.neu) }
            Divider()
            Button("Chat-Einstellungen", systemImage: "slider.horizontal.3") { oeffnen(.einstellungen) }
        } label: {
            Image(systemName: "ellipsis")
        }
        .accessibilityLabel("Mehr")
    }
}

// MARK: - Auswählen

/// Leiste unten im Auswahlmodus: Archivieren · Gelesen · Löschen (gedämpft rot, Rückfrage)
struct ChatAuswahlLeiste: View {
    let modell: ChatModell
    let gewaehlt: Set<String>
    let fertig: () -> Void
    @State private var loeschenFrage = false

    var body: some View {
        let chats = modell.chats.filter { gewaehlt.contains($0.id) }
        let alleArchiviert = !chats.isEmpty && chats.allSatisfy { modell.einstellung($0).archiviert }
        HStack {
            Button(alleArchiviert ? "Zurückholen" : "Archivieren") {
                for c in chats { modell.archivieren(c, !alleArchiviert) }
                fertig()
            }
            Spacer()
            Button("Gelesen") {
                for c in chats where modell.ungelesen(c) { modell.ungelesenMarkieren(c, false) }
                fertig()
            }
            Spacer()
            Button("Löschen") { loeschenFrage = true }
                .foregroundStyle(Farbe.loeschen)
        }
        .font(.body.weight(.medium))
        .disabled(chats.isEmpty)
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
        .glassEffect(.regular, in: .capsule)
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
        .confirmationDialog(chats.count == 1 ? "Chat löschen?" : "\(chats.count) Chats löschen?", isPresented: $loeschenFrage,
                            titleVisibility: .visible) {
            Button("Löschen", role: .destructive) {
                for c in chats { modell.leeren(c, loeschen: true) }
                fertig()
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Die Chats verschwinden aus deiner Liste, alle Nachrichten nur für dich. Schreibt jemand neu, tauchen sie wieder auf.")
        }
    }
}

// MARK: - Chat-Einstellungen

/// Seite „Chat-Einstellungen“: Lesebestätigungen und Online-Status (wie Konto › Privatsphäre › Chats), Archiv
struct ChatEinstellungenSeite: View {
    let modell: ChatModell
    let oeffnen: (ChatZiel) -> Void

    var body: some View {
        Form {
            ChatPrivatsphaere(uid: modell.ich)
            Section {
                Button { oeffnen(.archiv) } label: {
                    HStack {
                        Label("Archivierte Chats", systemImage: "archivebox").foregroundStyle(Farbe.text)
                        Spacer()
                        Text("\(modell.liste.archiviert.count)").foregroundStyle(Farbe.leise)
                    }
                }
            } footer: {
                Text("Archivierte Chats bleiben archiviert, auch wenn neue Nachrichten kommen.")
            }
        }
        .navigationTitle("Chat-Einstellungen")
        .navigationBarTitleDisplayMode(.inline)
    }
}
