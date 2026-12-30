import SwiftUI
import YovamoKern

/// Führung unterwegs (Web navRender): oben der nächste Schritt groß (Pfeil, Entfernung, Text), unten eine Glas-Kapsel mit
/// Restzeit · Ankunft · Strecke, Knöpfe Schritte, Norden/Fahrtrichtung, Beenden (mit Rückfrage). Am Ziel: Abhaken.
struct NavigationFuehrung: View {
    @Binding var norden: Bool
    /// Ort abhaken (Ziel ist ein Ort der Reise)
    var abhaken: ((String) -> Void)?
    /// Nächster offener Stopp des Tages nach dem Ziel (Web navnext „Weiter zu …“)
    var naechster: NavigationModell.Ziel?
    /// für die Namen der Reisechats in „Ankunft teilen“
    var reisen: [ReiseKopf] = []
    @State private var teilen = false
    /// Ruhe-Anzeige (Web NAVREST): nach 30 s ohne Berührung, nicht nah an der nächsten Stelle
    @State private var wach = Date()
    @State private var ruhe = false
    @State private var schritte = false
    @State private var beendenFrage = false
    private var m: NavigationModell { .shared }

    var body: some View {
        VStack {
            oben
            Spacer()
            unten
        }
        .padding(.horizontal, 12)
        .simultaneousGesture(TapGesture().onEnded { wach = Date() })
        .overlay { if ruhe { ruheAnzeige.transition(.opacity) } }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                let soll = !schritte && !teilen && !beendenFrage && !m.angekommen && m.fortschritt != nil && !nah
                    && Date().timeIntervalSince(wach) >= 30
                if soll != ruhe { withAnimation(.smooth(duration: 0.45)) { ruhe = soll } }
                if nah { wach = Date() }
            }
        }
        .sheet(isPresented: $schritte) { SchritteListe().bereich() }
        .sheet(isPresented: $teilen) { AnkunftTeilenBlatt(reisen: reisen).bereich() }
        .confirmationDialog("Navigation beenden?", isPresented: $beendenFrage, titleVisibility: .visible) {
            Button("Beenden", role: .destructive) { m.beenden() }
            Button("Weiter", role: .cancel) {}
        }
    }

    @ViewBuilder private var oben: some View {
        if m.angekommen {
            VStack(alignment: .leading, spacing: 10) {
                Label("Ziel erreicht", systemImage: "flag.checkered").font(.system(size: 20, weight: .semibold))
                Text(m.fuehrungName).font(.system(size: 15)).foregroundStyle(Farbe.leise)
                HStack(spacing: 10) {
                    if let o = m.fuehrungOrt, let abhaken {
                        Button { abhaken(o); m.beenden() } label: {
                            Label("Abhaken", systemImage: "checkmark").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.glassProminent).tint(Farbe.akzent)
                    }
                    Button { m.beenden() } label: { Text("Fertig").frame(maxWidth: .infinity) }
                        .buttonStyle(.glass)
                }
                .controlSize(.large)
                if let n = naechster {
                    Button {
                        if let o = m.fuehrungOrt, let abhaken { abhaken(o) }
                        m.beenden()
                        m.vorschau(n)
                    } label: {
                        Label("Weiter zu \(n.name)", systemImage: "arrow.turn.up.right").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                    .controlSize(.large)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 24))
        } else if let s = m.naechsterSchritt, let f = m.fortschritt {
            HStack(spacing: 14) {
                Image(systemName: s.ankunft ? "flag.checkered" : "arrow.up")
                    .font(.system(size: 30, weight: .semibold))
                    .rotationEffect(.degrees(s.ankunft ? 0 : (s.winkel ?? 0)))
                    .frame(width: 52, height: 52)
                    .foregroundStyle(Farbe.aufAkzent)
                    .akzentFlaeche(Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(Navigation.strecke(f.meterBisSchritt)).font(.system(size: 26, weight: .bold)).monospacedDigit()
                    Text(s.text).font(.system(size: 16, weight: .medium)).lineLimit(2)
                }
                .foregroundStyle(Farbe.text)
                Spacer(minLength: 0)
            }
            .padding(14)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 24))
            .accessibilityElement(children: .combine)
        } else {
            HStack(spacing: 10) {
                ProgressView()
                Text("Standort wird ermittelt …").font(.system(size: 16))
                Spacer(minLength: 0)
            }
            .padding(16)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 24))
        }
    }

    private var unten: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text(Navigation.dauer(m.restSekunden)).font(.system(size: 19, weight: .bold)).monospacedDigit()
                Text("\(Date().addingTimeInterval(m.restSekunden).formatted(date: .omitted, time: .shortened)) · \(Navigation.strecke(m.fortschritt?.restMeter ?? m.fuehrung?.meter ?? 0))")
                    .font(.system(size: 13.5)).foregroundStyle(Farbe.leise).monospacedDigit()
            }
            .foregroundStyle(Farbe.text)
            Spacer(minLength: 0)
            rund(norden ? "location.north.line" : "location.north.line.fill", norden ? "Fahrtrichtung oben" : "Norden oben") { norden.toggle() }
            rund(["speaker.slash", "bell", "speaker.wave.2"][m.ton], "Ton: \(["Stumm", "Hinweiston", "Ansagen"][m.ton]) – tippen zum Wechseln") { m.tonWeiter() }
            rund(AnkunftTeilen.shared.geteilt.isEmpty ? "paperplane" : "paperplane.fill", "Ankunft teilen") { teilen = true }
            rund("list.bullet", "Schritte") { schritte = true }
            Button { beendenFrage = true } label: {
                Text("Beenden").font(.system(size: 15.5, weight: .semibold)).padding(.horizontal, 6)
            }
            .buttonStyle(.glass)
            .controlSize(.large)
        }
        .padding(.leading, 18).padding(.trailing, 8).padding(.vertical, 8)
        .glassEffect(.regular, in: Capsule())
        .padding(.bottom, 4)
    }

    /// nah an der nächsten Stelle: wach bleiben (gleiche Schwellen wie die Vorankündigung der Ansagen)
    private var nah: Bool {
        guard let f = m.fortschritt else { return false }
        guard let s = m.naechsterSchritt, !s.ankunft else { return f.restMeter < 120 }
        let aus = s.text.hasPrefix("Aussteigen")
        let grenze: Double = m.art == .auto ? 300 : aus ? 400 : m.art == .rad ? 150 : 80
        return f.meterBisSchritt <= grenze
    }

    /// Ruhe-Anzeige: dunkel, großer Pfeil, Entfernung, Schritt, Restzeit · Ankunft, Tipp weckt auf
    private var ruheAnzeige: some View {
        let s = m.naechsterSchritt
        return VStack(spacing: 18) {
            Spacer()
            Image(systemName: s?.ankunft ?? true ? "flag.checkered" : "arrow.up")
                .font(.system(size: 84, weight: .bold))
                .rotationEffect(.degrees(s?.ankunft ?? true ? 0 : (s?.winkel ?? 0)))
            Text(Navigation.strecke(m.fortschritt?.meterBisSchritt ?? 0)).font(.system(size: 54, weight: .bold)).monospacedDigit()
            Text(s?.text ?? "Weiter zum Ziel").font(.system(size: 22, weight: .medium)).multilineTextAlignment(.center).padding(.horizontal, 30)
            Spacer()
            VStack(spacing: 4) {
                Text("\(Navigation.dauer(m.restSekunden)) · Ankunft \(Date().addingTimeInterval(m.restSekunden).formatted(date: .omitted, time: .shortened))")
                    .font(.system(size: 18, weight: .semibold)).monospacedDigit()
                Text("Tippen zum Aufwecken").font(.system(size: 14)).foregroundStyle(.white.opacity(0.6))
            }
            .padding(.bottom, 30)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(0.92))
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture { wach = Date(); withAnimation(.smooth) { ruhe = false } }
        .accessibilityElement(children: .combine)
        .accessibilityHint("Tippen zum Aufwecken")
    }

    private func rund(_ s: String, _ t: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Image(systemName: s).fein(17).foregroundStyle(Farbe.text).frame(width: 38, height: 44)
        }
        .buttonStyle(FlaechenStil())
        .accessibilityLabel(t)
    }
}

/// Alle Schritte des Wegs (Web navsteps)
private struct SchritteListe: View {
    private var m: NavigationModell { .shared }
    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: "Schritte", untertitel: m.fuehrungName)
            List {
                let akt = m.fortschritt?.schritt ?? 0
                ForEach(Array((m.fuehrung?.schritte ?? []).enumerated()), id: \.offset) { i, s in
                    HStack(spacing: 12) {
                        Image(systemName: s.ankunft ? "flag.checkered" : "arrow.up")
                            .rotationEffect(.degrees(s.ankunft ? 0 : (s.winkel ?? 0)))
                            .foregroundStyle(i == akt ? Farbe.akzent : Farbe.leise)
                            .frame(width: 26)
                        Text(s.text).font(.system(size: 15.5, weight: i == akt ? .semibold : .regular))
                            .foregroundStyle(i < akt ? Farbe.leise : Farbe.text)
                    }
                }
            }
            .listStyle(.plain)
        }
    }
}
