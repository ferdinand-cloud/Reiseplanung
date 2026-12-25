import SwiftUI
import YovamoKern

// Zuständig: Thread „Chat in der iPhone-App bauen“. Einstieg aus Hauptseiten (Reiter „Chats“).
/// Chat-Übersicht wie die Web-App (08-chat.js `chListHTML`, 08i-chat-gesten.js): fixierte Chats als Kreise oben,
/// Zeile „Archiviert“, dann alle Chats, neueste zuerst. Suche nach Name, Gruppenname und Mitgliedern.
struct ChatSeite: View {
    let uid: String
    let reisen: ReisenModell
    @State private var modell = ChatModell.shared
    /// NavigationPath statt [ChatZiel]: aus dem Chat heraus werden auch Profile (ProfilZiel) geöffnet
    @State private var pfad = NavigationPath()
    @State private var suche = ""
    /// Auswählen über das ⋯-Menü (Ferdinand 14.12.2026, Vorschlag A)
    @State private var auswahl = false
    @State private var gewaehlt = Set<String>()
    @State private var zuletzt: (ChatZiel, Date)?
    /// „+“: Neuer Chat als Bereich von unten wie WhatsApp (19.12.2026, NeuerChatBlatt.swift)
    @State private var neuerChat = false
    @MainActor private static var wiederhergestellt = false
    /// erneutes Antippen des Reiters „Chats“ (Haupt-Thread): Suche und Auswahl schließen (Stapel nimmt Apple selbst zurück)
    @Environment(\.reiterNochmal) private var reiterNochmal

    var body: some View {
        NavigationStack(path: $pfad) {
            ChatListe(modell: modell, reisen: reisen.reisen, suche: suche, archiv: false, auswahl: auswahl, gewaehlt: $gewaehlt)
                .environment(\.chatOeffnen) { schieben($0) }
                .navigationTitle("Chats")
                // großer Titel links wie die Web-App (mit der Suchleiste oben sonst klein in der Mitte)
                .navigationBarTitleDisplayMode(.large)
                // Suche oben unter dem Titel wie die Web-App (iOS 26 legt sie sonst unten in die Leiste)
                .searchable(text: $suche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Suchen")
                // .automatic statt .visible: ein festes .visible auf der Übersicht holte die Leiste auch in den
                // geöffneten Chat zurück (Oberflächentest testChatOhneLeiste, 16.12.2026)
                .toolbar(auswahl ? .hidden : .automatic, for: .tabBar)
                .safeAreaBar(edge: .bottom) {
                    if auswahl {
                        ChatAuswahlLeiste(modell: modell, gewaehlt: gewaehlt) { auswahlEnde() }
                    }
                }
                .toolbar {
                    // oben links: ⋯-Menü bzw. „Fertig“ beim Auswählen (Vorschlag A, 14.12.2026)
                    ToolbarItem(placement: .topBarLeading) {
                        if auswahl {
                            Button("Fertig") { auswahlEnde() }
                        } else {
                            ChatUebersichtMenue(modell: modell, auswaehlen: {
                                withAnimation(.smooth(duration: 0.3)) { suche = ""; auswahl = true }
                            }, oeffnen: { schieben($0) })
                        }
                    }
                    if auswahl {
                        ToolbarItem(placement: .principal) {
                            Text(gewaehlt.isEmpty ? "Chats auswählen" : "\(gewaehlt.count) ausgewählt").font(.headline)
                        }
                    }
                    // „+“ wie die Web-App: „Neuer Chat“ als Bereich von unten (Ferdinand 19.12.2026, wie WhatsApp)
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { neuerChat = true } label: { Image(systemName: "plus") }
                            .accessibilityLabel("Neuer Chat")
                    }
                }
                // nur, wenn die Übersicht wirklich oben liegt; im offenen Chat meldet ihn der Chat selbst
                .modifier(ChatMeldung(modell: modell, aktiv: pfad.isEmpty))
                .profilZiele(uid: uid)
                .sheet(isPresented: $neuerChat) {
                    NeuerChatBlatt(modell: modell) { cid in pfad = NavigationPath([ChatZiel.chat(cid)]) }
                }
                // Chat-Ziele in ChatZielHuelle (.equatable): sonst baute jede Änderung an ChatModell.lokal (Stern, Für mich löschen)
                // das Ziel ohne Ende neu und die App fror ein (Mac-Prüfer 19.12.2026, FALLEN 9)
                .navigationDestination(for: ChatZiel.self) { ziel in
                    switch ziel {
                    case .chat(let cid):
                        ChatZielHuelle(cid: cid, reisen: reisen.reisen) { GespraechAnsicht(cid: cid, modell: modell, reisen: $0) { pfad = NavigationPath() } }.equatable()
                    case .nachricht(let cid, let mid):
                        ChatZielHuelle(cid: cid, reisen: reisen.reisen) { GespraechAnsicht(cid: cid, modell: modell, reisen: $0, zurListe: { pfad = NavigationPath() }, springeZu: mid) }.equatable()
                    case .info(let cid):
                        ChatZielHuelle(cid: cid, reisen: reisen.reisen) { GespraechAnsicht(cid: cid, modell: modell, reisen: $0, zurListe: { pfad = NavigationPath() }, infoBeimStart: true) }.equatable()
                    case .neu:
                        NeuerChatSeite(modell: modell) { cid in pfad = NavigationPath([ChatZiel.chat(cid)]) }
                    case .archiv:
                        ChatListe(modell: modell, reisen: reisen.reisen, suche: "", archiv: true)
                            .environment(\.chatOeffnen) { schieben($0) }
                            .navigationTitle("Archiviert")
                            .navigationBarTitleDisplayMode(.inline)
                            .modifier(ChatMeldung(modell: modell, aktiv: pfad.count == 1))
                    case .anfragen:
                        ChatListe(modell: modell, reisen: reisen.reisen, suche: "", archiv: false, anfragen: true)
                            .environment(\.chatOeffnen) { schieben($0) }
                            .navigationTitle("Anfragen")
                            .navigationBarTitleDisplayMode(.inline)
                            .modifier(ChatMeldung(modell: modell, aktiv: pfad.count == 1))
                    case .einstellungen:
                        ChatEinstellungenSeite(modell: modell) { pfad.append($0) }
                    case .freundesgruppen:
                        FreundeSeite(uid: modell.ich, start: .gruppen)
                    }
                }
        }
        // Haken vor der letzten eigenen Nachricht in Zweier-Chats: Lesestelle des Partners beobachten
        .onChange(of: modell.chats.filter { !$0.gruppe && $0.letzte?.von == uid }.map { "\($0.id)|\($0.partner(ich: uid))" }, initial: true) { _, neu in
            UebersichtLesen.shared.beobachten(neu.compactMap { k in
                let t = k.split(separator: "|").map(String.init)
                return t.count == 2 ? (cid: t[0], partner: t[1]) : nil
            })
        }
        .task(id: uid) {
            modell.starten(uid: uid)
            Sicherheit.shared.starten(uid: uid)
        }
        // Nach kurzer Pause (unter 5 Std., Web rp-last „Chats samt offenem Gespräch“): das zuletzt offene Gespräch
        // EINMAL als Startzustand des Stapels setzen (ohne Bewegung) – nie nach einem Zurück erneut öffnen
        .onChange(of: modell.chats.isEmpty, initial: true) { _, leer in
            guard !leer, !Self.wiederhergestellt, !Beispielschutz.an else { return }
            Self.wiederhergestellt = true
            guard let l = LetzteLage.beimStart, l.reiter == "chats", let cid = l.chat, modell.chat(cid) != nil, pfad.isEmpty else { return }
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) { pfad.append(ChatZiel.chat(cid)) }
        }
        .onChange(of: reiterNochmal) {
            withAnimation(.smooth(duration: 0.3)) { suche = ""; auswahl = false; gewaehlt = [] }
        }
        .onlineHerzschlag(uid: uid)
        // Online-Punkt: Partner der sichtbaren Zweier-Chats beobachten
        // nur fixierte und die 30 neuesten (Ferdinand 25.12.2026, wie Web PRLMAX): jeder Horcher kostet Lesezugriffe
        .onChange(of: Set(ChatLogik.onlinePartner(modell.chats, ich: uid) { modell.einstellung($0) }), initial: true) { _, neu in
            Online.shared.beobachten(neu.filter { !Sicherheit.shared.istBlockiert($0) })
        }
        // Reisechats folgen der Reise: Mitreisende rein, Ausgetretene/Beobachter raus (rcSync)
        .onChange(of: "\(modell.chats.map { $0.id + $0.mitglieder.joined() }.joined())|\(reisen.reisen.map { $0.id + $0.mitglieder.joined() + $0.beobachter.joined() }.joined())") {
            modell.reisechatsAbgleichen(reisen.reisen)
        }
    }

    /// Ziel auf den Pfad – dasselbe Ziel kurz hintereinander nur einmal (doppelter Tipp, Tipp + Auswahl, Erkenner
    /// aus SwiftUI und UIKit gleichzeitig): sonst liegt der Chat zweimal im Stapel und Zurück führt erst wieder hinein
    /// (Ferdinand 16.12.: „aus dem Chat rauswischen führt nochmal in den Chat“)
    private func schieben(_ z: ChatZiel) {
        let jetzt = Date()
        if let v = zuletzt, v.0 == z, jetzt.timeIntervalSince(v.1) < 0.8 { return }
        zuletzt = (z, jetzt)
        pfad.append(z)
    }

    private func auswahlEnde() {
        withAnimation(.smooth(duration: 0.3)) { auswahl = false; gewaehlt = [] }
    }
}

nonisolated enum ChatZiel: Hashable {
    case chat(String)
    case archiv
    /// Chat-Anfragen zu Reiseankündigungen (Web 09e `CHARC = "rq"`)
    case anfragen
    case neu
    /// Chat mit offener Chat-Info („Mehr“ › Kontakt-/Gruppeninfo)
    case info(String)
    /// Treffer der Nachrichtensuche: Chat öffnen und zur Nachricht springen (chopenm)
    case nachricht(String, String)
    /// ⋯-Menü › Chat-Einstellungen
    case einstellungen
    /// Filterknopf › Gruppen bearbeiten: Freunde-Seite auf „Gruppen“ (19.12.2026)
    case freundesgruppen
}

struct ChatListe: View {
    let modell: ChatModell
    let reisen: [ReiseKopf]
    let suche: String
    let archiv: Bool
    /// Seite „Anfragen“ (Web chArcBody bei CHARC "rq")
    var anfragen = false
    /// Auswahlmodus (⋯ › Auswählen): Kreise oben weg, alle Chats als wählbare Zeilen
    var auswahl = false
    var gewaehlt: Binding<Set<String>> = .constant([])
    @State private var loeschenFrage: Chat?
    @State private var leerenFrage: Chat?
    @State private var mehr: Chat?
    @Environment(\.chatOeffnen) private var oeffnen
    /// Filter-Kapseln unter der Suche (Vorschlag 3, Ferdinand 14.12.2026)
    @State private var filter: ChatLogik.Filter = .alle
    /// Filterknopf rechts neben den Kapseln: Favoriten / Freundesgruppen (Ferdinand 19.12.2026, ChatFilter.swift)
    @State private var liste: ChatFilterListe = .keine
    @Environment(\.reiterNochmal) private var reiterNochmal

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
                                       description: Text("Tippe auf Plus, um mit einem Freund zu schreiben."))   // Wortlaut wie Web (08-chat ch-none)
            } else {
                // Auswahl-Bindung nur im Auswahlmodus: List(selection:) mit Wert-Links schob die Zeile „Archiviert“
                // doppelt auf den Pfad (Oberflächentest 16.12.2026: Zurück aus dem Archiv zeigte wieder das Archiv)
                Group {
                    if auswahl { List(selection: gewaehlt) { listenInhalt(l, q) } } else { List { listenInhalt(l, q) } }
                }
                .listStyle(.plain)
                .environment(\.editMode, .constant(auswahl ? .active : .inactive))
                // keine Pfeile rechts in den Zeilen (Web-App zeigt keine)
                .navigationLinkIndicatorVisibility(.hidden)
                .refreshable { await modell.neuLaden() }
                .leisteScrollen()
            }
        }
        // Suche geöffnet: alle Nachrichten vom Gerät bereitlegen, danach fehlende vom Server (Ferdinand 25.12.2026: „immer alles“)
        .task(id: q.isEmpty) { if !q.isEmpty { await ChatSuchBestand.shared.laden(modell: modell) } }
        // Reiter „Chats“ erneut antippen: Filter zurück auf „Alle“
        .onChange(of: reiterNochmal) { withAnimation(.smooth(duration: 0.3)) { filter = .alle; liste = .keine } }
        .sheet(item: $mehr) { c in
            ChatMehrBlatt(chat: c, modell: modell, titel: modell.titel(c, reisen: reisen)) { wahl in
                mehr = nil
                switch wahl {
                // als Wert auf den Pfad (vorher navigationDestination(item:): Ansichts-Ziele neben dem Pfad lassen SwiftUI
                // beim nächsten Wert-Push alles neu schieben, 16.12.2026)
                case .info: oeffnen?(.info(c.id))
                case .leeren: leerenFrage = c
                case .loeschen: loeschenFrage = c
                }
            }
        }
        .confirmationDialog("Chat leeren?", isPresented: Binding(get: { leerenFrage != nil }, set: { if !$0 { leerenFrage = nil } }),
                            titleVisibility: .visible, presenting: leerenFrage) { c in
            Button("Leeren", role: .destructive) { modell.leeren(c, loeschen: false) }
            Button("Abbrechen", role: .cancel) {}
        } message: { _ in
            Text("Alle bisherigen Nachrichten verschwinden nur für dich. Neue Nachrichten siehst du wie gewohnt.")
        }
        .confirmationDialog("Chat löschen?", isPresented: Binding(get: { loeschenFrage != nil }, set: { if !$0 { loeschenFrage = nil } }),
                            titleVisibility: .visible, presenting: loeschenFrage) { c in
            Button("Löschen", role: .destructive) { modell.leeren(c, loeschen: true) }
            Button("Abbrechen", role: .cancel) {}
        } message: { _ in
            Text("Der Chat verschwindet aus deiner Liste, alle Nachrichten nur für dich. Schreibt jemand neu, taucht er wieder auf.")
        }
    }

    /// Inhalt der Liste (eigene Funktion, damit die Liste nur beim Auswählen eine Auswahl-Bindung hat)
    @ViewBuilder private func listenInhalt(_ l: ChatLogik.Liste, _ q: String) -> some View {
                    if auswahl {
                        ForEach(l.fixiert + l.haupt) { zeile($0) }
                    } else if anfragen {
                        Text("Nachrichten von Leuten, die deine Reise über Freunde gesehen haben. Sie sehen nicht, ob du sie gelesen hast.")
                            .font(.footnote)
                            .foregroundStyle(Farbe.leise)
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                            .listRowSeparator(.hidden)
                        if l.anfragen.isEmpty {
                            ContentUnavailableView("Keine Anfragen", systemImage: "envelope")
                                .listRowSeparator(.hidden)
                        }
                        ForEach(l.anfragen) { zeile($0) }
                    } else if archiv {
                        // wie Web chArcBody: Hinweis oben, leer „Keine archivierten Chats“ (vorher weiße Seite, Mac-Prüfer 16.12.)
                        Text("Archivierte Chats bleiben hier, auch wenn neue Nachrichten kommen.")
                            .font(.footnote)
                            .foregroundStyle(Farbe.leise)
                            .frame(maxWidth: .infinity)
                            .multilineTextAlignment(.center)
                            .listRowSeparator(.hidden)
                        if l.archiviert.isEmpty {
                            ContentUnavailableView("Keine archivierten Chats", systemImage: "archivebox")
                                .listRowSeparator(.hidden)
                        }
                        ForEach(l.archiviert) { zeile($0) }
                    } else if !q.isEmpty {
                        let treffer = (l.fixiert + l.haupt + l.archiviert).filter { passt($0, q) }
                        let msgs = nachrichtTreffer(q, in: l.fixiert + l.haupt + l.archiviert)
                        if treffer.isEmpty && msgs.isEmpty {
                            // Wortlaut wie Web (chSearchHTML ch-snone)
                            ContentUnavailableView("Keine Treffer", systemImage: "magnifyingglass",
                                                   description: Text("Kein Chat und keine Nachricht mit „\(q)“."))
                                .listRowSeparator(.hidden)
                        }
                        if !treffer.isEmpty {
                            Section("Chats") { ForEach(treffer) { zeile($0, suche: q) } }
                        }
                        // wie chSearchHTML: Nachrichten mit dem Suchwort aus dem ganzen Verlauf jedes Chats, neueste zuerst
                        if !msgs.isEmpty {
                            Section("Nachrichten") {
                                ForEach(msgs) { x in
                                    NavigationLink(value: ChatZiel.nachricht(x.eintrag.cid, x.eintrag.id)) {
                                        NachrichtTreffer(chat: x.chat, eintrag: x.eintrag, modell: modell,
                                                         titel: modell.titel(x.chat, reisen: reisen), suche: q)
                                    }
                                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                                }
                            }
                        }
                    } else {
                        FilterKapseln(wahl: $filter, liste: $liste, modell: modell)
                            .listRowInsets(EdgeInsets(top: 2, leading: 0, bottom: 6, trailing: 0))
                            .listRowSeparator(.hidden)
                        if filter != .alle || liste != .keine {
                            // gefiltert: fixierte und archivierte mit in der Liste, ohne Kreise und Archiv-Zeile
                            let f = (l.fixiert + l.haupt + l.archiviert).filter {
                                filter.passt($0, ungelesen: modell.ungelesen($0)) && modell.passt($0, liste: liste)
                            }
                            if f.isEmpty {
                                if liste != .keine {
                                    ChatFilterLeer(liste: liste)
                                        .listRowSeparator(.hidden)
                                } else {
                                    ContentUnavailableView(filter == .ungelesen ? "Alles gelesen" : filter == .gruppen ? "Keine Gruppen" : "Keine Reisechats",
                                                           systemImage: filter == .reisen ? "suitcase" : filter == .gruppen ? "person.3" : "checkmark.bubble")
                                        .listRowSeparator(.hidden)
                                }
                            }
                            ForEach(f) { zeile($0) }
                        } else {
                        if !l.fixiert.isEmpty {
                            FixierteReihe(chats: l.fixiert, modell: modell, reisen: reisen, oeffnen: { oeffnen?(.chat($0)) }, loeschen: { loeschenFrage = $0 })
                                .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 10, trailing: 0))
                                .listRowSeparator(.hidden)
                        }
                        if !l.anfragen.isEmpty {
                            // wie Web ch-rqrow: über „Archiviert“, Anzahl ungelesen in Akzent, sonst alle
                            NavigationLink(value: ChatZiel.anfragen) {
                                HStack(spacing: 14) {
                                    Image(systemName: "envelope")
                                        .font(.system(size: 19, weight: .light))
                                        .foregroundStyle(Farbe.leise)
                                        .frame(width: 52)
                                    Text("Anfragen").font(.body.weight(.medium))
                                    Spacer()
                                    let n = l.anfragen.filter { modell.ungelesen($0) }.count
                                    Text("\(n > 0 ? n : l.anfragen.count)")
                                        .font(.subheadline)
                                        .foregroundStyle(n > 0 ? Farbe.akzent : Farbe.leise)
                                }
                            }
                            .alignmentGuide(.listRowSeparatorLeading) { _ in 66 }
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
                                    // Anzahl rechts wie WhatsApp: ungelesene in Akzent, sonst alle archivierten grau
                                    let n = l.archiviert.filter { modell.ungelesen($0) }.count
                                    Text("\(n > 0 ? n : l.archiviert.count)")
                                        .font(.subheadline)
                                        .foregroundStyle(n > 0 ? Farbe.akzent : Farbe.leise)
                                }
                            }
                        }
                        ForEach(l.haupt) { zeile($0) }
                        }
                    }
    }
    private struct Treffer: Identifiable { let chat: Chat; let eintrag: ChatSuchText.Eintrag; var id: String { eintrag.id } }

    private func nachrichtTreffer(_ q: String, in chats: [Chat]) -> [Treffer] {
        let je = Dictionary(chats.map { ($0.id, ($0, modell.einstellung($0))) }, uniquingKeysWith: { a, _ in a })
        return ChatSuchText.treffer(q, in: ChatSuchBestand.shared.eintraege) { x in
            guard let (c, e) = je[x.cid], !(c.gruppe && Sicherheit.shared.istBlockiert(x.von)) else { return false }
            return !e.verborgen.contains(x.id) && c.geloeschte[x.id] == nil && !(e.geleert > 0 && x.at <= e.geleert)
        }.compactMap { x in je[x.cid].map { Treffer(chat: $0.0, eintrag: x) } }
    }

    private func passt(_ c: Chat, _ q: String) -> Bool {
        if ChatLogik.passt(modell.titel(c, reisen: reisen), suche: q) { return true }
        return c.mitglieder.contains { $0 != modell.ich && ChatLogik.passt(modell.name($0), suche: q) }
    }

    private func zeile(_ c: Chat, suche q: String = "") -> some View {
        let e = modell.einstellung(c)
        let un = modell.ungelesen(c)
        // Suche wie chSearchHTML: passt nur ein Mitglied (nicht der Name des Chats), stehen die passenden Mitglieder darunter
        var mitglieder: String?
        if !q.isEmpty && !ChatLogik.passt(modell.titel(c, reisen: reisen), suche: q) {
            let mm = c.mitglieder.filter { $0 != modell.ich }.map { modell.name($0) }.filter { ChatLogik.passt($0, suche: q) }
            if !mm.isEmpty { mitglieder = mm.joined(separator: ", ") }
        }
        return NavigationLink(value: ChatZiel.chat(c.id)) {
            ChatZeile(chat: c, modell: modell, titel: modell.titel(c, reisen: reisen), mitglieder: mitglieder, suche: q)
        }
        .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
        // Wischen wie die Web-App (08i): rechts Gelesen/Ungelesen, links Archivieren und Mehr
        .swipeActions(edge: .leading) {
            Button { modell.ungelesenMarkieren(c, !un) } label: {
                Label(un ? "Gelesen" : "Ungelesen", systemImage: un ? "envelope.open" : "envelope.badge")
            }
            .tint(Farbe.akzent)
        }
        .swipeActions(edge: .trailing) {
            Button { modell.archivieren(c, !e.archiviert) } label: {
                Label(e.archiviert ? "Zurückholen" : "Archivieren", systemImage: "archivebox")
            }
            .tint(Farbe.akzent.opacity(0.75))
            // „Mehr“ wie die Web-App (chMoreOpen): Bereich von unten mit Stumm, Info, Fixieren, Leeren, Löschen
            // erst nach dem Zuklappen der Zeile zeigen: während die Wisch-Knöpfe noch zufahren, verwirft iOS das Blatt
            // (Oberflächentest 16.12.2026: Tipp auf „Mehr“ ohne Bereich)
            Button {
                Task { try? await Task.sleep(for: .milliseconds(350)); mehr = c }
            } label: { Label("Mehr", systemImage: "ellipsis") }
                .tint(Farbe.leise)
        }
        .contextMenu {
            ChatMenue(chat: c, modell: modell, loeschen: { loeschenFrage = c })
        } preview: {
            ChatHaltenVorschau(chat: c, modell: modell, titel: modell.titel(c, reisen: reisen))
        }
    }
}

/// Eine Zeile: Bild, Name, Zeit, letzte Nachricht, stumm und Ungelesen-Punkt
/// Suchwort im Treffer hinterlegen wie `mark` in chSearchHTML (Groß/klein und Akzente egal)
enum Suchmarke {
    static func text(_ t: String, _ q: String) -> AttributedString {
        var a = AttributedString(t)
        let q = q.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return a }
        var von = t.startIndex
        while let r = t.range(of: q, options: [.caseInsensitive, .diacriticInsensitive], range: von..<t.endIndex) {
            if let ar = Range(r, in: a) {
                a[ar].backgroundColor = Farbe.akzent.opacity(0.14)
                a[ar].foregroundColor = Farbe.text
            }
            von = r.upperBound
        }
        return a
    }
}

/// Treffer der Nachrichtensuche: Bild des Chats, Absender bzw. Chat, Zeit, Text (chSearchHTML › ch-mlist)
struct NachrichtTreffer: View {
    let chat: Chat
    let eintrag: ChatSuchText.Eintrag
    let modell: ChatModell
    let titel: String
    var suche = ""

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ChatBild(chat: chat, ich: modell.ich, personen: modell.personen, groesse: 52)
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(chat.gruppe ? titel : modell.name(eintrag.von)).font(.body.weight(.semibold)).lineLimit(1)
                    Spacer()
                    Text(ChatLogik.zeit(eintrag.at)).font(.footnote).foregroundStyle(Farbe.leise)
                }
                Text(Suchmarke.text((chat.gruppe ? modell.name(eintrag.von) + ": " : "") + eintrag.text, suche))
                    .font(.subheadline).foregroundStyle(Farbe.leise).lineLimit(2)
            }
        }
        .alignmentGuide(.listRowSeparatorLeading) { _ in 52 + 14 }
    }
}

struct ChatZeile: View {
    let chat: Chat
    let modell: ChatModell
    let titel: String
    /// Suche: passende Mitglieder statt der letzten Nachricht
    var mitglieder: String?
    var suche = ""

    var body: some View {
        let un = modell.ungelesen(chat)
        let e = modell.einstellung(chat)
        let sicht = modell.sicht(chat)
        let v = ChatLogik.vorschau(sicht, ich: modell.ich, geleert: e.geleert, name: modell.name)
        HStack(spacing: 12) {
            ChatBild(chat: chat, ich: modell.ich, personen: modell.personen, groesse: 54)
                .overlay(alignment: .bottomTrailing) {
                    if !chat.gruppe, modell.personen.personen[chat.partner(ich: modell.ich)]?.geloescht != true,
                       Online.shared.istOnline(chat.partner(ich: modell.ich)) {
                        Circle().fill(Color.green.opacity(0.85)).frame(width: 13, height: 13)
                            .overlay(Circle().stroke(Color(uiColor: .systemBackground), lineWidth: 2))
                            .accessibilityLabel("online")
                    }
                }
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .firstTextBaseline) {
                    Text(titel)
                        .font(.body.weight(un ? .semibold : .medium))
                        .foregroundStyle(Farbe.text)
                        .lineLimit(1)
                    if e.favorit {
                        // Favorit (Chat-Filter, 19.12.2026): kleiner grauer Stern wie Web chf-star
                        Image(systemName: "star.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(Farbe.leise)
                            .accessibilityLabel("Favorit")
                    }
                    Spacer(minLength: 6)
                    Text(ChatLogik.zeit(sicht.letzte?.at ?? chat.at))
                        .font(.footnote)
                        .foregroundStyle(un ? Farbe.akzent : Farbe.leise)
                }
                HStack(alignment: .top, spacing: 6) {
                    if let mitglieder {
                        Text("\(Image(systemName: "person.2")) \(Suchmarke.text(mitglieder, suche))")
                            .font(.subheadline)
                            .foregroundStyle(Farbe.leise)
                            .lineLimit(1)
                    } else if let d = modell.entwurfText(chat.id) {
                        // Entwurf wie WhatsApp (Web ch-drl): statt der letzten Nachricht
                        Text("\(Text("Entwurf:").foregroundStyle(Farbe.akzent).fontWeight(.semibold)) \(Text(verbatim: d))")
                            .font(.subheadline)
                            .foregroundStyle(Farbe.leise)
                            .lineLimit(2)
                    } else {
                        let sym = v.symbol.map { Text("\(Image(systemName: $0)) ") } ?? Text(verbatim: "")
                        // Zweier-Chat, letzte von mir: Haken statt „Du:“ (wie WhatsApp, Ferdinand 14.12.2026)
                        let h = UebersichtLesen.shared.haken(sicht, modell: modell)
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            if h != .keiner { HakenZeichen(haken: h).alignmentGuide(.firstTextBaseline) { d in d[.bottom] - 1 } }
                            Text("\(Text(verbatim: h != .keiner ? "" : v.wer).foregroundStyle(Farbe.leise))\(sym)\(Text(verbatim: v.text))")
                                .font(.subheadline)
                                .foregroundStyle(un ? Farbe.text : Farbe.leise)
                                .lineLimit(2)
                        }
                    }
                    Spacer(minLength: 4)
                    if e.stumm == true {
                        Image(systemName: "bell.slash")
                            .font(.caption)
                            .foregroundStyle(Farbe.leise)
                            .accessibilityLabel("Stumm")
                    }
                    if un, ChatErwaehnung.ungelesen(chat, ich: modell.ich, gelesenBis: modell.gelesenBis(chat)) {
                        // mit @ erwähnt (25.12.2026, Web ch-erwm)
                        Image(systemName: "at")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Farbe.akzent)
                            .padding(.top, 3)
                            .accessibilityLabel("Du wurdest erwähnt")
                    }
                    if un {
                        // Kreis mit Anzahl wie WhatsApp (Web 08n, Ferdinand 19.12.2026)
                        UngelesenKreis(n: UngelesenZahl.shared.zahl(chat, modell: modell))
                            .padding(.top, 2)
                    }
                }
            }
        }
        // Trennstrich immer ab dem Namen: sonst richtet iOS ihn am ersten Text der Zeile aus – bei Bildern ohne Foto
        // sind das die Initialen im Kreis (Strich lang), bei Fotos der Name (kurz) (Ferdinand 16.12.2026, FALLEN 11)
        .alignmentGuide(.listRowSeparatorLeading) { _ in 54 + 12 }
        .contentShape(Rectangle())
    }
}

// Fixierte Chats: FixierteReihe.swift (UIKit, Halten = Vorschau, Halten + Ziehen = Umsortieren)

/// Eigener Knopfstil für Kreise und Kapseln: leicht dunkler beim Drücken. Mit .borderless/.plain unterstreicht iOS
/// bei eingeschalteten „Tastenformen“ (Bedienungshilfen) Text und Buchstaben im Knopf (Ferdinand 14.12.2026)
struct KreisStil: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.rect)
            .opacity(configuration.isPressed ? 0.6 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Wie `.plain`, aber die ganze Fläche ist antippbar. Bei `.plain` zählt nur das Gezeichnete: ein Tipp genau in die Mitte von ‹ oder ⌄
/// (dort ist der Pfeil leer) tat nichts, obwohl der Knopf 44 pt groß ist (docs/FALLEN.md 4; Nachtprüfung 25.12.2026)
struct FlaechenStil: ButtonStyle {
    @Environment(\.isEnabled) private var aktiv
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.rect)
            .opacity(!aktiv ? 0.4 : (configuration.isPressed ? 0.6 : 1))
    }
}

/// Menü beim Gedrückthalten einer Chat-Zeile (chMoreOpen)
/// Ein Punkt im Halten-Menü eines Chats – EINE Liste für Chat-Zeilen (SwiftUI) und fixierte Kreise (UIKit, FixierteReihe),
/// damit beide Menüs immer gleich sind (Ferdinand 20.12.2026: „die Menüs sollen gleich sein“)
struct ChatMenuePunkt {
    let titel: String
    let symbol: String
    var loeschen = false
    let tun: () -> Void
}

extension ChatModell {
    /// Reihenfolge und Wörter wie die Web-App (chPvHTML): Favorit (19.12.2026), Gelesen, Fixieren/Lösen, Stumm/Stumm aus, Archiv, Löschen.
    /// Nur der Chat wird Favorit – „Enger Freund“ setzt man im Profil (Ferdinand 19.12.2026)
    func haltenPunkte(_ c: Chat, loeschen: @escaping () -> Void) -> [ChatMenuePunkt] {
        let e = einstellung(c)
        let un = ungelesen(c)
        let stumm = e.stumm == true
        return [
            ChatMenuePunkt(titel: e.favorit ? "Aus Favoriten entfernen" : "Zu Favoriten", symbol: e.favorit ? "star.slash" : "star") { self.favorisieren(c, !e.favorit) },
            ChatMenuePunkt(titel: un ? "Als gelesen markieren" : "Als ungelesen markieren", symbol: un ? "envelope.open" : "envelope.badge") { self.ungelesenMarkieren(c, !un) },
            ChatMenuePunkt(titel: e.fixiertAt > 0 ? "Lösen" : "Fixieren", symbol: e.fixiertAt > 0 ? "pin.slash" : "pin") { self.fixieren(c, e.fixiertAt == 0) },
            ChatMenuePunkt(titel: stumm ? "Stumm aus" : "Stumm", symbol: stumm ? "bell" : "bell.slash") { self.stummSchalten(c) },
            ChatMenuePunkt(titel: e.archiviert ? "Aus dem Archiv holen" : "Archivieren", symbol: "archivebox") { self.archivieren(c, !e.archiviert) },
            ChatMenuePunkt(titel: "Chat löschen", symbol: "trash", loeschen: true, tun: loeschen),
        ]
    }
}

struct ChatMenue: View {
    let chat: Chat
    let modell: ChatModell
    let loeschen: () -> Void

    var body: some View {
        ForEach(Array(modell.haltenPunkte(chat, loeschen: loeschen).enumerated()), id: \.offset) { _, p in
            Button(p.titel, systemImage: p.symbol, role: p.loeschen ? .destructive : nil, action: p.tun)
        }
    }
}

// Xcode-Vorschau mit Beispieldaten ohne Firebase (ChatVorschau.swift)
#Preview("Chats") { ChatBeispiel.ansicht("chat-liste") }


/// Kapselreihe „Alle · Ungelesen · Gruppen · Reisen“ wie Nachrichten/WhatsApp. Eigene Knöpfe mit .borderless,
/// sonst löst ein Tipp in der Listenzeile alle Knöpfe aus (Fehlerprotokoll 14.12.2026, Fixiert-Fehler)
struct FilterKapseln: View {
    @Binding var wahl: ChatLogik.Filter
    /// Liste aus dem Filterknopf (Favoriten / Freundesgruppe): ersetzt die Kapsel „Alle“ durch „Name ×“ (wie Web 08p)
    @Binding var liste: ChatFilterListe
    let modell: ChatModell

    var body: some View {
        HStack(spacing: 8) {
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    if liste != .keine {
                        ListenKapsel(liste: $liste)
                    }
                    kapseln
                }
                .padding(.leading, 16)
                .padding(.trailing, 18)
            }
            .scrollGrundAus()
            .scrollIndicators(.hidden)
            // Kapseln laufen vor dem festen Knopf weich aus (wischbar)
            .mask(LinearGradient(stops: [.init(color: .black, location: 0.9), .init(color: .clear, location: 1)], startPoint: .leading, endPoint: .trailing))
            ChatFilterKnopf(liste: $liste, modell: modell)
                .padding(.trailing, 16)
        }
        .sensoryFeedback(.selection, trigger: wahl)
        .sensoryFeedback(.selection, trigger: liste)
    }

    @ViewBuilder private var kapseln: some View {
                ForEach(ChatLogik.Filter.allCases.filter { liste == .keine || $0 != .alle }) { f in
                    let an = f == wahl && !(f == .alle && liste != .keine)
                    Text(f.rawValue)
                            .font(.subheadline.weight(an ? .semibold : .regular))
                            .foregroundStyle(an ? Farbe.aufAkzent : Farbe.text)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .akzentWahl(an, sonst: Farbe.feld, in: .capsule)
                            .contentShape(.capsule)
                            // Tippen statt Button: in Listenzeilen löst sonst die Zeile alle Knöpfe aus bzw. iOS
                            // unterstreicht bei „Tastenformen“ (Fehlerprotokoll 14.12.2026)
                            .onTapGesture { withAnimation(.snappy(duration: 0.25)) { wahl = f } }
                            .accessibilityAddTraits(an ? [.isButton, .isSelected] : .isButton)
                }
    }
}

/// Hülle für ein Chat-Ziel im Navigationsstapel: gilt nur als geändert, wenn Chat oder Reisen wechseln.
/// Ohne sie wurde GespraechAnsicht nach jeder Änderung an ChatModell.lokal (Stern, „Für mich löschen“) ohne Ende neu gebaut
/// (sample: Hauptthread dauerhaft in GraphHost.flushTransactions → GespraechAnsicht.body, ~6600 Mal in 10 s; 19.12.2026).
/// Eine feste Schließung für zurListe allein half nicht.
struct ChatZielHuelle<Inhalt: View>: View, Equatable {
    let cid: String
    let reisen: [ReiseKopf]
    @ViewBuilder let inhalt: ([ReiseKopf]) -> Inhalt
    var body: some View { inhalt(reisen) }
    nonisolated static func == (a: Self, b: Self) -> Bool { a.cid == b.cid && a.reisen == b.reisen }
}

/// Kurze Meldung (`ChatModell.hinweis`) dort zeigen, wo die Person gerade ist: Übersicht, offener Chat oder Foto-Vollbild.
/// Vorher hing sie nur an der Übersicht und erschien nach Aktionen im Chat erst beim Zurückgehen (Nachtprüfung 25.12.2026).
/// Eigener Modifier, damit eine Meldung nicht den ganzen Verlauf neu baut.
struct ChatMeldung: ViewModifier {
    let modell: ChatModell
    var aktiv = true

    func body(content: Content) -> some View {
        content.alert(modell.hinweis ?? "", isPresented: Binding(get: { aktiv && modell.hinweis != nil },
                                                                 set: { if !$0 && aktiv { modell.hinweis = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }
}
