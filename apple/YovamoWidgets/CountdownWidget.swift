import SwiftUI
import WidgetKit
import YovamoKern

/// Home-Bildschirm-Widget „Noch 5 Tage bis New York“ mit dem Titelbild der Reise (Ferdinand 21.12.2026, Vorschlag 2)
struct CountdownWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetAblage.art, provider: CountdownQuelle()) { e in
            CountdownAnsicht(e: e)
        }
        .configurationDisplayName("Nächste Reise")
        .description("Wie viele Tage es noch bis zu deiner nächsten Reise sind.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

nonisolated struct CountdownEintrag: TimelineEntry {
    let date: Date
    let reise: WidgetReise?
    /// Beispiel in der Widget-Auswahl
    var beispiel = false
    var heute: String { WidgetReise.schluessel(date) }
}

nonisolated struct CountdownQuelle: TimelineProvider {
    static func beispiel(_ d: Date) -> CountdownEintrag {
        let h = WidgetReise.schluessel(d)
        return CountdownEintrag(date: d, reise: WidgetReise(id: "beispiel", name: "New York", start: Datum.plus(h, 5), ende: Datum.plus(h, 10), geplant: 4, titelbild: "mo:newyork"), beispiel: true)
    }
    func placeholder(in context: Context) -> CountdownEintrag { Self.beispiel(.now) }
    func getSnapshot(in context: Context, completion: @escaping (CountdownEintrag) -> Void) {
        let l = WidgetAblage.lesen(), e = CountdownEintrag(date: .now, reise: WidgetReise.gezeigt(l, heute: WidgetReise.schluessel(.now)))
        completion(e.reise == nil && context.isPreview ? Self.beispiel(.now) : e)
    }
    /// Ein Eintrag jetzt und je Mitternacht der nächsten 7 Tage: das Widget zählt ohne die App weiter
    func getTimeline(in context: Context, completion: @escaping (Timeline<CountdownEintrag>) -> Void) {
        let l = WidgetAblage.lesen(), k = Calendar.current, tag = k.startOfDay(for: .now)
        let zeiten = [Date.now] + (1...7).compactMap { k.date(byAdding: .day, value: $0, to: tag) }
        completion(Timeline(entries: zeiten.map { CountdownEintrag(date: $0, reise: WidgetReise.gezeigt(l, heute: WidgetReise.schluessel($0))) }, policy: .atEnd))
    }
}

struct CountdownAnsicht: View {
    let e: CountdownEintrag
    @Environment(\.widgetFamily) private var familie
    @Environment(\.widgetRenderingMode) private var modus

    var body: some View {
        Group {
            if let r = e.reise {
                if familie == .systemSmall { klein(r) } else { mittel(r) }
            } else {
                leer
            }
        }
        .containerBackground(for: .widget) { hintergrund }
        .widgetURL(e.beispiel ? nil : e.reise.flatMap { WidgetAblage.adresse($0.id) })
    }

    private func klein(_ r: WidgetReise) -> some View {
        let t = r.text(heute: e.heute)
        return VStack(alignment: .leading, spacing: 1) {
            Spacer(minLength: 0)
            Text(t.gross).font(.system(size: 21, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
            Text(t.klein).font(.system(size: 14, weight: .medium)).opacity(0.92).lineLimit(1).minimumScaleFactor(0.8)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func mittel(_ r: WidgetReise) -> some View {
        let t = r.text(heute: e.heute)
        return VStack(alignment: .leading, spacing: 1) {
            Spacer(minLength: 0)
            Text(t.gross).font(.system(size: 28, weight: .bold)).lineLimit(1).minimumScaleFactor(0.7)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(t.klein).font(.system(size: 15, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 4)
                Text(r.zeitraum(heute: e.heute)).font(.system(size: 13, weight: .medium)).opacity(0.92).fixedSize()
            }
            Text(r.geplantText).font(.system(size: 13, weight: .medium)).opacity(0.85).lineLimit(1)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var leer: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image("logo-start").resizable().frame(width: 30, height: 30).clipShape(.rect(cornerRadius: 8))
            Spacer(minLength: 0)
            Text("Keine Reise geplant").font(.system(size: 16, weight: .semibold))
            Text("Tippe, um eine zu planen").font(.system(size: 13)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var hintergrund: some View {
        if let r = e.reise {
            ZStack {
                if let b = bild(r) {
                    Color.clear.overlay { Image(uiImage: b).resizable().widgetAccentedRenderingMode(.desaturated).scaledToFill() }.clipped()
                } else {
                    WFarbe.akzent
                }
                // Schrift bleibt auf jedem Foto lesbar (gleicher Ton wie die Reise-Karten der Startseite)
                LinearGradient(stops: [.init(color: .clear, location: 0.3), .init(color: Color(red: 30 / 255, green: 20 / 255, blue: 50 / 255).opacity(0.74), location: 0.82)],
                               startPoint: .top, endPoint: .bottom)
            }
        } else {
            Color(uiColor: .systemBackground)
        }
    }

    private func bild(_ r: WidgetReise) -> UIImage? {
        if e.beispiel { return UIImage(named: "titel-newyork") }
        return WidgetAblage.bild(r.id).flatMap { UIImage(contentsOfFile: $0.path(percentEncoded: false)) }
    }
}
