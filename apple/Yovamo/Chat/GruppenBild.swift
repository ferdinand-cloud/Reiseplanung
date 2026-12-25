import SwiftUI
import PhotosUI
import YovamoKern

// Eigenes Gruppenbild (Ferdinand 25.12.2026, Messenger-Punkt 9, Web 08v-gruppenbild.js): in der Gruppen-Info am Bild wählen,
// ändern darf jedes Mitglied wie den Namen. Ohne Bild wie bisher (zwei Profilbilder bzw. Koffer).

/// Gruppenbild rund; bis es geladen ist (einmal, danach vom Gerät) der bisherige Ersatz
struct GruppenBild<Ersatz: View>: View {
    let cid: String
    /// Kennung des Bilds; ein neues Bild hat eine neue
    let pic: String
    let groesse: CGFloat
    @ViewBuilder let ersatz: Ersatz
    @State private var geladen: (pic: String, bild: UIImage)?

    var body: some View {
        let b = geladen?.pic == pic ? geladen?.bild : ChatBilder.shared.bereitGross(cid: cid, foto: pic)
        Group {
            if let b {
                Image(uiImage: b).resizable().scaledToFill()
                    .frame(width: groesse, height: groesse)
                    .clipShape(Circle())
                    .accessibilityHidden(true)
            } else {
                ersatz
            }
        }
        .task(id: pic) {
            if let neu = await ChatBilder.shared.gross(cid: cid, foto: pic) { geladen = (pic, neu) }
        }
    }
}

/// Kopf der Gruppen-Info: Bild antippen = wählen; gibt es schon eins, erst „Anderes Bild wählen“ oder „Entfernen“
struct GruppenBildWahl: View {
    let chat: Chat
    let modell: ChatModell
    let fehler: (String?) -> Void
    @State private var waehlen = false
    @State private var fragen = false
    @State private var auswahl: PhotosPickerItem?
    @State private var arbeitet = false

    var body: some View {
        Button { if chat.bild.isEmpty { oeffnen() } else { fragen = true } } label: {
            ChatBild(chat: chat, ich: modell.ich, personen: modell.personen, groesse: 96)
                .overlay { if arbeitet { ProgressView() } }
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: "camera")
                        .font(.system(size: 13))
                        .foregroundStyle(Farbe.text)
                        .frame(width: 30, height: 30)
                        .glassEffect(.regular, in: .circle)
                        .offset(x: 4, y: 4)
                }
                .contentShape(.rect)
        }
        .buttonStyle(.borderless)
        .disabled(arbeitet)
        .accessibilityLabel(chat.bild.isEmpty ? "Gruppenbild wählen" : "Gruppenbild ändern")
        .accessibilityIdentifier("chat-info-gruppenbild")
        .photosPicker(isPresented: $waehlen, selection: $auswahl, matching: .images)
        .confirmationDialog("Gruppenbild", isPresented: $fragen) {
            Button("Anderes Bild wählen") { oeffnen() }
            Button("Entfernen", role: .destructive) { Task { await setzen(nil) } }
        }
        .onChange(of: auswahl) { _, neu in
            guard let neu else { return }
            auswahl = nil
            Task {
                arbeitet = true
                // quadratisch aus der Mitte, 480 px, wie das Profilbild
                let d = try? await neu.loadTransferable(type: Data.self)
                guard let b = d.flatMap({ UIImage(data: $0) }), let j = KontoEinstellungen.quadrat(b, kante: 480) else {
                    arbeitet = false
                    fehler("Bild konnte nicht gelesen werden")
                    return
                }
                await setzen(j)
            }
        }
    }

    private func oeffnen() { Task { await MediathekZugriff.beiBedarfFragen(); waehlen = true } }

    private func setzen(_ jpeg: Data?) async {
        arbeitet = true
        defer { arbeitet = false }
        do {
            try await modell.gruppenbild(chat, jpeg)
            fehler(nil)
        } catch { fehler(ChatModell.fehlerText(error, "Gruppenbild nicht gespeichert")) }
    }
}
