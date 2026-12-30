import SwiftUI
import YovamoKern

/// Inhalt der Reiseseite, Aufbau 1:1 wie `rspHTML` der Web-App (09g-reiseseite.js, Ferdinand 13.12.2026: Aufbau wie Web,
/// Optik/Tempo/Gesten wie Apple): Titelbild randlos bis unter die Statusleiste, Status mit Fortschrittsring + Personen,
/// runde Knöpfe (laufend: Karte blau · Planer · Reisechat · Einladen; geplant: Planer blau; abgeschlossen: Rückblick blau ·
/// Karte · Reisechat; Beobachter: Karte · Rückblick), Insel „Reise ankündigen“, Tage als Pastellkreise in einer Reihe,
/// „Heute“ (nur laufend), Inseln „Reise“ (Orte & Gemerkt, Unterkünfte) und „Erinnerungen“ (Fotos, Rückblick), Aktivitäten.
struct ReiseSeite: View {
    let kopf: ReiseKopf
    let reise: Reise
    let beobachter: Bool
    @State private var galerie: GalerieAuswahl?
    /// Fotoübersicht als Bereich von unten (Entwurf C „Erinnerungen“, Ferdinand 21.12.2026)
    @State private var fotoUebersicht = false
    @State private var mediathek = false
    @State private var zuordnen = false
    @State private var rueckblick = false
    @State private var gemerkt = false
    /// Abrechnung je Reise (Thread „Kosten mit Mitreisenden abrechnen“, 19.12.2026, Web `kstopen`)
    @State private var abrechnung = false
    /// Bereich „Einladen“ (Entwurf B, 20.12.2026; Web rspgo seti → invpOpen)
    @State private var einladen = false
    @State private var alleFragen = false
    @State private var frage: Rueckfrage?
    @State private var meldung: String?
    /// Titelbild steht noch unter dem Kopf: Apples Scroll-Kante oben aus (sonst liegt ein heller, hart abgesetzter Streifen
    /// über Statusleiste und Knöpfen, IMG_3599 20.12.2026). Erst wenn das Bild unter dem Kopf durch ist, kommt sie (BEWEGUNG 6 Nr. 2).
    @State private var bildUnterKopf = true
    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @Environment(\.reiseAufKarte) private var aufKarte

    private var heute: String { heuteSchluessel() }
    private var status: ReiseKopf.Status { kopf.status(heute: heute) }
    private var heuteTag: Tag? { reise.tage.first { $0.schluessel == heute } }
    private var begonnen: Bool { !reise.start.isEmpty && reise.start <= heute }
    /// eigene nachgetragene Reise: Checkliste statt Status und Knöpfe (wie `rnpOk` der Web-App)
    private var checkliste: Bool { !beobachter && NachgetragenSeite.gilt(reise, kannAendern: modell?.kannAendern == true) }
    private var ich: String { modell?.ich ?? "" }
    private var mitreisende: [String] {
        kopf.mitglieder.filter { !kopf.beobachter.contains($0) && $0 != ich }
    }
    /// Reisechat als Knopf nur, wenn mehr als eine Person mitreist (Web `rcMates(...).length > 1`)
    private var chat: Bool { !beobachter && kopf.mitglieder.count - kopf.beobachter.count > 1 }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                TitelBild(reise: reise, randlos: true)
                VStack(spacing: 18) {
                    if !checkliste {
                        metaZeile
                        knoepfe
                    } else {
                        nachMetaZeile
                        NachgetragenInsel(reise: reise) { zuordnen = true } // Gemerkt-Thread: Checkliste nachgetragene Reise (09m)
                    }
                    if !beobachter && status != .vorbei && FirebaseStart.an { ankuendigen } // ohne Firebase (Vorschau) kein Auth-Aufruf
                    if !beobachter && status != .vorbei { ZieleAngebotHinweis(reise: reise) } // Gemerkt-Thread: aus gemerkten Zielen übernehmen
                    tage
                    if status == .jetzt, let t = heuteTag { heuteInsel(t) }
                    if !beobachter && !checkliste { reiseInsel }
                    erinnerungen
                    AktivitaetenInsel(reise: reise, beobachter: beobachter)
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
        }
        .scrollGrundAus()
        .scrollEdgeEffectHidden(bildUnterKopf, for: .top)
        .onScrollGeometryChange(for: Bool.self, of: { TitelBild.unterKopf(versatz: $0.contentOffset.y + $0.contentInsets.top) }) { _, neu in
            withAnimation(.easeOut(duration: 0.2)) { bildUnterKopf = neu }
        }
        .ignoresSafeArea(edges: .top)
        .background(Farbe.grund)
        .fullScreenCover(item: $galerie) { g in
            FotoGalerie(reise: reise.id, fotos: g.fotos, aktuell: g.start, texte: reise.fotoTexte)
        }
        .modifier(MediathekWennModell(modell: modell, offen: $mediathek, zuordnen: $zuordnen))
        .fullScreenCover(isPresented: $rueckblick) {
            ReiseRueckblickSeite(reise: reise, beobachter: beobachter).environment(modell)
        }
        .sheet(isPresented: $gemerkt) { Group {
            GemerktListe(reise: reise) { _ in }.environment(modell)
        }.blattGrund() }
        .sheet(isPresented: $fotoUebersicht) {
            FotoUebersichtBlatt(reise: reise, beobachter: beobachter).environment(modell)
        }
        .sheet(isPresented: $einladen) {
            if let m = modell { EinladenBlatt(modell: m, alsBeobachter: !m.darfVerwalten) }
        }
        .sheet(isPresented: $abrechnung) {
            if let m = modell { AbrechnungBlatt(reise: reise, personen: m.personen, ich: m.ich) }
        }
        .alert("Für alle sichtbar?", isPresented: $alleFragen) {
            Button("Abbrechen", role: .cancel) {}
            Button("Für alle") { freigeben("a") }
        } message: {
            Text("Alle Nutzer der App sehen die Orte dieser Reise mit deinen Bewertungen. Einzeln private Orte und Fotos bleiben privat. Du kannst das jederzeit zurücknehmen.")
        }
        .speicherMeldung($meldung)
        .rueckfrage($frage, meldung: $meldung, modell: modell)
    }

    // MARK: Nachgetragene Reise

    private var frei: String { reise.roh["frei"]?.text ?? "p" }

    /// Kapsel „Nachgetragen“, rechts Karte und Sichtbarkeit (`rnpHTML` rnp-meta: rspmap, rnfreiopen)
    private var nachMetaZeile: some View {
        HStack(spacing: 8) {
            Label("Nachgetragen", systemImage: "clock")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Farbe.text)
                .padding(.horizontal, 12)
                .frame(height: 32)
                .background(Farbe.feld, in: Capsule())
            Spacer(minLength: 8)
            if let aufKarte {
                Button { aufKarte(kopf.id, nil) } label: {
                    Image(systemName: "map").fein(15).foregroundStyle(Farbe.text)
                        .frame(width: 32, height: 32).background(Farbe.feld, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Auf der Karte")
            }
            Menu {
                Picker("Wer sieht die Reise", selection: Binding(get: { frei }, set: { v in
                    guard v != frei else { return }
                    if v == "a" { alleFragen = true } else { freigeben(v) }
                })) {
                    Label("Privat", systemImage: "lock").tag("p")
                    Label("Freunde", systemImage: "person.2").tag("f")
                    Label("Alle", systemImage: "globe").tag("a")
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: frei == "a" ? "globe" : frei == "f" ? "person.2" : "lock").fein(13)
                    Text(frei == "a" ? "Alle" : frei == "f" ? "Freunde" : "Privat")
                    Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold)).foregroundStyle(Farbe.leise)
                }
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Farbe.text)
                .padding(.horizontal, 12)
                .frame(height: 32)
                .background(Farbe.feld, in: Capsule())
            }
            .accessibilityLabel("Wer sieht die Reise")
        }
    }

    private func freigeben(_ v: String) {
        guard let m = modell else { return }
        reiseAendern(.freigabe(wert: v, uid: m.ich), m, frage: $frage, meldung: $meldung)
    }

    // MARK: Status + Personen

    private var metaZeile: some View {
        HStack(spacing: 8) {
            HStack(spacing: 8) {
                if let f = fortschritt {
                    FortschrittRing(anteil: f)
                } else {
                    Circle().fill(Farbe.leise.opacity(0.5)).frame(width: 8, height: 8)
                }
                Text(statusText)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Farbe.text)
                    .contentTransition(.numericText())
            }
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(Farbe.feld, in: Capsule())
            Spacer(minLength: 8)
            if beobachter {
                Label("Beobachter", systemImage: "eye")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Farbe.leise)
            } else {
                NavigationLink(value: ReiseWeg.personen) {
                    if mitreisende.isEmpty {
                        Label(werText, systemImage: "person.2")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Farbe.leise)
                            .lineLimit(1)
                    } else {
                        // Gesichter-Stapel statt Text (Entwurf A, Ferdinand 20.12.2026)
                        ReisendeStapel(ich: ich, mitreisende: mitreisende)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(mitreisende.isEmpty ? werText : "Reisende: " + werAlle)
                .accessibilityIdentifier("reise-reisende")
            }
        }
    }

    /// Fortschritt (Web R3-9): läuft = Tag x von n, geplant = Anteil geplanter Tage, abgeschlossen = voll
    private var fortschritt: Double? {
        let n = reise.tage.count
        guard n > 0 else { return nil }
        switch status {
        case .jetzt: return heuteTag.map { Double($0.nummer) / Double(n) }
        case .vorbei: return 1
        case .geplant:
            guard Datum.naechte(heute, reise.start) > 0 else { return nil }
            let geplant = reise.tage.filter { !reise.echteStopps($0.schluessel).isEmpty }.count
            return Double(geplant) / Double(n)
        case .option: return nil
        }
    }

    private var statusText: String {
        let n = reise.tage.count
        switch status {
        case .jetzt:
            if let t = heuteTag { return "Läuft · Tag \(t.nummer) von \(n)" }
            return "Läuft"
        case .vorbei: return "Abgeschlossen"
        case .option: return "Option"
        case .geplant:
            let bis = Datum.naechte(heute, reise.start)
            if bis > 0 { return "Geplant · in \(bis) \(bis == 1 ? "Tag" : "Tagen")" }
            return "Geplant"
        }
    }

    /// „Nur du“ oder „Du, Anna, Ben +2“ (Web `rspMates`)
    private var werText: String {
        let m = mitreisende
        guard !m.isEmpty else { return "Nur du" }
        let namen = m.prefix(2).map { u in (FirebaseStart.an ? ProfilLader.shared.profil(u)?.name : nil) ?? modell?.personen.emails[u] ?? "Unbekannt" }
        return "Du, " + namen.joined(separator: ", ") + (m.count > 2 ? " +\(m.count - 2)" : "")
    }

    /// alle Namen für die Vorlese-Beschriftung des Gesichter-Stapels („Du, Anna, Ben, Clara“)
    private var werAlle: String {
        (["Du"] + mitreisende.map { u in (FirebaseStart.an ? ProfilLader.shared.profil(u)?.name : nil) ?? modell?.personen.emails[u] ?? "Unbekannt" }).joined(separator: ", ")
    }

    // MARK: Runde Knöpfe

    private var knoepfe: some View {
        HStack(alignment: .top, spacing: 0) {
            if beobachter {
                karteKnopf(haupt: true)
                if begonnen { rueckblickKnopf(haupt: false) }
            } else if status == .vorbei {
                if begonnen { rueckblickKnopf(haupt: true) }
                karteKnopf(haupt: !begonnen)
                if chat { chatKnopf }
            } else {
                karteKnopf(haupt: status == .jetzt)
                NavigationLink(value: ReiseWeg.planer) { BeschrifteterKnopf(symbol: "calendar", text: "Planer", haupt: status != .jetzt) }
                    .frame(maxWidth: .infinity)
                if chat { chatKnopf }
                Button { einladen = true } label: { BeschrifteterKnopf(symbol: "person.badge.plus", text: "Einladen") }
                    .frame(maxWidth: .infinity)
            }
        }
        .buttonStyle(.plain)
    }

    private func karteKnopf(haupt: Bool) -> some View {
        Group {
            if let aufKarte {
                Button { aufKarte(kopf.id, status == .jetzt ? heuteTag?.schluessel : nil) } label: {
                    BeschrifteterKnopf(symbol: "map", text: "Karte", haupt: haupt)
                }
            } else {
                // ohne Karte (Vorschau): Tagesplan des passenden Tages
                NavigationLink(value: ReiseWeg.tag(heuteTag?.schluessel ?? reise.tage.first?.schluessel ?? reise.start)) {
                    BeschrifteterKnopf(symbol: "map", text: "Karte", haupt: haupt)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func rueckblickKnopf(haupt: Bool) -> some View {
        Button { rueckblick = true } label: { BeschrifteterKnopf(symbol: "sparkles", text: "Rückblick", haupt: haupt) }
            .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var chatKnopf: some View {
        if let m = modell {
            ReisechatKnopf(reise: kopf, uid: m.ich)
                .labelStyle(RundBeschriftetStil())
                .frame(maxWidth: .infinity)
        }
    }

    // MARK: Reise ankündigen (Insel wie Web `anopen`/`antips`)

    private var ankuendigen: some View {
        let k = AnkuendigenModell.shared.knopf(quelle: kopf.id)
        let unter: String? = k.laeuft ? (k.neu > 0 ? (k.neu == 1 ? "1 neuer Tipp" : "\(k.neu) neue Tipps") : "Angekündigt")
            : k.id.isEmpty ? "Freunde schicken dir Tipps" : (k.neu > 0 ? (k.neu == 1 ? "1 neuer Tipp" : "\(k.neu) neue Tipps") : "Ankündigung beendet")
        return AnkuendigenKnopf(reise: kopf)
            .labelStyle(InselBeschriftetStil(unter: unter, akzent: k.id.isEmpty && !k.laeuft))
            .buttonStyle(.plain)
    }

    // MARK: Tage

    @ViewBuilder private var tage: some View {
        if !reise.tage.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                InselTitel(text: "Tage")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 13) {
                        ForEach(reise.tage) { t in
                            tagKnopf(t)
                        }
                    }
                    .padding(.horizontal, 2)
                    .padding(.vertical, 3)
                }
                .scrollGrundAus()
                .scrollClipDisabled()
            }
        }
    }

    /// „So 13.“ (Web `rspDays`: Wochentag + Tag)
    static func tagLabel(_ k: String) -> String {
        let s = Datum.kurz(k)
        guard let p = s.firstIndex(of: ".") else { return s }
        return String(s[...p])
    }

    private func tagKnopf(_ t: Tag) -> some View {
        let jetzt = t.schluessel == heute && status == .jetzt
        let inhalt = VStack(spacing: 5) {
            TagKreis(nummer: t.nummer, groesse: 36)
                .overlay(Circle().stroke(Farbe.akzent, lineWidth: jetzt ? 2 : 0).padding(-3))
            Text(Self.tagLabel(t.schluessel))
                .font(.system(size: 12, weight: jetzt ? .semibold : .regular))
                .foregroundStyle(jetzt ? Farbe.text : Farbe.leise)
        }
        .opacity(status == .jetzt && t.schluessel < heute ? 0.55 : 1)
        .contentShape(Rectangle())
        return Group {
            if let aufKarte {
                Button { aufKarte(kopf.id, t.schluessel) } label: { inhalt }
            } else {
                NavigationLink(value: ReiseWeg.tag(t.schluessel)) { inhalt }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Tag \(t.nummer), \(Datum.kurz(t.schluessel))")
    }

    // MARK: Heute

    private func heuteInsel(_ t: Tag) -> some View {
        let stopps = reise.stopps(t.schluessel).filter { $0.art != "hotel" && $0.kategorie != "hotel" }
        let ziel = reise.planZiele.first { ($0.von ?? reise.start) <= t.schluessel && t.schluessel <= ($0.bis ?? reise.ende) }
        let inhalt = Insel {
            HStack(spacing: 10) {
                TagKreis(nummer: t.nummer)
                Text("Heute" + (ziel.map { " · \($0.name)" } ?? ""))
                    .font(.system(size: 15.5, weight: .semibold))
                    .foregroundStyle(Farbe.text)
                    .lineLimit(1)
                Spacer()
                Text("Tagesplan").font(.system(size: 14)).foregroundStyle(Farbe.leise)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise.opacity(0.6))
            }
            .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 8)
            VStack(alignment: .leading, spacing: 9) {
                if stopps.isEmpty {
                    Text("Für heute ist noch nichts geplant")
                        .font(.system(size: 14)).foregroundStyle(Farbe.leise)
                } else {
                    ForEach(stopps.prefix(4)) { o in
                        HStack(spacing: 12) {
                            Circle().fill(Farbe.tag(t.nummer)).frame(width: 8, height: 8)
                            Text(o.name).font(.system(size: 15)).foregroundStyle(Farbe.text)
                                .strikethrough(reise.erledigt(o.id), color: Farbe.leise)
                                .opacity(reise.erledigt(o.id) ? 0.55 : 1)
                        }
                    }
                    if stopps.count > 4 {
                        Text("+\(stopps.count - 4) weitere").font(.system(size: 14)).foregroundStyle(Farbe.leise)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20).padding(.bottom, 16)
        }
        // Web: Tipp öffnet die Karte am Tag mit dem Tagesplan
        return Group {
            if let aufKarte {
                Button { aufKarte(kopf.id, t.schluessel) } label: { inhalt }
            } else {
                NavigationLink(value: ReiseWeg.tag(t.schluessel)) { inhalt }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: Reise

    private var reiseInsel: some View {
        let orte = reise.orte.values.filter { $0.art != "hotel" }.count // wie Web `np` (nur k ≠ hotel)
        let nh = reise.hotels.count
        return VStack(alignment: .leading, spacing: 8) {
            InselTitel(text: "Reise")
            Insel {
                Button { gemerkt = true } label: {
                    InselZeile(titel: "Orte & Gemerkt", unter: orte == 0 ? "Noch keine Orte" : "\(orte) \(orte == 1 ? "Ort" : "Orte")") {
                        SymbolKreis(symbol: "mappin")
                    }
                }
                .buttonStyle(.plain)
                .disabled(modell == nil)
                if status != .vorbei {
                    InselLinie()
                    NavigationLink(value: ReiseWeg.unterkuenfte) {
                        InselZeile(titel: "Unterkünfte",
                                   unter: nh == 0 ? "Noch keine Unterkunft" : "\(nh) \(nh == 1 ? "Unterkunft" : "Unterkünfte")") {
                            SymbolKreis(symbol: "bed.double")
                        }
                    }
                    .buttonStyle(.plain)
                    // Web rspoff „Offline-Karte“ (Haupt-Thread, Karte/OfflineKarten.swift)
                    InselLinie()
                    OfflineKarteZeile(reise: reise) { SymbolKreis(symbol: "arrow.down.circle") }
                }
                // Web `kstopen` (09p-abrechnung.js): Abrechnung für Mitreisende, nie für Beobachter (Insel nur ohne Beobachter)
                InselLinie()
                Button { abrechnung = true } label: {
                    InselZeile(titel: "Abrechnung", unter: "Ausgaben teilen, Salden, begleichen") { SymbolKreis(symbol: "wallet.bifold") }
                }
                .buttonStyle(.plain)
                .disabled(modell == nil)
                .accessibilityIdentifier("reiseAbrechnung")
            }
        }
    }

    // MARK: Erinnerungen

    @ViewBuilder private var erinnerungen: some View {
        let fotos = alleFotos
        // Rückblick als Zeile nur, wenn er nicht schon oben als Knopf steht (Web: keine Doppelungen)
        let rueckblickZeile = begonnen && !(beobachter || status == .vorbei)
        let hinzufuegen = modell?.kannAendern == true && !reise.istOption && !beobachter
        if !fotos.isEmpty || rueckblickZeile {
            VStack(alignment: .leading, spacing: 8) {
                InselTitel(text: "Erinnerungen")
                if !fotos.isEmpty {
                    Insel {
                        Button { fotoUebersicht = true } label: {
                            InselZeile(titel: "Fotos", unter: fotos.count == 1 ? "1 Foto" : "\(fotos.count) Fotos") {
                                SymbolKreis(symbol: "square.grid.2x2")
                            }
                        }
                        .buttonStyle(.plain)
                        FotoVorschauReihe(reise: reise.id, fotos: fotos) { f in galerie = GalerieAuswahl(fotos: fotos, start: f) } mehr: { fotoUebersicht = true }
                        .padding(.horizontal, 16)
                        .padding(.bottom, hinzufuegen ? 4 : 14)
                        if hinzufuegen { fotosHinzu }
                    }
                }
                if rueckblickZeile {
                    Insel {
                        Button { rueckblick = true } label: {
                            InselZeile(titel: "Rückblick",
                                       unter: "Bisher: Tag 1" + ((heuteTag?.nummer ?? 1) > 1 ? "–\(heuteTag!.nummer)" : "")) {
                                SymbolKreis(symbol: "sparkles")
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    /// Fotos aus der Mediathek (in der Web-App über Tagesplan/Liste; in der App hier, damit der Weg nicht fehlt)
    private var fotosHinzu: some View {
        VStack(spacing: 0) {
            InselLinie()
            Button {
                if reise.roh["nach"]?.istWahr == true { zuordnen = true } else { mediathek = true }
            } label: {
                InselZeile(titel: reise.roh["nach"]?.istWahr == true ? "Fotos zuordnen" : "Fotos hinzufügen") {
                    SymbolKreis(symbol: "plus")
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Fotos aus der Mediathek hinzufügen")
        }
    }

    /// Fotos in Reihenfolge der Tage, dann die übrigen (wie die Fotoübersicht)
    private var alleFotos: [String] { FotoUebersicht(reise: reise).alle }
}

/// Karte am Tag öffnen (Reise-ID, Tag oder nil). Setzt die Hauptseite (Haupt-Thread: Reiter Karte wählen, Reise und Tag
/// übernehmen); ohne Wert führen die Knöpfe zum Tagesplan.
extension EnvironmentValues {
    @Entry var reiseAufKarte: (@MainActor @Sendable (String, String?) -> Void)? = nil
}

/// Fortschrittsring vor dem Status (Web `rspRing`)
struct FortschrittRing: View {
    let anteil: Double
    var body: some View {
        ZStack {
            Circle().stroke(Farbe.leise.opacity(0.25), lineWidth: 2.5)
            Circle().trim(from: 0, to: max(0.02, min(1, anteil)))
                .stroke(Farbe.akzent, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: 17, height: 17)
        .accessibilityHidden(true)
    }
}

/// Letzte 4 Fotos + „+n“ in der Insel „Erinnerungen“. Kacheln höchstens 72 pt, auf schmalen Geräten kleiner:
/// feste 72 pt (5 × 72 + Abstände + Ränder = 448 pt) waren breiter als das iPhone und schoben die ganze Reiseseite
/// seitlich (Titel, Tage, Personen abgeschnitten, IMG_3603 20.12.2026, FALLEN 11).
struct FotoVorschauReihe: View {
    let reise: String
    let fotos: [String]
    var tippen: (String) -> Void = { _ in }
    /// Tipp auf „+n“: Fotoübersicht öffnen
    var mehr: () -> Void = {}
    static let kante: CGFloat = 72

    var body: some View {
        HStack(spacing: 6) {
            ForEach(fotos.suffix(4).reversed(), id: \.self) { f in
                Button { tippen(f) } label: {
                    kachel { FotoFlaeche(quelle: .reise(reise: reise, foto: f), kante: Self.kante) }
                }
                .buttonStyle(.plain)
            }
            if fotos.count > 4 {
                Button(action: mehr) {
                    kachel {
                        Text("+\(fotos.count - 4)")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Farbe.leise)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(Farbe.feld)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Alle \(fotos.count) Fotos zeigen")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Quadrat, höchstens 72 pt, schrumpft mit dem Platz
    private func kachel(@ViewBuilder _ inhalt: () -> some View) -> some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: Self.kante)
            .overlay { inhalt() }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

struct GalerieAuswahl: Identifiable {
    let fotos: [String]
    let start: String
    var id: String { start }
}

/// Titelbild der Reise (`cover.ph`) oder Pastellfläche mit Anfangsbuchstaben, darüber Name und Zeitraum
struct TitelBild: View {
    /// Höhe des randlosen Titelbilds der Reiseseite (pt)
    static let hoeheRandlos: CGFloat = 270
    /// Kopf mit Statusleiste (iPhone mit Dynamic Island ≈ 62 + 54 pt) plus etwas Luft
    static let kopfHoehe: CGFloat = 124
    /// Liegt bei diesem Scrollversatz noch Titelbild unter dem Kopf? Dann bleibt die Scroll-Kante oben aus.
    static func unterKopf(versatz: CGFloat) -> Bool { hoeheRandlos - versatz > kopfHoehe }
    let reise: Reise
    /// Reiseseite: randlos bis unter die Statusleiste, größerer Name (Web `.rsp-hero`)
    var randlos = false
    /// Reise-Einstellungen: nur Bild bzw. Buchstaben, ohne Name/Zeitraum (wie Web)
    var ohneText = false
    @State private var bild: UIImage?

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            // Web `.rsp-hero.lt`: Farbe der Reise (`tripColor`: eigene `cover.col`, sonst aus der ID), 145° zur halb so hellen Farbe
            Rectangle()
                .fill(LinearGradient(colors: [farbe, farbe.mix(with: .black, by: 0.5)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay {
                    if let bild {
                        // Bild genau auf die Fläche zuschneiden: scaledToFill allein steht seitlich über (Rahmen breiter als das iPhone,
                        // SeitenBreiteTests rot, seit Reisen ohne Foto ein Motiv zeigen; FALLEN 11)
                        // Vorher zuschneiden statt scaledToFill: das überstehende Bild zählte trotz clipped() zum Rahmen der Titelzeile
                        // (433 statt 402 pt breit, SeitenBreiteTests rot, seit Reisen ohne Foto ein Motiv zeigen)
                        GeometryReader { g in
                            Image(uiImage: TitelBild.zuschneiden(bild, auf: g.size)).resizable()
                                .frame(width: g.size.width, height: g.size.height)
                        }
                        .accessibilityHidden(true)
                    } else {
                        Text(anfang)
                            .font(.system(size: randlos ? 64 : 56, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.55)) // Web `.rsp-hero.lt > i`
                    }
                }
                // Web `.rsp-hero::after`: oben leicht dunkel (Knöpfe lesbar), Mitte frei, unten dunkel für Name und Zeitraum.
                // Liegt AM Bild und dehnt sich mit: als eigene Ebene darüber blieb sie beim Herunterziehen stehen, ihre
                // Oberkante zog eine waagerechte Kante durchs gedehnte Foto (Ferdinand 21.12.2026, New York, FALLEN 11).
                .overlay { verlauf }
                .clipped()
                // Reiseseite: beim Herunterziehen dehnt sich das Titelbild nach oben (Apple-Optik statt Web-Parallaxe, FUNKTIONEN 4.1)
                .visualEffect { [randlos] inhalt, geo in
                    let y = randlos ? geo.frame(in: .scrollView(axis: .vertical)).minY : 0
                    return inhalt.scaleEffect(y > 0 ? 1 + y / max(1, geo.size.height) : 1, anchor: .bottom)
                }
            if !ohneText {
            VStack(alignment: .leading, spacing: 3) {
                Text(reise.name.isEmpty ? "Reise" : reise.name)
                    .font(.system(size: randlos ? 30 : 24, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                if let z = untertitel {
                    Text(z).font(.system(size: randlos ? 15 : 13.5, weight: .medium)).foregroundStyle(.white.opacity(0.9))
                }
            }
            .padding(randlos ? 20 : 18)
            }
        }
        .frame(height: randlos ? Self.hoeheRandlos : 200)
        .titelEcken(randlos ? nil : 24)   // randlos nicht beschneiden, sonst wird das gedehnte Bild abgeschnitten
        .task(id: reise.titelbildAnzeige) {
            guard let f = reise.titelbildAnzeige else { bild = nil; return }
            bild = await FotoLader.shared.bild(reise: reise.id, foto: f, kante: 400)
        }
        .accessibilityElement(children: .combine)
    }

    /// Mittleren Ausschnitt im Seitenverhältnis der Fläche (wie scaledToFill, aber ohne Überstand)
    static func zuschneiden(_ b: UIImage, auf g: CGSize) -> UIImage {
        guard g.width > 0, g.height > 0, b.size.width > 0, b.size.height > 0, let cg = b.cgImage else { return b }
        let ziel = g.width / g.height, px = CGSize(width: CGFloat(cg.width), height: CGFloat(cg.height))
        var r = CGRect(origin: .zero, size: px)
        if px.width / px.height > ziel { r.size.width = px.height * ziel; r.origin.x = (px.width - r.width) / 2 }
        else { r.size.height = px.width / ziel; r.origin.y = (px.height - r.height) / 2 }
        guard let c = cg.cropping(to: r.integral) else { return b }
        return UIImage(cgImage: c, scale: b.scale, orientation: b.imageOrientation)
    }

    /// Abdunkelung über dem Bild (Web `.rsp-hero::after`)
    @ViewBuilder private var verlauf: some View {
        if randlos {
            LinearGradient(stops: Self.verlaufRandlos, startPoint: .top, endPoint: .bottom)
        } else {
            LinearGradient(colors: [.clear, .black.opacity(ohneText ? 0.12 : bild == nil ? 0.15 : 0.45)], startPoint: .center, endPoint: .bottom)
        }
    }

    static let verlaufRandlos: [Gradient.Stop] = [.init(color: .black.opacity(0.22), location: 0), .init(color: .clear, location: 0.32),
                                                  .init(color: .clear, location: 0.48), .init(color: .black.opacity(0.55), location: 1)]

    /// Anfangsbuchstaben wie `tripInitials`
    private var anfang: String { ReiseMenue.kuerzel(reise.name) }

    private var farbe: Color {
        let col = reise.roh["cover"]?["col"]?.text
        return Color(hex: ReiseMenue.farbe(id: reise.id, eigene: (col?.isEmpty ?? true) ? nil : col))
    }

    private var untertitel: String? {
        var t: [String] = []
        if reise.istOption { t.append("ohne Termin") }
        else if let z = Zeitraum.text(start: reise.start, ende: reise.ende) { t.append(z) }
        if !reise.tage.isEmpty { t.append(reise.tage.count == 1 ? "1 Tag" : "\(reise.tage.count) Tage") }
        return t.isEmpty ? nil : t.joined(separator: " · ")
    }
}

/// `.mediathekImport` braucht ein Modell; ohne (z. B. Vorschau) bleibt die Seite unverändert
private struct MediathekWennModell: ViewModifier {
    let modell: ReiseModell?
    @Binding var offen: Bool
    @Binding var zuordnen: Bool
    func body(content: Content) -> some View {
        if let modell { content.mediathekImport(modell, offen: $offen).fotosZuordnen(modell, offen: $zuordnen) } else { content }
    }
}

private extension View {
    /// Abgerundete Ecken nur, wenn ein Radius da ist (randloses Titelbild bleibt unbeschnitten zum Dehnen)
    @ViewBuilder func titelEcken(_ r: CGFloat?) -> some View {
        if let r { clipShape(RoundedRectangle(cornerRadius: r, style: .continuous)) } else { self }
    }
}
