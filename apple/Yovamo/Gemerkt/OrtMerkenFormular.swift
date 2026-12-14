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
    @State private var karteOffen = false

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
                    Button { karteOffen = true } label: { Label("Auf der Karte wählen", systemImage: "map") }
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
        .sheet(isPresented: $karteOffen) {
            KarteWaehlenBlatt(start: startLage) { l in lageText = String(format: "%.6f, %.6f", l.breite, l.laenge) }
        }
    }

    /// Start der Karte: Lage aus dem Feld, sonst Mitte der Umgebung (Ziel/Tag)
    private var startLage: Lage? {
        if case .lage(let l) = OrtEingabe.lage(lageText) { return l }
        return umgebung.map { Lage(breite: $0.center.latitude, laenge: $0.center.longitude) }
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

/// „Auf der Karte wählen“ (Web `pick` mit `data-target="wish"`): Karte wie die Hauptkarte (MapLibre), fester Punkt
/// in der Mitte, Karte darunter verschieben (Apple-Geste statt Tippen), **Diesen Ort übernehmen** unten.
struct KarteWaehlenBlatt: View {
    let start: Lage?
    let gewaehlt: (Lage) -> Void
    @Environment(\.dismiss) private var schliessen
    @State private var steuerung = KartenSteuerung()

    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: "Auf der Karte wählen", untertitel: "Karte verschieben, bis der Punkt passt")
            ZStack {
                MapLibreKarte(inhalt: KartenInhalt(), steuerung: steuerung)
                    .task {
                        if let s = start { steuerung.fliegen(zu: .init(latitude: s.breite, longitude: s.laenge), meter: 1_500) }
                    }
                Image(systemName: "mappin")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(Farbe.akzent)
                    .shadow(radius: 2)
                    .offset(y: -15)
                    .allowsHitTesting(false)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .padding(.horizontal, 16).padding(.bottom, 8)
            HauptAktion(titel: "Diesen Ort übernehmen", symbol: "checkmark") {
                guard let c = steuerung.karte?.centerCoordinate else { return }
                gewaehlt(Lage(breite: (c.latitude * 1e6).rounded() / 1e6, laenge: (c.longitude * 1e6).rounded() / 1e6))
                schliessen()
            }
            .padding(.horizontal, 16).padding(.bottom, 8)
        }
        .bereich(nurHoch: true)
    }
}
