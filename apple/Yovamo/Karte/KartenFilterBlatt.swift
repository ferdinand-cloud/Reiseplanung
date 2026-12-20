import SwiftUI
import YovamoKern

/// Auswahl am ⌄ eines Knopfs im Karten-Menü (Web `lfOpen`, #laySub, 20-karte-aufbau.js): zweiter Bereich von unten über dem
/// Karten-Menü, Titel wie der Knopf („ÖPNV“, „Gemerkt“, „Cafés, Lokale & Sehenswertes“), × rechts. Darin Abschnitt
/// „Verkehrsmittel“ bzw. „Kategorien“ als Insel: oben Hinweis + **Alle** · **Keine**, darunter Kapseln mit Farbpunkt und Anzahl
/// zum An-/Ausschalten. ÖPNV zusätzlich „Linien im Bild“ (Kapseln in Linienfarbe) und Leihrad.
/// Abgleich 16.12.2026: vorher Apple-Menü mit Häkchen am Knopf – Ferdinand: „Menüs, die nicht so aussehen wie in der Web“.
struct KartenFilterDaten: Identifiable {
    struct Eintrag: Identifiable {
        /// Schlüssel; mehrere Teile mit „+“ (z. B. Verkehrsmittel mit mehreren MOTIS-Arten)
        let schluessel: String
        let name: String
        var farbe: Color = Farbe.leise
        var anzahl: Int?
        /// Symbol statt Farbpunkt in der Schalter-Zeile (Kategorien)
        var symbol: String?
        var id: String { schluessel }
        var teile: Set<String> { Set(schluessel.split(separator: "+").map(String.init)) }
    }
    let id: String
    let titel: String
    let abschnitt: String
    var hinweis: String?
    let liste: Binding<String>
    let eintraege: [Eintrag]
    /// Einträge als Zeilen mit Schalter Ein/Aus statt Kapseln (ÖPNV, Gemerkt, Cafés …, Ferdinand 16.12.2026)
    var alsSchalter = false
    var weitereTitel: String?
    var weitere: [Eintrag] = []
    var zusatz: (titel: String, symbol: String, an: Binding<Bool>)?
}

struct KartenFilterBlatt: View {
    let d: KartenFilterDaten
    @State private var linienSeite = false
    /// eigene Kopie: ein Binding allein lässt den Bereich beim Umschalten nicht sicher neu zeichnen
    @State private var wert: String
    @State private var zusatzAn: Bool

    init(d: KartenFilterDaten) {
        self.d = d
        _wert = State(initialValue: d.liste.wrappedValue)
        _zusatzAn = State(initialValue: d.zusatz?.an.wrappedValue ?? false)
    }

    private var aus: Set<String> { KartenFilter.menge(wert) }
    private func setzen(_ m: Set<String>) {
        wert = KartenFilter.text(m)
        d.liste.wrappedValue = wert
    }

    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: linienSeite ? (d.weitereTitel ?? "") : d.titel) {
                if linienSeite {
                    Button { withAnimation(Bewegung.bereich) { linienSeite = false } } label: {
                        Image(systemName: "chevron.left").font(.system(size: 15, weight: .semibold)).foregroundStyle(Farbe.text)
                    }
                    .buttonStyle(.glass).buttonBorderShape(.circle).tint(Farbe.text)
                    .accessibilityLabel("Zurück")
                }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if linienSeite {
                        abschnitt(titel: "Linien", hinweis: nil, eintraege: d.weitere)
                    } else {
                        abschnitt(titel: d.abschnitt, hinweis: d.hinweis, eintraege: d.eintraege, schalter: d.alsSchalter)
                        if let w = d.weitereTitel, !d.weitere.isEmpty {
                            Button { withAnimation(Bewegung.bereich) { linienSeite = true } } label: {
                                HStack {
                                    Text(w).foregroundStyle(Farbe.text)
                                    Spacer()
                                    Text("\(d.weitere.filter { !aus.contains($0.schluessel) }.count) von \(d.weitere.count)")
                                        .foregroundStyle(Farbe.leise)
                                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Farbe.leise)
                                }
                                .font(.system(size: 15.5))
                                .padding(.horizontal, 14).frame(height: 50)
                                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .padding(.top, 6)
                        }
                        if let z = d.zusatz {
                            Toggle(isOn: Binding(get: { zusatzAn }, set: { zusatzAn = $0; z.an.wrappedValue = $0 })) { Label(z.titel, systemImage: z.symbol).foregroundStyle(Farbe.text) }
                                .font(.system(size: 15.5))
                                .padding(.horizontal, 14).frame(height: 50)
                                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                                .padding(.top, 6)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)   // Überschrift klebte am Kopf (IMG_3583)
                .padding(.bottom, 16)
                .transition(.opacity)
            }
            .weicheKante()
        }
        .background(Color(.systemGroupedBackground))
        .presentationDetents([.medium])
        .blattGrund()
        .presentationDragIndicator(.visible)
    }

    private func abschnitt(titel: String, hinweis: String?, eintraege: [KartenFilterDaten.Eintrag], schalter: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            // Ohne Hinweistext stehen „Alle · Keine“ rechts neben der Überschrift (Ferdinand 20.12.2026, IMG_3583: allein in der
            // ersten Zeile des Blocks wirkten sie verrutscht); mit Hinweis wie Web in der ersten Zeile des Blocks
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                Text(titel).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Farbe.leise)
                Spacer(minLength: 0)
                if hinweis == nil { alleKeine(eintraege) }
            }
            .padding(.horizontal, 4)
            VStack(alignment: .leading, spacing: 12) {
                if let hinweis {
                    HStack(spacing: 16) {
                        Text(hinweis).font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                        Spacer(minLength: 0)
                        alleKeine(eintraege)
                    }
                }
                if eintraege.isEmpty {
                    Text("Näher heranzoomen, um den ÖPNV in diesem Kartenausschnitt zu sehen.")
                        .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                } else if schalter {
                    VStack(spacing: 0) {
                        ForEach(Array(eintraege.enumerated()), id: \.element.id) { i, e in
                            if i > 0 { Divider().padding(.leading, 18) }
                            schalterZeile(e)
                        }
                    }
                } else {
                    FlussLayout(abstand: 8) {
                        ForEach(eintraege) { e in kapsel(e) }
                    }
                }
            }
            .padding(14)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
        }
    }

    @ViewBuilder private func alleKeine(_ eintraege: [KartenFilterDaten.Eintrag]) -> some View {
        Group {
            Button("Alle") { setzen(aus.subtracting(eintraege.flatMap(\.teile))) }
            Button("Keine") { setzen(aus.union(eintraege.flatMap(\.teile))) }
        }
        .font(.system(size: 15, weight: .semibold))
        .foregroundStyle(Farbe.akzent)
        .buttonStyle(.plain)
    }

    /// Zeile mit Farbpunkt, Name, Anzahl und Schalter Ein/Aus (Apple-Einstellungen-Art)
    private func schalterZeile(_ e: KartenFilterDaten.Eintrag) -> some View {
        let an = e.teile.isDisjoint(with: aus)
        return Toggle(isOn: Binding(get: { an }, set: { setzen($0 ? aus.subtracting(e.teile) : aus.union(e.teile)) })) {
            HStack(spacing: 10) {
                if let sy = e.symbol {
                    Image(systemName: sy).font(.system(size: 15, weight: .light)).foregroundStyle(Farbe.leise).frame(width: 22)
                } else {
                    Circle().fill(e.farbe).frame(width: 8, height: 8)
                }
                Text(e.name).foregroundStyle(Farbe.text).lineLimit(1)
                if let n = e.anzahl { Text("\(n)").foregroundStyle(Farbe.leise) }
            }
            .font(.system(size: 15.5))
        }
        .frame(minHeight: 44)
    }

    /// Kapsel wie Web `.pc button`: Farbpunkt, Name, Anzahl; aus = blass
    private func kapsel(_ e: KartenFilterDaten.Eintrag) -> some View {
        let an = e.teile.isDisjoint(with: aus)
        return Button {
            setzen(an ? aus.union(e.teile) : aus.subtracting(e.teile))
        } label: {
            HStack(spacing: 6) {
                Circle().fill(e.farbe).frame(width: 8, height: 8)
                Text(e.name).foregroundStyle(Farbe.text).lineLimit(1)
                if let n = e.anzahl { Text("\(n)").foregroundStyle(Farbe.leise) }
            }
            .font(.system(size: 14.5))
            .padding(.horizontal, 12).frame(height: 34)
            .background(Farbe.feld, in: Capsule())
            .opacity(an ? 1 : 0.45)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: an)
        .accessibilityAddTraits(an ? .isSelected : [])
    }
}
