import SwiftUI
import YovamoKern

// Chat-Übersicht filtern (Ferdinand 19.12.2026, Bild Projektdateien chat-filter/runde-2.png), gleich wie Web 08p-chat-filter.js:
// runder Filterknopf fest rechts neben den Kapseln „Alle · Ungelesen · Gruppen · Reisen“, Menü am Knopf mit
// „Alle Chats“, „Favoriten“, Abschnitt „Freundesgruppen“ (Enge Freunde zuerst, dann eigene Gruppen) und „Gruppen bearbeiten“.
// Favoriten hängen nur am Chat (chcfg.fav), Freundesgruppen/Enge Freunde an der Person (users/{ich}/fgroups, „enge“ = feste ID).

extension ChatModell {
    func favorit(_ c: Chat) -> Bool { einstellung(c).favorit }
    /// `hinweisen: false` im geöffneten Chat (Chat-Info-Kreis, ⋯-Tafel): der Hinweis erscheint nur in der Übersicht
    /// (Alert in ChatSeite) – aus dem Chat gesetzt, kam er erst beim Zurück (Ferdinand 20.12.2026). Dort zeigt der Kreis den Zustand.
    func favorisieren(_ c: Chat, _ an: Bool, hinweisen: Bool = true) {
        einstellen(c.id, ChatEinstellen.favorit(an), fehlerText: "Favorit nicht gespeichert")
        if hinweisen { hinweis = an ? "Zu Favoriten hinzugefügt" : "Aus Favoriten entfernt" }
    }
    /// Passt der Chat zur Liste aus dem Filterknopf? Freundesgruppen: nur Zweier-Chats mit Mitgliedern
    func passt(_ c: Chat, liste: ChatFilterListe) -> Bool {
        liste.passt(c, ich: ich, favorit: favorit(c)) { g in
            Set(AnkuendigenModell.shared.gruppen.first { $0.id == g }?.mitglieder ?? [])
        }
    }
}

enum ChatFilterText {
    /// Gruppen in Anzeigereihenfolge, „Enge Freunde“ immer zuerst (auch ohne Mitglieder)
    @MainActor static var gruppen: [(id: String, name: String)] {
        ChatFilterListe.reihenfolge(AnkuendigenModell.shared.gruppen.map { (id: $0.id, name: $0.name) })
    }
    @MainActor static func name(_ l: ChatFilterListe) -> String {
        switch l {
        case .keine: "Alle"
        case .favoriten: "Favoriten"
        case .gruppe(let g): gruppen.first { $0.id == g }?.name ?? "Gruppe"
        }
    }
    static func symbol(_ l: ChatFilterListe) -> String {
        switch l {
        case .keine: "bubble.left"
        case .favoriten: "star"
        case .gruppe(let g): g == ChatFilterListe.engeID ? "person.crop.circle.badge.checkmark" : "person.2"
        }
    }
}

/// Erste Kapsel bei gewählter Liste: „Name ×“ in Akzent, Tippen hebt den Filter auf
struct ListenKapsel: View {
    @Binding var liste: ChatFilterListe

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: ChatFilterText.symbol(liste)).font(.system(size: 12, weight: .regular))
            Text(ChatFilterText.name(liste)).font(.subheadline.weight(.semibold))
            Image(systemName: "xmark").font(.system(size: 9, weight: .bold))
                .frame(width: 18, height: 18)
                .background(Farbe.aufAkzent.opacity(0.24), in: Circle())
        }
        .foregroundStyle(Farbe.aufAkzent)
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .padding(.vertical, 7)
        .akzentWahl(true, sonst: Farbe.feld, in: .capsule)
        .contentShape(.capsule)
        // Tippen statt Button (Listenzeile, Fehlerprotokoll 14.12.2026)
        .onTapGesture { withAnimation(.snappy(duration: 0.25)) { liste = .keine } }
        .accessibilityAddTraits([.isButton, .isSelected])
        .accessibilityLabel("\(ChatFilterText.name(liste)) – Filter aufheben")
        .accessibilityIdentifier("chat-filter-liste")
    }
}

/// Runder Filterknopf rechts (blau, wenn eine Liste gewählt ist) mit Menü am Knopf
struct ChatFilterKnopf: View {
    @Binding var liste: ChatFilterListe
    let modell: ChatModell
    @Environment(\.chatOeffnen) private var oeffnen

    var body: some View {
        let an = liste != .keine
        Menu {
            eintrag(.keine, "Alle Chats")
            eintrag(.favoriten, "Favoriten")
            Section("Freundesgruppen") {
                ForEach(ChatFilterText.gruppen, id: \.id) { g in eintrag(.gruppe(g.id), g.name) }
            }
            Button("Gruppen bearbeiten", systemImage: "pencil") { oeffnen?(.freundesgruppen) }
        } label: {
            Image(systemName: "line.3.horizontal.decrease")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(an ? Farbe.aufAkzent : Farbe.text)
                .frame(width: 34, height: 34)
                .akzentWahl(an, sonst: Farbe.feld, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(KreisStil())
        .accessibilityLabel("Nach Favoriten oder Freundesgruppen filtern")
        .accessibilityIdentifier("chat-filter-knopf")
        .task(id: modell.ich) { AnkuendigenModell.shared.starten(ich: modell.ich) }
    }

    private func eintrag(_ l: ChatFilterListe, _ text: String) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.25)) { liste = l }
        } label: {
            let n = l == .keine ? nil : modell.chats.filter { modell.passt($0, liste: l) }.count
            Label(n.map { "\(text)  \($0)" } ?? text, systemImage: liste == l ? "checkmark" : ChatFilterText.symbol(l))
        }
    }
}

/// Leere Liste bei gewählter Liste (Wortlaut wie Web chFiltBody)
struct ChatFilterLeer: View {
    let liste: ChatFilterListe

    var body: some View {
        switch liste {
        case .favoriten:
            ContentUnavailableView("Noch keine Favoriten", systemImage: "star",
                                   description: Text("Halte einen Chat gedrückt und tippe auf „Zu Favoriten“."))
        case .gruppe(let g) where g == ChatFilterListe.engeID:
            ContentUnavailableView("Keine Chats mit engen Freunden", systemImage: ChatFilterText.symbol(liste),
                                   description: Text("Enge Freunde legst du im Profil einer Person fest."))
        default:
            ContentUnavailableView("Keine Chats mit „\(ChatFilterText.name(liste))“", systemImage: "person.2")
        }
    }
}
