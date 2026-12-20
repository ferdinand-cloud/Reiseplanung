import SwiftUI
import YovamoKern

/// ⋯ im Chatkopf wie WhatsApp (Ferdinand 20.12.2026, IMG_3549/IMG_3552, Entwurf C1; Web `08q-chat-kopfmenue.js`).
/// Rechts im Kopf statt Video/Anruf. Apple-Menü am Knopf (wächst aus dem Knopf): oben drei Kreise Suchen · Stumm · Profil
/// (Gruppe/Reisechat: Info), darunter „Reise“: Zu Reise hinzufügen (nicht im Reisechat), Tavi fragen; dann Zu Favoriten,
/// Nachrichten auswählen. Die Kreise sind eine `ControlGroup` – iOS zeigt sie im Menü als Reihe mit Symbol und Text.
struct ChatKopfMenue: View {
    let gruppe: Bool
    let reisechat: Bool
    let stumm: Bool
    let favorit: Bool
    var suchen: () -> Void
    var stummSchalten: () -> Void
    var profil: () -> Void
    var zuReise: () -> Void
    var tavi: () -> Void
    var favorisieren: () -> Void
    var auswaehlen: () -> Void

    var body: some View {
        Menu {
            ControlGroup {
                Button(action: suchen) { Label("Suchen", systemImage: "magnifyingglass") }
                Button(action: stummSchalten) { Label("Stumm", systemImage: stumm ? "bell.slash.fill" : "bell") }
                Button(action: profil) { Label(gruppe ? "Info" : "Profil", systemImage: gruppe ? "info.circle" : "person") }
            }
            .controlGroupStyle(.compactMenu)
            Section("Reise") {
                if !reisechat {
                    // zweite Zeile: iOS zeigt sie im Menü nur als eigenes Text direkt im Button-Label (in Label{} geht sie verloren)
                    Button(action: zuReise) {
                        Label("Zu Reise hinzufügen", systemImage: "person.badge.plus")
                        Text(gruppe ? "Alle hier als Mitreisende oder Beobachter" : "als Mitreisende oder Beobachter")
                    }
                    .accessibilityIdentifier("chat-kopf-reise")
                }
                Button(action: tavi) {
                    Label { Text("Tavi fragen") } icon: { Image("tavi").renderingMode(.original) }
                    Text(gruppe ? "Was habe ich verpasst?" : "Ideen für eure nächste Reise")
                }
                .accessibilityIdentifier("chat-kopf-tavi")
            }
            Section {
                Button(action: favorisieren) {
                    Label(favorit ? "Aus Favoriten entfernen" : "Zu Favoriten", systemImage: favorit ? "star.fill" : "star")
                }
                Button(action: auswaehlen) { Label("Nachrichten auswählen", systemImage: "checkmark.circle") }
                    .accessibilityIdentifier("chat-kopf-auswaehlen")
            }
        } label: {
            // ohne eigenen Rahmen: die Kopfleiste gibt dem einzelnen Symbol den runden Glaskreis wie dem Zurück-Knopf
            // (mit .frame(44) legte iOS seinen Innenabstand dazu → breite Kapsel, Mac-Lauf 20.12.2026)
            Image(systemName: "ellipsis")
                .foregroundStyle(Farbe.text)
        }
        .tint(Farbe.text)
        .accessibilityLabel("Weitere Optionen")
        .accessibilityIdentifier("chat-kopf-mehr")
    }
}
