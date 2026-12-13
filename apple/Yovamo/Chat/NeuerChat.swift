import SwiftUI
import YovamoKern

/// Neuer Chat bzw. neue Gruppe als Bereich von unten (Web: „Neuer Chat“, chGrpNew – Entwurf B):
/// Freunde mit Suche; im Gruppen-Modus Kreis-Häkchen, Gewählte als Bilder oben, Name optional, Hauptaktion unten volle Breite.
struct NeuerChat: View {
    let modell: ChatModell
    let gruppe: Bool
    /// geöffnet werden soll diese Chat-ID
    let oeffnen: (String) -> Void
    @Environment(\.dismiss) private var schliessen
    @State private var suche = ""
    @State private var gewaehlt: [String] = []
    @State private var name = ""
    @State private var erstellt = false
    @State private var fehler: String?
    private var freunde: FreundeModell { .shared }

    var body: some View {
        let alle = freunde.kreis.freunde.filter { $0 != modell.ich && !Sicherheit.shared.istBlockiert($0) }
            .sorted { modell.name($0).localizedCaseInsensitiveCompare(modell.name($1)) == .orderedAscending }
        let q = suche.trimmingCharacters(in: .whitespaces)
        let liste = q.isEmpty ? alle : alle.filter { ChatLogik.passt(modell.name($0), suche: q) }
        NavigationStack {
            List {
                if gruppe {
                    Section {
                        TextField("Name der Gruppe (optional)", text: $name)
                            .onChange(of: name) { if name.count > ChatGruppen.nameMax { name = String(name.prefix(ChatGruppen.nameMax)) } }
                        if !gewaehlt.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 14) {
                                    ForEach(gewaehlt, id: \.self) { u in
                                        Button { umschalten(u) } label: {
                                            VStack(spacing: 4) {
                                                PersonBild(uid: u, personen: modell.personen, name: modell.name(u), groesse: 48)
                                                    .overlay(alignment: .topTrailing) {
                                                        Image(systemName: "xmark.circle.fill")
                                                            .symbolRenderingMode(.palette)
                                                            .foregroundStyle(.white, Farbe.leise)
                                                    }
                                                Text(modell.name(u)).font(.caption2).lineLimit(1).frame(width: 56)
                                            }
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel("\(modell.name(u)) entfernen")
                                    }
                                }
                                .padding(.vertical, 4)
                            }
                        }
                    } footer: {
                        Text("\(gewaehlt.count) gewählt")
                    }
                }
                Section {
                    if !freunde.bereit {
                        ProgressView()
                    } else if alle.isEmpty {
                        Text("Chatten kannst du mit Freunden. Sobald ihr befreundet seid, erscheinen sie hier.")
                            .foregroundStyle(Farbe.leise)
                    }
                    ForEach(liste, id: \.self) { u in
                        Button { gruppe ? umschalten(u) : oeffne(u) } label: {
                            HStack(spacing: 12) {
                                PersonBild(uid: u, personen: modell.personen, name: modell.name(u), groesse: 40)
                                Text(modell.name(u)).foregroundStyle(Farbe.text)
                                Spacer()
                                if gruppe {
                                    Image(systemName: gewaehlt.contains(u) ? "checkmark.circle.fill" : "circle")
                                        .font(.title3.weight(.light))
                                        .foregroundStyle(gewaehlt.contains(u) ? Farbe.akzent : Farbe.leise)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(gruppe && gewaehlt.contains(u) ? .isSelected : [])
                    }
                }
            }
            .searchable(text: $suche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Freunde suchen")
            .navigationTitle(gruppe ? "Neue Gruppe" : "Neuer Chat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() }
                }
            }
            .safeAreaBar(edge: .bottom) {
                if gruppe {
                    VStack(spacing: 6) {
                        if let fehler { Text(fehler).font(.caption).foregroundStyle(Farbe.loeschen) }
                        Button { erstellen() } label: {
                            Text(gewaehlt.count >= 2 ? "Gruppe mit \(gewaehlt.count) Freunden erstellen" : "Mindestens 2 Freunde auswählen")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.glassProminent)
                        .disabled(gewaehlt.count < 2 || gewaehlt.count >= ChatGruppen.mitgliederMax || erstellt)
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
                }
            }
        }
        .task {
            freunde.starten(uid: modell.ich)
        }
        .onChange(of: freunde.kreis.freunde) { modell.personen.beobachten(freunde.kreis.freunde) }
        .onAppear { modell.personen.beobachten(freunde.kreis.freunde) }
    }

    private func umschalten(_ u: String) {
        withAnimation(.smooth(duration: 0.3)) {
            if let i = gewaehlt.firstIndex(of: u) { gewaehlt.remove(at: i) } else { gewaehlt.append(u) }
        }
    }

    private func oeffne(_ u: String) {
        let cid = ChatKennung.zweier(modell.ich, u)
        schliessen()
        oeffnen(cid)
    }

    private func erstellen() {
        erstellt = true
        fehler = nil
        Task {
            do {
                let cid = try await modell.gruppeErstellen(auswahl: gewaehlt, name: name)
                schliessen()
                oeffnen(cid)
            } catch {
                erstellt = false
                fehler = ChatModell.fehlerText(error, "Gruppe nicht erstellt")
            }
        }
    }
}
