import SwiftUI
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“.
// Story-Vollbild wie die Web-App (`stOpen`/`stShow`, 09d-stories.js; Highlights `hlOpen`, 09c-highlights.js) und BEWEGUNG.md 7:
// 5 s je Bild mit Fortschrittsbalken oben, Tipp links = zurück, rechts = weiter, Halten = Pause,
// zwischen Personen Würfel drehen wie Instagram (7.3), Wischen nach unten schließt (7.2: folgt dem Finger, wird kleiner, Hintergrund blendet aus).
// Gesehen, Herz, Antworten, eigene Story verwalten und Ankündigungs-Stories baut der Teilen-Thread (Teilen/StoryVerwalten.swift).

nonisolated struct StoryBild: Identifiable, Hashable {
    let quelle: FotoQuelle
    var text: String?
    var ort: String?
    /// Lage des angehefteten Orts (`pl` = {n, la, lo, c, addr}) – Tipp auf die Kapsel öffnet ihn auf der Karte (stPlace)
    var ortLage: StoryOrtLage?
    var um: Double = 0
    /// Ablauf (exp, ms) – eigene Story zeigt „noch n Std.“ wie stLeft; 0 = unbekannt
    var ablauf: Double = 0
    /// Ankündigung als Story (Feld `an`, Teilen-Thread): statt Foto eine Karte mit „Tipp schicken“/„Tipps ansehen“
    var an: StoryAnkuendigung?
    /// kleines Vorschaubild `th` (für die Antwort im Chat)
    var vorschau: String = ""
    /// Teilen-Thread (16.12.2026): darf in der eigenen Story geteilt werden (fw), geteilt von (rp.o/rp.n), Felder für die Kopie
    var teilbar: Bool = false
    var repostVon: String = ""
    var repostName: String = ""
    var roh: StoryRoh?
    var id: String { quelle.id }
}

/// Felder einer Story, die ein Repost übernimmt (stRepost: tx, pl, tr, name)
nonisolated struct StoryRoh: Hashable, @unchecked Sendable {
    let text: String
    let pl: [String: Any]?
    let reise: String
    let name: String
    static func == (a: StoryRoh, b: StoryRoh) -> Bool { a.text == b.text && a.reise == b.reise && a.name == b.name && (a.pl == nil) == (b.pl == nil) }
    func hash(into h: inout Hasher) { h.combine(text); h.combine(reise); h.combine(name) }
}

/// Angehefteter Ort einer Story (Feld `pl`)
nonisolated struct StoryOrtLage: Hashable, Sendable {
    let breite: Double, laenge: Double, kategorie: String, adresse: String
    init?(_ v: Any?) {
        guard let d = v as? [String: Any], let la = (d["la"] as? NSNumber)?.doubleValue, let lo = (d["lo"] as? NSNumber)?.doubleValue,
              la.isFinite, lo.isFinite, abs(la) <= 90, abs(lo) <= 180 else { return nil }
        breite = la; laenge = lo
        kategorie = d["c"] as? String ?? "sight"
        adresse = d["addr"] as? String ?? ""
    }
}

/// Feld `an` einer Story = {pid, z, from, tt, msg} (09e-ankuendigen.js anStory)
nonisolated struct StoryAnkuendigung: Hashable, Sendable {
    let pid: String, ziel: String, von: String, bis: String, nachricht: String
    /// Teilen-Thread (16.12.2026): in fremder Story geteilt → Reisender (an.by) und Name (an.byn); leer = eigene Ankündigung der Story-Person
    let reisender: String, reisenderName: String
    init?(_ v: Any?) {
        guard let d = v as? [String: Any], let pid = d["pid"] as? String, !pid.isEmpty else { return nil }
        self.pid = pid
        ziel = d["z"] as? String ?? ""
        von = d["from"] as? String ?? ""
        bis = d["tt"] as? String ?? ""
        nachricht = d["msg"] as? String ?? ""
        reisender = d["by"] as? String ?? ""
        reisenderName = d["byn"] as? String ?? ""
    }
}

/// Eine Person (Stories) oder ein Highlight
nonisolated struct StoryStapel: Identifiable, Hashable {
    let id: String
    /// uid der Person (Profilbild/Name oben)
    let person: String
    /// Titel statt Name (Highlight), sonst Name der Person
    var titel: String?
    let bilder: [StoryBild]
}

struct StoryAnsicht: View {
    let stapel: [StoryStapel]
    @State var aktuell: String?
    /// gesehene Story-Bilder melden (lokal merken)
    var gesehen: ((StoryBild) -> Void)?
    @Environment(\.dismiss) private var schliessen
    @State private var zug: CGSize = .zero
    /// Schließen nach unten läuft: Hintergrund blendet mit dem Bild aus (FALLEN §11, kein Schleier danach)
    @State private var zu = false

    private var fortschritt: CGFloat { min(1, max(0, zug.height) / 420) }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.opacity(zu ? 0 : 1 - fortschritt * 0.9).ignoresSafeArea()
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 0) {
                        ForEach(stapel) { s in
                            StoryPerson(stapel: s, aktiv: aktuell == s.id, gesehen: gesehen,
                                        weiter: { naechster(nach: s.id) },
                                        zurueck: { vorheriger(vor: s.id) })
                                .frame(width: geo.size.width, height: geo.size.height)
                                // Würfel: die Seite dreht um ihre Kante (BEWEGUNG.md 7.3)
                                .scrollTransition(axis: .horizontal, transition: Self.wuerfel)
                                .id(s.id)
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollGrundAus()
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: $aktuell)
                .scrollIndicators(.hidden)
                .scrollDisabled(zug != .zero)
                .scaleEffect(1 - fortschritt * 0.35)
                .offset(zug)
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 14)
                    .onChanged { g in
                        // nur deutlich nach unten (seitlich wechselt die Person)
                        guard zug != .zero || (g.translation.height > 0 && abs(g.translation.height) > abs(g.translation.width) * 1.3) else { return }
                        zug = g.translation
                    }
                    .onEnded { g in
                        guard zug != .zero else { return }
                        if g.translation.height > geo.size.height * 0.22 || g.predictedEndTranslation.height > geo.size.height * 0.6 {
                            // Bild und Abdunklung gehen gemeinsam; danach ohne zweite Animation zu (sonst fährt der
                            // halbdunkle Hintergrund des Vollbilds noch einmal von oben nach unten weg, Ferdinand 16.12.)
                            withAnimation(.easeOut(duration: 0.22)) {
                                zug = CGSize(width: g.translation.width, height: geo.size.height)
                                zu = true
                            } completion: {
                                var t = Transaction()
                                t.disablesAnimations = true
                                withTransaction(t) { schliessen() }
                            }
                        } else {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) { zug = .zero }
                        }
                    }
            )
        }
        .ignoresSafeArea()
        .presentationBackground(.clear)
        .statusBarHidden()
    }

    /// Würfel-Übergang: läuft im Hintergrund-Zeichner von SwiftUI, daher nonisolated und nur mit Werten
    nonisolated private static func wuerfel(_ inhalt: EmptyVisualEffect, _ phase: ScrollTransitionPhase) -> some VisualEffect {
        inhalt
            .rotation3DEffect(.degrees(phase.value * -80), axis: (x: 0, y: 1, z: 0),
                              anchor: phase.value < 0 ? .trailing : .leading, perspective: 0.6)
            .brightness(-abs(phase.value) * 0.25)
    }

    private func naechster(nach id: String) {
        guard let i = stapel.firstIndex(where: { $0.id == id }) else { return }
        if i + 1 < stapel.count {
            withAnimation(.smooth(duration: 0.45)) { aktuell = stapel[i + 1].id }
        } else {
            schliessen()
        }
    }

    private func vorheriger(vor id: String) {
        guard let i = stapel.firstIndex(where: { $0.id == id }), i > 0 else { return }
        withAnimation(.smooth(duration: 0.45)) { aktuell = stapel[i - 1].id }
    }
}

/// Bilder einer Person: läuft nur, solange sie vorne ist
private struct StoryPerson: View {
    let stapel: StoryStapel
    let aktiv: Bool
    let gesehen: ((StoryBild) -> Void)?
    let weiter: () -> Void
    let zurueck: () -> Void

    static let dauer: Double = 5
    @State private var index = 0
    @State private var lauf: Double = 0      // 0 … 1 im aktuellen Bild
    @State private var pause = false
    @State private var bild: UIImage?
    @State private var meldung: Meldung?
    @State private var blockZiel: BlockZiel?
    // Teilen-Thread: eigene Story verwalten, Herz, Antwort, Ankündigung
    @State private var bereich: StoryBereich?
    @State private var loeschenFrage = false
    @State private var herz: [String: Bool] = [:]
    @State private var antwort = ""
    @State private var antwortHinweis: String?
    @FocusState private var tippt: Bool
    @Environment(\.ortAufKarte) private var ortAufKarte
    @Environment(\.dismiss) private var schliessen

    private var aktuellesBild: StoryBild? { stapel.bilder.indices.contains(index) ? stapel.bilder[index] : nil }
    private var ich: String { AngemeldetesKonto.uid ?? "" }
    /// (Besitzer, Story) der aktuellen echten Story
    private var echteStory: (von: String, sid: String)? {
        if case let .story(von, sid)? = aktuellesBild?.quelle { return (von, sid) }
        return nil
    }

    var body: some View {
        ZStack {
            Color.black
            if aktuellesBild?.an != nil {
                LinearGradient(colors: [Color(hex: Farbe.akzentHex.hell), Color(hex: 0x86B496)], startPoint: .topLeading, endPoint: .bottomTrailing)
                    .overlay {
                        if let bild { Image(uiImage: bild).resizable().scaledToFill().blur(radius: 18).opacity(0.55) }
                    }
                    .clipped()
            } else if let bild {
                Image(uiImage: bild).resizable().scaledToFit()
                    .transition(.opacity)
            }
            // Tippflächen: links Drittel zurück, sonst weiter; Halten = Pause
            HStack(spacing: 0) {
                Color.clear.contentShape(Rectangle()).frame(maxWidth: .infinity)
                    .onTapGesture { schritt(-1) }
                Color.clear.contentShape(Rectangle()).frame(maxWidth: .infinity)
                    .onTapGesture { schritt(1) }
                Color.clear.contentShape(Rectangle()).frame(maxWidth: .infinity)
                    .onTapGesture { schritt(1) }
            }
            .onLongPressGesture(minimumDuration: 0.2, maximumDistance: 12, perform: {}, onPressingChanged: { pause = $0 })
            .accessibilityElement()
            .accessibilityLabel("Story")
            .accessibilityAction(named: "Weiter") { schritt(1) }
            .accessibilityAction(named: "Zurück") { schritt(-1) }

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 4) {
                    ForEach(stapel.bilder.indices, id: \.self) { i in
                        GeometryReader { g in
                            Capsule().fill(.white.opacity(0.35))
                                .overlay(alignment: .leading) {
                                    Capsule().fill(.white)
                                        .frame(width: g.size.width * (i < index ? 1 : i == index ? lauf : 0))
                                }
                        }
                        .frame(height: 2.5)
                    }
                }
                HStack(spacing: 9) {
                    ProfilBild(uid: stapel.person, groesse: 32)
                    VStack(alignment: .leading, spacing: 0) {
                        // eigene Story: „Deine Story“ und Restzeit (stShow: mine ? „Deine Story“ + stLeft), sonst Name und „vor …“
                        let eigene = stapel.titel == nil && echteStory?.von == ich && !ich.isEmpty
                        Text(eigene ? "Deine Story" : stapel.titel ?? ProfilLader.shared.name(stapel.person)).font(.system(size: 14.5, weight: .semibold))
                        if let a = aktuellesBild, eigene, a.ablauf > 0 {
                            Text(Self.rest(a.ablauf)).font(.system(size: 12)).opacity(0.8)
                        } else if let a = aktuellesBild, a.um > 0 {
                            // Teilen-Thread: „· geteilt von …“ bei Reposts
                            Text(Self.vor(a.um) + (a.repostVon.isEmpty ? "" : " · geteilt von " + (ProfilLader.shared.name(a.repostVon).isEmpty ? a.repostName : ProfilLader.shared.name(a.repostVon))))
                                .font(.system(size: 12)).opacity(0.8).lineLimit(1)
                        }
                    }
                    Spacer()
                    // Story melden / Person blockieren (Apple 1.2, wie repStory); nur echte Stories anderer
                    if case let .story(von, sid)? = aktuellesBild?.quelle, von != AngemeldetesKonto.uid {
                        Menu {
                            Button("Story melden", systemImage: "flag") {
                                meldung = .story(besitzer: von, id: sid, name: ProfilLader.shared.name(von), text: aktuellesBild?.text ?? "")
                            }
                            Button("Blockieren", systemImage: "hand.raised", role: .destructive) {
                                blockZiel = BlockZiel(uid: von, name: ProfilLader.shared.name(von))
                            }
                        } label: {
                            Image(systemName: "ellipsis").frame(width: 30, height: 30)
                        }
                        .buttonStyle(.glass)
                        .accessibilityLabel("Mehr")
                    }
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(.white) }
                        .tint(.white)   // weißes × auf dem Foto wie Web (nicht Akzentblau)
                        .buttonStyle(.glass)
                }
                Spacer()
                if let an = aktuellesBild?.an, let e = echteStory {
                    AnkuendigungStoryKarte(an: an, besitzer: e.von, ich: ich) { z in bereich = z }
                    Spacer()
                }
                // Ort als Kapsel, darunter die Unterschrift (Ferdinand 19.12.2026, Entwurf story-neu/runde3; Story-neu-Thread)
                if let a = aktuellesBild, a.an == nil, a.text != nil || a.ort != nil {
                    VStack(alignment: .leading, spacing: 8) {
                        if let o = a.ort {
                            // wie stPlace: Story schließen, Karte fliegt hin und zeigt die Ortskarte (Haupt: ortAufKarte)
                            Button {
                                guard let l = a.ortLage, let f = ortAufKarte else { return }
                                schliessen()
                                f(OrtTreffer(id: "story|\(a.id)", name: o, adresse: l.adresse, breite: l.breite, laenge: l.laenge, kategorie: l.kategorie))
                            } label: {
                                // wie Web .st-place: Nadel · Name · › (zeigt, dass die Kapsel zur Karte führt)
                                HStack(spacing: 6) {
                                    Image(systemName: "mappin")
                                    Text(o).lineLimit(1)
                                    if a.ortLage != nil && ortAufKarte != nil {
                                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold))
                                    }
                                }
                                .font(.system(size: 14, weight: .semibold))
                                    .padding(.horizontal, 12).padding(.vertical, 7)
                                    .glassEffect(.clear.interactive(a.ortLage != nil), in: .capsule)
                            }
                            .buttonStyle(.plain)
                            .allowsHitTesting(a.ortLage != nil && ortAufKarte != nil)
                            .accessibilityHint(a.ortLage != nil ? "Auf der Karte zeigen" : "")
                        }
                        if let t = a.text { Text(t).font(.system(size: 15)) }
                    }
                    .padding(.bottom, echteStory == nil ? 30 : 8)
                }
                // eigene Story: Reihe Gesehen · Zu Highlight · Löschen unten (.stv-own), wie die Web-App statt ⋯ (Teilen-Thread-Funktionen)
                if let e = echteStory, e.von == ich, !ich.isEmpty {
                    HStack(spacing: 0) {
                        eigenKnopf("Gesehen", symbol: "eye") { bereich = .gesehen(e.sid) }
                        if aktuellesBild?.an == nil {
                            eigenKnopf("Zu Highlight", symbol: "plus") { bereich = .highlight(e.sid) }
                        }
                        eigenKnopf("Löschen", symbol: "trash", rot: true) { loeschenFrage = true }
                    }
                    .padding(.bottom, 14)
                }
                // fremde Story: Antworten (nur Freunde, Chats gibt es nur unter Freunden) und Herz – stReply/stLike
                if let e = echteStory, e.von != ich, !ich.isEmpty {
                    antwortZeile(e)
                        // eigenes Herz vom Server (bleibt nach Schließen/Öffnen, Ferdinand 16.12.)
                        .task(id: e.sid) {
                            let h = await StoryVerwalten.herzLaden(besitzer: e.von, sid: e.sid, ich: ich)
                            if herz[e.sid] == nil { herz[e.sid] = h }
                        }
                }
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.5), radius: 6, y: 1)
            .padding(.horizontal, 12)
            .padding(.top, 56)
            .opacity(pause && !tippt && bereich == nil ? 0 : 1)
            .animation(.easeOut(duration: 0.2), value: pause)
        }
        .task(id: "\(stapel.id)|\(index)") {
            guard let a = aktuellesBild else { return }
            if a.an != nil {
                // Ankündigung: Vorschaubild (Titelbild der Reise) nur als weicher Hintergrund
                bild = a.vorschau.isEmpty ? nil : await FotoLader.shared.bild(.daten(a.vorschau))
                return
            }
            if let b = FotoLader.shared.sofort(a.quelle) { bild = b } else {
                bild = nil
                let b = await FotoLader.shared.bild(a.quelle)
                withAnimation(.easeOut(duration: 0.2)) { bild = b }
            }
            // nächstes Bild schon laden
            if stapel.bilder.indices.contains(index + 1) { _ = await FotoLader.shared.bild(stapel.bilder[index + 1].quelle) }
        }
        .task(id: "\(aktiv)|\(index)|\(bild != nil || aktuellesBild?.an != nil)") {
            guard aktiv, let a = aktuellesBild, bild != nil || a.an != nil else { return }
            gesehen?(a)
            if let e = echteStory, e.von != ich { StoryVerwalten.gesehen(besitzer: e.von, sid: e.sid, ich: ich) }
            // Fortschritt in kleinen Schritten, Pause hält an
            while !Task.isCancelled && lauf < 1 {
                try? await Task.sleep(for: .milliseconds(50))
                if !pause { lauf = min(1, lauf + 0.05 / Self.dauer) }
            }
            if !Task.isCancelled && lauf >= 1 { schritt(1) }
        }
        .onChange(of: aktiv) { if !aktiv { lauf = 0 } }
        .onChange(of: meldung != nil || blockZiel != nil || bereich != nil || loeschenFrage || tippt) { _, offen in pause = offen }
        .sheet(item: $bereich) { b in
            switch b {
            case .gesehen(let sid): StoryGesehenListe(ich: ich, sid: sid)
            case .highlight(let sid): ZuHighlightBereich(ich: ich, sid: sid)
            case .tipps(let pid): TippsSeite(pid: pid)
            case .tippSchicken(let key): TippSchicken(schluessel: key, direkt: true) // Teilen-Thread
            case .ansehen(let key): TippSchicken(schluessel: key) // Teilen-Thread
            }
        }
        .alert("Story löschen?", isPresented: $loeschenFrage) {
            Button("Abbrechen", role: .cancel) {}
            Button("Löschen", role: .destructive) {
                guard let e = echteStory else { return }
                Task { await StoryVerwalten.loeschen(ich: ich, sid: e.sid, reisen: []) }
                schliessen()
            }
        } message: {
            Text("Sie verschwindet sofort für alle und aus deinem Archiv.")
        }
        .meldenAblauf($meldung)
        .blockierenFrage($blockZiel)
    }

    /// Knopf der eigenen Story (.stv-own): Symbol im Glaskreis, Beschriftung darunter
    private func eigenKnopf(_ titel: String, symbol: String, rot: Bool = false, aktion: @escaping () -> Void) -> some View {
        Button(action: aktion) {
            VStack(spacing: 5) {
                Image(systemName: symbol).font(.system(size: 17, weight: .regular))
                    .frame(width: 44, height: 44)
                    .glassEffect(.clear.interactive(), in: .circle)
                Text(titel).font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(rot ? Color(hex: 0xFF8A80) : .white)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(FlaechenStil())
    }

    /// „noch 18 Std.“ / „noch 25 Min.“ / „abgelaufen“ wie stLeft
    static func rest(_ ablauf: Double) -> String {
        let m = Int(sicher: ((ablauf - Date().timeIntervalSince1970 * 1000) / 60000).rounded())
        if m <= 0 { return "abgelaufen" }
        return m < 60 ? "noch \(m) Min." : "noch \(Int((Double(m) / 60).rounded())) Std."
    }

    @ViewBuilder private func antwortZeile(_ e: (von: String, sid: String)) -> some View {
        let freund = FreundeModell.shared.kreis.freunde.contains(e.von)
        let an = herz[e.sid] ?? StoryVerwalten.herzen[e.sid] ?? false
        HStack(spacing: 10) {
            if freund {
                TextField("Antworten …", text: $antwort)
                    .focused($tippt)
                    .submitLabel(.send)
                    .onSubmit { senden(e) }
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .glassEffect(.clear, in: .capsule)
                    .onChange(of: antwort) { _, t in if t.count > 500 { antwort = String(t.prefix(500)) } }
            } else {
                Spacer()
            }
            // Teilen-Thread (16.12.2026): Story in der eigenen Story teilen (nur Freunde, fw nicht aus, keine geteilte Story)
            if freund && !tippt, let a = aktuellesBild, kannTeilen(a, besitzer: e.von) {
                Button { teilen(e, a) } label: { Image(systemName: "arrow.2.squarepath").frame(width: 30, height: 30) }
                    .buttonStyle(.glass)
                    .accessibilityLabel("In meiner Story teilen")
            }
            if tippt && !antwort.trimmingCharacters(in: .whitespaces).isEmpty {
                Button { senden(e) } label: { Image(systemName: "paperplane.fill").frame(width: 30, height: 30) }
                    .buttonStyle(.glass)
                    .accessibilityLabel("Senden")
            } else {
                Button {
                    herz[e.sid] = !an
                    StoryVerwalten.gesehen(besitzer: e.von, sid: e.sid, ich: ich, herz: !an)
                } label: {
                    Image(systemName: an ? "heart.fill" : "heart").frame(width: 30, height: 30)
                        .foregroundStyle(an ? Farbe.loeschen : .white)
                }
                .buttonStyle(.glass)
                .accessibilityLabel(an ? "Gefällt mir nicht mehr" : "Gefällt mir")
            }
        }
        .padding(.bottom, 22)
        .overlay(alignment: .top) {
            if let antwortHinweis { Text(antwortHinweis).font(.footnote).padding(8).glassEffect(.regular, in: .capsule).offset(y: -44) }
        }
    }

    // Teilen-Thread: Repost (Web stCanRepost/stRepost)
    private func kannTeilen(_ a: StoryBild, besitzer: String) -> Bool {
        guard a.teilbar, a.repostVon.isEmpty else { return false }
        guard let an = a.an else { return true }
        let r = an.reisender.isEmpty ? besitzer : an.reisender
        return r != ich && (AnkuendigenModell.shared.fremde("\(r)_\(an.pid)")?.teilbar ?? false)
    }

    private func teilen(_ e: (von: String, sid: String), _ a: StoryBild) {
        Task {
            var hinweis: String
            if let an = a.an, let x = AnkuendigenModell.shared.fremde("\(an.reisender.isEmpty ? e.von : an.reisender)_\(an.pid)") {
                hinweis = await AnkuendigenModell.shared.inStoryTeilen(x) ? "In deiner Story geteilt" : "Teilen hat nicht geklappt"
            } else {
                hinweis = await StoryVerwalten.teilen(ich: ich, besitzer: e.von, sid: e.sid, bild: a) ?? "In deiner Story geteilt"
            }
            antwortHinweis = hinweis
            try? await Task.sleep(for: .seconds(1.6))
            antwortHinweis = nil
        }
    }

    private func senden(_ e: (von: String, sid: String)) {
        let t = antwort
        guard !t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        antwort = ""
        tippt = false
        let a = aktuellesBild
        Task {
            let ok = await StoryVerwalten.antworten(ich: ich, besitzer: e.von, sid: e.sid, vorschau: a?.vorschau ?? "", ort: a?.ort ?? "", text: t)
            antwortHinweis = ok ? "Antwort gesendet" : "Senden fehlgeschlagen"
            try? await Task.sleep(for: .seconds(1.6))
            antwortHinweis = nil
        }
    }

    private func schritt(_ d: Int) {
        let n = index + d
        if n < 0 { lauf = 0; zurueck(); return }
        if n >= stapel.bilder.count { lauf = 1; weiter(); return }
        lauf = 0
        index = n
    }

    static func vor(_ ms: Double) -> String {
        let m = max(1, Int(sicher: (Date().timeIntervalSince1970 * 1000 - ms) / 60000))
        return m < 60 ? "vor \(m) Min." : m < 1440 ? "vor \(m / 60) Std." : Date(timeIntervalSince1970: ms / 1000).formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "de_DE")))
    }
}
