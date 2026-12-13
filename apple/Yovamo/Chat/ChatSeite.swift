import SwiftUI
import YovamoKern

// Zuständig: Thread „Chat in der iPhone-App bauen“. Einstieg aus Hauptseiten (Reiter „Chats“).
/// Chat-Übersicht wie die Web-App (08-chat.js `chListHTML`, 08i-chat-gesten.js): fixierte Chats als Kreise oben,
/// Zeile „Archiviert“, dann alle Chats, neueste zuerst. Suche nach Name, Gruppenname und Mitgliedern.
struct ChatSeite: View {
    let uid: String
    let reisen: ReisenModell
    @State private var modell = ChatModell()
    @State private var pfad: [ChatZiel] = []
    @State private var suche = ""

    var body: some View {
        NavigationStack(path: $pfad) {
            ChatListe(modell: modell, reisen: reisen.reisen, suche: suche, archiv: false)
                .navigationTitle("Chats")
                .searchable(text: $suche, prompt: "Suchen")
                .navigationDestination(for: ChatZiel.self) { ziel in
                    switch ziel {
                    case .chat(let cid):
                        GespraechAnsicht(cid: cid, modell: modell, reisen: reisen.reisen)
                    case .archiv:
                        ChatListe(modell: modell, reisen: reisen.reisen, suche: "", archiv: true)
                            .navigationTitle("Archiviert")
                            .navigationBarTitleDisplayMode(.inline)
                    }
                }
        }
        .task(id: uid) { modell.starten(uid: uid) }
    }
}

nonisolated enum ChatZiel: Hashable {
    case chat(String)
    case archiv
}

struct ChatListe: View {
    let modell: ChatModell
    let reisen: [ReiseKopf]
    let suche: String
    let archiv: Bool

    var body: some View {
        let l = modell.liste
        let q = suche.trimmingCharacters(in: .whitespaces)
        Group {
            if modell.laedt && modell.chats.isEmpty {
                ProgressView()
            } else if let f = modell.fehler, modell.chats.isEmpty {
                ContentUnavailableView("Chats nicht geladen", systemImage: "exclamationmark.bubble", description: Text(f))
            } else if modell.chats.isEmpty {
                ContentUnavailableView("Noch keine Chats", systemImage: "bubble.left.and.bubble.right",
                                       description: Text("Chatten kannst du mit Freunden. Neue Chats startest du bis auf Weiteres in der Web-App."))
            } else {
                List {
                    if archiv {
                        ForEach(l.archiviert) { zeile($0) }
                    } else if !q.isEmpty {
                        let treffer = (l.fixiert + l.haupt + l.archiviert).filter { passt($0, q) }
                        if treffer.isEmpty {
                            ContentUnavailableView.search(text: q)
                                .listRowSeparator(.hidden)
                        }
                        ForEach(treffer) { zeile($0) }
                    } else {
                        if !l.fixiert.isEmpty {
                            FixierteChats(chats: l.fixiert, modell: modell, reisen: reisen)
                                .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 10, trailing: 0))
                                .listRowSeparator(.hidden)
                        }
                        if !l.archiviert.isEmpty {
                            NavigationLink(value: ChatZiel.archiv) {
                                HStack(spacing: 14) {
                                    Image(systemName: "archivebox")
                                        .font(.system(size: 19, weight: .light))
                                        .foregroundStyle(Farbe.leise)
                                        .frame(width: 52)
                                    Text("Archiviert").font(.body.weight(.medium))
                                    Spacer()
                                    let n = l.archiviert.filter { modell.ungelesen($0) }.count
                                    if n > 0 { Text("\(n)").font(.subheadline).foregroundStyle(Farbe.akzent) }
                                }
                            }
                        }
                        ForEach(l.haupt) { zeile($0) }
                    }
                }
                .listStyle(.plain)
            }
        }
    }

    private func passt(_ c: Chat, _ q: String) -> Bool {
        if ChatLogik.passt(modell.titel(c, reisen: reisen), suche: q) { return true }
        return c.mitglieder.contains { $0 != modell.ich && ChatLogik.passt(modell.name($0), suche: q) }
    }

    private func zeile(_ c: Chat) -> some View {
        NavigationLink(value: ChatZiel.chat(c.id)) {
            ChatZeile(chat: c, modell: modell, titel: modell.titel(c, reisen: reisen))
        }
        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
    }
}

/// Eine Zeile: Bild, Name, Zeit, letzte Nachricht, stumm und Ungelesen-Punkt
struct ChatZeile: View {
    let chat: Chat
    let modell: ChatModell
    let titel: String

    var body: some View {
        let un = modell.ungelesen(chat)
        let e = modell.einstellung(chat)
        let v = ChatLogik.vorschau(chat, ich: modell.ich, geleert: e.geleert, name: modell.name)
        HStack(spacing: 12) {
            ChatBild(chat: chat, ich: modell.ich, personen: modell.personen)
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(titel)
                        .font(.body.weight(un ? .semibold : .medium))
                        .foregroundStyle(Farbe.text)
                        .lineLimit(1)
                    Spacer(minLength: 6)
                    Text(ChatLogik.zeit(chat.letzte?.at ?? chat.at))
                        .font(.footnote)
                        .foregroundStyle(un ? Farbe.akzent : Farbe.leise)
                }
                HStack(alignment: .top, spacing: 6) {
                    let sym = v.symbol.map { Text("\(Image(systemName: $0)) ") } ?? Text(verbatim: "")
                    Text("\(Text(verbatim: v.wer).foregroundStyle(Farbe.leise))\(sym)\(Text(verbatim: v.text))")
                        .font(.subheadline)
                        .foregroundStyle(un ? Farbe.text : Farbe.leise)
                        .lineLimit(2)
                    Spacer(minLength: 4)
                    if e.stumm == true {
                        Image(systemName: "bell.slash")
                            .font(.caption)
                            .foregroundStyle(Farbe.leise)
                            .accessibilityLabel("Stumm")
                    }
                    if un {
                        Circle().fill(Farbe.akzent).frame(width: 10, height: 10)
                            .padding(.top, 4)
                            .accessibilityLabel("Ungelesen")
                    }
                }
            }
        }
        .contentShape(Rectangle())
    }
}

/// Fixierte Chats (bis zu 3) als runde Bilder in einer Reihe (68 pt)
struct FixierteChats: View {
    let chats: [Chat]
    let modell: ChatModell
    let reisen: [ReiseKopf]

    var body: some View {
        HStack(alignment: .top, spacing: 20) {
            ForEach(chats) { c in
                NavigationLink(value: ChatZiel.chat(c.id)) {
                    VStack(spacing: 6) {
                        ChatBild(chat: c, ich: modell.ich, personen: modell.personen, groesse: 68)
                            .overlay(alignment: .topTrailing) {
                                if modell.ungelesen(c) {
                                    Circle().fill(Farbe.akzent).frame(width: 14, height: 14)
                                        .overlay(Circle().stroke(Color(uiColor: .systemBackground), lineWidth: 2))
                                }
                            }
                        Text(modell.titel(c, reisen: reisen))
                            .font(.caption)
                            .foregroundStyle(Farbe.text)
                            .lineLimit(1)
                            .frame(width: 80)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
