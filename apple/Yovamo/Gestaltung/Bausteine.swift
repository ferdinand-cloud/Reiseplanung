import SwiftUI

// GEMEINSAME BAUSTEINE der iPhone-App (Haupt-Thread, 13.12.2026). Jeder Bereich nutzt diese, keine eigenen Varianten bauen.
// Ferdinand 13.12. 18:49: Glas, Farben und Tempo wie Apple es vorsieht (iOS-26-Liquid-Glass, Systemfarben, Apples Federn),
// flüssig wie bei Apple. Aufbau, Seiten, Menüs, Abläufe und Gesten bleiben wie in der Web-App (docs/BEWEGUNG.md Abläufe).
//
// Zuordnung Web → iPhone:
//  • Bereich von unten (Griff, Titel mittig, × rechts, zwei feste Höhen, nach unten wegwischen) → `.sheet` + `.bereich()` + `BereichKopf`
//  • Hauptaktion unten volle Breite                    → `HauptAktion`
//  • Pop-up-Menü am Knopf („Ruhige Glasliste“)          → SwiftUI `Menu` (Apples Glasliste), nie eigene Liste
//  • Rückfrage (Löschen, Verlassen …)                  → `.confirmationDialog` (Apples Glas), Löschen mit role: .destructive
//  • Vollbildseite mit Zurückwischen von links         → in einen NavigationStack schieben (NavigationLink/.navigationDestination),
//                                                       nie .fullScreenCover für Seiten, die zurückführen
//  • Runde Glasknöpfe (Karte, Kopfzeilen)              → `RundKnopf`; Kapseln (Reise ⌄, Tag ⌄) → `.glasKapsel()`
//  • Feine Liniensymbole (Web 1,0–1,25 px)              → `Image(systemName:).fein(groesse)`; gewählt = „.fill“-Variante
//  • Bewegung                                          → `Bewegung.*` (Apples Federn), keine eigenen Kurven/Dauern

/// Apples Federn statt Web-Tempo (Ferdinand 13.12.)
enum Bewegung {
    /// Bereiche, Seiten, Einrasten, Zurückfedern (Web: Apple-Kurve)
    static let bereich = Animation.smooth
    /// Größe: Knöpfe, Ploppen (Web: Feder)
    static let ploppen = Animation.bouncy(duration: 0.3)
    /// Einblenden, Schieben (Web: Ruhig)
    static let ruhig = Animation.easeOut(duration: 0.3)
}

/// Höhen eines Bereichs (halbhoch, hoch), wahlweise mit gemerkter Auswahl.
/// Die gewählte Stufe geht als `bereichGanzHoch`/`bereichStufe` an den Inhalt (Ortskarte: erst hoch scrollen, Ferdinand 18.12.2026).
private struct BereichHoehen: ViewModifier {
    let nurHoch: Bool
    let klein: CGFloat?
    let hoehe: Binding<PresentationDetent>?
    /// ohne Auswahl von außen öffnet der Bereich halbhoch (auch mit kleiner Raststufe, sonst nähme SwiftUI die kleinste)
    @State private var eigeneHoehe: PresentationDetent

    init(nurHoch: Bool, klein: CGFloat?, hoehe: Binding<PresentationDetent>?) {
        self.nurHoch = nurHoch
        self.klein = klein
        self.hoehe = hoehe
        _eigeneHoehe = State(initialValue: nurHoch ? .large : .medium)
    }

    private var stufen: Set<PresentationDetent> {
        var h: Set<PresentationDetent> = nurHoch ? [.large] : [.medium, .large]
        if let klein { h.insert(.height(klein)) }
        return h
    }

    func body(content: Content) -> some View {
        let auswahl = hoehe ?? $eigeneHoehe
        content
            .environment(\.bereichGanzHoch, auswahl.wrappedValue == .large)
            .environment(\.bereichStufe, nurHoch ? nil : auswahl)
            .presentationDetents(stufen, selection: auswahl)
    }
}

extension EnvironmentValues {
    /// Bereich von unten steht in der hohen Stufe (außerhalb eines Bereichs immer wahr)
    @Entry var bereichGanzHoch: Bool = true
    /// gewählte Stufe des umgebenden Bereichs (nil = nur eine Stufe)
    @Entry var bereichStufe: Binding<PresentationDetent>? = nil
}

/// Inhalt scrollt erst in der hohen Stufe (Ferdinand 18.12.2026, wie Apple Karten): klein/halbhoch zieht jedes Wischen
/// den Bereich hoch oder runter. Ist er hoch und oben am Anfang, holt ein Zug nach unten ihn wieder halbhoch –
/// auch wo SwiftUI die Scrollfläche nicht selbst erkennt (Ortskarte mit Wischen zwischen Stopps = TabView `.page`).
private struct ErstHochScrollen: ViewModifier {
    @Environment(\.bereichGanzHoch) private var hoch
    @Environment(\.bereichStufe) private var stufe

    func body(content: Content) -> some View {
        content
            .scrollDisabled(!hoch)
            .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.y + $0.contentInsets.top }) { _, y in
                guard hoch, y < -60, let stufe, stufe.wrappedValue == .large else { return }
                withAnimation(Bewegung.bereich) { stufe.wrappedValue = .medium }
            }
    }
}

extension View {
    /// Bereich von unten wie im Web: zwei feste Höhen (halbhoch, hoch), Griff, nach unten wegwischen.
    /// `karteFrei`: halbhoch bleibt die Karte dahinter bedienbar und klar (Kartenansicht: Suche · Gemerkt · Plan),
    /// sonst wird dahinter abgedunkelt (Web BEWEGUNG 2 Nr. 2).
    /// `hoehe`: gewählte Höhe von außen halten (Web RETW: nach einer Ortskarte kommt der Bereich in derselben Höhe zurück)
    /// `klein`: zusätzliche kleine Raststufe (Web Ortskarte `cardMini`: nur Kopf und Knopfleiste, weiter ziehen schließt)
    func bereich(karteFrei: Bool = false, nurHoch: Bool = false, klein: CGFloat? = nil, hoehe: Binding<PresentationDetent>? = nil) -> some View {
        self
            .modifier(BereichHoehen(nurHoch: nurHoch, klein: klein, hoehe: hoehe))
            .presentationDragIndicator(.visible)
            .presentationBackgroundInteraction(karteFrei ? .enabled(upThrough: .medium) : .disabled)
            // Wischen im Inhalt ändert erst die Höhe, gescrollt wird in der hohen Stufe (Apples Standard, wie Apple Karten;
            // Ferdinand 18.12.2026 – vorher `.scrolls`: halbhoch scrollte der Inhalt, die hohe Stufe ging kaum auf)
            .presentationContentInteraction(.resizes)
            .modifier(BlattObenMelden(aktiv: karteFrei))
    }

    /// Scrollfläche in einem Bereich von unten: scrollt erst in der hohen Stufe (siehe `ErstHochScrollen`)
    func scrolltErstHoch() -> some View { modifier(ErstHochScrollen()) }

    /// Oberkante eines Bereichs über der Karte melden, damit die Kartenknöpfe mitfahren (Web: Kartenknöpfe folgen der Ortskarte)
    func blattObenMelden() -> some View { modifier(BlattObenMelden(aktiv: true)) }

    /// Glaskapsel wie die Kopf-Kapseln der Web-Karte (Reise ⌄, Tag ⌄)
    func glasKapsel(hoehe: CGFloat = 40) -> some View {
        self
            .padding(.horizontal, 14)
            .frame(height: hoehe)
            .glassEffect(.regular.interactive(), in: Capsule())
    }
}

/// Kopf eines Bereichs von unten: Titel mittig, × rechts (Web-Regel 08.12.: × immer rechts), optional links ein Knopf
struct BereichKopf<Links: View>: View {
    let titel: String
    var untertitel: String?
    @ViewBuilder var links: () -> Links
    @Environment(\.dismiss) private var schliessen

    var body: some View {
        ZStack {
            VStack(spacing: 1) {
                Text(titel)
                    .font(.headline)
                    .foregroundStyle(Farbe.text)
                    .lineLimit(1)
                if let untertitel {
                    Text(untertitel)
                        .font(.footnote)
                        .foregroundStyle(Farbe.leise)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 56)
            HStack {
                links()
                Spacer()
                SchliessenKnopf { schliessen() }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 14)
        .padding(.bottom, 8)
    }
}

extension BereichKopf where Links == EmptyView {
    init(titel: String, untertitel: String? = nil) {
        self.init(titel: titel, untertitel: untertitel, links: { EmptyView() })
    }
}

/// × eines Bereichs (rechts im Kopf): runder Glasknopf mit dunklem × wie Web (`.sh-x`, grauer Kreis) und Apples eigene Blätter –
/// nicht in Akzentblau (Abgleich 16.12.2026: `.buttonStyle(.glass)` färbte das × mit der App-Farbe blau).
struct SchliessenKnopf: View {
    let aktion: () -> Void
    var body: some View {
        Button(role: .close, action: aktion) {
            Image(systemName: "xmark")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Farbe.text)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .tint(Farbe.text)
        .accessibilityLabel("Schließen")
    }
}

/// Hauptaktion unten in voller Breite (eine je Bereich, Akzentfarbe)
struct HauptAktion: View {
    let titel: String
    var symbol: String?
    var rolle: ButtonRole?
    let aktion: () -> Void

    var body: some View {
        Button(role: rolle, action: aktion) {
            Label {
                Text(titel)
            } icon: {
                if let symbol { Image(systemName: symbol) }
            }
            .font(.body.weight(.semibold))
            .frame(maxWidth: .infinity)
            .frame(height: 30)
        }
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .tint(rolle == .destructive ? Farbe.loeschen : Farbe.akzent)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }
}

extension View {
    /// Hauptaktion unten über die volle Breite (Prüfliste Punkt 2). Der Inhalt läuft darunter weiter, aber ein
    /// weicher Grund dahinter sorgt dafür, dass der Knopf nie auf Text liegt (Mac-Prüfer 13.12.: „verdeckt Ort anheften“).
    func hauptAktionUnten<K: View>(@ViewBuilder _ knopf: () -> K) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            knopf()
                .padding(.top, 14)
                .background {
                    LinearGradient(stops: [.init(color: Farbe.grund.opacity(0), location: 0),
                                           .init(color: Farbe.grund, location: 0.35)],
                                   startPoint: .top, endPoint: .bottom)
                        .ignoresSafeArea(edges: .bottom)
                }
        }
    }
}

/// Runder Glasknopf (Kartenknöpfe, Kopfzeilen), 44 pt Tippfläche
struct RundKnopf: View {
    let symbol: String
    let beschriftung: String
    var groesse: CGFloat = 44
    var aktiv = false
    let aktion: () -> Void

    var body: some View {
        // Glas um den ganzen Knopf (nicht nur ums Etikett) und Trefferfläche = Kreis: sonst zählte als Knopf nur das Symbol
        // (Bedienhilfe-Rahmen 17 × 18 pt) und der Tipp kam im Ablauf-Test nicht an (16.12.)
        Button(action: aktion) {
            Image(systemName: symbol)
                .fein(17)
                .foregroundStyle(aktiv ? Farbe.akzent : Farbe.text)
                .frame(width: groesse, height: groesse)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: Circle())
        .accessibilityLabel(beschriftung)
    }
}

extension Image {
    /// Feines Liniensymbol (Web-Regel „Symbole filigran“ 08.12.)
    func fein(_ groesse: CGFloat) -> some View {
        font(.system(size: groesse, weight: .light))
    }
}

/// Bausteine auf einer Seite, für den Bildvergleich (Vorschau „bausteine“)
struct BausteineVorschau: View {
    @State private var offen = false
    @State private var frage = false

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                LinearGradient(colors: [Color(hex: 0xE9EEF2), Color(hex: 0xDCE6EA)], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                VStack(spacing: 18) {
                    HStack {
                        Text("New York").font(.system(size: 15.5, weight: .semibold)).glasKapsel()
                        Spacer()
                        RundKnopf(symbol: "square.3.layers.3d", beschriftung: "Kartenebenen") {}
                        RundKnopf(symbol: "location", beschriftung: "Standort", aktiv: true) {}
                    }
                    Menu {
                        Button("Planer", systemImage: "calendar") {}
                        Button("Einstellungen", systemImage: "gearshape") {}
                        Button("Löschen", systemImage: "trash", role: .destructive) { frage = true }
                    } label: {
                        Label("Menü (Glasliste)", systemImage: "ellipsis").glasKapsel()
                    }
                    Button("Bereich von unten") { offen = true }.glasKapsel()
                    Spacer()
                }
                .padding(16)
            }
            .confirmationDialog("Reise löschen?", isPresented: $frage, titleVisibility: .visible) {
                Button("Löschen", role: .destructive) {}
            }
            .sheet(isPresented: $offen) {
                VStack(spacing: 0) {
                    BereichKopf(titel: "Tag wählen", untertitel: "New York")
                    List(1..<6) { i in Text("Tag \(i)") }
                        .listStyle(.plain)
                    HauptAktion(titel: "Ort hinzufügen", symbol: "plus") {}
                }
                .bereich()
            }
            .onAppear { offen = true }
        }
    }
}

/// Oberkanten der offenen Bereiche über der Karte (global, Bildschirm-Punkte). Die Kartenseite schiebt ihre runden Knöpfe
/// (Ebenen, Standort) darüber, wie Web `.kv-btns` über der Ortskarte; bei hohem Bereich blendet sie sie aus.
@MainActor @Observable final class BlattOben {
    static let shared = BlattOben()
    private var werte: [UUID: CGFloat] = [:]
    /// oberste Kante aller offenen Bereiche, nil = keiner offen
    private(set) var y: CGFloat?
    func setzen(_ id: UUID, _ wert: CGFloat?) {
        werte[id] = wert
        let neu = werte.values.min()
        if neu != y { y = neu }
    }
}

private struct BlattObenMelden: ViewModifier {
    let aktiv: Bool
    @State private var id = UUID()
    func body(content: Content) -> some View {
        if aktiv {
            content
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { BlattOben.shared.setzen(id, $0) }
                .onDisappear { BlattOben.shared.setzen(id, nil) }
        } else {
            content
        }
    }
}
