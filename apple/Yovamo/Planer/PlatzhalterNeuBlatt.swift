import SwiftUI
import YovamoKern

/// Platzhalter anlegen (Vorbild Anlegen-Bereich in 17b-platzhalter.js, Entwurf C vom 07.12.2026):
/// fünf Vorlagen als runde Knöpfe, eigener Name (behält das Symbol der gewählten Vorlage), Uhrzeit,
/// gemerkte Orte als erste Alternativen ankreuzen. Hauptaktion unten volle Breite.
struct PlatzhalterNeuBlatt: View {
    let reise: Reise
    let tag: String
    let anlegen: (ReiseAenderung) -> Void
    @Environment(\.dismiss) private var schliessen
    @State private var vorlage = "mi"
    @State private var name = ""
    @State private var mitZeit = false
    @State private var zeit = Calendar.current.date(bySettingHour: 12, minute: 30, second: 0, of: Date()) ?? Date()
    @State private var gewaehlt: [String] = []

    private var titel: String {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return n.isEmpty ? (PlatzhalterVorlage.zu(vorlage)?.name ?? "Platzhalter") : n
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    HStack(alignment: .top, spacing: 4) {
                        ForEach(PlatzhalterVorlage.alle) { v in
                            Button { vorlage = v.id } label: { vorlageKnopf(v) }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(vorlage == v.id ? .isSelected : [])
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)

                    Insel {
                        TextField((PlatzhalterVorlage.zu(vorlage)?.name ?? "Platzhalter") + " – oder eigener Name", text: $name)
                            .font(.system(size: 16))
                            .padding(.horizontal, 16).frame(height: 48)
                        InselLinie()
                        Toggle(isOn: $mitZeit.animation()) {
                            Text("Uhrzeit").font(.system(size: 16)).foregroundStyle(Farbe.text)
                        }
                        .padding(.horizontal, 16).frame(height: 48)
                        if mitZeit {
                            InselLinie()
                            DatePicker("Um", selection: $zeit, displayedComponents: .hourAndMinute)
                                .font(.system(size: 16))
                                .padding(.horizontal, 16).frame(height: 48)
                        }
                    }

                    let liste = passendeGemerkte
                    if !liste.isEmpty {
                        Text("Gleich Alternativen aus Gemerkt wählen")
                            .font(.system(size: 13.5, weight: .medium)).foregroundStyle(Farbe.leise)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4).padding(.top, 6)
                        Insel {
                            ForEach(Array(liste.enumerated()), id: \.element.id) { i, o in
                                if i > 0 { InselLinie() }
                                Button { umschalten(o.id) } label: {
                                    HStack(spacing: 0) {
                                        InselZeile(titel: o.name.isEmpty ? "Ohne Namen" : o.name, unter: KategorieName.text(o) ?? o.adresse, pfeil: false) {
                                            SymbolKreis(symbol: Kategorie.symbol(o))
                                        }
                                        Image(systemName: gewaehlt.contains(o.id) ? "checkmark.circle.fill" : "circle")
                                            .font(.system(size: 21))
                                            .foregroundStyle(gewaehlt.contains(o.id) ? Farbe.akzent : Farbe.leise)
                                            .padding(.trailing, 14)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(gewaehlt.contains(o.id) ? .isSelected : [])
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }
            .scrollGrundAus()
            .background(Farbe.grund)
            .toolbar(.hidden, for: .navigationBar)
            // Web: Bereich mit Titel mittig, × rechts, Hauptaktion „Hinzufügen“ unten volle Breite
            .safeAreaInset(edge: .top, spacing: 8) {
                BereichKopf(titel: "Platzhalter", untertitel: untertitel) { Color.clear.frame(width: 44, height: 44) }
                    .padding(.top, 14)
            }
            .safeAreaInset(edge: .bottom) {
                HauptAktion(titel: "Hinzufügen") {
                    anlegen(.platzhalterNeu(id: ReiseBearbeiten.neueId("s"), tag: tag, vorlage: vorlage, name: name,
                                            uhrzeit: mitZeit ? Self.uhr(zeit) : nil, alternativen: gewaehlt))
                    schliessen()
                }
            }
        }
        .bereich(nurHoch: true)
        .sensoryFeedback(.selection, trigger: vorlage)
    }

    private var untertitel: String {
        let n = reise.tage.first { $0.schluessel == tag }?.nummer
        return (n.map { "Tag \($0) · " } ?? "") + Datum.kurz(tag)
    }

    /// Gemerkte Orte, die zur Vorlage passen (Web `slotCands` gefiltert, höchstens 8)
    private var passendeGemerkte: [Ort] {
        let alle = GemerktBlatt.liste(reise, tag)
        guard let v = PlatzhalterVorlage.zu(vorlage) else { return Array(alle.prefix(8)) }
        let ok = [v.kategorie] + (v.kategorie == "event" ? ["bar", "erlebnis", "kultur"] : ["essen", "cafe", "bar"])
        return Array(alle.filter { ok.contains($0.kategorie) }.prefix(8))
    }

    /// „Mittag-⏎essen“, „Abend-⏎programm“ (fester Umbruch an der Wortfuge)
    static func getrennt(_ n: String) -> String {
        for teil in ["programm", "essen", "stück"] where n.hasSuffix(teil) && n.count > teil.count {
            return String(n.dropLast(teil.count)) + "-\n" + teil
        }
        return n
    }

    private func vorlageKnopf(_ v: PlatzhalterVorlage) -> some View {
        let an = vorlage == v.id
        return VStack(spacing: 6) {
            Image(systemName: PlatzhalterBlatt.symbol(vorlage: v.id))
                .font(.system(size: 18))
                .foregroundStyle(an ? Farbe.aufAkzent : Farbe.text)
                .frame(width: 50, height: 50)
                .background(an ? AnyShapeStyle(Farbe.akzent) : AnyShapeStyle(Color(uiColor: .secondarySystemGroupedBackground)), in: Circle())
            // Web trennt lange Namen („Abend-programm“). iOS übergeht weiche Trennstriche und trennte auf dem SE
            // „Mittages-sen“ (Rundgang 21.12.2026): passt der Name nicht in eine Zeile, fester Umbruch an der Wortfuge
            ViewThatFits(in: .horizontal) {
                Text(v.name).lineLimit(1).fixedSize()
                Text(Self.getrennt(v.name)).lineLimit(2)
            }
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(Farbe.text)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    private func umschalten(_ id: String) {
        if let i = gewaehlt.firstIndex(of: id) { gewaehlt.remove(at: i) } else { gewaehlt.append(id) }
    }

    /// „HH:MM“ in der Ortszeit des Geräts (wie `times` der Web-App)
    static func uhr(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
    }
}
