import SwiftUI
import YovamoKern

/// Reihenfolge eines Tages per Ziehen ändern (statt nur „Nach oben/unten“), samt Start- und End-Unterkunft
/// (Vorbild Ziehen im Tagesplan + `applyOrderH`): Steht die Unterkunft nicht mehr am Rand, wird sie zum Stopp
/// (Ziele auch nach dem Hotel); zurück an Anfang und Ende stellt die Vorlage wieder her.
struct ReihenfolgeBlatt: View {
    let reise: Reise
    let tag: String
    let speichern: (ReiseAenderung) -> Void
    @Environment(\.dismiss) private var schliessen
    @State private var liste: [String] = []

    private var start: Hotel? { reise.tagesStart(tag) }
    private var ende: Hotel? { reise.tagesEnde(tag) }

    private var anfang: [String] {
        var l: [String] = []
        if start != nil { l.append("@hs") }
        l += reise.roh["order"]?[tag]?.textListe ?? []
        if ende != nil { l.append("@he") }
        return l
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(liste, id: \.self) { x in zeile(x) }
                        .onMove { liste.move(fromOffsets: $0, toOffset: $1) }
                } footer: {
                    Text(start != nil || ende != nil
                         ? "Ziehe die Unterkunft zwischen die Stopps, wenn du tagsüber zurückgehst oder danach noch etwas vorhast."
                         : "Ziehe die Stopps in die gewünschte Reihenfolge.")
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Reihenfolge")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }.tint(Farbe.text) } }
            .safeAreaInset(edge: .bottom) {
                Button {
                    speichern(.tagesReihenfolge(tag: tag, sichtbar: liste, startId: ReiseBearbeiten.neueId("v"), endeId: ReiseBearbeiten.neueId("v")))
                    schliessen()
                } label: {
                    Text("Übernehmen").font(.system(size: 16.5, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 30)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .disabled(liste == anfang)
                .padding(.horizontal, 18)
                .padding(.bottom, 8)
            }
        }
        .onAppear { liste = anfang }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    @ViewBuilder private func zeile(_ x: String) -> some View {
        switch x {
        case "@hs":
            Label("\(start?.name ?? "Unterkunft") · Start", systemImage: "bed.double")
        case "@he":
            Label("\(ende?.name ?? "Unterkunft") · Ende", systemImage: "bed.double")
        default:
            let o = reise.orte[x]
            Label(o.map { $0.name.isEmpty ? "Ohne Namen" : $0.name } ?? "Ort",
                  systemImage: o?.art == "hotel" ? "bed.double" : o?.istPlatzhalter == true ? "circle.dashed" : o.map { Kategorie.symbol($0) } ?? "mappin")
        }
    }
}
