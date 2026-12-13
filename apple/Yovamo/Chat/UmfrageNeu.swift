import SwiftUI
import YovamoKern

/// Neue Abstimmung als Bereich von unten (chPollNew): Frage, Antworten (mind. 2, höchstens 10), Mehrfachauswahl; Senden unten volle Breite
struct UmfrageNeu: View {
    let senden: (String, [String], Bool) -> Void
    @Environment(\.dismiss) private var schliessen
    @State private var frage = ""
    @State private var antworten = ["", ""]
    @State private var mehrere = false
    @FocusState private var fokus: Int?

    private var ok: Bool {
        !frage.trimmingCharacters(in: .whitespaces).isEmpty && antworten.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.count >= 2
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Frage") {
                    TextField("z. B. Wohin heute Abend?", text: $frage, axis: .vertical)
                        .focused($fokus, equals: -1)
                }
                Section("Antworten") {
                    ForEach(antworten.indices, id: \.self) { i in
                        TextField("Antwort \(i + 1)", text: $antworten[i])
                            .focused($fokus, equals: i)
                    }
                    .onDelete { s in if antworten.count > 2 { antworten.remove(atOffsets: s) } }
                    if antworten.count < ChatTeilen.antwortenMax {
                        Button("Antwort hinzufügen", systemImage: "plus") {
                            antworten.append("")
                            fokus = antworten.count - 1
                        }
                    }
                }
                Section {
                    Toggle("Mehrere Antworten erlauben", isOn: $mehrere)
                }
            }
            .navigationTitle("Abstimmung")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } } }
            .safeAreaBar(edge: .bottom) {
                Button {
                    senden(frage, antworten, mehrere)
                    schliessen()
                } label: {
                    Text("Senden").frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.glassProminent)
                .disabled(!ok)
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
            .onAppear { fokus = -1 }
        }
    }
}
