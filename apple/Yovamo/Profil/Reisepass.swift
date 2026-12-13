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

    func land(_ breite: Double, _ laenge: Double) -> String? { karte?.land(breite: breite, laenge: laenge) }

    static func name(_ cc: String) -> String {
        Locale(identifier: "de_DE").localizedString(forRegionCode: cc) ?? cc
    }
}

/// Eigene Reisen im Detail (Ziele mit Lage, besuchte Orte) für Reisepass und Weltkarte.
/// Gleiche Abfrage wie ReisenModell (Firestore legt gleiche Abfragen zusammen, kostet keine zusätzlichen Lesungen).
@MainActor
@Observable
final class WeltModell {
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
    @ObservationIgnored private var horcher: ListenerRegistration?
    @ObservationIgnored private var ich = ""

    func starten(ich: String) {
        guard ich != self.ich, FirebaseStart.an else { return }
        horcher?.remove()
        self.ich = ich
        horcher = Firestore.firestore().collection("trips").whereField("members", arrayContains: ich)
            .addSnapshotListener { [weak self] q, _ in
                MainActor.assumeIsolated { self?.auswerten(q?.documents ?? []) }
            }
    }

    private func auswerten(_ docs: [QueryDocumentSnapshot]) {
        let heute = heuteSchluessel()
        var st: [Punkt] = [], pl: [Punkt] = [], vi: [Punkt] = [], sj: [String: String] = [:]
        for d in docs {
            let v = d.data()
            if v["deleted"] as? Bool == true { continue }
            if (v["viewers"] as? [String] ?? []).contains(ich) { continue }
            guard let text = v["json"] as? String, let r = try? Reise(id: d.documentID, jsonText: text) else { continue }
            let roh = r.roh
            if roh["ziel"]?.istWahr == true || roh["arch"]?.istWahr == true || (roh["starter"]?.istWahr == true && roh["seed"]?.istWahr == true) { continue }
            let nach = roh["nach"]?.istWahr == true
            let vorbei = nach || (!r.start.isEmpty && r.start <= heute)
            sj[r.id] = r.start.isEmpty ? (roh["nk"]?.text ?? "") : r.start
            var ziele = r.ziele.compactMap { z -> Punkt? in
                guard let la = z.breite, let lo = z.laenge else { return nil }
                return Punkt(id: "\(r.id)|z|\(z.name)", name: z.name.isEmpty ? r.name : z.name, breite: la, laenge: lo, reise: r.id, reiseName: r.name, art: vorbei ? "v" : "p")
            }
            if ziele.isEmpty, let h = r.unterkuenfte.first(where: { $0.breite != nil && $0.laenge != nil }) {
                ziele = [Punkt(id: "\(r.id)|h", name: r.name, breite: h.breite!, laenge: h.laenge!, reise: r.id, reiseName: r.name, art: vorbei ? "v" : "p")]
            }
            if vorbei { st += ziele } else { pl += ziele.prefix(1) }
            for (pid, o) in r.orte where r.erledigt(pid) {
                let q = o.unterortVon.flatMap { r.orte[$0] } ?? o
                guard let la = q.breite, let lo = q.laenge, q.art != "photo" else { continue }
                vi.append(Punkt(id: "\(r.id)|o|\(pid)", name: q.name, breite: la, laenge: lo, reise: r.id, reiseName: r.name, art: "v"))
            }
        }
        staedte = st; geplant = pl; besucht = vi; startJe = sj
    }

    /// Stempel aus den Zielen vergangener Reisen (`pfStamps`)
    func stempel(_ laender: LaenderDienst) -> [Stempel] {
        guard laender.karte != nil else { return [] }
        return Reisepass.stempel(staedte.compactMap { p in
            guard let cc = laender.land(p.breite, p.laenge) else { return nil }
            return (cc: cc, unter: p.name, um: Self.ms(startJe[p.reise] ?? ""), reise: p.reise)
        })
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
                Text("\(s.reisen)").font(.system(size: 11, weight: .semibold)).foregroundStyle(.white)
                    .frame(minWidth: 18, minHeight: 18).padding(.horizontal, 2)
                    .background(Farbe.akzent, in: Capsule())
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

/// Weltkarte im eigenen Profil (Reiter Karte): Reisen als Kreise (bereist Akzent, geplant hell), besuchte Orte als Punkte,
/// veröffentlichte Orte darüber. Antippen einer Reise zeigt eine Glas-Karte unten.
struct EigeneWeltkarte: View {
    let welt: WeltModell
    let beitraege: [Beitrag]
    /// für „Dein Reisejahr“ (wm-yr); leer = ohne Knopf
    var koepfe: [ReiseKopf] = []
    var ich = ""
    @State private var gewaehlt: String?
    @State private var jahrStory: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            karte
            if let y = JahresRueckblick.jahr(koepfe, heute: heuteSchluessel(), ich: ich) {
                // Web: Knopf „Dein Reisejahr“ unter der Weltkarte (wm-yr → openYearStory)
                Button { jahrStory = y } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "play.fill").font(.system(size: 12))
                            .frame(width: 34, height: 34).background(Farbe.akzent, in: Circle()).foregroundStyle(.white)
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
        }
        .fullScreenCover(item: Binding(get: { jahrStory.map(JahrZiel.init) }, set: { jahrStory = $0?.id })) { z in
            JahresStoryLader(jahr: z.id, koepfe: koepfe, ich: ich)
        }
    }

    private struct JahrZiel: Identifiable { let id: Int }

    private var karte: some View {
        let reisen = Dictionary((welt.staedte + welt.geplant).map { ($0.reise, $0) }, uniquingKeysWith: { a, _ in a })
        return Map(selection: $gewaehlt) {
            ForEach(welt.besucht) { p in
                Annotation("", coordinate: .init(latitude: p.breite, longitude: p.laenge)) {
                    Circle().fill(Farbe.akzent.opacity(0.75)).frame(width: 7, height: 7)
                        .overlay(Circle().stroke(.white, lineWidth: 1))
                }
                .annotationTitles(.hidden)
            }
            ForEach(Array(reisen.values)) { p in
                Annotation(p.reiseName, coordinate: .init(latitude: p.breite, longitude: p.laenge)) {
                    Image(systemName: p.art == "v" ? "suitcase.fill" : "suitcase")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(p.art == "v" ? .white : Farbe.akzent)
                        .frame(width: 30, height: 30)
                        .background(p.art == "v" ? AnyShapeStyle(Farbe.akzent) : AnyShapeStyle(.white), in: Circle())
                        .overlay(Circle().stroke(gewaehlt == p.reise ? Farbe.text : .white, lineWidth: 2))
                        .shadow(color: .black.opacity(0.2), radius: 3, y: 1)
                        .scaleEffect(gewaehlt == p.reise ? 1.15 : 1)
                        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: gewaehlt == p.reise)
                }
                .annotationTitles(.hidden)
                .tag(p.reise)
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .frame(height: 440)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(alignment: .bottom) {
            if let id = gewaehlt, let p = reisen[id] {
                HStack(spacing: 10) {
                    Image(systemName: "suitcase").foregroundStyle(Farbe.leise)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(p.reiseName.isEmpty ? "Reise" : p.reiseName).font(.system(size: 15, weight: .medium)).foregroundStyle(Farbe.text)
                        Text(p.art == "v" ? "Bereist" : "Geplant").font(.system(size: 12.5)).foregroundStyle(Farbe.leise)
                    }
                    Spacer()
                }
                .padding(12)
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16))
                .padding(10)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.smooth(duration: 0.3), value: gewaehlt)
    }
}
