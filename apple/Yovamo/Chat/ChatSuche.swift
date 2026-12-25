import SwiftUI
import UIKit
import YovamoKern

/// Suche im Chat wie WhatsApp (Ferdinand 20.12.2026, IMG_3564; Web `chsStart`/`chsBar` in `08b-chat-info.js`):
/// kein eigenes Fenster und keine Trefferliste. Oben ersetzt ein Suchfeld mit × den Kopf, unten über der Tastatur
/// links eine Kapsel ↑ älterer · ↓ neuerer Treffer, Mitte leise „k von n“, rechts der Kalender (zum Tag springen).
/// Suchen-Taste springt zum neuesten Treffer. Zustand als @Observable, damit Tippen den Verlauf nicht neu zeichnet
/// (GespraechAnsicht liest nur `an` und `aktuell`, nie `text`).
@MainActor @Observable final class ChatSuche {
    var an = false
    var text = ""
    /// Treffer-IDs, neueste zuerst
    var treffer: [String] = []
    var index = -1
    /// gewählter Treffer (Rahmen um die Blase); nur beim Springen gesetzt
    var aktuell: String?

    func starten() {
        text = ""; treffer = []; index = -1; aktuell = nil
        withAnimation(.smooth(duration: 0.25)) { an = true }
    }

    /// Suchfeld hat die Tastatur (gesetzt von ChatSucheFeld)
    var feldAktiv = false

    /// Beenden (×, Tipp in den Chat): erst die Tastatur wie beim Schreiben wegnehmen – der Chat gleitet mit ihr nach unten –,
    /// danach Kopf und Nachrichtenfeld zurück. Vorher verschwand das Feld samt Tastatur auf einmal und der Chat fiel
    /// verspätet und ruckartig nach unten (Ferdinand 20.12.2026).
    func beenden() {
        let tastatur = feldAktiv
        if tastatur { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
        aktuell = nil; treffer = []; index = -1
        Task { @MainActor in
            if tastatur { try? await Task.sleep(for: .milliseconds(340)) }
            guard an else { return }
            text = ""
            withAnimation(.smooth(duration: 0.3)) { an = false }
        }
    }

    func setzen(_ t: [String]) {
        treffer = t; index = -1
        if aktuell != nil { aktuell = nil }
    }

    /// d = +1 älter (↑), -1 neuer (↓); ohne gewählten Treffer zuerst der neueste
    func schritt(_ d: Int) -> String? {
        guard !treffer.isEmpty else { return nil }
        let i = index < 0 ? 0 : index + d
        guard i >= 0, i < treffer.count else { return nil }
        index = i; aktuell = treffer[i]
        return treffer[i]
    }

    /// Text einer Nachricht für die Suche (wie `chsText` im Web): Wörter, Abstimmung, Ort, Foto, Tag
    static func text(_ m: ChatNachricht) -> String {
        var t = [m.text]
        if let u = m.umfrage { t.append(u.frage); t.append(u.antworten.map(\.text).joined(separator: " ")) }
        if let o = m.ort { t.append(o.name) }
        if let f = m.foto { t.append(f.name) }
        if let d = m.tag { t.append(d.stopps.map(\.name).joined(separator: " ")) }
        return t.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    static func falten(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
    }

    /// Treffer in den (nicht ausgeblendeten) Nachrichten, neueste zuerst
    static func finden(_ q: String, in nachrichten: [ChatNachricht]) -> [String] {
        let f = falten(q.trimmingCharacters(in: .whitespaces))
        guard !f.isEmpty else { return [] }
        return nachrichten.reversed().filter { falten(text($0)).contains(f) }.map(\.id)
    }

    /// erste Nachricht ab dem Tag, sonst die letzte davor
    static func abTag(_ tag: Date, in nachrichten: [ChatNachricht]) -> (id: String, davor: Bool)? {
        let ms = Int64(Calendar.current.startOfDay(for: tag).timeIntervalSince1970 * 1000)
        if let m = nachrichten.first(where: { $0.at >= ms }) { return (m.id, false) }
        return nachrichten.last.map { ($0.id, true) }
    }
}

/// Oben statt des Kopfs: Suchfeld (graue Glaskapsel) und × als Glaskreis
struct ChatSucheFeld: View {
    @Bindable var suche: ChatSuche
    let finden: (String) -> [String]
    let springen: (String) -> Void
    @FocusState private var fokus: Bool

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Farbe.leise)
                TextField("Suchen", text: $suche.text)
                    .focused($fokus)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .onSubmit { if let id = suche.schritt(1) { springen(id) }; fokus = false }
                    .accessibilityIdentifier("chat-suche-feld")
            }
            .padding(.horizontal, 16)
            .frame(height: 48)
            .glassEffect(.regular.interactive(), in: .capsule)
            SchliessenKnopf { suche.beenden() }
                .accessibilityLabel("Suche beenden")
                .accessibilityIdentifier("chat-suche-ende")
        }
        .padding(.horizontal, 12)
        .onChange(of: suche.text) { _, t in suche.setzen(finden(t)) }
        .onChange(of: fokus) { _, f in suche.feldAktiv = f }
        .onAppear { fokus = true }
    }
}

/// Unten (über der Tastatur): ↑/↓-Kapsel, Trefferzahl, Kalender
struct ChatSucheLeiste: View {
    let suche: ChatSuche
    let springen: (String) -> Void
    let zumTag: (Date) -> Void
    @State private var kalender = false
    @State private var tag = Date()

    private var zahl: String {
        let n = suche.treffer.count
        if suche.text.trimmingCharacters(in: .whitespaces).isEmpty { return "" }
        if n == 0 { return "Keine Treffer" }
        return suche.index < 0 ? "\(n) Treffer" : "\(suche.index + 1) von \(n)"
    }

    var body: some View {
        let n = suche.treffer.count
        HStack(spacing: 10) {
            HStack(spacing: 0) {
                pfeil("chevron.up", "Älterer Treffer", id: "chat-suche-hoch", aus: n == 0 || suche.index >= n - 1) { suche.schritt(1) }
                pfeil("chevron.down", "Neuerer Treffer", id: "chat-suche-runter", aus: suche.index <= 0) { suche.schritt(-1) }
            }
            .glassEffect(.regular.interactive(), in: .capsule)
            // Trefferzahl in eigener Glaskapsel: über Fotos sonst kaum lesbar (Mac-Prüfung 20.12.2026)
            ZStack {
                if !zahl.isEmpty {
                    Text(zahl)
                        .font(.footnote.weight(.medium)).foregroundStyle(Farbe.text)
                        .lineLimit(1)
                        .padding(.horizontal, 12).frame(height: 30)
                        .glassEffect(.regular, in: .capsule)
                        .accessibilityIdentifier("chat-suche-zahl")
                }
            }
            .frame(maxWidth: .infinity)
            Button { kalender = true } label: {
                // „calendar.badge.magnifyingglass“ gibt es in SF Symbols nicht (leerer Kreis, Mac-Prüfung 20.12.2026):
                // Kalender mit kleiner Lupe unten rechts wie WhatsApp
                Image(systemName: "calendar")
                    .font(.system(size: 19))
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 9, weight: .semibold))
                            .padding(1.5)
                            .background(Circle().fill(.background))
                            .offset(x: 4, y: 4)
                    }
                    .foregroundStyle(Farbe.text)
                    .frame(width: 48, height: 48)
            }
            .buttonStyle(FlaechenStil())
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel("Nach Datum suchen")
            .accessibilityIdentifier("chat-suche-kalender")
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
        .sheet(isPresented: $kalender) { Group {
            // Bereich von unten: Titel mittig, × rechts; Tag antippen springt sofort (wie WhatsApp)
            NavigationStack {
                DatePicker("Tag", selection: $tag, in: ...Date(), displayedComponents: .date)
                    .datePickerStyle(.graphical)
                    .environment(\.locale, Locale(identifier: "de_DE"))
                    .padding(.horizontal, 12)
                    .navigationTitle("Zum Tag springen")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .topBarTrailing) { SchliessenKnopf { kalender = false } } }
            }
            .presentationDetents([.medium, .large])
            .onChange(of: tag) { _, t in
                kalender = false
                Task { try? await Task.sleep(for: .milliseconds(300)); zumTag(t) }
            }
        }.blattGrund() }
    }

    private func pfeil(_ symbol: String, _ text: String, id: String, aus: Bool, _ tun: @escaping () -> String?) -> some View {
        Button { if let i = tun() { springen(i) } } label: {
            Image(systemName: symbol)
                .font(.system(size: 19, weight: .regular))
                .foregroundStyle(Farbe.text)
                .frame(width: 52, height: 48)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(aus)
        .opacity(aus ? 0.3 : 1)
        .accessibilityLabel(text)
        .accessibilityIdentifier(id)
    }
}

extension EnvironmentValues {
    /// Chat-Info › Suchen startet die Suche im Chat (statt eigener Seite), gesetzt von GespraechAnsicht
    @Entry var chatSucheStarten: (() -> Void)? = nil
}

/// Weiche Kante oben im Chat (Ferdinand 20.12.2026, IMG_3566/3567): Unschärfe + leichter heller Schleier vom oberen Rand bis
/// knapp unter den Kopf, nach unten weich auslaufend. Gehört zum Verlauf selbst, darum schon beim Hereinschieben des Chats da
/// (Apples Scroll-Kante setzt die Kopfleiste erst nach dem Übergang). Nimmt keine Tipps an.
struct KopfSchleier: View {
    var auslauf: CGFloat = 44

    var body: some View {
        GeometryReader { p in
            let oben = p.safeAreaInsets.top
            Rectangle()
                .fill(.ultraThinMaterial)
                .overlay(Color(.systemBackground).opacity(0.22))
                .mask(LinearGradient(stops: [.init(color: .black, location: 0),
                                             .init(color: .black, location: oben / (oben + auslauf) * 0.75),
                                             .init(color: .clear, location: 1)],
                                     startPoint: .top, endPoint: .bottom))
                .frame(height: oben + auslauf)
                .offset(y: -oben)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
