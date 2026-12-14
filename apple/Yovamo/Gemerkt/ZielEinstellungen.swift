import SwiftUI
import FirebaseFirestore
import YovamoKern

/// Ziel-Einstellungen (Web `zSetHTML`, Unterseite der Zielseite über das Zahnrad): Titelbild ändern,
/// „Name und Gebiet“ (`zEditHTML`), „Mit Freunden teilen“ (`zShareHTML`, gleiche Personenliste wie bei Reisen),
/// Ziel löschen (Besitzer) bzw. verlassen. Ändern über `ReiseModell.aendern` (ReiseSpeicher); Löschen wie das Web-Sync
/// (04-konto-freunde.js): Dokument `{json:"", deleted:true, updatedAt}` und `priv/data` weg – endgültig, kein Papierkorb.
struct ZielEinstellungen: View {
    let modell: ReiseModell
    /// nach Löschen/Verlassen: Zielseite schließen
    let weg: () -> Void
    @State private var bearbeiten = false
    @State private var titelbild = false
    @State private var loeschenFrage = false
    @State private var meldung: String?
    @State private var frage: Rueckfrage?

    private var verlassen: Bool { !modell.ich.isEmpty && !modell.personen.besitzer.isEmpty && modell.personen.besitzer != modell.ich }

    var body: some View {
        List {
            if let z = modell.reise {
                Section {
                    TitelBild(reise: z, ohneText: true)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .overlay(alignment: .bottomTrailing) {
                            if modell.kannAendern {
                                Button { titelbild = true } label: {
                                    Label("Titelbild ändern", systemImage: "camera").font(.system(size: 13.5, weight: .semibold))
                                }
                                .buttonStyle(.glass)
                                .padding(12)
                            }
                        }
                }
                Section {
                    Button { bearbeiten = true } label: {
                        zeile("pencil", "Name und Gebiet", [z.name, Self.gebiet(z)].filter { !$0.isEmpty }.joined(separator: " · "))
                    }
                    .disabled(!modell.kannAendern)
                }
                Section("Mit Freunden teilen") {
                    let p = modell.personen
                    let mit = p.mitglieder.filter { !p.beobachter.contains($0) }
                    NavigationLink {
                        PersonenListe(titel: "Geteilt mit", uids: mit, einladungen: p.einladungen.filter { !p.beobachterEinladungen.contains($0) },
                                      personen: p,
                                      hinweis: "Freunde, mit denen du das Ziel teilst, sehen die gemerkten Orte und merken selbst welche dazu.",
                                      reise: nil)
                        .environment(modell)
                    } label: {
                        zeile("person.2", "Freunde", mit.count <= 1 ? "Nur du" : "\(mit.count) Personen")
                    }
                }
                Section {
                    Button(verlassen ? "Ziel verlassen" : "Ziel löschen", role: .destructive) { loeschenFrage = true }
                        .foregroundStyle(Farbe.loeschen)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Ziel-Einstellungen")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $bearbeiten) {
            if let z = modell.reise {
                ZielBearbeitenBlatt(ziel: z) { name, gebiete in
                    reiseAendern(.gemerkt(.zielBearbeiten(name: name, gebiete: gebiete)), modell, frage: $frage, meldung: $meldung)
                }
            }
        }
        .sheet(isPresented: $titelbild) {
            if let z = modell.reise { TitelbildBlatt(reise: z) { a in reiseAendern(a, modell, frage: $frage, meldung: $meldung) } }
        }
        .confirmationDialog(verlassen ? "Ziel verlassen?" : "Ziel löschen?", isPresented: $loeschenFrage, titleVisibility: .visible) {
            Button(verlassen ? "Verlassen" : "Löschen", role: .destructive) { entfernen() }
        } message: {
            let z = modell.reise
            if verlassen {
                Text("„\(z?.name ?? "Ziel")“ verschwindet bei dir. Für die anderen bleibt es erhalten.")
            } else {
                Text("„\(z?.name ?? "Ziel")“ und \(z?.orte.count ?? 0) gemerkte Orte werden entfernt\(modell.personen.mitglieder.count > 1 ? ", auch für alle, mit denen du es teilst" : ""). Deine Reisen bleiben unverändert.")
            }
        }
        .speicherMeldung($meldung)
        .rueckfrage($frage, meldung: $meldung, modell: modell)
    }

    static func gebiet(_ z: Reise) -> String {
        (z.roh["orte"]?.liste ?? []).compactMap { $0["n"]?.text }.filter { !$0.isEmpty }.joined(separator: ", ")
    }

    private func entfernen() {
        if verlassen {
            let admin = modell.personen.admins.contains(modell.ich)
            Task {
                do {
                    try await PersonenVerwalten.verlassen(reise: modell.reise?.id ?? "", ich: modell.ich, warAdmin: admin)
                    modell.verlassen = true
                    weg()
                } catch { meldung = PersonenVerwalten.meldung(error, "Verlassen") }
            }
        } else {
            guard FirebaseStart.an, let id = modell.reise?.id else { return }
            Task {
                let ref = Firestore.firestore().collection("trips").document(id)
                do {
                    try await ref.setData(["json": "", "deleted": true, "updatedAt": Int64(Date().timeIntervalSince1970 * 1000)], merge: true)
                } catch {
                    meldung = "Das Ziel konnte nicht gelöscht werden."
                    return
                }
                try? await ref.collection("priv").document("data").delete()
                modell.verlassen = true
                weg()
            }
        }
    }

    private func zeile(_ symbol: String, _ titel: String, _ unter: String) -> some View {
        HStack(spacing: 12) {
            SymbolKreis(symbol: symbol)
            VStack(alignment: .leading, spacing: 2) {
                Text(titel).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                if !unter.isEmpty { Text(unter).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(1) }
            }
        }
    }
}

/// „Ziel bearbeiten“ (Web `zEditHTML`) als Bereich von unten: Name, Gebiete mit „Entfernen“, Suche „Stadt, Region oder Land“,
/// Hauptaktion „Speichern“. Fehler wie Web: ohne Namen bzw. ohne Gebiet wird nicht gespeichert.
struct ZielBearbeitenBlatt: View {
    let ziel: Reise
    let speichern: (String, [JSONWert]) -> Void
    @Environment(\.dismiss) private var schliessen
    @State private var name = ""
    @State private var gebiete: [JSONWert] = []
    @State private var suche = false
    @State private var fehler: String?

    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: "Ziel bearbeiten")
            List {
                Section("Name") {
                    TextField("z. B. Toskana-Roadtrip", text: $name)
                        .onChange(of: name) { _, n in if n.count > 60 { name = String(n.prefix(60)) } }
                }
                Section {
                    ForEach(Array(gebiete.enumerated()), id: \.offset) { i, g in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(g["n"]?.text.flatMap { $0.isEmpty ? nil : $0 } ?? "Ort").font(.system(size: 15.5, weight: .medium))
                                Text(g["bb"] != nil ? "ganzer Ort" : "Umkreis " + Geo.text(g["r"]?.zahl ?? GemerktZiele.umkreis))
                                    .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                            }
                            Spacer()
                            Button("Entfernen") { gebiete.remove(at: i) }
                                .buttonStyle(.bordered).buttonBorderShape(.capsule).controlSize(.small)
                        }
                    }
                    Button { suche = true } label: {
                        Label("Stadt, Region oder Land suchen …", systemImage: "magnifyingglass").foregroundStyle(Farbe.leise)
                    }
                } header: {
                    Text("Gebiet")
                } footer: {
                    Text("Gemerkte Orte in diesem Gebiet landen automatisch hier. Mehrere Orte sind möglich, etwa Florenz und Siena.")
                }
                if let fehler {
                    Text(fehler).font(.footnote).foregroundStyle(Farbe.loeschen).listRowBackground(Color.clear)
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            HauptAktion(titel: "Speichern", symbol: "checkmark") {
                let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
                if n.isEmpty { fehler = "Bitte gib dem Ziel einen Namen."; return }
                if gebiete.isEmpty { fehler = "Bitte wähle mindestens einen Ort für das Gebiet."; return }
                speichern(n, gebiete)
                schliessen()
            }
            .padding(.horizontal, 16).padding(.bottom, 8)
        }
        .bereich()
        .onAppear {
            name = ziel.name
            gebiete = ziel.roh["orte"]?.liste ?? []
        }
        .sheet(isPresented: $suche) {
            OrtSucheAnsicht(titel: "Gebiet hinzufügen") { t in
                gebiete.append(GemerktZiele.gebiet(id: ReiseBearbeiten.neueId("o"), name: t.name, Lage(breite: t.breite, laenge: t.laenge)))
                if name.trimmingCharacters(in: .whitespaces).isEmpty { name = t.name }
                fehler = nil
            }
        }
    }
}
