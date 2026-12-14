import SwiftUI
import FirebaseAuth
import YovamoKern

/// Neue Reise anlegen als Bereich von unten (Vorbild Web-App `tripnew`, Schritt 1 + 2 in einem):
/// Name, Zeitraum oder „Weiß ich noch nicht“ (Option), Reiseziele über die Apple-Suche. × rechts,
/// Hauptaktion „Reise anlegen“ unten über die volle Breite. Nächte werden gleichmäßig auf die Ziele verteilt.
/// Einbinden: `.sheet(isPresented: $neu) { NeueReiseBlatt(uid: uid) { id in … } }`
struct NeueReiseBlatt: View {
    let uid: String
    /// Vorgaben (Web `zPlanTrip`, „Reise planen“ auf der Zielseite): füllen Name und Reiseziele beim Öffnen, nur wenn leer
    var vorlageName = ""
    var vorlageZiele: [ReiseAnlegen.Ziel] = []
    var fertig: (String) -> Void = { _ in }
    @State private var name = ""
    @State private var mitZeitraum = true
    @State private var an = ZeitraumBlatt.datum(ZeitraumBlatt.schluessel(Date(), zone: .current)) ?? Date()
    @State private var ab = (ZeitraumBlatt.datum(ZeitraumBlatt.schluessel(Date(), zone: .current)) ?? Date()).addingTimeInterval(6 * 86_400)
    @State private var ziele: [ReiseAnlegen.Ziel] = []
    @State private var suche = false
    @State private var laeuft = false
    @State private var meldung: String?
    @FocusState private var nameFokus: Bool
    @Environment(\.dismiss) private var schliessen

    private static let utc = TimeZone(identifier: "UTC")!
    private var start: String? { mitZeitraum ? ZeitraumBlatt.schluessel(an) : nil }
    private var ende: String? { mitZeitraum ? ZeitraumBlatt.schluessel(ab) : nil }
    private var fehler: String? { ReiseAnlegen.fehler(name: name, start: start, ende: ende) }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("z. B. Portugal im Mai", text: $name)
                        .focused($nameFokus)
                        .submitLabel(.done)
                }
                Section {
                    Toggle("Zeitraum steht fest", isOn: $mitZeitraum.animation(.smooth(duration: 0.25)))
                        .tint(Farbe.akzent)
                    if mitZeitraum {
                        DatePicker("Anreise", selection: $an, displayedComponents: .date)
                        DatePicker("Abreise", selection: $ab, in: an..., displayedComponents: .date)
                    }
                } header: {
                    Text("Zeitraum")
                } footer: {
                    Text(mitZeitraum ? Datum.naechteText(max(0, Datum.naechte(start ?? "", ende ?? "")))
                                     : "Weiß ich noch nicht: Die Reise ist eine Option ohne Termin.")
                }
                Section {
                    ForEach(Array(ziele.enumerated()), id: \.offset) { _, z in
                        Label(z.name, systemImage: "mappin")
                    }
                    .onDelete { ziele.remove(atOffsets: $0) }
                    .onMove { ziele.move(fromOffsets: $0, toOffset: $1) }
                    Button { suche = true } label: { Label("Reiseziel hinzufügen", systemImage: "plus") }
                } header: {
                    Text("Reiseziele")
                } footer: {
                    if ziele.count > 1 && mitZeitraum { Text("Die Nächte werden gleichmäßig verteilt, im Planer änderst du sie mit − und +.") }
                }
            }
            .environment(\.timeZone, Self.utc)
            .environment(\.locale, Locale(identifier: "de_DE"))
            .navigationTitle("Neue Reise")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") } } }
            .safeAreaInset(edge: .bottom) {
                Button(action: anlegen) {
                    Group {
                        if laeuft { ProgressView() } else { Text("Reise anlegen") }
                    }
                    .font(.system(size: 16.5, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 30)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .disabled(fehler != nil || laeuft)
                .padding(.horizontal, 18)
                .padding(.bottom, 8)
            }
            .onChange(of: an) { _, neu in if ab < neu { ab = neu } }
            .onAppear {
                if name.isEmpty && !vorlageName.isEmpty { name = vorlageName }
                if ziele.isEmpty && !vorlageZiele.isEmpty { ziele = vorlageZiele }
                nameFokus = name.isEmpty
            }
            .sheet(isPresented: $suche) {
                OrtSucheAnsicht(titel: "Reiseziel suchen") { t in
                    ziele.append(.init(name: t.name, breite: t.breite, laenge: t.laenge))
                }
            }
            .alert(meldung ?? "", isPresented: Binding(get: { meldung != nil }, set: { if !$0 { meldung = nil } })) {
                Button("OK", role: .cancel) {}
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(!name.isEmpty || !ziele.isEmpty)
    }

    private func anlegen() {
        if let f = fehler { meldung = f; return }
        let roh = ReiseAnlegen.reise(id: ReiseBearbeiten.neueId("t"), name: name, start: start, ende: ende, ziele: ziele)
        let mail = Auth.auth().currentUser?.email ?? ""
        laeuft = true
        Task {
            defer { laeuft = false }
            do {
                let id = try await ReiseSpeicher.anlegen(roh, uid: uid, mail: mail, heute: heuteSchluessel(),
                                                         minutenOst: TimeZone.current.secondsFromGMT() / 60)
                fertig(id)
                schliessen()
            } catch {
                meldung = (error as? LocalizedError)?.errorDescription ?? "Anlegen hat nicht geklappt. Nichts gespeichert."
            }
        }
    }
}
