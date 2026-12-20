import SwiftUI
import YovamoKern

/// Plan bei „Alle Tage“ (Vorbild Web `renderAllDays`, 16-tagesplan-planer-fotos.js): Kopf „Alle Tage“ mit
/// „n Tage · n Stopps · n besucht“, darunter je Tag ein Abschnitt: Tagkreis, Datum (+ „Heute“), „n besucht · n offen“
/// bzw. „noch nichts besucht“/„noch leer“, Pfeil (Antippen öffnet den Tag), Highlight, besuchte Orte, Tagebuch.
/// Einstieg: Karten-Bereich „Plan“, wenn auf der Karte „Alle Tage“ gewählt ist.
struct AlleTageSeite: View {
    let reise: Reise
    let beobachter: Bool
    /// Tag antippen: Karte und Plan auf diesen Tag stellen
    let tagOeffnen: (String) -> Void
    /// im Karten-Bereich: × schließt den Bereich
    var schliessen: (() -> Void)?

    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @Environment(\.xImKopf) private var xImKopf
    @State private var ort: Ort?
    @State private var ortTag = ""

    private var aktuell: Reise { modell?.reise ?? reise }
    private var nurLesen: Bool { beobachter || modell?.darfSchreiben == false }

    private func stopps(_ k: String) -> [Ort] { aktuell.echteStopps(k) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                kopf
                ForEach(aktuell.tage) { t in abschnitt(t) }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .scrollGrundAus()
        .scrollIndicators(.hidden)
        .sheet(item: $ort) { o in OrtBlatt(reise: aktuell, ort: o, tag: ortTag).environment(modell) }
    }

    private var kopf: some View {
        let alle = aktuell.tage.flatMap { stopps($0.schluessel) }
        let besucht = alle.filter { aktuell.erledigt($0.id) }.count
        let n = aktuell.tage.count
        var unter = "\(n) \(n == 1 ? "Tag" : "Tage") · \(alle.count) \(alle.count == 1 ? "Stopp" : "Stopps")"
        if besucht > 0 { unter += " · \(besucht) besucht" }
        return HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Alle Tage").font(.system(size: 16.5, weight: .medium)).foregroundStyle(Farbe.text)
                Text(unter).font(.system(size: 14)).foregroundStyle(Farbe.leise).contentTransition(.numericText())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let schliessen, !xImKopf {
                Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text)
                    .buttonStyle(.glass).buttonBorderShape(.circle).controlSize(.large)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
    }

    private func abschnitt(_ t: Tag) -> some View {
        let k = t.schluessel
        let ids = stopps(k)
        let fertig = ids.filter { aktuell.erledigt($0.id) }
        let heute = k == heuteSchluessel()
        var unter = fertig.isEmpty ? (ids.isEmpty ? "noch leer" : "noch nichts besucht") : "\(fertig.count) besucht"
        if ids.count > fertig.count && !nurLesen { unter += " · \(ids.count - fertig.count) offen" }
        return Insel {
            Button { tagOeffnen(k) } label: {
                HStack(spacing: 12) {
                    TagKreis(nummer: t.nummer, groesse: 30)
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 6) {
                            Text(TagWahlMenue.kurzesDatum(t)).font(.system(size: 15.5, weight: .semibold)).foregroundStyle(Farbe.text)
                            if heute {
                                Text("Heute").font(.system(size: 11.5, weight: .semibold)).foregroundStyle(Farbe.akzent)
                                    .padding(.horizontal, 7).padding(.vertical, 2)
                                    .background(Farbe.akzent.opacity(0.12), in: Capsule())
                            }
                        }
                        Text(unter).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).contentTransition(.numericText())
                    }
                    Spacer(minLength: 4)
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise)
                }
                .padding(.horizontal, 14).padding(.vertical, 11)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(TagWahlMenue.kurzesDatum(t)), \(unter). Tag öffnen")
            if let hl = aktuell.tagesHighlight(k) {
                InselLinie()
                HStack(spacing: 6) {
                    Image(systemName: "star.fill").font(.system(size: 12)).foregroundStyle(Color(hex: 0xF5B400))
                    Text("Highlight: ").foregroundStyle(Farbe.leise) + Text(hl).foregroundStyle(Farbe.text).bold()
                }
                .font(.system(size: 14))
                .padding(.horizontal, 14).padding(.vertical, 9)
            }
            ForEach(fertig) { o in
                InselLinie()
                Button { ortTag = k; ort = o } label: {
                    StoppZeile(ort: o, reise: aktuell)
                        .padding(.horizontal, 14).padding(.vertical, 6)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            if let text = aktuell.tagebuch(k) {
                InselLinie()
                Text(text)
                    .font(.system(size: 14))
                    .foregroundStyle(Farbe.leise)
                    .padding(.horizontal, 14).padding(.vertical, 10)
            }
        }
    }
}
