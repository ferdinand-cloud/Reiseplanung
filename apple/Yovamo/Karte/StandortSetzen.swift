import SwiftUI
import CoreLocation
import YovamoKern

// „Standort setzen“ aus dem Plus-Fächer (Web: locStart/renderLocPop/locSave in 16-tagesplan-planer-fotos.js,
// Entwurf A „Kartenausschnitt“, Ferdinand 09.12.2026): kleine Karte mit Punkt, Schildchen „Standort gefunden“ und
// Viertel · ±m, Felder Name und Kommentar, Hauptaktion „Zu <Tag> hinzufügen“ (heute ist Reisetag) bzw. „Merken“.
// Speichern wie locSave: Ort k "spot", Kategorie sight, Notiz im Feld notes, am Reisetag mit aktueller Uhrzeit im Plan.

struct StandortSetzenBlatt: View {
    let modell: ReiseModell
    let fertig: (String) -> Void
    @Environment(\.dismiss) private var schliessen
    @State private var lage: CLLocation?
    @State private var fehler: String?
    @State private var viertel: String?
    @State private var name = ""
    @State private var notiz = ""
    @State private var speichert = false
    @State private var steuerung = KartenSteuerung()

    private var heute: Tag? { modell.reise?.tage.first { $0.schluessel == heuteSchluessel() } }
    private var vorgabe: String { viertel.map { "Standort \($0)" } ?? "Mein Standort" }

    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: "Standort setzen")
            ScrollView {
                VStack(spacing: 14) {
                    karte
                    feld("Name") {
                        TextField(vorgabe, text: $name).textInputAutocapitalization(.sentences)
                    }
                    feld("Kommentar") {
                        TextField("Was ist hier? Woran willst du dich erinnern?", text: $notiz, axis: .vertical).lineLimit(2...5)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }
            .weicheKante()
            .scrollDismissesKeyboard(.interactively)
        }
        .hauptAktionUnten {
            HauptAktion(titel: speichert ? "Speichert …" : heute.map { "Zu Tag \($0.nummer) hinzufügen" } ?? "Merken",
                        symbol: heute == nil ? "bookmark" : "plus") { Task { await speichern() } }
                .disabled(lage == nil || speichert)
        }
        .bereich(nurHoch: true)
        .task { await bestimmen() }
    }

    @ViewBuilder private var karte: some View {
        ZStack {
            if let l = lage {
                MapLibreKarte(inhalt: KartenInhalt(), steuerung: steuerung,
                              marken: [KartenMarke(id: "s|hier", lage: .init(breite: l.coordinate.latitude, laenge: l.coordinate.longitude))],
                              markenAnsicht: { _ in AnyView(AkzentGlas(form: Circle()).frame(width: 16, height: 16)
                                .overlay(Circle().stroke(.white, lineWidth: 3)).shadow(radius: 2)) })
                    .allowsHitTesting(false)
                    .task { steuerung.fliegen(zu: l.coordinate, meter: 350) }
                VStack {
                    HStack {
                        Label("Standort gefunden", systemImage: "checkmark").font(.system(size: 13, weight: .medium))
                            .padding(.horizontal, 12).padding(.vertical, 7).glassEffect(.regular, in: Capsule())
                        Spacer()
                    }
                    Spacer()
                    HStack {
                        Label {
                            Text(viertel ?? "Mein Standort").font(.system(size: 13, weight: .semibold))
                            + Text(" · ±\(Int(l.horizontalAccuracy.rounded())) m").font(.system(size: 13)).foregroundStyle(Farbe.leise)
                        } icon: { Image(systemName: "mappin").font(.system(size: 12)) }
                            .padding(.horizontal, 12).padding(.vertical, 7).glassEffect(.regular, in: Capsule())
                        Spacer()
                    }
                }
                .padding(10)
            } else if let fehler {
                Text(fehler).font(.footnote).foregroundStyle(Farbe.loeschen).padding()
            } else {
                Label { Text("Standort wird bestimmt …") } icon: { ProgressView() }
                    .font(.system(size: 14)).foregroundStyle(Farbe.leise)
            }
        }
        .frame(height: 190)
        .frame(maxWidth: .infinity)
        .background(Farbe.feld)
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func feld<I: View>(_ titel: String, @ViewBuilder _ inhalt: () -> I) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(titel).font(.system(size: 13, weight: .medium)).foregroundStyle(Farbe.leise)
            inhalt()
                .padding(.horizontal, 14).padding(.vertical, 11)
                .background(Farbe.feld, in: RoundedRectangle(cornerRadius: 14))
        }
    }

    private func bestimmen() async {
        guard let l = await EinmalStandort().holen() else {
            fehler = "Standort nicht verfügbar. Erlaube den Zugriff unter Einstellungen › Datenschutz › Ortungsdienste."
            return
        }
        lage = l
        viertel = await FotoHochladen.viertel(l.coordinate.latitude, l.coordinate.longitude)
    }

    private func speichern() async {
        guard let l = lage else { return }
        speichert = true
        defer { speichert = false }
        let id = ReiseBearbeiten.neueId("w")
        let n = String((name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? vorgabe : name).prefix(80))
        let text = notiz.trimmingCharacters(in: .whitespacesAndNewlines)
        let tag = heute?.schluessel
        let zeit = Date().formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits).locale(Locale(identifier: "de_DE")))
        let eintrag: JSONWert = .objekt(["k": .text("spot"), "n": .text(n), "c": .text("sight"), "addr": .text(""),
                                         "la": .zahl((l.coordinate.latitude * 1e6).rounded() / 1e6),
                                         "lo": .zahl((l.coordinate.longitude * 1e6).rounded() / 1e6)])
        let f = await modell.aendernMit { roh in
            var r = ReiseAenderung.ortAnlegen(id: id, eintrag: eintrag, tag: tag).anwenden(auf: roh)
            if !text.isEmpty { r = ReiseAenderung.notiz(ort: id, text: String(text.prefix(5000))).anwenden(auf: r) }
            if tag != nil { r = ReiseAenderung.uhrzeit(ort: id, zeit: zeit).anwenden(auf: r) }
            return r
        }
        if let f { fehler = f; return }
        fertig(tag.map { _ in "„\(n)“ im Plan von heute" } ?? "„\(n)“ gemerkt")
        schliessen()
    }
}
