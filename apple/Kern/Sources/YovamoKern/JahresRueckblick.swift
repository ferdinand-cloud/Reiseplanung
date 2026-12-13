import Foundation

/// „Dein Reisejahr“ als Story (19-start-rueckblick.js `yrTrips`/`yrYear`/`yrPick`/`yrSlides`):
/// alle eigenen, begonnenen Reisen eines Jahres – Titel, Zahlen, je Reise eine Folie und bis zu 3 Fotos, Outstanding-Orte, Ende.
/// Zuständig: Thread „Fotos und Profil“ (Datei liegt beim Rückblick, Fotos-Thread).
public struct JahresRueckblick: Sendable {
    public struct Summe: Sendable, Equatable {
        public var tage = 0, orte = 0, km = 0, fluege = 0, fotos = 0, ziele = 0
    }

    public enum Folie: Sendable, Identifiable {
        case titel(reise: String?, foto: String?)
        case zahlen
        case reise(Int, foto: String?)
        case foto(Int, ort: String, foto: String)
        case lieblinge
        case ende

        public var id: String {
            switch self {
            case .titel: "titel"
            case .zahlen: "zahlen"
            case .reise(let i, _): "reise:\(i)"
            case .foto(let i, _, let f): "foto:\(i):\(f)"
            case .lieblinge: "lieblinge"
            case .ende: "ende"
            }
        }

        /// Sekunden je Folie wie `du` (Ende bleibt stehen)
        public var dauer: Double {
            switch self {
            case .titel, .reise: 5
            case .zahlen, .lieblinge: 6.5
            case .foto: 4
            case .ende: 0
            }
        }
    }

    public let jahr: Int
    public let reisen: [ReiseRueckblick]
    public let summe: Summe
    /// Outstanding-Orte aller Reisen (nur Stufe 1, wie `rm[pid]===1`)
    public let lieblinge: [(reise: Int, ort: Ort, foto: String?)]
    public let folien: [Folie]

    /// Reisen des Jahres (`yrTrips`): eigene (nicht beobachtet), keine Ziele/Archiv/Gelöschten, begonnen bis heute, nach Start
    public static func reisen(_ koepfe: [ReiseKopf], jahr: Int, heute: String, ich: String) -> [ReiseKopf] {
        koepfe.filter { k in
            !k.istZiel && !k.archiviert && !k.geloescht && !k.istBeobachter(ich)
                && k.start.hasPrefix(String(jahr)) && ReiseKopf.istDatum(k.start) && k.start <= heute
        }
        .sorted { $0.start < $1.start }
    }

    /// Jahr für den Knopf (`yrYear`): dieses Jahr, sonst Vorjahr, sonst keins
    public static func jahr(_ koepfe: [ReiseKopf], heute: String, ich: String) -> Int? {
        guard let y = Int(heute.prefix(4)) else { return nil }
        if !reisen(koepfe, jahr: y, heute: heute, ich: ich).isEmpty { return y }
        if !reisen(koepfe, jahr: y - 1, heute: heute, ich: ich).isEmpty { return y - 1 }
        return nil
    }

    /// gleichmäßig verteilt n Stück auswählen (`yrPick`)
    public static func auswahl<T>(_ a: [T], _ n: Int) -> [T] {
        guard a.count > n else { return a }
        let schritt = Double(a.count) / Double(n)
        return (0..<n).map { a[Int(Double($0) * schritt + schritt / 2)] }
    }

    public init(jahr: Int, reisen: [ReiseRueckblick], heute: String) {
        self.jahr = jahr
        self.reisen = reisen
        var s = Summe()
        var staedte = Set<String>()
        var lieb: [(reise: Int, ort: Ort, foto: String?)] = []
        for (i, rb) in reisen.enumerated() {
            let z = rb.zahlen
            var tage = z.tage
            // laufende Reise: nur bisherige Tage (wie im Profil)
            if rb.reise.ende > heute, let a = Tag.datum(rb.reise.start), let b = Tag.datum(heute) {
                tage = max(0, Int((b.timeIntervalSince(a) / 86_400).rounded()) + 1)
            }
            s.tage += tage; s.orte += z.orte; s.km += z.km + z.flugKm; s.fluege += z.fluege; s.fotos += z.fotos
            for o in rb.reise.roh["orte"]?.liste ?? [] {
                let n = o["n"]?.text ?? ""
                if !n.isEmpty { staedte.insert(Gemerkt.norm(n)) }
            }
            for l in rb.lieblinge where l.stufe == 1 { lieb.append((i, l.ort, rb.reise.fotos(l.ort.id).first)) }
        }
        s.ziele = staedte.count
        summe = s
        lieblinge = lieb

        var f: [Folie] = []
        let alle = reisen.flatMap { rb in ReiseRueckblick.alleFotos(rb.reise).map { (rb.reise.id, $0) } }
        let t = Self.auswahl(alle, 1).first
        f.append(.titel(reise: t?.0, foto: t?.1))
        f.append(.zahlen)
        for (i, rb) in reisen.enumerated() {
            let cv = rb.titelFoto
            f.append(.reise(i, foto: cv))
            let rest = ReiseRueckblick.alleFotos(rb.reise).filter { $0 != cv }
            for ph in Self.auswahl(rest, 3) {
                let ort = rb.reise.orte.values.first { rb.reise.fotos($0.id).contains(ph) }?.name ?? ""
                f.append(.foto(i, ort: ort, foto: ph))
            }
        }
        if !lieb.isEmpty { f.append(.lieblinge) }
        f.append(.ende)
        folien = f
    }
}
