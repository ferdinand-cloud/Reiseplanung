import UIKit
import MapLibre
import YovamoKern

/// Alle Punkte der Reise als Kartenbilder auf der Grafikkarte – wie Web `mkSet` (Ebenen `mk`, `mk-lbl`, `mk-lbl-sel`):
/// Stopps, Gemerktes, weitere Orte, Unterkünfte, Sammelkreise (`clPlan`) und weit draußen je Ziel ein Fotokreis (`farDraw`).
/// Gebündelt wird beim Zoomen erst bei deutlichem Maßstabssprung oder wenn die Karte ruht, mit Übergang (Zusammen-/Auseinanderfahren); beim Verschieben nie. Ferdinand 18.12.2026.
@MainActor
final class KartenPunkteEbene {
    enum Id {
        static let quelle = "yv-mk-q"
        static let punkte = "yv-mk"
        static let namen = "yv-mk-lbl"
        static let namenGewaehlt = "yv-mk-lbl-sel"
    }

    /// Was ein Tipp getroffen hat
    enum Treffer {
        case ort(String)
        case sammel([String])
        case reise(KartenBuendel.ReiseKreis)
    }

    private var inhalt = KartenInhalt()
    private var schluessel = ""
    /// Bilder im Stil (Name → Bild), auch für das Intro
    private(set) var bilder: [String: UIImage] = [:]
    private var fotos: [String: UIImage] = [:]
    private var fotoLaedt: Set<String> = []
    private var reiseKreise: [KartenBuendel.ReiseKreis] = []
    private(set) var weit = false
    /// gezeichnete Punkte (Lage, Bild) – für das Intro
    private(set) var gezeichnet: [(lage: CLLocationCoordinate2D, bild: String)] = []
    var weitGeaendert: (Bool) -> Void = { _ in }

    /// Effekte aus in Vorschau und Oberflächentests (Web: in den Klicktests aus) und bei „Bewegung reduzieren“
    static var effekte: Bool {
        !ProcessInfo.processInfo.arguments.contains("-vorschau") && !UIAccessibility.isReduceMotionEnabled
    }

    // MARK: Ebenen

    func anlegen(_ stil: MLNStyle) {
        bilder = [:]
        schluessel = ""
        uebergangAus()
        letzte = []
        let q = MLNShapeSource(identifier: Id.quelle, shape: nil, options: nil)
        stil.addSource(q)
        func ebene(_ id: String, art: [String]) -> MLNSymbolStyleLayer {
            let l = MLNSymbolStyleLayer(identifier: id, source: q)
            l.predicate = NSPredicate(format: "t IN %@", art)
            l.iconImageName = NSExpression(forKeyPath: "i")
            l.symbolSortKey = NSExpression(forKeyPath: "z")
            l.iconRotationAlignment = NSExpression(forConstantValue: "viewport")
            l.iconPitchAlignment = NSExpression(forConstantValue: "viewport")
            // Deckkraft je Bild (Übergang beim Umgruppieren)
            l.iconOpacity = NSExpression(forKeyPath: "a")
            return l
        }
        // Beschriftungen weichen einander aus, die gewählte steht immer (Web mk-lbl / mk-lbl-sel)
        let n = ebene(Id.namen, art: ["l"])
        n.iconAnchor = NSExpression(forConstantValue: "left")
        n.iconOffset = NSExpression(forKeyPath: "o")
        n.iconAllowsOverlap = NSExpression(forConstantValue: false)
        n.iconPadding = NSExpression(forConstantValue: 1)
        stil.addLayer(n)
        let ns = ebene(Id.namenGewaehlt, art: ["ls"])
        ns.iconAnchor = NSExpression(forConstantValue: "left")
        ns.iconOffset = NSExpression(forKeyPath: "o")
        ns.iconAllowsOverlap = NSExpression(forConstantValue: true)
        stil.addLayer(ns)
        // Punkte über den Beschriftungen, immer alle sichtbar
        let p = ebene(Id.punkte, art: ["m"])
        p.iconAllowsOverlap = NSExpression(forConstantValue: true)
        p.iconIgnoresPlacement = NSExpression(forConstantValue: true)
        stil.addLayer(p)
    }

    /// Neuer Inhalt (nur bei Änderung)
    func setzen(_ i: KartenInhalt, _ m: MLNMapView) {
        inhalt = i
        zeichnen(m, immer: true)
    }

    /// Kamera bewegt: neu bündeln, wenn sich Maßstab oder Drehung geändert haben (Verschieben allein nicht).
    /// Während der Finger zoomt (`ruhend` false) erst ab einem deutlichen Maßstabssprung, sonst wenn die Karte ruht –
    /// so springen die Kreise nicht bei jedem Bild (Ferdinand 18.12.: „sehr hektisch“).
    func kamera(_ m: MLNMapView, ruhend: Bool) {
        zeichnen(m, immer: false, ruhend: ruhend)
    }

    // MARK: Zeichnen

    private func zeichnen(_ m: MLNMapView, immer: Bool, ruhend: Bool = true) {
        guard let stil = m.style, let q = stil.source(withIdentifier: Id.quelle) as? MLNShapeSource, m.bounds.width > 10 else { return }
        let z = m.zoomLevel
        // Stufen mit Abstand an den Grenzen: knapp an einer Grenze springt nichts hin und her
        let w = inhalt.buendeln && !inhalt.keinWeit && (inhalt.weltAn || KartenBuendel.weit(zoom: z, vorher: weit))
        let mpp = KartenBuendel.meterProPunkt(zoom: z, breite: m.centerCoordinate.latitude)
        let nahVorher: KartenBuendel.Stufe? = nahJetzt.map { $0 ? .nah : .stadtteile }
        let nah = KartenBuendel.stufe(meterProPunkt: mpp, vorher: nahVorher) == .nah
        let stufe: KartenBuendel.Stufe = inhalt.buendeln ? KartenBuendel.stufe(meterProPunkt: mpp, vorher: stufeJetzt) : .nah
        let gebuendelt = w || stufe != .nah
        let k = "\(w)|\(stufe.rawValue)|\(nah)"
        if !immer {
            if k == schluessel {
                // nah ohne Bündeln: Bild hängt nicht vom Maßstab ab
                guard gebuendelt else { return }
                let faktor = max(mpp / planMpp, planMpp / mpp)
                let gedreht = abs(m.direction - planRichtung) > 1 || abs(m.camera.pitch - planNeigung) > 1
                if ruhend { guard faktor > 1.01 || gedreht else { return } }
                else { guard faktor > KartenBuendel.neuBuendelnAb else { return } }
            }
        }
        schluessel = k
        stufeJetzt = stufe; nahJetzt = nah
        planMpp = mpp; planRichtung = m.direction; planNeigung = m.camera.pitch
        if w != weit { weit = w; weitGeaendert(w) }
        var f: [[String: Any]] = []
        gezeichnet = []
        if w { weitDraussen(m, &f) } else { reisePunkte(m, stufe: stufe, nah: nah, &f) }
        for (name, bild) in neueBilder { stil.setImage(bild, forName: name) }
        neueBilder = [:]
        let alt = letzte
        letzte = f
        uebergang(alt: alt, neu: f, quelle: q)
        // alte Bilder freigeben (beim Zoomen entstehen laufend neue Sammelkreise; Web clImTrim)
        if bilder.count > 300 {
            let genutzt = Set((f + alt).compactMap { ($0["properties"] as? [String: Any])?["i"] as? String })
            for n in bilder.keys where !genutzt.contains(n) {
                bilder[n] = nil
                stil.removeImage(forName: n)
            }
        }
    }

    private var neueBilder: [String: UIImage] = [:]
    private var stufeJetzt: KartenBuendel.Stufe?
    private var nahJetzt: Bool?
    private var planMpp = 1.0, planRichtung = 0.0, planNeigung = 0.0

    // MARK: Übergang (Zusammen-/Auseinanderfahren wie Apple Karten)

    /// Zuletzt fertig gezeichnete Bilder (Ausgang des nächsten Übergangs)
    private var letzte: [[String: Any]] = []
    private var takt: CADisplayLink?
    private var taktZiel: TaktZiel?

    private func uebergangAus() {
        takt?.invalidate(); takt = nil; taktZiel = nil
    }

    private static func eigenschaften(_ f: [String: Any]) -> [String: Any] { f["properties"] as? [String: Any] ?? [:] }

    /// Merkmal je Bild: Punkte/Kreise mit ihren Orten, Namen ohne (blenden nur an Ort und Stelle)
    private static func merkmal(_ f: [String: Any]) -> KartenBuendel.Merkmal? {
        let p = eigenschaften(f)
        guard let k = p["k"] as? String, let g = f["geometry"] as? [String: Any], let c = g["coordinates"] as? [Double], c.count == 2 else { return nil }
        let ids = (p["ids"] as? String).map { $0.split(separator: ",").map(String.init) } ?? (p["t"] as? String == "m" ? [(p["id"] as? String) ?? k] : [])
        return .init(schluessel: k, ids: ids, breite: c[1], laenge: c[0])
    }

    private func uebergang(alt: [[String: Any]], neu: [[String: Any]], quelle q: MLNShapeSource) {
        uebergangAus()
        guard Self.effekte, !alt.isEmpty, !neu.isEmpty else { q.shape = MapLibreKarte.Koordinator.form(neu); return }
        var nachSchluessel: [String: [String: Any]] = [:]
        for f in alt { if let k = Self.eigenschaften(f)["k"] as? String { nachSchluessel["a|" + k] = f } }
        for f in neu { if let k = Self.eigenschaften(f)["k"] as? String { nachSchluessel["n|" + k] = f } }
        let bewegt = KartenBuendel.uebergang(alt: alt.compactMap(Self.merkmal), neu: neu.compactMap(Self.merkmal))
        // Nichts bewegt sich oder blendet → sofort fertig
        guard bewegt.contains(where: { $0.deckVon != $0.deckNach || $0.von != $0.nach }) else { q.shape = MapLibreKarte.Koordinator.form(neu); return }
        // Bilder ohne Schlüssel kommen direkt aus `neu`; die bewegten werden je Bild neu gesetzt
        let fest = neu.filter { Self.eigenschaften($0)["k"] == nil }
        // Gehende unter die Kommenden
        let reihe = bewegt.filter { !$0.neu } + bewegt.filter(\.neu)
        let start = CACurrentMediaTime(), dauer = KartenBuendel.uebergangDauer
        func bild(_ e: Double) -> [[String: Any]] {
            var out = fest
            for b in reihe {
                guard var f = nachSchluessel[(b.neu ? "n|" : "a|") + b.schluessel] else { continue }
                var p = Self.eigenschaften(f)
                p["a"] = b.deckVon + (b.deckNach - b.deckVon) * e
                f["properties"] = p
                let la = b.von.breite + (b.nach.breite - b.von.breite) * e, lo = b.von.laenge + (b.nach.laenge - b.von.laenge) * e
                f["geometry"] = ["type": "Point", "coordinates": [lo, la]]
                out.append(f)
            }
            return out
        }
        q.shape = MapLibreKarte.Koordinator.form(bild(0))
        let ziel = TaktZiel { [weak self, weak q] in
            guard let self, let q else { return }
            let t = min(1, (CACurrentMediaTime() - start) / dauer)
            if t >= 1 {
                self.uebergangAus()
                q.shape = MapLibreKarte.Koordinator.form(neu)
            } else {
                q.shape = MapLibreKarte.Koordinator.form(bild(KartenBuendel.sanft(t)))
            }
        }
        let l = CADisplayLink(target: ziel, selector: #selector(TaktZiel.tick))
        l.add(to: .main, forMode: .common)
        takt = l; taktZiel = ziel
    }

    /// Bild einmal je Name erzeugen und im Stil ablegen
    private func bild(_ name: String, _ machen: () -> UIImage) -> String {
        if bilder[name] == nil {
            let b = machen()
            bilder[name] = b
            neueBilder[name] = b
        }
        return name
    }

    private func punkt(_ f: inout [[String: Any]], _ l: KartenInhalt.Koord, bild: String, z: Int, art: String, id: String, extra: [String: Any] = [:]) {
        var p: [String: Any] = ["t": "m", "i": bild, "z": z, "art": art, "id": id, "a": 1.0]
        for (k, v) in extra { p[k] = v }
        // Schlüssel für den Übergang: gleicher Ort/gleicher Kreis = dasselbe Bild
        if p["k"] == nil { p["k"] = art + ":" + ((p["ids"] as? String).map { $0.split(separator: ",").sorted().joined(separator: ",") } ?? id) }
        f.append(["type": "Feature", "geometry": ["type": "Point", "coordinates": [l.laenge, l.breite]], "properties": p])
        gezeichnet.append((CLLocationCoordinate2D(latitude: l.breite, longitude: l.laenge), bild))
    }

    /// Web mkLbl: Pille rechts neben dem Punkt; pri ≥ 9 = gewählt (immer sichtbar), sonst wichtigste zuerst
    private func name(_ f: inout [[String: Any]], _ l: KartenInhalt.Koord, _ text: String, dx: Double, kraeftig: Bool, pri: Int, dy: Double = 0) {
        guard !text.isEmpty else { return }
        let n = bild("lbl|\(kraeftig ? 1 : 0)|\(text)") { KartenBilder.beschriftung(text, kraeftig: kraeftig) }
        f.append(["type": "Feature", "geometry": ["type": "Point", "coordinates": [l.laenge, l.breite]],
                  "properties": ["t": pri >= 9 ? "ls" : "l", "i": n, "z": 100 - pri, "o": [dx - 1, dy], "a": 1.0,
                                 "k": "l:\(pri >= 9 ? 1 : 0):\(text):\(l.breite),\(l.laenge)"]])
    }

    /// Foto laden (Vorschau aus dem Zwischenspeicher sofort, sonst im Hintergrund; danach Bilder mit diesem Foto neu)
    private func foto(reise: String, id: String) -> UIImage? {
        let k = reise + "|" + id
        if let b = fotos[k] { return b }
        let quelle = FotoQuelle.reise(reise: reise, foto: id)
        if let b = FotoLader.shared.sofort(quelle, kante: 80) { fotos[k] = b; return b }
        guard !fotoLaedt.contains(k) else { return nil }
        fotoLaedt.insert(k)
        Task { [weak self] in
            let b = await FotoLader.shared.bild(quelle, kante: 80)
            guard let self, let b else { return }
            self.fotos[k] = b
            // Bilder mit Platzhalter für dieses Foto verwerfen → beim nächsten Zeichnen mit Foto
            for n in self.bilder.keys where n.contains("|" + k + "|") { self.bilder[n] = nil }
            self.neuZeichnen?()
        }
        return nil
    }
    var neuZeichnen: (() -> Void)?

    // MARK: Reise nah

    private func reisePunkte(_ m: MLNMapView, stufe: KartenBuendel.Stufe, nah: Bool, _ f: inout [[String: Any]]) {
        let i = inhalt, r = i.reise
        let g = KartenBilder.grauRing
        func bild(_ l: KartenInhalt.Koord) -> CGPoint { m.convert(CLLocationCoordinate2D(latitude: l.breite, longitude: l.laenge), toPointTo: m) }
        // Einträge zum Bündeln (Web clItems): Stopps, Gemerktes/weitere Orte, Unterkünfte
        var es: [KartenBuendel.Eintrag] = []
        var gesehen = Set<String>()
        func dazu(_ id: String, _ l: KartenInhalt.Koord, r rad: Double, farbe: UInt32, grau: Bool, foto: Bool, fest: Bool) {
            guard gesehen.insert(id).inserted else { return }
            let p = bild(l), gew = i.gewaehlt == id
            es.append(.init(id: id, x: Double(p.x), y: Double(p.y), r: gew ? max(rad, 20) : rad, farbe: farbe, grau: grau, foto: foto, fest: fest || gew))
        }
        if stufe != .nah {
            for s in i.stopps { dazu(s.id, s.lage, r: s.foto != nil ? 18 : 15.5, farbe: s.erledigt ? g : s.farbe, grau: s.erledigt, foto: s.foto != nil, fest: stufe == .stadtteile && i.einTag) }
            for p in i.punkte {
                if p.gemerkt { dazu(p.id, p.lage, r: p.foto != nil ? 14.5 : 7, farbe: g, grau: true, foto: p.foto != nil, fest: false) }
                else { dazu(p.id, p.lage, r: 13, farbe: p.erledigt ? g : p.farbe, grau: p.erledigt, foto: p.foto != nil, fest: false) }
            }
            for h in i.unterkuenfte { dazu(h.id, h.lage, r: 13.5, farbe: g, grau: true, foto: false, fest: stufe == .stadtteile) }
        }
        let erg = KartenBuendel.planen(es, stufe: stufe)
        let aus = erg.aus

        // weitere Orte und Gemerktes (Web: Wünsche dezent; mit Foto auch rausgezoomt als Foto)
        for p in i.punkte where !aus.contains(p.id) {
            let gew = i.gewaehlt == p.id, gross = nah || gew
            let ring = p.gemerkt ? KartenBilder.erledigt : (p.erledigt ? KartenBilder.erledigt : p.farbe)
            let n: String
            if let fid = p.foto {
                let rr: CGFloat = p.gemerkt ? (gew ? 15 : 12.5) : (gew ? 15 : 11)
                let fb = foto(reise: r, id: fid)
                n = self.bild("ph|\(r)|\(fid)|\(Int(rr))|\(ring)|\(fb == nil ? 0 : 1)") { KartenBilder.fotoPunkt(fb, r: rr, ring: ring, deckkraft: gew ? 1 : 0.95, nummer: nil) }
            } else if gross && p.gemerkt {
                let rr: CGFloat = gew ? 14 : 11.5
                n = self.bild("pin|\(p.kategorie)|\(Int(rr))|\(gew)") { KartenBilder.nadelKategorie(p.kategorie, ring: KartenBilder.erledigt, r: rr, strich: gew ? 2.4 : 1.6) }
            } else {
                let op: CGFloat = p.erledigt ? 0.55 : (gross ? 1 : 0.92)
                n = self.bild("dot|\(ring)|\(op)") { KartenBilder.punkt(farbe: ring, deckkraft: op) }
            }
            punkt(&f, p.lage, bild: n, z: gew ? 20 : 3, art: "p", id: p.id)
            if gross { name(&f, p.lage, p.name, dx: gew ? 19 : 16, kraeftig: gew, pri: gew ? 10 : 1) }
        }
        // Unterkünfte (die des Tages kräftig)
        for h in i.unterkuenfte where !aus.contains(h.id) {
            let gew = i.gewaehlt == h.id
            let n = self.bild("hotel|\(h.an)") { KartenBilder.unterkunft(an: h.an) }
            punkt(&f, h.lage, bild: n, z: gew ? 20 : 4, art: "h", id: h.id)
            if nah || gew { name(&f, h.lage, h.name, dx: 18, kraeftig: gew, pri: gew ? 10 : 2) }
        }
        // Stopps: Nummer in der Tagesfarbe; mit Foto Fotokreis mit Nummer-Plakette; gewählt ohne Foto als Nadel
        for s in i.stopps where !aus.contains(s.id) {
            let gew = i.gewaehlt == s.id
            let fill = s.erledigt ? KartenBilder.erledigt : s.farbe
            let t = s.erledigt ? "✓" : String(s.nummer)
            let op: CGFloat = s.erledigt && !gew ? 0.82 : 1
            let n: String, rr: CGFloat
            var dy = 0.0
            if let fid = s.foto {
                rr = gew ? 18 : 15.5
                let fb = foto(reise: r, id: fid)
                n = self.bild("ph|\(r)|\(fid)|\(Int(rr * 10))|\(fill)|\(t)|\(op)|\(fb == nil ? 0 : 1)") { KartenBilder.fotoPunkt(fb, r: rr, ring: fill, deckkraft: op, nummer: t) }
            } else if gew {
                rr = 15.5
                dy = -Double(KartenBilder.stiel + rr)
                n = self.bild("needle|\(t)|\(fill)|\(s.spot)") { KartenBilder.nadel(t, farbe: fill, r: rr, spot: s.spot) }
            } else {
                rr = 13
                n = self.bild("stop|\(t)|\(fill)|\(op)|\(s.spot)") { KartenBilder.stopp(t, farbe: fill, r: rr, deckkraft: op, spot: s.spot) }
            }
            punkt(&f, s.lage, bild: n, z: gew ? 21 : 5, art: "s", id: s.id)
            if nah || gew { name(&f, s.lage, s.name, dx: Double(s.foto != nil ? rr + 12 : rr + 9), kraeftig: true, pri: gew ? 10 : 3, dy: dy) }
        }
        // Sammelkreise (Web mkiClu): über allem außer dem gewählten
        for (n, c) in erg.kreise.enumerated() {
            let ll = m.convert(CGPoint(x: c.x, y: c.y), toCoordinateFrom: m)
            let fb = c.fotoId.flatMap { id in fotoVon(id).flatMap { foto(reise: r, id: $0) } }
            let fk = c.fotoId.flatMap { fotoVon($0) } ?? ""
            let teile = c.teile.map { "\($0.farbe):\($0.anzahl)" }.joined(separator: ",")
            let name = self.bild("cl|\(Int(c.r))|\(teile)|\(r)|\(fk)|\(fb == nil ? 0 : 1)") {
                KartenBilder.sammelkreis(c.teile, anzahl: c.anzahl, r: CGFloat(c.r), foto: fb, mitFoto: c.fotoId != nil)
            }
            punkt(&f, .init(breite: ll.latitude, laenge: ll.longitude), bild: name, z: 9, art: "k", id: "k\(n)", extra: ["ids": c.ids.joined(separator: ",")])
        }
    }

    /// Foto-ID eines Orts im Inhalt (für Sammelkreise)
    private func fotoVon(_ id: String) -> String? {
        inhalt.stopps.first { $0.id == id }?.foto ?? inhalt.punkte.first { $0.id == id }?.foto
    }

    // MARK: Weit draußen

    private func weitDraussen(_ m: MLNMapView, _ f: inout [[String: Any]]) {
        var zs: [KartenBuendel.Ziel] = []
        for z in inhalt.reiseZiele {
            let p = m.convert(CLLocationCoordinate2D(latitude: z.lage.breite, longitude: z.lage.laenge), toPointTo: m)
            zs.append(.init(reise: z.reise, name: z.name, breite: z.lage.breite, laenge: z.lage.laenge, x: Double(p.x), y: Double(p.y), gewaehlt: z.gewaehlt, alle: z.alle))
        }
        reiseKreise = KartenBuendel.reiseKreise(zs) { x, y in
            let k = m.convert(CGPoint(x: x, y: y), toCoordinateFrom: m)
            return (k.latitude, k.longitude)
        }
        for (n, k) in reiseKreise.enumerated() {
            guard let z = inhalt.reiseZiele.first(where: { $0.reise == k.reise }) else { continue }
            let fb = z.titelbild.flatMap { foto(reise: z.reise, id: $0) }
            let name = bild("trip|\(z.reise)|\(z.titelbild ?? "")|\(fb == nil ? 0 : 1)|\(Int(k.r))|\(z.farbe)|\(k.abzeichen)|\(z.istZiel)") {
                KartenBilder.reise(foto: fb, r: CGFloat(k.r), farbe: z.farbe, kuerzel: z.kuerzel, ziel: z.istZiel, abzeichen: k.abzeichen)
            }
            let l = KartenInhalt.Koord(breite: k.breite, laenge: k.laenge)
            punkt(&f, l, bild: name, z: k.gewaehlt ? 22 : 8, art: "r", id: k.reise, extra: ["n": n])
            self.name(&f, l, k.name(reiseName: z.reiseName), dx: k.r + 9, kraeftig: k.gewaehlt, pri: k.gewaehlt ? 9 : 4)
        }
    }

    // MARK: Tippen

    func treffer(_ m: MLNMapView, bei p: CGPoint) -> Treffer? {
        let r = CGRect(x: p.x - 8, y: p.y - 8, width: 16, height: 16)
        let fs = m.visibleFeatures(in: r, styleLayerIdentifiers: [Id.punkte])
        // gewählte/obere zuerst (größte Ordnung)
        let f = fs.max { ($0.attribute(forKey: "z") as? Int ?? 0) < ($1.attribute(forKey: "z") as? Int ?? 0) }
        guard let f, let art = f.attribute(forKey: "art") as? String else { return nil }
        switch art {
        case "k": return .sammel(((f.attribute(forKey: "ids") as? String) ?? "").split(separator: ",").map(String.init))
        case "r":
            let n = (f.attribute(forKey: "n") as? NSNumber)?.intValue ?? -1
            return reiseKreise.indices.contains(n) ? .reise(reiseKreise[n]) : nil
        default: return (f.attribute(forKey: "id") as? String).map { .ort($0) }
        }
    }

    /// IDs der Orte unter dem Finger (Halten, Verschieben), der nächstgelegene zuerst: `visibleFeatures` trifft die ganze
    /// Symbolfläche und liefert in Zeichenreihenfolge – so wurde beim Ziehen an einem Punkt ein 38 pt entfernter Nachbar
    /// verschoben (Mac-Prüfung 20.12.2026)
    func ortId(_ m: MLNMapView, bei p: CGPoint, rand: CGFloat) -> [String] {
        let r = CGRect(x: p.x - rand, y: p.y - rand, width: 2 * rand, height: 2 * rand)
        let treffer: [(id: String, d: CGFloat)] = m.visibleFeatures(in: r, styleLayerIdentifiers: [Id.punkte]).compactMap { f in
            guard let a = f.attribute(forKey: "art") as? String, a == "s" || a == "p" || a == "h",
                  let id = f.attribute(forKey: "id") as? String else { return nil }
            let q = m.convert(f.coordinate, toPointTo: m)
            return (id, hypot(q.x - p.x, q.y - p.y))
        }
        var gesehen = Set<String>()
        return treffer.sorted { $0.d < $1.d }.map(\.id).filter { gesehen.insert($0).inserted }
    }
}

/// Ziel des Bildtakts (CADisplayLink hält sein Ziel fest → eigenes kleines Objekt statt der Ebene)
private final class TaktZiel: NSObject {
    let schritt: () -> Void
    init(_ schritt: @escaping () -> Void) { self.schritt = schritt }
    @objc func tick() { schritt() }
}
