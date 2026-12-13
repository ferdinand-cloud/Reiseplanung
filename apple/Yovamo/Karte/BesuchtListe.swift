import SwiftUI
import YovamoKern

/// Liste „Besucht“ als Bereich von unten auf der Karte (Ferdinand 13.12.2026: Liste in der Karte statt eigener Reiter).
/// Alle Orte der gewählten Reise je Tag; erledigte zuerst markiert. Tipp zeigt den Ort auf der Karte.
struct BesuchtListe: View {
    let reise: Reise
    let gewaehlt: (Ort, String) -> Void
    @State private var nurBesucht = false
    @Environment(\.dismiss) private var schliessen

    var body: some View {
        NavigationStack {
            List {
                ForEach(reise.tage, id: \.schluessel) { t in
                    let orte = reise.stopps(t.schluessel).filter { !$0.istPlatzhalter && (!nurBesucht || reise.erledigt($0.id)) }
                    if !orte.isEmpty {
                        Section {
                            ForEach(orte) { o in
                                Button {
                                    gewaehlt(o, t.schluessel)
                                    schliessen()
                                } label: {
                                    HStack(spacing: 10) {
                                        StoppZeile(ort: o, reise: reise)
                                        Spacer(minLength: 0)
                                        if !reise.fotos(o.id).isEmpty {
                                            Label("\(reise.fotos(o.id).count)", systemImage: "photo")
                                                .font(.footnote)
                                                .foregroundStyle(Farbe.leise)
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        } header: {
                            TagKopf(tag: t)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(reise.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Picker("Anzeige", selection: $nurBesucht) {
                        Text("Alle").tag(false)
                        Text("Besucht").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 170)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }
                }
            }
        }
    }
}
