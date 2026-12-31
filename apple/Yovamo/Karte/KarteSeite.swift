import SwiftUI
import MapKit
import YovamoKern

/// Kartenseite wie die Web-App (Kartenansicht V1, 24-karte-v1.js), Ferdinand 13.12.2026: Aufbau wie Web, Optik/Gesten wie Apple.
/// Aufbau (Bilder Projektdateien iphone-karte/web/):
///  • oben: Kapsel Reise ⌄ (Reise-Menü) · Kapsel Tag ⌄ (Tag wählen) · rechts Umschalter Planen (Stift) / Unterwegs (Fußgänger)
///  • links: Tageslinie mit den Stopps des Tages, Tipp = kompakter Plan mit Etappen
///  • rechts unten: Kartenebenen, Standort
///  • unten: Tavi · Kapsel [Suchen | Gemerkt | Tagebuch] · Plus
///  • Suche · Gemerkt · Plan als Bereich von unten mit Auswahl-Kapsel oben
/// Karte: MapLibre (Positron, Globus) statt Apple Karten (Ferdinand 13.12. 18:39).
struct KarteSeite: View {
    let uid: String
    let reisen: ReisenModell
    /// Treffer aus dem Such-Reiter: Karte fliegt hin und zeigt eine Markierung.
    @Binding var suchZiel: OrtTreffer?
    /// Von der Reiseseite: Karte an Reise und Tag öffnen (Umgebungswert reiseAufKarte)
    var reiseZiel: Binding<ReiseAufKarteZiel?> = .constant(nil)
    /// Von der Zielseite (Knopf „Karte“, Web zmap): Ziel-ID (trips mit ziel:1), Umgebungswert zielAufKarte
    var zielKarte: Binding<String?> = .constant(nil)
    /// Reiter Karte erneut angetippt (Zähler aus Hauptseiten): alles Offene schließen, Ausschnitt bleibt
    var nochmal = 0
    /// nur DEBUG-Vorschau (Bildvergleich): feste Reise ohne Firebase
    var vorschau: Reise? = nil
    /// nur Vorschau: welcher Bereich offen ist (karte-<name> in apple/vorschau.txt)
    var vorschauStart: String? = nil

    @State private var gewaehlteId: String?
    /// Gezeigtes Ziel statt der Reise (Web zSel): Gebiet im Ausschnitt, gemerkte Orte als Lesezeichen
    @State private var zielAnsicht: String?
    @State private var tag: String?          // nil = alle Tage
    @State private var modell = ReiseModell()
    @State var steuerung = KartenSteuerung()
    @State private var auswahl: String?
    @State private var etappe: Etappe?
    @State private var weg: OEPNV.Verbindung?
    /// „Fahrt zeigen“ aus einer Verbindung (Web lineVshow)
    @State var fahrt = FahrtAnzeige.shared
    /// Höhe des Kartenbereichs (Suche · Gemerkt · Plan); Bereich, der für eine Ortskarte Platz gemacht hat (Web RETW)
    /// Höhe von Suche · Gemerkt · Plan als feste Klasse statt `@State`-Wert: das Einrasten auf eine andere Stufe schreibt
    /// sonst in den Zustand der ganzen Kartenseite → KarteSeite samt Karte und Bereichsinhalt rechnete neu (Messung Mac
    /// 20.12.2026: 75–102 ms beim Einrasten, KarteSeite.body im Profil). Lesen darf nur `.bereich(stufe:)`.
    @State private var bereichStufe = BereichStufe(.medium)
    @State private var bereichNachOrt: KartenBereichArt?
    @State private var bereichZurueck = false
    @State private var wegeModell = KartenWegeModell()
    @State private var ortBlatt: OrtAuswahl?
    @State private var pfad = NavigationPath()
    /// Seite aus dem Reise-Menü geöffnet (Planer, Einstellungen, Reise-Details): beim Zurück auf die Karte das Menü wieder
    /// öffnen wie Web RETW/mapRestore („Zurück wie hergekommen“)
    @State private var menueZurueck = false
    /// Unterkante der Fläche der Kartenknöpfe (global), für das Mitfahren über Bereichen
    @State private var kartenUnten: CGFloat = 0
    /// Unterwegs = Ansicht (Fußgänger), sonst Planen (Stift) – Web: Umschalter kv-mode
    @State private var unterwegs = false
    /// Reise, für die `unterwegs` gilt (Web finEd)
    @State private var modusReise: String?
    /// im kompakten Plan aufgeklappte Etappe (Ziel-Stopp, Web legSel): die anderen Wege blass
    @State private var gewaehlteEtappe: String?
    @State private var blatt: KartenBlatt?
    @State private var bereich: KartenBereichArt?
    @State private var planOffen = false
    /// Welt-Ansicht (Web: Kapsel „Welt“, 24-karte-v1): alle Reisen auf dem Globus, Tipp öffnet die Reise
    @State private var welt = false
    /// Weit rausgezoomt (ganzer Globus, Web body.mapspace): Reisen/Ziele als Kreise, Kapsel „Welt“; die Reise bleibt gewählt
    @State private var amGlobus = false
    /// Zeitpunkt des letzten Globus-Wechsels: dann kein automatisches „alles zeigen“ (sonst springt die Karte beim Reinzoomen)
    @State private var globusZuletzt = Date.distantPast
    /// Start-Kamera gesetzt (Reise eingepasst oder gemerkte Lage): erst danach zählt „am Globus“. Mit dem Stil aus dem
    /// Gerätespeicher meldet die Karte ihre erste Kamera (Welt) schon, bevor die Reise da ist – sonst blieb sie am Globus
    /// stehen und zeigte die Reise nie (Sammellauf 17.12.2026, KarteAblaufTests)
    @State private var startKamera = false
    /// Welt-Ansicht: gewählt (Reise-Menü „Welt“) oder automatisch am Globus
    var weltAn: Bool { welt || amGlobus }
    @State private var weltModell = WeltModell.geteilt
    /// Tag, der nach dem Laden einer anderen Reise gelten soll (.some(nil) = alle Tage)
    @State private var wartenderTag: String??
    /// Reise, für die `reiseStarten` schon lief: `.task` startet bei jedem Erscheinen neu (Reiterwechsel in der Leiste,
    /// Rückkehr von Profil/Chats …) und setzte dabei den Tag auf den Starttag zurück (Ferdinand 20.12.2026)
    @State private var gestartetFuer: String?
    /// Plus-Fächer offen (Web: #addMenu.kvfan); Karte dahinter unscharf, Tipp daneben schließt
    /// Sichtbare Breite der Karte in Metern (für Sammelkreise in der Welt), gesetzt nach jeder Kamerabewegung
    @State private var kartenBreiteM: Double = 20_000_000
    @State private var mediathekOffen = false
    @State private var kameraOffen = false
    @State private var standortOffen = false
    /// Plus › „Ausgabe hinzufügen“: Abrechnung mit neuer Ausgabe darüber (Web kstquick)
    @State private var ausgabeOffen = false
    /// Lange gehaltene Stelle der Karte (Web „Markierter Punkt“)
    @State private var markiert: MarkierterPunkt?
    /// Meldung unten mit Rückgängig (Verschieben)
    @State private var meldung: UntenMeldung?
    /// Navigation: offene Vorschau (eigene Kopie, damit andere Blätter erst schließen können) und Norden oben
    @State private var navZiel: NavigationModell.Ziel?
    @State private var navNorden = false
    /// Gemerktes am Weg angetippt (ID)
    @State private var navAmWeg: String?
    /// Tageslinie im Fenster (Kartenpunkt hineinziehen) und Einfügestelle während des Ziehens
    @State private var linienRahmen: CGRect = .zero
    /// Tipps der Tageslinie während des Einklappens sperren (TagesLinieEinklappen.swift)
    @State private var linienSperre = WischSperre()
    /// nur Vorschau (Oberflächentest): „y Punkt;Oberkante Ortskarte;Zoom“ nach Ort aus der Tagesleiste
    @State private var ortLageTest = ""
    @State private var einfuegeStelle: Int?
    /// Gemerkte Lage beim Start (rp-last): Ausschnitt gilt statt „alles zeigen“, bis die Reise geladen ist
    @State private var lageKamera: LetzteLage.Kamera?
    @State private var lageGeprueft = false
    @Environment(\.scenePhase) private var phase
    /// Flug angetippt (Web flPop)
    @State private var flugOffen: Flug?
    @State private var haltestelle: Haltestelle?
    @State private var leihradStation: LeihradWahl?
    @State private var bezirkOffen: LeihradWahl?
    /// Sammelkreis mit Orten am selben Punkt (Web clList)
    @State private var sammelListe: SammelListe?
    @AppStorage("karte.leihrad") private var leihradAn = false
    /// Tageslinie geblättert (Web kvOff)
    @State private var linienVersatz: CGFloat = 0
    /// Kartenmenü „Cafés, Lokale & Sehenswertes“ (Web: poiOn)
    @AppStorage("karte.orte") private var orteZeigen = false
    @AppStorage("karte.oepnv") private var oepnvZeigen = true
    @AppStorage("karte.gemerkt") private var gemerktZeigen = true
    @AppStorage("karte.besucht") private var besuchtZeigen = true
    @AppStorage("karte.alleOrte") private var alleOrteZeigen = false
    /// Filter aus dem Kartenmenü (⌄): ausgeschaltete Verkehrsmittel, Kategorien von Gemerkt, Gruppen der Orte-Ebene (Komma-Listen)
    @AppStorage("karte.oepnvAus") private var oepnvAus = ""
    @AppStorage("karte.gemerktAus") private var gemerktAus = ""
    /// Bezirk für den Gemerkt-Bereich (Bezirk › „Gemerkte hier zeigen“, Web nbSel); gilt nur für das nächste Öffnen
    @State private var gemerktBezirk: String?
    @AppStorage("karte.orteAus") private var orteAus = ""
    @AppStorage("karte.routeAus") private var routeAus = ""
    /// Auge je Etappe (Web legHid): ausgeblendete Wege „Tag|>Ziel-ID“
    @AppStorage(EtappenAus.speicher) private var etappenAus = ""
    @State private var wegpunkte = WegpunkteWahl.shared
    @AppStorage("karte.kippenAus") private var kippenAus = false
    @AppStorage("karte.bezirke") private var bezirkeZeigen = false
    @AppStorage("karte.bezirkHervor") private var bezirkHervor = ""
    @State private var bezirkeModell = BezirkeModell.shared
    @State private var plusStand: FotoFortschritt?
    /// Kartenmitte liegt in einer fertig geladenen Offline-Karte (gesetzt nach jeder Kamerabewegung)
    @State private var mitteOffline = false

    /// Feste ID: Wechselt man in der Ortskarte seitlich zum nächsten Stopp, bleibt der Bereich offen und zeigt nur den neuen Ort
    nonisolated struct OrtAuswahl: Identifiable { let ort: Ort; let tag: String; var id: String { "ortkarte" } }

    private var beobachter: Bool { kopf?.istBeobachter(uid) ?? true }
    private var kopf: ReiseKopf? {
        reisen.reisen.first { $0.id == gewaehlteId } ?? reisen.reisen.first
    }
    /// Für die gezeigte Reise liegt eine fertig geladene Offline-Karte auf dem Gerät (Reise-Einstellungen › Offline verfügbar)
    /// oder die Kartenmitte liegt in irgendeiner geladenen Offline-Karte (anderes Ziel, andere Reise)
    private var offlineKarteFertig: Bool {
        if mitteOffline { return true }
        guard let id = kopf?.id else { return false }
        return OfflineKarten.shared.stand(id)?.am != nil
    }

    private var tagesWege: [KartenWeg] {
        guard let r = modell.reise, let t = tag else { return [] }
        return r.kartenWege(tag: t, beobachter: beobachter)
    }

    /// Beobachter: bisheriger Weg zwischen den erlebten Orten (Kern BeobachterWeg, Web obsWayDraw 16.12.2026)
    fileprivate var beobachterEtappen: [BeobachterEtappe] {
        guard beobachter, !weltAn, let r = modell.reise else { return [] }
        if let t = tag, KartenFilter.menge(routeAus).contains(t) { return [] }
        return r.beobachterEtappen(tag: tag, heute: heuteSchluessel())
    }

    var body: some View {
        #if DEBUG
        let _ = ZiehLog.aenderungen { Self._printChanges() }
        #endif
        NavigationStack(path: $pfad) {
            karte
                // ohne Netz und ohne Offline-Karte der Reise: Hinweis statt Karte (Ferdinand 17.12.2026, Haupt/Netz.swift);
                // Kopfleiste, Tageslinie und Knöpfe liegen darüber und bleiben bedienbar
                .overlay {
                    if Netz.karteGesperrt(online: Netz.shared.online, offlineKarteFertig: offlineKarteFertig) {
                        KarteOhneNetz().transition(.opacity)
                    }
                }
                .animation(Bewegung.ruhig, value: Netz.shared.online)
                .overlay(alignment: .top) { kopfleiste }
                .overlay(alignment: .leading) { tageslinie }
                .overlay(alignment: .topLeading) {
                    if vorschau != nil {
                        Color.clear.frame(width: 1, height: 1)
                            .accessibilityElement()
                            .accessibilityIdentifier("karte-ort-lage")
                            .accessibilityValue(ortLageTest)
                    }
                }
                .overlay(alignment: .bottomTrailing) { kartenKnoepfe }
                .safeAreaInset(edge: .bottom) { untenLeiste }
                .toolbarVisibility(.hidden, for: .navigationBar)
                .navigationDestination(for: ReiseWeg.self) { w in
                    if let k = kopf { ReiseWegZiel(weg: w, kopf: k, modell: modell, beobachter: beobachter) }
                }
                .modifier(KartenBlaetter(seite: self))
                .mediathekImport(modell, offen: $mediathekOffen)
                .fullScreenCover(isPresented: $kameraOffen) {
                    KameraAufnahme { bild in
                        kameraOffen = false
                        if let bild { fotoAufgenommen(bild) }
                    }
                    .ignoresSafeArea()
                }
                .sheet(item: $flugOffen, onDismiss: { bereichZurueckHolen() }) { f in
                    FlugKartenBlatt(flug: f, imPlan: modell.reise?.tage.contains { $0.schluessel == f.abTag } == true) {
                        flugOffen = nil
                        welt = false
                        tag = f.abTag
                    }
                    .presentationDetents([.height(250)])
                    .blattGrund()
                }
                .sheet(item: $markiert, onDismiss: { bereichZurueckHolen() }) { p in
                    MarkierterPunktBlatt(punkt: p, modell: modell, tag: tag, nurAnsicht: unterwegs && !beobachter) { f in plusStand = f }
                }
                .sheet(isPresented: $ausgabeOffen) {
                    if let r = modell.reise { AbrechnungBlatt(reise: r, personen: modell.personen, ich: modell.ich, neueAusgabe: true) }
                }
                .sheet(isPresented: $standortOffen) {
                    StandortSetzenBlatt(modell: modell) { t in plusStand = FotoFortschritt(text: t, fertig: true) }
                }
                .fotoFortschritt($plusStand)
                .untenMeldung($meldung)
                .modifier(KartenStart(seite: self))
                .overlay {
                    if reisen.laedt && vorschau == nil { ProgressView() }
                    else if reisen.reisen.isEmpty {
                        ContentUnavailableView("Noch keine Reise", systemImage: "suitcase",
                                               description: Text("Lege oben über die Reise-Kapsel deine erste Reise an."))
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24))
                            .padding(40)
                    }
                }
        }
        .task(id: kopf?.id) { await reiseStarten() }
        .modifier(KartenBeobachterA(seite: self))
        .modifier(KartenBeobachterB(seite: self))
    }

    /// Bezirke des Reiseziels nahe der Kartenmitte (Web destNeed("nb") für DEST)
    func bezirkeLaden(immer: Bool = false) {
        guard immer || bezirkeZeigen || !bezirkHervor.isEmpty, let z = naechstesZiel() else { return }
        bezirkeModell.laden(schluessel: BezirkeModell.schluessel(z.0, z.1, z.2), la: z.1, lo: z.2)
    }

    /// Leihräder am Ziel nahe der Kartenmitte (Web cbLoad mit DEST)
    private func leihradLaden() {
        guard leihradAn, oepnvZeigen, let z = naechstesZiel() else { return }
        LeihradModell.shared.laden(schluessel: "\(z.0)|\(Int(z.1 * 100))|\(Int(z.2 * 100))", name: z.0, la: z.1, lo: z.2)
    }

    /// Reiseziel nahe der Kartenmitte (Web DEST), nur bei Stadt-Ausschnitt
    private func naechstesZiel() -> (String, Double, Double)? {
        guard !welt, let r = modell.reise ?? vorschau, let k = steuerung.kamera, steuerung.breiteMeter < 150_000 else { return nil }
        let ziele = r.ziele.compactMap { z -> (String, Double, Double)? in
            guard let la = z.breite, let lo = z.laenge else { return nil }
            return (z.name, la, lo)
        }
        func abstand(_ la: Double, _ lo: Double) -> Double {
            let dx = (lo - k.laenge) * cos(k.breite * .pi / 180), dy = la - k.breite
            return dx * dx + dy * dy
        }
        guard let z = ziele.min(by: { abstand($0.1, $0.2) < abstand($1.1, $1.2) }), abstand(z.1, z.2) < 0.25 else { return nil }
        return z
    }

    /// Laufende Reise: heute; sonst alle Tage
    /// Vorschau: zehn Stopps am Tag (je ein Ort leicht versetzt vom ersten Stopp)
    static func vieleStopps(_ r: Reise, tag: String?) -> Reise {
        guard let t = tag, case .objekt(var o) = r.roh, let erster = r.stopps(t).first(where: { $0.hatLage }),
              let la = erster.breite, let lo = erster.laenge else { return r }
        var orte = o["places"]?.objekt ?? [:]
        var reihe = o["order"]?[t]?.textListe ?? []
        let namen = ["Pastelaria", "Museu", "Jardim", "Igreja", "Mercado", "Livraria", "Praça", "Elevador"]
        for (i, n) in namen.enumerated() where reihe.count < 10 {
            let id = "vv\(i)"
            orte[id] = .objekt(["n": .text(n), "c": .text("sight"), "la": .zahl(la + Double(i + 1) * 0.0011), "lo": .zahl(lo + Double(i % 3) * 0.0012)])
            reihe.append(id)
        }
        o["places"] = .objekt(orte)
        var ord = o["order"]?.objekt ?? [:]
        ord[t] = .liste(reihe.map { .text($0) })
        o["order"] = .objekt(ord)
        return Reise(id: r.id, roh: .objekt(o))
    }

    /// Test „Erledigte gestapelt“ (Ferdinand 20.12.2026): zehn Stopps (Linie rollt), die ersten beiden erledigt
    static func ersteErledigt(_ r: Reise, tag: String?) -> Reise {
        guard let t = tag, case .objekt(var o) = r.roh else { return r }
        var dn = o["done"]?.objekt ?? [:]
        for s in r.stopps(t).filter({ !$0.istPlatzhalter }).prefix(2) { dn[s.id] = .wahr(true) }
        o["done"] = .objekt(dn)
        return Reise(id: r.id, roh: .objekt(o))
    }

    static func startTag(_ k: ReiseKopf) -> String? {
        let heute = heuteSchluessel()
        return k.status(heute: heute) == .jetzt ? heute : nil
    }

    // MARK: Karte

    private var karte: some View {
        MapLibreKarte(inhalt: Messen.inhalt { inhalt }, steuerung: steuerung, marken: marken,
                      markenAnsicht: { markenAnsicht($0) },
                      stoppGetippt: { id in stoppGetippt(id) },
                      sammelGetippt: { sammelGetippt($0) },
                      reiseGetippt: { reiseKreisGetippt($0) },
                      markeGetippt: { markeGetippt($0) },
                      markeZiehbar: { $0.id.hasPrefix("v|") && modell.darfSchreiben },
                      markeGezogen: { mk, la, lo in wegpunktGezogen(mk.id, la, lo) },
                      orteZeigen: orteZeigen && !weltAn,
                      kippenAus: kippenAus,
                      bezirke: bezirkeModell.stand,
                      bezirkeZeigen: bezirkeZeigen && !weltAn,
                      bezirkeHervor: weltAn ? [] : BezirkeModell.menge(bezirkHervor),
                      leihrad: LeihradModell.shared.stand,
                      leihradZeigen: leihradAn && oepnvZeigen && !weltAn,
                      oepnvZeigen: oepnvZeigen && !weltAn,
                      oepnvAus: KartenFilter.menge(oepnvAus),
                      orteAus: KartenFilter.menge(orteAus),
                      ortGetippt: { name, la, lo, kat in
                          trefferOeffnen(OrtTreffer(id: "poi|\(la)|\(lo)", name: name, adresse: "", breite: la, laenge: lo, kategorie: kat))
                      },
                      haltestelleGetippt: { haltestelleOeffnen($0) },
                      leihradGetippt: { id in mitPlatz { leihradStation = LeihradWahl(id: id) } },
                      bezirkGetippt: { id in mitPlatz { bezirkOffen = LeihradWahl(id: id) } },
                      kameraFertig: {
                          let b = steuerung.breiteMeter
                          // Globus wie Web (Zoom < log2(Höhe·π/512)+0,2 ≈ ganze Erdkugel sichtbar, ~5000 km Breite)
                          let g = b > 5_000_000
                          if g != amGlobus && (startKamera || !g) {
                              globusZuletzt = Date()
                              amGlobus = g
                              if g && vorschau == nil { weltModell.starten(ich: uid) }
                          }
                          // nur bei deutlicher Änderung setzen: der Wert ist beobachtet, jede Zuweisung zeichnete sonst die ganze
                          // Kartenseite samt Marken nach jeder Kamerabewegung neu (Apple: Abhängigkeiten nur bei echter Änderung auslösen)
                          let fb = FreundeStandort.shared.kartenBreite
                          if abs(log2(max(1, b) / max(1, fb))) > 0.4 { FreundeStandort.shared.kartenBreite = b }
                          // nur bei deutlicher Änderung neu bündeln (sonst zeichnet jede kleine Bewegung alle Marken neu)
                          if abs(log2(max(1, b) / max(1, kartenBreiteM))) > 0.4 { kartenBreiteM = b }
                          bezirkeLaden()
                          leihradLaden()
                          // Kartenmitte in einer geladenen Offline-Karte? Dann ohne Netz Karte statt Hinweis (Ferdinand 17.12.2026)
                          if let k = steuerung.kamera {
                              let d = OfflineKarten.shared.deckt(breite: k.breite, laenge: k.laenge)
                              if d != mitteOffline { mitteOffline = d }
                          }
                      },
                      langGedrueckt: welt || wegpunkte.etappe != nil ? nil : { la, lo in mitPlatz { markiert = MarkierterPunkt(breite: la, laenge: lo) } },
                      kartenTipp: wegpunkte.etappe == nil ? nil : { la, lo in wegpunktSetzen(la, lo) },
                      kannVerschieben: { id in kannZiehen(id) },
                      verschoben: { id, la, lo, p in
                          if id.hasPrefix("poi|") { if let i = stelleInLinie(p) { poiInLinie(id, an: i) } }
                          else if let sid = platzhalterUnter(p, fuer: id) { alsAlternative(id, fuer: sid) }
                          else if let i = stelleInLinie(p) { inLinie(id, an: i) }
                          else if modell.reise?.kannVerschieben(id) == true { ortVerschieben(id, la, lo) }
                      },
                      ziehtBei: { p in
                          let i = p.flatMap { stelleInLinie($0) }
                          if i != einfuegeStelle {
                              einfuegeStelle = i
                              if i != nil { UISelectionFeedbackGenerator().selectionChanged() }
                          }
                      })
            .ignoresSafeArea()
            .modifier(KartenWegpunkte(seite: self))
            .overlay(alignment: .bottomLeading) {
                // Hinweis sichtbar ohne Antippen (OSM/OpenFreeMap-Bedingungen)
                Text("© OpenFreeMap · © OpenMapTiles · © OpenStreetMap-Mitwirkende")
                    .font(.system(size: 9))
                    .foregroundStyle(Farbe.leise)
                    .padding(.leading, 12)
                    .padding(.bottom, 2)
                    .allowsHitTesting(false)
            }
            .onChange(of: bezirkeZeigen) { _, an in if an { bezirkeLaden() } }
            .onChange(of: leihradAn) { _, an in if an { leihradLaden() } }
            .task {
                // Live-Stand der Leihräder jede Minute, solange die Karte sichtbar ist (Web setInterval 30 s, Abruf ab 60 s)
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(60))
                    if leihradAn && oepnvZeigen && !weltAn { LeihradModell.shared.statusLaden() }
                }
            }
            .sheet(item: $bezirkOffen, onDismiss: { bereichZurueckHolen() }) { w in
                BezirkBlatt(name: w.id, reise: modell.reise, beobachter: beobachter) { bs in
                    gemerktZeigen = true
                    steuerung.zeigen(bs.flatMap { $0.ringe.flatMap { $0 } }.map { CLLocationCoordinate2D(latitude: $0[1], longitude: $0[0]) })
                    // Web nbshow: Gemerkt-Liste (offen) nach diesem Bezirk gefiltert öffnen, nach dem Schließen des Blatts
                    gemerktBezirk = bs.first?.name
                    bereichNachOrt = nil
                    Task { try? await Task.sleep(for: .milliseconds(350)); bereich = .gemerkt }
                }
                .presentationDetents([.height(220)])
                .blattGrund()
            }
            .sheet(item: $sammelListe, onDismiss: { bereichZurueckHolen() }) { l in
                if let r = modell.reise {
                    SammelListeBlatt(reise: r, ids: l.ids) { id in
                        Task { try? await Task.sleep(for: .milliseconds(350)); stoppGetippt(id) }
                    }
                }
            }
            .sheet(item: $leihradStation, onDismiss: { bereichZurueckHolen() }) { w in
                LeihradBlatt(id: w.id).presentationDetents([.height(330)]).blattGrund()
            }
            // Ort der Grundkarte oder Suchtreffer: Ortskarte wie Web poiCard
            .sheet(item: $suchZiel, onDismiss: { bereichZurueckHolen() }) { t in
                // Höhe misst die Ortskarte selbst (seit Freunde/Öffnungszeiten/ÖPNV wie Web poiCard, 16.12.)
                OrtTrefferBlatt(treffer: t, modell: modell, tag: tag,
                                station: modell.darfSchreiben || modell.reise == nil ? steuerung.naechsteHaltestelle(breite: t.breite, laenge: t.laenge) : nil) { text in
                    meldung = UntenMeldung(text, symbol: "mappin.and.ellipse")
                }
                .zielOeffnen { id in suchZiel = nil; zielKarte.wrappedValue = id }
            }
            .sheet(item: $haltestelle, onDismiss: { bereichZurueckHolen() }) { h in
                HaltestelleBlatt(station: h).presentationDetents([.height(h.linien.isEmpty ? 190 : 230)]).blattGrund()
            }
            .modifier(KartenNavigation(seite: self))
            .modifier(KartenZielAnsicht(seite: self))
    }

    /// Was die Karte zeichnet (Werte, damit nur bei Änderung neu gezeichnet wird)
    private var inhalt: KartenInhalt {
        var i = KartenInhalt()
        navLinien(&i)
        // wie Web: Sammelkreise und weit draußen Fotokreise je Ziel (17c clPlan, 13 farDraw; Ferdinand 18.12.2026)
        i.buendeln = true
        i.weltAn = weltAn
        i.keinWeit = NavigationModell.shared.laeuft || wegpunkte.etappe != nil
        i.reiseZiele = reiseZiele
        guard !weltAn, zielAnsicht == nil, let r = modell.reise else { return i }
        i.reise = r.id
        i.einTag = tag != nil
        i.wechsel = "\(r.id)|\(tag ?? "alle")"
        for h in r.hotels {
            guard let l = h.lage else { continue }
            i.unterkuenfte.append(.init(id: h.id, lage: .init(breite: l.breite, laenge: l.laenge), an: tag.map { h.von <= $0 && $0 <= h.bis } ?? true, name: h.name))
        }
        typealias K = KartenInhalt.Koord
        var gesehen = Set<String>()
        // Orte, Tage und Tag je Ort nur einmal je Durchlauf (vorher je Tag bzw. je Ort neu, Leistung 16.12.2026)
        let ix = ReiseIndex(r)
        for t in ix.tage where tag == nil || t.schluessel == tag {
            var n = 0
            for o in ix.stopps(t.schluessel) {
                // Unterkunft im Tag: kein nummerierter Stopp, sie steht als Haus-Punkt auf der Karte (Web: p.k==="hotel" → return)
                guard let la = o.breite, let lo = o.laenge, o.art != "hotel" else { continue }
                n += 1
                guard gesehen.insert(o.id).inserted else { continue }
                i.stopps.append(.init(id: o.id, nummer: n, farbe: Farbe.tagHex(t.nummer), erledigt: ix.erledigt(o.id), lage: K(breite: la, laenge: lo), name: o.name,
                                      foto: r.fotos(o.id).last, spot: o.art == "spot"))
            }
        }
        // weitere Orte (Kartenmenü): Gemerkt = nicht eingeplant (grau), Alle Orte = andere Tage (Tagesfarbe),
        // Besucht & Fotospots aus = erledigte weglassen
        for o in ix.orte.values where !gesehen.contains(o.id) && !o.istPlatzhalter && o.unterortVon == nil {
            guard let la = o.breite, let lo = o.laenge, o.art != "hotel" else { continue }
            let erl = ix.erledigt(o.id)
            if erl && !besuchtZeigen { continue }
            if let t = ix.tag(von: o.id) {
                guard alleOrteZeigen || (erl && besuchtZeigen && o.art == "photo"),
                      let tg = ix.tagNach[t] else { continue }
                i.punkte.append(.init(id: o.id, farbe: Farbe.tagHex(tg.nummer), erledigt: erl, lage: K(breite: la, laenge: lo), name: o.name,
                                      foto: r.fotos(o.id).last, kategorie: o.kategorie))
            } else if gemerktZeigen && !KartenFilter.menge(gemerktAus).contains(o.kategorie) {
                i.punkte.append(.init(id: o.id, farbe: 0x8A949E, erledigt: erl, lage: K(breite: la, laenge: lo), name: o.name,
                                      foto: r.fotos(o.id).last, kategorie: o.kategorie, gemerkt: true))
            }
        }
        if let t = tag, !KartenFilter.menge(routeAus).contains(t), let tg = ix.tagNach[t] {
            let aus = KartenFilter.menge(etappenAus)
            for w in tagesWege where !aus.contains(EtappenAus.schluessel(tag: t, nach: w.nach.id)) {
                guard let l = wegeModell.linien[w.id] else { continue }
                // Web legsel: aufgeklappte Etappe kräftig, die anderen blass (0,28)
                let blass = planOffen && gewaehlteEtappe != nil && gewaehlteEtappe != w.nach.id
                i.linien.append(.init(id: w.id, farbe: Farbe.tagHex(tg.nummer), art: w.art == .auto ? .weg : .wegGestrichelt,
                                      punkte: l.map { K(breite: $0.latitude, laenge: $0.longitude) }, blass: blass))
            }
        }
        if beobachter, let r = modell.reise {
            for e in beobachterEtappen {
                guard let l = wegeModell.beobachterLinien[e.id] else { continue }
                let nr = r.tage.first(where: { $0.schluessel == e.tag })?.nummer ?? 1
                i.linien.append(.init(id: e.id, farbe: Farbe.tagHex(nr), art: .wegGestrichelt,
                                      punkte: l.map { K(breite: $0.latitude, laenge: $0.longitude) }))
            }
        }
        // Flüge der Reise als Bogen (Web flSet: am gewählten Tag bzw. alle bei „Alle Tage“)
        for f in sichtbareFluege {
            i.linien.append(.init(id: "fl|\(f.flug.id)", farbe: 0x17212C, art: .flug, punkte: f.bogen))
        }
        if let v = weg {
            for (n, a) in v.abschnitte.enumerated() where !a.verlauf.isEmpty {
                i.linien.append(.init(id: "v\(n)", farbe: UInt32(a.farbe ?? "6E6E73", radix: 16) ?? 0x6E6E73,
                                      art: a.istFahrt ? .fahrt : .fussweg,
                                      punkte: a.verlauf.map { K(breite: $0.breite, laenge: $0.laenge) }))
            }
        }
        if let a = fahrt.abschnitt, !a.verlauf.isEmpty {
            i.linien.append(.init(id: "fz", farbe: FahrtAnzeige.farbe(a), art: .fahrt,
                                  punkte: a.verlauf.map { K(breite: $0.breite, laenge: $0.laenge) }))
        }
        i.gewaehlt = auswahl
        return i
    }

    /// Personen auf der Karte (Ferdinand 16.12.2026: mehrere an einer Stelle müssen erkennbar sein, niemand doppelt):
    /// wer als Freund teilt, steht nur als Freund da (Profilbild, gebündelt); Mitreisende direkt daneben zählen in dessen
    /// Zahl mit (`extra`, Schlüssel = Freunde-Kennung), Mitreisende untereinander werden gebündelt (`mit`, Neueste zuerst)
    struct PersonenLage {
        var gruppen: [StandortLogik.Gruppe] = []
        var extra: [String: [MitreisendeLogik.Position]] = [:]
        var mit: [[MitreisendeLogik.Position]] = []
    }
    static func freundKennung(_ g: StandortLogik.Gruppe) -> String { "f|" + g.mitglieder.map(\.uid).joined(separator: "+") }

    private var personen: PersonenLage {
        var l = PersonenLage()
        l.gruppen = FreundeStandort.shared.gruppen
        let freunde = Set(l.gruppen.flatMap { $0.mitglieder.map(\.uid) })
        let t = Date().timeIntervalSince1970 * 1000
        let abstand = max(30, kartenBreiteM * 40 / 393)
        for p in MitreisendeStandort.shared.sichtbar(jetzt: t) where !freunde.contains(p.uid) {
            if let g = l.gruppen.first(where: { StandortLogik.entfernung($0.breite, $0.laenge, p.breite, p.laenge) < abstand }) {
                l.extra[Self.freundKennung(g), default: []].append(p)
            } else if let i = l.mit.firstIndex(where: { StandortLogik.entfernung($0[0].breite, $0[0].laenge, p.breite, p.laenge) < abstand }) {
                l.mit[i].append(p)
            } else {
                l.mit.append([p])
            }
        }
        l.mit = l.mit.map { g in g.sorted { $0.um > $1.um } }
        return l
    }

    /// Freunde-Gruppe zu einer Marken-Kennung („f|uid+uid“, mit Mitreisenden daneben „…#n“)
    private func freundGruppe(_ id: String, in l: PersonenLage) -> StandortLogik.Gruppe? {
        let k = id.split(separator: "#").first.map(String.init) ?? id
        return l.gruppen.first { Self.freundKennung($0) == k }
    }

    /// SwiftUI-Marken: Freunde, Welt-Kreise, Suchtreffer
    private var marken: [KartenMarke] {
        typealias K = KartenInhalt.Koord
        var m: [KartenMarke] = []
        // Reisen/Ziele weit draußen und am Globus: Fotokreise als Kartenbilder (KartenPunkteEbene, Web farDraw)
        if vorschau == nil || Beispielschutz.an {   // Rundgang zeigt die Beispiel-Freunde
            let l = personen
            for g in l.gruppen {
                let k = Self.freundKennung(g), n = l.extra[k]?.count ?? 0
                m.append(.init(id: n > 0 ? "\(k)#\(n)" : k, lage: K(breite: g.breite, laenge: g.laenge)))
            }
            // Mitreisende (Web drawLocs): Schlüssel mit „alt“ und Anzahl, damit die Marke beim Verblassen/Bündeln neu gezeichnet wird
            let t = Date().timeIntervalSince1970 * 1000
            for g in l.mit {
                let p = g[0]
                m.append(.init(id: "r|\(p.alt(jetzt: t) ? 1 : 0)-\(g.count)|\(p.uid)", lage: K(breite: p.breite, laenge: p.laenge)))
            }
        }
        let nav = NavigationModell.shared
        for g in nav.laeuft ? nav.amWeg : [] {
            m.append(.init(id: "g|\(g.id)", lage: K(breite: g.lage.breite, laenge: g.lage.laenge)))
        }
        if nav.laeuft, let p = nav.anzeigeLage {
            m.append(.init(id: "n|\(navNorden ? Int(nav.richtung.rounded()) : 0)", lage: K(breite: p.breite, laenge: p.laenge)))
        }
        // gemerkte Orte des gezeigten Ziels (Web zsItems): Lesezeichen
        for o in zielOrte {
            guard let la = o.breite, let lo = o.laenge else { continue }
            m.append(.init(id: "z|\(o.id)", lage: K(breite: la, laenge: lo)))
        }
        m += wegpunktMarken
        m += fahrtMarken
        if let z = suchZiel { m.append(.init(id: "s|\(z.id)", lage: K(breite: z.breite, laenge: z.laenge))) }
        if let p = markiert { m.append(.init(id: "m|\(p.id)", lage: K(breite: p.breite, laenge: p.laenge))) }
        // Flugzeug in der Mitte des Bogens (Web fl-pl), Richtung im Schlüssel
        for f in sichtbareFluege where f.bogen.count > 2 {
            let mi = f.bogen.count / 2
            m.append(.init(id: "p|\(Int(f.richtung.rounded()))|\(f.flug.id)", lage: f.bogen[mi]))
        }
        return m
    }

    /// Sammelkreise wie Apple/Web (Ferdinand: „nichts berührt sich“, clPlan): Ziele näher als ein Zehntel der
    /// sichtbaren Kartenbreite werden zu einem Kreis mit Zahl gebündelt
    private var weltGruppen: [[WeltModell.Punkt]] {
        let r = kartenBreiteM / 10
        var gruppen: [[WeltModell.Punkt]] = []
        for p in weltPunkte {
            if let i = gruppen.firstIndex(where: { g in
                let q = g[0]
                let dx = (p.laenge - q.laenge) * 111_320 * cos(p.breite * .pi / 180), dy = (p.breite - q.breite) * 110_574
                return dx * dx + dy * dy < r * r
            }) { gruppen[i].append(p) } else { gruppen.append([p]) }
        }
        return gruppen
    }

    /// Weit draußen (Zoom < 9) und am Globus je Ziel ein Fotokreis (Web farItems): alle eigenen Reisen und Ziele, nicht archiviert;
    /// beobachtete nur, wenn gewählt. Gewählt = aktuelle Reise (nicht in der Welt-Ansicht) bzw. das gezeigte Ziel.
    private var reiseZiele: [KartenInhalt.ReiseZiel] {
        typealias K = KartenInhalt.Koord
        let cur = welt ? nil : (zielAnsicht ?? kopf?.id)
        if let r = vorschau {
            let zs = r.ziele.compactMap { z -> (String, Double, Double)? in z.breite.flatMap { la in z.laenge.map { (z.name, la, $0) } } }
            return zs.map { z in
                .init(reise: r.id, name: z.0, reiseName: r.name, lage: K(breite: z.1, laenge: z.2), gewaehlt: !welt, alle: zs.count,
                      titelbild: nil, farbe: ReiseMenue.farbe(id: r.id, eigene: nil), kuerzel: ReiseMenue.kuerzel(r.name), istZiel: false)
            }
        }
        var out: [KartenInhalt.ReiseZiel] = []
        for k in reisen.reisen where !k.archiviert && !k.geloescht && (!k.istBeobachter(uid) || k.id == cur) {
            var os: [(String, Lage)] = k.zielLagen.enumerated().map { n, l in (k.zielLagen.count == k.ziele.count ? k.ziele[n] : k.name, l) }
            if os.isEmpty, let p = k.ortPunkte.first { os = [(k.name, Lage(breite: p.breite, laenge: p.laenge))] }
            for o in os {
                out.append(.init(reise: k.id, name: o.0.isEmpty ? k.name : o.0, reiseName: k.name, lage: K(breite: o.1.breite, laenge: o.1.laenge),
                                 gewaehlt: k.id == cur, alle: os.count, titelbild: k.istZiel ? nil : k.titelbild,
                                 farbe: k.istZiel ? 0x17212C : ReiseMenue.farbe(id: k.id, eigene: k.titelFarbe), kuerzel: ReiseMenue.kuerzel(k.name.isEmpty ? "R" : k.name),
                                 istZiel: k.istZiel))
            }
        }
        return out
    }

    /// Reise-Fotokreis angetippt (Web farTap): gewählte Reise → hineinzoomen; andere Reise/Ziel → wählen und hinfliegen
    func reiseKreisGetippt(_ k: KartenBuendel.ReiseKreis) {
        switch KartenBuendel.tipp(k) {
        case .zielePunkte(let p):
            if welt { welt = false }
            steuerung.zeigen(p.map { CLLocationCoordinate2D(latitude: $0[0], longitude: $0[1]) })
        case .ganzeReise:
            if welt { welt = false } else { reiseGanzZeigen() }
        case .ziel(let la, let lo):
            if welt { welt = false }
            steuerung.fliegen(zu: CLLocationCoordinate2D(latitude: la, longitude: lo), meter: KartenBuendel.meterProPunkt(zoom: 12, breite: la) * 393)
        case .andereReise(let id):
            if zielAnsicht != nil { zielAnsicht = nil }
            gewaehlteId = id
            if welt { welt = false } else { reiseAnfliegen(id) }
        }
    }

    /// Sammelkreis angetippt (Web clTap): Orte liegen auseinander → hineinzoomen (bis sie einzeln stehen), sonst Liste
    func sammelGetippt(_ ids: [String]) {
        guard let r = modell.reise else { return }
        let lagen: [(breite: Double, laenge: Double)] = ids.compactMap { id in
            if let o = r.orte[id], let la = o.breite, let lo = o.laenge { return (la, lo) }
            if let h = r.hotels.first(where: { $0.id == id }), let l = h.lage { return (l.breite, l.laenge) }
            return nil
        }
        if KartenBuendel.hineinzoomen(lagen) {
            steuerung.zeigen(lagen.map { CLLocationCoordinate2D(latitude: $0.breite, longitude: $0.laenge) }, minM: 1.2)
        } else {
            mitPlatz { sammelListe = SammelListe(ids: ids) }
        }
    }

    /// Ganze Reise ins Bild (Web fitAll): Unterkünfte und Stopps aller Tage
    func reiseGanzZeigen() {
        guard let r = modell.reise else { return }
        var p = r.hotels.compactMap(\.lage).map { CLLocationCoordinate2D(latitude: $0.breite, longitude: $0.laenge) }
        for t in r.tage { p += r.stopps(t.schluessel).compactMap { o in o.breite.flatMap { la in o.laenge.map { CLLocationCoordinate2D(latitude: la, longitude: $0) } } } }
        if p.count > 1 { steuerung.zeigen(p) } else { allesZeigen() }
    }

    /// Reiseziele in der Welt; in der Vorschau aus der Beispielreise (dort lädt kein Firestore)
    var weltPunkte: [WeltModell.Punkt] {
        if let r = vorschau {
            return r.ziele.compactMap { z in
                guard let la = z.breite, let lo = z.laenge else { return nil }
                return WeltModell.Punkt(id: "\(r.id)|z|\(z.name)", name: z.name, breite: la, laenge: lo, reise: r.id, reiseName: r.name, art: "v")
            }
        }
        return weltModell.staedte + weltModell.geplant
    }

    private func markenAnsicht(_ mk: KartenMarke) -> AnyView {
        let teile = mk.id.split(separator: "|", maxSplits: 2).map(String.init)
        switch teile.first {
        case "w":
            let v = teile.count > 1 && teile[1] == "v"
            return AnyView(Circle()
                .fill(v ? Farbe.akzent : Color.white)
                .overlay(Circle().stroke(v ? Color.white : Farbe.akzent, lineWidth: 2))
                .frame(width: 16, height: 16)
                .shadow(radius: 2)
                .padding(8))
        case "v":
            return AnyView(WegpunktMarke(farbe: tagFarbe, waehlen: wegpunkte.etappe != nil))
        case "h":
            // Unterkunft (Web mkiHotel): dunkles Quadrat mit Bett, Unterkünfte anderer Tage blasser
            return AnyView(UnterkunftMarke(an: teile.count > 1 && teile[1] == "1"))
        case "fz":
            // Halt der gezeigten Fahrt: fz|<Stelle>|<wichtig 0/1>
            guard let a = fahrt.abschnitt, teile.count > 2, let i = Int(teile[1]) else { return AnyView(EmptyView()) }
            let h = FahrtAnzeige.halte(a), wichtig = teile[2].hasPrefix("1")
            return AnyView(FahrtHaltMarke(farbe: Color(hex: FahrtAnzeige.farbe(a)), wichtig: wichtig,
                                          name: wichtig || h.count <= 14 ? (h.indices.contains(i) ? h[i].name : nil) : nil))
        case "c":
            // Sammelkreis (Web 15-welt): weißer Kreis, Ring in Akzentfarbe, Anzahl
            return AnyView(Text(teile.count > 1 ? teile[1] : "")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color(hex: 0x1C1C1E))   // Kreis bleibt auch im Dunkelmodus weiß
                .frame(width: 34, height: 34)
                .background(Color.white, in: Circle())
                .overlay(Circle().stroke(Farbe.akzent, lineWidth: 2.5))
                .shadow(color: .black.opacity(0.18), radius: 4, y: 1)
                .padding(6))
        case "p":
            // Flugzeug auf dem Flugbogen, in Flugrichtung gedreht (Web flplane)
            let grad = teile.count > 1 ? Double(teile[1]) ?? 0 : 0
            return AnyView(Image(systemName: "airplane")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Farbe.text)
                .shadow(color: .white, radius: 1.5)
                .rotationEffect(.degrees(grad - 90))
                .padding(10))
        case "m":
            // Nadel des markierten Punkts (Web lpMark)
            return AnyView(Image(systemName: "mappin")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(Farbe.loeschen)
                .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
                .offset(y: -14))
        case "z":
            // gemerkter Ort des Ziels (Web zsItems, Symbol save): Lesezeichen in der Ziel-Farbe
            return AnyView(Image(systemName: "bookmark.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(ZielFarbe.von(zielAnsicht ?? ""), in: Circle())
                .overlay(Circle().stroke(.white, lineWidth: 2))
                .shadow(color: .black.opacity(0.18), radius: 3, y: 1)
                .padding(6))
        case "g":
            // Gemerktes am Weg (Web navNear): kleines Lesezeichen
            return AnyView(Image(systemName: "bookmark.fill")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Farbe.aufAkzent)
                .frame(width: 26, height: 26)
                .background(Farbe.akzent.opacity(0.85), in: Circle())
                .overlay(Circle().stroke(.white, lineWidth: 2))
                .padding(6))
        case "n":
            // eigener Standort in der Navigation: blauer Kreis mit Pfeil (bei Norden oben in Fahrtrichtung gedreht)
            let grad = teile.count > 1 ? Double(teile[1]) ?? 0 : 0
            return AnyView(Image(systemName: "location.north.fill")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(Farbe.aufAkzent)
                .rotationEffect(.degrees(grad))
                .frame(width: 34, height: 34)
                .akzentFlaeche(Circle())
                .overlay(Circle().stroke(.white, lineWidth: 3))
                .shadow(color: .black.opacity(0.25), radius: 3, y: 1))
        case "r":
            let uid = teile.count > 2 ? teile[2] : ""
            if let g = personen.mit.first(where: { $0[0].uid == uid }) {
                return AnyView(MitreisenderMarke(position: g[0], weitere: g.count - 1))
            }
            return AnyView(EmptyView())
        case "f":
            let l = personen
            if let g = freundGruppe(mk.id, in: l) {
                return AnyView(FreundeGruppeBild(gruppe: g, extra: (l.extra[Self.freundKennung(g)] ?? []).map(\.uid)))
            }
            return AnyView(EmptyView())
        default:
            let symbol = suchZiel.map { Kategorie.symbol($0.kategorie) } ?? "mappin"
            return AnyView(Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Farbe.aufAkzent)
                .frame(width: 32, height: 32)
                .akzentFlaeche(Circle())
                .overlay(Circle().stroke(.white, lineWidth: 2))
                .shadow(radius: 2))
        }
    }

    /// Punkt angetippt: Unterkunft → Ortskarte der Unterkunft (Web select(h)), sonst Ort wählen
    private func stoppGetippt(_ id: String?) {
        guard let id else { return }
        if let r = modell.reise, r.orte[id] == nil, let h = r.hotels.first(where: { $0.id == id }) {
            ortBlattOeffnen(OrtAuswahl(ort: Reise.alsOrt(h), tag: tag ?? h.von))
            return
        }
        auswahl = id
    }

    private func markeGetippt(_ mk: KartenMarke) {
        let teile = mk.id.split(separator: "|", maxSplits: 2).map(String.init)
        switch teile.first {
        case "w":
            // Kennung „w|<art>|<Punkt-ID>“, die Punkt-ID enthält selbst „|“
            let pid = String(mk.id.dropFirst(4))
            if let p = weltPunkte.first(where: { $0.id == pid }) {
                // Antippen zoomt hinein (Web: Reise wählen und hinfliegen); gleiche Reise am Globus: nur hinfliegen
                gewaehlteId = p.reise
                if welt { welt = false } else { reiseAnfliegen(p.reise) }
            }
        case "c":
            // Sammelkreis: auf seine Ziele zoomen
            let erster = teile.count > 2 ? teile[2] : ""
            if let g = weltGruppen.first(where: { $0.first?.id == erster }) {
                steuerung.zeigen(g.map { CLLocationCoordinate2D(latitude: $0.breite, longitude: $0.laenge) })
            }
        case "p":
            let fid = teile.count > 2 ? teile[2] : ""
            if let f = modell.reise?.fluege.first(where: { $0.id == fid }) { mitPlatz { flugOffen = f } }
        case "v":
            wegpunktGetippt(mk.id)
        case "h":
            // Unterkunft antippen: Ortskarte der Unterkunft (Web select(h))
            if let r = modell.reise, teile.count > 2, let h = r.hotels.first(where: { $0.id == teile[2] }) {
                ortBlattOeffnen(OrtAuswahl(ort: Reise.alsOrt(h), tag: tag ?? h.von))
            }
        case "g":
            navAmWeg = String(mk.id.dropFirst(2))
        case "z":
            // Ortskarte wie ein Suchtreffer (Web zsQ): dort „Zum Tag“/Merken
            if let o = zielOrte.first(where: { $0.id == String(mk.id.dropFirst(2)) }), let la = o.breite, let lo = o.laenge {
                trefferOeffnen(OrtTreffer(id: o.id, name: o.name, adresse: o.roh["addr"]?.text ?? "", breite: la, laenge: lo, kategorie: o.kategorie))
            }
        case "r":
            let uid = teile.count > 2 ? teile[2] : ""
            if let g = personen.mit.first(where: { $0[0].uid == uid }), g.count > 1 {
                // mehrere Mitreisende an einer Stelle (Web: „Anna und Ben sind hier“)
                let namen = g.map { p in let n = ProfilLader.shared.name(p.uid); return n.isEmpty ? p.name : n }
                MitreisendeStandort.shared.meldung = UntenMeldung(ListFormatter.localizedString(byJoining: namen) + " sind hier", symbol: "location")
            } else {
                MitreisendeStandort.shared.getippt(uid)
            }
        case "f":
            let l = personen
            if let g = freundGruppe(mk.id, in: l) {
                // am Globus erst hineinzoomen wie bei Reisen (Ferdinand 16.12.), sonst Liste „Freunde“
                if weltAn { steuerung.fliegen(zu: CLLocationCoordinate2D(latitude: g.breite, longitude: g.laenge), meter: 20_000) }
                else {
                    let auch = (l.extra[Self.freundKennung(g)] ?? []).map { p in let n = ProfilLader.shared.name(p.uid); return n.isEmpty ? p.name : n }
                    mitPlatz { FreundeStandort.shared.offen = FreundeStandort.Offen(hier: g.mitglieder.map(\.uid), auch: auch) }
                }
            }
        default: break
        }
    }

    /// Ortskarte seitlich gewischt: Punkt auf der Karte wählen und hinschieben (Zoom bleibt)
    func ortGewechselt(_ id: String) {
        auswahl = id
        if let o = modell.reise?.orte[id], let la = o.breite, let lo = o.laenge {
            steuerung.mitte(CLLocationCoordinate2D(latitude: la, longitude: lo))
        }
    }

    /// Ortskarte öffnen; ist ein Kartenbereich offen (Plan, Suche, Gemerkt), macht er Platz und kommt danach zurück
    /// (Web: Tipp auf einen Punkt klappt den Tagesplan ein, Schließen stellt die Lage wieder her)
    private func ortBlattOeffnen(_ a: OrtAuswahl) {
        guard ortBlatt == nil else { ortBlatt = a; return }
        mitPlatz { ortBlatt = a }
    }
    /// Ort der Grundkarte/Suchtreffer bzw. Haltestelle: ebenso Platz machen lassen
    private func trefferOeffnen(_ t: OrtTreffer) { mitPlatz { suchZiel = t } }
    private func haltestelleOeffnen(_ h: Haltestelle) { mitPlatz { haltestelle = h } }
    /// Reise-Menü, Kartenebenen, Tavi, Rückblick: auch bei offener Suche/Gemerkt/Plan (Ferdinand 16.12.2026: Kachel reagierte,
    /// Menü ging nicht auf – zwei Blätter an derselben Ansicht gehen nicht). Bereich fährt weg, beim Schließen kommt er zurück.
    fileprivate func blattOeffnen(_ b: KartenBlatt) { mitPlatz { blatt = b } }

    /// Blätter, bei denen die Karte dahinter bedienbar bleibt (Ortskarte, Treffer, Haltestelle, markierter Punkt …)
    private var kleinesBlattOffen: Bool {
        ortBlatt != nil || suchZiel != nil || haltestelle != nil || markiert != nil || leihradStation != nil || bezirkOffen != nil
            || sammelListe != nil || flugOffen != nil || etappe != nil || FreundeStandort.shared.offen != nil
    }
    private func kleineBlaetterZu() {
        ortBlatt = nil; suchZiel = nil; haltestelle = nil; markiert = nil; leihradStation = nil; bezirkOffen = nil
        sammelListe = nil; flugOffen = nil; etappe = nil
        if FreundeStandort.shared.offen != nil { FreundeStandort.shared.offen = nil }
    }

    /// Offener Kartenbereich fährt zuerst weg (zwei Blätter gleichzeitig gehen nicht), danach öffnet das neue Blatt.
    /// Gilt für jeden Tipp auf die Karte: SwiftUI hebt ein zweites Blatt sonst auf und zeigt es erst, wenn das erste geschlossen wird
    private func mitPlatz(_ oeffnen: @escaping () -> Void) {
        guard bereich != nil || kleinesBlattOffen else { oeffnen(); return }
        if let b = bereich { bereichNachOrt = b }
        bereich = nil
        kleineBlaetterZu()
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            oeffnen()
        }
    }

    /// Web tbHome auf der Karte: Ortskarte, Bereiche, Suche, Menüs zu, geschobene Seiten zurück; Ausschnitt bleibt
    private func allesSchliessen() {
        menueZurueck = false
        bereichNachOrt = nil
        blatt = nil
        bereich = nil
        kleineBlaetterZu()
        auswahl = nil
        withAnimation(Bewegung.bereich) {
            planOffen = false
        }
        if !pfad.isEmpty { pfad = NavigationPath() }
    }

    /// Halten + Ziehen erlaubt: eigener Ort (verschieben) oder, beim Planen mit sichtbarer Tageslinie, jeder Ort der Reise (einplanen)
    private func kannZiehen(_ id: String) -> Bool {
        guard !welt, modell.darfSchreiben, let r = modell.reise else { return false }
        if id.hasPrefix("poi|") { return tag != nil && !unterwegs && !beobachter }
        if r.kannVerschieben(id) { return true }
        return tag != nil && !unterwegs && !beobachter && r.orte[id].map { !$0.istPlatzhalter && $0.art != "hotel" } == true
    }

    /// Fingerstelle über der Tageslinie → Einfügestelle (0 … Anzahl sichtbarer Stopps), sonst nil
    /// Fingerstelle → Zeile der Tageslinie (Rollstand eingerechnet; seit 20.12.2026 rollt die Linie statt zu blättern)
    /// Erledigte stehen oben als Stapel (eine Zeile, Ferdinand 20.12.2026): Zeile 0 = erster Kreis darunter
    private func zeileInLinie(_ p: CGPoint) -> Double {
        let stapel: CGFloat = {
            guard let r = modell.reise, let t = tag, !TagesLinie.teile(r, t).erledigt.isEmpty else { return 0 }
            return TagesLinie.raster
        }()
        return Double((p.y - linienRahmen.minY - TagesLinie.randOben - stapel + linienVersatz) / TagesLinie.raster)
    }

    private func stelleInLinie(_ p: CGPoint) -> Int? {
        guard tag != nil, !unterwegs, !beobachter, linienRahmen.width > 0,
              linienRahmen.insetBy(dx: -24, dy: -20).contains(p), let r = modell.reise, let t = tag else { return nil }
        let i = Int(zeileInLinie(p).rounded())
        return TagesLinie.stelle(zeile: max(0, i), r, t)
    }

    /// Platzhalter der Tageslinie unter dem Finger (Web kvSlotHit: mittlere Hälfte des Eintrags), nur für gemerkte Orte (kvSlotCan)
    private func platzhalterUnter(_ p: CGPoint, fuer id: String) -> String? {
        guard tag != nil, !unterwegs, !beobachter, linienRahmen.width > 0,
              linienRahmen.insetBy(dx: -24, dy: 0).contains(p), let r = modell.reise, let t = tag,
              let o = r.orte[id], !o.istPlatzhalter, o.art != "hotel", o.unterortVon == nil, r.tag(von: id) == nil else { return nil }
        let stopps = TagesLinie.teile(r, t).linie
        let y = zeileInLinie(p)
        let k = Int(y.rounded(.down)), rest = y - Double(k)
        guard k >= 0, k < stopps.count, rest >= 0.25, rest <= 0.75, stopps[k].istPlatzhalter else { return nil }
        return stopps[k].id
    }

    /// Ort der Grundkarte auf die Tageslinie gezogen (Web kvDropAt „poi“ → poiAdd("day", at)): als Ort der Reise anlegen,
    /// an der Stelle einplanen; schon in der Reise → wie ein vorhandener Ort behandeln. Rückgängig löscht den neuen Ort wieder.
    private func poiInLinie(_ kennung: String, an i: Int) {
        let teile = kennung.split(separator: "|", maxSplits: 4).map(String.init)
        guard teile.count == 5, let la = Double(teile[2]), let lo = Double(teile[3]), let r = modell.reise, let t = tag else { return }
        let name = teile[4], lage = Lage(breite: la, laenge: lo)
        if let da = r.orte.values.first(where: { o in
            guard !o.istPlatzhalter, let l = Lage.aus(o.roh) else { return false }
            return l.entfernung(lage) < 120 && GemerktZiele.schluessel(o.name) == GemerktZiele.schluessel(name)
        }) {
            inLinie(da.unterortVon ?? da.id, an: i)
            return
        }
        let vor = r.stopps(t).map(\.id)
        let neu = ReiseBearbeiten.neueId("w")
        let e = JSONWert(beliebig: OrtTreffer(id: neu, name: name, adresse: "", breite: la, laenge: lo, kategorie: teile[1]).placesEintrag)
        let tagNr = r.tage.first { $0.schluessel == t }?.nummer ?? 0
        Task {
            if let f = await modell.aendern(.ortAnlegen(id: neu, eintrag: e, tag: t)) { meldung = UntenMeldung(f, fehler: true); return }
            var folge = (modell.reise?.roh["order"]?[t]?.textListe ?? []).filter { $0 != neu }
            let ziel = i < vor.count ? folge.firstIndex(of: vor[i]) ?? folge.count : (vor.last.flatMap { folge.firstIndex(of: $0) }.map { $0 + 1 } ?? folge.count)
            folge.insert(neu, at: min(ziel, folge.count))
            _ = await modell.aendern(.reihenfolge(tag: t, ids: folge))
            meldung = UntenMeldung("„\(name)“ an Tag \(tagNr) eingeplant", symbol: "calendar.badge.plus") {
                _ = Task { _ = await modell.aendern(.gemerkt(.loeschen(ort: neu))) }
            }
        }
    }

    /// Gemerkten Ort auf einen Platzhalter gezogen: wird dessen Alternative (Web slotAfterAdd), mit Rückgängig
    private func alsAlternative(_ id: String, fuer sid: String) {
        guard let r = modell.reise else { return }
        let name = r.orte[id]?.name ?? "Ort", pn = r.orte[sid]?.name ?? "Platzhalter"
        Task {
            if let f = await modell.aendern(.platzhalterAlternative(platzhalter: sid, ort: id)) {
                meldung = UntenMeldung(f, fehler: true)
                return
            }
            meldung = UntenMeldung("„\(name)“ ist Alternative für „\(pn)“", symbol: "arrow.triangle.branch") {
                _ = Task { _ = await modell.aendern(.platzhalterAlternative(platzhalter: sid, ort: id)) }
            }
        }
    }

    /// Kartenpunkt auf die Tageslinie gezogen (Web kvDropAt): einplanen bzw. vom anderen Tag holen bzw. umsortieren,
    /// an der Stelle `i`; Meldung mit Rückgängig
    /// Neue Reihenfolge nach dem Ablegen an Stelle `i` der Linie (Stelle in allen Stopps, der gezogene Ort zählt dort noch mit):
    /// ohne den Ort, vor dem Stopp an Stelle i einfügen (sonst ans Ende der sichtbaren). Liegt der Ort schon vor der Stelle,
    /// rückt sie um eins nach vorn (Mac-Prüfung 20.12.2026: „Pastelaria“ zwischen Igreja und Mercado landete hinter Mercado).
    static func neueFolge(alt: [String], stopps: [String], id: String, an i: Int) -> [String] {
        var ohne = alt.filter { $0 != id }
        let vor = stopps.filter { $0 != id }
        let k = i - (stopps.prefix(i).contains(id) ? 1 : 0)
        let ziel = k < vor.count ? ohne.firstIndex(of: vor[k]) ?? ohne.count : (vor.last.flatMap { ohne.firstIndex(of: $0) }.map { $0 + 1 } ?? ohne.count)
        ohne.insert(id, at: min(max(0, ziel), ohne.count))
        return ohne
    }

    private func inLinie(_ id: String, an i: Int) {
        guard let r = modell.reise, let t = tag, let o = r.orte[id] else { return }
        let stopps = r.stopps(t).map(\.id)
        let altFolge = r.roh["order"]?[t]?.textListe ?? []
        let vonTag = r.tag(von: id)
        let altVonFolge = vonTag.map { r.roh["order"]?[$0]?.textListe ?? [] }
        let neu = Self.neueFolge(alt: altFolge, stopps: stopps, id: id, an: i)
        let name = o.name
        let tagNr = r.tage.first { $0.schluessel == t }?.nummer ?? 0
        Task {
            var f: String?
            if vonTag == nil { f = await modell.aendern(.einplanen(ort: id, tag: t)) }
            else if vonTag != t { f = await modell.aendern(.stoppAufTag(ort: id, tag: t)) }
            if f == nil { f = await modell.aendern(.reihenfolge(tag: t, ids: neu)) }
            if let f { meldung = UntenMeldung(f, fehler: true); return }
            let text = vonTag == t ? "Reihenfolge geändert" : "„\(name)“ an Tag \(tagNr) eingeplant"
            meldung = UntenMeldung(text, symbol: "calendar.badge.plus") {
                Task {
                    if vonTag == nil { _ = await modell.aendern(.stoppEntfernen(ort: id)) }
                    else if let v = vonTag, v != t {
                        _ = await modell.aendern(.stoppAufTag(ort: id, tag: v))
                        if let a = altVonFolge { _ = await modell.aendern(.reihenfolge(tag: v, ids: a)) }
                    }
                    _ = await modell.aendern(.reihenfolge(tag: t, ids: altFolge.filter { $0 != id || vonTag == t }))
                }
            }
        }
    }

    /// Eigenen Ort auf der Karte verschoben (Web mvEnd): speichern, Meldung mit Rückgängig
    private func ortVerschieben(_ id: String, _ la: Double, _ lo: Double) {
        guard let r = modell.reise, let o = r.orte[id] else { return }
        let wurzel = o.roh["of"]?.text ?? id
        let alt = r.orte[wurzel] ?? o
        guard let ala = alt.breite, let alo = alt.laenge else { return }
        let name = alt.name
        Task {
            if let f = await modell.aendernMit({ ReiseAenderung.ortVerschieben(ort: id, breite: la, laenge: lo).anwenden(auf: $0) }) {
                meldung = UntenMeldung(f, fehler: true)
                return
            }
            meldung = UntenMeldung("„\(name)“ verschoben", symbol: "arrow.up.and.down.and.arrow.left.and.right") {
                Task { _ = await modell.aendernMit { ReiseAenderung.ortVerschieben(ort: wurzel, breite: ala, laenge: alo).anwenden(auf: $0) } }
            }
        }
    }

    /// Etappe im kompakten Plan aufgeklappt (Web legsel): von, nach und Wegpunkte ins Bild; zugeklappt wieder alle Stopps
    func etappeZeigen(_ e: (Ort, Ort)?, tag k: String) {
        guard let e else { gewaehlteEtappe = nil; allesZeigen(); return }
        let a = e.0, b = e.1
        gewaehlteEtappe = b.id
        let v = modell.reise?.wegpunkte(tag: k, nach: b.id) ?? []
        let p = [a, b].compactMap { o in o.breite.flatMap { la in o.laenge.map { CLLocationCoordinate2D(latitude: la, longitude: $0) } } }
            + v.map { CLLocationCoordinate2D(latitude: $0.breite, longitude: $0.laenge) }
        if p.count > 1 { steuerung.zeigen(p) }
    }

    private func zielLage(_ z: Ziel?) -> Lage? {
        guard let z, let la = z.breite, let lo = z.laenge else { return nil }
        return Lage(breite: la, laenge: lo)
    }

    /// Alle Stopps (des Tags) ins Bild (Web: k2Fit)
    func allesZeigen() {
        if let c = lageKamera { steuerung.kameraSetzen(c); startFreigeben(); return }
        var p = inhalt.stopps.map { CLLocationCoordinate2D(latitude: $0.lage.breite, longitude: $0.lage.laenge) }
        // Web fitDay: Tag ohne Stopps → Unterkunft/Ziel samt gemerkten Orten in der Nähe, sonst Umgebung des Ziels
        if p.count < 2, let r = modell.reise, !weltAn, zielAnsicht == nil {
            let h = r.hotels.first { hh in tag.map { t in hh.von <= t && t <= hh.bis } ?? true }?.lage ?? r.hotels.compactMap(\.lage).first
            let z = r.ziele.first { $0.breite != nil && $0.laenge != nil }
            if let c = h ?? zielLage(z) {
                let nah = inhalt.punkte.filter { $0.gemerkt && Lage(breite: $0.lage.breite, laenge: $0.lage.laenge).entfernung(c) < 15_000 }
                p += [CLLocationCoordinate2D(latitude: c.breite, longitude: c.laenge)]
                if nah.isEmpty && p.count < 2 {
                    p += [CLLocationCoordinate2D(latitude: c.breite + 0.012, longitude: c.laenge + 0.012), CLLocationCoordinate2D(latitude: c.breite - 0.012, longitude: c.laenge - 0.012)]
                }
                p += nah.map { CLLocationCoordinate2D(latitude: $0.lage.breite, longitude: $0.lage.laenge) }
            }
        }
        steuerung.zeigen(p)
        if !p.isEmpty { startFreigeben() }
    }

    /// Globus-Erkennung erst nach dem Flug der Start-Kamera zulassen (Flug ~1 s)
    private func startFreigeben() {
        guard !startKamera else { return }
        Task { try? await Task.sleep(for: .milliseconds(1500)); startKamera = true }
    }

    /// Flüge mit Bogen: am gewählten Tag (Abflug oder Ankunft), ohne Tag alle
    private var sichtbareFluege: [FlugBogen] {
        guard !weltAn, zielAnsicht == nil, let r = modell.reise else { return [] }
        return r.fluege.compactMap { f in
            guard tag == nil || f.abTag == tag || f.anTag == tag, let a = f.von?.lage, let b = f.nach?.lage else { return nil }
            return FlugBogen(flug: f, von: a, nach: b)
        }
    }

    /// Web lstSave: Reise, Tag, Welt, Ausschnitt
    private func lageMerken() {
        let id = kopf?.id, t = tag, w = welt, c = steuerung.kamera
        let b = (bereich ?? bereichNachOrt)?.rawValue, h = bereichStufe.wert == .large, o = ortBlatt?.ort.id
        LetzteLage.merken { l in
            l.reise = id; l.tag = t; l.welt = w; l.kamera = c
            l.bereich = b; l.hoch = h; l.ort = o
        }
    }

    /// Web lstRestore (einmal beim Start): Reise und Tag wählen, Ausschnitt setzen
    private func lageHolen() {
        guard !lageGeprueft else { return }
        lageGeprueft = true
        guard vorschau == nil, let l = LetzteLage.lesen() else { return }
        if let id = l.reise, reisen.reisen.isEmpty || reisen.reisen.contains(where: { $0.id == id }) {
            wartenderTag = .some(l.tag)
            gewaehlteId = id
        }
        welt = l.welt
        // Bereich (mit Höhe) und Ortskarte zurück, sobald die Reise geladen ist
        if !l.welt, l.bereich != nil || l.ort != nil {
            Task {
                for _ in 0..<20 where modell.reise?.id != l.reise { try? await Task.sleep(for: .milliseconds(300)) }
                guard let r = modell.reise, r.id == l.reise, blatt == nil, bereich == nil, ortBlatt == nil else { return }
                if let o = l.ort, r.orte[o] != nil {
                    auswahl = o
                } else if let b = l.bereich.flatMap(KartenBereichArt.init(rawValue:)) {
                    bereichZurueck = true
                    bereichStufe.wert = l.hoch == true ? .large : .medium
                    bereich = b
                }
            }
        }
        if let c = l.kamera {
            lageKamera = c
            steuerung.kameraSetzen(c)
            // danach wieder wie gewohnt (Tag wechseln zeigt den Tag)
            Task { try? await Task.sleep(for: .seconds(6)); lageKamera = nil }
        }
    }

    /// Ort aus der Tagesleiste bzw. dem kompakten Plan (Web kvgo): Ortskarte öffnen und hineinzoomen, Punkt bleibt über der
    /// Ortskarte sichtbar. Erst fliegen (halbe Höhe angenommen), dann – sobald die Ortskarte steht – nachrichten, falls sie
    /// anders hoch ist (Web revealPoint prüft nach dem Flug ebenso nach).
    fileprivate func ortAusLeiste(_ o: Ort) {
        auswahl = o.id
        guard let la = o.breite, let lo = o.laenge else { return }
        let k = CLLocationCoordinate2D(latitude: la, longitude: lo)
        steuerung.ortZeigen(k, zoom: 16, blattY: nil)
        Task { @MainActor in
            var vorher: CGFloat?, gleich = 0
            for _ in 0..<15 {
                try? await Task.sleep(for: .milliseconds(100))
                let y = BlattOben.shared.y
                if let y, let v = vorher, abs(y - v) < 1 { gleich += 1; if gleich >= 2 { break } } else { gleich = 0 }
                vorher = y
            }
            guard auswahl == o.id, let y = BlattOben.shared.y else { return }
            steuerung.ortZeigen(k, zoom: 16, blattY: y)
            // Vorschau/Oberflächentest: Lage des Punkts nach dem Flug ablesbar machen (y Punkt · Oberkante Ortskarte · Zoom)
            if vorschau != nil, !Beispielschutz.an {
                try? await Task.sleep(for: .seconds(1.8))
                if let l = steuerung.lageAufBild(k) {
                    ortLageTest = String(format: "%.0f;%.0f;%.2f", l.punkt.y, BlattOben.shared.y ?? -1, l.zoom)
                }
            }
        }
    }

    func zeigen(_ o: Ort) {
        guard let la = o.breite, let lo = o.laenge else { return }
        steuerung.fliegen(zu: CLLocationCoordinate2D(latitude: la, longitude: lo), meter: 900)
    }

    // MARK: Oben

    @ViewBuilder private var kopfleiste: some View {
        if let z = zielReise {
            ZielKartenKopf(ziel: z, gemerkt: zielOrte.count) { zielAnsicht = nil; allesZeigen() }
                .padding(.horizontal, 12)
                .padding(.top, 4)
        } else {
            reiseKopfleiste
        }
    }

    private var reiseKopfleiste: some View {
        KartenKopf(reise: kopf, tagNummer: modell.reise?.tage.first { $0.schluessel == tag }?.nummer,
                   tagText: tagKurz, welt: weltAn, unterwegs: $unterwegs,
                   reiseTippen: { blattOeffnen(.reiseMenue) },
                   plan: modell.reise, gewaehlt: tag, tagWaehlen: { tag = $0 }, rueckblick: { blattOeffnen(.rueckblick) },
                   tagStartOffen: vorschauStart == "tag")
            .padding(.horizontal, 12)
            .padding(.top, 4)
            .opacity(NavigationModell.shared.laeuft ? 0 : 1)
            .allowsHitTesting(!NavigationModell.shared.laeuft)
    }

    private var tagKurz: String {
        // Web kv-day: „So 13.“ (Wochentag ohne Punkt), bei allen Tagen „Alle“
        guard let t = tag, let tg = modell.reise?.tage.first(where: { $0.schluessel == t }), let d = tg.datum else { return "Alle" }
        let basis = Date.FormatStyle(date: .omitted, time: .omitted, locale: Locale(identifier: "de_DE"), timeZone: TimeZone(identifier: "UTC")!)
        let wt = d.formatted(basis.weekday(.abbreviated)).replacingOccurrences(of: ".", with: "")
        return "\(wt) \(d.formatted(basis.day()))."
    }

    // MARK: Links: Tageslinie

    @ViewBuilder private var tageslinie: some View {
        if !weltAn, zielAnsicht == nil, !NavigationModell.shared.laeuft, let r = modell.reise, let t = tag, let tg = r.tage.first(where: { $0.schluessel == t }),
           // leerer Tag in der Ansicht: keine Linie (Web kvLineRender: ohne Stopps nur „+“ beim Planen)
           !(r.stopps(t).isEmpty && (unterwegs || beobachter)) {
            // Tipp auf die Leiste: sie wächst an derselben Stelle zur Glas-Insel mit dem Plan (Web kvPlan, Ferdinand 14.12.
            // IMG_3476/3477: kein zweites Menü mit Pfeil daneben, die schmale Leiste verschwindet solange)
            ZStack(alignment: .leading) {
                if planOffen {
                    Color.clear.contentShape(Rectangle()).onTapGesture { planOffen = false }
                }
                // nach links wischen klappt die Linie zur Punktlinie ein (Ferdinand 20.12.2026, Entwurf C)
                // Tipps während/kurz nach dem seitlichen Zug zählen nicht (linienSperre), sonst öffnete das Wischen den kompakten Plan
                TagesLinieEinklappbar(reise: r, tag: tg, offenHalten: einfuegeStelle != nil, sperre: linienSperre) {
                    TagesLinie(reise: r, tag: tg, unterwegs: unterwegs || beobachter,
                               planOffen: Binding(get: { planOffen }, set: { neu in if !(neu && linienSperre.aktiv) { planOffen = neu } }),
                               hinzufuegen: { if !linienSperre.aktiv { bereich = .suche } },
                               ortTippen: { o in if !linienSperre.aktiv { ortAusLeiste(o) } }, einfuegeStelle: einfuegeStelle,
                               rollen: $linienVersatz, dauer: wegeModell.sekunden)
                        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { linienRahmen = $0 }
                }
                    .opacity(planOffen ? 0 : 1)
                    .allowsHitTesting(!planOffen)
                if planOffen {
                    KompakterPlan(reise: r, tag: tg, beobachter: beobachter, unterwegs: unterwegs,
                                  ganzerPlan: { planOffen = false; bereich = .plan },
                                  ortTippen: { o in planOffen = false; ortAusLeiste(o) },
                                  verbindungen: { von, nach in
                                      planOffen = false
                                      weg = nil
                                      etappe = Etappe(von: von, nach: nach, tag: t, uhr: r.uhrzeit(von.id))
                                  },
                                  melden: { m in meldung = m },
                                  dauer: wegeModell.sekunden, ohneWeg: wegeModell.fehlgeschlagen,
                                  schliessen: { planOffen = false },
                                  etappeGewaehlt: { e in etappeZeigen(e, tag: t) })
                        .environment(modell)
                        .onDisappear { gewaehlteEtappe = nil }
                        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 26))
                        .padding(.leading, 12)
                        .padding(.top, 56).padding(.bottom, 8)
                        // Web kvPlanRender: Insel mittig auf der Tageslinie, zwischen Kopf und Suchleiste begrenzt
                        .frame(maxHeight: .infinity, alignment: .center)
                        .transition(.scale(scale: 0.2, anchor: .leading).combined(with: .opacity))
                }
            }
            .animation(.spring(duration: 0.35, bounce: 0.12), value: planOffen)
        }
    }

    // MARK: Rechts unten

    private var kartenKnoepfe: some View {
        // Bereich über der Karte (Ortskarte, Suchtreffer …): Knöpfe fahren über seine Oberkante (Web: folgen der Ortskarte),
        // ist er hoch, verschwinden sie. `kartenUnten` = Unterkante der Knopffläche ohne Verschiebung.
        // Ferdinand 19.12.2026 („Hoch- und Runterziehen hakelig“): BlattOben ändert sich bei jedem Bild, während ein Bereich
        // gezogen wird. Gelesen wird es nur in `UeberBlatt`, sonst rechnete die ganze KarteSeite samt Karte und
        // Bereichsinhalt (Ortskarte) bei jedem Bild neu (FALLEN 2).
        ZStack(alignment: .bottomTrailing) {
            Color.clear
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { kartenUnten = $0 }
            UeberBlatt(unten: kartenUnten) { ueber, weg in
                VStack(spacing: 12) {
                    RundKnopf(symbol: "square.3.layers.3d", beschriftung: "Kartenebenen") { blattOeffnen(.ebenen) }
                    RundKnopf(symbol: "location.fill", beschriftung: "Meinen Standort zeigen") { standortZeigen() }
                }
                .padding(.trailing, 12)
                .padding(.bottom, 12 + (weg ? 0 : ueber))
                .opacity(weg ? 0 : 1)
                .allowsHitTesting(!weg)
                .animation(Bewegung.bereich, value: ueber)
            }
        }
    }

    /// Plus-Fächer (Web: camshot · libpick · locset)
    private func plusAktion(_ a: PlusAktion) {
        guard modell.darfSchreiben else {
            plusStand = FotoFortschritt(text: "Als Beobachter kannst du nichts hinzufügen.", fertig: true, fehler: true)
            return
        }
        switch a {
        case .foto:
            if UIImagePickerController.isSourceTypeAvailable(.camera) { kameraOffen = true }
            else { plusStand = FotoFortschritt(text: "Keine Kamera verfügbar.", fertig: true, fehler: true) }
        case .mediathek:
            mediathekOffen = true
        case .standort:
            standortOffen = true
        case .ausgabe:
            ausgabeOffen = true
        }
    }

    /// Kamera-Foto: Fotospot am aktuellen Standort im Plan von heute (Web: camShot → camTarget)
    private func fotoAufgenommen(_ bild: UIImage) {
        plusStand = FotoFortschritt(text: "Foto wird eingeordnet …")
        Task {
            guard let roh = bild.jpegData(compressionQuality: 0.95),
                  let datei = await Task.detached(priority: .userInitiated, operation: { FotoDatei.aus(roh) }).value else {
                plusStand = FotoFortschritt(text: FotoHochladen.Fehler.nichtLesbar.errorDescription ?? "", fertig: true, fehler: true)
                return
            }
            let ort = await EinmalStandort().holen()
            do {
                let vorher = HochladenWarteschlange.shared.anzahl
                _ = try await FotoHochladen.alsFotospots(modell, dateien: [datei], mitMetadaten: false, standort: ort)
                plusStand = FotoFortschritt(text: "Fotospot angelegt" + FotoHochladen.wartetZusatz(vorher: vorher), fertig: true)
            } catch {
                plusStand = FotoFortschritt(text: (error as? LocalizedError)?.errorDescription ?? "Foto nicht gespeichert.", fertig: true, fehler: true)
            }
        }
    }

    private func standortZeigen() {
        if let i = MitreisendeStandort.shared.ich ?? FreundeStandort.shared.ich {
            steuerung.fliegen(zu: i, meter: 1500)
        } else {
            allesZeigen()
        }
    }

    // MARK: Unten

    private var untenLeiste: some View {
        // Zahl wie Web wishes(): offene gemerkte Orte (ohne Unterkünfte, Platzhalter, eingeplante); Knopf nur bei eigener Reise
        KartenUnten(gemerktZahl: modell.reise?.gemerkt.count ?? 0,
                    gemerktZeigen: !weltAn && zielAnsicht == nil && !beobachter && modell.reise != nil,
                    suchen: { bereich = .suche }, gemerkt: { bereich = .gemerkt }, tagebuch: { bereich = .plan },
                    plusAktion: plusAktion,
                    ausgabeZeigen: !weltAn && zielAnsicht == nil && !beobachter && modell.reise != nil && modell.darfSchreiben,
                    tavi: { blattOeffnen(.tavi) })
            .padding(.horizontal, 12)
            .padding(.bottom, 6)
            .opacity(NavigationModell.shared.laeuft ? 0 : 1)
            .allowsHitTesting(!NavigationModell.shared.laeuft)
    }
}

// MARK: Bereiche und Blätter

/// Bereiche von unten mit Auswahl-Kapsel (Web: kvSel Suche · Gemerkt · Plan)
enum KartenBereichArt: String, Identifiable, CaseIterable {
    case suche, gemerkt, plan
    var id: String { rawValue }
}

/// Weitere Blätter der Kartenseite
enum KartenBlatt: String, Identifiable {
    case reiseMenue, rueckblick, ebenen, neueReise, tavi, erlebt
    var id: String { rawValue }
}

/// Blätter in eigenem Modifier, damit der Compiler den Rumpf schnell prüft
private struct KartenBlaetter: ViewModifier {
    let seite: KarteSeite
    func body(content: Content) -> some View { content.modifier(KartenBlaetterInnen(seite: seite)) }
}

extension KarteSeite {
    fileprivate var blattBindung: Binding<KartenBlatt?> { $blatt }
    var bereichBindung: Binding<KartenBereichArt?> { $bereich }
    fileprivate var etappeBindung: Binding<Etappe?> { $etappe }
    fileprivate var wegBindung: Binding<OEPNV.Verbindung?> { $weg }
    var bereichHoeheStufe: BereichStufe { bereichStufe }

    /// Ortskarte zu: Bereich, der ihr Platz gemacht hat, in derselben Höhe zurück (Web RETW/mapRestore)
    fileprivate func ortBlattZu() {
        auswahl = nil
        bereichZurueckHolen()
    }

    fileprivate func bereichZurueckHolen() {
        guard let b = bereichNachOrt else { return }
        bereichNachOrt = nil
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            // schon das nächste Blatt offen: der Bereich kommt nach diesem zurück
            if kleinesBlattOffen { if bereichNachOrt == nil { bereichNachOrt = b }; return }
            guard bereich == nil, blatt == nil, pfad.isEmpty else { return }
            bereichZurueck = true
            bereich = b
        }
    }

    /// Neuer Bereich öffnet halbhoch (Web: Öffnen halbhoch), ein zurückkehrender in seiner alten Höhe
    fileprivate func bereichGeaendert(_ neu: KartenBereichArt?) {
        if neu != nil && !bereichZurueck { bereichStufe.wert = .medium }
        bereichZurueck = false
    }
    fileprivate var ortBlattBindung: Binding<OrtAuswahl?> { $ortBlatt }
    fileprivate var auswahlBindung: Binding<String?> { $auswahl }
    fileprivate var gewaehlteIdBindung: Binding<String?> { $gewaehlteId }
    fileprivate var tagBindung: Binding<String?> { $tag }
    fileprivate var weltBindung: Binding<Bool> { $welt }
    fileprivate var pfadBindung: Binding<NavigationPath> { $pfad }
    fileprivate var menueZurueckBindung: Binding<Bool> { $menueZurueck }
    /// Seiten aus dem Reise-Menü: liegen über dem offenen Menü (ReiseMenueSeitenBild), Zurück zeigt es sofort wieder
    fileprivate func menueSeite(_ s: ReiseMenueSeite) -> AnyView {
        switch s {
        case .weg(let w):
            if let k = kopf { return AnyView(ReiseWegZiel(weg: w, kopf: k, modell: modell, beobachter: beobachter)) }
            return AnyView(ProgressView())
        case .details(let k):
            // Vorschau/Oberflächentest ohne Firebase: Beispielreise mitgeben, sonst greift die Reiseseite auf Firestore zu (Absturz 20.12.2026)
            return AnyView(ReiseAnsicht(kopf: k, uid: uid, vorschau: vorschau.flatMap { $0.id == k.id ? $0 : nil }))
        }
    }
    var reiseModell: ReiseModell { modell }
    fileprivate var aktuellerKopf: ReiseKopf? { kopf }
    var istBeobachter: Bool { beobachter }
    var aktuellerTag: String? { tag }
    var gemerktBezirkBindung: Binding<String?> { $gemerktBezirk }
    /// ÖPNV in der Nähe für die Ortskarte (Haltestellen der Linienkarte); Beobachter ohne
    var stationSuche: (@MainActor @Sendable (Double, Double) -> (Haltestelle, Double)?)? {
        if beobachter { return nil }
        let st = steuerung
        let f: @MainActor @Sendable (Double, Double) -> (Haltestelle, Double)? = { la, lo in
            st.naechsteHaltestelle(breite: la, laenge: lo)
        }
        return f
    }
    /// Unterwegs = Ansicht (Web finRO): die Ortskarte ist nur zum Lesen und zeigt den Stift, der aufs Planen umschaltet (edPen)
    var ansichtStift: (@MainActor @Sendable () -> Void)? {
        guard unterwegs, !beobachter, modell.darfSchreiben else { return nil }
        let b = $unterwegs
        let f: @MainActor @Sendable () -> Void = { withAnimation(Bewegung.bereich) { b.wrappedValue = false } }
        return f
    }
    /// Planer-Thread: Tag-Kapsel in Gemerkt (`gotoday`) – Karte auf den Tag, Plan öffnen
    func tagZeigen(_ k: String) {
        tag = k
        Task { try? await Task.sleep(for: .milliseconds(450)); bereich = .plan }
    }
}

private struct KartenBlaetterInnen: ViewModifier {
    let seite: KarteSeite

    func body(content: Content) -> some View {
        content
            .sheet(item: seite.etappeBindung) { e in
                VerbindungenAnsicht(etappe: e, gewaehlt: seite.wegBindung, fahrtZeigen: true)
            }
            .sheet(item: seite.ortBlattBindung, onDismiss: { seite.ortBlattZu() }) { a in
                if let r = seite.reiseModell.reise {
                    OrtSeiten(reise: r, ort: a.ort, tag: a.tag) { id in seite.ortGewechselt(id) }
                        .environment(seite.reiseModell)
                        .environment(\.stationBei, seite.stationSuche)
                        .environment(\.ansichtStift, seite.ansichtStift)
                        .bereich(karteFrei: true, klein: 190, stufeMelden: true)
                }
            }
            .sheet(item: seite.bereichBindung) { a in
                KartenBereich(seite: seite, art: a)
            }
            .sheet(item: seite.blattBindung, onDismiss: { seite.bereichZurueckHolen() }) { b in
                blatt(b)
            }
            // Reise-Menü › „Reise-Details“ (Beobachter, Web opentrip): Reiseseite als Wert-Link im Stapel der Karte
            .navigationDestination(for: ReiseKopf.self) { k in ReiseAnsicht(kopf: k, uid: seite.uid) }
    }

    @ViewBuilder private func blatt(_ b: KartenBlatt) -> some View {
        switch b {
        case .reiseMenue:
            let imWelt = seite.weltAn, zielId = seite.zielAnsichtBindung.wrappedValue
            ReiseMenueBlatt(uid: seite.uid, reisen: seite.reisen.reisen, aktuell: imWelt || zielId != nil ? nil : seite.aktuellerKopf,
                            ziel: zielId, beobachter: seite.istBeobachter, vorschau: seite.vorschau != nil,
                            wechseln: { id in
                                let globus = seite.amGlobusWert && !seite.weltBindung.wrappedValue
                                seite.gewaehlteIdBindung.wrappedValue = id; seite.weltBindung.wrappedValue = false
                                if globus { seite.reiseAnfliegen(id) }
                            },
                            welt: { seite.weltBindung.wrappedValue = true },
                            oeffnen: { w in seite.menueZurueckBindung.wrappedValue = true; seite.pfadBindung.wrappedValue.append(w) },
                            details: { k in seite.menueZurueckBindung.wrappedValue = true; seite.pfadBindung.wrappedValue.append(k) },
                            zielZeigen: { id in
                                ZieleModell.shared.starten(uid: seite.uid)
                                seite.weltBindung.wrappedValue = false
                                seite.zielAnsichtBindung.wrappedValue = id
                                seite.zielZeigen()
                            },
                            freundZeigen: { f in
                                seite.fliegen(CLLocationCoordinate2D(latitude: f.breite, longitude: f.laenge), genau: f.genauigkeit == .genau)
                            },
                            erlebt: { seite.blattBindung.wrappedValue = .erlebt },
                            neueReise: { seite.blattBindung.wrappedValue = .neueReise },
                            seitenInhalt: { s in seite.menueSeite(s) })
        case .rueckblick:
            if let r = seite.reiseModell.reise {
                NavigationStack { ReiseRueckblickSeite(reise: r, beobachter: seite.istBeobachter) }
            }
        case .ebenen:
            KartenEbenenBlatt(reise: seite.reiseModell.reise, tag: seite.aktuellerTag, freunde: seite.vorschau == nil || Beispielschutz.an,
                              zeigen: { o in seite.zeigen(o) }, steuerung: seite.steuerung, tagesroute: { seite.allesZeigen() },
                              bezirkeLaden: { seite.bezirkeLaden(immer: true) })
        case .erlebt:
            if let r = seite.reiseModell.reise { BesuchtListe(reise: r) { o, t in seite.erlebtOrt(o, tag: t) } }
        case .neueReise:
            NeueReiseBlatt(uid: seite.uid) { id in seite.gewaehlteIdBindung.wrappedValue = id }
        case .tavi:
            TaviBlatt(lage: TaviLage.aus(seite.reisen.reisen, uid: seite.uid))
        }
    }
}

/// Start der Kartenseite: Startseite und Freunde (nur mit Firebase, nicht in der Vorschau)
private struct KartenStart: ViewModifier {
    let seite: KarteSeite
    func body(content: Content) -> some View {
        // Rundgang: „start“ = echte Startseite mit der Beispielreise (Tageskapsel bzw. Beobachter-Karte), „freunde“ = nur Freunde
        if seite.vorschau == nil || (Beispielschutz.an && seite.vorschauStart == "start") {
            content
                .startseite(uid: seite.uid, reisen: seite.reisen, gewaehlteId: seite.gewaehlteIdBindung, tag: seite.tagBindung,
                            welt: seite.weltBindung, auswahl: seite.auswahlBindung,
                            drehen: { k in seite.steuerungGlobus(k) }) { id in seite.weltZentrum(id) }
                .freundeAufKarte(uid: seite.uid, reisen: seite.reisen.reisen,
                                 reiseOeffnen: { id in seite.gewaehlteIdBindung.wrappedValue = id; seite.weltBindung.wrappedValue = false }) { c, genau in seite.fliegen(c, genau: genau) }
                .mitreisendeStandort(uid: seite.uid, reisen: seite.reisen.reisen, aktuell: seite.aktuellerKopf?.id)
        } else if Beispielschutz.an {
            content.freundeAufKarte(uid: seite.uid, reisen: seite.reisen.reisen) { c, genau in seite.fliegen(c, genau: genau) }
        } else {
            content
        }
    }
}

extension KarteSeite {
    fileprivate func steuerungGlobus(_ k: CLLocationCoordinate2D) { steuerung.globus(k) }
    fileprivate func weltZentrum(_ id: String) -> CLLocationCoordinate2D? {
        weltModell.staedte.first { $0.reise == id }.map { CLLocationCoordinate2D(latitude: $0.breite, longitude: $0.laenge) }
    }
    /// Ort aus „Erlebt“ (Web lsopen → Ort-Details): hinfliegen und Ortskarte öffnen, sobald die Liste weg ist
    /// (zwei Blätter gleichzeitig: das zweite würde verworfen, FALLEN 2)
    fileprivate func erlebtOrt(_ o: Ort, tag: String) {
        zeigen(o)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { ortBlattOeffnen(OrtAuswahl(ort: o, tag: tag)) }
    }

    /// Am Globus auf die Ziele einer Reise zoomen (die Stopps sind dort noch ausgeblendet)
    fileprivate func reiseAnfliegen(_ id: String) {
        var ps = reiseZiele.filter { $0.reise == id }.map { CLLocationCoordinate2D(latitude: $0.lage.breite, longitude: $0.lage.laenge) }
        if ps.isEmpty { ps = weltPunkte.filter { $0.reise == id }.map { CLLocationCoordinate2D(latitude: $0.breite, longitude: $0.laenge) } }
        if ps.count == 1 { steuerung.fliegen(zu: ps[0], meter: 20_000) } else { steuerung.zeigen(ps) }
    }
    fileprivate var amGlobusWert: Bool { amGlobus }

    fileprivate func fliegen(_ c: CLLocationCoordinate2D, genau: Bool) { steuerung.fliegen(zu: c, meter: genau ? 1500 : 20_000) }
}

// MARK: Ziel auf der Karte (Web zmap/zsSet/zsFit)

extension KarteSeite {
    /// gezeigtes Ziel (aus ZieleModell, wie die Zielseite)
    var zielReise: Reise? { zielAnsicht.flatMap { ZieleModell.shared.modelle[$0]?.reise } }
    /// gemerkte Orte des Ziels (gleiche Auswahl wie die Zielseite)
    var zielOrte: [Ort] { zielReise.map(ZielDetail.offen) ?? [] }
    fileprivate var zielAnsichtBindung: Binding<String?> { $zielAnsicht }

    /// Web zsFit: gemerkte Orte in den Ausschnitt, ohne Orte das Gebiet (Rahmen bb oder Umkreis r, sonst 30 km)
    func zielZeigen() {
        guard let z = zielReise else { return }
        var p = zielOrte.compactMap { o -> CLLocationCoordinate2D? in
            guard let la = o.breite, let lo = o.laenge else { return nil }
            return CLLocationCoordinate2D(latitude: la, longitude: lo)
        }
        if p.isEmpty {
            for g in z.roh["orte"]?.liste ?? [] {
                if let bb = g["bb"]?.liste?.compactMap(\.zahl), bb.count == 4 {
                    p += [CLLocationCoordinate2D(latitude: bb[1], longitude: bb[0]), CLLocationCoordinate2D(latitude: bb[3], longitude: bb[2])]
                } else if let la = g["la"]?.alsBreite, let lo = g["lo"]?.alsLaenge {
                    let d = (g["r"]?.zahl ?? 30_000) / 111_000
                    p += [CLLocationCoordinate2D(latitude: la - d, longitude: lo - d), CLLocationCoordinate2D(latitude: la + d, longitude: lo + d)]
                }
            }
        }
        if p.count == 1, let a = p.first {
            p = [CLLocationCoordinate2D(latitude: a.latitude + 0.008, longitude: a.longitude + 0.008),
                 CLLocationCoordinate2D(latitude: a.latitude - 0.008, longitude: a.longitude - 0.008)]
        }
        if !p.isEmpty { steuerung.zeigen(p) }
    }
}

/// Zielseite → Karte: Ziel übernehmen (wartet, bis ZieleModell es geladen hat), Welt/Reisewechsel beenden die Ziel-Ansicht
private struct KartenZielAnsicht: ViewModifier {
    let seite: KarteSeite
    func body(content: Content) -> some View {
        content
            .onChange(of: seite.zielKarte.wrappedValue) { _, id in
                guard let id else { return }
                ZieleModell.shared.starten(uid: seite.uid)
                seite.weltBindung.wrappedValue = false
                seite.zielAnsichtBindung.wrappedValue = id
                seite.zielKarte.wrappedValue = nil
                seite.zielZeigen()
            }
            // Ziel kommt erst nach dem Umschalten an: dann einmal hinzoomen
            .onChange(of: seite.zielReise?.id) { _, id in if id != nil { seite.zielZeigen() } }
            .onChange(of: seite.weltBindung.wrappedValue) { _, an in if an { seite.zielAnsichtBindung.wrappedValue = nil } }
            .onChange(of: seite.gewaehlteIdBindung.wrappedValue) { seite.zielAnsichtBindung.wrappedValue = nil }
    }
}

/// Kopf der Karte bei gezeigtem Ziel (Web zsListHTML ctx map): Kreis in Ziel-Farbe, Name, Anzahl gemerkt, × rechts
struct ZielKartenKopf: View {
    let ziel: Reise
    let gemerkt: Int
    let schliessen: () -> Void
    var body: some View {
        HStack(spacing: 10) {
            Text(ZielFarbe.kuerzel(ziel.name))
                .font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(ZielFarbe.von(ziel.id), in: Circle())
            VStack(alignment: .leading, spacing: 0) {
                Text(ziel.name.isEmpty ? "Ziel" : ziel.name).font(.headline).lineLimit(1)
                Text("Ziel · \(gemerkt) gemerkt").font(.caption).foregroundStyle(Farbe.leise)
            }
            Spacer(minLength: 4)
            Button(action: schliessen) { Image(systemName: "xmark").foregroundStyle(Farbe.text) }
                .buttonStyle(.glass).buttonBorderShape(.circle)
                .accessibilityLabel("Ziel schließen")
        }
        .padding(.leading, 8).padding(.trailing, 6).padding(.vertical, 6)
        .glassEffect(.regular, in: Capsule())
    }
}

/// Zielseite → Karte (Knopf „Karte“, Web zmap): Ziel-ID. Gesetzt in Hauptseiten (Reiter Karte wählen, Ziel zeigen).
extension EnvironmentValues {
    @Entry var zielAufKarte: (@MainActor @Sendable (String) -> Void)? = nil
}

/// Ziel „Karte an Reise und Tag öffnen“ (Reiseseite → Karte)
nonisolated struct ReiseAufKarteZiel: Equatable, Sendable {
    let reise: String
    let tag: String?
}

/// Gewählte Leihrad-Station (Blatt)
struct LeihradWahl: Identifiable {
    let id: String
}

// MARK: Navigation (Web 15-blatt-navigation.js)

extension KarteSeite {
    /// Weg der Vorschau (gewählt blau, andere grau gestrichelt) bzw. der laufenden Führung
    fileprivate func navLinien(_ i: inout KartenInhalt) {
        typealias K = KartenInhalt.Koord
        let n = NavigationModell.shared
        // ÖPNV: Abschnitte in Linienfarbe bzw. Fußwege grau (Vorschau und Führung)
        if let v = n.laeuft ? n.fuehrungVerbindung : (navZiel != nil ? n.verbindung : nil) {
            for (k, a) in v.abschnitte.enumerated() where !a.verlauf.isEmpty {
                i.linien.append(.init(id: "navv\(k)", farbe: UInt32(a.farbe ?? "6E6E73", radix: 16) ?? 0x6E6E73,
                                      art: a.istFahrt ? .fahrt : .fussweg, punkte: a.verlauf.map { K(breite: $0.breite, laenge: $0.laenge) }))
            }
            return
        }
        if n.laeuft, let w = n.fuehrung {
            i.linien.append(.init(id: "nav", farbe: Farbe.akzentHex.hell, art: .weg, punkte: w.punkte.map { K(breite: $0.breite, laenge: $0.laenge) }))
        } else if navZiel != nil, let alle = n.wege[n.art] {
            let g = min(n.gewaehlt[n.art] ?? 0, alle.count - 1)
            for (k, w) in alle.enumerated() where k != g {
                i.linien.append(.init(id: "nav\(k)", farbe: 0x8E8E93, art: .wegGestrichelt, punkte: w.punkte.map { K(breite: $0.breite, laenge: $0.laenge) }))
            }
            if g >= 0, g < alle.count {
                i.linien.append(.init(id: "nav", farbe: Farbe.akzentHex.hell, art: .weg, punkte: alle[g].punkte.map { K(breite: $0.breite, laenge: $0.laenge) }))
            }
        }
    }

    fileprivate var navZielBindung: Binding<NavigationModell.Ziel?> { $navZiel }
    fileprivate var navNordenBindung: Binding<Bool> { $navNorden }
    fileprivate var navAmWegBindung: Binding<String?> { $navAmWeg }

    /// Gemerkte Orte der Reise als Kandidaten für „am Weg“
    fileprivate var gemerktAmWeg: [Navigation.AmWeg] {
        (modell.reise?.gemerkt ?? []).compactMap { o in
            guard let la = o.breite, let lo = o.laenge else { return nil }
            return Navigation.AmWeg(id: o.id, name: o.name, lage: Lage(breite: la, laenge: lo), abstand: 0)
        }
    }

    /// Vorschau angefordert: offene Blätter und Seiten schließen, dann die Vorschau zeigen
    fileprivate func navAngefordert(_ z: NavigationModell.Ziel?) {
        guard let z else { navZiel = nil; return }
        let offen = blatt != nil || bereich != nil || ortBlatt != nil || etappe != nil || suchZiel != nil || haltestelle != nil
            || leihradStation != nil || bezirkOffen != nil || markiert != nil || sammelListe != nil || flugOffen != nil
        bereichNachOrt = nil
        blatt = nil; bereich = nil; ortBlatt = nil; etappe = nil; suchZiel = nil; haltestelle = nil
        leihradStation = nil; bezirkOffen = nil; markiert = nil; sammelListe = nil; flugOffen = nil
        menueZurueck = false
        if !pfad.isEmpty { pfad = NavigationPath() }
        Task {
            if offen { try? await Task.sleep(for: .milliseconds(450)) }
            if NavigationModell.shared.ziel == z { navZiel = z }
        }
        // Fotos/Profil-Thread: Einstellung „Karte in Fahrtrichtung drehen“ (Web navrot) gilt beim Start jeder Navigation
        navNorden = !KartenEinstellung.fahrtrichtung
    }

    fileprivate func navKamera() {
        let n = NavigationModell.shared
        if n.laeuft, let p = n.anzeigeLage {
            steuerung.fuehren(CLLocationCoordinate2D(latitude: p.breite, longitude: p.laenge),
                              richtung: navNorden ? 0 : n.richtung, geneigt: !navNorden && KartenEinstellung.navigationDreiD)   // Web nav3d
        } else if navZiel != nil, let w = n.weg {
            steuerung.zeigen(w.punkte.map { CLLocationCoordinate2D(latitude: $0.breite, longitude: $0.laenge) })
        }
    }

    /// Nächster offener Stopp nach `ort` am selben Tag
    fileprivate func navNaechster(_ ort: String?) -> NavigationModell.Ziel? {
        guard let ort, let r = modell.reise, let t = r.tag(von: ort) else { return nil }
        let st = r.echteStopps(t)
        guard let i = st.firstIndex(where: { $0.id == ort }) else { return nil }
        for o in st[(i + 1)...] where !r.erledigt(o.id) {
            if let la = o.breite, let lo = o.laenge { return .init(id: o.id, name: o.name, lage: Lage(breite: la, laenge: lo), ortId: o.id) }
        }
        return nil
    }

    fileprivate func navAbhaken(_ ort: String) {
        Task {
            if let f = await modell.aendern(.erledigt(ort: ort, an: true)) { meldung = UntenMeldung(f, fehler: true) }
            else { meldung = UntenMeldung("Abgehakt", symbol: "checkmark") }
        }
    }
}

private struct KartenNavigation: ViewModifier {
    let seite: KarteSeite

    func body(content: Content) -> some View {
        let n = NavigationModell.shared
        content
            .overlay {
                if n.laeuft {
                    NavigationFuehrung(norden: seite.navNordenBindung,
                                       abhaken: seite.reiseModell.darfSchreiben ? { o in seite.navAbhaken(o) } : nil,
                                       naechster: seite.navNaechster(n.fuehrungOrt), reisen: seite.reisen.reisen)
                        .transition(.opacity)
                }
            }
            .confirmationDialog(n.amWeg.first { $0.id == seite.navAmWegBindung.wrappedValue }?.name ?? "Gemerkt",
                                isPresented: Binding(get: { seite.navAmWegBindung.wrappedValue != nil },
                                                     set: { if !$0 { seite.navAmWegBindung.wrappedValue = nil } }),
                                titleVisibility: .visible) {
                if let id = seite.navAmWegBindung.wrappedValue, let o = n.amWeg.first(where: { $0.id == id }) {
                    Button("Als Zwischenstopp · Umweg ca. \(n.umwegMinuten(o)) Min.") { n.zwischenstopp(id) }
                }
                Button("Abbrechen", role: .cancel) {}
            } message: {
                Text("Liegt am Weg – gemerkt in dieser Reise.")
            }
            .onChange(of: n.ziel) { _, z in seite.navAngefordert(z) }
            .onAppear {
                let m = seite.reiseModell
                n.meidenFuer = { id in m.reise.flatMap { r in r.tag(von: id).map { r.wegOptionen(tag: $0, nach: id).meiden } } ?? "" }
            }
            .onChange(of: n.weg) { seite.navKamera() }
            .onChange(of: n.start) { if n.laeuft { seite.navKamera() } }
            .onChange(of: n.laeuft) { seite.navKamera() }
            .onChange(of: seite.navNordenBindung.wrappedValue) { seite.navKamera() }
            .sheet(item: seite.navZielBindung, onDismiss: { NavigationModell.shared.schliessen() }) { _ in
                NavigationVorschau(los: { NavigationModell.shared.los(gemerkt: seite.gemerktAmWeg) })
                    .bereich(karteFrei: true)
            }
    }
}

// Beobachter der Kartenseite in eigenen Funktionen: die lange .onChange-Kette am body sprengte den Typprüfer
// (Xcode 27.3 „unable to type-check this expression in reasonable time“, 16.12.2026)
extension KarteSeite {
    /// Reise gewählt: Modell starten, Tag setzen (Vorschau: Beispielreise und Startbereich)
    fileprivate func reiseStarten() async {
            guard let k = kopf else { return }
            // Kartenseite erscheint nur wieder (gleiche Reise): Tag, Auswahl und Modell bleiben, wie sie waren
            guard gestartetFuer != k.id else { return }
            gestartetFuer = k.id
            tag = nil
            auswahl = nil
            // Web tripMode: abgeschlossene Reisen starten in der Ansicht (Unterwegs), alle anderen im Planen;
            // ein Wechsel von Hand gilt, bis eine andere Reise gewählt wird (finEd)
            if modusReise != k.id {
                modusReise = k.id
                unterwegs = k.status(heute: heuteSchluessel()) == .vorbei && !beobachter
            }
            if let vorschau {
                tag = Self.startTag(k) ?? vorschau.tage.first?.schluessel
                // Bildvergleich „Kompakter Plan bei vielen Stopps“ (LUECKEN): zehn Stopps am gezeigten Tag
                modell.vorschauStarten(vorschauStart == "kompakt-viele" ? Self.vieleStopps(vorschau, tag: tag)
                                       : vorschauStart == "erledigt" ? Self.ersteErledigt(Self.vieleStopps(vorschau, tag: tag), tag: tag) : vorschau, ich: uid, kopf: k)
                if Vorschau.name != nil { orteZeigen = vorschauStart == "orte" }
                try? await Task.sleep(for: .milliseconds(600))
                switch vorschauStart {
                case "reise-menue": blatt = .reiseMenue
                case "ebenen": blatt = .ebenen
                case "tavi": blatt = .tavi
                case "suche": bereich = .suche
                case "gemerkt": bereich = .gemerkt
                case "plan": bereich = .plan
                case "kompakt", "kompakt-viele": planOffen = true
                case "vorschlaege", "wegpunkte":
                    // Etappen-Details (Stern/Wegpunkte) an der ersten Etappe des Tages
                    if let t = tag, let w = vorschau.kartenWege(tag: t, beobachter: false).first {
                        if vorschauStart == "vorschlaege" { WegVorschlaegeWahl.shared.weg = .init(tag: t, weg: w) }
                        else { WegpunkteWahl.shared.etappe = .init(tag: t, von: w.von, nach: w.nach, art: w.art) }
                    }
                case "welt": welt = true
                case "freunde":
                    allesZeigen()
                    if Beispielschutz.an {
                        try? await Task.sleep(for: .milliseconds(900))   // erst die Karte mit den Profilbildern, dann die Liste
                        let f = FreundeStandort.shared
                        f.offen = FreundeStandort.Offen(hier: f.liste.map(\.uid))
                    }
                // Bildvergleich Darstellung (Ferdinand 18.12.2026): weit draußen Fotokreis je Ziel, Stadt-Stufe mit Sammelkreisen, alle Tage
                case "weit":
                    try? await Task.sleep(for: .milliseconds(400))
                    steuerung.kameraSetzen(.init(breite: 39.9, laenge: -8.9, zoom: 6.2, richtung: 0, neigung: 0))
                case "sammel":
                    tag = nil
                    try? await Task.sleep(for: .milliseconds(400))
                    steuerung.kameraSetzen(.init(breite: 38.712, laenge: -9.16, zoom: 11.6, richtung: 0, neigung: 0))
                case "stadtteile":
                    try? await Task.sleep(for: .milliseconds(400))
                    steuerung.kameraSetzen(.init(breite: 38.712, laenge: -9.155, zoom: 13.2, richtung: 0, neigung: 0))
                // Unterwegs (Web 14-unterwegs): Ansicht statt Planen, Tageslinie mit nächstem Stopp
                case "markiert": markiert = MarkierterPunkt(breite: 38.7150, laenge: -9.1400)   // Web w-markiert
                case "unterwegs": unterwegs = true
                case "unterwegs-plan": unterwegs = true; planOffen = true
                // Ortskarte des ersten Stopps (Bildvergleich mit Web 06-ortskarte) bzw. Ortskarte eines Cafés (Web 16-ortskarte-poi)
                case "ort":
                    // im Rundgang der nächste offene Stopp („Hinführen lassen“)
                    if let t = tag, let o = vorschau.stopps(t).first(where: { $0.hatLage && !(Beispielschutz.an && vorschau.erledigt($0.id)) }) { auswahl = o.id }
                case "treffer":
                    if let o = vorschau.stopps(tag ?? "").first(where: { $0.hatLage }), let la = o.breite, let lo = o.laenge {
                        suchZiel = OrtTreffer(id: "vorschau|cafe", name: "Café A Brasileira", adresse: "Rua Garrett 120",
                                              breite: la + 0.0012, laenge: lo + 0.0009, kategorie: "cafe")
                    }
                default: break
                }
                return
            }
            modell.starten(id: k.id, uid: uid, beobachter: k.istBeobachter(uid))
            if let w = wartenderTag { tag = w; wartenderTag = nil } else { tag = Self.startTag(k) }
    }

    fileprivate func beobachterA<V: View>(_ v: V) -> some View {
        v
            .onChange(of: reiseZiel.wrappedValue) { _, z in
                guard let z else { return }
                welt = false
                if kopf?.id == z.reise { tag = z.tag } else { wartenderTag = .some(z.tag); gewaehlteId = z.reise }
                // Seiten im eigenen Stapel (Unterkünfte › Karte, Tagesplan › Route) zurücknehmen, sonst bleibt die Karte verdeckt
                menueZurueck = false
                if !pfad.isEmpty { pfad = NavigationPath() }
                reiseZiel.wrappedValue = nil
            }
            .onChange(of: welt) { _, an in
                if an {
                    if vorschau == nil { weltModell.starten(ich: uid) }
                    if lageKamera == nil { steuerung.globus(CLLocationCoordinate2D(latitude: 35, longitude: 10)) }
                } else { allesZeigen() }
            }
            .onChange(of: tag) { weg = nil; fahrt.abschnitt = nil; linienVersatz = 0; allesZeigen() }
            .onChange(of: weg?.id) { if let w = weg { steuerung.zeigen(w.abschnitte.flatMap(\.verlauf).map { CLLocationCoordinate2D(latitude: $0.breite, longitude: $0.laenge) }) } }
    }

    /// Neu laden, wenn sich die Etappen ändern oder das Netz wiederkommt (eigene Funktion: der Ausdruck war dem Übersetzer zu groß)
    private func wegeKennung<E: Identifiable>(_ l: [E]) -> String where E.ID == String {
        let ids: String = l.map(\.id).joined(separator: ",")
        return Netz.shared.online ? ids : ids + "|ohne Netz"
    }

    fileprivate func beobachterB<V: View>(_ v: V) -> some View {
        v
            .onChange(of: modell.reise?.id) { allesZeigen() }
            // Reise kommt erst nach dem Tag an: sobald Stopps da sind, einmal auf sie zoomen (Web: k2Fit beim Start)
            .onChange(of: inhalt.stopps.isEmpty) { _, leer in
                if !leer && !weltAn && Date().timeIntervalSince(globusZuletzt) > 1 { allesZeigen() }
            }
            .onChange(of: nochmal) { _, _ in allesSchliessen() }
            .onChange(of: phase) { _, p in if p == .background && vorschau == nil { lageMerken() } }
            .onAppear { lageHolen() }
            // ohne Reise (nichts einzupassen): Globus-Erkennung nach kurzer Zeit trotzdem zulassen
            .task { try? await Task.sleep(for: .seconds(4)); startKamera = true }
            .onChange(of: suchZiel) { _, z in
                guard let z else { return }
                // von anderen Reitern (Suche, Story): Seiten im Karten-Stapel zurücknehmen, sonst bleibt die Karte verdeckt
                menueZurueck = false
                if !pfad.isEmpty { pfad = NavigationPath() }
                steuerung.fliegen(zu: CLLocationCoordinate2D(latitude: z.breite, longitude: z.laenge), meter: 1200)
            }
            .onChange(of: auswahl) { _, id in
                guard let id, let r = modell.reise, let o = r.orte[id] else { return }
                ortBlattOeffnen(OrtAuswahl(ort: o, tag: tag ?? r.tag(von: id) ?? ""))
            }
            .onChange(of: bereich) { _, neu in bereichGeaendert(neu) }
            .task(id: wegeKennung(tagesWege)) { wegeModell.laden(tagesWege) }
            .task(id: wegeKennung(beobachterEtappen)) { wegeModell.beobachterLaden(beobachterEtappen) }
            // Zurück aus einer Seite des Reise-Menüs: Menü wieder öffnen, nachdem die Seite ausgefahren ist
            .onChange(of: pfad.isEmpty) { _, leer in
                guard leer, menueZurueck else { return }
                menueZurueck = false
                Task { try? await Task.sleep(for: .milliseconds(350)); if pfad.isEmpty && blatt == nil { blatt = .reiseMenue } }
            }
    }
}

private struct KartenBeobachterA: ViewModifier {
    let seite: KarteSeite
    func body(content: Content) -> some View { seite.beobachterA(content) }
}

private struct KartenBeobachterB: ViewModifier {
    let seite: KarteSeite
    func body(content: Content) -> some View { seite.beobachterB(content) }
}

// MARK: Wegpunkte und Auge je Etappe (Web viaPick/openViaPop/legHid)

extension KarteSeite {
    fileprivate var wpModell: ReiseModell { modell }
    fileprivate func wpLinie(_ id: String) -> [Lage]? {
        wegeModell.linien[id].map { $0.map { Lage(breite: $0.latitude, laenge: $0.longitude) } }
    }

    /// Farbe des gewählten Tags (Wegpunkte in der Farbe der Route)
    fileprivate var tagFarbe: Color {
        guard let t = tag, let tg = modell.reise?.tage.first(where: { $0.schluessel == t }) else { return Farbe.akzent }
        return Farbe.tag(tg.nummer)
    }

    /// Wegpunkte der sichtbaren Etappen des Tages (im Wählmodus nur die der gewählten Etappe hervorgehoben, alle antippbar)
    /// Unterkünfte der Reise (Web: alle `hotels` mit Lage; die des gewählten Tages kräftig): h|<an 0/1>|<ID>
    fileprivate var unterkunftMarken: [KartenMarke] {
        guard !weltAn, zielAnsicht == nil, let r = modell.reise else { return [] }
        return r.hotels.compactMap { h in
            guard let l = h.lage else { return nil }
            let an = tag.map { h.von <= $0 && $0 <= h.bis } ?? true
            return KartenMarke(id: "h|\(an ? 1 : 0)|\(h.id)", lage: .init(breite: l.breite, laenge: l.laenge))
        }
    }

    /// Halte der gezeigten Fahrt (Einstieg/Ausstieg wichtig)
    fileprivate var fahrtMarken: [KartenMarke] {
        guard let a = fahrt.abschnitt else { return [] }
        let h = FahrtAnzeige.halte(a)
        // Fahrt gehört zur Kennung, damit eine andere Fahrt neue Beschriftungen bekommt
        let fahrtKey = "\(a.linie)-\(a.von.name)-\(a.nach.name)-\(a.von.zeit?.timeIntervalSince1970 ?? 0)"
        return h.enumerated().map { i, x in
            KartenMarke(id: "fz|\(i)|\(i == 0 || i == h.count - 1 ? 1 : 0)|\(fahrtKey)", lage: .init(breite: x.breite, laenge: x.laenge))
        }
    }

    fileprivate var wegpunktMarken: [KartenMarke] {
        guard !weltAn, !beobachter, let t = tag, !KartenFilter.menge(routeAus).contains(t) else { return [] }
        let aus = KartenFilter.menge(etappenAus)
        var m: [KartenMarke] = []
        for w in tagesWege where !aus.contains(EtappenAus.schluessel(tag: t, nach: w.nach.id)) {
            if let e = wegpunkte.etappe, e.nach.id != w.nach.id { continue }
            for (i, p) in w.wegpunkte.enumerated() {
                m.append(KartenMarke(id: WegpunkteWahl.kennung(tag: t, nach: w.nach.id, stelle: i),
                                     lage: .init(breite: p.breite, laenge: p.laenge)))
            }
        }
        return m
    }

    fileprivate func wpEtappe(zu nach: String, tag t: String) -> WegpunkteWahl.Etappe? {
        guard let w = modell.reise?.kartenWege(tag: t, beobachter: false).first(where: { $0.nach.id == nach }) else { return nil }
        return .init(tag: t, von: w.von, nach: w.nach, art: w.art)
    }

    /// Tipp auf die Karte im Wählmodus: Punkt an der günstigsten Stelle einfügen (Web addVia)
    fileprivate func wegpunktSetzen(_ la: Double, _ lo: Double) {
        // offene Kreise neben einem Wegpunkt: Tipp daneben schließt nur sie (Web viaAskClose)
        if wegpunkte.loeschFrage != nil { withAnimation(Bewegung.ruhig) { wegpunkte.loeschFrage = nil }; return }
        guard let e = wegpunkte.etappe, let r = modell.reise,
              let a = WegpunkteWahl.lagen(e, []).first, let b = WegpunkteWahl.lagen(e, []).last else { return }
        let v = r.wegpunkte(tag: e.tag, nach: e.nach.id)
        let neu = Reise.wegpunktEinfuegen(Lage(breite: la, laenge: lo), in: v, von: a, nach: b)
        UISelectionFeedbackGenerator().selectionChanged()
        wegpunkte.hinweis = nil
        Task { _ = await modell.aendern(.wegpunkte(tag: e.tag, nach: e.nach.id, punkte: neu)) }
    }

    /// Wegpunkt halten und ziehen (Web 02 „Wegpunkt halten und ziehen“): Punkt an der neuen Stelle, Reihenfolge bleibt
    fileprivate func wegpunktGezogen(_ id: String, _ la: Double, _ lo: Double) {
        guard let k = WegpunkteWahl.lesen(id), let r = modell.reise else { return }
        var v = r.wegpunkte(tag: k.tag, nach: k.nach)
        guard v.indices.contains(k.stelle) else { return }
        v[k.stelle] = Lage(breite: la, laenge: lo)
        Task { _ = await modell.aendern(.wegpunkte(tag: k.tag, nach: k.nach, punkte: v)) }
    }

    /// Tipp auf einen Wegpunkt: im Wählmodus daneben Mülleimer/× (Ferdinand 20.12.2026), sonst Menü „Wegpunkt“
    fileprivate func wegpunktGetippt(_ id: String) {
        guard let k = WegpunkteWahl.lesen(id), let r = modell.reise, let e = wpEtappe(zu: k.nach, tag: k.tag) else { return }
        if let laufend = wegpunkte.etappe {
            guard laufend.nach.id == k.nach else { return }
            let v = r.wegpunkte(tag: k.tag, nach: k.nach)
            guard v.indices.contains(k.stelle) else { return }
            if let f = wegpunkte.loeschFrage, f.1 == v[k.stelle] { withAnimation(Bewegung.ruhig) { wegpunkte.loeschFrage = nil }; return }
            UISelectionFeedbackGenerator().selectionChanged()
            withAnimation(Bewegung.ploppen) { wegpunkte.loeschFrage = (laufend, v[k.stelle]) }
        } else {
            wegpunkte.menue = (e, k.stelle)
        }
    }

    /// Wählmodus beginnen: Route einblenden, auf die Etappe zoomen (Web startViaPick: fitPoints, Bereich klein)
    func wegpunkteStarten(_ e: WegpunkteWahl.Etappe) {
        var aus = KartenFilter.menge(routeAus); aus.remove(e.tag); routeAus = KartenFilter.text(aus)
        var ea = KartenFilter.menge(etappenAus); ea.remove(EtappenAus.schluessel(tag: e.tag, nach: e.nach.id)); etappenAus = KartenFilter.text(ea)
        if tag != e.tag { tag = e.tag }
        let v = modell.reise?.wegpunkte(tag: e.tag, nach: e.nach.id) ?? []
        steuerung.zeigen(WegpunkteWahl.lagen(e, v).map { CLLocationCoordinate2D(latitude: $0.breite, longitude: $0.laenge) })
    }
}

/// Kapsel oben im Wählmodus und Menü „Wegpunkt“ (eigener Modifikator: KarteSeite-body ist am Limit des Typprüfers)
private struct KartenWegpunkte: ViewModifier {
    let seite: KarteSeite
    @State private var wahl = WegpunkteWahl.shared
    @State private var vorschlaege = WegVorschlaegeWahl.shared

    func body(content: Content) -> some View {
        content
            .sheet(item: Binding(get: { vorschlaege.weg }, set: { vorschlaege.weg = $0 })) { a in
                WegVorschlaegeBlatt(auswahl: a, modell: seite.wpModell, linie: seite.wpLinie(a.weg.id)) { l in
                    seite.steuerung.fliegen(zu: CLLocationCoordinate2D(latitude: l.breite, longitude: l.laenge), meter: 800)
                }
            }
            .overlay(alignment: .top) {
                if let a = seite.fahrt.abschnitt, wahl.etappe == nil {
                    FahrtKapsel(a: a) { withAnimation(Bewegung.bereich) { seite.fahrt.abschnitt = nil } }
                        .padding(.top, 56)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(Bewegung.bereich, value: seite.fahrt.abschnitt?.von.name)
            .onChange(of: seite.fahrt.abschnitt) { _, a in
                guard let a else { return }
                seite.steuerung.zeigen(a.verlauf.map { CLLocationCoordinate2D(latitude: $0.breite, longitude: $0.laenge) })
            }
            .overlay(alignment: .top) {
                if let e = wahl.etappe {
                    WegpunkteKapsel(e: e, anzahl: seite.wpModell.reise?.wegpunkte(tag: e.tag, nach: e.nach.id).count ?? 0) {
                        withAnimation(Bewegung.bereich) { wahl.etappe = nil; wahl.hinweis = nil }
                    }
                    .padding(.top, 56)
                }
            }
            .animation(Bewegung.bereich, value: wahl.etappe)
            .onChange(of: wahl.etappe) { _, e in if let e { seite.wegpunkteStarten(e) } }
            .overlay {
                // Mülleimer links vom angetippten Wegpunkt, × rechts davon, Punkt in der Mitte (Web viaAskOpen, IMG_3570)
                if let f = wahl.loeschFrage, let p = seite.steuerung.fensterPunkt(f.1) {
                    GeometryReader { g in
                        let o = g.frame(in: .global).origin
                        let x = p.x - o.x, y = p.y - o.y, halb = WegpunktKnoepfe.breite / 2
                        WegpunktKnoepfe(loeschen: { wegpunktLoeschen() },
                                        schliessen: { withAnimation(Bewegung.ruhig) { wahl.loeschFrage = nil } })
                            .transition(.scale(scale: 0.4, anchor: .center).combined(with: .opacity))
                            .position(x: min(max(x, halb + 10), g.size.width - halb - 10),
                                      y: min(max(y, 32), g.size.height - 32))
                    }
                }
            }
            .confirmationDialog("Wegpunkt", isPresented: Binding(get: { wahl.menue != nil }, set: { if !$0 { wahl.menue = nil } }),
                                titleVisibility: .visible, presenting: wahl.menue) { m in
                let e = m.0, i = m.1
                let v = seite.wpModell.reise?.wegpunkte(tag: e.tag, nach: e.nach.id) ?? []
                Button("Wegpunkt löschen", role: .destructive) {
                    var n = v; if n.indices.contains(i) { n.remove(at: i) }
                    Task { _ = await seite.wpModell.aendern(.wegpunkte(tag: e.tag, nach: e.nach.id, punkte: n)) }
                }
                if v.count > 1 {
                    Button("Alle \(v.count) Wegpunkte dieser Etappe löschen", role: .destructive) {
                        Task { _ = await seite.wpModell.aendern(.wegpunkte(tag: e.tag, nach: e.nach.id, punkte: [])) }
                    }
                }
                Button("Wegpunkte bearbeiten") { wahl.etappe = e }
            } message: { m in
                Text("Lenkt die Route (\(m.0.art.name)) von „\(m.0.von.name)“ nach „\(m.0.nach.name)“.")
            }
    }
}

extension KartenWegpunkte {
    /// Mülleimer neben dem Wegpunkt: Punkt an seiner Lage suchen (Stelle kann sich durch Abgleich verschoben haben) und entfernen
    @MainActor fileprivate func wegpunktLoeschen() {
        guard let f = wahl.loeschFrage else { return }
        let e = f.0, lage = f.1
        withAnimation(Bewegung.ruhig) { wahl.loeschFrage = nil }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        var v = seite.wpModell.reise?.wegpunkte(tag: e.tag, nach: e.nach.id) ?? []
        guard let i = v.firstIndex(where: { abs($0.breite - lage.breite) < 1e-7 && abs($0.laenge - lage.laenge) < 1e-7 }) else { return }
        v.remove(at: i)
        withAnimation(Bewegung.bereich) { wahl.hinweis = "Wegpunkt gelöscht" }
        Task { _ = await seite.wpModell.aendern(.wegpunkte(tag: e.tag, nach: e.nach.id, punkte: v)) }
    }
}

/// Kartenknöpfe über der Oberkante eines Bereichs: liest `BlattOben` selbst, damit beim Ziehen eines Bereichs nur dieser
/// kleine Teil neu rechnet, nicht die ganze Kartenseite (Ferdinand 19.12.2026, Ziehen hakelig)
private struct UeberBlatt<Inhalt: View>: View {
    let unten: CGFloat
    @ViewBuilder let inhalt: (_ ueber: CGFloat, _ weg: Bool) -> Inhalt
    var body: some View {
        let ueber = BlattOben.shared.y.map { max(0, unten - $0) } ?? 0
        inhalt(ueber, NavigationModell.shared.laeuft || ueber > 330)
    }
}
