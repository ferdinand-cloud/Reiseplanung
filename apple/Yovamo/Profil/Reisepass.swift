import SwiftUI
import MapKit
import Observation
import FirebaseFirestore
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“.
// Reisepass als Stempelseite (Ferdinand 11.12.2026, Entwurf A; Web: pfStamps/pfStampSVG/pfPassBox in 09-profil.js):
// je Land ein Stempel (Land, Stadt bzw. „N Orte“, Monat Jahr), neueste zuerst, seitliche Leiste, blauer Zähler ab 2 Reisen.
// Form, Tinte und Drehung hängen am Länderkürzel, damit ein Land immer gleich aussieht. Länder ohne Netz aus laender.json (Kopie der Datei
// im Hauptordner, Punkt-in-Polygon wie wmPip).

@MainActor
@Observable
final class LaenderDienst {
    static let shared = LaenderDienst()
    private(set) var karte: LaenderKarte?
    @ObservationIgnored private var laedt = false

    private init() {}

    func laden() {
        guard karte == nil, !laedt, let url = Bundle.main.url(forResource: "laender", withExtension: "json") else { return }
        laedt = true
        Task {
            let k = await Task.detached(priority: .utility) { () -> LaenderKarte? in
                guard let d = try? Data(contentsOf: url) else { return nil }
                return try? LaenderKarte(geojson: d)
            }.value
            karte = k
        }
    }

    /// Land je Stelle gemerkt: Punkt-in-Polygon lief sonst bei jedem Neuzeichnen des Profils für jeden Ort neu
    /// (Apple: teure Rechnung im `body` zwischenspeichern)
    @ObservationIgnored private var landSpeicher: [SIMD2<Double>: String] = [:]
    @ObservationIgnored private var keinLand: Set<SIMD2<Double>> = []

    func land(_ breite: Double, _ laenge: Double) -> String? {
        guard let karte else { return nil }
        let k = SIMD2(breite, laenge)
        if let cc = landSpeicher[k] { return cc }
        if keinLand.contains(k) { return nil }
        let cc = karte.land(breite: breite, laenge: laenge)
        if let cc { landSpeicher[k] = cc } else { keinLand.insert(k) }
        return cc
    }

    static func name(_ cc: String) -> String {
        Locale(identifier: "de_DE").localizedString(forRegionCode: cc) ?? cc
    }
}

/// Eigene Reisen im Detail (Ziele mit Lage, besuchte Orte) für Reisepass und Weltkarte.
/// Gleiche Abfrage wie ReisenModell (Firestore legt gleiche Abfragen zusammen, kostet keine zusätzlichen Lesungen).
@MainActor
@Observable
final class WeltModell {
    /// eine Instanz für Profil und Karte (vorher je Seite eine – gleiche Abfrage, alles doppelt entpackt)
    static let geteilt = WeltModell()
    nonisolated struct Punkt: Identifiable, Hashable, Sendable {
        let id: String
        let name: String
        let breite: Double
        let laenge: Double
        let reise: String
        let reiseName: String
        /// v = bereist, p = geplant
        let art: Character
    }

    private(set) var staedte: [Punkt] = []     // Ziele vergangener Reisen
    private(set) var geplant: [Punkt] = []
    private(set) var besucht: [Punkt] = []     // erledigte Orte
    private(set) var startJe: [String: String] = [:]
    /// Summe über begonnene Reisen wie `allStats` (Weltkarte: Tage unterwegs · km · Flüge)
    nonisolated struct Summe: Equatable, Sendable { var reisen = 0, tage = 0, km = 0, fluege = 0 }
    private(set) var summe = Summe()
    @ObservationIgnored private var horcher: ListenerRegistration?
    @ObservationIgnored private var ich = ""

    func starten(ich: String) {
        guard ich != self.ich, FirebaseStart.an else { return }
        horcher?.remove()
        self.ich = ich
        horcher = Firestore.firestore().collection("trips").whereField("members", arrayContains: ich)
            .addSnapshotListener { [weak self] q, _ in
                MainActor.assumeIsolated { self?.auswerten(q) }
            }
    }

    /// Anteil einer Reise an Weltkarte und Reisepass
    private struct Anteil {
        var staedte: [Punkt] = [], geplant: [Punkt] = [], besucht: [Punkt] = []
        var start: String?
        var summe = Summe()
    }
    /// je Reise gemerkt: bei einer Änderung nur geänderte Reisen neu entpacken (vorher alle Reisen bei jeder Änderung,
    /// auf dem Haupt-Thread; Fehlerprotokoll 16.12.2026 Apple-Leistungsregeln)
    @ObservationIgnored private var anteile: [String: Anteil] = [:]
    @ObservationIgnored private var anteileHeute = ""

    private func auswerten(_ q: QuerySnapshot?) {
        guard let q else { return }
        let heute = heuteSchluessel()
        if heute != anteileHeute {   // neuer Tag: „vorbei“ und Summen hängen am Datum → alles neu
            anteileHeute = heute
            anteile = [:]
            for d in q.documents { anteile[d.documentID] = anteil(d, heute: heute) }
        } else {
            for c in q.documentChanges {
                let id = c.document.documentID
                anteile[id] = c.type == .removed ? nil : anteil(c.document, heute: heute)
            }
        }
        var st: [Punkt] = [], pl: [Punkt] = [], vi: [Punkt] = [], sj: [String: String] = [:], su = Summe()
        for d in q.documents {
            guard let x = anteile[d.documentID] else { continue }
            st += x.staedte; pl += x.geplant; vi += x.besucht
            if let s = x.start { sj[d.documentID] = s }
            su.reisen += x.summe.reisen; su.tage += x.summe.tage; su.km += x.summe.km; su.fluege += x.summe.fluege
        }
        if st != staedte { staedte = st }
        if pl != geplant { geplant = pl }
        if vi != besucht { besucht = vi }
        if sj != startJe { startJe = sj }
        if su != summe { summe = su }
    }

    private func anteil(_ d: QueryDocumentSnapshot, heute: String) -> Anteil? {
        var st: [Punkt] = [], pl: [Punkt] = [], vi: [Punkt] = [], su = Summe()
        var start: String?
        let v = d.data()
        if v["deleted"] as? Bool == true { return nil }
        if (v["viewers"] as? [String] ?? []).contains(ich) { return nil }
        guard let text = v["json"] as? String, let r = try? Reise(id: d.documentID, jsonText: text) else { return nil }
        let roh = r.roh
        if roh["ziel"]?.istWahr == true || roh["arch"]?.istWahr == true || (roh["starter"]?.istWahr == true && roh["seed"]?.istWahr == true) { return nil }
        let nach = roh["nach"]?.istWahr == true
        let vorbei = nach || (!r.start.isEmpty && r.start <= heute)
        start = r.start.isEmpty ? (roh["nk"]?.text ?? "") : r.start
        // allStats: nur begonnene (oder nachgetragene) Reisen; laufende Reise nur bisherige Tage
        if (!r.start.isEmpty || nach) && !(r.start > heute) {
            let z = ReiseZahlen(r, ich: ich, besitzer: v["owner"] as? String ?? ich)
            var t = z.tage
            if r.ende > heute, let b = ReiseZahlen.bisherigeTage(start: r.start, heute: heute) { t = b }
            su.reisen += 1; su.tage += t; su.km += z.km + z.flugKm; su.fluege += z.fluege
        }
        var ziele = r.ziele.compactMap { z -> Punkt? in
            guard let la = z.breite, let lo = z.laenge else { return nil }
            return Punkt(id: "\(r.id)|z|\(z.name)", name: z.name.isEmpty ? r.name : z.name, breite: la, laenge: lo, reise: r.id, reiseName: r.name, art: vorbei ? "v" : "p")
        }
        if ziele.isEmpty, let h = r.unterkuenfte.first(where: { $0.breite != nil && $0.laenge != nil }) {
            ziele = [Punkt(id: "\(r.id)|h", name: r.name, breite: h.breite!, laenge: h.laenge!, reise: r.id, reiseName: r.name, art: vorbei ? "v" : "p")]
        }
        if vorbei { st += ziele } else { pl += ziele.prefix(1) }
        let orte = r.orte   // berechnete Eigenschaft: einmal bauen, nicht je Ort (sonst Orte × Orte)
        for (pid, o) in orte where r.erledigt(pid) {
            let q = o.unterortVon.flatMap { orte[$0] } ?? o
            guard let la = q.breite, let lo = q.laenge, q.art != "photo" else { continue }
            vi.append(Punkt(id: "\(r.id)|o|\(pid)", name: q.name, breite: la, laenge: lo, reise: r.id, reiseName: r.name, art: "v"))
        }
        return Anteil(staedte: st, geplant: pl, besucht: vi, start: start, summe: su)
    }

    /// Stempel aus den Zielen vergangener Reisen (`pfStamps`)
    func stempel(_ laender: LaenderDienst) -> [Stempel] {
        guard laender.karte != nil else { return [] }
        return Reisepass.stempel(staedte.compactMap { p in
            guard let cc = laender.land(p.breite, p.laenge) else { return nil }
            return (cc: cc, unter: p.name, um: Self.ms(startJe[p.reise] ?? ""), reise: p.reise)
        })
    }

    /// Siegel je begonnene Reise für den Reisepass mit Weltkugel (`ppTrips`, ReisepassKugel.swift)
    func siegel(_ laender: LaenderDienst) -> [PassSiegel] {
        guard laender.karte != nil else { return [] }
        return PassSiegel.aus(staedte.map { PassSiegel.Stelle(reise: $0.reise, name: $0.name, breite: $0.breite, laenge: $0.laenge) },
                              zeitJe: startJe) { laender.land($0, $1) }
    }

    static func ms(_ datum: String) -> Double {
        let t = datum.split(separator: "-").compactMap { Int($0) }
        guard t.count >= 1 else { return 0 }
        var k = DateComponents()
        k.year = t[0]; k.month = t.count > 1 ? t[1] : 1; k.day = t.count > 2 ? t[2] : 1
        return (Calendar(identifier: .gregorian).date(from: k)?.timeIntervalSince1970 ?? 0) * 1000
    }

    func stoppen() {
        horcher?.remove()
        horcher = nil
        ich = ""
    }
}

extension Beitraege {
    /// Stempel eines fremden Profils (`pfoCountries`): Unterzeile „N Orte“, Zeitpunkt = neuester Ort, Zahl = Reisenamen
    @MainActor
    static func stempel(_ l: [Beitrag], _ laender: LaenderDienst) -> [Stempel] {
        guard laender.karte != nil else { return [] }
        var orte: [String: Int] = [:]
        let roh: [(cc: String, unter: String, um: Double, reise: String)] = l.compactMap { b in
            guard let la = b.breite, let lo = b.laenge, let cc = laender.land(la, lo) else { return nil }
            orte[cc, default: 0] += 1
            return (cc: cc, unter: "", um: b.um, reise: b.reise)
        }
        return Reisepass.stempel(roh).map { s in
            let n = orte[s.cc] ?? 0
            return Stempel(cc: s.cc, unterzeile: n == 1 ? "1 Ort" : "\(n) Orte", um: s.um, reisen: s.reisen)
        }
    }
}

/// Leiste „Reisepass · N Länder ›“
struct ReisepassLeiste: View {
    let stempel: [Stempel]
    var alle: (() -> Void)?

    var body: some View {
        if !stempel.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Reisepass").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise)
                    Spacer()
                    Button { alle?() } label: {
                        HStack(spacing: 4) {
                            Text(stempel.count == 1 ? "1 Land" : "\(stempel.count) Länder")
                            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                        }
                        .font(.system(size: 13, weight: .medium)).foregroundStyle(Farbe.akzent)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(stempel.count) Länder, auf der Karte zeigen")
                }
                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(stempel) { s in
                            Button { alle?() } label: { StempelBild(s: s) }
                                .buttonStyle(.plain)
                                .accessibilityLabel([LaenderDienst.name(s.cc), s.unterzeile, Self.monatJahr(s.um), s.reisen > 1 ? "\(s.reisen) Reisen" : ""]
                                    .filter { !$0.isEmpty }.joined(separator: ", "))
                        }
                    }
                    .padding(.vertical, 6)
                }
                .scrollGrundAus()
                .scrollIndicators(.hidden)
            }
        }
    }

    static func monatJahr(_ ms: Double) -> String {
        guard ms > 0 else { return "" }
        return Date(timeIntervalSince1970: ms / 1000).formatted(.dateTime.month(.abbreviated).year().locale(Locale(identifier: "de_DE")))
    }
}

/// Ein Stempel: vier Formen (rund, eckig, oval, achteckig) mit Doppellinie, Tinte Akzent oder Grau, leicht gedreht
struct StempelBild: View {
    let s: Stempel

    private var hash: Int { s.cc.unicodeScalars.reduce(0) { ($0 * 31 + Int($1.value)) % 9973 } }

    var body: some View {
        let name = LaenderDienst.name(s.cc).uppercased()
        let form = name.count > 12 ? 0 : hash % 4
        let drehung: [Double] = [-5, 4, -3, 6, -6, 3]
        let tinte = hash % 3 == 1 ? Farbe.leise : Farbe.akzent
        let datum = ReisepassLeiste.monatJahr(s.um).uppercased()
        ZStack {
            rahmen(form)
            VStack(spacing: 1) {
                Text(name).font(.system(size: 8.5, weight: .semibold)).tracking(0.8)
                    .lineLimit(1).minimumScaleFactor(0.5)
                Text(s.cc).font(.system(size: 17, weight: .semibold)).tracking(1.2)
                Text(datum).font(.system(size: 6.8, weight: .medium)).tracking(0.5)
                if !s.unterzeile.isEmpty {
                    Text(s.unterzeile.uppercased()).font(.system(size: 6.4, weight: .medium)).tracking(0.5)
                        .lineLimit(1).minimumScaleFactor(0.6)
                }
            }
            .padding(.horizontal, form == 1 ? 10 : 16)
        }
        .foregroundStyle(tinte)
        .opacity(0.86)
        .frame(width: 92, height: 92)
        .rotationEffect(.degrees(drehung[hash % 6]))
        .overlay(alignment: .topTrailing) {
            if s.reisen > 1 {
                Text("\(s.reisen)").font(.system(size: 11, weight: .semibold)).foregroundStyle(Farbe.aufAkzent)
                    .frame(minWidth: 18, minHeight: 18).padding(.horizontal, 2)
                    .akzentFlaeche(Capsule())
                    .overlay(Capsule().stroke(Color(uiColor: .systemGroupedBackground), lineWidth: 2))
                    .offset(x: -2, y: 4)
            }
        }
    }

    @ViewBuilder private func rahmen(_ f: Int) -> some View {
        switch f {
        case 0:
            ZStack {
                Circle().stroke(lineWidth: 1.5).padding(4)
                Circle().stroke(lineWidth: 0.7).padding(8)
                Circle().stroke(style: StrokeStyle(lineWidth: 0.7, dash: [1.4, 2])).padding(22)
            }
        case 1:
            ZStack {
                RoundedRectangle(cornerRadius: 8).stroke(lineWidth: 1.5).frame(width: 84, height: 60)
                RoundedRectangle(cornerRadius: 5).stroke(lineWidth: 0.7).frame(width: 76, height: 52)
            }
        case 2:
            ZStack {
                Ellipse().stroke(lineWidth: 1.5).frame(width: 86, height: 62)
                Ellipse().stroke(style: StrokeStyle(lineWidth: 0.7, dash: [1.4, 2])).frame(width: 78, height: 54)
            }
        default:
            ZStack {
                Achteck().stroke(lineWidth: 1.5).padding(7)
                Achteck().stroke(lineWidth: 0.7).padding(12)
            }
        }
    }
}

nonisolated private struct Achteck: Shape {
    func path(in r: CGRect) -> Path {
        let e = min(r.width, r.height) * 0.29
        var p = Path()
        p.move(to: CGPoint(x: r.minX + e, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - e, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY + e))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - e))
        p.addLine(to: CGPoint(x: r.maxX - e, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + e, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY - e))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + e))
        p.closeSubpath()
        return p
    }
}

/// Weltkarte im eigenen Profil (Reiter Karte) wie Web `wmHTML` (09-profil.js): MapLibre-Globus mit Glas-Kapsel
/// Länder · Städte · Orte oben links, Vollbild oben rechts, Legende unten links, „+“ (Neue/Vergangene Reise) unten rechts;
/// darunter Tage unterwegs · km · Flüge, „Dein Reisejahr“ und die Länderliste mit Flaggen und Städten.
struct EigeneWeltkarte: View {
    let welt: WeltModell
    let beitraege: [Beitrag]
    /// für „Dein Reisejahr“ (wm-yr); leer = ohne Knopf
    var koepfe: [ReiseKopf] = []
    var ich = ""
    var neueReise: () -> Void = {}
    var nachtragen: () -> Void = {}
    @State private var jahrStory: Int?
    @State private var vollbild = false
    @AppStorage(Einheiten.schluessel) private var einheit = ""

    /// Ziele vergangener Reisen, je Name einmal (Web `cities` nach norm(Name))
    private var staedte: [WeltModell.Punkt] {
        var seen = Set<String>()
        return welt.staedte.filter { seen.insert(Gemerkt.norm($0.name)).inserted }
    }

    /// Länder mit ihren Städten, meiste zuerst (Web `co`/`cn`)
    private var laender: [(name: String, cc: String, staedte: [String])] {
        guard let k = LaenderDienst.shared.karte else { return [] }
        var je: [String: [String]] = [:]
        for c in staedte { if let cc = k.land(breite: c.breite, laenge: c.laenge) { je[cc, default: []].append(c.name) } }
        return je.map { (name: LaenderDienst.name($0.key), cc: $0.key, staedte: $0.value) }
            .sorted { $0.staedte.count != $1.staedte.count ? $0.staedte.count > $1.staedte.count : $0.name.localizedCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        let l = laender
        VStack(alignment: .leading, spacing: 12) {
            WeltKarteFlaeche(welt: welt, koepfe: koepfe, zahlen: kopfZahlen(l), vollbild: false, umschalten: { vollbild = true },
                             neueReise: neueReise, nachtragen: nachtragen)
                .frame(height: 440)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            if welt.summe.reisen > 0 { summe }
            if let y = JahresRueckblick.jahr(koepfe, heute: heuteSchluessel(), ich: ich) {
                // Web: Knopf „Dein Reisejahr“ unter der Weltkarte (wm-yr → openYearStory)
                Button { jahrStory = y } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "play.fill").font(.system(size: 12))
                            .frame(width: 34, height: 34).akzentFlaeche(Circle()).foregroundStyle(Farbe.aufAkzent)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Dein Reisejahr \(String(y))").font(.system(size: 15, weight: .semibold)).foregroundStyle(Farbe.text)
                            Text("Alle Reisen des Jahres als Story").font(.system(size: 12.5)).foregroundStyle(Farbe.leise)
                        }
                        Spacer()
                    }
                    .padding(10)
                    .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 18))
                }
                .buttonStyle(.plain)
            }
            if !l.isEmpty {
                // Web: Länderliste (ag-grp ls-list wm-co) mit Flagge, Land fett, Städte darunter
                VStack(spacing: 0) {
                    ForEach(Array(l.enumerated()), id: \.offset) { i, c in
                        if i > 0 { Divider().padding(.leading, 58) }
                        HStack(spacing: 12) {
                            Text(Self.flagge(c.cc)).font(.system(size: 22)).frame(width: 34)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.name).font(.system(size: 15, weight: .semibold)).foregroundStyle(Farbe.text)
                                Text(c.staedte.joined(separator: ", ")).font(.system(size: 12.5)).foregroundStyle(Farbe.leise).lineLimit(2)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 9)
                    }
                }
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            } else if staedte.isEmpty {
                Text("Noch keine Reise begonnen. Besuchte Orte erscheinen hier auf der Karte.")
                    .font(.system(size: 14)).foregroundStyle(Farbe.leise).multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
            }
        }
        .task { LaenderDienst.shared.laden() }
        .fullScreenCover(item: Binding(get: { jahrStory.map(JahrZiel.init) }, set: { jahrStory = $0?.id })) { z in
            JahresStoryLader(jahr: z.id, koepfe: koepfe, ich: ich)
        }
        .fullScreenCover(isPresented: $vollbild) {
            WeltKarteFlaeche(welt: welt, koepfe: koepfe, zahlen: kopfZahlen(l), vollbild: true, umschalten: { vollbild = false },
                             neueReise: { vollbild = false; neueReise() }, nachtragen: { vollbild = false; nachtragen() })
                .ignoresSafeArea(edges: .bottom)
        }
    }

    private struct JahrZiel: Identifiable { let id: Int }

    private func kopfZahlen(_ l: [(name: String, cc: String, staedte: [String])]) -> [(String, String)] {
        let s = staedte.count, o = welt.besucht.count
        return [(l.isEmpty ? "–" : "\(l.count)", l.count == 1 ? "Land" : "Länder"),
                ("\(s)", s == 1 ? "Stadt" : "Städte"),
                ("\(o)", "Orte")]
    }

    /// Web wm-nums: drei Kacheln Tage unterwegs · ≈ km/mi · Flüge
    private var summe: some View {
        let z = welt.summe, mi = einheit == "mi"
        let km = mi ? Double(z.km) * 0.621371 : Double(z.km)
        let kacheln: [(String, String)] = [
            (Self.zahl(Double(z.tage)), (z.tage == 1 ? "Tag" : "Tage") + " unterwegs"),
            (z.km > 0 ? "≈ " + Self.zahl(km) : "–", mi ? "mi" : "km"),
            ("\(z.fluege)", z.fluege == 1 ? "Flug" : "Flüge")
        ]
        return HStack(spacing: 8) {
            ForEach(Array(kacheln.enumerated()), id: \.offset) { _, k in
                VStack(spacing: 2) {
                    Text(k.0).font(.system(size: 18, weight: .semibold)).monospacedDigit().foregroundStyle(Farbe.text).lineLimit(1).minimumScaleFactor(0.7)
                    Text(k.1).font(.system(size: 12)).foregroundStyle(Farbe.leise).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 10).padding(.horizontal, 6)
                .background(Color(.tertiarySystemFill), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
    }

    /// `fmtN`: ganze Zahl mit Tausenderpunkt
    static func zahl(_ n: Double) -> String {
        Int(n.rounded()).formatted(.number.locale(Locale(identifier: "de_DE")))
    }

    /// `wmFlag`: Flaggen-Emoji aus dem Ländercode, sonst Globus
    static func flagge(_ cc: String) -> String {
        let u = cc.uppercased().unicodeScalars
        guard u.count == 2, u.allSatisfy({ $0.value >= 65 && $0.value <= 90 }) else { return "🌍" }
        return String(String.UnicodeScalarView(u.compactMap { Unicode.Scalar(0x1F1E6 + $0.value - 65) }))
    }
}

/// Die Kartenfläche selbst (im Reiter und im Vollbild): MapLibre wie die Web-Weltkarte (PFMAP, Globus),
/// Reisen als Kreise (bereist grün, geplant gestrichelt wie die Legende), erledigte Orte als kleine Punkte.
private struct WeltKarteFlaeche: View {
    let welt: WeltModell
    /// für das Titelbild je Reise (Web Fotokreise wmTripImg/tripCover)
    let koepfe: [ReiseKopf]
    let zahlen: [(String, String)]
    let vollbild: Bool
    let umschalten: () -> Void
    let neueReise: () -> Void
    let nachtragen: () -> Void
    @Environment(\.reiseAufKarte) private var reiseAufKarte
    @State private var steuerung = KartenSteuerung()
    @State private var gewaehlt: String?

    private var reisen: [String: WeltModell.Punkt] {
        Dictionary((welt.staedte + welt.geplant).map { ($0.reise, $0) }, uniquingKeysWith: { a, _ in a })
    }

    private var inhalt: KartenInhalt {
        var i = KartenInhalt()
        i.punkte = welt.besucht.map { .init(id: $0.id, farbe: 0x5E9970, erledigt: false, lage: .init(breite: $0.breite, laenge: $0.laenge)) }
        return i
    }

    /// Länder-Flächen wie Web `wmLandGeo`: bereist = Länder der Ziele und erledigten Orte, geplant = Länder geplanter Reisen ohne Besuch
    private var laenderCodes: (besucht: Set<String>, geplant: Set<String>)? {
        guard let k = LaenderDienst.shared.karte else { return nil }
        var b = Set<String>(), g = Set<String>()
        for q in welt.staedte + welt.besucht { if let cc = k.land(breite: q.breite, laenge: q.laenge) { b.insert(cc) } }
        for q in welt.geplant { if let cc = k.land(breite: q.breite, laenge: q.laenge), !b.contains(cc) { g.insert(cc) } }
        return (b, g)
    }

    var body: some View {
        let r = reisen
        MapLibreKarte(inhalt: inhalt, steuerung: steuerung,
                      marken: r.values.sorted { $0.reise < $1.reise }.map { KartenMarke(id: "w|\($0.reise)|\($0.art)|\(gewaehlt == $0.reise)", lage: .init(breite: $0.breite, laenge: $0.laenge)) },
                      markenAnsicht: { mk in AnyView(kreis(mk)) },
                      markeGetippt: { mk in
                          let id = mk.id.split(separator: "|").dropFirst().first.map(String.init)
                          withAnimation(.smooth(duration: 0.3)) { gewaehlt = gewaehlt == id ? nil : id }
                      },
                      kippenAus: true,
                      laender: laenderCodes.map { KartenLaender(besucht: $0.besucht, geplant: $0.geplant) })
            // Karte bleibt hell wie im Web (Positron), auch im Dunkelmodus – sonst steht der Globus auf Schwarz
            .environment(\.colorScheme, .light)
            .task(id: r.count) {
                let alle = r.values.map { CLLocationCoordinate2D(latitude: $0.breite, longitude: $0.laenge) }
                let mitte = alle.isEmpty ? CLLocationCoordinate2D(latitude: 48, longitude: 10)
                    : CLLocationCoordinate2D(latitude: alle.map(\.latitude).reduce(0, +) / Double(alle.count),
                                             longitude: alle.map(\.longitude).reduce(0, +) / Double(alle.count))
                steuerung.globus(mitte)
            }
            .overlay(alignment: .topLeading) {
                // wm-stats
                HStack(spacing: 0) {
                    ForEach(Array(zahlen.enumerated()), id: \.offset) { i, z in
                        if i > 0 { Divider().frame(height: 26) }
                        VStack(spacing: 0) {
                            Text(z.0).font(.system(size: 16, weight: .semibold)).monospacedDigit().foregroundStyle(Farbe.text)
                                .contentTransition(.numericText())
                            Text(z.1).font(.system(size: 11)).foregroundStyle(Farbe.leise)
                        }
                        .padding(.horizontal, 10)
                    }
                }
                .padding(.vertical, 6).padding(.horizontal, 4)
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(vollbild ? 14 : 10)
            }
            .overlay(alignment: .topTrailing) {
                // wm-fs
                Button(action: umschalten) {
                    Image(systemName: vollbild ? "arrow.down.right.and.arrow.up.left" : "viewfinder")   // Web: vier Ecken
                        .font(.system(size: 15, weight: .medium)).foregroundStyle(Farbe.text)
                        .frame(width: 38, height: 38)
                }
                .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .accessibilityLabel(vollbild ? "Vollbild verlassen" : "Karte im Vollbild")
                .padding(vollbild ? 14 : 10)
            }
            .overlay(alignment: .bottomLeading) {
                // wm-leg
                HStack(spacing: 10) {
                    legende(false, "bereist")
                    legende(true, "geplant")
                }
                .padding(.vertical, 5).padding(.horizontal, 10)
                .glassEffect(.regular, in: Capsule())
                .padding(vollbild ? 14 : 10)
                .padding(.bottom, vollbild ? 18 : 0)
            }
            .overlay(alignment: .bottomTrailing) {
                // wm-add: Neue Reise · Vergangene Reise
                Menu {
                    Button("Neue Reise", systemImage: "plus", action: neueReise)
                    Button("Vergangene Reise", systemImage: "arrow.counterclockwise", action: nachtragen)
                } label: {
                    Image(systemName: "plus").font(.system(size: 18, weight: .regular)).foregroundStyle(Farbe.text)
                        .frame(width: 44, height: 44)
                        .glassEffect(.regular.interactive(), in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain).tint(Farbe.text)   // ohne Standard-Knopfstil (FALLEN 11)
                .accessibilityLabel("Reise hinzufügen")
                .padding(vollbild ? 14 : 10)
                .padding(.bottom, vollbild ? 18 : 0)
            }
            .overlay(alignment: .bottom) {
                if let id = gewaehlt, let p = r[id] { auswahl(p).padding(.bottom, vollbild ? 70 : 60) }
            }
    }

    /// Web wm-d.v (grüner Punkt) / wm-d.p.wm-dp (gestrichelter Ring im Akzent)
    private func legende(_ geplant: Bool, _ t: String) -> some View {
        HStack(spacing: 5) {
            Group {
                if geplant { Circle().strokeBorder(Farbe.akzent, style: StrokeStyle(lineWidth: 1.5, dash: [2, 2])) }
                else { Circle().fill(Self.bereist) }
            }
            .frame(width: 9, height: 9)
            Text(t).font(.system(size: 11.5)).foregroundStyle(Farbe.leise)
        }
    }

    /// Web: Pop-up am Punkt mit der Reise und „Reise öffnen“
    private func auswahl(_ p: WeltModell.Punkt) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "suitcase").foregroundStyle(Farbe.leise)
            VStack(alignment: .leading, spacing: 2) {
                Text(p.reiseName.isEmpty ? "Reise" : p.reiseName).font(.system(size: 15, weight: .medium)).foregroundStyle(Farbe.text).lineLimit(1)
                Text(p.art == "v" ? "Bereist" : "Geplant").font(.system(size: 12.5)).foregroundStyle(Farbe.leise)
            }
            Spacer()
            if let reiseAufKarte {
                Button("Reise öffnen") {
                    if vollbild { umschalten() }
                    reiseAufKarte(p.reise, nil)
                }
                .font(.system(size: 14, weight: .semibold))
                .buttonStyle(.glassProminent)
            }
        }
        .padding(12)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.horizontal, 10)
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    /// Web `.wm-d.v` #5E9970
    static let bereist = Color(red: 0x5E / 255, green: 0x99 / 255, blue: 0x70 / 255)

    /// Fotokreis je Reise wie Web `wmTripImg`: bereist = Titelbild (sonst Kürzel in der Reisefarbe) im weißen Ring mit Schatten,
    /// geplant = Bild hell überdeckt mit gestricheltem Akzent-Ring, gewählt = größer mit Akzent-Ring
    private func kreis(_ mk: KartenMarke) -> some View {
        let t = mk.id.split(separator: "|")
        let id = t.count > 1 ? String(t[1]) : ""
        let vorbei = t.count > 2 && t[2] == "v", an = t.count > 3 && t[3] == "true"
        let gr: CGFloat = an ? 62 : 44
        let innen = gr - 8 - (vorbei ? (an ? 7 : 5.2) : 5)
        return ZStack {
            if vorbei {
                AkzentWahl(an: an, sonst: .white, form: Circle()).shadow(color: .black.opacity(0.22), radius: 2.5, y: 1.5)
                    .frame(width: gr - 8, height: gr - 8)
            }
            bild(id, innen)
                .overlay { if !vorbei { Circle().fill(.white.opacity(0.4)) } }
            if !vorbei {
                Circle().strokeBorder(Farbe.akzent, style: StrokeStyle(lineWidth: 2, dash: [3.2, 2.6]))
                    .frame(width: gr - 8, height: gr - 8)
            }
        }
        .frame(width: gr, height: gr)
    }

    @ViewBuilder private func bild(_ id: String, _ g: CGFloat) -> some View {
        if let k = koepfe.first(where: { $0.id == id }) {
            ReiseBildKreis(reise: k, groesse: g)
        } else {
            Circle().fill(Self.bereist).frame(width: g, height: g)
        }
    }
}
