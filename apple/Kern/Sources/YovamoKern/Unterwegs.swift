import Foundation

/// Live-Anzeige „Nächster Stopp“ als Zeitleiste (Sperrbildschirm und Dynamic Island, Ferdinand 21.12.2026, Vorschlag 1).
/// Reine Daten aus dem Tagesplan; die Wegzeit ist die geschätzte Etappe vom vorigen Stopp, keine laufende Ortung.
public struct UnterwegsAnzeige: Codable, Hashable, Sendable {
    public enum Art: String, Codable, Sendable { case erledigt, naechster, offen }
    public struct Punkt: Codable, Hashable, Sendable {
        /// Nummer wie im Tagesplan, nil = Platzhalter (Abendessen …)
        public var nummer: Int?
        public var art: Art
        /// Platzhalter fürs Essen → Besteck, sonst Uhr
        public var essen: Bool
    }
    /// höchstens `hoechstens` Punkte rund um den nächsten Stopp
    public var punkte: [Punkt]
    public var naechster: String
    /// „Stopp 3 von 6“ (gezählt wie im Tagesplan, ohne Platzhalter), sonst „Als Nächstes“
    public var stand: String
    /// `Wegart.rawValue` und Minuten vom vorigen Stopp
    public var weg: String?
    public var wegMin: Int?
    /// geplante Uhrzeit des nächsten Stopps
    public var zeit: String?
    public var danach: String?
    public var danachZeit: String?

    public static let hoechstens = 7

    /// nil = heute nichts (mehr) offen
    public static func von(_ r: Reise, tag: String) -> UnterwegsAnzeige? {
        let s = r.stopps(tag).filter { $0.art != "hotel" }
        // nach dem letzten erledigten Stopp weiter; ausgelassene davor bleiben „offen“, halten die Anzeige aber nicht auf
        let ab = (s.lastIndex { r.erledigt($0.id) }).map { $0 + 1 } ?? 0
        guard let i = s.indices.first(where: { $0 >= ab && !r.erledigt(s[$0].id) }) ?? s.firstIndex(where: { !r.erledigt($0.id) }) else { return nil }
        let n = s[i]
        let punkte = s.enumerated().map { k, o in
            Punkt(nummer: o.istPlatzhalter ? nil : s[...k].filter { !$0.istPlatzhalter }.count,
                  art: k == i ? .naechster : r.erledigt(o.id) ? .erledigt : .offen,
                  essen: ["essen", "cafe", "bar"].contains(o.kategorie))
        }
        let von = max(0, min(i - 2, s.count - hoechstens))
        var a = UnterwegsAnzeige(punkte: Array(punkte[von..<min(s.count, von + hoechstens)]), naechster: n.name,
                                 stand: punkte[i].nummer.map { "Stopp \($0) von \(s.filter { !$0.istPlatzhalter }.count)" } ?? "Als Nächstes",
                                 zeit: r.uhrzeit(n.id))
        if let vor = s[..<i].last(where: \.hatLage), let la = vor.breite, let lo = vor.laenge, let lb = n.breite, let lob = n.laenge {
            let m = Geo.entfernung((la, lo), (lb, lob))
            let art = r.wegart(tag: tag, nach: n.id) ?? Reise.wegVorschlag(m)
            a.weg = art.rawValue
            a.wegMin = art.minuten(m)
        }
        if let d = s[(i + 1)...].first(where: { !r.erledigt($0.id) }) {
            a.danach = d.name
            a.danachZeit = r.uhrzeit(d.id)
        }
        return a
    }

    /// iOS beendet eine Live-Anzeige nach 8 Stunden. Fehlt sie vorher, hat die Person sie weggewischt → an diesem Tag nicht neu starten.
    public static func darfStarten(schluessel: String, zuletzt: String?, gestartet: Double?, jetzt: Double) -> Bool {
        guard zuletzt == schluessel, let gestartet else { return true }
        return jetzt - gestartet >= 8 * 3600
    }
}

/// Widget „Noch 5 Tage bis New York“ (Ferdinand 21.12.2026, Vorschlag 2 mit Titelbild): die App legt die nächsten Reisen ab, das Widget zählt selbst.
public struct WidgetReise: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var start: String
    public var ende: String
    public var geplant: Int
    /// Anzeige-Kennung des Titelbilds (`Titelmotive.anzeige`), nil = Buchstaben
    public var titelbild: String?
    public var istMotiv: Bool { titelbild?.hasPrefix("mo:") ?? false }

    public init(id: String, name: String, start: String, ende: String, geplant: Int, titelbild: String?) {
        self.id = id; self.name = name; self.start = start; self.ende = ende; self.geplant = geplant; self.titelbild = titelbild
    }

    /// Laufende und kommende eigene Reisen, nächste zuerst (keine beobachteten, Ziele, Optionen, abgeschlossenen)
    public static func naechste(_ reisen: [ReiseKopf], ich: String, heute: String, anzahl: Int = 3) -> [WidgetReise] {
        reisen.filter { !$0.istZiel && !$0.option && !$0.archiviert && !$0.geloescht && !$0.istBeobachter(ich)
                && ReiseKopf.istDatum($0.start) && ReiseKopf.istDatum($0.ende) && $0.start <= $0.ende && [.jetzt, .geplant].contains($0.status(heute: heute)) }
            .sorted { ($0.start, $0.id) < ($1.start, $1.id) }.prefix(anzahl)
            .map { WidgetReise(id: $0.id, name: $0.name.isEmpty ? "Reise" : $0.name, start: $0.start, ende: $0.ende, geplant: $0.geplanteTage, titelbild: $0.titelbild) }
    }

    /// Reise, die an diesem Tag gezeigt wird: laufende vor kommender
    public static func gezeigt(_ l: [WidgetReise], heute: String) -> WidgetReise? {
        l.first { $0.ende >= heute }
    }

    public var tage: Int { Datum.naechte(start, ende) + 1 }

    /// große Zeile und Zeile darunter
    public func text(heute: String) -> (gross: String, klein: String) {
        if heute >= start { return ("Tag \(Datum.naechte(start, heute) + 1) von \(tage)", name) }
        let n = Datum.naechte(heute, start)
        return n == 1 ? ("Morgen", "geht’s los: \(name)") : ("Noch \(n) Tage", "bis \(name)")
    }

    public func zeitraum(heute: String) -> String { StartLage.zeitraum(start, ende, heute: heute) }
    public var geplantText: String { "\(min(geplant, tage)) von \(tage) \(tage == 1 ? "Tag" : "Tagen") geplant" }

    /// `JJJJ-MM-TT` in Ortszeit
    public static func schluessel(_ d: Date, kalender: Calendar = .current) -> String {
        let t = kalender.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", t.year ?? 0, t.month ?? 0, t.day ?? 0)
    }
}
