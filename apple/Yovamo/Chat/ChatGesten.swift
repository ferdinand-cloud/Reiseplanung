import SwiftUI
import UIKit
import YovamoKern

// Abläufe und Gesten des Chats wie die Web-App (08-chat.js, 08h-chat-nachunten.js, 08i-chat-gesten.js),
// Bedienung iOS-typisch: Wischen zum Antworten, Nach-unten-Knopf mit Zähler, Entwurf je Chat, Vorschau beim Halten.

// MARK: - Wischen zum Antworten

/// Waagrechtes Ziehen, das nur beginnt, wenn die Bewegung klar seitlich in die erlaubte Richtung geht.
/// Senkrechtes Scrollen bleibt so beim ScrollView, der linke Bildschirmrand beim Zurückwischen.
struct SeitlichZiehen: UIGestureRecognizerRepresentable {
    /// +1 nur nach rechts, -1 nur nach links
    let richtung: CGFloat
    /// false = Geste aus (Gruppen: kein Uhrzeit-Zeigen am ganzen Verlauf, dort öffnet die einzelne Nachricht die Info)
    var aktiv = true
    let aenderung: (CGFloat) -> Void
    let ende: (CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Koordinator { Koordinator(richtung: richtung) }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let g = UIPanGestureRecognizer()
        g.delegate = context.coordinator
        g.isEnabled = aktiv
        return g
    }

    func updateUIGestureRecognizer(_ g: UIPanGestureRecognizer, context: Context) {
        context.coordinator.richtung = richtung
        if g.isEnabled != aktiv { g.isEnabled = aktiv }
    }

    func handleUIGestureRecognizerAction(_ g: UIPanGestureRecognizer, context: Context) {
        let x = g.translation(in: g.view).x
        switch g.state {
        case .changed: aenderung(x)
        case .ended: ende(x)
        case .cancelled, .failed: ende(0)
        default: break
        }
    }

    final class Koordinator: NSObject, UIGestureRecognizerDelegate {
        var richtung: CGFloat
        init(richtung: CGFloat) { self.richtung = richtung }

        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let p = g as? UIPanGestureRecognizer, let v = p.view else { return false }
            if p.location(in: nil).x < 28 { return false }   // Rand: Zurückwischen
            let t = p.velocity(in: v)
            return abs(t.x) > abs(t.y) * 1.3 && t.x * richtung > 0
        }
    }
}

/// Gruppenchat: eigene Nachricht nach links ziehen = Nachrichteninfo (wer hat wann gelesen; Entwurf A, Ferdinand 19.12.2026).
/// Die Blase folgt dem Finger, ab der Schwelle gebremst mit leichtem Tick; Loslassen über der Schwelle öffnet die Seite von rechts.
struct InfoWischen: ViewModifier {
    let aktiv: Bool
    let oeffnen: () -> Void
    @State private var x: CGFloat = 0
    @State private var erreicht = false
    static let schwelle: CGFloat = 64

    func body(content: Content) -> some View {
        if aktiv {
            let anteil = min(1, abs(x) / Self.schwelle)
            content
                .offset(x: x)
                .overlay(alignment: .trailing) {
                    Image(systemName: "info")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(erreicht ? Farbe.akzent : Farbe.leise)
                        .frame(width: 32, height: 32)
                        .background(Farbe.feld, in: .circle)
                        .scaleEffect(0.6 + 0.4 * anteil)
                        .opacity(anteil)
                        .padding(.horizontal, 4)
                        .accessibilityHidden(true)
                }
                .gesture(SeitlichZiehen(richtung: -1, aenderung: { roh in
                    let w = max(0, -roh)
                    let gebremst = w <= Self.schwelle ? w : Self.schwelle + (w - Self.schwelle) * 0.3
                    x = -gebremst
                    if (w >= Self.schwelle) != erreicht { erreicht = w >= Self.schwelle }
                }, ende: { roh in
                    if -roh >= Self.schwelle { oeffnen() }
                    erreicht = false
                    withAnimation(.spring(duration: 0.35, bounce: 0.25)) { x = 0 }
                }))
                .sensoryFeedback(.impact(weight: .light), trigger: erreicht) { _, neu in neu }
        } else {
            content
        }
    }
}

/// Nachricht nach rechts ziehen = Antworten (seit 14.12.2026 alle nach rechts wie iMessage; links zeigt die Uhrzeiten). Sie folgt dem Finger,
/// ab der Schwelle gebremst; das Antwort-Symbol erscheint, ein leichter Tick sagt „reicht“, Loslassen federt zurück.
struct AntwortWischen: ViewModifier {
    let eigen: Bool
    let aktiv: Bool
    let antworten: () -> Void
    @State private var x: CGFloat = 0
    @State private var erreicht = false
    static let schwelle: CGFloat = 64

    func body(content: Content) -> some View {
        if aktiv {
            let r: CGFloat = eigen ? -1 : 1
            let anteil = min(1, abs(x) / Self.schwelle)
            content
                .offset(x: x)
                .overlay(alignment: eigen ? .trailing : .leading) {
                    Image(systemName: "arrowshape.turn.up.left.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(erreicht ? Farbe.akzent : Farbe.leise)
                        .frame(width: 32, height: 32)
                        .background(Farbe.feld, in: .circle)
                        .scaleEffect(0.6 + 0.4 * anteil)
                        .opacity(anteil)
                        .padding(.horizontal, 4)
                        .accessibilityHidden(true)
                }
                .gesture(SeitlichZiehen(richtung: r, aenderung: { roh in
                    let w = max(0, roh * r)
                    let gebremst = w <= Self.schwelle ? w : Self.schwelle + (w - Self.schwelle) * 0.3
                    x = gebremst * r
                    if (w >= Self.schwelle) != erreicht { erreicht = w >= Self.schwelle }
                }, ende: { roh in
                    if roh * r >= Self.schwelle { antworten() }
                    erreicht = false
                    withAnimation(.spring(duration: 0.35, bounce: 0.25)) { x = 0 }
                }))
                .sensoryFeedback(.impact(weight: .light), trigger: erreicht) { _, neu in neu }
                .accessibilityAction(named: "Antworten", antworten)
        } else {
            content
        }
    }
}

// MARK: - Entwurf je Chat

/// Nicht abgeschickter Text (und Antwort-Bezug) bleibt je Chat auf dem Gerät (Web: localStorage rp-chdr)
nonisolated struct ChatEntwurf: Codable, Equatable, Sendable {
    var t: String
    var re: String?
    var at: Int64

    static let schluessel = "rp-chdr"

    static func alle(ich: String) -> [String: ChatEntwurf] {
        guard let d = UserDefaults.standard.data(forKey: schluessel),
              let o = try? JSONDecoder().decode([String: [String: ChatEntwurf]].self, from: d) else { return [:] }
        return o[ich] ?? [:]
    }

    /// `e` mit gesetztem bzw. (leer, ohne Antwort) entferntem Entwurf für `cid`; nil, wenn sich nichts ändert
    static func mit(_ e: [String: ChatEntwurf], cid: String, text: String, antwort: String?) -> [String: ChatEntwurf]? {
        var n = e
        let leer = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && antwort == nil
        let alt = e[cid]
        if leer {
            guard alt != nil else { return nil }
            n[cid] = nil
        } else {
            if alt?.t == text && alt?.re == antwort { return nil }
            n[cid] = ChatEntwurf(t: String(text.prefix(4000)), re: antwort, at: ChatLogik.jetztMs())
        }
        return n
    }

    static func speichern(_ e: [String: ChatEntwurf], ich: String) {
        var o: [String: [String: ChatEntwurf]] = [:]
        if let d = UserDefaults.standard.data(forKey: schluessel),
           let alt = try? JSONDecoder().decode([String: [String: ChatEntwurf]].self, from: d) { o = alt }
        o[ich] = e.isEmpty ? nil : e
        if let d = try? JSONEncoder().encode(o) { UserDefaults.standard.set(d, forKey: schluessel) }
    }
}

extension ChatModell {
    /// Entwurf setzen oder (leer, ohne Antwort) entfernen
    func entwurf(_ cid: String, text: String, antwort: String?) {
        guard !ich.isEmpty else { return }
        if let neu = ChatEntwurf.mit(entwuerfe, cid: cid, text: text, antwort: antwort) { entwuerfe = neu }
        // Gerät immer mit abgleichen: dort steht oft schon ein neuerer Zwischenstand (`entwurfSichern`). Sonst blieb der Text einer
        // gerade gesendeten Nachricht gespeichert und stand nach dem Neustart wieder als Entwurf da (Nachtprüfung 25.12.2026)
        entwurfSichern(cid, text: text, antwort: antwort)
    }

    /// Entwurf während des Tippens nur auf dem Gerät sichern, ohne den beobachteten Wert `entwuerfe` zu ändern.
    /// Sonst baute jede Tipp-Pause die ganze Chat-Übersicht (liegt im Navigationsstapel hinter dem Chat, jede Zeile liest
    /// „Entwurf: …“) mitten im Tippen neu auf (Fehlerprotokoll 19.12.2026 „Hänger beim ersten Tippen“). Die Übersicht
    /// bekommt den Entwurf beim Verlassen des Chats (`entwurf` in onDisappear); nach einem Neustart kommt er aus dem Speicher.
    func entwurfSichern(_ cid: String, text: String, antwort: String?) {
        guard !ich.isEmpty else { return }
        let gespeichert = ChatEntwurf.alle(ich: ich)
        guard let neu = ChatEntwurf.mit(gespeichert, cid: cid, text: text, antwort: antwort) else { return }
        ChatEntwurf.speichern(neu, ich: ich)
    }

    /// Text für die Übersicht („Entwurf: …“), nur wenn Text da ist
    func entwurfText(_ cid: String) -> String? {
        guard let t = entwuerfe[cid]?.t else { return nil }
        let s = t.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return s.isEmpty ? nil : String(s.prefix(140))
    }
}

// MARK: - Nach unten

/// Runder Glas-Knopf über der Eingabe (chDnUpd): erscheint nach 320 pt Hochscrollen, Zähler = neue Nachrichten anderer
struct NachUntenKnopf: View {
    let neue: Int
    let tippen: () -> Void

    var body: some View {
        Button(action: tippen) {
            Image(systemName: "chevron.down")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Farbe.text)
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
        .overlay(alignment: .topTrailing) {
            if neue > 0 {
                Text(neue > 99 ? "99+" : "\(neue)")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(Farbe.aufAkzent)
                    .padding(.horizontal, 5)
                    .frame(minWidth: 20, minHeight: 20)
                    .akzentFlaeche(.capsule)
                    .offset(x: 5, y: -5)
            }
        }
        .accessibilityLabel(neue > 0 ? "Nach unten, \(neue) neue Nachricht\(neue == 1 ? "" : "en")" : "Nach unten")
    }
}

// MARK: - Vorschau beim Halten in der Übersicht

/// Große Vorschau des Chats über dem Menü (chPvHTML): letzte Nachrichten, ohne als gelesen zu markieren
struct ChatHaltenVorschau: View {
    let chat: Chat
    let modell: ChatModell
    let titel: String

    var body: some View {
        let e = modell.einstellung(chat)
        let alle = (modell.geladen[chat.id] ?? []).filter { $0.system == nil && $0.at > e.geleert && !e.verborgen.contains($0.id) }
        let liste = Array(alle.suffix(14))
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                ChatBild(chat: chat, ich: modell.ich, personen: modell.personen, groesse: 36)
                Text(titel).font(.headline).lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(14)
            Divider()
            ScrollView {
                VStack(spacing: 6) {
                    if liste.isEmpty {
                        let v = ChatLogik.vorschau(chat, ich: modell.ich, geleert: e.geleert, name: modell.name)
                        if v.text.isEmpty {
                            Text("Noch keine Nachrichten").font(.subheadline).foregroundStyle(Farbe.leise).padding(.top, 40)
                        } else {
                            blase(v.wer + v.text, eigen: chat.letzte?.von == modell.ich, wer: nil)
                        }
                    }
                    ForEach(liste, id: \.id) { m in
                        let eigen = m.von == modell.ich
                        blase(m.kurztext, eigen: eigen, wer: chat.gruppe && !eigen ? modell.name(m.von) : nil)
                    }
                }
                .padding(12)
            }
            .scrollGrundAus()
            .defaultScrollAnchor(.bottom)
        }
        .frame(width: 330, height: 420)
        .background(Color(uiColor: .systemBackground))
    }

    private func blase(_ t: String, eigen: Bool, wer: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            if let wer { Text(wer).font(.caption2.weight(.semibold)).foregroundStyle(Farbe.leise) }
            Text(t.count > 280 ? String(t.prefix(280)) + "…" : t)
                .font(.subheadline)
                .foregroundStyle(eigen ? Color.white : Farbe.text)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 7)
        .background(eigen ? Farbe.akzent : Farbe.feld, in: .rect(cornerRadius: 16))
        .frame(maxWidth: 260, alignment: eigen ? .trailing : .leading)
        .frame(maxWidth: .infinity, alignment: eigen ? .trailing : .leading)
    }
}

// MARK: - „Mehr“ aus dem Wischen in der Übersicht

/// Bereich von unten wie chMoreOpen (IMG_3399): Kopf mit Bild, Name, ×; Insel Stumm · Info · Fixieren · Leeren; eigene Insel „Chat löschen“
struct ChatMehrBlatt: View {
    enum Wahl { case info, leeren, loeschen }
    let chat: Chat
    let modell: ChatModell
    let titel: String
    let waehlen: (Wahl) -> Void
    @Environment(\.dismiss) private var schliessen

    var body: some View {
        let e = modell.einstellung(chat)
        let stumm = e.stumm == true
        let fix = e.fixiertAt > 0
        NavigationStack {
            List {
                Section {
                    Button { modell.stummSchalten(chat); schliessen() } label: {
                        zeile(stumm ? "Stumm aus" : "Stumm", stumm ? "bell" : "bell.slash")
                    }
                    Button { waehlen(.info) } label: {
                        zeile(chat.gruppe ? "Gruppeninfo" : "Kontaktinfo", "info.circle")
                    }
                    Button { modell.fixieren(chat, !fix); schliessen() } label: {
                        zeile(fix ? "Lösen" : "Fixieren", fix ? "pin.slash" : "pin")
                    }
                    Button { waehlen(.leeren) } label: { zeile("Chat leeren", "eraser") }
                }
                Section {
                    Button { waehlen(.loeschen) } label: { zeile("Chat löschen", "trash", rot: true) }
                }
            }
            .listSectionSpacing(14)
            .contentMargins(.top, 4, for: .scrollContent)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 10) {
                        ChatBild(chat: chat, ich: modell.ich, personen: modell.personen, groesse: 30)
                        Text(titel).font(.headline).lineLimit(1)
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }.tint(Farbe.text)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.height(400)])
        .blattGrund()
    }

    private func zeile(_ t: String, _ symbol: String, rot: Bool = false) -> some View {
        Label {
            Text(t).foregroundStyle(rot ? Farbe.loeschen : Farbe.text)
        } icon: {
            ChatInfo.symbolKreis(symbol, farbe: rot ? Farbe.loeschen : Farbe.leise)
        }
    }
}

// MARK: - Tag übernehmen

/// „Übernehmen am …“ (chdytake/chDayTake): eigene Reise und Tag wählen, die Stopps werden dort eingeplant
/// (vorhandene Orte eingeplant, neue angelegt, schon eingeplante übersprungen). Schreibt über den Weg des Planers.
struct TagUebernehmenBlatt: View {
    let roh: JSONWert
    let von: String
    let vonName: String
    let reisen: [ReiseKopf]
    @Environment(\.dismiss) private var schliessen
    @State private var laeuft: String?
    @State private var ergebnis: String?

    var body: some View {
        NavigationStack {
            List {
                if let ergebnis {
                    Section { Text(ergebnis).foregroundStyle(Farbe.text) }
                }
                ForEach(reisen) { r in
                    Section(r.name) {
                        ForEach(ChatTeilen.tage(start: r.start, ende: r.ende)) { t in
                            Button { Task { await uebernehmen(r, t) } } label: {
                                HStack(spacing: 12) {
                                    Text("\(t.nummer)")
                                        .font(.footnote.weight(.bold)).foregroundStyle(.white)
                                        .frame(width: 28, height: 28)
                                        .background(Farbe.tag(t.nummer), in: .circle)
                                    Text(Self.datum(t)).foregroundStyle(Farbe.text)
                                    Spacer()
                                    if laeuft == r.id + t.schluessel { ProgressView() }
                                }
                            }
                            .disabled(laeuft != nil)
                        }
                    }
                }
            }
            .navigationTitle("Übernehmen am …")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }.tint(Farbe.text)
                }
            }
        }
        .bereich()
    }

    static func datum(_ t: Tag) -> String {
        guard let d = t.datum else { return t.schluessel }
        return datumFormat.string(from: d)
    }
    /// einmal gebaut statt bei jedem Neuzeichnen (Apple WWDC25 306: Formatierer wiederverwenden)
    private static let datumFormat: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "EEE, d. MMM"
        return f
    }()

    private func uebernehmen(_ r: ReiseKopf, _ t: Tag) async {
        guard FirebaseStart.an else { ergebnis = "Noch nicht verfügbar"; return }
        laeuft = r.id + t.schluessel
        defer { laeuft = nil }
        let m = ReiseModell()
        m.starten(id: r.id, uid: ChatModell.shared.ich, beobachter: false)
        defer { m.stoppen() }
        var n = 0
        while (m.laedt || m.reise == nil) && m.fehler == nil && n < 100 {
            try? await Task.sleep(for: .milliseconds(100))
            n += 1
        }
        guard let reise = m.reise else { ergebnis = m.fehler ?? "Reise nicht geladen."; return }
        let x = ChatTeilen.tagUebernehmen(roh, in: reise.roh, tag: t.schluessel, von: von, vonName: vonName)
        for a in x.aenderungen {
            if let f = await m.aendern(a) { ergebnis = "Nicht gespeichert: \(f)"; return }
        }
        let tag = "Tag \(t.nummer) (\(Self.datum(t)))"
        if x.aenderungen.isEmpty {
            ergebnis = "Alle Stopps sind schon eingeplant."
        } else {
            ergebnis = "\(x.aenderungen.count) \(x.aenderungen.count == 1 ? "Stopp" : "Stopps") am \(tag) in „\(r.name)“ eingeplant"
                + (x.schon > 0 ? " (\(x.schon) schon eingeplant)" : "") + "."
            try? await Task.sleep(for: .seconds(1.2))
            schliessen()
        }
    }
}

// MARK: - Gruppe übernehmen

/// „Gruppe übernehmen“ (chGrpTake): Reise wählen; vorhandene Orte bekommen die Gruppe, fehlende kommen in die Wunschliste
struct GruppeUebernehmenBlatt: View {
    let roh: JSONWert
    let von: String
    let vonName: String
    let reisen: [ReiseKopf]
    @Environment(\.dismiss) private var schliessen
    @State private var laeuft: String?
    @State private var ergebnis: String?

    var body: some View {
        NavigationStack {
            List {
                if let ergebnis {
                    Section { Text(ergebnis).foregroundStyle(Farbe.text) }
                }
                Section {
                    ForEach(reisen) { r in
                        Button { Task { await uebernehmen(r) } } label: {
                            HStack {
                                Text(r.name).foregroundStyle(Farbe.text)
                                Spacer()
                                if laeuft == r.id { ProgressView() }
                            }
                        }
                        .disabled(laeuft != nil)
                    }
                } footer: {
                    Text("Orte, die schon in der Reise sind, kommen in die Gruppe. Die anderen landen in der Wunschliste.")
                }
            }
            .navigationTitle("„\(roh["gn"]?.text ?? "")“ übernehmen in …")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }.tint(Farbe.text)
                }
            }
        }
        .bereich()
    }

    private func uebernehmen(_ r: ReiseKopf) async {
        guard FirebaseStart.an else { ergebnis = "Noch nicht verfügbar"; return }
        laeuft = r.id
        defer { laeuft = nil }
        let m = ReiseModell()
        m.starten(id: r.id, uid: ChatModell.shared.ich, beobachter: false)
        defer { m.stoppen() }
        var n = 0
        while (m.laedt || m.reise == nil) && m.fehler == nil && n < 100 {
            try? await Task.sleep(for: .milliseconds(100))
            n += 1
        }
        guard let reise = m.reise else { ergebnis = m.fehler ?? "Reise nicht geladen."; return }
        guard let x = ChatTeilen.gruppeUebernehmen(roh, in: reise.roh, von: von, vonName: vonName) else {
            ergebnis = "Die Gruppe enthält keine Orte."; return
        }
        for a in x.aenderungen {
            if let f = await m.aendern(a) { ergebnis = "Nicht gespeichert: \(f)"; return }
        }
        ergebnis = "„\(roh["gn"]?.text ?? "")“ übernommen: \(x.neu) \(x.neu == 1 ? "neuer Ort" : "neue Orte")"
            + (x.schon > 0 ? ", \(x.schon) schon vorhanden" : "") + "."
        try? await Task.sleep(for: .seconds(1.2))
        schliessen()
    }
}

// MARK: - Platzhalter abstimmen (Reisechat)

/// „Platzhalter abstimmen“ im Reisechat (rcSlotPollMenu/rcSlotPoll): Platzhalter mit mindestens zwei Alternativen wählen,
/// Abstimmung geht in den Reisechat, der Platzhalter merkt sie sich (vote) – über den Schreibweg des Planers.
struct PlatzhalterAbstimmenBlatt: View {
    let reise: String
    let chat: String
    let ich: String
    /// sendet die Abstimmung, liefert die Nachrichten-ID
    let senden: ([String: Any]) async -> String?
    @Environment(\.dismiss) private var schliessen
    @State private var modell = ReiseModell()
    @State private var mehrere = true
    @State private var laeuft = false
    @State private var fehler: String?

    var body: some View {
        NavigationStack {
            List {
                if let r = modell.reise {
                    let l = ChatTeilen.abstimmbarePlatzhalter(r)
                    if l.isEmpty {
                        Text("Kein Platzhalter mit mindestens zwei Alternativen").foregroundStyle(Farbe.leise)
                    } else {
                        Section {
                            Toggle("Mehrere Antworten erlauben", isOn: $mehrere)
                        }
                        Section {
                            ForEach(l) { p in
                                Button { Task { await abstimmen(r, p.id) } } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: "chart.bar").foregroundStyle(Farbe.akzent)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text(p.name).foregroundStyle(Farbe.text)
                                            Text(p.tagText).font(.caption).foregroundStyle(Farbe.leise)
                                        }
                                    }
                                }
                                .disabled(laeuft)
                            }
                        }
                    }
                } else if let f = modell.fehler {
                    Text(f).foregroundStyle(Farbe.leise)
                } else {
                    ProgressView()
                }
                if let fehler { Text(fehler).font(.footnote).foregroundStyle(Farbe.loeschen) }
            }
            .navigationTitle("Platzhalter abstimmen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }.tint(Farbe.text)
                }
            }
        }
        .bereich()
        .onAppear { if FirebaseStart.an { modell.starten(id: reise, uid: ich, beobachter: false) } }
        .onDisappear { modell.stoppen() }
    }

    private func abstimmen(_ r: Reise, _ sid: String) async {
        guard let poll = ChatTeilen.platzhalterUmfrage(r, platzhalter: sid, reise: reise, mehrere: mehrere) else {
            fehler = "Der Platzhalter braucht mindestens zwei Alternativen"
            return
        }
        laeuft = true
        defer { laeuft = false }
        guard let mid = await senden(poll) else { fehler = "Abstimmung nicht gesendet"; return }
        if let f = await modell.aendern(.platzhalterAbstimmung(platzhalter: sid, chat: chat, nachricht: mid, at: ChatLogik.jetztMs())) {
            fehler = "Abstimmung gesendet, am Platzhalter nicht gespeichert: \(f)"
            return
        }
        schliessen()
    }
}
