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

/// Gewählte Stufe eines Bereichs als fester Bezug (Klasse): steht so in der Umgebung, ohne dass sich der Wert der
/// Umgebung bei jedem Neuzeichnen ändert (eine `Binding` dort galt jedes Mal als neu → Ortskarte rechnete beim Ziehen
/// in jedem Bild neu, Ferdinand 19.12.2026 „hakelig“). Nur wer `wert` liest, rechnet bei einem Stufenwechsel neu.
@MainActor @Observable final class BereichStufe {
    var wert: PresentationDetent
    init(_ wert: PresentationDetent) { self.wert = wert }
}

/// Höhen eines Bereichs (halbhoch, hoch), wahlweise mit gemerkter Auswahl.
/// Nur mit `stufeMelden` geht die gewählte Stufe an den Inhalt (Ortskarte: erst hoch scrollen, Ferdinand 18.12.2026);
/// alle anderen Bereiche bleiben ohne Auswahl, damit beim Ziehen und Einrasten nichts im Inhalt neu rechnet.
private struct BereichHoehen: ViewModifier {
    let nurHoch: Bool
    var nurMittel = false
    let klein: CGFloat?
    let hoehe: Binding<PresentationDetent>?
    let stufeMelden: Bool
    /// gewählte Stufe von außen als feste Klasse (Kartenbereich): ein Stufenwechsel rechnet nur diesen Modifier neu,
    /// nicht den Besitzer und nicht den Inhalt (Ferdinand 20.12.2026, Einrasten hakelig)
    let stufe: BereichStufe?
    /// ohne Auswahl von außen öffnet der Bereich halbhoch (auch mit kleiner Raststufe, sonst nähme SwiftUI die kleinste)
    @State private var eigene = BereichStufe(.medium)

    private var stufen: Set<PresentationDetent> {
        if nurMittel { return [.medium] }
        var h: Set<PresentationDetent> = nurHoch ? [.large] : [.medium, .large]
        if let klein { h.insert(.height(klein)) }
        return h
    }

    func body(content: Content) -> some View {
        let h = stufen
        if let stufe {
            let _ = stufe.wert   // Stufenwechsel von außen (Bereich kommt hoch zurück) erreicht so die Auswahl
            content
                .environment(\.imBereich, !nurHoch && !nurMittel)
                .presentationDetents(h, selection: Binding(get: { stufe.wert }, set: { stufe.wert = $0 }))
        } else if let hoehe {
            content
                .environment(\.imBereich, !nurHoch && !nurMittel)
                .presentationDetents(h, selection: hoehe)
        } else if !nurHoch && (stufeMelden || klein != nil) {
            let e = eigene
            let _ = e.wert   // Stufenwechsel von innen (Ortskarte oben nach unten gezogen) erreicht so die Auswahl
            content
                .environment(\.imBereich, true)
                .environment(\.bereichStufe, stufeMelden ? e : nil)
                .presentationDetents(h, selection: Binding(get: { e.wert }, set: { e.wert = $0 }))
        } else {
            content
                .environment(\.imBereich, !nurHoch && !nurMittel)
                .presentationDetents(h)
        }
    }
}

extension EnvironmentValues {
    /// liegt in einem Bereich von unten mit mehreren Höhen (fester Wert, ändert sich beim Ziehen nie)
    @Entry var imBereich: Bool = false
    /// × steht schon im Kopf des umgebenden Bereichs (Suche · Gemerkt · Plan über der Karte, Ferdinand 20.12.2026):
    /// der Inhalt zeigt dann kein eigenes ×
    @Entry var xImKopf: Bool = false
    /// liegt in einem Bereich von unten (jede Höhe): dort blendet `ohneLeiste()` die Leiste darunter nicht aus
    @Entry var imBlatt: Bool = false
    /// gewählte Stufe des umgebenden Bereichs, nur bei `.bereich(stufeMelden: true)`
    @Entry var bereichStufe: BereichStufe? = nil
}

/// Inhalt scrollt erst in der hohen Stufe (Ferdinand 18.12.2026, wie Apple Karten): klein/halbhoch zieht jedes Wischen
/// den Bereich hoch oder runter. Ist er hoch und oben am Anfang, holt ein Zug nach unten ihn wieder halbhoch –
/// auch wo SwiftUI die Scrollfläche nicht selbst erkennt (Ortskarte mit Wischen zwischen Stopps = TabView `.page`).
/// Ferdinand 19.12.2026 „hakelig“: erst nach dem Loslassen auf halbhoch wechseln, nie mitten im Zug (sonst zogen
/// Finger, Zurückfedern des Inhalts und Bereich gegeneinander).
private struct ErstHochScrollen: ViewModifier {
    @Environment(\.bereichStufe) private var stufe
    @State private var ueberzogen = false
    /// Finger liegt auf dem Inhalt: nur ein Zug mit dem Finger holt halbhoch, nicht das Nachschwingen nach einem
    /// zügigen Zurückscrollen (BEWEGUNG 2 Nr. 21: „ein Zug nach unten“, Rückfrage Mac-Prüflauf 19.12.2026)
    @State private var finger = false

    func body(content: Content) -> some View {
        let hoch = stufe.map { $0.wert == .large } ?? true
        content
            .scrollDisabled(!hoch)
            .onScrollGeometryChange(for: Bool.self, of: { $0.contentOffset.y + $0.contentInsets.top < -60 }) { _, weit in
                if weit && hoch && finger { ueberzogen = true }
            }
            .onScrollPhaseChange { alt, neu in
                finger = neu == .interacting
                if neu == .interacting { ueberzogen = false; return }
                guard alt == .interacting else { return }
                if ueberzogen, let stufe, stufe.wert == .large {
                    withAnimation(Bewegung.bereich) { stufe.wert = .medium }
                }
                ueberzogen = false
            }
    }
}

extension View {
    /// Bereich von unten wie im Web: zwei feste Höhen (halbhoch, hoch), Griff, nach unten wegwischen.
    /// `karteFrei`: halbhoch bleibt die Karte dahinter bedienbar und klar (Kartenansicht: Suche · Gemerkt · Plan),
    /// sonst wird dahinter abgedunkelt (Web BEWEGUNG 2 Nr. 2).
    /// `hoehe`: gewählte Höhe von außen halten (Web RETW: nach einer Ortskarte kommt der Bereich in derselben Höhe zurück)
    /// `klein`: zusätzliche kleine Raststufe (Web Ortskarte `cardMini`: nur Kopf und Knopfleiste, weiter ziehen schließt)
    /// `stufe`: wie `hoehe`, aber als feste Klasse (Stufenwechsel rechnet nur den Bereich, nicht den Besitzer neu)
    /// `stufeMelden`: gewählte Stufe an den Inhalt geben (nur Ortskarte, für `.scrolltErstHoch()`)
    /// `nurMittel`: nur EINE Höhe (halbhoch), der Inhalt scrollt darin (Kommentare am Foto, Ferdinand 21.12.2026 „keine zwei Größen“)
    func bereich(karteFrei: Bool = false, nurHoch: Bool = false, nurMittel: Bool = false, klein: CGFloat? = nil, hoehe: Binding<PresentationDetent>? = nil, stufeMelden: Bool = false, stufe: BereichStufe? = nil) -> some View {
        self
            .environment(\.imBlatt, true)
            .modifier(BereichHoehen(nurHoch: nurHoch, nurMittel: nurMittel, klein: klein, hoehe: hoehe, stufeMelden: stufeMelden, stufe: stufe))
            .presentationDragIndicator(.visible)
            .presentationBackgroundInteraction(karteFrei ? .enabled(upThrough: .medium) : .disabled)
            // Wischen im Inhalt ändert erst die Höhe, gescrollt wird in der hohen Stufe (Apples Standard, wie Apple Karten;
            // Ferdinand 18.12.2026 – vorher `.scrolls`: halbhoch scrollte der Inhalt, die hohe Stufe ging kaum auf).
            // Mit nur einer Höhe scrollt der Inhalt sofort.
            .presentationContentInteraction(nurMittel ? .scrolls : .resizes)
            .modifier(BlattObenMelden(aktiv: karteFrei))
            .modifier(BlattGrund(aktiv: true))
    }

    /// Grund eines Bereichs von unten im ÖPNV-Stil (für Blätter mit eigenen Höhen statt `.bereich()`), siehe `BlattGrund`
    func blattGrund() -> some View { modifier(BlattGrund(aktiv: true)) }

    /// Scrollfläche in einem Bereich von unten: scrollt erst in der hohen Stufe (siehe `ErstHochScrollen`; der Bereich braucht `stufeMelden`)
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

/// Einheitlicher Grund der Bereiche von unten im ÖPNV-Stil (Ferdinand 20.12.2026 „auf den ÖPNV-Stil vereinheitlichen“):
/// fester hellgrauer Apple-Grund (`systemGroupedBackground`) mit weißen Blöcken (`secondarySystemGroupedBackground`),
/// Trennlinien und grauen Abschnittsüberschriften – nicht Apples Glas, das iOS 26 halbhohen Blättern sonst gibt
/// (vorher sah „Freunde auf der Karte“ als `List` gläsern aus, „ÖPNV“ mit eigenem Grund fest grau).
/// `.scrollContentBackground(.visible)` gilt über die Umgebung für jede `List`/`Form` darin: sie zeichnet ihren
/// grauen Grund und weiße Zeilen wieder selbst. Ohne Ausnahme, auch über der Karte, Ortskarte und Chat-Plus
/// (Ferdinand 20.12.2026, Karte „Wirklich alles ÖPNV-Stil“). Nur Foto-/Story-Vollbild behalten ihren dunklen/klaren Grund.
/// Achtung: `.visible` trifft auch einfache `ScrollView`s – die brauchen `.scrollGrundAus()`/`.weicheKante()` (siehe dort).
///
/// Setzt außerdem die Akzentfarbe neu (Ferdinand 20.12.2026, Schalter in „Reise ankündigen“ schwarz statt blau):
/// ein Blatt erbt `.tint` vom Knopf, der es öffnet – Knöpfe im Reise-Menü und die Leiste tragen `.tint(Farbe.text)`,
/// dann wurden Schalter, Auswahl und Links im Blatt schwarz. Im Blatt gilt deshalb immer wieder `Farbe.akzent`.
struct BlattGrund: ViewModifier {
    /// Grundfarbe aller Bedienelemente in einem Bereich von unten (Schalter an = Akzent wie Web `.an-tgl.on`)
    static let tint = Farbe.akzent
    let aktiv: Bool
    func body(content: Content) -> some View {
        if aktiv {
            content
                .tint(Self.tint)
                .scrollContentBackground(.visible)
                .presentationBackground(Farbe.grund)
        } else {
            content
        }
    }
}

/// Scrollfläche ohne eigenen Grund (Ferdinand 20.12.2026, IMG_3581–3583: Kopf grau, Inhalt weiß, harte Kante):
/// `BlattGrund` schaltet für `List`/`Form` den Listen-Grund ein (`.scrollContentBackground(.visible)`). Das gilt über die
/// Umgebung auch für jede einfache `ScrollView` – sie malt dann einen eigenen weißen Grund über den grauen Blatt-Grund,
/// Kopf und Fußknopf außerhalb bleiben grau, die weißen Blöcke gehen auf Weiß unter (FALLEN 11).
/// Darum bekommt JEDE `ScrollView` der App `.scrollGrundAus()` (außerhalb von Blättern ohne Wirkung) oder `.weicheKante()`;
/// Test `BlattGrundTests` prüft das in den Quellen.
extension View {
    func scrollGrundAus() -> some View { scrollContentBackground(.hidden) }

    /// Scrollfläche unter dem Kopf eines Bereichs von unten (Ferdinand 20.12.2026, Wahl A „Ein Grund, weiche Kante“):
    /// Kopf und Inhalt liegen auf demselben grauen Grund, in Ruhe gibt es keine Kante. Sobald gescrollt ist, läuft der
    /// Inhalt unter dem Kopf über 22 pt weich in den Grund aus statt hart abgeschnitten zu werden (BEWEGUNG 6 Nr. 14).
    /// `unten`: dasselbe an der Unterkante, wenn darunter ein fester Knopf steht (Reise-Menü „Neue Reise“).
    func weicheKante(unten: Bool = false) -> some View { modifier(WeicheKante(unten: unten)) }
}

private struct WeicheKante: ViewModifier {
    let unten: Bool
    @State private var obenWeg = false
    @State private var untenMehr = false
    private static let hoehe: CGFloat = 22

    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            .onScrollGeometryChange(for: Bool.self, of: { $0.contentOffset.y + $0.contentInsets.top > 2 }) { _, weg in
                obenWeg = weg
            }
            .onScrollGeometryChange(for: Bool.self, of: {
                $0.contentSize.height - $0.contentOffset.y - $0.containerSize.height + $0.contentInsets.bottom > 2
            }) { _, mehr in
                untenMehr = mehr
            }
            .overlay(alignment: .top) { auslauf(von: .top, nach: .bottom).opacity(obenWeg ? 1 : 0) }
            .overlay(alignment: .bottom) { if unten { auslauf(von: .bottom, nach: .top).opacity(untenMehr ? 1 : 0) } }
            .animation(.easeOut(duration: 0.18), value: obenWeg)
            .animation(.easeOut(duration: 0.18), value: untenMehr)
    }

    private func auslauf(von: UnitPoint, nach: UnitPoint) -> some View {
        LinearGradient(stops: [.init(color: Farbe.grund, location: 0),
                               .init(color: Farbe.grund.opacity(0.7), location: 0.4),
                               .init(color: Farbe.grund.opacity(0), location: 1)],
                       startPoint: von, endPoint: nach)
            .frame(height: Self.hoehe)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Weißer Block (Insel) im ÖPNV-Stil für eigene Inhalte ohne `List`: wie eine Apple-Listen-Sektion
extension View {
    func blattBlock(innen: CGFloat = 14) -> some View {
        padding(innen)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }
}

/// Einheitliches Suchfeld (Ferdinand 20.12.2026: „überall das graue Apple-Suchfeld“, Vorbild Kartensuche):
/// graue Kapsel (`tertiarySystemFill`), ohne Rand und ohne Glas, Lupe links, Löschen-Kreis rechts sobald Text da ist.
/// Eigene Suchfelder mit besonderem Inhalt nehmen nur die Form `.suchfeldKapsel()`.
struct Suchfeld: View {
    let prompt: String
    @Binding var text: String
    var fokus: FocusState<Bool>.Binding?

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").font(.system(size: 17, weight: .light)).foregroundStyle(Farbe.leise)
            feld
            if !text.isEmpty {
                Button { text = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Farbe.leise) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Suche leeren")
            }
        }
        .suchfeldKapsel()
    }

    @ViewBuilder private var feld: some View {
        let t = TextField(prompt, text: $text)
            .submitLabel(.search)
            .autocorrectionDisabled()
            .textInputAutocapitalization(.never)
        if let fokus { t.focused(fokus) } else { t }
    }
}

extension View {
    /// Form des einheitlichen Suchfelds (siehe `Suchfeld`)
    func suchfeldKapsel(hoehe: CGFloat = 46) -> some View {
        padding(.horizontal, 14)
            .frame(height: hoehe)
            .background(Color(.tertiarySystemFill), in: Capsule())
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
            .foregroundStyle(rolle == .destructive ? Color.white : Farbe.aufAkzent)
            .frame(maxWidth: .infinity)
            .frame(height: 30)
        }
        // Apple-Glas getönt (Liquid Glass, .glassProminent) im Akzent „Logo dunkel“ + leichter Schatten wie Web (19.12.2026)
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .tint(rolle == .destructive ? Farbe.loeschen : Farbe.akzent)
        .shadow(color: rolle == .destructive ? .clear : Farbe.akzent.opacity(0.28), radius: 5, y: 3)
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

/// Gefüllte Akzentfläche „Apple-Glas“ (Ferdinand 19.12.2026, Akzent „Logo dunkel“, Werte wie Web):
/// senkrechter Verlauf (`Farbe.akzentVerlauf`), sanfter heller Schein unten (Weiß 20 %, Mitte unten, 90 % breit, 55 % hoch),
/// KEIN weißer Rand; leichter Schatten nur an runden gewählten Knöpfen (y 3, Unschärfe 10, Ton 28 % bzw. dunkel Schwarz 35 %).
/// Für gewählte Knöpfe, Kapseln, Zähler, Punkte. Linien, Schrift und Symbole bleiben flach (`Farbe.akzent`).
struct AkzentGlas<Form: Shape>: View {
    let form: Form
    var schatten = false
    @Environment(\.colorScheme) private var schema

    var body: some View {
        form.fill(Farbe.akzentVerlauf)
            .overlay {
                GeometryReader { g in
                    let breit = max(1, g.size.width * 0.45)
                    RadialGradient(colors: [.white.opacity(0.2), .white.opacity(0)], center: .bottom, startRadius: 0, endRadius: breit)
                        .scaleEffect(x: 1, y: g.size.height * 0.55 / breit, anchor: .bottom)
                }
                .clipShape(form)
                .allowsHitTesting(false)
            }
            .shadow(color: schatten ? (schema == .dark ? .black.opacity(0.35) : Farbe.akzent.opacity(0.28)) : .clear,
                    radius: schatten ? 5 : 0, y: schatten ? 3 : 0)
    }
}

extension View {
    /// Akzentfläche als Hintergrund (ersetzt `.background(Farbe.akzent, in: …)`, 19.12.2026)
    func akzentFlaeche<F: Shape>(_ form: F, schatten: Bool = false) -> some View {
        background { AkzentGlas(form: form, schatten: schatten) }
    }
}

/// Gewählt = Akzentfläche (`AkzentGlas`), sonst flach in `sonst` (gewählte Knöpfe, Kapseln, Umschalter; 19.12.2026)
struct AkzentWahl<Form: Shape>: View {
    let an: Bool
    let sonst: Color
    let form: Form
    var schatten = false

    var body: some View {
        if an { AkzentGlas(form: form, schatten: schatten) } else { form.fill(sonst) }
    }
}

extension View {
    /// Ersetzt `.background(an ? Farbe.akzent : sonst, in: form)`
    func akzentWahl<F: Shape>(_ an: Bool, sonst: Color, in form: F, schatten: Bool = false) -> some View {
        background { AkzentWahl(an: an, sonst: sonst, form: form, schatten: schatten) }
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

#if DEBUG
/// Messhilfe für den Mac (Startargument `-ziehlog`): welche Views beim Ziehen eines Bereichs neu rechnen und wie sich die
/// Größe ändert (Ferdinand 20.12.2026, Suche · Gemerkt · Plan hakelig). Nur im Debug-Bau.
enum ZiehLog {
    nonisolated static let an = ProcessInfo.processInfo.arguments.contains("-ziehlog")
    static func aenderungen(_ f: () -> Void) {
        guard an else { return }
        print(String(format: "ZIEHLOG %.3f body", CACurrentMediaTime()), terminator: " ")
        f()
    }
}
#endif
