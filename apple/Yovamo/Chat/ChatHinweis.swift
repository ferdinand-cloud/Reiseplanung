import SwiftUI
import YovamoKern

/// Hinweis bei neuer Chat-Nachricht in der App (Web 08c-chat-hinweis.js, Entwurf A): Glas-Banner oben mit Profilbild,
/// Name, „jetzt“ und bis zu zwei Zeilen Text. Antippen = Chat öffnen · nach oben wischen = weg · nach unten ziehen =
/// aufklappen mit Antwortfeld (Schnellantwort). Zugeklappt nach 5 s weg, aufgeklappt nach 20 s ohne Eingabe.
/// Kein Hinweis für stumme (außer ich werde mit @ erwähnt) und archivierte Chats, Blockierte in Gruppen und den gerade offenen Chat. Ersetzt keine Push-Mitteilungen (kommen mit dem Apple-Konto).
@Observable
final class ChatHinweis {
    static let shared = ChatHinweis()

    struct Eintrag: Identifiable, Equatable {
        let cid: String
        let von: String
        let text: String
        let at: Int64
        /// Reaktion/Stimme statt neuer Nachricht (Gruppe: „Name hat …“ ohne Doppelpunkt)
        var ereignis = false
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
    @ObservationIgnored private var gezeigtEv: [String: Int64] = [:]
    @ObservationIgnored private var erster = true
    /// Beginn der Überwachung: was älter ist, kommt beim Start nur verspätet vom Server (erster Stand aus dem Zwischenspeicher)
    /// und ist kein neuer Hinweis (2 min Spielraum für ungleiche Uhren)
    @ObservationIgnored private var beginn = ChatLogik.jetztMs()
    private func alt(_ at: Int64) -> Bool { at < beginn - 120_000 }

    /// Aus der Chat-Liste (Horcher) aufgerufen: neue fremde Nachricht in einem nicht offenen, nicht stummen Chat?
    func pruefen(_ chats: [Chat], modell: ChatModell) {
        defer { erster = false }
        for c in chats {
            ereignisPruefen(c, modell: modell)
            guard let l = c.letzte, l.at > 0 else { continue }
            let alt = gezeigt[c.id] ?? 0
            gezeigt[c.id] = max(alt, l.at)
            if erster || l.at <= alt || self.alt(l.at) || l.von == modell.ich || l.von.isEmpty { continue }
            let ein = modell.einstellung(c)
            if modell.offenerChat == c.id || ein.archiviert || (ein.stumm == true && !ChatErwaehnung.neu(c, ich: modell.ich)) { continue }
            if c.gruppe && Sicherheit.shared.istBlockiert(l.von) { continue }
            if !MitteilungsArt.an("chat") { continue }   // Fotos/Profil-Thread: Einstellungen › Mitteilungen › Chat aus (Web ntOn("chat"))
            let text = l.text.isEmpty ? (l.foto ? (l.ort.isEmpty ? "Foto" : l.ort.contains("Foto") ? l.ort : "Foto · \(l.ort)") : (l.ort.isEmpty ? "Neue Nachricht" : l.ort)) : l.text
            let e = Eintrag(cid: c.id, von: l.von, text: text, at: l.at)
            withAnimation(.spring(duration: 0.4, bounce: 0.15)) {
                if aufgeklappt, aktuell != nil { oben = e } else { aktuell = e; aufgeklappt = false }
            }
        }
    }

    /// Reaktion/Stimme einer anderen Person auf eine eigene Nachricht (`ev`, Web chEvSeen; Fehlerprotokoll 18.12.2026)
    private func ereignisPruefen(_ c: Chat, modell: ChatModell) {
        guard let e = c.ereignis else { return }
        let alt = gezeigtEv[c.id] ?? 0
        gezeigtEv[c.id] = max(alt, e.at)
        if erster || e.at <= alt || self.alt(e.at) || !e.fuerMich(modell.ich) { return }
        let ein = modell.einstellung(c)
        if modell.offenerChat == c.id || ein.archiviert || ein.stumm == true || !MitteilungsArt.an("chat") { return }
        if c.gruppe && Sicherheit.shared.istBlockiert(e.von) { return }
        let h = Eintrag(cid: c.id, von: e.von, text: e.text, at: e.at, ereignis: true)
        withAnimation(.spring(duration: 0.4, bounce: 0.15)) {
            if aufgeklappt, aktuell != nil { oben = h } else { aktuell = h; aufgeklappt = false }
        }
    }

    func zuruecksetzen() { gezeigt = [:]; gezeigtEv = [:]; erster = true; beginn = ChatLogik.jetztMs(); aktuell = nil; oben = nil; aufgeklappt = false }
}

extension View {
    /// An der Wurzel der App einhängen (wie `.onlineHerzschlag`)
    func chatHinweis() -> some View { modifier(ChatHinweisSchicht()) }
}

private struct ChatHinweisSchicht: ViewModifier {
    @State private var h = ChatHinweis.shared
    private let modell = ChatModell.shared

    @State private var spieler = SprachSpieler.shared
    /// Chat, über dem der Hinweis einen anderen geöffnet hat
    @State private var darunter: String?

    func body(content: Content) -> some View {
        let leiste = spieler.chat.map { $0 != modell.offenerChat } ?? false
        content
            // Postausgang: offline gesendete Fotoalben beim Start und bei Netz automatisch senden (Speicherkonzept 17.12.2026)
            .task { ChatPostausgangLauf.shared.starten() }
            // Abgleich: Nachrichten, Fotos und Sprachnachrichten aller Chats von selbst aufs iPhone (Speicherkonzept 2d)
            .task { ChatAbgleich.shared.starten() }
            // Laufende Sprachnachricht, Chat verlassen: Leiste oben schiebt die Seiten nach unten (wie WhatsApp, Ferdinand 14.12.2026)
            .safeAreaInset(edge: .top, spacing: 0) {
                if leiste, let cid = spieler.chat {
                    SprachLeiste(cid: cid, modell: modell, spieler: spieler) { oeffnen(cid) }
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(.smooth(duration: 0.3), value: leiste)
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
            // Chat aus dem Hinweis: Seite von rechts über der aktuellen Seite, Zurück (‹ oder Wischen vom linken Rand)
            // führt genau dorthin zurück, wo man war (Web chopen + pgFrom). Vorher Vollbild von unten ohne Zurückwischen.
            .fullScreenCover(item: $h.offen) { o in
                SeiteVonRechts { zu in
                    NavigationStack {
                        GespraechAnsicht(cid: o.id, modell: modell, reisen: []) { zu() }
                            .profilZiele(uid: modell.ich)   // Kontaktkarte, Mitglieder: ohne Ziel tat der Tipp hier nichts
                            .navigationBarBackButtonHidden()
                            .toolbar {
                                ToolbarItem(placement: .topBarLeading) {
                                    Button { zu() } label: { Image(systemName: "chevron.left") }
                                        .accessibilityLabel("Zurück")
                                }
                            }
                    }
                } fertig: {
                    // lag darunter schon ein Chat, ist der jetzt wieder der offene (kein Banner für ihn)
                    modell.offenerChat = darunter
                    darunter = nil
                    var t = Transaction()
                    t.disablesAnimations = true
                    withTransaction(t) { h.offen = nil }
                }
                .presentationBackground(.clear)
            }
    }

    private func oeffnen(_ cid: String) {
        if modell.offenerChat == cid { return }
        if h.offen == nil { darunter = modell.offenerChat }
        // ohne Hochfahr-Animation des Vollbilds: die Seite fährt selbst von rechts herein (SeiteVonRechts)
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) { h.offen = .init(id: cid) }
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
                            Text("\(Text(modell.name(eintrag.von) + (eintrag.ereignis ? "" : ":")).fontWeight(.semibold)) \(eintrag.text)")
                        } else if eintrag.ereignis {
                            Text("Hat " + eintrag.text.dropFirst(4))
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
            .onTapGesture { entwurfMerken(); oeffnen() }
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
                    entwurfMerken()
                    weg()
                } else if aufklappbar && !h.aufgeklappt && (dy > 30 || tempo > 120) {
                    withAnimation(.spring(duration: 0.35)) { h.aufgeklappt = true }
                    letzteEingabe = Date()
                    fokus = true
                }
                withAnimation(.spring(duration: 0.3)) { y = 0 }
            })
        .accessibilityAction(named: "Chat öffnen") { entwurfMerken(); oeffnen() }
        .accessibilityAction(named: "Schließen") { entwurfMerken(); weg() }
        .task(id: auf) {
            // zugeklappt 5 s, aufgeklappt 20 s ohne Eingabe
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                // angefangene Antwort nie von selbst wegnehmen (wie Web cbnTimer)
                if auf, !sendet, !ChatSenden.bereinigt(antwort).isEmpty { continue }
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
        // Antworten heißt gelesen: vor dem Senden, danach ist die eigene Nachricht die letzte und niemand schriebe die Lesestelle mehr
        // (die andere Person behielt graue Haken, Nachtprüfung 25.12.2026)
        modell.alsGelesen(c.id)
        let partner = c.partner(ich: modell.ich)
        let mein = modell.personen.personen[modell.ich]?.name ?? ""
        let pn = partner.isEmpty ? "" : modell.name(partner)
        Task {
            let g = GespraechModell(cid: c.id)
            let ok = await g.senden(text: t, antwortAuf: nil, ich: modell.ich, meinName: mein, partner: partner, partnerName: pn)
            sendet = false
            if ok {
                antwort = ""
                if h.aktuell?.id == eintrag.id { weg() }
            } else {
                fehler = g.sendeFehler ?? "Nicht gesendet. Bitte erneut versuchen."
                if h.aktuell?.id != eintrag.id { entwurfMerken() }   // Banner schon zu: Text nicht verlieren
            }
        }
    }

    /// angefangene, nicht gesendete Antwort als Entwurf in den Chat legen, außer dort steht schon einer
    private func entwurfMerken() {
        guard !sendet, !ChatSenden.bereinigt(antwort).isEmpty, modell.entwurfText(eintrag.cid) == nil else { return }
        modell.entwurf(eintrag.cid, text: antwort, antwort: modell.entwuerfe[eintrag.cid]?.re)
    }
}

/// Leiste oben bei laufender Sprachnachricht außerhalb ihres Chats: Pause/Weiter · Profilbild mit Mikrofon · Name ·
/// × beendet; Tipp auf Bild/Name öffnet den Chat; dünner Fortschritt unten. Glas statt WhatsApp-Grün.
private struct SprachLeiste: View {
    let cid: String
    let modell: ChatModell
    let spieler: SprachSpieler
    let oeffnen: () -> Void

    var body: some View {
        let von = spieler.von ?? ""
        let c = modell.chat(cid)
        let name = von == modell.ich ? "Du" : (von.isEmpty ? (c.map { modell.titel($0, reisen: []) } ?? "Sprachnachricht") : modell.name(von))
        let anteil = spieler.dauer > 0 ? min(1, spieler.zeit / spieler.dauer) : 0
        HStack(spacing: 12) {
            Button { spieler.pauseUmschalten() } label: {
                Image(systemName: spieler.spielt ? "pause.fill" : "play.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Farbe.akzent)
                    .frame(width: 36, height: 36)
                    .contentShape(.circle)
            }
            .buttonStyle(KreisStil())
            .accessibilityLabel(spieler.spielt ? "Sprachnachricht anhalten" : "Sprachnachricht weiter abspielen")
            Button(action: oeffnen) {
                HStack(spacing: 10) {
                    PersonBild(uid: von.isEmpty ? modell.ich : von, personen: modell.personen, name: name, groesse: 32)
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: "mic.fill")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(Farbe.akzent)
                                .padding(3)
                                .background(.background, in: .circle)
                                .offset(x: 4, y: 3)
                        }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(name).font(.subheadline.weight(.semibold)).foregroundStyle(Farbe.text).lineLimit(1)
                        if let c, c.gruppe {
                            Text(modell.titel(c, reisen: [])).font(.caption).foregroundStyle(Farbe.leise).lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(KreisStil())
            .accessibilityLabel("Sprachnachricht von \(name), Chat öffnen")
            Button(role: .close) { spieler.stopp() } label: { Image(systemName: "xmark") }
                .buttonStyle(KreisStil())
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Farbe.leise)
                .frame(width: 36, height: 36)
                .accessibilityLabel("Sprachnachricht beenden")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .overlay(alignment: .bottomLeading) {
            GeometryReader { geo in
                Capsule().fill(Farbe.akzent).frame(width: geo.size.width * anteil, height: 2)
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
            .padding(.horizontal, 18)
            .allowsHitTesting(false)
        }
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
        .padding(.horizontal, 8)
        .padding(.bottom, 4)
    }
}

/// Seite, die wie ein Push von rechts hereinfährt, obwohl sie als Vollbild über allem liegt (Hinweis-Banner, Sprachleiste).
/// Zurückwischen vom linken Rand folgt dem Finger, die Seite darunter bleibt sichtbar und wird leicht abgedunkelt.
struct SeiteVonRechts<Inhalt: View>: View {
    /// false: Randstreifen ruht (eine Seite im eigenen Stapel liegt darüber, dort wischt Apples Zurück)
    var randAktiv = true
    @ViewBuilder let inhalt: (_ schliessen: @escaping () -> Void) -> Inhalt
    let fertig: () -> Void
    @State private var x: CGFloat = 0
    @State private var da = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width + geo.safeAreaInsets.leading + geo.safeAreaInsets.trailing
            ZStack(alignment: .leading) {
                Color.black.opacity(da ? 0.18 * (1 - min(1, x / max(1, w))) : 0)
                    .ignoresSafeArea()
                inhalt({ zu(w) })
                    .background(Color(uiColor: .systemBackground).ignoresSafeArea())
                    .offset(x: da ? x : w)
                    .shadow(color: .black.opacity(da ? 0.12 : 0), radius: 12, x: -2)
                // Randstreifen für das Zurückwischen (der Rest des Chats behält seine eigenen Gesten)
                Color.clear
                    .frame(width: 22)
                    .contentShape(.rect)
                    .ignoresSafeArea()
                    .allowsHitTesting(randAktiv)
                    .gesture(
                        DragGesture(minimumDistance: 8, coordinateSpace: .global)
                            .onChanged { g in x = max(0, g.translation.width) }
                            .onEnded { g in
                                let schwung = g.predictedEndTranslation.width
                                if g.translation.width > w * 0.33 || schwung > w * 0.6 { zu(w) }
                                else { withAnimation(.spring(duration: 0.3, bounce: 0.1)) { x = 0 } }
                            }
                    )
            }
            .onAppear { withAnimation(.spring(duration: 0.42, bounce: 0.05)) { da = true } }
        }
    }

    private func zu(_ w: CGFloat) {
        withAnimation(.spring(duration: 0.32, bounce: 0)) { x = w } completion: { fertig() }
    }
}
