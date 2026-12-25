import SwiftUI
import YovamoKern

/// Neue Abstimmung als Bereich von unten (chPollNew): Frage, Antworten (mind. 2, höchstens 10), Mehrfachauswahl; Senden unten volle Breite
/// angefangene Abstimmung: Frage, Antworten, mehrere erlaubt
struct UmfrageEntwurf {
    var frage = ""
    var antworten = ["", ""]
    var mehrere = false
    var leer: Bool { ([frage] + antworten).allSatisfy { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } }
}

struct UmfrageNeu: View {
    /// halb ausgefüllt weggewischt: beim nächsten Öffnen im selben Chat steht alles noch da (Ferdinand 25.12.2026)
    var entwurf: UmfrageEntwurf?
    var merken: (UmfrageEntwurf?) -> Void = { _ in }
    /// false = nicht gesendet (Wortfilter): Eingaben bleiben
    let senden: (String, [String], Bool) -> Bool
    @Environment(\.dismiss) private var schliessen
    @State private var frage = ""
    @State private var antworten = ["", ""]
    @State private var mehrere = false
    @State private var gesendet = false
    @FocusState private var fokus: Int?

    /// `$antworten[i]` liest beim Entfernen der letzten Zeile noch einmal hinter dem Ende (Absturz) → mit Prüfung
    private func antwort(_ i: Int) -> Binding<String> {
        Binding(get: { antworten.indices.contains(i) ? antworten[i] : "" },
                set: { if antworten.indices.contains(i) { antworten[i] = $0 } })
    }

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
                        HStack(spacing: 12) {
                            Text("\(i + 1)").font(.footnote.weight(.semibold)).foregroundStyle(Farbe.akzent)
                                .frame(width: 24, height: 24).background(Farbe.akzent.opacity(0.12), in: Circle())
                            TextField("Text oder Name eines Orts", text: antwort(i))
                                .focused($fokus, equals: i)
                        }
                    }
                    .onDelete { s in if antworten.count > 2 { antworten.remove(atOffsets: s) } }
                    .onMove { antworten.move(fromOffsets: $0, toOffset: $1) }
                    .deleteDisabled(antworten.count <= 2)
                    if antworten.count < ChatTeilen.antwortenMax {
                        Button("Antwort hinzufügen", systemImage: "plus") {
                            antworten.append("")
                            fokus = antworten.count - 1
                        }
                    }
                }
                Section {
                    Toggle(isOn: $mehrere) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Mehrere Antworten erlauben")
                            Text(mehrere ? "An – jeder kann mehrere wählen" : "Aus – jeder wählt eine Antwort").font(.caption).foregroundStyle(Farbe.leise)
                        }
                    }
                }
            }
            // Griffe zum Umsortieren wie im Web (≡ rechts)
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Abstimmung")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }.tint(Farbe.text) } }
            .safeAreaBar(edge: .bottom) {
                Button {
                    gesendet = senden(frage, antworten, mehrere)
                    schliessen()
                } label: {
                    Text("Senden").frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.glassProminent)
                .disabled(!ok)
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
            .onAppear {
                if let e = entwurf { frage = e.frage; antworten = e.antworten; mehrere = e.mehrere }
                fokus = -1
            }
            .onDisappear {
                let e = UmfrageEntwurf(frage: frage, antworten: antworten, mehrere: mehrere)
                merken(gesendet || e.leer ? nil : e)
            }
        }
    }
}
