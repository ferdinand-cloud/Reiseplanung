import Foundation

/// Rechnung zum Umsortieren in der offenen Tagesleiste auf der Karte (Web 24-karte-v1.js: kvDropHint/kvGap mit KVHYS, kvDropAt).
/// Die App (Karte/KartenTeile.swift › KompakterPlan) misst Zeilen und Finger, hier steht nur die Logik.
public enum TagesleisteZiehen {
    /// Einfügestelle unter den übrigen Stopps: Zahl der Mitten oberhalb von `y`.
    /// Ruhezone: Wechsel erst, wenn `y` die Mitte des Grenz-Eintrags um mehr als `ruhe` überschritten hat (kein Hin und Her).
    public static func luecke(y: Double, mitten: [Double], bisher: Int?, ruhe: Double = 10) -> Int {
        var g = mitten.filter { $0 < y }.count
        if let alt = bisher, alt != g {
            let k = g > alt ? g - 1 : g
            if mitten.indices.contains(k), abs(y - mitten[k]) < ruhe { g = alt }
        }
        return g
    }

    /// Künftige Stopp-Nummer an der Lücke, gezählt wie die Zeilen (Platzhalter zählen nicht; Web kvNoAt/stopNo).
    /// `gezaehlt` = je übrigem Stopp in Anzeigereihenfolge, ob er eine Nummer trägt. Ferdinand 19.12.2026 (IMG_3540):
    /// Stopp 7 zeigte beim Anheben „wird Stopp 8“, weil der Platzhalter davor mitgezählt wurde.
    public static func nummer(luecke: Int, gezaehlt: [Bool]) -> Int {
        gezaehlt.prefix(max(0, luecke)).filter { $0 }.count + 1
    }

    /// Neue angezeigte Reihenfolge, wenn `q` in die Lücke `luecke` (Stelle unter den übrigen) fällt; nil = unverändert
    public static func folge(ids: [String], gezogen q: String, luecke: Int) -> [String]? {
        guard let alt = ids.firstIndex(of: q), luecke != alt else { return nil }
        var n = ids.filter { $0 != q }
        n.insert(q, at: min(max(0, luecke), n.count))
        return n
    }

    /// Gespeicherte `order[tag]` anpassen: `q` vor seinen neuen Nachfolger setzen (sonst hinter den letzten angezeigten Stopp).
    /// `order` kann Einträge enthalten, die nicht angezeigt werden (z. B. Unterkunft); deren Stelle bleibt.
    public static func einsetzen(order alt: [String], gezogen q: String, folge: [String]) -> [String]? {
        guard alt.contains(q), let k = folge.firstIndex(of: q) else { return nil }
        var n = alt.filter { $0 != q }
        if k + 1 < folge.count, let j = n.firstIndex(of: folge[k + 1]) {
            n.insert(q, at: j)
        } else if k > 0, let j = n.firstIndex(of: folge[k - 1]) {
            n.insert(q, at: j + 1)
        } else {
            n.append(q)
        }
        return n == alt ? nil : n
    }
}
