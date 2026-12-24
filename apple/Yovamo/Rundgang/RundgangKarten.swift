import SwiftUI
import YovamoKern

/// Story-Karten des Rundgangs. Gesten wie die Reise-Story: Tipp rechts weiter, links (30 %) zurück, seitlich wischen,
/// nach unten wischen schließt und folgt dem Finger. Kein selbsttätiges Weiterlaufen: jede Karte wartet, bis man fertig gelesen hat.
struct RundgangKarten: View {
    let m: RundgangModell
    @State private var zug: CGFloat = 0
    @State private var ziehtRunter = false
    @State private var vor = true
    @Environment(\.accessibilityReduceMotion) private var ruhig

    private var karte: Rundgang.Karte { m.stand.aktuell }

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                kopf
                ZStack {
                    inhalt
                        .id(karte.id)
                        .transition(uebergang)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
            }
            .background(Farbe.grund.ignoresSafeArea())
            .contentShape(Rectangle())
            .onTapGesture { p in schritt(p.x < geo.size.width * 0.3 ? -1 : 1) }
            .offset(y: zug)
            .simultaneousGesture(wischen(hoehe: geo.size.height))
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Weiter") { schritt(1) }
        .accessibilityAction(named: "Zurück") { schritt(-1) }
        .accessibilityAction(.escape) { m.schliessen() }
        .accessibilityIdentifier("rundgangKarten")
    }

    private var uebergang: AnyTransition {
        if ruhig { return .opacity }
        return .asymmetric(insertion: .move(edge: vor ? .trailing : .leading), removal: .move(edge: vor ? .leading : .trailing))
    }

    // MARK: Ablauf

    private func bewegen(_ vorwaerts: Bool, _ f: () -> Void) {
        vor = vorwaerts
        withAnimation(ruhig ? Bewegung.ruhig : Bewegung.bereich, f)
    }

    private func schritt(_ d: Int) {
        // Auswahl braucht eine Antwort, das Ende eine Entscheidung: dort führt ein Tipp nicht weiter
        if d > 0, karte.id == Rundgang.wahl, m.stand.weg == nil { return }
        bewegen(d > 0) { if d > 0 { m.weiter() } else { _ = m.stand.zurueck() } }
    }

    private func wischen(hoehe: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 14)
            .onChanged { g in
                if !ziehtRunter {
                    guard g.translation.height > 0, abs(g.translation.height) > abs(g.translation.width) * 1.3 else { return }
                    ziehtRunter = true
                }
                zug = max(0, g.translation.height)
            }
            .onEnded { g in
                if ziehtRunter {
                    ziehtRunter = false
                    if g.translation.height > hoehe * 0.22 || g.predictedEndTranslation.height > hoehe * 0.6 {
                        withAnimation(.easeOut(duration: 0.22)) { zug = hoehe * 1.1 }
                        m.schliessen()
                    } else {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) { zug = 0 }
                    }
                } else if abs(g.translation.width) > 50, abs(g.translation.width) > abs(g.translation.height) * 1.3 {
                    schritt(g.translation.width < 0 ? 1 : -1)
                }
            }
    }

    // MARK: Kopf

    private var kopf: some View {
        VStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(Array(m.stand.balken.enumerated()), id: \.offset) { _, anteil in
                    Capsule().fill(Farbe.feld)
                        .overlay(alignment: .leading) {
                            GeometryReader { g in Capsule().fill(Farbe.akzent).frame(width: g.size.width * anteil) }
                        }
                        .frame(height: 3)
                }
            }
            .accessibilityHidden(true)
            HStack {
                Text(Rundgang.kapitelName(karte.kapitel))
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(Farbe.leise)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Button { m.schliessen() } label: {
                    Text(m.stand.amEnde ? "Schließen" : "Überspringen").font(.system(size: 14, weight: .medium)).lineLimit(1).fixedSize()
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
                .tint(Farbe.text)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    // MARK: Karten

    @ViewBuilder private var inhalt: some View {
        switch karte.id {
        case Rundgang.willkommen: willkommen
        case Rundgang.wahl: wahl
        case Rundgang.schluss: schluss
        default: erklaerung
        }
    }

    private func texte(mitte: Bool = false) -> some View {
        VStack(alignment: mitte ? .center : .leading, spacing: 8) {
            Text(karte.titel)
                .font(.title2.weight(.semibold))
                .foregroundStyle(Farbe.text)
                .accessibilityAddTraits(.isHeader)
            let t = Rundgang.text(karte, einladung: m.stand.einladung)
            if !t.isEmpty { Text(t).font(.callout).foregroundStyle(Farbe.text.opacity(0.82)) }
            if let h = karte.hinweis { Text(h).font(.footnote).foregroundStyle(Farbe.leise) }
        }
        .multilineTextAlignment(mitte ? .center : .leading)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: mitte ? .center : .leading)
        .padding(.horizontal, 22)
    }

    private var willkommen: some View {
        VStack(spacing: 18) {
            RundgangGlobus(punkte: RundgangGlobus.welt)
                .overlay(alignment: .topLeading) {
                    RundgangGlasKarte(symbol: "heart", titel: "Hannah empfiehlt", text: "Katz’s Delicatessen").padding(.leading, 18).padding(.top, 26)
                }
                .overlay(alignment: .bottomTrailing) {
                    RundgangGlasKarte(symbol: "figure.walk", titel: "Eingeplant · Tag 2", text: "12 Min. zu Fuß").padding(.trailing, 18).padding(.bottom, 20)
                }
            texte(mitte: true)
            VStack(spacing: 4) {
                HauptAktion(titel: "Zeig mir, wie es geht") { schritt(1) }
                RundgangTextKnopf(titel: "Später") { m.schliessen() }
            }
        }
        .padding(.bottom, 8)
    }

    private var wahl: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 0)
            texte(mitte: true).padding(.bottom, 10)
            wahlKnopf(.planen, "suitcase", "Eine Reise planen", "Von der Idee bis zum fertigen Tagesplan")
            wahlKnopf(.unterwegs, "location", "Ich bin gerade unterwegs", "Karte, Wege und Fotos für heute")
            wahlKnopf(.mitverfolgen, "eye", "Ich verfolge eine Reise", "Jemand hat mich eingeladen")
            Spacer(minLength: 0)
            RundgangTextKnopf(titel: "Alles zeigen") { bewegen(true) { m.stand.waehlen(.alles) } }
        }
        .padding(.bottom, 8)
    }

    private func wahlKnopf(_ w: Rundgang.Weg, _ symbol: String, _ titel: String, _ unter: String) -> some View {
        Button { bewegen(true) { m.stand.waehlen(w) } } label: {
            HStack(spacing: 14) {
                Image(systemName: symbol).fein(22).foregroundStyle(Farbe.akzent).frame(width: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(titel).font(.body.weight(.semibold)).foregroundStyle(Farbe.text)
                    Text(unter).font(.footnote).foregroundStyle(Farbe.leise)
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise)
            }
            .padding(.horizontal, 18).padding(.vertical, 16)
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .padding(.horizontal, 16)
    }

    private var erklaerung: some View {
        VStack(spacing: 14) {
            RundgangBild(karte: karte)
            texte()
            VStack(spacing: 4) {
                HStack {
                    if mehrMoeglich {
                        RundgangTextKnopf(titel: "Mehr dazu") { bewegen(true) { m.stand.vertiefen() } }
                    }
                    Spacer(minLength: 0)
                    RundgangTextKnopf(titel: "Weiter") { schritt(1) }
                }
                .padding(.horizontal, 12)
                if let z = karte.ziel {
                    HauptAktion(titel: "Selbst ausprobieren", symbol: "hand.tap") { m.ausprobieren(z) }
                }
            }
        }
        .padding(.bottom, 8)
    }

    private var mehrMoeglich: Bool { Rundgang.mehr(karte) > 0 && !m.stand.vertieft.contains(karte.kapitel) }

    private var schluss: some View {
        VStack(spacing: 18) {
            RundgangGlobus(punkte: [RundgangGlobus.newYork], start: -74, dreht: false)
            texte(mitte: true)
            VStack(spacing: 4) {
                HauptAktion(titel: m.hatReise ? "Neue Reise anlegen" : "Erste Reise anlegen", symbol: "plus") { m.schliessen(danach: .neueReise) }
                if !m.hatReise { RundgangTextKnopf(titel: "Beispielreise weiter ansehen") { m.frei() } }
                RundgangTextKnopf(titel: "Fertig") { m.schliessen() }
            }
        }
        .padding(.bottom, 8)
    }
}

/// Nebenaktion als Text, 44 pt hoch
struct RundgangTextKnopf: View {
    let titel: String
    let aktion: () -> Void
    var body: some View {
        Button(action: aktion) {
            Text(titel).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.akzent)
                .lineLimit(1).fixedSize()
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Aufnahme zur Karte; ohne Aufnahme das Symbol der Karte auf ruhigem Grund
struct RundgangBild: View {
    let karte: Rundgang.Karte

    var body: some View {
        Color.clear
            .overlay {
                if let b = UIImage(named: karte.bild) {
                    Image(uiImage: b)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .shadow(color: .black.opacity(0.14), radius: 14, y: 6)
                } else {
                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(LinearGradient(colors: [Farbe.akzent.opacity(0.10), Farbe.akzent.opacity(0.24)], startPoint: .top, endPoint: .bottom))
                        .overlay { Image(systemName: karte.symbol).font(.system(size: 64, weight: .thin)).foregroundStyle(Farbe.akzent) }
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 8)
            .accessibilityHidden(true)
    }
}

/// kleine Glaskarte über dem Globus
struct RundgangGlasKarte: View {
    let symbol: String
    let titel: String
    let text: String
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).fein(17).foregroundStyle(Farbe.akzent)
            VStack(alignment: .leading, spacing: 1) {
                Text(titel).font(.system(size: 12)).foregroundStyle(Farbe.leise)
                Text(text).font(.system(size: 14.5, weight: .semibold)).foregroundStyle(Farbe.text)
            }
            .lineLimit(1).fixedSize()
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
