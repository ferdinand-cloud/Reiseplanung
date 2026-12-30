import SwiftUI
import YovamoKern

/// Reise-Rückblick: ganze Reise auf einer dunklen Seite, Aufbau wie die Web-App (19-start-rueckblick.js `trcHTML`):
/// Titel über fast den ganzen Bildschirm mit sechs Zahlen, Tage als hohe Kacheln (Tipp = Tagesrückblick des Planers darüber),
/// Lieblingsorte, Tagebuch, „Zurück zur Reise“. Oben × links, „PDF“ (nur Reisende) und „▶ Als Story“ rechts.
/// Einstieg: `ReiseRueckblickSeite(reise:beobachter:)` als `.fullScreenCover`, mit `.environment(modell)`.
struct ReiseRueckblickSeite: View {
    let reise: Reise
    let beobachter: Bool
    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @Environment(\.dismiss) private var schliessen
    @State private var tag: TagWahl?
    @State private var story = false
    @State private var pdf = false

    nonisolated struct TagWahl: Identifiable { let id: String }

    private var aktuell: Reise { modell?.reise ?? reise }
    private var ich: String { eigeneUid() }
    /// Beobachter sehen die Bewertung des Besitzers (`rateWho`)
    private var wer: String { beobachter ? (modell?.personen.besitzer ?? ich) : ich }
    private var rb: ReiseRueckblick { ReiseRueckblick(reise: aktuell, ich: wer, besitzer: modell?.personen.besitzer ?? "") }

    /// Mitreisende ohne mich, ohne Beobachter (`trcMates`)
    private var mitreisende: [String] {
        guard let p = modell?.personen else { return [] }
        return p.mitglieder.filter { $0 != ich && !p.beobachter.contains($0) }
            .map { ProfilLader.shared.name($0) }.filter { !$0.isEmpty }
    }

    var body: some View {
        let r = rb
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                kopf(r)
                VStack(alignment: .leading, spacing: 34) {
                    if !r.tage.isEmpty { tage(r) }
                    if !r.lieblinge.isEmpty { lieblinge(r) }
                    tagebuch(r)
                    ende
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)
            }
            .padding(.bottom, 60)
        }
        .scrollGrundAus()
        .scrollIndicators(.hidden)
        .ignoresSafeArea(edges: .top)
        .background(RueckblickFarbe.grund.ignoresSafeArea())
        .overlay(alignment: .top) { leiste }
        .environment(\.colorScheme, .dark)
        .fullScreenCover(item: $tag) { t in TagesRueckblickSeite(reise: aktuell, tag: t.id, ausReiseRueckblick: true).environment(modell) }
        .fullScreenCover(isPresented: $story) {
            ReiseStory(rb: r, mitreisende: mitreisende, beobachter: beobachter, pdf: { story = false; pdf = true },
                       tagOeffnen: { k in story = false; tag = TagWahl(id: k) })
        }
        .sheet(isPresented: $pdf) { ReisePDFBlatt(rb: r, mitreisende: mitreisende, beobachter: beobachter) }
    }

    // MARK: Teile

    /// Obere Leiste (`.rc-bar`): links „PDF“ und „▶ Als Story“, × rechts
    private var leiste: some View {
        HStack(spacing: 8) {
            if !beobachter {
                Button { pdf = true } label: {
                    Text("PDF").font(.system(size: 14, weight: .semibold)).padding(.horizontal, 14).frame(height: 40)
                }
                .buttonStyle(FlaechenStil())
                .glassEffect(.regular.interactive(), in: Capsule())
                .accessibilityLabel("Als PDF sichern")
            }
            Button { story = true } label: {
                Label("Als Story", systemImage: "play.fill").font(.system(size: 14, weight: .semibold))
                    .labelStyle(.titleAndIcon).padding(.horizontal, 14).frame(height: 40)
            }
            .buttonStyle(FlaechenStil())
            .glassEffect(.regular.interactive(), in: Capsule())
            Spacer()
            // × immer oben rechts (Prüfliste apple/README.md Punkt 1; Web hat es links)
            Button { schliessen() } label: {
                Image(systemName: "xmark").font(.system(size: 16, weight: .medium)).frame(width: 40, height: 40)
            }
            .buttonStyle(FlaechenStil())
            .glassEffect(.regular.interactive(), in: Circle())
            .accessibilityLabel("Schließen")
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.top, 4)
    }

    /// Titel über fast den ganzen Bildschirm (`.rc-hero`, min. 84 % der Höhe): Foto oder Lichter, Überzeile,
    /// großer Name, Zeitraum, Tage/Mitreisende und sechs Zahlen (sofort, ohne Hochzählen – BEWEGUNG.md 8.2)
    private func kopf(_ r: ReiseRueckblick) -> some View {
        let name = aktuell.name.isEmpty ? "Reise" : aktuell.name
        let gross: CGFloat = name.count > 14 ? 44 : name.count > 7 ? 58 : 86
        let n = r.zahlen.tage
        return VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 0)
            RueckblickKick(text: "Rückblick · Reise")
            Text(name)
                .font(.system(size: gross, weight: .semibold))
                .tracking(-gross * 0.05)
                .lineLimit(2).minimumScaleFactor(0.6)
                .rueckblickGlanz(RueckblickFarbe.blau)
                .padding(.top, 14)
            Text(r.zeitraum).font(.system(size: 22, weight: .semibold)).padding(.top, 2)
            Text(([n == 1 ? "1 Tag" : "\(n) Tage"] + (mitreisende.isEmpty ? [] : ["mit " + mitreisende.joined(separator: ", ")])).joined(separator: " · "))
                .font(.system(size: 15)).foregroundStyle(.white.opacity(0.66)).padding(.top, 6)
            zahlen(r.zahlen).padding(.top, 22)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 22)
        .padding(.bottom, 34)
        .frame(maxWidth: .infinity, alignment: .leading)
        .containerRelativeFrame(.vertical) { h, _ in h * 0.84 }
        .background {
            ZStack {
                if let f = r.titelFoto {
                    FotoFlaeche(quelle: .reise(reise: aktuell.id, foto: f), kante: nil)
                    RueckblickLichter().opacity(0.55).blendMode(.screen)
                } else {
                    RueckblickLichter()
                }
                LinearGradient(stops: [.init(color: RueckblickFarbe.grund.opacity(0.15), location: 0),
                                       .init(color: RueckblickFarbe.grund.opacity(0.1), location: 0.35),
                                       .init(color: RueckblickFarbe.grund.opacity(0.75), location: 0.72),
                                       .init(color: RueckblickFarbe.grund, location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
            .clipped()
        }
    }

    private func zahlen(_ z: ReiseZahlen) -> some View {
        let felder: [(String, String)] = [
            ("\(z.orte)", z.orte == 1 ? "besuchter Ort" : "besuchte Orte"),
            (z.km > 0 ? "≈ \(z.km.formatted())" : "–", "km unterwegs"),
            ("\(z.fotos)", z.fotos == 1 ? "Foto" : "Fotos"),
            z.fluege > 0 ? (z.flugKm.formatted(), (z.fluege == 1 ? "Flug" : "\(z.fluege) Flüge") + " · km") : ("\(z.ziele)", z.ziele == 1 ? "Ziel" : "Ziele"),
            ("\(z.tage)", z.tage == 1 ? "Tag" : "Tage"),
            ("\(z.lieblinge)", z.lieblinge == 1 ? "Lieblingsort" : "Lieblingsorte")
        ]
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
            ForEach(felder.indices, id: \.self) { i in RueckblickZahl(wert: felder[i].0, text: felder[i].1) }
        }
    }

    /// Abschnitts-Überschrift (`.rc-h`): groß, Zahl klein und grau daneben
    private func ueberschrift(_ t: String, _ n: Int?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(t).font(.system(size: 26, weight: .semibold)).tracking(-0.5)
            if let n { Text("\(n)").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white.opacity(0.5)) }
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 4)
    }

    private func tage(_ r: ReiseRueckblick) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ueberschrift("Tage", r.tage.count)
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(r.tage, id: \.tag.schluessel) { t in
                        Button { tag = TagWahl(id: t.tag.schluessel) } label: { tagKachel(t) }
                            .buttonStyle(.plain)
                            .disabled(TagesRueckblick.zukunft(t.tag.schluessel, heute: heuteSchluessel()))
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, 18)
            }
            .scrollGrundAus()
            .scrollTargetBehavior(.viewAligned)
            .scrollIndicators(.hidden)
            .padding(.horizontal, -18)
        }
    }

    /// Tag als hohe Kachel (`.trc-day`, 132 × 172): Foto oder Tagesfarbe ins Dunkle, unten „Tag n“ und Highlight/Ziel
    private func tagKachel(_ t: TagesRueckblick) -> some View {
        let unter = t.highlight ?? aktuell.tagZiel[t.tag.schluessel].flatMap { z in aktuell.planZiele.first { $0.gespeicherteId == z }?.name }
            ?? t.stationen.first?.ort.name ?? Datum.kurz(t.tag.schluessel)
        return ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [Farbe.tag(t.tag.nummer).mix(with: .black, by: 0.3), Color(hex: 0x11151C)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            if let f = t.titelFoto {
                FotoFlaeche(quelle: .reise(reise: aktuell.id, foto: f), kante: 240)
            }
            LinearGradient(stops: [.init(color: .clear, location: 0.4), .init(color: .black.opacity(0.72), location: 1)],
                           startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 2) {
                Text("Tag \(t.tag.nummer)").font(.system(size: 15, weight: .semibold))
                Text(unter).font(.system(size: 12, weight: .medium)).opacity(0.8).lineLimit(1)
            }
            .foregroundStyle(.white)
            .padding(10)
        }
        .frame(width: 132, height: 172)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func lieblinge(_ r: ReiseRueckblick) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ueberschrift("Lieblingsorte", r.lieblinge.count).padding(.bottom, 6)
            ForEach(Array(r.lieblinge.prefix(12)), id: \.ort.id) { l in
                Button {
                    if let k = l.tag { tag = TagWahl(id: k) }
                } label: {
                    RueckblickLieblingZeile(reiseId: aktuell.id, ort: l.ort, stufe: l.stufe, foto: aktuell.fotos(l.ort.id).first)
                }
                .buttonStyle(.plain)
            }
            if r.lieblinge.count > 12 {
                Text("und \(r.lieblinge.count - 12) weitere").font(.system(size: 14)).foregroundStyle(.white.opacity(0.5))
            }
        }
    }

    @ViewBuilder private func tagebuch(_ r: ReiseRueckblick) -> some View {
        let jd = r.tage.filter { $0.tagebuch != nil }
        if !jd.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                ueberschrift("Tagebuch", nil).padding(.bottom, 6)
                ForEach(jd, id: \.tag.schluessel) { t in
                    Button { tag = TagWahl(id: t.tag.schluessel) } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Tag \(t.tag.nummer) · \(ReiseRueckblick.tagTitel(t.tag.schluessel))".uppercased())
                                .font(.system(size: 12, weight: .semibold)).tracking(0.7).foregroundStyle(.white.opacity(0.55))
                            Text(Self.kurz(t.tagebuch ?? "", 220)).font(.system(size: 15)).lineSpacing(3).foregroundStyle(.white)
                                .multilineTextAlignment(.leading)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// Abschluss (`.rc-next`): „Ende des Rückblicks · Zurück zur Reise“ mit blauem Haken
    private var ende: some View {
        Button { schliessen() } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("ENDE DES RÜCKBLICKS").font(.system(size: 12, weight: .semibold)).tracking(1).foregroundStyle(.white.opacity(0.6))
                    Text("Zurück zur Reise").font(.system(size: 20, weight: .semibold))
                }
                Spacer()
                Image(systemName: "checkmark").font(.system(size: 18, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .background(RueckblickFarbe.blau, in: Circle())
                    .shadow(color: RueckblickFarbe.blau.opacity(0.7), radius: 11)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 20).padding(.vertical, 18)
            .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    /// Text auf ganze Wörter kürzen (`slice(0, 217).replace(/\s+\S*$/, "")+" …"`)
    static func kurz(_ s: String, _ n: Int) -> String {
        guard s.count > n else { return s }
        var t = String(s.prefix(n - 3))
        if let r = t.range(of: "\\s+\\S*$", options: .regularExpression) { t.removeSubrange(r) }
        return t + " …"
    }
}
