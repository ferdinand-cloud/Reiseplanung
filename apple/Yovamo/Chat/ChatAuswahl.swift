import SwiftUI
import FirebaseFirestore
import FirebaseStorage
import YovamoKern

// Löschen im Chat wie auf Ferdinands Bildern IMG_3528/3529 (19.12.2026), gleich wie Web 08m-chat-auswahl.js:
// Halten › Löschen schließt die Halten-Ebene SOFORT (kein Zurückgleiten der Kopie, FALLEN 9) und startet die Auswahl:
// Kreise links vor jeder Nachricht (gewählt = gefüllt mit Haken), oben rechts ×, unten Glasleiste mit Papierkorb und
// „N ausgewählt“. Der Papierkorb öffnet einen Bereich von unten „Nachricht löschen?“ mit × rechts und den roten Zeilen
// „Für alle löschen“ (nur eigene) · „Für mich löschen“ – kein confirmationDialog (iOS 26: Blase mitten im Bild, FALLEN 4).

/// Kreis links vor einer Nachricht in der Auswahl
struct AuswahlKreis: View {
    let an: Bool
    var body: some View {
        ZStack {
            Circle()
                .strokeBorder(an ? Farbe.text : Farbe.leise.opacity(0.7), lineWidth: 1.25)
                .background(Circle().fill(an ? Farbe.text : .clear))
            if an {
                Image(systemName: "checkmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Color(uiColor: .systemBackground))
            }
        }
        .frame(width: 26, height: 26)
        .animation(.easeOut(duration: 0.15), value: an)
        .accessibilityHidden(true)
    }
}

/// Glasleiste unten statt der Eingabe: Papierkorb links, „N ausgewählt“ rechts
struct AuswahlLeiste: View {
    let anzahl: Int
    let loeschen: () -> Void
    var body: some View {
        HStack {
            Button(action: loeschen) {
                Image(systemName: "trash")
                    .font(.system(size: 21, weight: .regular))
                    .foregroundStyle(Farbe.text)
                    .frame(width: 44, height: 44)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .disabled(anzahl == 0)
            .opacity(anzahl == 0 ? 0.35 : 1)
            .accessibilityLabel("Ausgewählte löschen")
            .accessibilityIdentifier("chat-auswahl-loeschen")
            Spacer()
            Text(ChatLoeschen.leiste(anzahl))
                .font(.body)
                .foregroundStyle(Farbe.text)
                .monospacedDigit()
                .accessibilityIdentifier("chat-auswahl-zahl")
        }
        .padding(.leading, 8)
        .padding(.trailing, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .frame(minHeight: 52)
        .glassEffect(.regular, in: .capsule)
        .padding(.horizontal, 12)
        .padding(.vertical, 2)
    }
}

/// Rückfrage als Bereich von unten (Aufbau wie ChatMehrBlatt: Titel mittig, × rechts, eine Insel mit roten Zeilen)
struct ChatLoeschenBlatt: View {
    let anzahl: Int
    let fuerAlle: Bool
    let waehlen: (_ fuerAlle: Bool) -> Void
    @Environment(\.dismiss) private var schliessen

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if fuerAlle {
                        Button { waehlen(true) } label: { Text("Für alle löschen").foregroundStyle(Farbe.loeschen) }
                            .accessibilityIdentifier("chat-loeschen-alle")
                    }
                    Button { waehlen(false) } label: { Text("Für mich löschen").foregroundStyle(Farbe.loeschen) }
                        .accessibilityIdentifier("chat-loeschen-mich")
                }
            }
            .contentMargins(.top, 4, for: .scrollContent)
            .scrollDisabled(true)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(ChatLoeschen.titel(anzahl)).font(.headline).lineLimit(1)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }.tint(Farbe.text)
                        .accessibilityIdentifier("chat-loeschen-zu")
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.height(fuerAlle ? 250 : 196)])
        .blattGrund()
        .presentationDragIndicator(.hidden)
    }
}

/// Wahl für die Rückfrage (sheet(item:))
struct LoeschWahl: Identifiable {
    let ids: [String]
    let fuerAlle: Bool
    var id: String { ids.joined(separator: ",") }
}

/// Blase einer für alle gelöschten Nachricht
struct GeloeschtBlase: View {
    let eigen: Bool
    let zeit: String
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "nosign").font(.system(size: 13))
            Text(ChatLoeschen.blasenText(eigen: eigen)).italic()
            Text(zeit).font(.caption2.monospacedDigit())
        }
        .font(.subheadline)
        .foregroundStyle(Farbe.leise)
        .padding(.horizontal, 13)
        .padding(.vertical, 8)
        .overlay(Capsule().strokeBorder(Farbe.leise.opacity(0.35), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}

extension ChatModell {
    /// Für mich löschen: mehrere auf einmal privat ausblenden (chcfg hide)
    func nachrichtenVerbergen(_ cid: String, _ ids: [String]) {
        guard !ids.isEmpty else { return }
        einstellen(cid, ChatEinstellen.verbergen(ids), fehlerText: "Löschen fehlgeschlagen")
    }
}

extension GespraechModell {
    /// Für alle löschen: eigene Nachrichten durch den Hinweis ersetzen, danach ihre Dateien in Storage löschen;
    /// war eine davon die letzte, zeigt die Übersicht „Nachricht gelöscht“. Fixierung einer gelöschten Nachricht fällt weg.
    func fuerAlleLoeschen(_ nachrichten: [ChatNachricht], chat: Chat?, ich: String) {
        guard !ich.isEmpty else { return }
        let eigene = nachrichten.filter { $0.von == ich && !$0.geloescht && $0.system == nil }
        // Hinweis sofort zeigen (Vorschau/Oberflächentest ohne Firebase: nur lokal)
        ersetzen(eigene.map { ChatNachricht(id: $0.id, felder: ChatLoeschen.hinweis($0)) })
        guard FirebaseStart.an else { return }
        let cid = self.cid
        for m in eigene {
            let dateien = ChatLoeschen.dateien(m, cid: cid)
            msgs.document(m.id).setData(ChatLoeschen.hinweis(m)) { fehler in
                guard fehler == nil else { return }
                for p in dateien { Storage.storage().reference(withPath: p).delete { _ in } }
            }
        }
        var chatFelder: [String: Any] = [:]
        if let c = chat, let l = ChatLoeschen.letzte(eigene, chat: c, ich: ich) { chatFelder["last"] = l }
        if let p = chat?.fixiert, eigene.contains(where: { $0.id == p.id }) { chatFelder["pin"] = NSNull() }
        if !chatFelder.isEmpty { chatRef.updateData(chatFelder) }
    }
}
