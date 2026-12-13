import SwiftUI
import FirebaseAuth
import YovamoKern

/// Reise-Rückblick: ganze Reise auf einer Seite (19-start-rueckblick.js `trcHTML`): großes Titelbild mit Name und Zeitraum,
/// Zahlen (sofort, ohne Hochzählen – BEWEGUNG.md 8.2), Tage als Kacheln (Tipp = Tagesrückblick des Planers),
/// Lieblingsorte, Tagebuch. Oben „Als Story“ und (nur Reisende) „PDF“.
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
    private var ich: String { Auth.auth().currentUser?.uid ?? "" }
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
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    kopf(r)
                    Group {
                        zahlen(r.zahlen)
                        if !r.tage.isEmpty { tage(r) }
                        if !r.lieblinge.isEmpty { lieblinge(r) }
                        tagebuch(r)
                        Button { schliessen() } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Ende des Rückblicks").font(.system(size: 13)).foregroundStyle(Farbe.leise)
                                    Text("Zurück zur Reise").font(.system(size: 17, weight: .semibold)).foregroundStyle(Farbe.text)
                                }
                                Spacer()
                                Image(systemName: "checkmark").foregroundStyle(Farbe.akzent)
                            }
                            .padding(16)
                            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 16)
                }
                .padding(.bottom, 40)
            }
            .ignoresSafeArea(edges: .top)
            .background(Farbe.grund)
            .scrollIndicators(.hidden)
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    if !beobachter {
                        Button { pdf = true } label: { Text("PDF") }
                            .accessibilityLabel("Als PDF sichern")
                    }
                    Button { story = true } label: { Label("Als Story", systemImage: "play.fill") }
                        .labelStyle(.titleAndIcon)
                    Button(role: .close) { schliessen() }
                }
            }
            .sheet(item: $tag) { t in TagesRueckblickSeite(reise: aktuell, tag: t.id).environment(modell) }
            .fullScreenCover(isPresented: $story) {
                ReiseStory(rb: r, mitreisende: mitreisende, beobachter: beobachter) { story = false; pdf = true }
            }
            .sheet(isPresented: $pdf) { ReisePDFBlatt(rb: r, mitreisende: mitreisende, beobachter: beobachter) }
        }
    }

    // MARK: Teile

    private func kopf(_ r: ReiseRueckblick) -> some View {
        ZStack(alignment: .bottomLeading) {
            if let f = r.titelFoto {
                FotoFlaeche(quelle: .reise(reise: aktuell.id, foto: f), kante: nil)
                    .overlay(LinearGradient(colors: [.clear, .black.opacity(0.65)], startPoint: .center, endPoint: .bottom))
            } else {
                LinearGradient(colors: [Farbe.akzent.opacity(0.35), Farbe.grund], startPoint: .top, endPoint: .bottom)
            }
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Circle().fill(Farbe.akzent).frame(width: 7, height: 7)
                    Text("Rückblick · Reise").font(.system(size: 13, weight: .semibold)).textCase(.uppercase)
                }
                .opacity(0.9)
                Text(aktuell.name.isEmpty ? "Reise" : aktuell.name)
                    .font(.system(size: aktuell.name.count > 14 ? 40 : 54, weight: .heavy))
                    .lineLimit(2)
                    .minimumScaleFactor(0.6)
                Text(r.zeitraum).font(.system(size: 17, weight: .medium))
                let n = r.zahlen.tage
                Text(([n == 1 ? "1 Tag" : "\(n) Tage"] + (mitreisende.isEmpty ? [] : ["mit " + mitreisende.joined(separator: ", ")])).joined(separator: " · "))
                    .font(.system(size: 15)).opacity(0.85)
            }
            .foregroundStyle(r.titelFoto == nil ? Farbe.text : .white)
            .shadow(color: r.titelFoto == nil ? .clear : .black.opacity(0.35), radius: 6, y: 1)
            .padding(.horizontal, 20)
            .padding(.bottom, 22)
        }
        .frame(height: 440)
        .frame(maxWidth: .infinity)
        .clipped()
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
        return LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(felder.indices, id: \.self) { i in
                VStack(alignment: .leading, spacing: 2) {
                    Text(felder[i].0).font(.system(size: 28, weight: .bold)).foregroundStyle(Farbe.text).lineLimit(1).minimumScaleFactor(0.6)
                    Text(felder[i].1).font(.system(size: 13)).foregroundStyle(Farbe.leise)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18))
            }
        }
        .padding(.top, -10)
    }

    private func ueberschrift(_ t: String, _ n: Int?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(t).font(.system(size: 22, weight: .bold)).foregroundStyle(Farbe.text)
            if let n { Text("\(n)").font(.system(size: 15)).foregroundStyle(Farbe.leise) }
        }
    }

    private func tage(_ r: ReiseRueckblick) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ueberschrift("Tage", r.tage.count)
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(r.tage, id: \.tag.schluessel) { t in
                        Button { tag = TagWahl(id: t.tag.schluessel) } label: { tagKachel(t) }
                            .buttonStyle(.plain)
                            .disabled(TagesRueckblick.zukunft(t.tag.schluessel, heute: heuteSchluessel()))
                    }
                }
                .padding(.horizontal, 16)
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -16)
        }
    }

    private func tagKachel(_ t: TagesRueckblick) -> some View {
        let unter = t.highlight ?? aktuell.tagZiel[t.tag.schluessel].flatMap { z in aktuell.planZiele.first { $0.gespeicherteId == z }?.name }
            ?? t.stationen.first?.ort.name ?? Datum.kurz(t.tag.schluessel)
        return ZStack(alignment: .bottomLeading) {
            if let f = t.titelFoto {
                FotoFlaeche(quelle: .reise(reise: aktuell.id, foto: f), kante: 240)
                    .overlay(LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .center, endPoint: .bottom))
            } else {
                Farbe.tag(t.tag.nummer).opacity(0.85)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text("Tag \(t.tag.nummer)").font(.system(size: 16, weight: .bold))
                Text(unter).font(.system(size: 12.5)).lineLimit(1)
            }
            .foregroundStyle(.white)
            .padding(10)
        }
        .frame(width: 128, height: 168)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(alignment: .topLeading) {
            Capsule().fill(Farbe.tag(t.tag.nummer)).frame(width: 22, height: 4).padding(10)
        }
    }

    private func lieblinge(_ r: ReiseRueckblick) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ueberschrift("Lieblingsorte", r.lieblinge.count)
            ForEach(Array(r.lieblinge.prefix(12)), id: \.ort.id) { l in
                Button {
                    if let k = l.tag { tag = TagWahl(id: k) }
                } label: {
                    HStack(spacing: 12) {
                        if let f = aktuell.fotos(l.ort.id).first {
                            FotoKachel(reise: aktuell.id, foto: f, kante: 52)
                        } else {
                            SymbolKreis(symbol: Kategorie.symbol(l.ort), groesse: 52)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(l.ort.name).font(.system(size: 15.5, weight: .semibold)).foregroundStyle(Farbe.text)
                            if let k = KategorieName.text(l.ort) { Text(k).font(.system(size: 13)).foregroundStyle(Farbe.leise) }
                        }
                        Spacer()
                        Text(Bewertung.name(l.stufe) ?? "").font(.system(size: 12, weight: .semibold))
                            .padding(.horizontal, 9).padding(.vertical, 4)
                            .background(Farbe.feld, in: Capsule())
                            .foregroundStyle(Farbe.text)
                    }
                    .padding(10)
                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18))
                }
                .buttonStyle(.plain)
            }
            if r.lieblinge.count > 12 {
                Text("und \(r.lieblinge.count - 12) weitere").font(.system(size: 14)).foregroundStyle(Farbe.leise)
            }
        }
    }

    @ViewBuilder private func tagebuch(_ r: ReiseRueckblick) -> some View {
        let jd = r.tage.filter { $0.tagebuch != nil }
        if !jd.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                ueberschrift("Tagebuch", nil)
                ForEach(jd, id: \.tag.schluessel) { t in
                    Button { tag = TagWahl(id: t.tag.schluessel) } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Tag \(t.tag.nummer) · \(ReiseRueckblick.tagTitel(t.tag.schluessel))").font(.system(size: 13)).foregroundStyle(Farbe.leise)
                            Text(Self.kurz(t.tagebuch ?? "", 220)).font(.system(size: 15.5)).italic().foregroundStyle(Farbe.text)
                                .multilineTextAlignment(.leading)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    /// Text auf ganze Wörter kürzen (`slice(0, 217).replace(/\s+\S*$/, "")+" …"`)
    static func kurz(_ s: String, _ n: Int) -> String {
        guard s.count > n else { return s }
        var t = String(s.prefix(n - 3))
        if let r = t.range(of: "\\s+\\S*$", options: .regularExpression) { t.removeSubrange(r) }
        return t + " …"
    }
}
