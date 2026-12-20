import SwiftUI
import YovamoKern

/// „Spots gruppieren“ / „Gruppe am Tag“ (Web `openDgPop`/`renderDgPop`, 17-wunschliste-reise.js) als Bereich von unten:
/// Name, Hinweis, Spots des Tages zum An-/Abwählen, Hauptaktion „Gruppieren · n Spots“ bzw. „Speichern · n Spots“,
/// bei bestehender Gruppe „Gruppe auflösen“ (rot, Rückfrage).
struct GruppeAmTagBlatt: View {
    let reise: Reise
    let tag: String
    /// bestehende Gruppe am Tag (Bearbeiten), nil = neu gruppieren
    let gruppe: String?
    let fertig: (ReiseAenderung) -> Void
    @State private var name: String
    @State private var gewaehlt: Set<String>
    @State private var aufloesenFragen = false
    @FocusState private var nameFokus: Bool
    @Environment(\.dismiss) private var schliessen

    /// `ausgehend`: Spot, von dem aus gruppiert wird (Ortskarte › „Am Tag gruppieren“)
    init(reise: Reise, tag: String, gruppe: String?, ausgehend: String? = nil, fertig: @escaping (ReiseAenderung) -> Void) {
        self.reise = reise
        self.tag = tag
        self.fertig = fertig
        var sel = Set<String>()
        var n = ""
        var g = gruppe
        if let gid = gruppe, let gn = reise.gruppenName(gid) {
            sel = Set(reise.tagesGruppeMitglieder(tag, gid))
            n = gn
        } else {
            g = nil
            // Vorschlag wie Web: vorhandene Reise-Gruppe des Spots, sonst nur der Spot selbst
            if let pid = ausgehend, let p = reise.orte[pid] {
                let w = reise.orte[p.unterortVon ?? pid] ?? p
                if let g0 = reise.gruppenIds(w).first, let gn = reise.gruppenName(g0) {
                    n = gn
                    sel = Set(reise.tagesGruppeMitglieder(tag, g0))
                }
                sel.insert(pid)
            }
        }
        self.gruppe = g
        _name = State(initialValue: n)
        _gewaehlt = State(initialValue: sel)
    }

    private var spots: [Ort] {
        (reise.roh["order"]?[tag]?.textListe ?? []).compactMap { reise.orte[$0] }.filter { $0.art != "hotel" }
    }
    private var anzahl: Int { spots.filter { gewaehlt.contains($0.id) }.count }
    private var tagNummer: String { reise.tage.first { $0.schluessel == tag }.map { "Tag \($0.nummer)" } ?? Datum.kurz(tag) }
    private var nameOk: Bool { !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    TextField("Name, z. B. Brooklyn Bridge", text: $name)
                        .focused($nameFokus)
                        .submitLabel(.done)
                        .padding(.horizontal, 16).frame(height: 46)
                        .background(Farbe.feld, in: Capsule())
                        .onChange(of: name) { _, n in if n.count > 40 { name = String(n.prefix(40)) } }
                    Text("Im Tagebuch stehen die Spots dann als ein aufklappbarer Eintrag. Auf der Karte bleiben sie einzeln.")
                        .font(.system(size: 13.5))
                        .foregroundStyle(Farbe.leise)
                        .padding(.horizontal, 4)
                    Insel {
                        ForEach(Array(spots.enumerated()), id: \.element.id) { i, o in
                            if i > 0 { InselLinie() }
                            zeile(o)
                        }
                    }
                    if gruppe != nil {
                        Button(role: .destructive) { aufloesenFragen = true } label: {
                            Label("Gruppe auflösen", systemImage: "trash")
                                .font(.system(size: 16, weight: .medium))
                                .frame(maxWidth: .infinity).frame(height: 30)
                        }
                        .buttonStyle(.bordered)
                        .tint(Farbe.loeschen)
                        .controlSize(.large)
                        .padding(.top, 6)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }
            .scrollGrundAus()
            .scrollDismissesKeyboard(.interactively)
            .background(Farbe.grund)
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 8) {
                BereichKopf(titel: gruppe != nil ? "Gruppe am \(tagNummer)" : "Spots gruppieren", untertitel: gruppe != nil ? nil : tagNummer) {
                    Color.clear.frame(width: 44, height: 44)
                }
                .padding(.top, 14)
            }
            .safeAreaInset(edge: .bottom) {
                HauptAktion(titel: (gruppe != nil ? "Speichern" : "Gruppieren") + (anzahl > 0 ? " · \(anzahl) \(anzahl == 1 ? "Spot" : "Spots")" : "")) {
                    let ids = spots.map(\.id).filter { gewaehlt.contains($0) }
                    fertig(.tagesGruppe(tag: tag, gruppe: gruppe, name: name, neueGruppe: ReiseBearbeiten.neueId("g"), orte: ids))
                    schliessen()
                }
                .disabled(anzahl < 2 || !nameOk)
            }
            .confirmationDialog("Gruppe auflösen?", isPresented: $aufloesenFragen, titleVisibility: .visible) {
                Button("Auflösen", role: .destructive) {
                    if let g = gruppe { fertig(.tagesGruppeAufloesen(tag: tag, gruppe: g)) }
                    schliessen()
                }
                Button("Abbrechen", role: .cancel) {}
            } message: {
                Text("Die Spots bleiben im Tagesplan und im Tagebuch, nur nicht mehr zusammengefasst.")
            }
        }
        .bereich()
        .sensoryFeedback(.selection, trigger: gewaehlt)
        .onAppear { if name.isEmpty { nameFokus = true } }
    }

    private func zeile(_ o: Ort) -> some View {
        let an = gewaehlt.contains(o.id)
        return Button {
            if an { gewaehlt.remove(o.id) } else { gewaehlt.insert(o.id) }
        } label: {
            HStack(spacing: 0) {
                InselZeile(titel: o.name.isEmpty ? "Ohne Namen" : o.name, unter: nil, pfeil: false) {
                    SymbolKreis(symbol: Kategorie.symbol(o))
                }
                Image(systemName: an ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 21))
                    .foregroundStyle(an ? Farbe.akzent : Farbe.leise)
                    .padding(.trailing, 14)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(an ? .isSelected : [])
    }
}
