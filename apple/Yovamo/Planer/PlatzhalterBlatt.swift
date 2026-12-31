import SwiftUI
import MapKit
import YovamoKern

/// Platzhalter (Mittagessen, Abendprogramm …) mit seinen Alternativen als Bereich von unten
/// (Vorbild `slotRender`/Platzhalter-Karte, 17b-platzhalter.js): Titel mittig, × rechts,
/// Alternativen mit Weg vom Stopp davor, die gewählte mit Haken. Antippen öffnet den Ort.
/// Mitreisende wählen eine Alternative (`slotPick`, tauschen wie `slotSwap`) oder machen sie wieder zum Platzhalter (`slotBack`).
/// Abstimmen geht im Reisechat.
struct PlatzhalterBlatt: View {
    let basis: Reise
    let basisPlatzhalter: Ort
    let tag: String
    @Environment(\.dismiss) private var schliessen
    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @State private var meldung: String?
    @State private var frage: Rueckfrage?
    @State private var gemerktOffen = false
    @State private var sucheOffen = false
    @State private var karteOffen = false
    @State private var loeschenFrage = false
    @State private var auswahlOffen = false
    @State private var stimmen = PlatzhalterStimmen()

    init(reise: Reise, platzhalter: Ort, tag: String) {
        basis = reise
        basisPlatzhalter = platzhalter
        self.tag = tag
    }

    private var reise: Reise { modell?.reise ?? basis }
    private var platzhalter: Ort { reise.orte[basisPlatzhalter.id] ?? basisPlatzhalter }
    private var kannAendern: Bool { modell?.kannAendern ?? false }
    /// gewählter Stopp, der gerade im Tagesplan steht
    private var gewaehlterStopp: String? {
        guard let g = gewaehlt, reise.tag(von: g) != nil, reise.tag(von: platzhalter.id) == nil else { return nil }
        return g
    }

    /// Symbol je Vorlage (`SLOTT`): Frühstück, Mittagessen, Kaffee, Abendessen, Abendprogramm, eigener Name
    static func symbol(_ p: Ort) -> String { symbol(vorlage: p.roh["st"]?.text ?? "") }

    static func symbol(vorlage: String) -> String {
        switch vorlage {
        case "fr": return "sun.horizon"
        case "mi": return "fork.knife"
        case "ka": return "cup.and.saucer"
        case "ab": return "moon"
        case "pr": return "star"
        default: return "flag"
        }
    }

    private var gewaehlt: String? { platzhalter.roh["pick"]?.text }

    /// laufende Abstimmung im Reisechat (Stimmen je Alternative, führende Alternative)
    private var abstimmung: PlatzhalterAbstimmung? {
        guard PlatzhalterAbstimmung.verweis(platzhalter) != nil else { return nil }
        return stimmen.stand(reise.alternativen(platzhalter.id).map(\.id), gewaehlt: gewaehlterStopp != nil)
    }

    /// Alternativen, bei laufender Abstimmung nach Stimmen sortiert (`slotTakeRows`)
    private var alternativenListe: [Ort] {
        let alt = reise.alternativen(platzhalter.id)
        guard let a = abstimmung, a.laeuft else { return alt }
        let nachId = Dictionary(alt.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        return a.sortiert(alt.map(\.id)).compactMap { nachId[$0] }
    }

    /// Bezug für „n Min. zu Fuß“: der Stopp mit Lage davor, sonst die Unterkunft am Tagesbeginn (`slotRef`)
    private var bezug: (lage: Lage, name: String)? {
        let ids = reise.roh["order"]?[tag]?.textListe ?? []
        let eigene = gewaehlt.flatMap { g in ids.firstIndex(of: g) } ?? ids.firstIndex(of: platzhalter.id) ?? ids.count
        let alle = reise.orte
        for id in ids.prefix(eigene).reversed() {
            if let o = alle[id], let la = o.breite, let lo = o.laenge { return (Lage(breite: la, laenge: lo), o.name) }
        }
        if let h = reise.tagesStart(tag) ?? reise.tagesEnde(tag), let l = h.lage { return (l, "der Unterkunft") }
        return nil
    }

    /// Untertitel wie Web: „Platzhalter · So 13.12. · 19:30“ bzw. „gewählt: Name · …“
    private var untertitel: String {
        let g = gewaehlterStopp.flatMap { reise.orte[$0]?.name }
        let zeit = reise.uhrzeit(gewaehlterStopp ?? platzhalter.id)
        return ([g.map { "gewählt: \($0)" } ?? "Platzhalter", Datum.kurz(tag)] + (zeit.map { [$0] } ?? [])).joined(separator: " · ")
    }

    // Aufbau wie Web `slotRender`: Kopf (⋯ links, Titel + Untertitel mittig, × rechts), nummerierte Alternativen mit ×,
    // Zeile „+ Alternative hinzufügen“ mit Gemerkt/Suche, unten „Auswählen und übernehmen“
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if let a = abstimmung, a.laeuft {
                        Label(a.abgestimmt == 1 ? "Abstimmung im Reisechat · 1 Person hat abgestimmt" : "Abstimmung im Reisechat · \(a.abgestimmt) haben abgestimmt",
                              systemImage: "chart.bar")
                            .font(.system(size: 13.5, weight: .medium)).foregroundStyle(Farbe.akzent)
                            .padding(.horizontal, 6)
                    }
                    Insel {
                        let alt = alternativenListe
                        ForEach(Array(alt.enumerated()), id: \.element.id) { i, o in
                            if i > 0 { InselLinie() }
                            alternativeZeile(o, nummer: i + 1)
                        }
                        if kannAendern {
                            if !alt.isEmpty { InselLinie() }
                            hinzuZeile
                        } else if alt.isEmpty {
                            Text("Noch keine Alternative")
                                .font(.system(size: 14.5)).foregroundStyle(Farbe.leise)
                                .frame(maxWidth: .infinity).padding(.vertical, 22)
                        }
                    }
                    if kannAendern && alternativenListe.isEmpty {
                        Text("Gemerkte Orte wählen oder suchen.")
                            .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                            .padding(.horizontal, 6)
                    }
                    if !kannAendern {
                        NurLesenHinweis(text: "Wählen und Tauschen gehen nur für Mitreisende. Abstimmen geht im Reisechat.")
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 20)
            }
            .scrollGrundAus()
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 8) {
                BereichKopf(titel: platzhalter.name, untertitel: untertitel) {
                    if kannAendern {
                        Menu {
                            if let g = gewaehlterStopp {
                                Button { reiseAendern(.platzhalterZurueck(ort: g), modell, frage: $frage, meldung: $meldung) } label: {
                                    Label("Zurück zum Platzhalter", systemImage: "circle.dashed")
                                }
                            }
                            Button(role: .destructive) { loeschenFrage = true } label: {
                                Label("Platzhalter löschen", systemImage: "trash")
                            }
                        } label: {
                            Image(systemName: "ellipsis")
                                .frame(width: 22, height: 22)
                        }
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                        .tint(Farbe.text) // Web: ⋯ dunkel wie ×, nicht App-Blau
                        .accessibilityLabel("Mehr")
                    } else {
                        Color.clear.frame(width: 44, height: 44)
                    }
                }
                .padding(.top, 14)
            }
            .safeAreaInset(edge: .bottom) {
                let alt = alternativenListe
                if kannAendern && !alt.isEmpty && (reise.tag(von: platzhalter.id) != nil || gewaehlterStopp != nil) {
                    HauptAktion(titel: gewaehlterStopp == nil ? "Auswählen und übernehmen" : "Anders auswählen") { auswahlOffen = true }
                }
            }
            .confirmationDialog("Welche Alternative übernehmen?", isPresented: $auswahlOffen, titleVisibility: .visible) {
                ForEach(alternativenListe.filter { !istGewaehlt($0) }) { o in
                    Button(o.name + (abstimmung?.fuehrend == o.id ? " · meiste Stimmen" : "")) { waehlen(o) }
                }
            } message: { Text("Sie kommt an die Stelle von „\(platzhalter.name)“ in den Tagesplan.") }
            .confirmationDialog("„\(platzhalter.name)“ löschen?", isPresented: $loeschenFrage, titleVisibility: .visible) {
                Button("Löschen", role: .destructive) {
                    reiseAendern(.platzhalterLoeschen(platzhalter: platzhalter.id), modell, frage: $frage, meldung: $meldung)
                    schliessen()
                }
            } message: { Text("Die Orte bleiben gemerkt.") }
            .sheet(isPresented: $gemerktOffen) {
                GemerktBlatt(reise: reise, tag: tag, titel: "Alternative hinzufügen", ohne: Set(reise.alternativen(platzhalter.id).map(\.id))) { o in
                    reiseAendern(.platzhalterAlternative(platzhalter: platzhalter.id, ort: o.id), modell, frage: $frage, meldung: $meldung)
                }
            }
            .sheet(isPresented: $sucheOffen) {
                OrtSucheAnsicht(titel: "Alternative suchen", umgebung: GemerktBlatt.umgebung(reise, tag)) { t in alternativeAusSuche(t) }
            }
            .sheet(isPresented: $karteOffen) {
                AlternativeKarteBlatt(reise: reise, tag: tag, orte: gemerktFrei, fuer: platzhalter.name,
                                      gemerkt: { o in reiseAendern(.platzhalterAlternative(platzhalter: platzhalter.id, ort: o.id), modell, frage: $frage, meldung: $meldung) },
                                      ort: { t in alternativeAusSuche(t) })
            }
            .speicherMeldung($meldung)
            .rueckfrage($frage, meldung: $meldung, modell: modell)
            .sensoryFeedback(.success, trigger: gewaehlt)
            .task(id: PlatzhalterAbstimmung.verweis(platzhalter).map { $0.chat + "/" + $0.nachricht }) {
                if let v = PlatzhalterAbstimmung.verweis(platzhalter) { stimmen.hoeren(chat: v.chat, nachricht: v.nachricht) } else { stimmen.stoppen() }
            }
            .onDisappear { stimmen.stoppen() }
        }
        .bereich()
    }

    /// Alternative: Nummer (führend/gewählt in Akzent), Name, Weg; rechts „Gewählt“ oder ×
    private func alternativeZeile(_ o: Ort, nummer: Int) -> some View {
        let gew = istGewaehlt(o)
        let vorne = gew || abstimmung?.fuehrend == o.id
        return HStack(spacing: 0) {
            NavigationLink {
                OrtInhalt(reise: reise, ort: o, tag: tag)
            } label: {
                HStack(spacing: 12) {
                    Text("\(nummer)")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(vorne ? Farbe.aufAkzent : Farbe.leise)
                        .frame(width: 30, height: 30)
                        .background(vorne ? AnyShapeStyle(Farbe.akzent) : AnyShapeStyle(Farbe.feld), in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text(o.name.isEmpty ? "Ort" : o.name).font(.system(size: 16, weight: .medium)).foregroundStyle(Farbe.text)
                        let u = unterzeile(o)
                        if !u.isEmpty { Text(u).font(.system(size: 14)).foregroundStyle(Farbe.leise).lineLimit(2) }
                    }
                    Spacer(minLength: 6)
                }
                .padding(.leading, 16)
                .padding(.vertical, 11)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if gew {
                Label("Gewählt", systemImage: "checkmark")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(Farbe.akzent)
                    .padding(.trailing, 16)
            } else if kannAendern {
                Button {
                    reiseAendern(.platzhalterAlternative(platzhalter: platzhalter.id, ort: o.id), modell, frage: $frage, meldung: $meldung)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Farbe.leise)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.trailing, 6)
                .accessibilityLabel("\(o.name) entfernen")
            }
        }
    }

    /// „+ Alternative hinzufügen“ mit Gemerkt und Suche rechts (Web `.plh-addr`)
    private var hinzuZeile: some View {
        HStack(spacing: 0) {
            Button { gemerktOffen = true } label: {
                HStack(spacing: 12) {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Farbe.akzent)
                        .frame(width: 30, height: 30)
                        .background(Farbe.akzent.opacity(0.12), in: Circle())
                    Text("Alternative hinzufügen").font(.system(size: 16, weight: .medium)).foregroundStyle(Farbe.akzent)
                        .lineLimit(1).minimumScaleFactor(0.85) // Web `.plh-addr`: eine Zeile
                    Spacer(minLength: 4)
                }
                .padding(.leading, 16)
                .padding(.vertical, 11)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button { gemerktOffen = true } label: { quellSymbol("bookmark") }
                .buttonStyle(.plain).accessibilityLabel("Aus Gemerkt")
                .disabled(gemerktFrei.isEmpty).opacity(gemerktFrei.isEmpty ? 0.4 : 1)
            Button { sucheOffen = true } label: { quellSymbol("magnifyingglass") }
                .buttonStyle(.plain).accessibilityLabel("Suchen")
            Button { karteOffen = true } label: { quellSymbol("map") }
                .buttonStyle(.plain).accessibilityLabel("Auf der Karte")
                .padding(.trailing, 6)
        }
    }

    private func quellSymbol(_ s: String) -> some View {
        Image(systemName: s)
            .font(.system(size: 17, weight: .light))
            .foregroundStyle(Farbe.leise)
            .frame(width: 38, height: 44)
            .contentShape(Rectangle())
    }

    /// Gemerkte Orte, die noch keine Alternative sind
    private var gemerktFrei: [Ort] {
        let da = Set(reise.alternativen(platzhalter.id).map(\.id))
        return GemerktBlatt.liste(reise, tag).filter { !da.contains($0.id) }
    }

    /// Gesuchter Ort wird Alternative: gibt es ihn schon (gleicher Name, unter 80 m), diesen nehmen, sonst als gemerkt anlegen
    private func alternativeAusSuche(_ t: OrtTreffer) {
        guard let modell else { return }
        let kurz: (String) -> String = { String($0.lowercased().filter { $0.isLetter || $0.isNumber }.prefix(8)) }
        let ziel = Lage(breite: t.breite, laenge: t.laenge)
        let sid = platzhalter.id
        if let da = reise.orte.values.first(where: { o in
            guard !o.istPlatzhalter, let la = o.breite, let lo = o.laenge else { return false }
            return Lage(breite: la, laenge: lo).entfernung(ziel) < 80 && kurz(o.name) == kurz(t.name)
        }) {
            let w = da.unterortVon ?? da.id
            if reise.alternativen(sid).contains(where: { $0.id == w }) { meldung = "\(da.name) ist schon Alternative."; return }
            reiseAendern(.platzhalterAlternative(platzhalter: sid, ort: w), modell, frage: $frage, meldung: $meldung)
            return
        }
        let id = ReiseBearbeiten.neueId()
        let anlegen = ReiseAenderung.ortAnlegen(id: id, eintrag: JSONWert(beliebig: t.placesEintrag), tag: nil)
        Task {
            if let m = await modell.aendern(anlegen) { meldung = m; return }
            meldung = await modell.aendern(.platzhalterAlternative(platzhalter: sid, ort: id))
        }
    }

    private func waehlen(_ o: Ort) {
        guard let modell else { return }
        let a = ReiseAenderung.platzhalterWaehlen(platzhalter: platzhalter.id, ort: o.id, neueId: ReiseBearbeiten.neueId("v"))
        let lief = abstimmung?.laeuft == true ? PlatzhalterAbstimmung.verweis(platzhalter) : nil
        let vonMir = abstimmung?.von == modell.ich
        let name = platzhalter.name, ich = modell.ich
        Task {
            if let m = await modell.aendern(a) { meldung = m; return }
            if let v = lief {
                await PlatzhalterStimmen.uebernommen(chat: v.chat, nachricht: v.nachricht, ich: ich, vonMir: vonMir, platzhalter: name, auswahl: o.name)
            }
        }
    }

    private func istGewaehlt(_ o: Ort) -> Bool {
        guard let g = gewaehlt else { return false }
        return g == o.id || reise.orte[g]?.unterortVon == o.id
    }

    private func unterzeile(_ o: Ort) -> String {
        var t: [String] = []
        if let a = abstimmung, a.laeuft {
            let n = a.stimmen[o.id] ?? 0
            if a.fuehrend == o.id { t.append("Meiste Stimmen") }
            t.append(n == 1 ? "1 Stimme" : "\(n) Stimmen")
        }
        if let b = bezug, let la = o.breite, let lo = o.laenge {
            let m = b.lage.entfernung(Lage(breite: la, laenge: lo))
            t.append("\(Wegart.fuss.minuten(m)) Min. zu Fuß")
        } else if let k = KategorieName.text(o) { t.append(k) }
        return t.joined(separator: " · ")
    }
}

/// „Auf der Karte“ beim Platzhalter (Web `slotmap`: Gemerkt-Ebene an, Ort antippen, „Als Alternative für …“).
/// Am iPhone als eigener Bereich mit Karte: gemerkte Orte als Punkte, Stopps des Tages zur Orientierung,
/// dazu Cafés, Lokale und Sehenswertes der Grundkarte. Antippen wählt, unten „Als Alternative für …“ übernimmt.
struct AlternativeKarteBlatt: View {
    let reise: Reise
    let tag: String
    /// gemerkte Orte, die noch keine Alternative sind
    let orte: [Ort]
    /// Name des Platzhalters („Abendessen“)
    let fuer: String
    let gemerkt: (Ort) -> Void
    let ort: (OrtTreffer) -> Void

    private enum Wahl: Equatable {
        case gemerkt(Ort)
        case karte(OrtTreffer)
        var name: String { switch self { case .gemerkt(let o): o.name; case .karte(let t): t.name } }
        var id: String { switch self { case .gemerkt(let o): o.id; case .karte(let t): t.id } }
    }

    @Environment(\.dismiss) private var schliessen
    @State private var steuerung = KartenSteuerung()
    @State private var wahl: Wahl?

    private var tagNummer: Int { reise.tage.first { $0.schluessel == tag }?.nummer ?? 1 }

    private var inhalt: KartenInhalt {
        var i = KartenInhalt()
        i.stopps = reise.echteStopps(tag).enumerated().compactMap { n, o in
            guard let la = o.breite, let lo = o.laenge else { return nil }
            return .init(id: "s|" + o.id, nummer: n + 1, farbe: Farbe.tagHex(tagNummer), erledigt: reise.erledigt(o.id), lage: .init(breite: la, laenge: lo))
        }
        i.punkte = orte.compactMap { o in
            guard let la = o.breite, let lo = o.laenge else { return nil }
            return .init(id: o.id, farbe: Farbe.tagHex(tagNummer), erledigt: false, lage: .init(breite: la, laenge: lo))
        }
        if case .gemerkt(let o)? = wahl { i.gewaehlt = o.id }
        return i
    }

    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: "Auf der Karte", untertitel: orte.isEmpty ? "Ort der Karte antippen" : "Gemerkten Ort oder Ort der Karte antippen")
            MapLibreKarte(inhalt: inhalt, steuerung: steuerung,
                          stoppGetippt: { id in
                              if let id, let o = orte.first(where: { $0.id == id }) { wahl = .gemerkt(o) } else { wahl = nil }
                          },
                          orteZeigen: true,
                          ortGetippt: { name, la, lo, kat in
                              wahl = .karte(OrtTreffer(id: "poi|\(la)|\(lo)", name: name, adresse: "", breite: la, laenge: lo, kategorie: kat))
                          })
                .task {
                    steuerung.rand = UIEdgeInsets(top: 50, left: 40, bottom: 50, right: 40)
                    let p = (inhalt.punkte.map(\.lage) + inhalt.stopps.map(\.lage)).map { CLLocationCoordinate2D(latitude: $0.breite, longitude: $0.laenge) }
                    if !p.isEmpty { steuerung.zeigen(p) }
                    else if let u = GemerktBlatt.umgebung(reise, tag) { steuerung.fliegen(zu: u.center, meter: 3_000) }
                }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .padding(.horizontal, 16).padding(.bottom, 8)
            VStack(spacing: 8) {
                Text(wahl?.name ?? "Noch nichts gewählt")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(wahl == nil ? Farbe.leise : Farbe.text)
                    .lineLimit(1)
                    .contentTransition(.opacity)
                HauptAktion(titel: "Als Alternative für „\(fuer)“", symbol: "plus") {
                    switch wahl {
                    case .gemerkt(let o)?: gemerkt(o)
                    case .karte(let t)?: ort(t)
                    case nil: return
                    }
                    schliessen()
                }
                .disabled(wahl == nil)
                .opacity(wahl == nil ? 0.5 : 1)
            }
            .animation(.smooth(duration: 0.2), value: wahl?.id)
            .padding(.horizontal, 16).padding(.bottom, 8)
        }
        .bereich(nurHoch: true)
        .sensoryFeedback(.selection, trigger: wahl?.id)
    }
}
