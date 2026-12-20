import SwiftUI
import YovamoKern

/// ⋯ im Chatkopf wie WhatsApp (Ferdinand 20.12.2026, IMG_3549/IMG_3552, Entwurf C1; Web `08q-chat-kopfmenue.js`).
/// Rechts im Kopf statt Video/Anruf. Der Knopf öffnet nur die Tafel `ChatKopfTafel`.
/// Ferdinand 20.12.2026 08:24 (IMG_3555): das Apple-Menü wuchs aus dem Knopf und lag über Kapsel und ⋯, die Kreise ohne Text
/// → eigene Tafel UNTER dem Kopf (wie Web), Kreise mit Text darunter. Kein `.popover` am ToolbarItem (FALLEN 11: liegt oben links).
struct ChatKopfMenueKnopf: View {
    @Binding var offen: Bool

    var body: some View {
        Button {
            withAnimation(.smooth(duration: 0.28)) { offen.toggle() }
        } label: {
            // ohne eigenen Rahmen: die Kopfleiste gibt dem einzelnen Symbol den runden Glaskreis wie dem Zurück-Knopf
            // (mit .frame(44) legte iOS seinen Innenabstand dazu → breite Kapsel, Mac-Lauf 20.12.2026)
            Image(systemName: "ellipsis")
                .foregroundStyle(Farbe.text)
        }
        .accessibilityLabel("Weitere Optionen")
        .accessibilityIdentifier("chat-kopf-mehr")
    }
}

/// Die Tafel unter dem Kopf: oben drei Kreise Suchen · Stumm · Profil (Gruppe/Reisechat: Info) mit Text darunter,
/// darunter „Reise“: Zu Reise hinzufügen (nicht im Reisechat), Tavi fragen; dann Zu Favoriten, Nachrichten auswählen.
/// Einbau: `.overlay(alignment: .topTrailing)` an der Gesprächsseite; Tipp daneben schließt nur die Tafel.
struct ChatKopfTafel: View {
    @Binding var offen: Bool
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
    @Environment(\.accessibilityReduceMotion) private var wenigBewegung
    /// Aktion erst nach dem Schließen der Tafel (sonst stößt ein Blatt mit dem Ausblenden zusammen)
    @State private var danach: (() -> Void)?

    var body: some View {
        ZStack(alignment: .topTrailing) {
            if offen {
                Color.black.opacity(0.001)
                    .ignoresSafeArea()
                    .onTapGesture { schliessen(nil) }
                    .accessibilityHidden(true)
                tafel
                    .padding(.trailing, 12).padding(.top, 6)
                    .transition(wenigBewegung ? .opacity : .scale(scale: 0.85, anchor: .topTrailing).combined(with: .opacity))
            }
        }
        .onChange(of: offen) { _, auf in
            if !auf, let d = danach { danach = nil; DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { d() } }
        }
    }

    private func schliessen(_ a: (() -> Void)?) {
        danach = a
        withAnimation(.smooth(duration: 0.22)) { offen = false }
    }

    private var tafel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                kreis("Suchen", "magnifyingglass", id: "chat-kopf-suchen") { schliessen(suchen) }
                // Stumm schaltet sofort um, die Tafel bleibt offen (Kreis zeigt den neuen Zustand)
                kreis("Stumm", stumm ? "bell.slash.fill" : "bell", an: stumm, id: "chat-kopf-stumm") { stummSchalten() }
                kreis(gruppe ? "Info" : "Profil", gruppe ? "info.circle" : "person", id: "chat-kopf-profil") { schliessen(profil) }
            }
            .padding(.vertical, 12)
            Divider().padding(.horizontal, 14)
            Text("Reise").font(.footnote.weight(.semibold)).foregroundStyle(Farbe.leise)
                .padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 2)
            if !reisechat {
                zeile("Zu Reise hinzufügen", gruppe ? "Alle hier als Mitreisende oder Beobachter" : "als Mitreisende oder Beobachter",
                      id: "chat-kopf-reise") { Image(systemName: "person.badge.plus").fein(19) } aktion: { schliessen(zuReise) }
            }
            zeile("Tavi fragen", gruppe ? "Was habe ich verpasst?" : "Ideen für eure nächste Reise",
                  id: "chat-kopf-tavi") { Image("tavi").renderingMode(.original).resizable().scaledToFit().frame(width: 24, height: 24) } aktion: { schliessen(tavi) }
            Divider().padding(.horizontal, 14).padding(.vertical, 4)
            zeile(favorit ? "Aus Favoriten entfernen" : "Zu Favoriten", nil, id: "chat-kopf-favorit") {
                Image(systemName: favorit ? "star.fill" : "star").fein(19)
            } aktion: { schliessen(favorisieren) }
            zeile("Nachrichten auswählen", nil, id: "chat-kopf-auswaehlen") {
                Image(systemName: "checkmark.circle").fein(19)
            } aktion: { schliessen(auswaehlen) }
                .padding(.bottom, 6)
        }
        .frame(width: 300)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("chat-kopf-tafel")
    }

    private func kreis(_ text: String, _ symbol: String, an: Bool = false, id: String, aktion: @escaping () -> Void) -> some View {
        Button(action: aktion) {
            VStack(spacing: 6) {
                Image(systemName: symbol).fein(19)
                    .foregroundStyle(an ? Farbe.aufAkzent : Farbe.text)
                    .frame(width: 48, height: 48)
                    .akzentWahl(an, sonst: Color(.tertiarySystemFill), in: Circle())
                Text(text).font(.footnote).foregroundStyle(Farbe.text)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(text)
        .accessibilityIdentifier(id)
    }

    private func zeile<S: View>(_ titel: String, _ unter: String?, id: String, @ViewBuilder symbol: () -> S,
                                aktion: @escaping () -> Void) -> some View {
        Button(action: aktion) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(titel).font(.body).foregroundStyle(Farbe.text)
                    if let unter { Text(unter).font(.subheadline).foregroundStyle(Farbe.leise) }
                }
                Spacer(minLength: 8)
                symbol().foregroundStyle(Farbe.text).frame(width: 26)
            }
            .padding(.horizontal, 18).padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(id)
    }
}
