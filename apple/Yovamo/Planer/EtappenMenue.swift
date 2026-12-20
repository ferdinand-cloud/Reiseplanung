import SwiftUI
import YovamoKern

/// Etappen-Menü (Vorbild: Bereich von unten mit Umschalter Auto · Zu Fuß · ÖPNV · Rad, Web-App v628–v641):
/// Titel mittig, × rechts, ohne Hauptaktion wie im Web (Navigation läuft über die eigene Vorschau am Stopp). Die Zeiten sind Schätzungen ohne Netz;
/// bei ÖPNV holt „Verbindungen“ den Fahrplan (Transitous, Karte/Verbindungen.swift).
/// Nur lesen: Die gewählte Art wird erst gespeichert, wenn die App Reisen bearbeiten darf.
struct EtappenMenue: View {
    let etappe: Etappe
    let reise: Reise
    @Environment(\.dismiss) private var schliessen
    @State private var art: Wegart = .fuss
    @State private var verbindungen = false
    @State private var verbindung: OEPNV.Verbindung?
    @State private var meldung: String?
    /// Start-Wahl bleibt gemerkt wie Web `rp-lmfrom` (Ferdinand 16.12.2026: nach dem Abhaken wahlweise ab erledigtem Ort oder Standort)
    @AppStorage("rp-lmfrom-ich") private var abStandort = false
    /// „Mein Standort“ als Start (Web `lmfrom`/`lmMe`): eigener Standort, geortet nur solange der Bereich offen ist
    @State private var quelle: StandortQuelle?
    @State private var ich: Lage?
    @State private var standortGesperrt = false
    @State private var optionenOffen = false
    @Environment(ReiseModell.self) private var modell: ReiseModell?

    private var aktuell: Reise { modell?.reise ?? reise }
    private var kannAendern: Bool { modell?.kannAendern ?? false }

    private var gespeichert: Wegart? {
        aktuell.wegart(tag: etappe.tag, nach: etappe.nach.id)
    }

    /// Routenoptionen der Etappe (`legOpt`)
    private var optionen: WegOptionen { aktuell.wegOptionen(tag: etappe.tag, nach: etappe.nach.id) }

    /// ✓ auf der Optionen-Seite (`loptSave`): nur der Teil der gezeigten Art wird ersetzt
    private func optionenSpeichern(_ neu: WegOptionen) {
        guard kannAendern, let modell else { return }
        let w = WegOptionen.uebernehmen(alt: optionen, neu: neu, auto: art == .auto)
        guard w != optionen else { return }
        let tag = etappe.tag, nach = etappe.nach.id
        verbindung = nil
        Task { meldung = await modell.aendern(.wegOptionen(tag: tag, nach: nach, optionen: w)) }
    }

    /// Nur Tipps der Person laufen hier durch (nicht das Vorbelegen beim Öffnen)
    private var auswahl: Binding<Wegart> {
        Binding(get: { art }, set: { neu in
            art = neu
            guard kannAendern, neu != gespeichert, let modell else { return }
            let tag = etappe.tag, nach = etappe.nach.id
            Task { meldung = await modell.aendern(.wegart(tag: tag, nach: nach, art: neu)) }
        })
    }

    private var meter: Double? {
        guard let c = etappe.nach.breite, let d = etappe.nach.laenge else { return nil }
        if abStandort {
            guard let ich else { return nil }
            return Geo.entfernung((ich.breite, ich.laenge), (c, d))
        }
        guard let a = etappe.von.breite, let b = etappe.von.laenge else { return nil }
        return Geo.entfernung((a, b), (c, d))
    }

    /// ÖPNV ab „Mein Standort“ (Web `lmMe` → `transit(a, b, …)`): Start = eigener Standort, Abfahrt jetzt
    private var verbindungsEtappe: Etappe {
        guard abStandort, let ich else {
            var e = etappe
            e.optionen = optionen
            return e
        }
        let start = Ort(id: "ich", roh: .objekt(["n": .text("Mein Standort"), "la": .zahl(ich.breite), "lo": .zahl(ich.laenge)]))
        return Etappe(von: start, nach: etappe.nach, tag: heuteSchluessel(), uhr: nil,
                      optionen: WegOptionen(bevorzugt: optionen.bevorzugt))
    }

    /// Start „Mein Standort“: Erlaubnis erfragen (nur beim Antippen, Apple 5.1.5), einmal orten, dann aufhören
    private func standortStart(_ an: Bool) {
        guard an else { quelle?.stoppen(); return }
        let q = quelle ?? StandortQuelle()
        quelle = q
        if let l = q.letzter { ich = Lage(breite: l.coordinate.latitude, laenge: l.coordinate.longitude) }
        q.neu = { [weak q] l in
            ich = Lage(breite: l.coordinate.latitude, laenge: l.coordinate.longitude)
            q?.stoppen()
        }
        q.erlaubnisGeaendert = { [weak q] in
            guard let q else { return }
            standortGesperrt = q.abgelehnt
            if q.erlaubt && abStandort { q.starten() }
        }
        standortGesperrt = q.abgelehnt
        if q.erlaubt { q.starten() } else { q.fragen() }
    }

    /// Tag der Etappe (Nummer für Tagesfarbe und Kopf)
    private var tagNummer: Int? { aktuell.tage.first { $0.schluessel == etappe.tag }?.nummer }

    /// Stoppnummer des Ziels wie Web `stopNo` (Unterkünfte und Platzhalter zählen nicht)
    private var stoppNummer: Int? {
        let s = aktuell.stopps(etappe.tag).filter { !$0.istPlatzhalter && $0.art != "hotel" }
        guard let i = s.firstIndex(where: { $0.id == etappe.nach.id }) else { return nil }
        return i + 1
    }

    private var kopfZeile: String {
        let t = tagNummer.map { "Tag \($0) · " } ?? ""
        if let n = stoppNummer { return t + "Etappe zu Stopp \(n)" }
        return t + "Etappe nach \(etappe.nach.name)"
    }

    /// Routenkarte „Von“ / „Nach“ mit Punktlinie (Web `.lm-route`)
    private var routenKarte: some View {
        Insel {
            HStack(spacing: 12) {
                Image(systemName: abStandort ? "location.fill" : "smallcircle.filled.circle")
                    .font(.system(size: 15))
                    .foregroundStyle(Farbe.akzent)
                    .frame(width: 26, height: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Von").font(.system(size: 12.5)).foregroundStyle(Farbe.leise)
                    Text(abStandort ? "Mein Standort" : etappe.von.name)
                        .font(.system(size: 15.5, weight: .medium))
                        .foregroundStyle(Farbe.text)
                        .lineLimit(1)
                        .accessibilityIdentifier("etappe-von")
                }
                Spacer(minLength: 6)
                Menu {
                    Picker("Start der Route", selection: $abStandort) {
                        Label { Text(etappe.von.name); Text("Vorheriger Stopp") } icon: { Image(systemName: "smallcircle.filled.circle") }
                            .tag(false)
                        Label { Text("Mein Standort"); Text("Aktuelle Position") } icon: { Image(systemName: "location") }
                            .tag(true)
                    }
                    .pickerStyle(.inline)
                } label: {
                    HStack(spacing: 4) {
                        Text("Ändern").font(.system(size: 14, weight: .medium)).foregroundStyle(Farbe.text)
                        Image(systemName: "chevron.up.chevron.down").font(.system(size: 11, weight: .medium)).foregroundStyle(Farbe.leise)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .background(Farbe.feld, in: Capsule())
                }
                .accessibilityLabel("Start der Route ändern")
                .accessibilityIdentifier("etappe-start-aendern")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .frame(minHeight: 52)
            Divider().padding(.leading, 50)
            HStack(spacing: 12) {
                Group {
                    if let t = tagNummer, let n = stoppNummer { TagKreis(nummer: t, groesse: 26, zahl: n) }
                    else if let t = tagNummer { Circle().fill(Farbe.tag(t)) }
                    else { SymbolKreis(symbol: "mappin", groesse: 26) }
                }
                .frame(width: 26, height: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Nach").font(.system(size: 12.5)).foregroundStyle(Farbe.leise)
                    Text(etappe.nach.name)
                        .font(.system(size: 15.5, weight: .medium))
                        .foregroundStyle(Farbe.text)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .frame(minHeight: 52)
        }
        // Punktlinie zwischen Start und Ziel
        .overlay(alignment: .topLeading) {
            Path { p in p.move(to: CGPoint(x: 0, y: 0)); p.addLine(to: CGPoint(x: 0, y: 24)) }
                .stroke(Farbe.leise.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [0.1, 4]))
                .frame(width: 2, height: 24)
                .offset(x: 24.5, y: 40)
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("etappe-route")
    }

    private var arten: [Wegart] {
        var a = Wegart.umschalter
        if gespeichert == .faehre { a.append(.faehre) }
        return a
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                // Web `lmSub`: „Tag n · Etappe zu Stopp m“ (Start steht in der Routenkarte darunter)
                BereichKopf(titel: "Unterwegs", untertitel: kopfZeile) { EmptyView() }
                // Ferdinand 20.12.2026 (Entwurf A, Web `lmRoute`): Start klar als „Von“, Ziel als „Nach“, „Ändern“ = Auswahl am Knopf
                routenKarte
                Picker("Verkehrsmittel", selection: auswahl) {
                    ForEach(arten, id: \.self) { a in
                        Image(systemName: WegSymbol.weg(a))
                            .accessibilityLabel(a.name)
                            .tag(a)
                    }
                }
                .pickerStyle(.segmented)
                inhalt
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $optionenOffen) {
                RoutenOptionenSeite(etappe: etappe, auto: art == .auto, heute: etappe.tag == heuteSchluessel(),
                                    gespeichert: optionen, speichern: optionenSpeichern)
            }
        }
        .presentationDetents([.medium, .large])
        .blattGrund()
        .presentationDragIndicator(.visible)
        .onAppear { art = gespeichert ?? Reise.wegVorschlag(meter ?? 0) }
        .sheet(isPresented: $verbindungen) {
            VerbindungenAnsicht(etappe: verbindungsEtappe, gewaehlt: $verbindung)
        }
        .sensoryFeedback(.selection, trigger: art)
        .speicherMeldung($meldung)
        .onChange(of: gespeichert) { _, g in if let g { art = g } }
        .onChange(of: abStandort) { _, an in verbindung = nil; standortStart(an) }
        .onAppear { if abStandort { standortStart(true) } }
        .onDisappear { quelle?.stoppen() }
    }

    @ViewBuilder private var inhalt: some View {
        if abStandort && ich == nil {
            // Web `noMe`: „Standort wird bestimmt …“ bzw. „Standort nicht freigegeben“
            Insel {
                InselZeile(titel: "Mein Standort",
                           unter: standortGesperrt ? "Standort nicht freigegeben – in den Einstellungen erlauben" : "Standort wird bestimmt …",
                           pfeil: false) {
                    SymbolKreis(symbol: "location")
                }
            }
        } else if let m = meter {
            Insel {
                HStack(spacing: 14) {
                    Image(systemName: WegSymbol.weg(art))
                        .font(.system(size: 17))
                        .foregroundStyle(Farbe.text)
                        .frame(width: 40, height: 40)
                        .background(Farbe.feld, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(art.name)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(Farbe.text)
                        Text("\(art.minuten(m)) Min. · \(Geo.text(art == .fuss ? m * 1.25 : m)) (ca.)")
                            .font(.system(size: 14))
                            .foregroundStyle(Farbe.leise)
                            .contentTransition(.numericText())
                    }
                    Spacer()
                }
                .padding(14)
                .animation(.smooth(duration: 0.3), value: art)
                if art == .oepnv || art == .faehre {
                    InselLinie(einzug: 16)
                    Button { verbindungen = true } label: {
                        InselZeile(titel: verbindung == nil ? "Verbindungen suchen" : "Verbindung ansehen",
                                   unter: "Fahrplan mit Umstiegen") {
                            SymbolKreis(symbol: "clock")
                        }
                    }
                    .buttonStyle(.plain)
                }
                // Web `loptRow`: Routenoptionen bei Auto und ÖPNV, zweite Seite im selben Bereich
                if (art == .oepnv || art == .auto) && kannAendern {
                    InselLinie(einzug: 16)
                    Button { optionenOffen = true } label: {
                        InselZeile(titel: "Routenoptionen",
                                   unter: String(optionen.text(auto: art == .auto, heute: etappe.tag == heuteSchluessel())
                                       .dropFirst("Optionen: ".count))) {
                            SymbolKreis(symbol: "slider.horizontal.3")
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("routenoptionen")
                }
            }
            // Web: kein Hinweis für Mitreisende (Tipp auf ein Verkehrsmittel legt es fest); Navigation über den Stopp (eigene Vorschau)
            if !kannAendern, let g = gespeichert, g != art {
                NurLesenHinweis(text: "Im Plan steht „\(g.name)“. Ändern geht vorerst in der Web-App.")
            } else if !kannAendern && gespeichert == nil {
                NurLesenHinweis(text: "Vorschlag nach Entfernung. Festlegen geht vorerst in der Web-App.")
            }
        } else {
            ContentUnavailableView("Ohne Lage", systemImage: "mappin.slash",
                                   description: Text("Für diesen Weg fehlt die Lage eines Ortes."))
        }
    }
}
