import SwiftUI
import UIKit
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

/// Glasleiste unten statt der Eingabe, je Art wie Ferdinands Bilder:
/// Löschen (IMG_3580): Papierkorb links, „N ausgewählt“ rechts. Weiterleiten (IMG_3579): Pfeil links, Zahl mittig, Teilen rechts.
/// ⋯ › Nachrichten auswählen: Papierkorb · Zahl · Weiterleiten.
struct AuswahlLeiste: View {
    var art: ChatLoeschen.Art = .loeschen
    let anzahl: Int
    let loeschen: () -> Void
    var weiterleiten: () -> Void = {}
    var teilen: () -> Void = {}

    var body: some View {
        HStack(spacing: 0) {
            switch art {
            case .loeschen:
                knopf("trash", "Ausgewählte löschen", "chat-auswahl-loeschen", loeschen)
                Spacer()
                zahl
            case .weiterleiten:
                knopf("arrowshape.turn.up.right", "Ausgewählte weiterleiten", "chat-auswahl-weiterleiten", weiterleiten)
                zahl.frame(maxWidth: .infinity)
                knopf("square.and.arrow.up", "Ausgewählte teilen", "chat-auswahl-teilen", teilen)
            case .alle:
                knopf("trash", "Ausgewählte löschen", "chat-auswahl-loeschen", loeschen)
                zahl.frame(maxWidth: .infinity)
                knopf("arrowshape.turn.up.right", "Ausgewählte weiterleiten", "chat-auswahl-weiterleiten", weiterleiten)
            }
        }
        .padding(.leading, 8)
        .padding(.trailing, art == .loeschen ? 20 : 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .frame(minHeight: 52)
        .glassEffect(.regular, in: .capsule)
        .padding(.horizontal, 12)
        .padding(.vertical, 2)
    }

    private var zahl: some View {
        Text(ChatLoeschen.leiste(anzahl))
            .font(.body)
            .foregroundStyle(Farbe.text)
            .monospacedDigit()
            .accessibilityIdentifier("chat-auswahl-zahl")
    }

    private func knopf(_ symbol: String, _ name: String, _ kennung: String, _ tun: @escaping () -> Void) -> some View {
        Button(action: tun) {
            Image(systemName: symbol)
                .font(.system(size: 21, weight: .regular))
                .foregroundStyle(Farbe.text)
                .frame(width: 44, height: 44)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .disabled(anzahl == 0)
        .opacity(anzahl == 0 ? 0.35 : 1)
        .accessibilityLabel(name)
        .accessibilityIdentifier(kennung)
    }
}

/// Gewählte zum Weiterleiten (sheet(item:))
struct WeiterleitAuswahl: Identifiable {
    let nachrichten: [ChatNachricht]
    var id: String { nachrichten.map(\.id).joined(separator: ",") }
}

/// Inhalt fürs Teilen-Blatt (sheet(item:))
struct TeilenInhalt: Identifiable {
    let id = UUID()
    let dinge: [Any]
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
    /// Mehrere Nachrichten in Chat-Reihenfolge an einen Freund weiterleiten (Web `chFwdMany`): Text/Ort wie `weiterleiten`,
    /// Fotos werden kopiert (`fotosWeiterleiten`); nacheinander, damit die Reihenfolge beim Empfänger stimmt
    func nachrichtenWeiterleiten(_ ms: [ChatNachricht], aus quelle: String, an u: String) async throws {
        for m in ms where ChatLoeschen.weiterleitbar(m) {
            if m.album.isEmpty { try await weiterleiten(m, an: u) } else { try await fotosWeiterleiten(m, aus: quelle, an: u) }
        }
    }

    /// Fürs Teilen-Blatt: Text der Nachrichten plus Fotos der Alben (vom Gerät/Storage)
    func teilenInhalt(_ ms: [ChatNachricht], aus quelle: String) async -> [Any] {
        var dinge: [Any] = []
        let text = ChatLoeschen.teilenText(ms)
        if !text.isEmpty { dinge.append(text) }
        for m in ms {
            for b in m.album {
                if let d = try? await Self.fotoDaten(chat: quelle, bild: b), let bild = UIImage(data: d) { dinge.append(bild) }
            }
        }
        return dinge
    }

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
            msgs.document(m.id).setData(ChatLoeschen.hinweis(m)) { [weak self] fehler in
                guard fehler == nil else {
                    MainActor.assumeIsolated {
                        self?.ersetzen([m])
                        self?.setzeText("Löschen fehlgeschlagen")
                    }
                    return
                }
                // auch in der Ablage: Nachrichten vor dem neuesten Fenster meldet der Horcher nicht, ihr alter Inhalt käme sonst
                // beim nächsten Öffnen aus der Ablage zurück (Nachtprüfung 25.12.2026)
                MainActor.assumeIsolated { GespraechModell.inAblage(cid, m.id, ChatLoeschen.hinweis(m), self) }
                for p in dateien { Storage.storage().reference(withPath: p).delete { _ in } }
            }
        }
        var chatFelder: [String: Any] = [:]
        if let c = chat, let l = ChatLoeschen.letzte(eigene, chat: c, ich: ich) { chatFelder["last"] = l }
        if let p = chat?.fixiert, eigene.contains(where: { $0.id == p.id }) { chatFelder["pin"] = NSNull() }
        if !chatFelder.isEmpty { chatRef.updateData(chatFelder) }
    }
}
