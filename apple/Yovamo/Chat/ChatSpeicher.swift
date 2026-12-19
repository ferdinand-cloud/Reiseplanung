import SwiftUI
import YovamoKern

// Zuständig: Thread „Chats lokal speichern, Reisefotos zentral“ (Speicherkonzept).
// Ferdinand 17.12.2026 14:49 (Karte „Nie von selbst löschen“): Chat-Fotos und Sprachnachrichten bleiben auf dem iPhone,
// bis man sie selbst löscht – wie WhatsApp › Speicher und Daten › Speicher verwalten. Einstieg in Einstellungen ›
// Offline und Speicher (Abschnitt „Chats auf diesem iPhone“), dort Liste je Chat, größte zuerst.

/// Abschnitt in Offline und Speicher
struct ChatSpeicherAbschnitt: View {
    @State private var summe: Int64?

    var body: some View {
        Section {
            NavigationLink {
                ChatSpeicherSeite()
            } label: {
                HStack {
                    EinstellungsZeile(titel: "Chats auf diesem iPhone", symbol: "bubble.left.and.bubble.right")
                    Spacer()
                    if let summe { Text(SpeicherEinstellungen.mb(summe)).foregroundStyle(Farbe.leise) } else { ProgressView() }
                }
            }
        } footer: {
            Text("Nachrichten, Fotos und Sprachnachrichten bleiben auf dem iPhone, bis du sie selbst löschst.")
        }
        .task { summe = await Task.detached { ChatSpeicherSeite.gesamt() }.value }
    }
}

/// Liste je Chat mit belegtem Platz; Fotos und Sprachnachrichten je Chat oder alle löschen
struct ChatSpeicherSeite: View {
    private let modell = ChatModell.shared
    @State private var zeilen: [Zeile] = []
    @State private var nachrichten: Int64 = 0
    @State private var geladen = false
    @State private var loeschen: Zeile?
    @State private var alleLoeschen = false

    nonisolated struct Zeile: Identifiable, Sendable {
        let id: String
        let groesse: Int64
    }

    var body: some View {
        List {
            Section {
                HStack {
                    Text("Nachrichten (Text)")
                    Spacer()
                    Text(SpeicherEinstellungen.mb(nachrichten)).foregroundStyle(Farbe.leise)
                }
            }
            Section {
                if geladen && zeilen.isEmpty {
                    Text("Keine Fotos oder Sprachnachrichten auf diesem iPhone.").foregroundStyle(Farbe.leise)
                }
                ForEach(zeilen) { z in
                    Button { loeschen = z } label: {
                        HStack {
                            Text(titel(z.id)).foregroundStyle(Farbe.text).lineLimit(1)
                            Spacer()
                            Text(SpeicherEinstellungen.mb(z.groesse)).foregroundStyle(Farbe.leise)
                        }
                    }
                }
            } header: {
                Text("Fotos und Sprachnachrichten je Chat")
            } footer: {
                Text("Gelöschte Fotos und Sprachnachrichten lädt die App wieder, solange sie noch auf dem Server liegen.")
            }
            if !zeilen.isEmpty {
                Section {
                    Button("Alle Fotos und Sprachnachrichten löschen", role: .destructive) { alleLoeschen = true }
                        .foregroundStyle(Farbe.loeschen)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .navigationTitle("Chats auf diesem iPhone")
        .navigationBarTitleDisplayMode(.inline)
        .task { await messen() }
        .confirmationDialog(loeschen.map { "Fotos und Sprachnachrichten aus „\(titel($0.id))“ löschen?" } ?? "",
                            isPresented: Binding(get: { loeschen != nil }, set: { if !$0 { loeschen = nil } }),
                            titleVisibility: .visible) {
            Button("Löschen", role: .destructive) {
                guard let cid = loeschen?.id else { return }
                Task {
                    await Task.detached { ChatFotoAblage.leeren(cid: cid); ChatTonAblage.leeren(cid: cid) }.value
                    await messen()
                }
            }
        }
        .confirmationDialog("Alle Fotos und Sprachnachrichten aus Chats löschen?", isPresented: $alleLoeschen, titleVisibility: .visible) {
            Button("Alle löschen", role: .destructive) {
                Task {
                    await Task.detached { ChatFotoAblage.leeren(); ChatTonAblage.leeren() }.value
                    await messen()
                }
            }
        }
    }

    private func titel(_ cid: String) -> String {
        if let c = modell.chats.first(where: { $0.id == cid }) { return modell.titel(c, reisen: []) }
        return "Früherer Chat"
    }

    private func messen() async {
        let ids = modell.chats.map(\.id)
        let (z, n) = await Task.detached { () -> ([Zeile], Int64) in
            var z: [Zeile] = []
            for cid in ids {
                let g = ChatFotoAblage.groesse(cid: cid) + ChatTonAblage.groesse(cid: cid)
                if g > 0 { z.append(Zeile(id: cid, groesse: g)) }
            }
            return (z.sorted { $0.groesse > $1.groesse }, ChatAblage.groesse())
        }.value
        zeilen = z
        nachrichten = n
        geladen = true
    }

    /// Alles, was Chats auf dem Gerät belegen (Text, Fotos, Ton)
    nonisolated static func gesamt() -> Int64 {
        ChatAblage.groesse() + ChatFotoAblage.groesse() + ChatTonAblage.groesse()
    }
}
