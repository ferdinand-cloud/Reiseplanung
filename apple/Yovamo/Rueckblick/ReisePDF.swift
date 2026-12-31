import SwiftUI
import QuickLook
import YovamoKern

/// Reise als PDF (05-export-offline.js `pdfAsk`/`pdfHTML`): A5 wie ein Buch oder A4, wenige (bis 2) oder viele (bis 6)
/// Fotos je Tag, private Notizen und Fotos nur auf Wunsch. Titel, Übersicht mit Route und Zahlen, je Tag Stationen,
/// Tagebuch und Fotos, Lieblingsorte. Nur Reisende (`pdfCan`). Das PDF entsteht auf dem Gerät und öffnet sich in der
/// Vorschau, von dort Teilen/Sichern in „Dateien“.
struct ReisePDFBlatt: View {
    let rb: ReiseRueckblick
    let mitreisende: [String]
    let beobachter: Bool
    @Environment(\.dismiss) private var schliessen
    @AppStorage("pdf.format") private var a4 = false
    @AppStorage("pdf.viele") private var viele = false
    @State private var privat = false
    @State private var laeuft = false
    @State private var datei: URL?
    @State private var fehler: String?

    /// Aufbau wie `pdfAsk`: Bereich von unten mit Titel mittig und × rechts, Zeile mit Reise/Tagen/Fotos,
    /// „Format“ und „Fotos je Tag“ als Umschalter, Schalter für Privates, Hauptaktion unten
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BereichKopf(titel: "Reise als PDF")
            VStack(alignment: .leading, spacing: 10) {
                Text("\(rb.reise.name.isEmpty ? "Reise" : rb.reise.name) · \(rb.zahlen.tage == 1 ? "1 Tag" : "\(rb.zahlen.tage) Tage") · \(rb.zahlen.fotos == 1 ? "1 Foto" : "\(rb.zahlen.fotos) Fotos")")
                    .font(.footnote).foregroundStyle(Farbe.leise)
                beschriftung("Format")
                Picker("Format", selection: $a4) {
                    Text("A5 wie ein Buch").tag(false)
                    Text("A4").tag(true)
                }
                .pickerStyle(.segmented)
                beschriftung("Fotos je Tag")
                Picker("Fotos je Tag", selection: $viele) {
                    Text("Wenige (bis 2)").tag(false)
                    Text("Viele (bis 6)").tag(true)
                }
                .pickerStyle(.segmented)
                if !beobachter {
                    Toggle(isOn: $privat) { Text("Private Notizen und Fotos mitnehmen").font(.subheadline) }
                        .toggleStyle(.switch)
                        .padding(.top, 8)
                }
            }
            .padding(.horizontal, 20)
            Spacer(minLength: 16)
            HauptAktion(titel: laeuft ? "PDF wird vorbereitet …" : "PDF erstellen") { erstellen() }
                .disabled(laeuft)
        }
        .quickLookPreview($datei)
        .alert("PDF", isPresented: Binding(get: { fehler != nil }, set: { if !$0 { fehler = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(fehler ?? "") }
        .bereich()
    }

    private func beschriftung(_ t: String) -> some View {
        Text(t).font(.footnote.weight(.medium)).foregroundStyle(Farbe.leise).padding(.top, 8)
    }

    private func erstellen() {
        laeuft = true
        Task {
            defer { laeuft = false }
            do {
                datei = try await ReisePDF(rb: rb, mitreisende: mitreisende, a4: a4, viele: viele, privat: privat && !beobachter).erstellen()
            } catch {
                fehler = "Das PDF konnte nicht erstellt werden."
            }
        }
    }
}

/// Baut das PDF: Fotos nacheinander laden (Speicher), Seiten als SwiftUI-Ansichten zeichnen (Text bleibt Text im PDF)
struct ReisePDF {
    let rb: ReiseRueckblick
    let mitreisende: [String]
    let a4: Bool
    let viele: Bool
    let privat: Bool

    /// Seitengröße in Punkt (A5 148×210 mm, A4 210×297 mm), Rand 12 mm
    var seite: CGSize { a4 ? CGSize(width: 595.28, height: 841.89) : CGSize(width: 419.53, height: 595.28) }
    var rand: CGFloat { 34 }
    var reise: Reise { rb.reise }

    func okOrt(_ id: String) -> Bool { privat || !rb.privat(ort: id) }
    func okFoto(_ f: String, _ ort: String) -> Bool { privat || !rb.privat(foto: f, ort: ort) }

    /// Inhalt einer Seite
    enum Block {
        case titel(foto: String?)
        case kopf(String, unter: String)
        case route([(tag: Tag, punkte: [Lage])], hoehe: CGFloat)
        case zahlen
        case fluege([String])
        case station(nummer: Int, farbe: Int, ort: Ort, notiz: String?)
        case notizWeiter(String)
        case tagebuch(String)
        case fotos([String])
        case liebling(Ort, stufe: Int, foto: String?, tag: Int?)
        case fuss

        /// geschätzte Höhe für den Umbruch
        func hoehe(_ breite: CGFloat) -> CGFloat {
            let zeile: (String, CGFloat) -> CGFloat = { t, z in CGFloat(ReisePDF.zeilen(t, breite)) * z }
            switch self {
            case .titel: return .infinity
            case .kopf: return 50
            case .route(_, let h): return h + 12
            case .zahlen: return 128
            case .fluege(let l): return CGFloat(l.count) * 15 + 8
            case .station(_, _, _, let n): return 38 + (n.map { zeile($0, 13) } ?? 0)
            case .notizWeiter(let t): return zeile(t, 13) + 10
            case .tagebuch(let t): return zeile(t, 15) + 24
            case .fotos(let f): return CGFloat((f.count + 1) / 2) * (breite / 2 * 0.75 + 6) + 6
            case .liebling: return 52
            case .fuss: return 24
            }
        }
    }

    // MARK: Aufbau (`pdfHTML`)

    func bloecke() -> [[Block]] {
        let b = seite.width - 2 * rand
        var seiten: [[Block]] = []
        seiten.append([.titel(foto: rb.titelFoto.flatMap { f in !f.hasPrefix("mo:") && okFoto(f, ortVon(f) ?? "") ? f : nil })])
        // Übersicht
        let alle = rb.routeJeTag.map { x in (x.tag, reise.stopps(x.tag.schluessel).filter { reise.erledigt($0.id) && okOrt($0.id) }.compactMap { Lage.von($0.roh) }) }
            .filter { !$0.1.isEmpty }.map { (tag: $0.0, punkte: $0.1) }
        var ue: [Block] = [.kopf("Übersicht", unter: rb.zeitraum)]
        if alle.flatMap(\.punkte).count > 1 { ue.append(.route(alle, hoehe: b * 0.72)) }
        ue.append(.zahlen)
        let fl = reise.fluege.filter { $0.von != nil && $0.nach != nil }.map { f in
            "Flug \(f.von?.code ?? "") → \(f.nach?.code ?? "")" + (f.nummer.isEmpty ? "" : " (\(f.nummer))") + (f.abTag.isEmpty ? "" : ", \(Datum.kurz(f.abTag))")
        }
        if !fl.isEmpty { ue.append(.fluege(fl)) }
        seiten.append(ue)
        // Tage
        let n = viele ? 6 : 2
        let platz = seite.height - 2 * rand
        for t in rb.tage {
            let liste = t.geplant ? [] : t.stationen.filter { okOrt($0.ort.id) }
            let ph = rb.tagFotos(t, n + 4).filter { okFoto($0.foto, $0.ort) }.prefix(n).map(\.foto)
            if liste.isEmpty && t.tagebuch == nil && ph.isEmpty { continue }
            var unter = ReiseRueckblick.tagTitel(t.tag.schluessel)
            if let z = reise.tagZiel[t.tag.schluessel].flatMap({ zid in reise.planZiele.first { $0.gespeicherteId == zid } }) { unter += " · " + z.name }
            // Der Name eines privaten Ortes stand als Highlight im PDF, auch ohne „Private … mitnehmen“ (31.12.2026)
            if let hl = t.highlight, !t.stationen.contains(where: { $0.ort.name == hl && !okOrt($0.ort.id) }) { unter += " · ★ " + hl }
            var tb: [Block] = [.kopf("Tag \(t.tag.nummer)", unter: unter)]
            let pts = liste.compactMap { Lage.von($0.ort.roh) }
            if pts.count > 1 { tb.append(.route([(tag: t.tag, punkte: pts)], hoehe: b * 0.42)) }
            for (i, s) in liste.enumerated() {
                let nz = s.notiz.flatMap { privat || !rb.privateNotiz(s.ort.id) ? $0 : nil }
                let teile = nz.map { Self.stuecke($0, breite: b, zeilen: Int((platz - 100) / 13)) } ?? []
                tb.append(.station(nummer: i + 1, farbe: t.tag.nummer, ort: s.ort, notiz: teile.first))
                tb += teile.dropFirst().map(Block.notizWeiter)
            }
            if let j = t.tagebuch { tb += Self.stuecke(j, breite: b, zeilen: Int((platz - 100) / 15)).map(Block.tagebuch) }
            if !ph.isEmpty { tb.append(.fotos(Array(ph))) }
            seiten.append(contentsOf: umbrechen(tb, kopf: "Tag \(t.tag.nummer)", unter: unter, breite: b))
        }
        // Lieblingsorte
        let fv = rb.lieblinge.filter { okOrt($0.ort.id) }
        if !fv.isEmpty {
            var lb: [Block] = [.kopf("Lieblingsorte", unter: "Mit Outstanding oder Must Have bewertet")]
            for l in fv {
                let f = reise.fotos(l.ort.id).first { okFoto($0, l.ort.id) }
                lb.append(.liebling(l.ort, stufe: l.stufe, foto: f, tag: l.tag.flatMap { k in reise.tage.first { $0.schluessel == k }?.nummer }))
            }
            lb.append(.fuss)
            seiten.append(contentsOf: umbrechen(lb, kopf: "Lieblingsorte", unter: "Fortsetzung", breite: b))
        } else {
            seiten[seiten.count - 1].append(.fuss)
        }
        return seiten
    }

    /// Geschätzte Zeilen eines Textes, eigene Zeilenumbrüche mitgezählt
    nonisolated static func zeilen(_ t: String, _ breite: CGFloat) -> Int {
        t.split(separator: "\n", omittingEmptySubsequences: false).reduce(0) { $0 + max(1, Int(ceil(Double($1.count) * 5.6 / Double(breite)))) }
    }

    /// Lange Texte in Stücke für je eine Seite teilen: ein Tagebuch, das nicht auf eine Seite passte, war unten abgeschnitten
    nonisolated static func stuecke(_ t: String, breite: CGFloat, zeilen max: Int) -> [String] {
        guard zeilen(t, breite) > max else { return [t] }
        let jeZeile = Swift.max(1, Int(Double(breite) / 5.6))
        // Absätze in Zeilen brechen, danach je `max` Zeilen zu einem Stück
        var alle: [(text: String, absatzEnde: Bool)] = []
        for absatz in t.split(separator: "\n", omittingEmptySubsequences: false) {
            var rest = absatz
            while rest.count > jeZeile {
                let grenze = rest.index(rest.startIndex, offsetBy: jeZeile)
                let schnitt = rest[..<grenze].lastIndex(of: " ").map { rest.index(after: $0) } ?? grenze
                alle.append((String(rest[..<schnitt]), false))
                rest = rest[schnitt...]
            }
            alle.append((String(rest), true))
        }
        return stride(from: 0, to: alle.count, by: max).map { i in
            let z = alle[i..<Swift.min(i + max, alle.count)]
            return z.map { $0.text + ($0.absatzEnde ? "\n" : "") }.joined().trimmingCharacters(in: .newlines)
        }.filter { !$0.isEmpty }
    }

    /// Blöcke auf Seiten verteilen; Folgeseiten bekommen „(Fortsetzung)“
    func umbrechen(_ bl: [Block], kopf: String, unter: String, breite: CGFloat) -> [[Block]] {
        let platz = seite.height - 2 * rand
        var out: [[Block]] = [[]], h: CGFloat = 0
        for x in bl {
            let xh = x.hoehe(breite)
            if h + xh > platz && !out[out.count - 1].isEmpty {
                out.append([.kopf(kopf + " (Fortsetzung)", unter: unter)])
                h = 50
            }
            out[out.count - 1].append(x)
            h += xh
        }
        return out
    }

    func ortVon(_ foto: String) -> String? {
        (reise.roh["photos"]?.objekt ?? [:]).first { $0.value.textListe.contains(foto) }?.key
    }

    // MARK: Zeichnen

    func erstellen() async throws -> URL {
        let seiten = bloecke()
        // Fotos nacheinander laden (Speicher am iPhone)
        var bilder: [String: UIImage] = [:]
        for s in seiten {
            for b in s {
                var ids: [String] = []
                switch b {
                case .titel(let f): ids = f.map { [$0] } ?? []
                case .fotos(let f): ids = f
                case .liebling(_, _, let f, _): ids = f.map { [$0] } ?? []
                default: break
                }
                for id in ids where bilder[id] == nil {
                    if let i = await FotoLader.shared.bild(reise: reise.id, foto: id, kante: 1200) { bilder[id] = i }
                }
            }
        }
        let name = (reise.name.isEmpty ? "Reise" : reise.name).replacingOccurrences(of: "/", with: "-")
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(name).pdf")
        try? FileManager.default.removeItem(at: url)
        var box = CGRect(origin: .zero, size: seite)
        guard let ctx = CGContext(url as CFURL, mediaBox: &box, [kCGPDFContextTitle as String: name, kCGPDFContextCreator as String: "Yovamo"] as CFDictionary)
        else { throw CocoaError(.fileWriteUnknown) }
        for s in seiten {
            let ansicht = PDFSeite(pdf: self, bloecke: s, bilder: bilder)
                .frame(width: seite.width, height: seite.height)
                .environment(\.colorScheme, .light)
            let r = ImageRenderer(content: ansicht)
            r.proposedSize = ProposedViewSize(seite)
            r.render { _, zeichnen in
                ctx.beginPDFPage(nil)
                zeichnen(ctx)
                ctx.endPDFPage()
            }
        }
        ctx.closePDF()
        return url
    }
}

/// Eine Seite des PDF (helles Papier, Schrift wie die Web-App-Druckseite)
private struct PDFSeite: View {
    let pdf: ReisePDF
    let bloecke: [ReisePDF.Block]
    let bilder: [String: UIImage]

    private var reise: Reise { pdf.reise }
    private var breite: CGFloat { pdf.seite.width - 2 * pdf.rand }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.white
            if case .titel(let f)? = bloecke.first {
                titel(f)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(bloecke.indices, id: \.self) { i in block(bloecke[i]) }
                    Spacer(minLength: 0)
                }
                .padding(pdf.rand)
            }
        }
        .foregroundStyle(Color(white: 0.1))
    }

    private func titel(_ f: String?) -> some View {
        ZStack(alignment: .bottomLeading) {
            if let f, let b = bilder[f] {
                Image(uiImage: b).resizable().scaledToFill()
                    .frame(width: pdf.seite.width, height: pdf.seite.height).clipped()
                LinearGradient(colors: [.clear, .black.opacity(0.6)], startPoint: .center, endPoint: .bottom)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(reise.name.isEmpty ? "Reise" : reise.name).font(.system(size: pdf.a4 ? 44 : 34, weight: .heavy)).lineLimit(3).minimumScaleFactor(0.5)
                Text(pdf.rb.zeitraum).font(.system(size: 15, weight: .medium))
                if !pdf.mitreisende.isEmpty { Text("mit " + pdf.mitreisende.joined(separator: ", ")).font(.system(size: 13)) }
            }
            .foregroundStyle(f.flatMap { bilder[$0] } == nil ? Color(white: 0.1) : .white)
            .padding(pdf.rand)
        }
        .frame(width: pdf.seite.width, height: pdf.seite.height, alignment: .bottomLeading)
    }

    @ViewBuilder
    private func block(_ b: ReisePDF.Block) -> some View {
        switch b {
        case .titel:
            EmptyView()
        case .kopf(let t, let u):
            VStack(alignment: .leading, spacing: 2) {
                Text(t).font(.system(size: 20, weight: .bold))
                Text(u).font(.system(size: 10.5)).foregroundStyle(Color(white: 0.45))
            }
        case .route(let jeTag, let h):
            let linien = jeTag.map { (punkte: $0.punkte, farbe: Farbe.tag($0.tag.nummer)) }
            Canvas { ctx, g in RouteSkizze.zeichnen(ctx, g, linien) }
                .frame(width: breite, height: h)
                .background(Color(white: 0.96), in: RoundedRectangle(cornerRadius: 10))
        case .zahlen:
            let z = pdf.rb.zahlen
            let f: [(String, String)] = [
                ("\(z.tage)", z.tage == 1 ? "Tag" : "Tage"), ("\(z.orte)", "besuchte Orte"),
                (z.km > 0 ? "≈ \(z.km.formatted())" : "–", "km unterwegs"), ("\(z.fotos)", "Fotos"),
                z.fluege > 0 ? ("\(z.fluege)", z.fluege == 1 ? "Flug" : "Flüge") : ("\(z.ziele)", z.ziele == 1 ? "Ziel" : "Ziele"),
                ("\(z.lieblinge)", "Lieblingsorte")
            ]
            Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                ForEach(0..<2, id: \.self) { r in
                    GridRow {
                        ForEach(0..<3, id: \.self) { c in
                            let x = f[r * 3 + c]
                            VStack(alignment: .leading, spacing: 1) {
                                Text(x.0).font(.system(size: 17, weight: .bold))
                                Text(x.1).font(.system(size: 9.5)).foregroundStyle(Color(white: 0.45))
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                            .background(Color(white: 0.95), in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }
            }
        case .fluege(let l):
            VStack(alignment: .leading, spacing: 3) {
                ForEach(l, id: \.self) { Text($0).font(.system(size: 10.5)) }
            }
        case .station(let n, let farbe, let o, let notiz):
            HStack(alignment: .top, spacing: 8) {
                Text("\(n)").font(.system(size: 10, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 18, height: 18).background(Farbe.tag(farbe), in: Circle())
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(o.name).font(.system(size: 12, weight: .semibold))
                        let v = reise.bewertung(o.id, von: pdf.rb.ich, besitzer: pdf.rb.besitzer)
                        if let s = Bewertung.name(v) {
                            Text(s).font(.system(size: 8.5, weight: .bold)).foregroundStyle(.white)
                                .padding(.horizontal, 5).padding(.vertical, 1.5)
                                .background(Color(white: 0.35), in: Capsule())
                        }
                    }
                    let unter = [reise.uhrzeit(o.id), KategorieName.text(o)].compactMap { $0 }.joined(separator: " · ")
                    if !unter.isEmpty { Text(unter).font(.system(size: 9.5)).foregroundStyle(Color(white: 0.45)) }
                    if let notiz { Text(notiz).font(.system(size: 10)).padding(.top, 1) }
                }
            }
        case .notizWeiter(let t):
            Text(t).font(.system(size: 10)).padding(.leading, 28)
        case .tagebuch(let t):
            Text(t).font(.system(size: 11)).italic()
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(white: 0.96), in: RoundedRectangle(cornerRadius: 8))
        case .fotos(let f):
            let sp = f.count == 1 ? 1 : 2
            let w = (breite - CGFloat(sp - 1) * 6) / CGFloat(sp)
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(w), spacing: 6), count: sp), spacing: 6) {
                ForEach(f, id: \.self) { id in
                    Group {
                        if let b = bilder[id] { Image(uiImage: b).resizable().scaledToFill() } else { Color(white: 0.92) }
                    }
                    .frame(width: w, height: w * 0.75)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }
            }
        case .liebling(let o, let stufe, let foto, let tag):
            HStack(spacing: 10) {
                Group {
                    if let foto, let b = bilder[foto] { Image(uiImage: b).resizable().scaledToFill() } else { Color(white: 0.92) }
                }
                .frame(width: 40, height: 40).clipShape(RoundedRectangle(cornerRadius: 6))
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(o.name).font(.system(size: 12, weight: .semibold))
                        Text(Bewertung.name(stufe) ?? "").font(.system(size: 8.5, weight: .bold)).foregroundStyle(Color(white: 0.35))
                    }
                    Text([KategorieName.text(o), tag.map { "Tag \($0)" }].compactMap { $0 }.joined(separator: " · "))
                        .font(.system(size: 9.5)).foregroundStyle(Color(white: 0.45))
                }
            }
        case .fuss:
            Text("Erstellt mit Yovamo").font(.system(size: 9)).foregroundStyle(Color(white: 0.55))
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.top, 8)
        }
    }
}
