import SwiftUI
import YovamoKern

/// Hinweis bei neuer Chat-Nachricht in der App (Web 08c-chat-hinweis.js, Entwurf A): Glas-Banner oben mit Profilbild,
/// Name, „jetzt“ und bis zu zwei Zeilen Text. Antippen = Chat öffnen · nach oben wischen = weg · nach unten ziehen =
/// aufklappen mit Antwortfeld (Schnellantwort). Zugeklappt nach 5 s weg, aufgeklappt nach 20 s ohne Eingabe.
/// Kein Hinweis für stumme Chats und den gerade offenen Chat. Ersetzt keine Push-Mitteilungen (kommen mit dem Apple-Konto).
@Observable
final class ChatHinweis {
    static let shared = ChatHinweis()

    struct Eintrag: Identifiable, Equatable {
        let cid: String
        let von: String
        let text: String
        let at: Int64
        var id: String { "\(cid)-\(at)" }
    }

    /// angezeigter Banner (zugeklappt oder als Schnellantwort)
    var aktuell: Eintrag?
    /// neuer Banner über einer offenen Schnellantwort
    var oben: Eintrag?
    var aufgeklappt = false
    /// Chat, den der Banner geöffnet hat
    var offen: OffenerChat?

    struct OffenerChat: Identifiable { let id: String }

    @ObservationIgnored private var gezeigt: [String: Int64] = [:]
    @ObservationIgnored private var erster = true

    /// Aus der Chat-Liste (Horcher) aufgerufen: neue fremde Nachricht in einem nicht offenen, nicht stummen Chat?
    func pruefen(_ chats: [Chat], modell: ChatModell) {
        defer { erster = false }
        for c in chats {
            guard let l = c.letzte, l.at > 0 else { continue }
            let alt = gezeigt[c.id] ?? 0
            gezeigt[c.id] = max(alt, l.at)
            if erster || l.at <= alt || l.von == modell.ich || l.von.isEmpty { continue }
            if modell.offenerChat == c.id || modell.einstellung(c).stumm == true { continue }
            let text = l.text.isEmpty ? (l.foto ? (l.ort.isEmpty ? "Foto" : "Foto · \(l.ort)") : (l.ort.isEmpty ? "Neue Nachricht" : l.ort)) : l.text
            let e = Eintrag(cid: c.id, von: l.von, text: text, at: l.at)
            withAnimation(.spring(duration: 0.4, bounce: 0.15)) {
                if aufgeklappt, aktuell != nil { oben = e } else { aktuell = e; aufgeklappt = false }
            }
        }
    }

    func zuruecksetzen() { gezeigt = [:]; erster = true; aktuell = nil; oben = nil; aufgeklappt = false }
}

extension View {
    /// An der Wurzel der App einhängen (wie `.onlineHerzschlag`)
    func chatHinweis() -> some View { modifier(ChatHinweisSchicht()) }
}

private struct ChatHinweisSchicht: ViewModifier {
    @State private var h = ChatHinweis.shared
    private let modell = ChatModell.shared

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                VStack(spacing: 8) {
                    if let o = h.oben {
                        HinweisBanner(eintrag: o, modell: modell, aufklappbar: false,
                                      weg: { withAnimation(.smooth(duration: 0.3)) { h.oben = nil } },
                                      oeffnen: { h.oben = nil; oeffnen(o.cid) })
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                    if let e = h.aktuell {
                        HinweisBanner(eintrag: e, modell: modell, aufklappbar: true,
                                      weg: { withAnimation(.smooth(duration: 0.3)) { h.aktuell = nil; h.aufgeklappt = false; h.oben = nil } },
                                      oeffnen: { h.aktuell = nil; h.aufgeklappt = false; oeffnen(e.cid) })
                            .id(e.id)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
                .padding(.horizontal, 8)
            }
            .fullScreenCover(item: $h.offen) { o in
                NavigationStack {
                    GespraechAnsicht(cid: o.id, modell: modell, reisen: [])
                        .toolbar {
                            ToolbarItem(placement: .topBarLeading) {
                                Button { h.offen = nil } label: { Image(systemName: "chevron.left") }
                                    .accessibilityLabel("Zurück")
                            }
                        }
                }
            }
    }

    private func oeffnen(_ cid: String) {
        if modell.offenerChat == cid { return }
        h.offen = .init(id: cid)
    }
}

/// Ein Banner; `aufklappbar` = nach unten ziehen zeigt die Schnellantwort
private struct HinweisBanner: View {
    let eintrag: ChatHinweis.Eintrag
    let modell: ChatModell
    let aufklappbar: Bool
    let weg: () -> Void
    let oeffnen: () -> Void
    @State private var h = ChatHinweis.shared
    @State private var y: CGFloat = 0
    @State private var antwort = ""
    @State private var sendet = false
    @State private var fehler: String?
    @State private var letzteEingabe = Date()
    @FocusState private var fokus: Bool

    private var auf: Bool { aufklappbar && h.aufgeklappt }

    var body: some View {
        let c = modell.chat(eintrag.cid)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                bild(c)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(c.map { modell.titel($0, reisen: []) } ?? modell.name(eintrag.von))
                            .font(.subheadline.weight(.semibold)).lineLimit(1)
                        Spacer(minLength: 6)
                        Text("jetzt").font(.caption).foregroundStyle(Farbe.leise)
                    }
                    Group {
                        if c?.gruppe == true {
                            Text("\(Text(modell.name(eintrag.von) + ":").fontWeight(.semibold)) \(eintrag.text)")
                        } else {
                            Text(eintrag.text)
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(Farbe.text)
                    .lineLimit(auf ? 6 : 2)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { oeffnen() }
            if auf {
                HStack(spacing: 8) {
                    TextField("Antworten", text: $antwort, axis: .vertical)
                        .lineLimit(1...4)
                        .focused($fokus)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(Farbe.feld, in: .rect(cornerRadius: 20))
                        .onChange(of: antwort) { letzteEingabe = Date() }
                        .submitLabel(.send)
                    Button { senden() } label: {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 16, weight: .semibold))
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(.glassProminent)
                    .buttonBorderShape(.circle)
                    .disabled(ChatSenden.bereinigt(antwort).isEmpty || sendet)
                    .accessibilityLabel("Senden")
                }
                if let fehler { Text(fehler).font(.caption).foregroundStyle(Farbe.loeschen) }
            }
        }
        .padding(12)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
        .shadow(color: .black.opacity(0.12), radius: 14, y: 6)
        .offset(y: min(y, 0) + max(0, y) * 0.25)
        .gesture(DragGesture(minimumDistance: 8)
            .onChanged { y = $0.translation.height }
            .onEnded { v in
                let dy = v.translation.height, tempo = v.predictedEndTranslation.height
                if dy < -30 || tempo < -120 {
                    weg()
                } else if aufklappbar && !h.aufgeklappt && (dy > 30 || tempo > 120) {
                    withAnimation(.spring(duration: 0.35)) { h.aufgeklappt = true }
                    letzteEingabe = Date()
                    fokus = true
                }
                withAnimation(.spring(duration: 0.3)) { y = 0 }
            })
        .accessibilityAction(named: "Chat öffnen", oeffnen)
        .accessibilityAction(named: "Schließen", weg)
        .task(id: auf) {
            // zugeklappt 5 s, aufgeklappt 20 s ohne Eingabe
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                let grenze: TimeInterval = auf ? 20 : 5
                if Date().timeIntervalSince(auf ? letzteEingabe : startZeit) >= grenze { weg(); return }
            }
        }
    }

    @State private var startZeit = Date()

    @ViewBuilder
    private func bild(_ c: Chat?) -> some View {
        if let c {
            ChatBild(chat: c, ich: modell.ich, personen: modell.personen, groesse: 40)
        } else {
            Circle().fill(Farbe.feld).frame(width: 40, height: 40)
        }
    }

    private func senden() {
        guard let c = modell.chat(eintrag.cid) else { return }
        let t = antwort
        if Wortfilter.anstoessig(t) { fehler = Wortfilter.hinweis; return }
        sendet = true
        let partner = c.partner(ich: modell.ich)
        let mein = modell.personen.personen[modell.ich]?.name ?? ""
        let pn = partner.isEmpty ? "" : modell.name(partner)
        Task {
            let g = GespraechModell(cid: c.id)
            let ok = await g.senden(text: t, antwortAuf: nil, ich: modell.ich, meinName: mein, partner: partner, partnerName: pn)
            sendet = false
            if ok { antwort = ""; weg() } else { fehler = g.sendeFehler ?? "Nicht gesendet. Bitte erneut versuchen." }
        }
    }
}
