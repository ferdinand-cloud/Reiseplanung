import SwiftUI
import YovamoKern

/// „@“ in einer Gruppe: Liste der Mitglieder über der Eingabe, folgt jedem Buchstaben; Antippen setzt „@Name “ ein
/// (Ferdinand 25.12.2026, Messenger-Punkt 8, Web 08t-chat-erwaehnen.js). Eigene Ansicht: nur sie zeichnet beim Tippen neu, nicht der Verlauf.
struct ErwaehnungsListe: View {
    let eingabe: EingabeText
    let chat: Chat
    let modell: ChatModell

    private static let zeile: CGFloat = 48

    var body: some View {
        let L = eingabe.offen.map { ChatErwaehnung.treffer($0.suche, leute: modell.erwaehnbar(chat)) } ?? []
        ZStack {
            if !L.isEmpty {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(L) { p in
                            Button { waehlen(p) } label: {
                                HStack(spacing: 12) {
                                    PersonBild(uid: p.uid, personen: modell.personen, name: p.name, groesse: 32)
                                    Text(p.name).foregroundStyle(Farbe.text).lineLimit(1)
                                    Spacer(minLength: 0)
                                }
                                .padding(.horizontal, 14)
                                .frame(height: Self.zeile)
                            }
                            .buttonStyle(FlaechenStil())
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollGrundAus()
                // höchstens viereinhalb Zeilen: man sieht, dass es weitergeht
                .frame(height: min(CGFloat(L.count), 4.5) * Self.zeile)
                .clipShape(.rect(cornerRadius: 22))
                .glassEffect(.regular, in: .rect(cornerRadius: 22))
                .padding(.horizontal, 12)
                .padding(.bottom, 8)
                .accessibilityIdentifier("chat-erwaehnen")
                .transition(.opacity)
            }
        }
        .animation(.smooth(duration: 0.2), value: L.isEmpty)
    }

    private func waehlen(_ p: ChatErwaehnung.Person) {
        guard let o = eingabe.offen else { return }
        eingabe.wert = ChatErwaehnung.einsetzen(eingabe.wert, o, p)
        eingabe.offen = nil
    }
}
