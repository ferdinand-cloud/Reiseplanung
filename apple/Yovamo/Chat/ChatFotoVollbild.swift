import SwiftUI
import YovamoKern

// Fotoansicht im Chat wie WhatsApp (Ferdinand 18.12.2026, Sprachanruf mit Screenshots IMG_3498–3500).
// Aufbau wie besprochen, Optik/Gesten nach Apple:
// - Tipp aufs Foto blendet alle Leisten ein/aus; ohne Leisten steht das Foto im Vollbild auf Schwarz.
// - Oben: Zurück links, Mitte Absender + „TT.MM.JJ, HH:MM“, rechts ⋯ (Alle Medien · Zur Nachricht · Auf Karte zeigen). Kein Stift.
// - Unten: „Antworten …“ mit Schnell-Reaktionen ❤️ 🙏 + Emoji, darunter Vorschaubilder aller Fotos des Chats zum Wischen,
//   ganz unten Teilen (Teilen-Bereich) · Weiterleiten · Karte (zum Ort, statt Status bei WhatsApp) · Stern · Löschen.
// - Wischen links/rechts blättert durch alle Fotos des Chats, nach unten schließt (BEWEGUNG.md Block 7 Nr. 2–4).

/// Was die Fotoansicht dem Chat überlässt (danach schließt sie sich)
enum ChatFotoAktion {
    case antworten(ChatNachricht)
    case zurNachricht(String)
    case alleMedien
    case karte(OrtTreffer)
    /// Ansicht zu (‹ oder nach unten gezogen): Nachricht des zuletzt gezeigten Fotos, der Chat springt dorthin wie bei WhatsApp (Ferdinand 19.12.2026)
    case geschlossen(String)
}

struct ChatFotoVollbild: View {
    let cid: String
    let eintraege: [ChatFotoEintrag]
    let modell: ChatModell
    let g: GespraechModell
    let reisen: [ReiseKopf]
    /// Karte erreichbar (Hauptseiten setzen `ortAufKarte`); sonst sind Kartenknopf und „Auf Karte zeigen“ aus
    let karteMoeglich: Bool
    let aktion: (ChatFotoAktion) -> Void
    @State var aktuell: String

    @Environment(\.dismiss) private var schliessen
    @State private var leisten = true
    @State private var zug: CGFloat = 0
    @State private var gezoomt = false
    @State private var teilenOffen = false
    @State private var weiterleitenOffen = false
    @State private var loeschFrage = false
    @State private var emojiOffen = false

    private static let schnell = ["❤️", "🙏"]

    /// aktueller Eintrag mit dem neuesten Stand der Nachricht (Reaktionen kommen live)
    private var eintrag: ChatFotoEintrag? {
        guard let e = eintraege.first(where: { $0.id == aktuell }) else { return eintraege.first }
        if let neu = g.nachrichten.first(where: { $0.id == e.nachricht.id }), e.index < neu.album.count {
            return ChatFotoEintrag(nachricht: neu, index: e.index)
        }
        return e
    }

    private var einstellung: ChatEinstellung { modell.chat(cid).map { modell.einstellung($0) } ?? ChatEinstellung() }

    private func wer(_ m: ChatNachricht) -> String { m.von == modell.ich ? "Du" : modell.name(m.von) }

    var body: some View {
        let e = eintrag
        ZStack {
            (leisten ? Color(uiColor: .systemBackground) : Color.black)
                .opacity(1 - min(0.6, Double(zug) / 600))
                .ignoresSafeArea()
            TabView(selection: $aktuell) {
                ForEach(eintraege) { x in
                    ChatVollBild(cid: cid, bild: x.bild, gezoomt: $gezoomt) {
                        withAnimation(Bewegung.ruhig) { leisten.toggle() }
                    }
                    .tag(x.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .scrollDisabled(gezoomt)
            .offset(y: max(0, zug))
            .scaleEffect(1 - min(0.25, max(0, zug) / 1600))
            .ignoresSafeArea()
            .accessibilityIdentifier("chat-foto-vollbild")
        }
        .overlay(alignment: .top) {
            if leisten, let e, zug == 0 { kopf(e).transition(.opacity) }
        }
        .overlay(alignment: .bottom) {
            if leisten, let e, zug == 0 { fuss(e).transition(.opacity) }
        }
        .statusBarHidden(!leisten)
        .sensoryFeedback(.selection, trigger: aktuell)
        .gesture(DragGesture(minimumDistance: 20)
            .onChanged { v in if v.translation.height > 0 && abs(v.translation.width) < v.translation.height { zug = v.translation.height } }
            .onEnded { v in
                if v.translation.height > 120 || v.predictedEndTranslation.height > 400 { zu() }
                else { withAnimation(.spring(duration: 0.3)) { zug = 0 } }
            }, isEnabled: !gezoomt)
        .modifier(ChatMeldung(modell: modell))
        .sheet(isPresented: $teilenOffen) {
            if let e {
                ChatFotoTeilen(cid: cid, eintrag: e, wer: wer(e.nachricht), modell: modell, reisen: reisen) {
                    teilenOffen = false
                    Task { try? await Task.sleep(for: .milliseconds(350)); weiterleitenOffen = true }
                }
            }
        }
        .sheet(isPresented: $weiterleitenOffen) {
            if let e {
                WeiterleitenWahl(modell: modell) { u in
                    Task {
                        do {
                            try await modell.fotosWeiterleiten(e.nachricht, aus: cid, an: u, nur: [e.bild])
                            try? await Task.sleep(for: .milliseconds(500))   // erst den Bereich schließen lassen, dann melden
                            modell.hinweis = "An \(modell.name(u)) weitergeleitet"
                        } catch { modell.hinweis = "Weiterleiten fehlgeschlagen" }
                    }
                }
            }
        }
        .sheet(isPresented: $emojiOffen) {
            if let e {
                EmojiWahl(gewaehlt: e.nachricht.reaktionen[modell.ich]) { x in
                    emojiOffen = false
                    g.reagieren(e.nachricht, emoji: x, ich: modell.ich)
                }
                .presentationDetents([.medium, .large])
                .blattGrund()
                .presentationDragIndicator(.visible)
            }
        }
        // gleiche Rückfrage wie im Chat (19.12.2026, ChatAuswahl.swift): Bereich von unten, Für alle (eigene) · Für mich
        .sheet(isPresented: $loeschFrage) {
            if let e {
                let m = e.nachricht
                ChatLoeschenBlatt(anzahl: 1, fuerAlle: ChatLoeschen.fuerAlleMoeglich([m], ich: modell.ich)) { alle in
                    loeschFrage = false
                    if alle { g.fuerAlleLoeschen([m], chat: modell.chat(cid), ich: modell.ich) }
                    else { modell.nachrichtVerbergen(cid, m.id) }
                    // erst den Bereich zugehen lassen, dann die Fotoansicht (zwei Schließen gleichzeitig verschluckt iOS)
                    Task { @MainActor in try? await Task.sleep(for: .milliseconds(350)); schliessen() }
                }
            }
        }
    }

    // MARK: Kopf

    private func kopf(_ e: ChatFotoEintrag) -> some View {
        HStack(spacing: 12) {
            Button { zu() } label: {
                Image(systemName: "chevron.left").font(.system(size: 17, weight: .semibold)).foregroundStyle(Farbe.text)
                    .frame(width: 44, height: 44)
                    .glassEffect(.regular.interactive(), in: .circle)
            }
            .buttonStyle(FlaechenStil())
            .accessibilityLabel("Zurück")
            .accessibilityIdentifier("chat-foto-zurueck")
            Spacer(minLength: 0)
            VStack(spacing: 1) {
                Text(wer(e.nachricht)).font(.subheadline.weight(.semibold)).foregroundStyle(Farbe.text).lineLimit(1)
                Text(ChatFotoAnsicht.zeit(e.nachricht.at)).font(.caption).foregroundStyle(Farbe.text).monospacedDigit()
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("chat-foto-kopf")
            Spacer(minLength: 0)
            Menu {
                Button("Alle Medien", systemImage: "photo.on.rectangle") { fertig(.alleMedien) }
                Button("Zur Nachricht", systemImage: "bubble.left") { fertig(.zurNachricht(e.nachricht.id)) }
                Button("Auf Karte zeigen", systemImage: "map") { karte(e) }
                    .disabled(!e.bild.hatOrt || !karteMoeglich)
            } label: {
                Image(systemName: "ellipsis").font(.system(size: 17, weight: .semibold)).foregroundStyle(Farbe.text)
                    .frame(width: 44, height: 44)
                    .glassEffect(.regular.interactive(), in: .circle)
            }
            .accessibilityLabel("Mehr")
            .accessibilityIdentifier("chat-foto-mehr")
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
    }

    // MARK: Fuß

    private func fuss(_ e: ChatFotoEintrag) -> some View {
        let m = e.nachricht
        let eigene = m.reaktionen[modell.ich]
        let markiert = einstellung.markiert.contains(m.id)
        return VStack(spacing: 10) {
            // Antwortzeile mit Schnell-Reaktionen (WhatsApp IMG_3498)
            HStack(spacing: 4) {
                Button { fertig(.antworten(m)) } label: {
                    Text("Antworten …").underline().foregroundStyle(Farbe.text)
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("chat-foto-antworten")
                ForEach(Self.schnell, id: \.self) { x in
                    Button { g.reagieren(m, emoji: x, ich: modell.ich) } label: {
                        Text(x).font(.system(size: 24))
                            .frame(width: 44, height: 44)
                            .background(eigene == x ? Farbe.feld : .clear, in: .circle)
                    }
                    .buttonStyle(FlaechenStil())
                    .accessibilityLabel(eigene == x ? "Reaktion \(x) entfernen" : "Mit \(x) reagieren")
                }
                Button { emojiOffen = true } label: {
                    Image(systemName: "face.smiling").font(.system(size: 22)).foregroundStyle(Farbe.text)
                        .overlay(alignment: .topTrailing) { Image(systemName: "plus").font(.system(size: 9, weight: .bold)).offset(x: 4, y: -2) }
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(FlaechenStil())
                .accessibilityLabel("Andere Reaktion")
            }
            .padding(.leading, 18)
            .padding(.trailing, 6)
            .glassEffect(.regular, in: .capsule)
            .padding(.horizontal, 16)

            if eintraege.count > 1 { leiste }

            // Knöpfe ganz unten: Teilen · [Weiterleiten · Karte · Stern] · Löschen
            HStack {
                kreis("square.and.arrow.up", "Teilen", id: "chat-foto-teilen") { teilenOffen = true }
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    symbolKnopf("arrowshape.turn.up.right", "Weiterleiten") { weiterleitenOffen = true }
                    symbolKnopf("map", "Auf der Karte zeigen") { karte(e) }
                        .disabled(!e.bild.hatOrt || !karteMoeglich)
                        .opacity(e.bild.hatOrt && karteMoeglich ? 1 : 0.35)
                    symbolKnopf(markiert ? "star.fill" : "star", markiert ? "Stern entfernen" : "Mit Stern markieren",
                                farbe: markiert ? Farbe.akzent : Farbe.text) {
                        modell.markieren(cid, m.id, !markiert)
                    }
                    .sensoryFeedback(.impact(weight: .light), trigger: markiert)
                }
                .padding(.horizontal, 8)
                .glassEffect(.regular.interactive(), in: .capsule)
                Spacer(minLength: 0)
                kreis("trash", "Löschen", farbe: Farbe.loeschen) { loeschFrage = true }
            }
            .padding(.horizontal, 20)
        }
        .padding(.bottom, 4)
    }

    /// Vorschaubilder aller Fotos des Chats; das gezeigte steht breiter in der Mitte, Tippen springt hin
    private var leiste: some View {
        ScrollViewReader { p in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 2) {
                    ForEach(eintraege) { x in
                        let an = x.id == aktuell
                        DatenBild(datenURL: x.bild.vorschau)
                            .frame(width: an ? 58 : 34, height: 52)
                            .clipShape(.rect(cornerRadius: an ? 6 : 2))
                            .padding(.horizontal, an ? 6 : 0)
                            .contentShape(.rect)
                            .onTapGesture { withAnimation(Bewegung.bereich) { aktuell = x.id } }
                            .id(x.id)
                            .accessibilityLabel("Foto \((eintraege.firstIndex(of: x) ?? 0) + 1) von \(eintraege.count)")
                            .accessibilityAddTraits(an ? [.isButton, .isSelected] : .isButton)
                    }
                }
                .padding(.horizontal, 180)
            }
            .scrollGrundAus()
            .frame(height: 52)
            .onAppear { p.scrollTo(aktuell, anchor: .center) }
            .onChange(of: aktuell) { _, a in withAnimation(Bewegung.bereich) { p.scrollTo(a, anchor: .center) } }
        }
        .accessibilityIdentifier("chat-foto-leiste")
    }

    private func kreis(_ symbol: String, _ name: String, farbe: Color = Farbe.text, id: String? = nil, _ tun: @escaping () -> Void) -> some View {
        Button(action: tun) {
            Image(systemName: symbol).font(.system(size: 19)).foregroundStyle(farbe)
                .frame(width: 52, height: 52)
                .glassEffect(.regular.interactive(), in: .circle)
        }
        .buttonStyle(FlaechenStil())
        .accessibilityLabel(name)
        .accessibilityIdentifier(id ?? name)
    }

    private func symbolKnopf(_ symbol: String, _ name: String, farbe: Color = Farbe.text, _ tun: @escaping () -> Void) -> some View {
        Button(action: tun) {
            Image(systemName: symbol).font(.system(size: 19)).foregroundStyle(farbe)
                .frame(width: 50, height: 52)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
    }

    // MARK: Aktionen

    /// Schließen ohne weitere Aktion: der Chat soll beim zuletzt gezeigten Foto stehen, nicht beim zuerst geöffneten
    private func zu() {
        if let e = eintrag { aktion(.geschlossen(e.nachricht.id)) }
        schliessen()
    }

    private func fertig(_ a: ChatFotoAktion) {
        schliessen()
        aktion(a)
    }

    /// Kartenknopf / „Auf Karte zeigen“: Vollbild schließen, Karte fliegt zum Aufnahmeort (wie dcvmap im Profil)
    private func karte(_ e: ChatFotoEintrag) {
        guard karteMoeglich, let la = e.bild.ortBreite, let lo = e.bild.ortLaenge else { return }
        fertig(.karte(OrtTreffer(id: "chatfoto|\(cid)|\(e.bild.id)", name: "Foto von \(wer(e.nachricht) == "Du" ? "dir" : wer(e.nachricht))",
                                 adresse: ChatFotoAnsicht.zeit(e.nachricht.at), breite: la, laenge: lo, kategorie: "")))
    }
}
