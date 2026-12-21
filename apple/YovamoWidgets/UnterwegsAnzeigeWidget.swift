import ActivityKit
import SwiftUI
import WidgetKit
import YovamoKern

/// Live-Anzeige „Nächster Stopp“ als Zeitleiste (Ferdinand 21.12.2026, Vorschlag 1; schon 13.12. in PUSH-DESIGN 4 C)
struct UnterwegsAnzeigeWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: UnterwegsAttribute.self) { k in
            UnterwegsSperrbildschirm(a: k.attributes, s: k.state)
                .widgetURL(WidgetAblage.adresse(k.attributes.reise))
        } dynamicIsland: { k in
            let f = WFarbe.tag(k.attributes.nummer)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(k.state.stand).font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary).padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    WegZeit(s: k.state, groesse: 15).foregroundStyle(f).padding(.trailing, 6)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(k.state.naechster).font(.system(size: 19, weight: .bold)).lineLimit(1).minimumScaleFactor(0.8)
                        Zeitleiste(s: k.state, farbe: f)
                        DanachZeile(s: k.state)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 6)
                }
            } compactLeading: {
                NaechsterKreis(s: k.state, farbe: f, groesse: 22)
            } compactTrailing: {
                Text(k.state.kurz).font(.system(size: 14, weight: .semibold)).monospacedDigit().foregroundStyle(f)
            } minimal: {
                NaechsterKreis(s: k.state, farbe: f, groesse: 22)
            }
            .keylineTint(f)
            .widgetURL(WidgetAblage.adresse(k.attributes.reise))
        }
    }
}

extension UnterwegsAnzeige {
    /// kompakt rechts: Wegzeit, sonst Uhrzeit, sonst Stand
    var kurz: String { wegMin.map { "\($0) Min." } ?? zeit ?? stand.replacingOccurrences(of: "Stopp ", with: "").replacingOccurrences(of: " von ", with: "/") }
    var symbol: String {
        switch Wegart(rawValue: weg ?? "") {
        case .fuss: "figure.walk"
        case .rad: "bicycle"
        case .auto: "car.fill"
        case .oepnv: "tram.fill"
        case .faehre: "ferry.fill"
        case nil: "clock"
        }
    }
}

struct UnterwegsSperrbildschirm: View {
    let a: UnterwegsAttribute
    let s: UnterwegsAnzeige
    /// abgedunkelter Bildschirm (Always-On): dann ohne helle Fläche, wie iOS es vorsieht
    @Environment(\.isLuminanceReduced) private var gedimmt

    // Helles Glas wie im gewählten Entwurf. Farbschema ausdrücklich hell: iOS gibt dem Inhalt je nach Hintergrundbild das
    // dunkle Schema (weiße Schrift), die Fläche folgt dem aber nicht → Weiß auf Weiß (Simulator 21.12.2026)
    @ViewBuilder var body: some View {
        if gedimmt {
            inhalt.activityBackgroundTint(nil)
        } else {
            inhalt.environment(\.colorScheme, .light)
                .activityBackgroundTint(Color.white.opacity(0.84))
                .activitySystemActionForegroundColor(.black)
        }
    }

    private var inhalt: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 7) {
                Image("logo-start").resizable().frame(width: 18, height: 18).clipShape(.rect(cornerRadius: 5))
                Text("\(a.name) · Tag \(a.nummer)").lineLimit(1)
                Spacer(minLength: 8)
                Text(s.stand).fixedSize()
            }
            .font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(s.naechster).font(.system(size: 21, weight: .bold)).lineLimit(1).minimumScaleFactor(0.75)
                Spacer(minLength: 0)
                WegZeit(s: s, groesse: 18).foregroundStyle(WFarbe.akzent).fixedSize()
            }
            Zeitleiste(s: s, farbe: WFarbe.tag(a.nummer))
            DanachZeile(s: s)
        }
        .padding(16)
    }
}

/// „🚶 6 Min.“ vom vorigen Stopp, sonst die geplante Uhrzeit
struct WegZeit: View {
    let s: UnterwegsAnzeige
    let groesse: CGFloat
    var body: some View {
        if let m = s.wegMin {
            Label("\(m) Min.", systemImage: s.symbol).labelStyle(EngesLabel()).font(.system(size: groesse, weight: .semibold))
                .accessibilityLabel("\(Wegart(rawValue: s.weg ?? "")?.name ?? "Weg"), etwa \(m) Minuten vom vorigen Stopp")
        } else if let z = s.zeit {
            Label(z, systemImage: "clock").labelStyle(EngesLabel()).font(.system(size: groesse, weight: .semibold))
        }
    }
}

struct EngesLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View { HStack(spacing: 4) { configuration.icon; configuration.title } }
}

struct DanachZeile: View {
    let s: UnterwegsAnzeige
    var body: some View {
        Group {
            if let d = s.danach {
                Text("\(Text("Danach ").foregroundStyle(.secondary))\(Text(d).fontWeight(.semibold))\(Text(s.danachZeit.map { " · \($0)" } ?? "").foregroundStyle(.secondary))")
            } else {
                Text("Letzter Stopp für heute").foregroundStyle(.secondary)
            }
        }
        .font(.system(size: 14)).lineLimit(1)
    }
}

struct NaechsterKreis: View {
    let s: UnterwegsAnzeige
    let farbe: Color
    let groesse: CGFloat
    var body: some View {
        if let p = s.punkte.first(where: { $0.art == .naechster }) { PunktKreis(p: p, farbe: farbe, groesse: groesse) }
    }
}

/// Kreis wie im Tagesplan: erledigt = Haken, nächster = voll und größer, offen = Umriss, Platzhalter = gestrichelt
struct PunktKreis: View {
    let p: UnterwegsAnzeige.Punkt
    let farbe: Color
    let groesse: CGFloat

    var body: some View {
        ZStack {
            switch p.art {
            case .erledigt:
                Circle().fill(farbe)
                Image(systemName: "checkmark").font(.system(size: groesse * 0.48, weight: .bold)).foregroundStyle(.white)
            case .naechster:
                Circle().fill(farbe)
                inhalt.foregroundStyle(.white)
            case .offen:
                Circle().strokeBorder(p.nummer == nil ? farbe : Color.secondary.opacity(0.45),
                                      style: StrokeStyle(lineWidth: 1.5, dash: p.nummer == nil ? [2.5, 2] : []))
                inhalt.foregroundStyle(p.nummer == nil ? farbe : Color.secondary)
            }
        }
        .frame(width: groesse, height: groesse)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var inhalt: some View {
        if let n = p.nummer {
            Text("\(n)").font(.system(size: groesse * 0.52, weight: .bold)).monospacedDigit()
        } else {
            Image(systemName: p.essen ? "fork.knife" : "clock").font(.system(size: groesse * 0.46, weight: .semibold))
        }
    }
}

/// Der Tag als Linie: bis zum nächsten Stopp in der Tagesfarbe, danach blass
struct Zeitleiste: View {
    let s: UnterwegsAnzeige
    let farbe: Color

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(s.punkte.enumerated()), id: \.offset) { i, p in
                if i > 0 {
                    Rectangle().fill(i <= (s.punkte.firstIndex { $0.art == .naechster } ?? 0) ? farbe : Color.secondary.opacity(0.25))
                        .frame(height: 2.5).frame(maxWidth: .infinity)
                }
                PunktKreis(p: p, farbe: farbe, groesse: p.art == .naechster ? 25 : 20)
            }
        }
        .frame(height: 25)
        .accessibilityElement()
        .accessibilityLabel(s.stand)
    }
}
