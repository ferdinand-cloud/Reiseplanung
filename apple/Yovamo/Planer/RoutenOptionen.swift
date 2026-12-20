import SwiftUI
import YovamoKern

/// Routenoptionen einer Etappe als zweite Seite im Bereich „Unterwegs“ (Web `openLopt`/`renderLopt`/`renderLoptCar`, v641):
/// ‹ zurück zur Etappe, ✓ übernimmt und führt ebenfalls zurück. ÖPNV: Zeit (jetzt bzw. wie geplant · Abfahrt · Ankunft) und
/// Bevorzugen (Bus, U-Bahn, Fähre); Auto: Meiden (Nichts · Mautstraßen · Autobahnen). „Zurücksetzen“ leert nur die Seite.
struct RoutenOptionenSeite: View {
    let etappe: Etappe
    let auto: Bool
    let heute: Bool
    let gespeichert: WegOptionen
    let speichern: (WegOptionen) -> Void
    @Environment(\.dismiss) private var zurueck
    @State private var o = WegOptionen()
    @State private var uhr = Date()

    private static let format: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateFormat = "HH:mm"
        return f
    }()

    /// Startzeit wie `loptDefTime`: Uhrzeit des Startstopps, sonst jetzt auf 5 Minuten aufgerundet
    private func standardUhr() -> String {
        if let u = etappe.uhr, !u.isEmpty { return u }
        let s = (Date().timeIntervalSince1970 + 300) / 300
        return Self.format.string(from: Date(timeIntervalSince1970: s.rounded(.up) * 300))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("\(etappe.von.name) → \(etappe.nach.name)")
                    .font(.system(size: 14))
                    .foregroundStyle(Farbe.leise)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 4)
                if auto { autoTeil } else { oepnvTeil }
                Button("Zurücksetzen") {
                    withAnimation(.smooth(duration: 0.25)) { o = WegOptionen() }
                }
                .font(.system(size: 15))
                .foregroundStyle(Farbe.leise)
                .frame(maxWidth: .infinity)
                .padding(.top, 6)
            }
            .padding(.horizontal, 18)
            .padding(.top, 4)
        }
        .scrollGrundAus()
        .scrollBounceBehavior(.basedOnSize)
        .navigationTitle("Optionen")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button {
                    var neu = o
                    if neu.zeit != .jetzt { neu.uhr = Self.format.string(from: uhr) }
                    speichern(neu)
                    zurueck()
                } label: { Image(systemName: "checkmark") }
                .accessibilityLabel("Übernehmen")
            }
        }
        .onAppear {
            o = gespeichert
            uhr = Self.format.date(from: gespeichert.uhr.isEmpty ? standardUhr() : gespeichert.uhr) ?? Date()
        }
        .sensoryFeedback(.selection, trigger: o)
    }

    private func titel(_ t: String) -> some View {
        Text(t)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Farbe.leise)
            .padding(.top, 6)
    }

    private func hinweis(_ t: String) -> some View {
        Text(t)
            .font(.system(size: 13))
            .foregroundStyle(Farbe.leise)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var oepnvTeil: some View {
        titel("Zeit")
        Picker("Zeit", selection: Binding(get: { o.zeit }, set: { neu in
            withAnimation(.smooth(duration: 0.25)) { o.zeit = neu }
            if neu != .jetzt && o.uhr.isEmpty { uhr = Self.format.date(from: standardUhr()) ?? uhr }
        })) {
            Text(heute ? "Abfahrt jetzt" : "Wie geplant").tag(WegOptionen.Zeit.jetzt)
            Text("Abfahrt").tag(WegOptionen.Zeit.abfahrt)
            Text("Ankunft").tag(WegOptionen.Zeit.ankunft)
        }
        .pickerStyle(.segmented)
        if o.zeit != .jetzt {
            Insel {
                DatePicker(o.zeit == .abfahrt ? "Abfahrt um" : "Ankunft bis", selection: $uhr, displayedComponents: .hourAndMinute)
                    .font(.system(size: 16))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
            }
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
        titel("Bevorzugen")
        Insel {
            ForEach(Array(WegOptionen.arten.enumerated()), id: \.offset) { i, a in
                if i > 0 { InselLinie(einzug: 60) }
                Toggle(isOn: Binding(get: { o.bevorzugt.contains(a.0) }, set: { an in
                    if an { o.bevorzugt.append(a.0) } else { o.bevorzugt.removeAll { $0 == a.0 } }
                })) {
                    HStack(spacing: 14) {
                        SymbolKreis(symbol: a.0 == "bus" ? "bus" : a.0 == "sub" ? "tram.fill.tunnel" : "ferry")
                        Text(a.1).font(.system(size: 16)).foregroundStyle(Farbe.text)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            }
        }
        hinweis("Gilt für U-Bahn & Bus auf dieser Etappe. Ohne Auswahl wird die schnellste Verbindung gesucht.")
    }

    @ViewBuilder private var autoTeil: some View {
        titel("Meiden")
        Picker("Meiden", selection: $o.meiden) {
            ForEach(WegOptionen.meidenArten.indices, id: \.self) { i in
                Text(WegOptionen.meidenArten[i].1).tag(WegOptionen.meidenArten[i].0)
            }
        }
        .pickerStyle(.segmented)
        hinweis("Gilt für das Auto auf dieser Etappe. Der Routendienst kann Mautstraßen oder Autobahnen meiden, nicht beides zugleich.")
    }
}
