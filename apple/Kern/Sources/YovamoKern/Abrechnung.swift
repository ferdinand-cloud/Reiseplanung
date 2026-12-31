import Foundation

/// Abrechnung je Reise (Ferdinand 19.12.2026, Entwurf A „Ruhige Inseln“), Rechnen 1:1 wie die Web-App (`09p-abrechnung.js`:
/// `kstShares`, `kstBal`, `kstSettle`, `kstParse`) und docs/DATENMODELL.md › „Abrechnung rechnen (Web und iPhone gleich)“.
/// Daten: `trips/{reise}/kosten/{id}` (Ausgabe `art:'a'`, Zahlung `art:'z'`) und `kosten/_cfg`. Die App bewegt kein Geld.
public enum Abrechnung {
    /// Aufteilung: gleich, feste Beträge, Prozent, Anteile (Feld `m`)
    public enum Art: String, CaseIterable, Sendable {
        case gleich = "g", betraege = "b", prozent = "p", anteile = "a"
        public var titel: String {
            switch self {
            case .gleich: "Gleich"
            case .betraege: "Beträge"
            case .prozent: "Prozent"
            case .anteile: "Anteile"
            }
        }
    }

    /// Währungen zur Auswahl (wie `KSTW`)
    public static let waehrungen = ["EUR", "USD", "GBP", "CHF", "DKK", "SEK", "NOK", "PLN", "CZK", "HUF", "JPY", "THB",
                                    "AUD", "CAD", "TRY", "MXN", "ISK"]
    static let symbole = ["EUR": "€", "USD": "$", "GBP": "£", "JPY": "¥", "CHF": "CHF", "THB": "฿", "TRY": "₺"]
    public static func symbol(_ w: String) -> String { symbole[w] ?? w }

    /// Kategorien (wie `KSTCAT`) mit SF Symbol (immer grau)
    public static let kategorien: [(id: String, titel: String, symbol: String)] = [
        ("essen", "Essen & Trinken", "fork.knife"), ("hotel", "Unterkunft", "bed.double"),
        ("fahrt", "Fahrt & Transport", "tram"), ("kultur", "Eintritt & Kultur", "building.columns"),
        ("shop", "Einkauf", "bag"), ("erlebnis", "Erlebnis", "sparkles"), ("sonst", "Sonstiges", "ellipsis")
    ]
    public static func kategorieSymbol(_ id: String?) -> String {
        kategorien.first { $0.id == id }?.symbol ?? "doc.text"
    }

    // MARK: Geld als Text

    /// „1.234,50 €“, negativ mit „−“; Yen ohne Nachkommastellen (wie `kstMoney`)
    public static func geld(_ cent: Int, _ w: String) -> String {
        "\(cent < 0 ? "−" : "")\(zahl(abs(cent), w))\u{00a0}\(symbol(w))"
    }

    /// nur die Zahl: „1.234,50“
    public static func zahl(_ cent: Int, _ w: String) -> String {
        let nk = w == "JPY" ? 0 : 2
        let f = NumberFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.numberStyle = .decimal
        f.minimumFractionDigits = nk
        f.maximumFractionDigits = nk
        return f.string(from: NSNumber(value: Double(cent) / 100)) ?? "\(Double(cent) / 100)"
    }

    /// Eingabe im Feld: Beträge ohne Tausenderpunkt („30,00“), Prozent („33,33“), Anteile („1,5“) – wie `kstVOut`
    public static func eingabeText(_ art: Art, _ v: Double) -> String {
        switch art {
        case .betraege, .gleich:
            return zahl(Int(sicher: v.rounded()), "EUR").replacingOccurrences(of: ".", with: "")
        case .prozent:
            return kurz(v / 100)
        case .anteile:
            return kurz(v)
        }
    }

    static func kurz(_ x: Double) -> String {
        var s = String(format: "%.2f", x)
        while s.contains(".") && (s.hasSuffix("0") || s.hasSuffix(".")) { s.removeLast() }
        return s.replacingOccurrences(of: ".", with: ",")
    }

    // MARK: Eingaben lesen

    /// Betragsfeld: „12+8,50“, „1.234,5“, „84“ → Cent; nil bei Unsinn (wie `kstParse`)
    public static func betragLesen(_ text: String) -> Int? {
        var s = text.filter { !$0.isWhitespace }
        s.removeAll { "€$£¥".contains($0) }
        guard !s.isEmpty else { return nil }
        // an + und - teilen, Vorzeichen bleibt am Teil
        var teile: [String] = []
        var cur = ""
        for c in s {
            if (c == "+" || c == "-") && !cur.isEmpty { teile.append(cur); cur = "" }
            cur.append(c)
        }
        teile.append(cur)
        var summe = 0.0
        for var p in teile {
            var vz = 1.0
            if p.hasPrefix("+") { p.removeFirst() } else if p.hasPrefix("-") { vz = -1; p.removeFirst() }
            if p.contains(",") {
                p = p.replacingOccurrences(of: ".", with: "")
                if let r = p.range(of: ",") { p.replaceSubrange(r, with: ".") }
            } else if p.wholeMatch(of: /\d{1,3}(\.\d{3})+/) != nil {
                p = p.replacingOccurrences(of: ".", with: "")
            }
            guard p.wholeMatch(of: /\d*\.?\d+/) != nil || p.wholeMatch(of: /\d+\./) != nil, let x = Double(p.hasSuffix(".") ? p + "0" : p)
            else { return nil }
            summe += vz * x
        }
        return Int(sicher: (summe * 100).rounded(.toNearestOrAwayFromZero))
    }

    /// Zahl mit Komma oder Punkt („0,92“) – wie `kstNum`
    /// PayPal.me-Name aus dem Feld, auch wenn die ganze Adresse eingefügt wurde (wie Web `kstPP`)
    public static func paypalName(_ text: String) -> String {
        var t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let r = t.range(of: "paypal.me/", options: [.caseInsensitive, .backwards]) { t = String(t[r.upperBound...]) }
        t = String(t.prefix { $0 != "/" && $0 != "?" })
        return String(t.filter { $0.isASCII && ($0.isLetter || $0.isNumber || "._-".contains($0)) }.prefix(60))
    }

    public static func zahlLesen(_ text: String) -> Double? {
        let s = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard !s.isEmpty, let x = Double(s), x.isFinite else { return nil }
        return x
    }

    /// Eingabe je Person in der Einheit der Art: Beträge Cent, Prozent ×100, Anteile Zahl (wie `kstVIn`)
    public static func wertLesen(_ art: Art, _ text: String) -> Double? {
        if art == .betraege { return betragLesen(text).map(Double.init) }
        guard let n = zahlLesen(text), n >= 0 else { return nil }
        return art == .prozent ? (n * 100).rounded(.toNearestOrAwayFromZero) : n
    }

    // MARK: Aufteilen

    public struct Ergebnis: Equatable, Sendable {
        /// Anteile je Person in Cent der Ausgabewährung (ohne Nullen)
        public var anteile: [String: Int]
        /// noch nicht verteilt (> 0) bzw. zu viel (< 0)
        public var offen: Int
    }

    /// Reihenfolge für den Cent-Rest: Zahler zuerst, dann nach Name (wie `kstOrder`)
    public static func reihenfolge(_ teile: [String], zahler: String, name: (String) -> String) -> [String] {
        let de = Locale(identifier: "de")
        return teile.enumerated().sorted { a, b in
            if a.element == zahler { return b.element != zahler ? true : a.offset < b.offset }
            if b.element == zahler { return false }
            let c = name(a.element).compare(name(b.element), options: [], range: nil, locale: de)
            return c == .orderedSame ? a.offset < b.offset : c == .orderedAscending
        }.map(\.element)
    }

    private static func gleichVerteilen(_ rest: Int, _ ps: [String], _ s: inout [String: Int]) {
        guard !ps.isEmpty else { return }
        let n = ps.count
        let basis = Int(sicher: (Double(rest) / Double(n)).rounded(.down))
        let r = rest - basis * n
        for (i, p) in ps.enumerated() { s[p, default: 0] += basis + (i < r ? 1 : 0) }
    }

    /// `betrag` Cent, `teilnehmer`, Art, `werte` der fixierten Personen → Anteile und offener Rest (wie `kstShares`)
    public static func aufteilen(betrag b: Int, teilnehmer: [String], art: Art, werte v: [String: Double], zahler: String,
                                 name: (String) -> String) -> Ergebnis {
        var s: [String: Int] = [:]
        let ps = reihenfolge(teilnehmer, zahler: zahler, name: name)
        guard !ps.isEmpty, b > 0 else { return Ergebnis(anteile: s, offen: b) }
        switch art {
        case .gleich:
            gleichVerteilen(b, ps, &s)
            return Ergebnis(anteile: s, offen: 0)
        case .anteile:
            var w: [String: Double] = [:]
            var tot = 0.0
            for p in ps { let x = v[p].flatMap { $0 >= 0 ? $0 : nil } ?? 1; w[p] = x; tot += x }
            guard tot > 0 else { return Ergebnis(anteile: s, offen: b) }
            var used = 0
            for p in ps { let c = Int(sicher: (Double(b) * w[p]! / tot).rounded(.down)); s[p] = c; used += c }
            var r = b - used
            let wp = ps.filter { w[$0]! > 0 }
            var i = 0
            while r > 0 && !wp.isEmpty { s[wp[i % wp.count], default: 0] += 1; i += 1; r -= 1 }
            s = s.filter { $0.value != 0 }
            return Ergebnis(anteile: s, offen: 0)
        case .betraege, .prozent:
            var fx: [String] = [], fr: [String] = []
            for p in ps { if let x = v[p], x.isFinite { fx.append(p) } else { fr.append(p) } }
            var summe = 0
            for p in fx {
                let c = art == .prozent ? Int(sicher: (Double(b) * v[p]! / 10000).rounded(.toNearestOrAwayFromZero))
                                        : Int(sicher: v[p]!.rounded(.toNearestOrAwayFromZero))
                s[p] = c; summe += c
            }
            var rest = b - summe
            if !fr.isEmpty && rest >= 0 {
                gleichVerteilen(rest, fr, &s); rest = 0
            } else if fr.isEmpty && art == .prozent && fx.reduce(0, { $0 + v[$1]! }) == 10000 && rest != 0 {
                let st = rest > 0 ? 1 : -1
                var j = 0
                while rest != 0 { s[fx[j % fx.count], default: 0] += st; rest -= st; j += 1 }
            }
            s = s.filter { $0.value != 0 }
            return Ergebnis(anteile: s, offen: rest)
        }
    }

    // MARK: Daten

    /// Eintrag aus `kosten/{id}`: Ausgabe (`art:'a'`) oder Zahlung (`art:'z'`)
    public struct Eintrag: Equatable, Sendable, Identifiable {
        public var id: String
        public var zahlung: Bool
        public var titel: String
        public var betrag: Int
        public var waehrung: String
        public var zahler: String
        /// Zahlung: an wen
        public var an: String
        public var anteile: [String: Int]
        public var art: Art
        public var werte: [String: Double]
        /// Datum in ms (Firestore-Regeln verlangen int)
        public var datum: Int
        public var tag: Int
        public var kategorie: String
        public var belege: [String]
        public var von: String
        public var angelegt: Int

        public init(id: String, zahlung: Bool = false, titel: String = "", betrag: Int = 0, waehrung: String = "EUR", zahler: String = "",
                    an: String = "", anteile: [String: Int] = [:], art: Art = .gleich, werte: [String: Double] = [:], datum: Int = 0,
                    tag: Int = 0, kategorie: String = "", belege: [String] = [], von: String = "", angelegt: Int = 0) {
            self.id = id; self.zahlung = zahlung; self.titel = titel; self.betrag = betrag; self.waehrung = waehrung
            self.zahler = zahler; self.an = an; self.anteile = anteile; self.art = art; self.werte = werte; self.datum = datum
            self.tag = tag; self.kategorie = kategorie; self.belege = belege; self.von = von; self.angelegt = angelegt
        }

        /// aus Firestore-Feldern; nil, wenn kein gültiger Eintrag
        public init?(id: String, felder d: [String: Any]) {
            guard id != "_cfg", let a = d["art"] as? String, a == "a" || a == "z" else { return nil }
            func zahlWert(_ x: Any?) -> Double? { (x as? NSNumber)?.doubleValue }
            self.id = id
            zahlung = a == "z"
            titel = d["t"] as? String ?? ""
            betrag = (d["b"] as? NSNumber)?.intValue ?? 0
            waehrung = d["w"] as? String ?? "EUR"
            zahler = d["p"] as? String ?? ""
            an = d["an"] as? String ?? ""
            var s: [String: Int] = [:]
            for (k, x) in d["s"] as? [String: Any] ?? [:] { if let c = (x as? NSNumber)?.intValue { s[k] = c } }
            anteile = s
            art = Art(rawValue: d["m"] as? String ?? "g") ?? .gleich
            var w: [String: Double] = [:]
            for (k, x) in d["v"] as? [String: Any] ?? [:] { if let c = zahlWert(x) { w[k] = c } }
            werte = w
            datum = (d["d"] as? NSNumber)?.intValue ?? 0
            tag = (d["tag"] as? NSNumber)?.intValue ?? 0
            kategorie = d["cat"] as? String ?? ""
            belege = d["bel"] as? [String] ?? []
            von = d["cr"] as? String ?? ""
            angelegt = (d["at"] as? NSNumber)?.intValue ?? 0
        }

        /// Firestore-Felder einer Ausgabe (wie `kstEdSave`; nur erlaubte Schlüssel der Regeln (26))
        public func felder(ich: String, geaendert: Int?) -> [String: Any] {
            if zahlung {
                return ["art": "z", "b": betrag, "w": waehrung, "p": zahler, "an": an, "d": datum, "cr": von, "at": angelegt]
            }
            var d: [String: Any] = ["art": "a", "t": String(titel.prefix(120)), "b": betrag, "w": waehrung, "p": zahler,
                                    "s": anteile, "m": art.rawValue, "d": datum, "cr": von, "at": angelegt]
            // ganze Zahlen als int speichern (wie die Web-App), sonst Kommazahl
            if art != .gleich && !werte.isEmpty {
                d["v"] = werte.mapValues { x -> Any in x == x.rounded() && abs(x) < 1e12 ? Int(x) : x }
            }
            if tag > 0 { d["tag"] = tag }
            if !kategorie.isEmpty { d["cat"] = kategorie }
            if !belege.isEmpty { d["bel"] = Array(belege.prefix(5)) }
            if let geaendert { d["ed"] = geaendert; d["edBy"] = ich }
            return d
        }
    }

    /// `kosten/_cfg`
    public struct Konfig: Equatable, Sendable {
        public var waehrung = "EUR"
        public var kurse: [String: Double] = [:]
        /// Gäste ohne Konto: id → Name
        public var gaeste: [String: String] = [:]
        /// Gäste, die später mit einem Konto verknüpft wurden: id → uid
        public var gaesteKonto: [String: String] = [:]
        public var paypal: [String: String] = [:]
        public var zu = false
        public var zuVon = ""
        public var zuAm: Int = 0

        public init() {}

        public init(felder d: [String: Any]) {
            waehrung = d["kw"] as? String ?? "EUR"
            for (k, x) in d["ku"] as? [String: Any] ?? [:] { if let r = (x as? NSNumber)?.doubleValue, r > 0 { kurse[k] = r } }
            for (k, x) in d["g"] as? [String: Any] ?? [:] {
                let g = x as? [String: Any] ?? [:]
                gaeste[k] = g["n"] as? String ?? "Gast"
                if let u = g["u"] as? String, !u.isEmpty { gaesteKonto[k] = u }
            }
            paypal = d["pp"] as? [String: String] ?? [:]
            zu = d["zu"] as? Bool == true
            zuVon = d["zuBy"] as? String ?? ""
            zuAm = (d["zuAt"] as? NSNumber)?.intValue ?? 0
        }

        /// Nur das Geänderte gegenüber `alt`, für `setData(merge: true)` (Web `kstCfgPatch`, 31.12.2026): Kurs, Gast und PayPal-Name,
        /// die zwei Personen gleichzeitig eintragen, bleiben so beide. `weg` = Löschmarke von Firestore.
        public func aenderungen(gegen alt: Konfig, weg: Any) -> [String: Any] {
            var d: [String: Any] = [:]
            if waehrung != alt.waehrung { d["kw"] = waehrung }
            func teil<W: Equatable>(_ feld: String, _ neu: [String: W], _ vorher: [String: W], _ wert: (W) -> Any) {
                var m: [String: Any] = [:]
                for (k, v) in neu where vorher[k] != v { m[k] = wert(v) }
                for k in vorher.keys where neu[k] == nil { m[k] = weg }
                if !m.isEmpty { d[feld] = m }
            }
            teil("ku", kurse, alt.kurse) { $0 }
            teil("pp", paypal, alt.paypal) { $0 }
            func mitKonto(_ k: Konfig) -> [String: [String]] {
                Dictionary(uniqueKeysWithValues: k.gaeste.map { ($0.key, [$0.value, k.gaesteKonto[$0.key] ?? ""]) })
            }
            teil("g", mitKonto(self), mitKonto(alt)) { x in x[1].isEmpty ? ["n": x[0]] : ["n": x[0], "u": x[1]] }
            if zu != alt.zu { d["zu"] = zu ? true : weg }
            if zuVon != alt.zuVon { d["zuBy"] = zuVon.isEmpty ? weg : zuVon }
            if zuAm != alt.zuAm { d["zuAt"] = zuAm > 0 ? zuAm : weg }
            return d
        }

        /// sechs gültige Stellen (Web `toPrecision(6)`)
        private func sechsStellen(_ x: Double) -> Double {
            guard x > 0, x.isFinite else { return x }
            let f = pow(10, 5 - floor(log10(x)))
            return (x * f).rounded() / f
        }

        /// Reisewährung wechseln: Kurse gelten je Reisewährung. Bekannter Kurs → umrechnen, sonst neu erfragen (leer)
        public mutating func waehrungWechseln(auf neu: String) {
            guard neu != waehrung else { return }
            let alt = waehrung, um = kurse[neu] ?? 0
            var k: [String: Double] = [:]
            if um > 0 {
                for (w, r) in kurse where w != neu { k[w] = sechsStellen(r / um) }
                k[alt] = sechsStellen(1 / um)
            }
            kurse = k
            waehrung = neu
        }

        /// Firestore-Felder (nur erlaubte Schlüssel kw, ku, g, pp, zu, zuBy, zuAt)
        public var felder: [String: Any] {
            var d: [String: Any] = ["kw": waehrung]
            if !kurse.isEmpty { d["ku"] = kurse }
            if !gaeste.isEmpty {
                var g: [String: Any] = [:]
                for (k, n) in gaeste {
                    var x: [String: Any] = ["n": n]
                    if let u = gaesteKonto[k] { x["u"] = u }
                    g[k] = x
                }
                d["g"] = g
            }
            if !paypal.isEmpty { d["pp"] = paypal }
            if zu { d["zu"] = true }
            if !zuVon.isEmpty { d["zuBy"] = zuVon }
            if zuAm > 0 { d["zuAt"] = zuAm }
            return d
        }

        /// Kurs zur Reisewährung (1 = gleich, 0 = fehlt) – wie `kstRate`
        public func kurs(_ w: String) -> Double {
            if w == waehrung { return 1 }
            return kurse[w] ?? 0
        }
    }

    // MARK: Salden

    public struct Stand: Equatable, Sendable {
        /// Cent der Reisewährung: + bekommt, − schuldet; Reihenfolge wie `personen`
        public var salden: [(person: String, cent: Int)]
        public var gesamt: Int
        public var meins: Int
        public func saldo(_ p: String) -> Int { salden.first { $0.person == p }?.cent ?? 0 }
        public static func == (a: Stand, b: Stand) -> Bool {
            a.gesamt == b.gesamt && a.meins == b.meins && a.salden.map(\.person) == b.salden.map(\.person) && a.salden.map(\.cent) == b.salden.map(\.cent)
        }
    }

    /// Salden in Cent der Reisewährung (wie `kstBal`); Einträge ohne Kurs zählen nicht
    public static func stand(_ eintraege: [Eintrag], personen: [String], konfig: Konfig, ich: String) -> Stand {
        var reihe = personen
        var b: [String: Int] = [:]
        for p in personen { b[p] = 0 }
        func add(_ p: String, _ c: Int) {
            if b[p] == nil { reihe.append(p) }
            b[p, default: 0] += c
        }
        var gesamt = 0, meins = 0
        for e in eintraege {
            let r = konfig.kurs(e.waehrung)
            guard r > 0 else { continue }
            if e.zahlung {
                let c = Int(sicher: (Double(e.betrag) * r).rounded(.toNearestOrAwayFromZero))
                add(e.zahler, c); add(e.an, -c)
                continue
            }
            var summe = 0
            for p in e.anteile.keys.sorted() {
                let c = Int(sicher: (Double(e.anteile[p]!) * r).rounded(.toNearestOrAwayFromZero))
                add(p, -c); summe += c
                if p == ich { meins += c }
            }
            add(e.zahler, summe)
            gesamt += summe
        }
        return Stand(salden: reihe.map { ($0, b[$0] ?? 0) }, gesamt: gesamt, meins: meins)
    }

    public struct Ueberweisung: Equatable, Sendable {
        public var von: String
        public var an: String
        public var cent: Int
        public init(von: String, an: String, cent: Int) { self.von = von; self.an = an; self.cent = cent }
        /// Wer wem wie viel – bleibt gleich, wenn sich nur die Reihenfolge der Liste ändert
        public var kennung: String { "\(von)>\(an)>\(cent)" }
    }

    /// Wer zahlt wem: größter Schuldner an größten Gläubiger (wie `kstSettle`, stabile Reihenfolge bei Gleichstand)
    public static func begleichen(_ stand: Stand) -> [Ueberweisung] {
        var d: [(String, Int)] = [], c: [(String, Int)] = []
        for (p, x) in stand.salden {
            if x < 0 { d.append((p, -x)) } else if x > 0 { c.append((p, x)) }
        }
        var out: [Ueberweisung] = []
        func sortieren(_ a: inout [(String, Int)]) {
            a = a.enumerated().sorted { $0.element.1 != $1.element.1 ? $0.element.1 > $1.element.1 : $0.offset < $1.offset }.map(\.element)
        }
        var n = 0
        while n < 200 && !d.isEmpty && !c.isEmpty {
            sortieren(&d); sortieren(&c)
            let x = min(d[0].1, c[0].1)
            out.append(Ueberweisung(von: d[0].0, an: c[0].0, cent: x))
            d[0].1 -= x; c[0].1 -= x
            if d[0].1 == 0 { d.removeFirst() }
            if c[0].1 == 0 { c.removeFirst() }
            n += 1
        }
        return out
    }

    /// Währungen ohne Kurs (Hinweis „Kurs fehlt“)
    public static func fehlendeKurse(_ eintraege: [Eintrag], konfig: Konfig) -> [String] {
        Array(Set(eintraege.filter { konfig.kurs($0.waehrung) == 0 }.map(\.waehrung))).sorted()
    }

    /// PayPal.me-Link (wie Web: `https://www.paypal.me/{name}/{betrag}EUR`)
    public static func paypalLink(name: String, cent: Int, waehrung: String) -> URL? {
        let n = name.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? name
        return URL(string: "https://www.paypal.me/\(n)/\(String(format: "%.2f", Double(cent) / 100))\(waehrung)")
    }

    /// Reisetag eines Datums (1 …), 0 außerhalb der Reise (wie `kstTagOf`); `start`/`ende` „JJJJ-MM-TT“
    public static func reisetag(_ datum: Date, start: String, ende: String, kalender: Calendar = .current) -> Int {
        let k = kalender.dateComponents([.year, .month, .day], from: datum)
        guard let y = k.year, let m = k.month, let t = k.day else { return 0 }
        let key = String(format: "%04d-%02d-%02d", y, m, t)
        guard start.count == 10, key >= start, ende.isEmpty || key <= ende else { return 0 }
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let f = { (s: String) -> Date? in
            let p = s.split(separator: "-").compactMap { Int($0) }
            guard p.count == 3 else { return nil }
            return utc.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
        }
        guard let a = f(start), let b = f(key) else { return 0 }
        return Int(sicher: (b.timeIntervalSince(a) / 86400).rounded()) + 1
    }

    /// jetzt in ms als Ganzzahl (Firestore-Regeln: `d`/`at` sind int)
    public static func jetztMs() -> Int { Int(Date().timeIntervalSince1970 * 1000) }

    /// Datum eines Tages (12 Uhr Ortszeit) in ms, wie `kstToday`
    public static func mittagMs(_ datum: Date, kalender: Calendar = .current) -> Int {
        let k = kalender.dateComponents([.year, .month, .day], from: datum)
        let m = kalender.date(from: DateComponents(year: k.year, month: k.month, day: k.day, hour: 12)) ?? datum
        return Int(m.timeIntervalSince1970 * 1000)
    }

    /// neue Dokument-ID (wie `kstNewId`)
    public static func neueId() -> String {
        let z = String(Int(Date().timeIntervalSince1970 * 1000), radix: 36)
        let r = String((0..<5).map { _ in "abcdefghijklmnopqrstuvwxyz0123456789".randomElement()! })
        return "k" + z + r
    }
}
