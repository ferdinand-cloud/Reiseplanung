import SwiftUI
import YovamoKern

/// Unterkunft einplanen oder ändern (Vorbild `stayPopHTML`/`staySave`) als Bereich von unten:
/// Check-in/Check-out-Tag mit Uhrzeit, Buchungsdaten (nur Mitreisende), Hauptknopf „n Nächte einplanen“ unten.
/// Gebuchte Unterkunft: „Nicht mehr gebucht“ nimmt sie aus den Nächten, sie bleibt als Kandidat.
struct UnterkunftBlatt: View {
    let reise: Reise
    let speichern: (UnterkunftEntwurf) -> Void
    let entfernen: (() -> Void)?
    @Environment(\.dismiss) private var schliessen
    @State private var e: UnterkunftEntwurf
    @State private var von: Date
    @State private var bis: Date
    @State private var ein: Date
    @State private var aus: Date
    @State private var mitEin: Bool
    @State private var mitAus: Bool
    @State private var fehler: String?
    @State private var entfernenFrage = false

    private static let utc = TimeZone(identifier: "UTC")!

    init(reise: Reise, entwurf: UnterkunftEntwurf, entfernen: (() -> Void)? = nil, speichern: @escaping (UnterkunftEntwurf) -> Void) {
        self.reise = reise
        self.speichern = speichern
        self.entfernen = entfernen
        _e = State(initialValue: entwurf)
        let v = ZeitraumBlatt.datum(entwurf.von) ?? Date()
        _von = State(initialValue: v)
        _bis = State(initialValue: ZeitraumBlatt.datum(entwurf.bis) ?? v.addingTimeInterval(86_400))
        _ein = State(initialValue: FlugBlatt.uhrDatum(entwurf.checkIn) ?? FlugBlatt.uhrDatum("15:00")!)
        _aus = State(initialValue: FlugBlatt.uhrDatum(entwurf.checkOut) ?? FlugBlatt.uhrDatum("11:00")!)
        _mitEin = State(initialValue: !entwurf.checkIn.isEmpty)
        _mitAus = State(initialValue: !entwurf.checkOut.isEmpty)
    }

    private var naechte: Int { Datum.naechte(ZeitraumBlatt.schluessel(von), ZeitraumBlatt.schluessel(bis)) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(e.name.isEmpty ? "Unterkunft" : e.name).font(.system(size: 17, weight: .semibold)).foregroundStyle(Farbe.text)
                        if !e.adresse.isEmpty { Text(e.adresse).font(.system(size: 13.5)).foregroundStyle(Farbe.leise) }
                    }
                }
                Section {
                    DatePicker("Check-in", selection: $von, displayedComponents: .date)
                    Toggle("Uhrzeit Check-in", isOn: $mitEin.animation())
                    if mitEin { DatePicker("Ab", selection: $ein, displayedComponents: .hourAndMinute) }
                    DatePicker("Check-out", selection: $bis, in: von.addingTimeInterval(86_400)..., displayedComponents: .date)
                    Toggle("Uhrzeit Check-out", isOn: $mitAus.animation())
                    if mitAus { DatePicker("Bis", selection: $aus, displayedComponents: .hourAndMinute) }
                } footer: {
                    Text(naechte > 0 ? Datum.naechteText(naechte) : "Der Check-out muss nach dem Check-in liegen.")
                }
                Section {
                    TextField("Preis", text: $e.preis)
                    TextField("Buchungsnummer", text: $e.nummer).autocorrectionDisabled()
                    TextField("Link zur Buchung", text: $e.link)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                } header: {
                    Text("Buchung")
                } footer: {
                    Label("Buchungsdaten sehen nur Mitreisende, nie Beobachter.", systemImage: "lock")
                }
                if entfernen != nil {
                    Section {
                        Button("Nicht mehr gebucht", role: .destructive) { entfernenFrage = true }
                            .foregroundStyle(Farbe.loeschen)   // Löschen gedämpft rot (Regel)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .environment(\.timeZone, Self.utc)
            .environment(\.locale, Locale(identifier: "de_DE"))
            // Wähler zieht ein zu frühes Check-out nicht nach
            .onChange(of: von) { _, v in if bis < v.addingTimeInterval(86_400) { bis = v.addingTimeInterval(86_400) } }
            .navigationTitle(e.hotelId == nil ? "Unterkunft einplanen" : "Aufenthalt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) } }
            .safeAreaInset(edge: .bottom) {
                Button(action: sichern) {
                    Text(e.hotelId != nil ? "Speichern" : naechte == 1 ? "1 Nacht einplanen" : "\(max(0, naechte)) Nächte einplanen")
                        .font(.system(size: 16.5, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 30)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .disabled(naechte < 1)
                .padding(.horizontal, 18)
                .padding(.bottom, 8)
            }
            .alert("Unterkunft prüfen", isPresented: Binding(get: { fehler != nil }, set: { if !$0 { fehler = nil } })) {
                Button("OK", role: .cancel) {}
            } message: { Text(fehler ?? "") }
            .alert("Nicht mehr gebucht?", isPresented: $entfernenFrage) {
                Button("Entfernen", role: .destructive) {
                    entfernen?()
                    schliessen()
                }
                Button("Abbrechen", role: .cancel) {}
            } message: {
                Text("„\(e.name)“ wird aus den Nächten genommen und bleibt als Kandidat erhalten.")
            }
        }
        .presentationDetents([.large])
        .blattGrund()
        .presentationDragIndicator(.visible)
    }

    private func sichern() {
        var x = e
        x.von = ZeitraumBlatt.schluessel(von)
        x.bis = ZeitraumBlatt.schluessel(bis)
        x.checkIn = mitEin ? FlugBlatt.uhrText(ein) : ""
        x.checkOut = mitAus ? FlugBlatt.uhrText(aus) : ""
        if let f = x.fehler { fehler = f; return }
        speichern(x)
        schliessen()
    }
}
