import Foundation

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (docs/funktionen/07 Nr. 1).
/// Inhalt der Liste „Besucht“ wie renderList der Web-App (09-profil.js): besuchte Orte je Tag (abgehakt, ohne Unterkunft),
/// Highlights der Tage (`journal[Tag].hl`), Bestbewertete (Outstanding/Must Have) und Fotos je Tag.
public struct BesuchtUebersicht: Sendable {
    public enum Darstellung: String, CaseIterable, Sendable { case alle, orte, highlights, fotos }
    public enum Filter: String, Sendable { case alle, unbewertet }

    public struct Besucht: Sendable, Equatable { public let ort: String; public let tag: String }
    public struct Highlight: Sendable, Equatable { public let name: String; public let ort: String?; public let tag: String }
    public struct Foto: Sendable, Equatable { public let foto: String; public let ort: String; public let tag: String? }

    public let tage: [Tag]
    public let besucht: [Besucht]
    public let highlights: [Highlight]
    /// besuchte Orte mit Outstanding (1) oder Must Have (2), beste zuerst
    public let beste: [Besucht]
    public let fotos: [Foto]
    public let unbewertet: [Besucht]
    private let bewertungen: [String: Int]

    public init(_ r: Reise, ich: String, besitzer: String, mitFremdenFotos: Bool = true) {
        let tage = r.tage
        self.tage = tage
        let alle = r.orte
        var b: [Besucht] = [], f: [Foto] = [], h: [Highlight] = [], bw: [String: Int] = [:]
        var amTag = Set<String>()
        for t in tage {
            let ids = r.roh["order"]?[t.schluessel]?.textListe ?? []
            for id in ids {
                amTag.insert(id)
                guard let o = alle[id] else { continue }
                if r.erledigt(id), o.art != "hotel" {
                    b.append(Besucht(ort: id, tag: t.schluessel))
                    bw[id] = r.bewertung(id, von: ich, besitzer: besitzer)
                }
                for ph in r.fotos(id) { f.append(Foto(foto: ph, ort: id, tag: t.schluessel)) }
            }
            if let n = r.roh["journal"]?[t.schluessel]?["hl"]?.text, !n.isEmpty {
                h.append(Highlight(name: n, ort: ids.first { alle[$0]?.name == n }, tag: t.schluessel))
            }
        }
        if mitFremdenFotos, case .objekt(let ph)? = r.roh["photos"] {
            for id in ph.keys.sorted() where !amTag.contains(id) {
                for x in r.fotos(id) { f.append(Foto(foto: x, ort: id, tag: nil)) }
            }
        }
        besucht = b
        highlights = h
        fotos = f
        bewertungen = bw
        beste = b.filter { [1, 2].contains(bw[$0.ort] ?? 0) }
            .sorted { Bewertung.rang(bw[$0.ort]) < Bewertung.rang(bw[$1.ort]) }
        unbewertet = b.filter { (bw[$0.ort] ?? 0) == 0 }
    }

    public func bewertung(_ ort: String) -> Int { bewertungen[ort] ?? 0 }

    /// Zahl je Darstellung für das Menü (LSART)
    public func anzahl(_ d: Darstellung) -> Int {
        switch d {
        case .alle: besucht.count + highlights.filter { $0.ort == nil }.count + fotos.count
        case .orte: besucht.count
        case .highlights: highlights.count + beste.count
        case .fotos: fotos.count
        }
    }

    /// Highlight-Orte (Tages-Highlight oder Bestbewertet) für die Markierung in „Alle“
    public var highlightOrte: Set<String> { Set(highlights.compactMap(\.ort) + beste.map(\.ort)) }
}
