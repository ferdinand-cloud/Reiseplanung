import SwiftUI
import UIKit
import YovamoKern

// Nachricht gedrückt halten wie WhatsApp (Ferdinand 14.12.2026, Bilder IMG_3473–3475): die Nachricht hebt sich ab,
// darüber eine EIGENE Glas-Kapsel mit den Standardreaktionen und „+“, darunter das Menü (Inhalt wie chMsgMenu:
// Datum, Antworten, Kopieren, Weiterleiten, Fixieren, Info, Melden, Löschen – Löschen startet die Auswahl, ChatAuswahl.swift). „+“ öffnet einen Bereich von
// unten mit Suche, Standardreaktionen (Bearbeiten), Häufig verwendet und allen Emojis nach Kategorien.

/// Gehaltene Nachricht mit ihrer Lage auf dem Bildschirm
struct GehalteneNachricht: Identifiable {
    let nachricht: ChatNachricht
    let rahmen: CGRect
    var id: String { nachricht.id }
}

extension EnvironmentValues {
    /// Halten einer Nachricht melden (GespraechAnsicht zeigt dann die Halten-Ebene)
    @Entry var nachrichtHalten: ((ChatNachricht, CGRect) -> Void)? = nil
}

/// Lage einer Zeile ohne Neuzeichnen beim Scrollen merken (kein @Observable: Änderungen lösen nichts aus)
final class RahmenSpeicher {
    var rahmen: CGRect = .zero
    var cid = "", id = ""
}

/// Rahmen der gerade aufgebauten Nachrichten (schwach gehalten): der Tastatur-Folger misst daran, wo eine Nachricht WIRKLICH steht,
/// statt es aus den geschätzten Höhen des LazyVStack zu rechnen (ChatTastaturFolgen.swift)
@MainActor
enum NachrichtRahmen {
    private static let alle = NSHashTable<RahmenSpeicher>.weakObjects()

    static func dazu(_ r: RahmenSpeicher, cid: String, id: String) {
        r.cid = cid
        r.id = id
        alle.add(r)
    }

    static func im(_ cid: String) -> [RahmenSpeicher] {
        alle.allObjects.filter { $0.cid == cid && $0.rahmen.height > 0 }
    }
}

// MARK: - Standardreaktionen und Häufig verwendet (auf dem Gerät)

@Observable
final class Reaktionswahl {
    static let shared = Reaktionswahl()
    static let vorgabe = ["❤️", "😂", "😮", "😢", "😡", "👍"]

    private(set) var standard: [String]
    private(set) var haeufig: [String: Int]

    private init() {
        let d = UserDefaults.standard
        standard = (d.stringArray(forKey: "rp-rx-std")).flatMap { $0.count == 6 ? $0 : nil } ?? Self.vorgabe
        haeufig = (d.dictionary(forKey: "rp-rx-oft") as? [String: Int]) ?? [:]
    }

    /// meistgenutzte zuerst, höchstens 14 (zwei Reihen)
    var haeufigListe: [String] {
        haeufig.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.prefix(14).map(\.key)
    }

    func benutzt(_ e: String) {
        haeufig[e, default: 0] += 1
        UserDefaults.standard.set(haeufig, forKey: "rp-rx-oft")
    }

    func ersetzen(an i: Int, durch e: String) {
        guard standard.indices.contains(i) else { return }
        if let alt = standard.firstIndex(of: e) { standard.swapAt(alt, i) } else { standard[i] = e }
        UserDefaults.standard.set(standard, forKey: "rp-rx-std")
    }
}

// MARK: - Halten-Ebene

struct HaltenEbene<Kopie: View>: View {
    let gehalten: GehalteneNachricht
    let eigen: Bool
    let eigeneReaktion: String?
    let punkte: [HaltenPunkt]
    /// für alle gelöschte Nachricht: keine Reaktionen, nur „Löschen“
    var mitReaktionen = true
    let reagieren: (String) -> Void
    let schliessen: () -> Void
    @ViewBuilder let kopie: () -> Kopie

    @State private var da = false
    @State private var auswahl = false
    @State private var wahl = Reaktionswahl.shared

    private static var leisteHoehe: CGFloat { 52 }
    private static var abstand: CGFloat { 8 }
    private static var zeileHoehe: CGFloat { 46 }

    var body: some View {
        GeometryReader { geo in
            let ursprung = geo.frame(in: .global).origin
            let r = gehalten.rahmen.offsetBy(dx: -ursprung.x, dy: -ursprung.y)
            let menueH = 34 + CGFloat(punkte.count) * Self.zeileHoehe
            let oben: CGFloat = 8, unten = geo.size.height - 8
            let ueber = Self.leisteHoehe + Self.abstand, unter = Self.abstand + menueH
            // Lage: wo die Nachricht war, aber so verschoben, dass Leiste und Menü auf den Bildschirm passen
            let y = min(max(r.minY, oben + ueber), max(oben + ueber, unten - unter - r.height))
            let h = max(40, min(r.height, unten - unter - y))
            ZStack(alignment: .topLeading) {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .overlay(Color.black.opacity(0.12))
                    .opacity(da ? 1 : 0)
                    .ignoresSafeArea()
                    .onTapGesture { zu() }
                    .accessibilityLabel("Schließen")
                    .accessibilityAddTraits(.isButton)
                VStack(alignment: eigen ? .trailing : .leading, spacing: Self.abstand) {
                    leiste
                        .opacity(mitReaktionen ? 1 : 0)
                        .allowsHitTesting(mitReaktionen)
                        .padding(.horizontal, 10)
                        .scaleEffect(da ? 1 : 0.6, anchor: eigen ? .bottomTrailing : .bottomLeading)
                        .opacity(da ? 1 : 0)
                    kopie()
                        .frame(width: r.width, height: h, alignment: .top)
                        .clipped()
                        .allowsHitTesting(false)
                        .scaleEffect(da ? 1.02 : 1)
                    menue
                        .padding(.horizontal, 12)
                        .scaleEffect(da ? 1 : 0.6, anchor: eigen ? .topTrailing : .topLeading)
                        .opacity(da ? 1 : 0)
                }
                .frame(width: r.width, alignment: eigen ? .trailing : .leading)
                // Leiste und Menü haben feste Höhen (daraus rechnet die Lage oben): sehr große Schrift begrenzen, sonst abgeschnitten
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                // gleitet von ihrer Stelle dorthin (unten gehaltene nach oben) und beim Schließen zurück (wie WhatsApp)
                .offset(x: r.minX, y: (da ? y : r.minY) - ueber)
            }
        }
        // VoiceOver: nur das Menü vorlesen, nicht den Verlauf dahinter; Zwei-Finger-Zickzack schließt
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { zu() }
        .onAppear { withAnimation(.spring(duration: 0.35, bounce: 0.2)) { da = true } }
        .sensoryFeedback(.impact(weight: .medium), trigger: da) { _, n in n }
        .sheet(isPresented: $auswahl) {
            EmojiWahl(gewaehlt: eigeneReaktion) { e in
                auswahl = false
                reagierenUndZu(e)
            }
            .presentationDetents([.medium, .large])
            .blattGrund()
            .presentationDragIndicator(.visible)
        }
    }

    /// Eigene Kapsel mit den Standardreaktionen und „+“ (wie WhatsApp, in Glas)
    private var leiste: some View {
        HStack(spacing: 2) {
            ForEach(wahl.standard, id: \.self) { e in
                Text(e)
                    .font(.system(size: 30))
                    .frame(width: 44, height: 44)
                    .background {
                        if eigeneReaktion == e { Circle().fill(Farbe.feld) }
                    }
                    .contentShape(.circle)
                    .onTapGesture { reagierenUndZu(e) }
                    .accessibilityLabel(eigeneReaktion == e ? "\(e), gewählt" : e)
                    .accessibilityAddTraits(.isButton)
            }
            Image(systemName: "plus")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(Farbe.leise)
                .frame(width: 38, height: 38)
                .background(Farbe.feld, in: .circle)
                .padding(.leading, 4)
                .contentShape(.circle)
                .onTapGesture { auswahl = true }
                .accessibilityLabel("Mit anderem Emoji reagieren")
                .accessibilityAddTraits(.isButton)
        }
        .padding(.horizontal, 6)
        .frame(height: Self.leisteHoehe)
        .glassEffect(.regular, in: .capsule)
    }

    /// Menü wie chMsgMenu, in Glas: Datum oben, Befehle mit Symbol rechts (Apple-Menü)
    private var menue: some View {
        VStack(spacing: 0) {
            Text(NachrichtZeile.menueDatum(gehalten.nachricht.at))
                .font(.footnote)
                .foregroundStyle(Farbe.leise)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .frame(height: 34)
            ForEach(punkte) { p in
                Divider().padding(.leading, 16)
                HStack {
                    Text(p.titel)
                    Spacer()
                    Image(systemName: p.symbol).font(.system(size: 17, weight: .regular))
                }
                .foregroundStyle(p.rot ? Farbe.loeschen : Farbe.text)
                .padding(.horizontal, 16)
                .frame(height: Self.zeileHoehe)
                .contentShape(.rect)
                .onTapGesture {
                    let tun = p.tun
                    // Löschen (19.12.2026): sofort zu, die angehobene Kopie gleitet NICHT zurück (sonst „fliegt“ die
                    // Nachricht von oben auf ihren Platz, Fehlerprotokoll 19.12.); danach beginnt die Auswahl
                    if p.sofort { schliessen(); tun() } else { zu(danach: tun) }
                }
                // eine Zeile = ein Element (sonst las VoiceOver Text und Symbol einzeln vor)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(p.titel)
                .accessibilityAddTraits(.isButton)
            }
        }
        .frame(width: 250)
        .glassEffect(.regular, in: .rect(cornerRadius: 22))
    }

    private func reagierenUndZu(_ e: String) {
        wahl.benutzt(e)
        reagieren(e)
        zu()
    }

    private func zu(danach: (() -> Void)? = nil) {
        withAnimation(.smooth(duration: 0.2)) { da = false } completion: {
            schliessen()
            danach?()
        }
    }
}

/// Ein Menüpunkt der Halten-Ebene
struct HaltenPunkt: Identifiable {
    let titel: String
    let symbol: String
    var rot = false
    /// Ebene ohne Ausblenden schließen (Löschen)
    var sofort = false
    let tun: () -> Void
    var id: String { titel }

    /// Inhalt wie das bisherige Menü (chMsgMenu): Antworten · Kopieren · Weiterleiten · Fixieren · Info · Löschen · Melden
    static func fuer(_ m: ChatNachricht, eigen: Bool, kannSchreiben: Bool, fixiert: Bool,
                     aktion: @escaping (NachrichtAktion) -> Void) -> [HaltenPunkt] {
        var p: [HaltenPunkt] = []
        if m.geloescht { return [.init(titel: "Löschen", symbol: "trash", rot: true, sofort: true) { aktion(.verbergen) }] }
        let normal = m.system == nil
        if kannSchreiben && normal { p.append(.init(titel: "Antworten", symbol: "arrowshape.turn.up.left") { aktion(.antworten) }) }
        if !m.text.isEmpty { p.append(.init(titel: "Kopieren", symbol: "doc.on.doc") { UIPasteboard.general.string = m.text }) }
        // Einmal-Fotos lassen sich nicht weiterleiten (wie WhatsApp)
        if normal && m.einmal == nil { p.append(.init(titel: "Weiterleiten", symbol: "paperplane") { aktion(.weiterleiten) }) }
        if kannSchreiben && normal {
            p.append(.init(titel: fixiert ? "Fixierung lösen" : "Fixieren", symbol: fixiert ? "pin.slash" : "pin") { aktion(.fixieren) })
        }
        if eigen && normal { p.append(.init(titel: "Info", symbol: "info.circle") { aktion(.info) }) }
        // Reihenfolge wie chMsgMenu: Melden vor „Für dich löschen“ (Löschen ganz unten)
        if !eigen && normal { p.append(.init(titel: "Melden", symbol: "flag", rot: true) { aktion(.melden) }) }
        // „Löschen“ wie WhatsApp/Web (19.12.2026): startet die Auswahl, die Rückfrage kommt über den Papierkorb
        if normal { p.append(.init(titel: "Löschen", symbol: "trash", rot: true, sofort: true) { aktion(.verbergen) }) }
        return p
    }
}

// MARK: - Alle Emojis

/// Bereich von unten: Suche · Standardreaktionen (Bearbeiten) · Häufig verwendet · alle Emojis nach Kategorien,
/// unten eine Leiste zum Springen zwischen den Kategorien
struct EmojiWahl: View {
    let gewaehlt: String?
    let waehlen: (String) -> Void
    @State private var suche = ""
    @State private var wahl = Reaktionswahl.shared
    /// Bearbeiten: gewählter Platz der Standardreaktionen, der durch das nächste angetippte Emoji ersetzt wird
    @State private var bearbeiten = false
    @State private var platz: Int?
    @FocusState private var fokus: Bool

    private let spalten = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Farbe.leise)
                TextField("Suchen", text: $suche)
                    .focused($fokus)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                if !suche.isEmpty {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Farbe.leise)
                        .onTapGesture { suche = "" }
                        .accessibilityLabel("Suche leeren")
                        .accessibilityAddTraits(.isButton)
                }
            }
            .suchfeldKapsel()
            .padding(.horizontal, 16)
            .padding(.top, 18)
            .padding(.bottom, 8)
            ScrollViewReader { leser in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 6, pinnedViews: []) {
                        if !suche.trimmingCharacters(in: .whitespaces).isEmpty {
                            let t = EmojiKatalog.suchen(suche)
                            if t.isEmpty {
                                Text("Keine Treffer").foregroundStyle(Farbe.leise).frame(maxWidth: .infinity).padding(.top, 30)
                            }
                            raster(t)
                        } else {
                            HStack {
                                kopf("Standardreaktionen")
                                Spacer()
                                Text(bearbeiten ? "Fertig" : "Bearbeiten")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(Farbe.akzent)
                                    .onTapGesture { bearbeiten.toggle(); platz = bearbeiten ? 0 : nil }
                                    .accessibilityAddTraits(.isButton)
                            }
                            .padding(.trailing, 16)
                            if bearbeiten {
                                Text("Platz antippen, dann ein Emoji darunter wählen")
                                    .font(.footnote).foregroundStyle(Farbe.leise).padding(.horizontal, 16)
                            }
                            LazyVGrid(columns: spalten, spacing: 4) {
                                ForEach(Array(wahl.standard.enumerated()), id: \.offset) { i, e in
                                    zelle(e, markiert: bearbeiten ? platz == i : gewaehlt == e) {
                                        if bearbeiten { platz = i } else { waehlen(e) }
                                    }
                                }
                            }
                            .padding(.horizontal, 12)
                            let oft = wahl.haeufigListe
                            if !oft.isEmpty {
                                kopf("Häufig verwendet").id("haeufig")
                                raster(oft)
                            }
                            ForEach(EmojiKatalog.kategorien) { k in
                                kopf(k.titel).id(k.id)
                                raster(k.emojis)
                            }
                        }
                    }
                    .padding(.bottom, 12)
                }
                .scrollGrundAus()
                .scrollDismissesKeyboard(.immediately)
                if suche.isEmpty {
                    HStack(spacing: 0) {
                        if !wahl.haeufigListe.isEmpty {
                            sprung("clock", "Häufig verwendet") { withAnimation { leser.scrollTo("haeufig", anchor: .top) } }
                        }
                        ForEach(EmojiKatalog.kategorien) { k in
                            sprung(k.symbol, k.titel) { withAnimation { leser.scrollTo(k.id, anchor: .top) } }
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(.bar)
                }
            }
        }
    }

    private func kopf(_ t: String) -> some View {
        Text(t.uppercased())
            .font(.footnote.weight(.medium))
            .foregroundStyle(Farbe.leise)
            .padding(.horizontal, 16)
            .padding(.top, 14)
    }

    private func raster(_ liste: [String]) -> some View {
        LazyVGrid(columns: spalten, spacing: 4) {
            ForEach(liste, id: \.self) { e in
                zelle(e, markiert: !bearbeiten && gewaehlt == e) {
                    if bearbeiten, let i = platz {
                        withAnimation(.snappy) { wahl.ersetzen(an: i, durch: e) }
                        platz = min(i + 1, wahl.standard.count - 1)
                    } else {
                        waehlen(e)
                    }
                }
            }
        }
        .padding(.horizontal, 12)
    }

    private func zelle(_ e: String, markiert: Bool, tun: @escaping () -> Void) -> some View {
        Text(e)
            .font(.system(size: 32))
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background {
                if markiert { RoundedRectangle(cornerRadius: 12).fill(Farbe.feld) }
            }
            .contentShape(.rect)
            .onTapGesture(perform: tun)
            .accessibilityLabel(e)
            .accessibilityAddTraits(.isButton)
    }

    private func sprung(_ symbol: String, _ titel: String, tun: @escaping () -> Void) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 17, weight: .regular))
            .foregroundStyle(Farbe.leise)
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .contentShape(.rect)
            .onTapGesture(perform: tun)
            .accessibilityLabel(titel)
            .accessibilityAddTraits(.isButton)
    }
}
