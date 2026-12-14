import SwiftUI
import YovamoKern

/// Vorschau mit Los (Web navPreview, Bereich von unten): Umschalter Zu Fuß · Rad · Auto mit Dauer, bis zu 3 Wege
/// („Min. · km · Ankunft“), Wegoptionen als Kapseln, Hauptaktion **Los**, „In Apple Karten öffnen“.
struct NavigationVorschau: View {
    let los: () -> Void
    private var m: NavigationModell { .shared }

    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: m.ziel?.name ?? "Route", untertitel: "Von: Mein Standort")
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    artenZeile
                    if m.standortFehlt {
                        hinweis("Ohne deinen Standort lässt sich kein Weg berechnen. Erlaube den Standort in den Einstellungen.")
                    } else if m.start == nil {
                        hinweis("Standort wird ermittelt …", laedt: true)
                    } else if let f = m.fehler[m.art] {
                        hinweis(f)
                    } else if let w = m.wege[m.art] {
                        VStack(spacing: 0) {
                            ForEach(w.indices, id: \.self) { i in wegZeile(w[i], i) }
                        }
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                    } else {
                        hinweis("Wege werden berechnet …", laedt: true)
                    }
                    optionenZeile
                    Button { m.inAppleKarten() } label: {
                        Label("In Apple Karten öffnen", systemImage: "arrow.up.forward.app").font(.system(size: 15))
                    }
                    .padding(.top, 2)
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 12)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .hauptAktionUnten {
            HauptAktion(titel: "Los", symbol: "location.north.fill", aktion: los)
                .disabled(m.weg == nil)
        }
    }

    private var artenZeile: some View {
        HStack(spacing: 6) {
            ForEach(Navigation.Art.allCases) { a in
                let an = m.art == a
                Button { withAnimation(Bewegung.ploppen) { m.artWaehlen(a) } } label: {
                    VStack(spacing: 3) {
                        Image(systemName: Self.symbol(a)).fein(18)
                        Text(dauer(a)).font(.system(size: 12.5, weight: .semibold)).monospacedDigit().lineLimit(1)
                    }
                    .foregroundStyle(an ? Color.white : Farbe.text)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(an ? Farbe.akzent : Farbe.feld, in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(a.name), \(dauer(a))")
                .accessibilityAddTraits(an ? .isSelected : [])
            }
        }
    }

    static func symbol(_ a: Navigation.Art) -> String {
        switch a { case .zuFuss: "figure.walk"; case .rad: "bicycle"; case .auto: "car" }
    }

    private func dauer(_ a: Navigation.Art) -> String {
        if let w = m.wege[a]?.first { return Navigation.dauer(w.sekunden) }
        return m.laedt.contains(a) ? "…" : (m.fehler[a] != nil ? "–" : a.name)
    }

    private func wegZeile(_ w: Navigation.Weg, _ i: Int) -> some View {
        let an = (m.gewaehlt[m.art] ?? 0) == i
        let ankunft = Date().addingTimeInterval(w.sekunden).formatted(date: .omitted, time: .shortened)
        return Button { withAnimation(Bewegung.ploppen) { m.gewaehlt[m.art] = i } } label: {
            HStack(spacing: 12) {
                Image(systemName: an ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20)).foregroundStyle(an ? Farbe.akzent : Farbe.leise)
                VStack(alignment: .leading, spacing: 2) {
                    Text(Navigation.dauer(w.sekunden)).font(.system(size: 17, weight: .semibold)).foregroundStyle(Farbe.text)
                    Text("\(Navigation.strecke(w.meter)) · Ankunft \(ankunft)" + (i == 0 ? " · schnellster Weg" : ""))
                        .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(an ? .isSelected : [])
    }

    @ViewBuilder private var optionenZeile: some View {
        if let o = Navigation.Optionen.namen[m.art] {
            HStack(spacing: 8) {
                ForEach(o, id: \.0) { k in
                    let an = m.optionen.an(k.0)
                    Button { m.optionSetzen(k.0, !an) } label: {
                        Label(k.1, systemImage: an ? "checkmark" : "plus")
                            .font(.system(size: 13.5, weight: an ? .semibold : .regular))
                            .foregroundStyle(an ? Color.white : Farbe.text)
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background(an ? Farbe.akzent : Farbe.feld, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(an ? .isSelected : [])
                }
            }
        }
    }

    private func hinweis(_ t: String, laedt: Bool = false) -> some View {
        HStack(spacing: 10) {
            if laedt { ProgressView() }
            Text(t).font(.system(size: 15)).foregroundStyle(Farbe.leise)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
    }
}
