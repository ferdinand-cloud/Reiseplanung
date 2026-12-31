import SwiftUI
import MapKit
import FirebaseAuth
import YovamoKern

/// „Mehrere auf einmal“ nachtragen (Web 09i `rnListHTML`/`rnPrevHTML`/`rnMulti`): Seite von rechts im Nachtragen-Blatt.
/// Schritt 1: Textfeld „Eine Zeile je Reise“ mit Einfügen, Hauptaktion „Vorschau“.
/// Schritt 2: gelesene Zeilen mit Haken (ohne Jahr: Jahr wählen), „Wer sieht die Reise“, Hauptaktion „n Reisen anlegen“.
struct NachtragenListeSeite: View {
    let uid: String
    /// schließt das ganze Nachtragen-Blatt
    let fertig: () -> Void
    @State private var text = ""
    @State private var zeilen: [Nachtragen.ListenZeile]?
    @State private var frei = "p"
    @State private var alleFragen = false
    @State private var laeuft = false
    @State private var meldung: String?
    @FocusState private var fokus: Bool

    private static let jahrJetzt = Calendar.current.component(.year, from: Date())
    private var anzahl: Int { zeilen?.filter(\.an).count ?? 0 }

    var body: some View {
        Group {
            if let z = zeilen { vorschau(z) } else { eingabe }
        }
        .navigationTitle(zeilen.map { "\($0.count) \($0.count == 1 ? "Zeile" : "Zeilen") gelesen" } ?? "Mehrere Reisen")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(zeilen != nil)
        .toolbar {
            if zeilen != nil {
                ToolbarItem(placement: .topBarLeading) {
                    Button { withAnimation(.smooth) { zeilen = nil } } label: { Image(systemName: "chevron.left") }
                        .accessibilityLabel("Zurück zum Text")
                }
            }
        }
        .speicherMeldung($meldung)
        .confirmationDialog("Für alle sichtbar?", isPresented: $alleFragen, titleVisibility: .visible) {
            Button("Für alle sichtbar machen") { frei = "a" }
        } message: {
            Text("Alle können die Reisen sehen. Einzelne Orte und Fotos können privat bleiben.")
        }
    }

    // MARK: Schritt 1

    private var eingabe: some View {
        Form {
            Section {
                TextField("Lissabon 2015\nSommer 2018 Kroatien\nRoadtrip USA 2024", text: $text, axis: .vertical)
                    .lineLimit(6...14)
                    .focused($fokus)
                PasteButton(payloadType: String.self) { s in
                    guard let x = s.first?.trimmingCharacters(in: .whitespacesAndNewlines), !x.isEmpty else { return }
                    let vorher = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    text = vorher.isEmpty ? x : vorher + "\n" + x
                }
                .labelStyle(.titleAndIcon)
            } footer: {
                Text("Eine Zeile je Reise. Der Name genügt – Stadt und Jahr werden erkannt.")
            }
            Section {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Einfach erzählen")
                        Text("„2015 mit Anna in Porto …“ · Kommt bald").font(.caption).foregroundStyle(Farbe.leise)
                    }
                } icon: { Image(systemName: "waveform") }
                .foregroundStyle(Farbe.leise)
            }
        }
        .onAppear { fokus = true }
        .safeAreaInset(edge: .bottom) {
            HauptAktion(titel: "Vorschau") {
                let z = Nachtragen.listeLesen(text, jahrJetzt: Self.jahrJetzt)
                guard !z.isEmpty else { return }
                fokus = false
                withAnimation(.smooth) { zeilen = z }
            }
            .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    // MARK: Schritt 2

    private func vorschau(_ z: [Nachtragen.ListenZeile]) -> some View {
        Form {
            Section {
                ForEach(z) { r in
                    VStack(alignment: .leading, spacing: 8) {
                        Button { umschalten(r.id) } label: {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(r.name).foregroundStyle(Farbe.text)
                                    Text(unterzeile(r)).font(.caption).foregroundStyle(r.jahr == nil ? Farbe.loeschen : Farbe.leise)
                                }
                                Spacer()
                                Image(systemName: r.an ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 21))
                                    .foregroundStyle(r.an ? Farbe.akzent : Farbe.leise)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if r.jahr == nil {
                            Picker("Jahr", selection: Binding(get: { r.jahr }, set: { jahrSetzen(r.id, $0) })) {
                                Text("Jahr wählen").tag(Int?.none)
                                ForEach((1950...Self.jahrJetzt).reversed(), id: \.self) { Text(String($0)).tag(Int?.some($0)) }
                            }
                            .pickerStyle(.menu)
                        }
                    }
                }
            } footer: {
                Text("Antippen zum Ändern. Ohne Haken wird nichts angelegt.")
            }
            Section {
                Picker("Wer sieht die Reisen", selection: Binding(get: { frei }, set: { v in
                    if v == "a" { alleFragen = true } else { frei = v }
                })) {
                    Text("Privat").tag("p")
                    Text("Freunde").tag("f")
                    Text("Alle").tag("a")
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Wer sieht die Reisen")
            }
        }
        .safeAreaInset(edge: .bottom) {
            HauptAktion(titel: laeuft ? "Wird angelegt …" : anzahl == 1 ? "1 Reise anlegen" : "\(anzahl) Reisen anlegen") { anlegen() }
                .disabled(anzahl == 0 || laeuft)
        }
    }

    private func unterzeile(_ r: Nachtragen.ListenZeile) -> String {
        let ort = r.ort ?? "Nur Name"
        guard r.jahr != nil else { return "\(ort) · Jahr fehlt – bitte wählen" }
        var z: [String] = []
        if let s = r.jahreszeit, let n = Nachtragen.jahreszeiten.first(where: { $0.schluessel == s })?.name { z.append(n) }
        if !r.monate.isEmpty { z.append(r.monate.map { Nachtragen.monate[$0 - 1] }.joined(separator: ", ")) }
        if let y = r.jahr { z.append(String(y)) }
        return "\(ort) · " + z.joined(separator: " ")
    }

    private func umschalten(_ id: Int) {
        guard var z = zeilen, let i = z.firstIndex(where: { $0.id == id }) else { return }
        z[i].an.toggle()
        zeilen = z
    }

    private func jahrSetzen(_ id: Int, _ y: Int?) {
        guard var z = zeilen, let i = z.firstIndex(where: { $0.id == id }) else { return }
        z[i].jahr = y
        if y != nil { z[i].an = true }
        zeilen = z
    }

    /// Wie `rnMulti`: je angehakter Zeile eine abgeschlossene Reise; der Ort bekommt seine Lage über die Apple-Suche
    private func anlegen() {
        guard let z = zeilen?.filter(\.an), !z.isEmpty, FirebaseStart.an else { return }
        let mail = Auth.auth().currentUser?.email ?? ""
        laeuft = true
        Task {
            defer { laeuft = false }
            var fehler = 0
            var angelegt: Set<Int> = []
            for r in z {
                var lage: OrtTreffer?
                if let o = r.ort { lage = await Self.finden(o) }
                var roh = Nachtragen.reise(id: ReiseBearbeiten.neueId("t"), zeile: r, breite: lage?.breite, laenge: lage?.laenge)
                if frei != "p" { roh = ReiseAenderung.freigabe(wert: frei, uid: uid).anwenden(auf: roh) }
                do {
                    _ = try await ReiseSpeicher.anlegen(roh, uid: uid, mail: mail, heute: heuteSchluessel(),
                                                        minutenOst: TimeZone.current.secondsFromGMT() / 60)
                    angelegt.insert(r.id)
                } catch {
                    fehler += 1
                }
            }
            // Angelegte Zeilen abhaken: ein zweiter Versuch legte sonst auch sie noch einmal an (doppelte Reisen, 31.12.2026)
            if fehler > 0, var rest = zeilen {
                for i in rest.indices where angelegt.contains(rest[i].id) { rest[i].an = false }
                zeilen = rest
            }
            if fehler > 0 {
                meldung = fehler == z.count ? "Nachtragen hat nicht geklappt. Nichts gespeichert."
                                            : "\(fehler) von \(z.count) Reisen konnten nicht angelegt werden."
            } else {
                fertig()
            }
        }
    }

    /// Stadt/Region/Land über die Apple-Suche (statt Photon wie im Web)
    private static func finden(_ ort: String) async -> OrtTreffer? {
        let a = MKLocalSearch.Request()
        a.naturalLanguageQuery = ort
        a.resultTypes = .address
        guard let r = try? await MKLocalSearch(request: a).start(), let m = r.mapItems.first else { return nil }
        return OrtSucheModell.treffer(aus: m)
    }
}
