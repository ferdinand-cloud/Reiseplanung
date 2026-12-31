import Foundation

/// Navigation in der App (Web: src/teile/15-blatt-navigation.js, Ferdinand 14.12.2026 „Alles selbst wie in der Web-App“).
/// Wege kommen wie im Web von Valhalla (FOSSGIS, wie openstreetmap.org), Rückfall OSRM (routing.openstreetmap.de).
/// Apple-Wege (MKDirections) dürfen laut Apple-Lizenz nur auf einer Apple-Karte gezeigt werden – hier also nicht.
/// FOSSGIS: höchstens 1 Anfrage je Sekunde, nie mehrere gleichzeitig; vor dem Store-Start eigenen Server (wie Transitous).
public enum Navigation {
    public enum Art: String, Sendable, CaseIterable, Identifiable {
        case zuFuss = "walk", rad = "bike", auto = "car"
        public var id: String { rawValue }
        public var name: String {
            switch self { case .zuFuss: "Zu Fuß"; case .rad: "Rad"; case .auto: "Auto" }
        }
    }

    /// Art in der geteilten Ankunft: entlang einer Verbindung immer „mit Bus und Bahn“, nicht die zuletzt gewählte Wegart
    public static func geteilteArt(_ art: Art, verbindung: Bool) -> String { verbindung ? Wegart.oepnv.rawValue : art.rawValue }

    /// Wegoptionen (Web NAVOPTS, `rp-navopt`): zu Fuß ws/wh, Rad bq/bh
    public struct Optionen: Sendable, Equatable {
        public var treppenMeiden = false      // ws
        public var fussFlach = false          // wh
        public var ruhigeStrassen = false     // bq
        public var radFlach = false           // bh
        public init() {}
        public static let namen: [Art: [(String, String)]] = [
            .zuFuss: [("ws", "Treppen meiden"), ("wh", "Weniger Steigung")],
            .rad: [("bq", "Ruhige Straßen"), ("bh", "Weniger Steigung")]
        ]
        public func an(_ k: String) -> Bool {
            switch k { case "ws": treppenMeiden; case "wh": fussFlach; case "bq": ruhigeStrassen; case "bh": radFlach; default: false }
        }
        public mutating func setzen(_ k: String, _ v: Bool) {
            switch k { case "ws": treppenMeiden = v; case "wh": fussFlach = v; case "bq": ruhigeStrassen = v; case "bh": radFlach = v; default: break }
        }
    }

    public struct Schritt: Sendable, Equatable {
        public let lage: Lage
        public let text: String
        /// Pfeilrichtung in Grad (0 = geradeaus, 90 = rechts); nil bei Ankunft
        public let winkel: Double?
        public let start: Bool
        public let ankunft: Bool
        public let abbiegen: Bool
        /// Valhalla-Ansagen: vorab („In 200 Metern …“) und beim Abbiegen
        public let ansageVorab: String
        public let ansageJetzt: String
        public init(lage: Lage, text: String, winkel: Double?, start: Bool, ankunft: Bool, abbiegen: Bool, ansageVorab: String = "", ansageJetzt: String = "") {
            self.lage = lage; self.text = text; self.winkel = winkel; self.start = start; self.ankunft = ankunft
            self.abbiegen = abbiegen; self.ansageVorab = ansageVorab; self.ansageJetzt = ansageJetzt
        }
    }

    public struct Weg: Sendable, Equatable {
        public let punkte: [Lage]
        public let schritte: [Schritt]
        public let meter: Double
        public let sekunden: Double
        public init(punkte: [Lage], schritte: [Schritt], meter: Double, sekunden: Double) {
            self.punkte = punkte; self.schritte = schritte; self.meter = meter; self.sekunden = sekunden
        }
    }

    // MARK: Texte (Web navText)

    static let richtung: [String: String] = ["left": "links", "right": "rechts", "slight left": "leicht links", "slight right": "leicht rechts",
                                             "sharp left": "scharf links", "sharp right": "scharf rechts", "straight": "geradeaus", "uturn": "wenden"]
    static let winkel: [String: Double] = ["straight": 0, "slight right": 40, "right": 90, "sharp right": 135, "uturn": 180,
                                           "sharp left": -135, "left": -90, "slight left": -40]

    public static func text(typ: String, modifier: String? = nil, name: String = "", ausfahrt: Int? = nil) -> String {
        let md = modifier.flatMap { richtung[$0] } ?? ""
        let auf = name.isEmpty ? "" : " auf \(name)"
        switch typ {
        case "depart": return name.isEmpty ? "Losgehen" : "Los auf \(name)"
        case "arrive": return "Ziel erreicht"
        case "roundabout", "rotary": return "Im Kreisverkehr die \(ausfahrt ?? 1). Ausfahrt" + auf
        case "fork": return "An der Gabelung \(md.isEmpty ? "weiter" : md) halten" + auf
        case "end of road": return "Am Ende der Straße \(md.isEmpty ? "abbiegen" : md)" + (!md.isEmpty && md != "wenden" ? " abbiegen" : "") + auf
        default: break
        }
        if typ == "new name" || (typ == "continue" && (md.isEmpty || md == "geradeaus")) { return name.isEmpty ? "Geradeaus weiter" : "Weiter auf \(name)" }
        if md == "wenden" { return "Wenden" + auf }
        if md == "geradeaus" { return "Geradeaus" + auf }
        if md.isEmpty { return "Weiter" + auf }
        let gross: String = md.prefix(1).uppercased() + String(md.dropFirst())
        return gross + " abbiegen" + auf
    }

    // MARK: Valhalla

    public static let valhalla = "https://valhalla1.openstreetmap.de/"
    static let valRichtung: [Int: String] = [9: "slight right", 10: "right", 11: "sharp right", 12: "uturn", 13: "uturn", 14: "sharp left", 15: "left",
                                             16: "slight left", 18: "slight right", 19: "slight left", 20: "slight right", 21: "slight left",
                                             23: "slight right", 24: "slight left", 37: "slight right", 38: "slight left"]
    static let valText: [Int: String] = [28: "Auf die Fähre", 29: "Fähre verlassen", 39: "Aufzug nehmen", 40: "Treppe nehmen", 41: "Rolltreppe nehmen"]

    /// Anfrage wie Web navVal/valCost
    public static func valhallaAdresse(art: Art, punkte: [Lage], optionen: Optionen, alternativen: Int = 2, meiden: String = "") -> URL? {
        var kosten: [String: Any] = [:]
        let costing: String
        switch art {
        case .auto:
            costing = "auto"
            // Routenoptionen der Etappe (`legOpt.av`, Web navCosting)
            if meiden == "toll" { kosten["use_tolls"] = 0 }
            if meiden == "motorway" { kosten["use_highways"] = 0 }
        case .rad:
            costing = "bicycle"
            kosten["bicycle_type"] = "city"
            if optionen.ruhigeStrassen { kosten["use_roads"] = 0; kosten["use_living_streets"] = 1 }
            if optionen.radFlach { kosten["use_hills"] = 0 }
        case .zuFuss:
            costing = "pedestrian"
            if optionen.treppenMeiden { kosten["step_penalty"] = 600 }
            if optionen.fussFlach { kosten["use_hills"] = 0 }
        }
        let r6 = { (v: Double) in (v * 1_000_000).rounded() / 1_000_000 }
        var q: [String: Any] = [
            "costing": costing, "costing_options": [costing: kosten], "language": "de-DE", "units": "kilometers",
            "locations": punkte.enumerated().map { i, p in
                ["lat": r6(p.breite), "lon": r6(p.laenge), "type": i == 0 || i == punkte.count - 1 ? "break" : "through"] as [String: Any]
            }
        ]
        if alternativen > 0 && punkte.count == 2 { q["alternates"] = alternativen }
        guard let d = try? JSONSerialization.data(withJSONObject: q, options: [.sortedKeys]), let s = String(data: d, encoding: .utf8) else { return nil }
        var c = URLComponents(string: valhalla + "route")
        c?.queryItems = [URLQueryItem(name: "json", value: s)]
        return c?.url
    }

    /// Googles Linien-Kurzform mit 6 Nachkommastellen (Web valPoly)
    public static func polyline6(_ s: String) -> [Lage] {
        let b = Array(s.utf8)
        var i = 0, la = 0, lo = 0
        var aus: [Lage] = []
        while i < b.count {
            for k in 0..<2 {
                var sh = 0, res = 0, c = 0
                repeat {
                    guard i < b.count else { break }
                    c = Int(b[i]) - 63; i += 1
                    res |= (c & 31) << sh; sh += 5
                } while c >= 32
                let d = (res & 1) != 0 ? ~(res >> 1) : (res >> 1)
                if k == 0 { la += d } else { lo += d }
            }
            aus.append(Lage(breite: Double(la) / 1e6, laenge: Double(lo) / 1e6))
        }
        return aus
    }

    /// Antwort lesen: Hauptweg + Alternativen, höchstens 3 (Web valTrip)
    public static func valhallaLesen(_ daten: Data) -> [Weg] {
        guard let j = try? JSONSerialization.jsonObject(with: daten) as? [String: Any] else { return [] }
        var trips: [[String: Any]] = []
        if let t = j["trip"] as? [String: Any] { trips.append(t) }
        for a in j["alternates"] as? [[String: Any]] ?? [] { if let t = a["trip"] as? [String: Any] { trips.append(t) } }
        return Array(trips.map(trip).filter { $0.punkte.count > 1 && $0.sekunden > 0 }.prefix(3))
    }

    static func trip(_ t: [String: Any]) -> Weg {
        var punkte: [Lage] = []
        var schritte: [Schritt] = []
        for lg in t["legs"] as? [[String: Any]] ?? [] {
            let form = polyline6(lg["shape"] as? String ?? "")
            punkte.append(contentsOf: form)
            for m in lg["maneuvers"] as? [[String: Any]] ?? [] {
                let typ = (m["type"] as? NSNumber)?.intValue ?? 0
                let bi = (m["begin_shape_index"] as? NSNumber)?.intValue ?? -1
                guard bi >= 0, bi < form.count, typ != 27 else { continue }
                let start = (1...3).contains(typ), ankunft = (4...6).contains(typ)
                let name = (m["street_names"] as? [String])?.first ?? ""
                let md = valRichtung[typ]
                let tx: String
                if start { tx = text(typ: "depart", name: name) }
                else if ankunft { tx = "Ziel erreicht" }
                else if let v = valText[typ] { tx = v }
                else if typ == 26 { tx = text(typ: "roundabout", ausfahrt: (m["roundabout_exit_count"] as? NSNumber)?.intValue) }
                else if let md { tx = text(typ: "turn", modifier: md, name: name) }
                else { tx = text(typ: "new name", name: name) }
                schritte.append(Schritt(lage: form[bi], text: tx, winkel: ankunft ? nil : (start ? 0 : (md.flatMap { winkel[$0] } ?? 0)),
                                        start: start, ankunft: ankunft, abbiegen: !start && !ankunft && md != nil,
                                        ansageVorab: String((m["verbal_transition_alert_instruction"] as? String ?? "").prefix(200)),
                                        ansageJetzt: String((m["verbal_pre_transition_instruction"] as? String ?? "").prefix(300))))
            }
        }
        // mehrere Teilstücke: nur das letzte „Ziel erreicht“ zählt
        if let letzte = schritte.lastIndex(where: { $0.ankunft }) {
            schritte = schritte.enumerated().filter { !$0.element.ankunft || $0.offset == letzte }.map(\.element)
        }
        let sm = t["summary"] as? [String: Any] ?? [:]
        return Weg(punkte: punkte, schritte: schritte,
                   meter: ((sm["length"] as? NSNumber)?.doubleValue ?? 0) * 1000, sekunden: (sm["time"] as? NSNumber)?.doubleValue ?? 0)
    }

    // MARK: OSRM (Rückfall)

    public static func osrmAdresse(art: Art, punkte: [Lage], meiden: String = "") -> URL? {
        let basis = switch art {
        case .auto: "https://routing.openstreetmap.de/routed-car/"
        case .rad: "https://routing.openstreetmap.de/routed-bike/"
        case .zuFuss: "https://routing.openstreetmap.de/routed-foot/"
        }
        let pts = punkte.map { String(format: "%.6f,%.6f", $0.laenge, $0.breite) }.joined(separator: ";")
        return URL(string: basis + "route/v1/driving/" + pts + "?overview=full&geometries=geojson&steps=true&continue_straight=false"
                   + (art == .auto && !meiden.isEmpty ? "&exclude=\(meiden)" : ""))
    }

    public static func osrmLesen(_ daten: Data) -> Weg? {
        guard let j = try? JSONSerialization.jsonObject(with: daten) as? [String: Any],
              let rt = (j["routes"] as? [[String: Any]])?.first,
              let geo = (rt["geometry"] as? [String: Any])?["coordinates"] as? [[Double]] else { return nil }
        let punkte = geo.compactMap { $0.count >= 2 ? Lage(breite: $0[1], laenge: $0[0]) : nil }
        var schritte: [Schritt] = []
        for lg in rt["legs"] as? [[String: Any]] ?? [] {
            for st in lg["steps"] as? [[String: Any]] ?? [] {
                guard let m = st["maneuver"] as? [String: Any], let l = m["location"] as? [Double], l.count >= 2 else { continue }
                let typ = m["type"] as? String ?? "", md = m["modifier"] as? String
                let tx = text(typ: typ, modifier: md, name: st["name"] as? String ?? "", ausfahrt: (m["exit"] as? NSNumber)?.intValue)
                schritte.append(Schritt(lage: Lage(breite: l[1], laenge: l[0]), text: tx,
                                        winkel: typ == "arrive" ? nil : (typ == "depart" ? 0 : (md.flatMap { winkel[$0] } ?? 0)),
                                        start: typ == "depart", ankunft: typ == "arrive", abbiegen: typ != "depart" && typ != "arrive"))
            }
        }
        guard punkte.count > 1 else { return nil }
        return Weg(punkte: punkte, schritte: schritte, meter: (rt["distance"] as? NSNumber)?.doubleValue ?? 0,
                   sekunden: (rt["duration"] as? NSNumber)?.doubleValue ?? 0)
    }

    // MARK: Führung (Web navProgress/navAlong)

    public struct Fortschritt: Sendable, Equatable {
        /// Index des nächstgelegenen Wegpunkts
        public let index: Int
        /// Abstand vom Weg in Metern (Neuberechnung ab ~50 m)
        public let abseits: Double
        /// nächster Schritt (Abbiegen/Ankunft) nach der aktuellen Lage
        public let schritt: Int?
        public let meterBisSchritt: Double
        public let restMeter: Double
        public var angekommen: Bool { restMeter < 25 }
    }

    /// Lage auf dem Weg einordnen. `ab`: frühester Index (nie zurückspringen, außer weit abseits)
    public static func fortschritt(_ w: Weg, lage: Lage, ab: Int = 0) -> Fortschritt {
        let p = w.punkte
        guard p.count > 1 else { return Fortschritt(index: 0, abseits: 0, schritt: nil, meterBisSchritt: 0, restMeter: 0) }
        var best = max(0, min(ab, p.count - 1)), bestD = Double.infinity
        // nur ein Fenster nach vorn absuchen (schnell, keine Sprünge auf parallele Abschnitte)
        let bis = min(p.count - 1, best + 400)
        for i in best...bis {
            let d = lage.entfernung(p[i])
            if d < bestD { bestD = d; best = i }
        }
        if bestD > 80 {   // weit weg: ganzen Weg absuchen
            for i in p.indices { let d = lage.entfernung(p[i]); if d < bestD { bestD = d; best = i } }
        }
        var rest = lage.entfernung(p[min(best + 1, p.count - 1)])
        if best + 1 < p.count - 1 { for i in (best + 1)..<(p.count - 1) { rest += p[i].entfernung(p[i + 1]) } }
        if best == p.count - 1 { rest = bestD }
        // nächster Schritt: erster Schritt, dessen Lage auf dem Weg hinter `best` liegt
        var schritt: Int?
        var bisSchritt = 0.0
        for (si, s) in w.schritte.enumerated() where !s.start {
            guard let wi = naechsterIndex(p, s.lage, ab: best) else { continue }
            if wi > best || (wi == best && s.ankunft) {
                schritt = si
                bisSchritt = lage.entfernung(p[min(best + 1, p.count - 1)])
                if best + 1 < wi { for i in (best + 1)..<wi { bisSchritt += p[i].entfernung(p[i + 1]) } }
                break
            }
        }
        return Fortschritt(index: best, abseits: bestD, schritt: schritt, meterBisSchritt: bisSchritt, restMeter: rest)
    }

    /// Glättung (Web navSmFix): Lage auf den Weg ziehen, wenn sie nah daran liegt (≤ 25 m) – der Pfeil springt nicht neben die Straße
    public static func aufWeg(_ w: Weg, lage: Lage, index: Int, grenze: Double = 25) -> Lage {
        let p = w.punkte
        guard p.count > 1 else { return lage }
        var best = lage, bd = Double.infinity
        for i in max(0, index - 1)...min(p.count - 2, index) {
            let q = projektion(lage, p[i], p[i + 1])
            let d = q.entfernung(lage)
            if d < bd { bd = d; best = q }
        }
        return bd <= grenze ? best : lage
    }

    /// Fußpunkt auf der Strecke a–b (flach genähert, reicht für wenige hundert Meter)
    static func projektion(_ l: Lage, _ a: Lage, _ b: Lage) -> Lage {
        let k = cos(a.breite * .pi / 180)
        let bx = (b.laenge - a.laenge) * k, by = b.breite - a.breite
        let lx = (l.laenge - a.laenge) * k, ly = l.breite - a.breite
        let n = bx * bx + by * by
        guard n > 0 else { return a }
        let t = max(0, min(1, (lx * bx + ly * by) / n))
        return Lage(breite: a.breite + by * t, laenge: a.laenge + (b.laenge - a.laenge) * t)
    }

    static func naechsterIndex(_ p: [Lage], _ l: Lage, ab: Int) -> Int? {
        var b: Int?, bd = 15.0
        for i in max(0, ab)..<p.count { let d = p[i].entfernung(l); if d < bd { bd = d; b = i; if d < 0.5 { break } } }
        return b
    }

    // MARK: ÖPNV (Web navTransit: Führung entlang der Verbindung)

    /// Verbindung als führbarer Weg: Fußwege „Zu Fuß zu …“, Fahrten „Einsteigen …“ und „Aussteigen an …“, am Ende Ankunft
    public static func ausVerbindung(_ v: OEPNV.Verbindung) -> Weg {
        var punkte: [Lage] = []
        var schritte: [Schritt] = []
        for (i, a) in v.abschnitte.enumerated() {
            let form = a.verlauf.isEmpty ? [OEPNV.Punkt(breite: a.von.breite, laenge: a.von.laenge), OEPNV.Punkt(breite: a.nach.breite, laenge: a.nach.laenge)] : a.verlauf
            let start = Lage(breite: a.von.breite, laenge: a.von.laenge)
            if a.istFahrt {
                let gleis = a.von.gleis.map { " · Gleis \($0)" } ?? ""
                let richtung = a.richtung.isEmpty ? "" : " Richtung \(a.richtung)"
                let t = "Einsteigen: \(a.artName) \(a.linie)\(richtung) an \(a.von.name)\(gleis)"
                schritte.append(Schritt(lage: start, text: t, winkel: 0, start: i == 0, ankunft: false, abbiegen: i > 0, ansageJetzt: t))
                // Aussteigen am letzten Punkt der Fahrt (nicht am Ende der ganzen Verbindung, dort gilt die Ankunft)
                if i < v.abschnitte.count - 1 {
                    let t2 = "Aussteigen an \(a.nach.name)"
                    schritte.append(Schritt(lage: Lage(breite: a.nach.breite, laenge: a.nach.laenge), text: t2, winkel: 0, start: false,
                                            ankunft: false, abbiegen: true, ansageVorab: "Gleich aussteigen an \(a.nach.name)", ansageJetzt: t2))
                }
            } else {
                let ziel = i == v.abschnitte.count - 1 ? "zum Ziel" : "zu \(a.nach.name)"
                schritte.append(Schritt(lage: start, text: "Zu Fuß \(ziel)", winkel: 0, start: i == 0, ankunft: false, abbiegen: i > 0))
            }
            punkte.append(contentsOf: form.map { Lage(breite: $0.breite, laenge: $0.laenge) })
        }
        if let l = punkte.last { schritte.append(Schritt(lage: l, text: "Ziel erreicht", winkel: nil, start: false, ankunft: true, abbiegen: false)) }
        let meter = zip(punkte, punkte.dropFirst()).reduce(0.0) { $0 + $1.0.entfernung($1.1) }
        return Weg(punkte: punkte, schritte: schritte, meter: meter, sekunden: Double(v.dauer))
    }

    // MARK: Gemerktes am Weg (Web navNearFind)

    public struct AmWeg: Sendable, Equatable, Identifiable {
        public let id: String
        public let name: String
        public let lage: Lage
        public let abstand: Double
        public init(id: String, name: String, lage: Lage, abstand: Double) {
            self.id = id; self.name = name; self.lage = lage; self.abstand = abstand
        }
    }

    /// Gemerkte Orte nahe am Weg (zu Fuß 250 m, Rad 400 m, Auto 800 m), nächste zuerst, höchstens 6; nicht das Ziel selbst
    public static func amWeg(_ w: Weg, orte: [AmWeg], art: Art, ziel: Lage) -> [AmWeg] {
        let grenze: Double = art == .auto ? 800 : art == .rad ? 400 : 250
        let p = w.punkte
        guard !p.isEmpty else { return [] }
        let schritt = max(1, p.count / 400)
        var aus: [AmWeg] = []
        for o in orte where o.lage.entfernung(ziel) >= 40 {
            var bd = Double.infinity
            var i = 0
            while i < p.count { bd = min(bd, p[i].entfernung(o.lage)); i += schritt }
            if bd <= grenze { aus.append(AmWeg(id: o.id, name: o.name, lage: o.lage, abstand: bd)) }
        }
        return Array(aus.sorted { $0.abstand < $1.abstand }.prefix(6))
    }

    // MARK: Ansagen (Web navSay)

    /// „In 80 Metern“, „In 300 Metern“, „In 1,2 Kilometern“ (gerundet, wie man es spricht)
    public static func entfernungGesprochen(_ m: Double) -> String {
        if m >= 950 {
            let km = (m / 100).rounded() / 10
            return "In " + String(format: "%.1f", km).replacingOccurrences(of: ".", with: ",").replacingOccurrences(of: ",0", with: "") + " Kilometern"
        }
        let r = m < 100 ? max(10, Int((m / 10).rounded()) * 10) : Int((m / 50).rounded()) * 50
        return "In \(r) Metern"
    }

    /// Je Schritt zwei Hinweise: Vorankündigung (zu Fuß 80 m, Rad 150 m, Auto 300 m) und „Jetzt“ an der Stelle.
    /// `gesagt`: 0 = noch nichts, 1 = Vorankündigung, 2 = Jetzt. Liefert neue Stufe und Text oder nil.
    public static func ansage(_ s: Schritt, meterBis dn: Double, art: Art, gesagt: Int) -> (stufe: Int, text: String)? {
        guard !s.ankunft else { return nil }
        let fern: Double = art == .auto ? 300 : art == .rad ? 150 : 80
        let nah: Double = art == .auto ? 40 : art == .rad ? 25 : 15
        let klein = s.text.prefix(1).lowercased() + String(s.text.dropFirst())
        if dn <= nah {
            guard gesagt < 2 else { return nil }
            return (2, s.ansageJetzt.isEmpty ? "Jetzt " + klein : s.ansageJetzt)
        }
        if dn <= fern && gesagt == 0 {
            var vp = s.ansageVorab
            if vp.hasSuffix(".") { vp.removeLast() }
            let t = vp.isEmpty ? klein : vp.prefix(1).lowercased() + String(vp.dropFirst())
            return (1, entfernungGesprochen(dn) + " " + t)
        }
        return nil
    }

    // MARK: Anzeige

    /// „12 Min.“ · „1 Std. 5 Min.“
    public static func dauer(_ s: Double) -> String {
        let m = max(1, Int((s / 60).rounded()))
        if m < 60 { return "\(m) Min." }
        return m % 60 == 0 ? "\(m / 60) Std." : "\(m / 60) Std. \(m % 60) Min."
    }

    /// „850 m“ · „2,4 km“ · „12 km“
    public static func strecke(_ m: Double, meilen: Bool = Einheiten.meilen) -> String {
        if meilen { return Einheiten.meilenText(m) }   // Einstellung „Entfernungen“ (Fotos/Profil-Thread)
        if m < 1000 { return "\(max(10, Int((m / 10).rounded()) * 10)) m" }
        if m < 10_000 { return String(format: "%.1f km", m / 1000).replacingOccurrences(of: ".", with: ",") }
        return "\(Int((m / 1000).rounded())) km"
    }
}
