import SwiftUI
import YovamoKern

// Einstiege in den Chat für andere Bereiche (Planer, Karte, Profil). Gehört dem Chat-Thread.

/// Knopf „Reisechat“ für die Reiseseite: legt den Reisechat bei Bedarf an (alle Mitreisenden) und öffnet ihn als Vollbild.
struct ReisechatKnopf: View {
    let reise: ReiseKopf
    let uid: String
    @State private var offen: String?
    @State private var fehler: String?
    @State private var laedt = false
    private var modell: ChatModell { .shared }

    var body: some View {
        Button {
            oeffnen()
        } label: {
            Label(laedt ? "Reisechat wird geöffnet …" : "Reisechat", systemImage: "bubble.left.and.bubble.right")
        }
        .disabled(laedt)
        .fullScreenCover(item: Binding(get: { offen.map(ChatZielId.init) }, set: { offen = $0?.id })) { z in
            ReisechatVollbild(cid: z.id)
        }
        .alert(fehler ?? "", isPresented: Binding(get: { fehler != nil }, set: { if !$0 { fehler = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    private func oeffnen() {
        modell.starten(uid: uid)
        laedt = true
        Task {
            defer { laedt = false }
            do { offen = try await modell.reisechat(reise) }
            catch { fehler = (error as NSError).domain == "Reisechat" ? error.localizedDescription : ChatModell.fehlerText(error, "Reisechat") }
        }
    }
}

nonisolated struct ChatZielId: Identifiable { let id: String }

/// Ein Chat als eigenes Vollbild (aus der Reise geöffnet), mit Schließen oben links
struct ReisechatVollbild: View {
    let cid: String
    @Environment(\.dismiss) private var schliessen

    var body: some View {
        NavigationStack {
            GespraechAnsicht(cid: cid, modell: .shared, reisen: []) { schliessen() }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(role: .close) { schliessen() }
                    }
                }
        }
    }
}

/// „An Chat senden“: Liste der Chats; Tipp sendet die vorbereitete Nachricht (z. B. Ort aus `ChatTeilen.ort(…)`).
struct AnChatSenden: View {
    let uid: String
    /// Nachricht ohne from/at, z. B. ["place": ChatTeilen.ort(…)]
    let nachricht: [String: Any]
    /// Text für die Chat-Liste (`last.place`), z. B. Ortsname
    let vorschau: String
    @Environment(\.dismiss) private var schliessen
    @State private var suche = ""
    @State private var gesendet: Set<String> = []
    @State private var fehler: String?
    private var modell: ChatModell { .shared }

    var body: some View {
        let l = modell.liste
        let alle = (l.fixiert + l.haupt).filter { modell.chat($0.id)?.mitglieder.contains(uid) == true }
        let q = suche.trimmingCharacters(in: .whitespaces)
        let treffer = q.isEmpty ? alle : alle.filter { ChatLogik.passt(modell.titel($0, reisen: []), suche: q) }
        NavigationStack {
            List {
                if let fehler { Text(fehler).foregroundStyle(Farbe.loeschen) }
                if modell.laedt && alle.isEmpty { ProgressView() }
                ForEach(treffer) { c in
                    HStack(spacing: 12) {
                        ChatBild(chat: c, ich: uid, personen: modell.personen, groesse: 40)
                        Text(modell.titel(c, reisen: [])).lineLimit(1)
                        Spacer()
                        Button(gesendet.contains(c.id) ? "Gesendet" : "Senden") { senden(c) }
                            .buttonStyle(.bordered)
                            .disabled(gesendet.contains(c.id) || Sicherheit.shared.istBlockiert(c.gruppe ? nil : c.partner(ich: uid)))
                    }
                }
            }
            .searchable(text: $suche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Chats suchen")
            .navigationTitle("An Chat senden")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } } }
        }
        .task { modell.starten(uid: uid) }
    }

    private func senden(_ c: Chat) {
        gesendet.insert(c.id)
        Task {
            do { try await modell.senden(an: c.id, nachricht: nachricht, ort: vorschau) }
            catch { gesendet.remove(c.id); fehler = ChatModell.fehlerText(error, "Nicht gesendet") }
        }
    }
}
