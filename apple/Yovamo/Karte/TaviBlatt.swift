import SwiftUI
import YovamoKern

/// Tavi, der KI-Assistent – Vorschau wie in der Web-App (13-kartenpunkte.js openAiChat):
/// Kopf mit Figur · Verlauf · Neuer Chat · ×, Begrüßung je Lage (zu Hause / vor der Reise / unterwegs),
/// Vorschläge mit fester Beispielantwort, frei getippte Fragen bekommen „kommt bald“.
/// Chats liegen wie im Web nur auf diesem Gerät.
struct TaviBlatt: View {
    /// Lage wie Web aiLage(): laufende Reise = tag, Reise in ≤ 14 Tagen = reise, sonst welt
    let lage: TaviLage
    /// Tavi in einem Bereich (Reiseseite, Ortskarte, Chat …): eigene Begrüßung und Vorschläge (Web tvCtx)
    var kontext: TaviKontext? = nil

    @State private var chat = TaviChat.neu()
    @State private var ansicht: Ansicht = .chat
    @State private var eingabe = ""
    @State private var arbeitet = false
    @State private var figur = "tavi-main"
    @State private var gespeichert: [TaviChat] = TaviSpeicher.laden()
    @State private var loeschen: TaviChat?
    @State private var diktierHinweis = false
    @FocusState private var feldAktiv: Bool
    @Environment(\.dismiss) private var schliessen
    @Environment(\.accessibilityReduceMotion) private var wenigBewegung

    private enum Ansicht { case chat, verlauf, sprache }

    var body: some View {
        VStack(spacing: 0) {
            kopf
            switch ansicht {
            case .chat: verlauf(chat)
            case .verlauf: verlaufListe
            case .sprache: sprachchat
            }
            if ansicht == .chat { fuss }
        }
        .background(Farbe.grund)
        .bereich()
        .task { await begruessen() }
        .confirmationDialog("Chat löschen?", isPresented: Binding(get: { loeschen != nil }, set: { if !$0 { loeschen = nil } }), titleVisibility: .visible) {
            Button("Löschen", role: .destructive) { if let c = loeschen { entfernen(c) } }
        } message: {
            Text("Der Chat wird von diesem Gerät entfernt.")
        }
    }

    // MARK: Kopf

    private var kopf: some View {
        HStack(spacing: 10) {
            if ansicht == .chat {
                Image(figur)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 40, height: 40)
                    .contentTransition(.opacity)
            } else {
                Button { ansicht = .chat } label: { Image(systemName: "chevron.left") }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .accessibilityLabel("Zurück zum Chat")
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(titel).font(.headline).foregroundStyle(Farbe.text)
                Text(untertitel).font(.footnote).foregroundStyle(Farbe.leise)
            }
            Spacer(minLength: 0)
            if ansicht == .chat {
                Button { abschliessen(); ansicht = .verlauf } label: { Image(systemName: "clock.arrow.circlepath") }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .accessibilityLabel("Chat-Verlauf")
            }
            if ansicht != .sprache {
                Button { neuerChat() } label: { Image(systemName: "square.and.pencil") }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .accessibilityLabel("Neuer Chat")
            }
            SchliessenKnopf { abschliessen(); schliessen() }
        }
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, 8)
    }

    private func antwort(_ frage: String) -> String {
        kontext?.antwort(auf: frage) ?? TaviText.antwort(auf: frage)
    }

    private var titel: String {
        switch ansicht { case .chat: "Tavi"; case .verlauf: "Verlauf"; case .sprache: "Sprachchat" }
    }

    private var untertitel: String {
        switch ansicht {
        case .chat: kontext?.untertitel ?? "KI-Assistent · Vorschau"
        case .sprache: "Vorschau"
        case .verlauf: gespeichert.isEmpty ? "Noch keine Chats" : "\(gespeichert.count) \(gespeichert.count == 1 ? "Chat" : "Chats") auf diesem Gerät"
        }
    }

    // MARK: Chat

    private func verlauf(_ c: TaviChat) -> some View {
        ScrollViewReader { leser in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(c.nachrichten) { n in zeile(n).id(n.id) }
                    if arbeitet && c.nachrichten.last?.vonMir == true {
                        HStack(alignment: .top, spacing: 8) {
                            Image("tavi").resizable().scaledToFit().frame(width: 26, height: 26)
                            Image(systemName: "ellipsis")
                                .symbolEffect(.variableColor.iterative, options: .repeating)
                                .foregroundStyle(Farbe.leise)
                                .padding(.horizontal, 14).padding(.vertical, 10)
                                .background(Farbe.feld, in: Capsule())
                                .accessibilityLabel("KI schreibt")
                        }
                        .id("tippt")
                    }
                }
                .padding(16)
            }
            .scrollGrundAus()
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: c.nachrichten.last?.text) { _, _ in
                withAnimation(Bewegung.ruhig) { leser.scrollTo(c.nachrichten.last?.id, anchor: .bottom) }
            }
        }
    }

    @ViewBuilder private func zeile(_ n: TaviNachricht) -> some View {
        if n.vonMir {
            HStack {
                Spacer(minLength: 48)
                Text(n.text)
                    .foregroundStyle(Farbe.aufAkzent)
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    .akzentFlaeche(RoundedRectangle(cornerRadius: 18))
            }
        } else {
            HStack(alignment: .top, spacing: 8) {
                Image("tavi").resizable().scaledToFit().frame(width: 26, height: 26)
                Text(TaviText.formatiert(n.text))
                    .foregroundStyle(Farbe.text)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
        }
    }

    private var fuss: some View {
        VStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(kontext?.vorschlaege ?? TaviText.vorschlaege(lage), id: \.frage) { v in
                        Button { eingabe = v.frage; feldAktiv = true } label: {
                            Label(v.frage, systemImage: "sparkles")
                                .font(.subheadline)
                                .foregroundStyle(Farbe.text)
                                .padding(.horizontal, 12).padding(.vertical, 8)
                                .glassEffect(.regular.interactive(), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
            .scrollGrundAus()
            HStack(alignment: .bottom, spacing: 8) {
                TextField(diktierHinweis ? "Diktieren über das Mikrofon der Tastatur" : "Frag die KI …", text: $eingabe, axis: .vertical)
                    .lineLimit(1...5)
                    .focused($feldAktiv)
                    .submitLabel(.send)
                    .onSubmit { senden() }
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .accessibilityLabel("Nachricht an den KI-Assistenten")
                if eingabe.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Button { diktieren() } label: { Image(systemName: "mic") }
                        .accessibilityLabel("Diktieren")
                        .padding(.bottom, 10)
                    Button { abschliessen(); ansicht = .sprache } label: { Image(systemName: "waveform") }
                        .accessibilityLabel("Sprachchat mit der KI")
                        .padding(.trailing, 6).padding(.bottom, 10)
                } else {
                    Button { senden() } label: {
                        Image(systemName: "arrow.up").fontWeight(.semibold).foregroundStyle(Farbe.aufAkzent)
                            .frame(width: 32, height: 32).akzentFlaeche(Circle())
                    }
                    .disabled(arbeitet)
                    .accessibilityLabel("Senden")
                    .padding(.trailing, 5).padding(.bottom, 5)
                }
            }
            .foregroundStyle(Farbe.leise)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 22))
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
        .padding(.top, 6)
    }

    // MARK: Verlauf und Sprachchat

    private var verlaufListe: some View {
        Group {
            if gespeichert.isEmpty {
                VStack(spacing: 12) {
                    Image("tavi").resizable().scaledToFit().frame(width: 56, height: 56)
                    Text("Noch keine Chats.\nDeine Unterhaltungen mit der KI erscheinen hier.")
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Farbe.leise)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(gespeichert) { c in
                        Button { oeffnen(c) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.titel).foregroundStyle(Farbe.text).lineLimit(1)
                                Text(TaviText.wann(c.zeit) + (c.id == chat.id ? " · geöffnet" : ""))
                                    .font(.footnote).foregroundStyle(Farbe.leise)
                            }
                        }
                        .swipeActions {
                            Button { loeschen = c } label: { Image(systemName: "trash") }
                                .tint(Farbe.loeschen)
                                .accessibilityLabel("Chat löschen")
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .scrollContentBackground(.hidden)
            }
        }
    }

    private var sprachchat: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "waveform.circle.fill")
                .font(.system(size: 88, weight: .light))
                .foregroundStyle(Farbe.akzent.gradient)
                .symbolEffect(.pulse, options: .repeating, isActive: !wenigBewegung)
            Text("Sprich einfach mit der KI").font(.title3.weight(.semibold)).foregroundStyle(Farbe.text)
            Text("Stell deine Fragen per Stimme – „Was ist das Flatiron Building?“ – und die KI antwortet dir laut, ganz ohne Tippen. Praktisch unterwegs, wenn du die Hände nicht frei hast.")
                .multilineTextAlignment(.center)
                .foregroundStyle(Farbe.leise)
                .padding(.horizontal, 28)
            Text("Der Sprachchat ist in der aktuellen Version noch nicht verfügbar.")
                .font(.footnote).foregroundStyle(Farbe.leise)
            Spacer()
        }
        .hauptAktionUnten {
            HauptAktion(titel: "Zurück zum Chat", symbol: "bubble.left") { ansicht = .chat }
        }
    }

    // MARK: Abläufe

    private func begruessen() async {
        guard chat.nachrichten.count == 1, chat.nachrichten[0].text.isEmpty else { return }
        await schreiben(kontext?.begruessung ?? TaviText.begruessung(lage), index: 0)
    }

    /// Text Wort für Wort aufbauen (Web aiStream: zwei Wörter je 28 ms)
    private func schreiben(_ text: String, index: Int) async {
        arbeitet = true
        defer { arbeitet = false }
        let id = chat.id
        if wenigBewegung {
            chat.nachrichten[index].text = text
        } else {
            let woerter = text.split(separator: " ", omittingEmptySubsequences: false)
            var n = 0
            while n < woerter.count {
                n = min(woerter.count, n + 2)
                guard chat.id == id, index < chat.nachrichten.count else { return }
                chat.nachrichten[index].text = woerter[0..<n].joined(separator: " ")
                try? await Task.sleep(for: .milliseconds(28))
            }
        }
        if index > 0 {
            figur = "tavi-happy"
            speichern()
            try? await Task.sleep(for: .seconds(1.8))
        }
        figur = "tavi-main"
    }

    private func senden() {
        let t = eingabe.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty, !arbeitet else { return }
        eingabe = ""
        diktierHinweis = false
        chat.nachrichten.append(TaviNachricht(vonMir: true, text: t))
        speichern()
        arbeitet = true
        figur = "tavi-think"
        let id = chat.id
        Task {
            try? await Task.sleep(for: .milliseconds(wenigBewegung ? 0 : 750))
            // Verlauf inzwischen geöffnet: `abschliessen` hat die Antwort schon ergänzt, sonst stünde sie doppelt da
            guard chat.id == id, chat.nachrichten.last?.vonMir == true else { arbeitet = false; return }
            chat.nachrichten.append(TaviNachricht(vonMir: false, text: ""))
            await schreiben(antwort(t), index: chat.nachrichten.count - 1)
        }
    }

    /// Diktieren: in der App über das Mikrofon der Tastatur (keine eigene Spracherkennung nötig)
    private func diktieren() {
        diktierHinweis = true
        feldAktiv = true
        Task {
            try? await Task.sleep(for: .seconds(4))
            diktierHinweis = false
        }
    }

    /// Laufende Antwort sofort fertig zeigen (Web aiFinish)
    private func abschliessen() {
        if let i = chat.nachrichten.indices.last, !chat.nachrichten[i].vonMir, arbeitet || chat.nachrichten[i].text.isEmpty, i > 0, chat.nachrichten[i - 1].vonMir {
            chat.nachrichten[i].text = antwort(chat.nachrichten[i - 1].text)
        } else if chat.nachrichten.last?.vonMir == true {
            chat.nachrichten.append(TaviNachricht(vonMir: false, text: antwort(chat.nachrichten.last!.text)))
        }
        arbeitet = false
        speichern()
    }

    private func neuerChat() {
        abschliessen()
        ansicht = .chat
        if chat.mitFrage { chat = .neu() } else { chat.nachrichten[0].text = "" }
        Task { await begruessen() }
        feldAktiv = true
    }

    private func oeffnen(_ c: TaviChat) {
        chat = c
        ansicht = .chat
    }

    private func entfernen(_ c: TaviChat) {
        gespeichert.removeAll { $0.id == c.id }
        if chat.id == c.id { chat = .neu(); Task { await begruessen() } }
        TaviSpeicher.sichern(gespeichert)
    }

    private func speichern() {
        guard chat.mitFrage else { return }
        chat.zeit = Date()
        gespeichert.removeAll { $0.id == chat.id }
        gespeichert.insert(chat, at: 0)
        gespeichert = Array(gespeichert.prefix(50))
        TaviSpeicher.sichern(gespeichert)
    }
}

// MARK: Daten

nonisolated enum TaviLage: Sendable {
    case welt, reise, tag

    /// Web aiLage()/stsPick(): eigene laufende Reise → tag, eigene Reise beginnt in ≤ 14 Tagen → reise
    static func aus(_ reisen: [ReiseKopf], uid: String) -> TaviLage {
        let heute = heuteSchluessel()
        let eigene = reisen.filter { !$0.start.isEmpty && !$0.ende.isEmpty && !$0.beobachter.contains(uid) }
        if eigene.contains(where: { $0.start <= heute && heute <= $0.ende }) { return .tag }
        let fmt = DateFormatter()
        fmt.calendar = Calendar(identifier: .gregorian)
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "yyyy-MM-dd"
        guard let h = fmt.date(from: heute) else { return .welt }
        let bald = eigene.compactMap { fmt.date(from: $0.start) }.filter { $0 > h }.min()
        if let bald, (Calendar.current.dateComponents([.day], from: h, to: bald).day ?? 99) <= 14 { return .reise }
        return .welt
    }
}

nonisolated struct TaviNachricht: Identifiable, Codable, Sendable {
    var id = UUID().uuidString
    var vonMir: Bool
    var text: String
}

nonisolated struct TaviChat: Identifiable, Codable, Sendable {
    var id: String
    var zeit: Date
    var nachrichten: [TaviNachricht]

    static func neu() -> TaviChat {
        TaviChat(id: "c" + UUID().uuidString.prefix(10), zeit: Date(), nachrichten: [TaviNachricht(vonMir: false, text: "")])
    }

    var mitFrage: Bool { nachrichten.contains { $0.vonMir } }

    var titel: String {
        let t = nachrichten.first { $0.vonMir }?.text ?? "Neuer Chat"
        return t.count > 46 ? String(t.prefix(45)) + "…" : t
    }
}

/// Chats nur auf diesem Gerät (wie Web localStorage „reiseplan-ki-chats“)
nonisolated enum TaviSpeicher {
    private static let schluessel = "reiseplan-ki-chats"

    static func laden() -> [TaviChat] {
        guard let d = UserDefaults.standard.data(forKey: schluessel) else { return [] }
        return (try? JSONDecoder().decode([TaviChat].self, from: d)) ?? []
    }

    static func sichern(_ c: [TaviChat]) {
        if let d = try? JSONEncoder().encode(c) { UserDefaults.standard.set(d, forKey: schluessel) }
    }
}

/// Texte wie Web AI_WELC_L / AI_SUGG_L (Musterantworten mit erfundenen Musterfreunden, als Beispiel gekennzeichnet)
nonisolated enum TaviText {
    struct Vorschlag: Sendable { let frage: String; let antwort: String }

    static let nichtVerfuegbar = "Das kann ich in dieser Version leider noch nicht beantworten. Der KI-Assistent kommt mit einem der nächsten Updates – dann bekommst du hier direkt deine Antwort."

    static func begruessung(_ l: TaviLage) -> String {
        let w: (String, [String]) = switch l {
        case .welt:
            ("Bald kenne ich die Reisen und Tipps deiner Freunde und der Creators, denen du folgst, und helfe dir, daraus eigene Reisen zu machen:",
             ["**Freunde fragen** – „Was haben meine Freunde in Lissabon gemacht?“", "**Creator-Tipps** – „Zeig mir Creator-Tipps für Rom“",
              "**Reisen anlegen** – „Leg mir eine Reise fürs Wochenende an“", "**Aus Gemerkt planen** – ich schlage eine begründete Auswahl vor",
              "**Erinnern** – Rückblick und Highlights aus Fotos und Orten"])
        case .reise:
            ("Deine nächste Reise steht bald an. Ich helfe dir beim Planen, mit Tipps deiner Freunde:",
             ["**Tagesplan** – „Schlag mir einen Tagesplan vor“", "**Platzhalter füllen** – mit Empfehlungen deiner Freunde",
              "**Gemerkt sortieren** – was passt in diese Reise?", "**Tipps bündeln** – aus deiner Ankündigung"])
        case .tag:
            ("Du bist unterwegs. Ich helfe dir vor Ort:",
             ["**Dein Tag** – „Was steht heute an?“", "**In der Nähe** – was Freunde hier empfehlen",
              "**Wege** – zum nächsten Stopp", "**Reisechat** – Zusammenfassung nur auf Abruf"])
        }
        let einleitung = w.0, punkte = w.1
        return "Hallo, ich bin Tavi! " + einleitung + "\n\n" + (punkte + ["**Sprechen statt tippen** – per Diktat oder Sprachchat"]).map { "• " + $0 }.joined(separator: "\n")
            + "\n\nIch sehe nur, was du selbst sehen darfst. Ich schlage vor, du entscheidest – meine Texte sind Entwürfe, die du vor dem Speichern bearbeitest."
            + "\n\n_In der aktuellen Version bin ich noch nicht verfügbar. Tipp auf einen Vorschlag, um ein Beispiel zu sehen._"
    }

    private static func beispiel(_ einleitung: String, _ punkte: [String], _ schluss: String? = nil) -> String {
        "_Beispiel_\n\n" + einleitung + "\n\n" + punkte.map { "• " + $0 }.joined(separator: "\n")
            + (schluss.map { "\n\n" + $0 } ?? "") + "\n\n_So könnte die Antwort aussehen. Der KI-Assistent kommt bald._"
    }

    static func vorschlaege(_ l: TaviLage) -> [Vorschlag] {
        switch l {
        case .welt: [
            Vorschlag(frage: "Was haben meine Freunde in Lissabon gemacht?", antwort: beispiel("Zwei deiner Freunde waren schon in Lissabon:", ["**Hannah** (Mai 2025): Pastéis de Belém, Sonnenuntergang am Miradouro da Senhora do Monte – „Must Have“", "**Jonas** (Okt. 2024): Tram 28 früh morgens, Time Out Market, Ausflug nach Sintra"], "Soll ich dir ihre Lieblingsorte merken?")),
            Vorschlag(frage: "Zeig mir Creator-Tipps für Rom", antwort: beispiel("Creators, denen du folgst, empfehlen in Rom:", ["**@reiselust.anna**: Trastevere am Abend, Supplì bei einem kleinen Imbiss", "**@citywalks**: Aventin-Schlüsselloch, Gianicolo-Hügel zum Sonnenaufgang"], "Ich kann daraus eine Liste „Rom“ in deinen gemerkten Orten anlegen.")),
            Vorschlag(frage: "Leg mir eine Reise fürs Wochenende an", antwort: beispiel("Ein Entwurf für dein Wochenende:", ["**Ziel**: Kopenhagen, Fr–So", "**Tempo**: entspannt, 3–4 Orte am Tag", "**Start**: Nyhavn, Designmuseum, Streetfood auf Reffen"], "Du kannst alles ändern, bevor ich die Reise anlege.")),
            Vorschlag(frage: "Mach aus meinen gemerkten Orten eine Reise", antwort: beispiel("Ich frage dich zuerst nach Tagen, Tempo und Anzahl der Orte. Dann schlage ich eine Auswahl vor:", ["**12 von 30** gemerkten Orten passen zu 3 Tagen", "Begründung je Ort, z. B. „liegt nah am Hotel“, „von Hannah empfohlen“", "Der Rest bleibt in „Gemerkt“"])),
            Vorschlag(frage: "Erstell mir einen Rückblick meiner letzten Reise", antwort: beispiel("Aus Fotos und Orten deiner letzten Reise:", ["**Highlight**: Sonnenuntergang am Strand (14 Fotos)", "**Lieblingsort**: kleines Café am Markt, 2-mal besucht", "**Text-Entwurf** für deinen Rückblick zum Bearbeiten"])),
        ]
        case .reise: [
            Vorschlag(frage: "Schlag mir einen Tagesplan vor", antwort: beispiel("Ein Vorschlag für Tag 1:", ["**Vormittag**: Altstadt zu Fuß, Kaffee am Markt", "**Mittag**: Platzhalter „Mittagessen“ mit 3 Tipps deiner Freunde", "**Abend**: Aussichtspunkt zum Sonnenuntergang"], "Du entscheidest, was in den Plan übernommen wird.")),
            Vorschlag(frage: "Füll meine Platzhalter mit Tipps von Freunden", antwort: beispiel("Für deine Platzhalter habe ich passende Tipps gefunden:", ["**Mittagessen Tag 2**: 2 Lokale, von Jonas empfohlen", "**Café Tag 3**: 1 Café aus Hannahs Reise"])),
            Vorschlag(frage: "Welche gemerkten Orte passen in meine Reise?", antwort: beispiel("Von deinen gemerkten Orten liegen **8** im Reisegebiet:", ["**5** passen gut zu Tagen, an denen noch Zeit ist", "**3** liegen weiter weg – lieber fürs nächste Mal"])),
            Vorschlag(frage: "Fass die Tipps zu meiner Ankündigung zusammen", antwort: beispiel("Zu deiner Ankündigung kamen 9 Tipps von 5 Freunden:", ["**Essen**: 4 Tipps, zweimal dasselbe Lokal", "**Sehenswertes**: 3 Tipps", "**Allgemein**: „Unbedingt früh los, sonst voll“"])),
            Vorschlag(frage: "Wer von meinen Freunden war schon dort?", antwort: beispiel("Drei Freunde waren schon an deinem Ziel:", ["**Hannah** – 2025, 12 Orte bewertet", "**Jonas** – 2023, 5 Orte", "**Mia** – 2022, nur Fotos"], "Soll ich sie um Tipps fragen?")),
        ]
        case .tag: [
            Vorschlag(frage: "Was steht heute an?", antwort: beispiel("Dein Tag heute:", ["**10:00** Museum (gebucht)", "**13:00** Mittagessen – Platzhalter, 3 Tipps", "**17:30** Aussichtspunkt"], "Zwischen den Stopps sind es zusammen etwa 4 km zu Fuß.")),
            Vorschlag(frage: "Was empfehlen Freunde hier in der Nähe?", antwort: beispiel("In deiner Nähe haben Freunde bewertet:", ["**Kleines Café** – Hannah: „Must Have“, 300 m", "**Buchladen mit Dachterrasse** – Jonas: „Very Good“, 650 m"])),
            Vorschlag(frage: "Wie komme ich zum nächsten Stopp?", antwort: beispiel("Zum nächsten Stopp:", ["**Zu Fuß**: 18 Min.", "**ÖPNV**: 9 Min., Linie 2, 3 Stationen"])),
            Vorschlag(frage: "Fass den Reisechat zusammen", antwort: beispiel("Nur auf deinen Wunsch, aus den letzten 40 Nachrichten:", ["Abendessen: Mehrheit für das Lokal am Hafen", "Treffpunkt morgen 9:30 am Hotel", "Offen: wer bucht die Bootstour?"])),
            Vorschlag(frage: "Cafés in der Nähe, die Freunde mögen", antwort: beispiel("Drei Cafés in der Nähe, die Freunde gut bewertet haben:", ["**Café am Markt** – 2 Freunde, „Must Have“", "**Rösterei** – Hannah, „Very Good“", "**Bäckerei an der Ecke** – Jonas, „Nice“"])),
        ]
        }
    }

    /// Web aiExFor: Vorschlag aus irgendeiner Lage → Musterantwort, sonst „kommt bald“
    static func antwort(auf frage: String) -> String {
        for l in [TaviLage.welt, .reise, .tag] {
            if let v = vorschlaege(l).first(where: { $0.frage == frage }) { return v.antwort }
        }
        return nichtVerfuegbar
    }

    static func formatiert(_ s: String) -> AttributedString {
        (try? AttributedString(markdown: s, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace))) ?? AttributedString(s)
    }

    static func wann(_ d: Date) -> String {
        let kal = Calendar.current
        let uhr = d.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
        if kal.isDateInToday(d) { return "Heute, " + uhr }
        if kal.isDateInYesterday(d) { return "Gestern, " + uhr }
        return d.formatted(.dateTime.day().month(.abbreviated)) + ", " + uhr
    }
}
