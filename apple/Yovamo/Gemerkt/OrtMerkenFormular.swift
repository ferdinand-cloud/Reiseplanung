import SwiftUI
import MapKit
import YovamoKern

/// Formular „Ort merken“ (Web `wishForm`/`wForm`, 17-wunschliste-reise.js): Name, Kategorie, Liste, Adresse,
/// Lage auf der Karte (Google-Maps-Link oder Koordinaten), Notiz; **Merken** unten. Ohne Lage, aber mit Adresse
/// sucht die App die Adresse bei Apple (Web: Vorschläge unter dem Adressfeld). Eigener Ort (`own: 1`).
struct OrtMerkenFormular: View {
    let listen: [(id: String, name: String)]
    var umgebung: MKCoordinateRegion?
    /// Eintrag (`n`, `c`, `list`, `addr`, `note`, `la`/`lo`, `own`) → nil = gemerkt, sonst Meldung
    let merken: (JSONWert) async -> String?

    @Environment(\.dismiss) private var schliessen
    @State private var name = ""
    @State private var kategorie = "sight"
    @State private var liste = ""
    @State private var adresse = ""
    @State private var lageText = ""
    @State private var notiz = ""
    @State private var fehler: String?
    @State private var laeuft = false

    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: "Ort merken")
            Form {
                Section {
                    TextField("Name, z. B. Joe’s Pizza", text: $name)
                    Picker("Kategorie", selection: $kategorie) {
                        ForEach(Kategorie.alle.filter { $0.0 != "hotel" }, id: \.0) { k in
                            Label(k.1, systemImage: Kategorie.symbol(k.0)).tag(k.0)
                        }
                    }
                    Picker("Liste", selection: $liste) {
                        Text("Ohne Liste").tag("")
                        ForEach(listen, id: \.id) { l in Text(l.name).tag(l.id) }
                    }
                }
                Section {
                    TextField("Adresse, z. B. 51 Grove St", text: $adresse)
                        .textContentType(.fullStreetAddress)
                    TextField("Google-Maps-Link oder 40.7580, -73.9855", text: $lageText)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                } header: { Text("Adresse und Lage (optional)") } footer: {
                    Text("Ohne Lage sucht die App die Adresse auf der Karte.")
                }
                Section("Notiz (optional)") {
                    TextField("Notiz", text: $notiz, axis: .vertical)
                }
                if let fehler {
                    Text(fehler).font(.footnote).foregroundStyle(Farbe.loeschen)
                }
            }
            .scrollContentBackground(.hidden)
            HauptAktion(titel: laeuft ? "Wird gemerkt …" : "Merken", symbol: "bookmark") { speichern() }
                .disabled(laeuft || name.trimmingCharacters(in: .whitespaces).isEmpty)
                .padding(.horizontal, 16).padding(.bottom, 8)
        }
        .bereich()
        .onAppear { if liste.isEmpty { liste = listen.first?.id ?? "" } }
    }

    private func speichern() {
        fehler = nil
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { fehler = "Bitte gib einen Namen ein."; return }
        var lage: Lage?
        switch OrtEingabe.lage(lageText) {
        case .unbekannt:
            fehler = "Ort nicht erkannt. Füge einen langen Google-Maps-Link oder Koordinaten ein oder lass das Feld leer."
            return
        case .lage(let l): lage = l
        case .leer: break
        }
        laeuft = true
        Task {
            defer { laeuft = false }
            let a = adresse.trimmingCharacters(in: .whitespacesAndNewlines)
            if lage == nil, !a.isEmpty {
                let r = MKLocalSearch.Request()
                r.naturalLanguageQuery = a
                if let umgebung { r.region = umgebung }
                if let m = try? await MKLocalSearch(request: r).start().mapItems.first {
                    let c = m.location.coordinate
                    lage = Lage(breite: c.latitude, laenge: c.longitude)
                }
            }
            guard let e = OrtEingabe.eintrag(name: name, kategorie: kategorie, liste: liste.isEmpty ? nil : liste,
                                             adresse: a, notiz: notiz, lage: lage) else { return }
            if let f = await merken(e) { fehler = f; return }
            schliessen()
        }
    }
}
