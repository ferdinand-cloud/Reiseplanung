import SwiftUI
import MapKit
import YovamoKern

/// Eine Etappe zwischen zwei Stopps, für die ÖPNV-Verbindungen gesucht werden
nonisolated struct Etappe: Identifiable, Equatable {
    let von: Ort
    let nach: Ort
    let tag: String
    let uhr: String?
    /// Routenoptionen der Etappe (`legOpt`): feste Abfahrt/Ankunft und bevorzugte Verkehrsmittel
    var optionen = WegOptionen()
    var id: String { "\(tag)|\(von.id)|\(nach.id)" }
}

/// Lädt Verbindungen bei Transitous (wie die Web-App). Ergebnis je Etappe im Speicher.
@Observable
final class VerbindungenModell {
    enum Zustand: Equatable { case laedt, fertig([OEPNV.Verbindung]), fehler(String) }
    private(set) var zustand: Zustand = .laedt
    @ObservationIgnored private var speicher: [String: [OEPNV.Verbindung]] = [:]
    /// Zeitzone je Gradfeld aus früheren Antworten
    @ObservationIgnored private static var zonen: [String: TimeZone] = [:]

    func laden(_ e: Etappe) async {
        let schluessel = "\(e.id)|\(e.optionen.zeit.rawValue)\(e.optionen.uhr)|\(e.optionen.bevorzugt.joined(separator: ","))"
        if let v = speicher[schluessel] { zustand = .fertig(v); return }
        guard let a = e.von.breite, let ao = e.von.laenge, let b = e.nach.breite, let bo = e.nach.laenge else {
            zustand = .fehler("Für einen der Orte fehlt die Lage."); return
        }
        zustand = .laedt
        // Feste Abfahrt/Ankunft aus den Routenoptionen (`legXq`), sonst wie geplant bzw. jetzt
        let fest = e.optionen.festeZeit
        let ort = "\(Int(a.rounded(.down))),\(Int(ao.rounded(.down)))"
        func zeitpunkt(_ zone: TimeZone?) -> Date {
            OEPNV.zeitpunkt(tag: e.tag, uhr: fest?.uhr ?? e.uhr, laenge: ao, zone: zone, heute: heuteSchluessel())
        }
        func holen(_ zeit: Date) async throws -> [OEPNV.Verbindung]? {
            let url = OEPNV.anfrage(von: .init(breite: a, laenge: ao), nach: .init(breite: b, laenge: bo), zeit: zeit, ankunft: fest?.ankunft ?? false)
            let (daten, antwort) = try await URLSession.shared.data(from: url)
            guard (antwort as? HTTPURLResponse)?.statusCode == 200 else { return nil }
            return try OEPNV.verbindungen(aus: daten)
        }
        do {
            let gefragt = zeitpunkt(Self.zonen[ort])
            guard var liste = try await holen(gefragt) else {
                zustand = .fehler("Fahrplan gerade nicht erreichbar."); return
            }
            // Die Zeitzone des Orts steht erst in der Antwort: lag die grobe Uhrzeit daneben, einmal mit der genauen fragen
            if let zone = liste.first?.startZone {
                Self.zonen[ort] = zone
                let genau = zeitpunkt(zone)
                if abs(genau.timeIntervalSince(gefragt)) > 600, let neu = try await holen(genau) { liste = neu }
            }
            if Task.isCancelled { return }
            let v = e.optionen.ordnen(liste)
            speicher[schluessel] = v
            zustand = .fertig(v)
        } catch {
            if Task.isCancelled { return }
            zustand = .fehler("Fahrplan gerade nicht erreichbar.")
        }
    }
}

/// Bereich von unten: Verbindungen mit Umstiegen; Antippen zeigt sie auf der Karte
struct VerbindungenAnsicht: View {
    let etappe: Etappe
    @Binding var gewaehlt: OEPNV.Verbindung?
    @Environment(\.dismiss) private var schliessen
    @State private var modell = VerbindungenModell()
    @State private var offen: String?
    @State private var hoehe: PresentationDetent = .medium
    /// „Fahrt zeigen“ nur, wenn die Karte darunter liegt (Etappe aus der Karte)
    var fahrtZeigen = false

    var body: some View {
        NavigationStack {
            Group {
                switch modell.zustand {
                case .laedt:
                    ProgressView()
                case .fehler(let f):
                    ContentUnavailableView("Keine Verbindung", systemImage: "tram", description: Text(f))
                case .fertig(let liste) where liste.isEmpty:
                    ContentUnavailableView("Keine Verbindung", systemImage: "tram",
                                           description: Text("Für diese Etappe gibt es keinen Fahrplan."))
                case .fertig(let liste):
                    List {
                        Section {
                            ForEach(liste) { v in
                                VerbindungZeile(v: v, offen: offen == v.id, gewaehlt: gewaehlt?.id == v.id, route: route, fahrt: fahrtAktion(v))
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        withAnimation(.smooth) {
                                            gewaehlt = v
                                            offen = offen == v.id ? nil : v.id
                                        }
                                    }
                            }
                        } footer: {
                            Text("Fahrplan: Transitous (offene Fahrplandaten)")
                                .font(.system(size: 12.5))
                        }
                    }
                    .listStyle(.insetGrouped)
                }
            }
            .navigationTitle("\(etappe.von.name) → \(etappe.nach.name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }
                    .tint(Farbe.text)
                        .tint(Farbe.text)
                }
            }
        }
        .task(id: etappe.id) { await modell.laden(etappe) }
        .presentationDetents([.height(150), .medium, .large], selection: $hoehe)
        .blattGrund()
        .presentationBackgroundInteraction(.enabled(upThrough: .medium))
    }

    /// Fahrt zeigen: Verbindung bleibt gewählt, Bereich klein, Karte zeigt die Fahrt (Web setSheet("min"))
    private func fahrtAktion(_ v: OEPNV.Verbindung) -> ((OEPNV.Abschnitt) -> Void)? {
        guard fahrtZeigen else { return nil }
        return { a in
            gewaehlt = v
            FahrtAnzeige.shared.abschnitt = a
            withAnimation(.smooth) { hoehe = .height(150) }
        }
    }

    /// „Route“ je Teilschritt (Web rtgo, route-je-teilschritt): Navigation bis zum Ende dieses Schritts –
    /// Fußweg zu Fuß zur Station/zum Ziel, Fahrt mit U-Bahn & Bus. Bereich schließt, danach öffnet die Vorschau.
    private func route(_ a: OEPNV.Abschnitt) {
        let ziel = NavigationModell.Ziel(id: "rt-\(a.nach.breite),\(a.nach.laenge)", name: a.nach.name,
                                         lage: Lage(breite: a.nach.breite, laenge: a.nach.laenge))
        schliessen()
        Task {
            try? await Task.sleep(for: .milliseconds(380))
            if a.istFahrt {
                NavigationModell.shared.vorschau(ziel)
                NavigationModell.shared.oepnvWaehlen()
            } else {
                NavigationModell.shared.vorschau(ziel, art: .zuFuss)
            }
        }
    }
}

struct VerbindungZeile: View {
    let v: OEPNV.Verbindung
    let offen: Bool
    let gewaehlt: Bool
    /// Route je Teilschritt (nur im Etappen-Bereich)
    var route: ((OEPNV.Abschnitt) -> Void)? = nil
    /// Fahrt auf der Karte zeigen (Web lnmenu › lineVshow)
    var fahrt: ((OEPNV.Abschnitt) -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(zeiten)
                    .font(.system(size: 15.5, weight: .medium))
                    .foregroundStyle(Farbe.text)
                Spacer()
                Text(Dauer.text(v.dauer))
                    .font(.system(size: 15.5, weight: .semibold))
                    .foregroundStyle(gewaehlt ? Farbe.akzent : Farbe.text)
            }
            // Linien als Kapseln in ihrer echten Farbe (ÖPNV-Farben bleiben laut Designsprache)
            HStack(spacing: 4) {
                ForEach(Array(v.abschnitte.enumerated()), id: \.offset) { i, a in
                    if i > 0 { Image(systemName: "chevron.compact.right").font(.system(size: 11)).foregroundStyle(Farbe.leise) }
                    if a.istFahrt {
                        LinienKapsel(a: a)
                    } else {
                        HStack(spacing: 2) {
                            Image(systemName: "figure.walk")
                            Text("\(max(1, a.dauer / 60))")
                        }
                        .font(.system(size: 12.5))
                        .foregroundStyle(Farbe.leise)
                    }
                }
            }
            Text(v.umstiege == 0 ? "ohne Umstieg" : v.umstiege == 1 ? "1 Umstieg" : "\(v.umstiege) Umstiege")
                .font(.system(size: 13.5))
                .foregroundStyle(Farbe.leise)
            if offen {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(v.abschnitte.enumerated()), id: \.offset) { _, a in
                        AbschnittZeile(a: a, route: route.map { r in { () -> Void in r(a) } },
                                       fahrt: fahrt.map { f in { () -> Void in f(a) } })
                    }
                }
                .padding(.top, 4)
                .transition(.opacity)
            }
        }
        .padding(.vertical, 4)
    }

    private var zeiten: String {
        guard let s = v.start, let e = v.ende else { return "" }
        return "\(FahrplanZeit.text(s, v.startZone)) – \(FahrplanZeit.text(e, v.endZone))"
    }
}

struct LinienKapsel: View {
    let a: OEPNV.Abschnitt
    var body: some View {
        Text(a.linie.isEmpty ? a.artName : a.linie)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(a.textFarbe.map { Color(hex: UInt32($0, radix: 16) ?? 0xFFFFFF) } ?? .white)
            .padding(.horizontal, 6)
            .frame(height: 20)
            .background(Color(hex: UInt32(a.farbe ?? "6E6E73", radix: 16) ?? 0x6E6E73), in: RoundedRectangle(cornerRadius: 5))
    }
}

struct AbschnittZeile: View {
    let a: OEPNV.Abschnitt
    /// Knopf „Route“ rechts: Navigation bis zum Ende dieses Schritts (Web rt-go)
    var route: (() -> Void)? = nil
    /// Menü an der Linie: „Fahrt … zeigen“ (Web lnmenu)
    var fahrt: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            if a.istFahrt, let fahrt {
                Menu {
                    Button(action: fahrt) {
                        Label("Fahrt \(a.linie.isEmpty ? a.artName : a.linie) zeigen", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                        Text("vom Einstieg bis zum Ausstieg")
                    }
                } label: { LinienKapsel(a: a).frame(minWidth: 36) }
                .accessibilityLabel("Linie \(a.linie.isEmpty ? a.artName : a.linie)")
            } else if a.istFahrt { LinienKapsel(a: a).frame(minWidth: 36) }
            else { Image(systemName: "figure.walk").frame(width: 36).foregroundStyle(Farbe.leise) }
            VStack(alignment: .leading, spacing: 2) {
                if a.istFahrt {
                    Text("\(zeit(a.von)) \(a.von.name)\(a.von.gleis.map { " · Gleis \($0)" } ?? "")")
                    if !a.richtung.isEmpty {
                        Text("Richtung \(a.richtung) · \(a.zwischenhalte.count + 1) Halte")
                            .foregroundStyle(Farbe.leise)
                    }
                    Text("\(zeit(a.nach)) \(a.nach.name)")
                } else {
                    Text("\(max(1, a.dauer / 60)) min zu Fuß\(a.strecke > 0 ? " · \(Navigation.strecke(a.strecke))" : "")")
                        .foregroundStyle(Farbe.leise)
                }
            }
            .font(.system(size: 13.5))
            .foregroundStyle(Farbe.text)
            if let route {
                Spacer(minLength: 6)
                Button(action: route) {
                    Image(systemName: "arrow.triangle.turn.up.right.diamond")
                        .font(.system(size: 15, weight: .regular))
                        .foregroundStyle(Farbe.akzent)
                        .frame(width: 36, height: 36)
                        .background(Farbe.akzent.opacity(0.1), in: Circle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Route \(a.istFahrt ? "mit U-Bahn & Bus" : "zu Fuß") zu „\(a.nach.name)“ starten")
            }
        }
    }

    private func zeit(_ h: OEPNV.Halt) -> String { h.zeit.map { FahrplanZeit.text($0, h.zone ?? a.von.zone ?? a.nach.zone) } ?? "" }
}

/// Fahrplanzeit in der Ortszeit der Haltestelle (Zeitzone unbekannt = Gerät)
enum FahrplanZeit {
    static func text(_ d: Date, _ zone: TimeZone?) -> String {
        d.formatted(Date.FormatStyle(date: .omitted, time: .shortened, timeZone: zone ?? .current))
    }
}

enum Dauer {
    static func text(_ s: Int) -> String {
        let m = max(1, Int((Double(s) / 60).rounded()))
        return m < 60 ? "\(m) min" : "\(m / 60) h \(m % 60) min"
    }
}

/// Gewählte Verbindung auf der Karte: Fahrten in Linienfarbe, Fußwege grau gestrichelt
struct VerbindungAufKarte: MapContent {
    let v: OEPNV.Verbindung

    var body: some MapContent {
        ForEach(Array(v.abschnitte.enumerated()), id: \.offset) { _, a in
            // nur echte Streckenverläufe, keine Luftlinien (Regel)
            let punkte = a.verlauf.map { CLLocationCoordinate2D(latitude: $0.breite, longitude: $0.laenge) }
            if a.istFahrt && !punkte.isEmpty {
                MapPolyline(coordinates: punkte)
                    .stroke(Color(hex: UInt32(a.farbe ?? "6E6E73", radix: 16) ?? 0x6E6E73),
                            style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            } else if !punkte.isEmpty {
                MapPolyline(coordinates: punkte)
                    .stroke(Farbe.leise, style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [2, 6]))
            }
        }
    }
}
