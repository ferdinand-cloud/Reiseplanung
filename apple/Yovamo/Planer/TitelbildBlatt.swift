import SwiftUI
import YovamoKern

/// Titelbild der Reise wählen (Vorbild `openCoverPick`, Bereich von unten): Automatisch (neuestes Foto),
/// ein Foto der Reise oder Buchstaben. Speichert sofort (`cover` in `priv/data`).
struct TitelbildBlatt: View {
    let reise: Reise
    let waehlen: (ReiseAenderung) -> Void
    @Environment(\.dismiss) private var schliessen
    @State private var art = "auto"

    private let spalten = [GridItem(.adaptive(minimum: 104), spacing: 4)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Picker("Art", selection: $art) {
                        Text("Automatisch").tag("auto")
                        Text("Foto").tag("photo")
                        Text("Buchstaben").tag("letters")
                    }
                    .pickerStyle(.segmented)
                    switch art {
                    case "photo": fotos
                    case "letters":
                        hinweis("Statt eines Fotos zeigt die Reise ihre Anfangsbuchstaben.")
                    default:
                        hinweis(reise.alleFotoIds.isEmpty ? "Noch keine Fotos – bis dahin Buchstaben."
                                                          : "Das Titelbild ist immer das neueste Foto der Reise und wechselt mit jedem neuen Foto.")
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }
            .scrollGrundAus()
            .background(Farbe.grund)
            .navigationTitle("Titelbild")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) } }
            .safeAreaInset(edge: .bottom) {
                if art != "photo" {
                    let aktiv = reise.titelbildArt == art
                    Button {
                        waehlen(.titelbild(foto: nil, buchstaben: art == "letters"))
                        schliessen()
                    } label: {
                        Text(aktiv ? "Ist eingestellt" : art == "letters" ? "Buchstaben verwenden" : "Automatisch verwenden")
                            .font(.system(size: 16.5, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 30)
                    }
                    .buttonStyle(.glassProminent)
                    .controlSize(.large)
                    .disabled(aktiv)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 8)
                }
            }
        }
        .onAppear { art = reise.titelbildArt }
        .presentationDetents([.large])
        .blattGrund()
        .presentationDragIndicator(.visible)
    }

    @ViewBuilder private var fotos: some View {
        let alle = reise.alleFotoIds
        if alle.isEmpty {
            hinweis("Diese Reise hat noch keine Fotos.")
        } else {
            LazyVGrid(columns: spalten, spacing: 4) {
                ForEach(alle.reversed(), id: \.self) { f in
                    Button {
                        waehlen(.titelbild(foto: f, buchstaben: false))
                        schliessen()
                    } label: {
                        FotoKachel(reise: reise.id, foto: f, kante: 112)
                            .overlay(alignment: .topTrailing) {
                                if reise.titelbildArt == "photo" && reise.titelbild == f {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 20))
                                        .foregroundStyle(.white, Farbe.akzent)
                                        .padding(6)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Foto als Titelbild")
                }
            }
        }
    }

    private func hinweis(_ t: String) -> some View {
        Text(t)
            .font(.system(size: 14.5)).foregroundStyle(Farbe.leise)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
    }
}
