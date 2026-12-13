import SwiftUI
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
    @State private var loeschenFrage = false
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
        let nachId = Dictionary(uniqueKeysWithValues: alt.map { ($0.id, $0) })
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

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    kopf
                    let alt = alternativenListe
                    if alt.isEmpty {
                        Insel {
                            Text("Noch keine Alternative")
                                .font(.system(size: 14.5)).foregroundStyle(Farbe.leise)
                                .frame(maxWidth: .infinity).padding(.vertical, 22)
                        }
                    } else {
                        Insel {
                            ForEach(Array(alt.enumerated()), id: \.element.id) { i, o in
                                if i > 0 { InselLinie() }
                                HStack(spacing: 0) {
                                NavigationLink {
                                    OrtInhalt(reise: reise, ort: o, tag: tag)
                                } label: {
                                    InselZeile(titel: o.name, unter: unterzeile(o)) {
                                        ZStack {
                                            SymbolKreis(symbol: Kategorie.symbol(o))
                                            if istGewaehlt(o) {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .font(.system(size: 15))
                                                    .foregroundStyle(.white, Farbe.akzent)
                                                    .offset(x: 12, y: 11)
                                            }
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                                .contextMenu {
                                    if kannAendern && !istGewaehlt(o) {
                                        Button(role: .destructive) {
                                            reiseAendern(.platzhalterAlternative(platzhalter: platzhalter.id, ort: o.id), modell, frage: $frage, meldung: $meldung)
                                        } label: { Label("Als Alternative entfernen", systemImage: "minus.circle") }
                                    }
                                }
                                if kannAendern && !istGewaehlt(o) && (reise.tag(von: platzhalter.id) != nil || gewaehlterStopp != nil) {
                                    Button { waehlen(o) } label: {
                                        Text("Wählen")
                                            .font(.system(size: 13.5, weight: .semibold))
                                            .foregroundStyle(Farbe.akzent)
                                            .padding(.horizontal, 12)
                                            .frame(height: 30)
                                            .background(Farbe.feld, in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                    .padding(.trailing, 14)
                                    .accessibilityLabel("\(o.name) wählen")
                                }
                                }
                            }
                        }
                    }
                    if kannAendern {
                        HStack(spacing: 22) {
                            Button { gemerktOffen = true } label: { BeschrifteterKnopf(symbol: "bookmark", text: "Aus Gemerkt", zahl: gemerktFrei.count) }
                                .disabled(gemerktFrei.isEmpty)
                                .opacity(gemerktFrei.isEmpty ? 0.5 : 1)
                            Button { sucheOffen = true } label: { BeschrifteterKnopf(symbol: "magnifyingglass", text: "Ort suchen") }
                        }
                        .buttonStyle(.plain)
                        .frame(maxWidth: .infinity)
                        .padding(.top, 4)
                    } else {
                        NurLesenHinweis(text: "Wählen und Tauschen gehen nur für Mitreisende. Abstimmen geht im Reisechat.")
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }
            .navigationTitle(platzhalter.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if kannAendern, let g = gewaehlterStopp {
                    Button {
                        reiseAendern(.platzhalterZurueck(ort: g), modell, frage: $frage, meldung: $meldung)
                    } label: {
                        Label("Zurück zum Platzhalter", systemImage: "circle.dashed")
                            .font(.system(size: 16.5, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 30)
                    }
                    .buttonStyle(.glass)
                    .controlSize(.large)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 8)
                } else if kannAendern {
                    Button(role: .destructive) { loeschenFrage = true } label: {
                        Text("Platzhalter löschen")
                            .font(.system(size: 16.5, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 30)
                    }
                    .buttonStyle(.glass)
                    .tint(Farbe.loeschen)
                    .controlSize(.large)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 8)
                }
            }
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
            .speicherMeldung($meldung)
            .rueckfrage($frage, meldung: $meldung, modell: modell)
            .sensoryFeedback(.success, trigger: gewaehlt)
            .task(id: PlatzhalterAbstimmung.verweis(platzhalter).map { $0.chat + "/" + $0.nachricht }) {
                if let v = PlatzhalterAbstimmung.verweis(platzhalter) { stimmen.hoeren(chat: v.chat, nachricht: v.nachricht) } else { stimmen.stoppen() }
            }
            .onDisappear { stimmen.stoppen() }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var kopf: some View {
        let n = reise.alternativen(platzhalter.id).count
        let tagNr = reise.tage.first { $0.schluessel == tag }?.nummer ?? 1
        return HStack(spacing: 12) {
            Image(systemName: Self.symbol(platzhalter))
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Farbe.tag(tagNr))
                .frame(width: 40, height: 40)
                .overlay(Circle().strokeBorder(Farbe.tag(tagNr), style: StrokeStyle(lineWidth: 1.8, dash: [3.4, 3])))
            VStack(alignment: .leading, spacing: 2) {
                Text("Platzhalter · Tag \(tagNr)" + (reise.uhrzeit(platzhalter.id).map { " · \($0)" } ?? ""))
                    .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                Text(n == 0 ? "Keine Alternative" : n == 1 ? "1 Alternative" : "\(n) Alternativen")
                    .font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                if let a = abstimmung, a.laeuft {
                    Text(a.abgestimmt == 1 ? "Abstimmung läuft · 1 Person hat abgestimmt" : "Abstimmung läuft · \(a.abgestimmt) haben abgestimmt")
                        .font(.system(size: 13)).foregroundStyle(Farbe.akzent)
                }
            }
            Spacer()
        }
        .padding(.horizontal, 4)
        .padding(.top, 6)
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
        if istGewaehlt(o) { t.append("Gewählt") }
        if let a = abstimmung, a.laeuft {
            let n = a.stimmen[o.id] ?? 0
            if a.fuehrend == o.id { t.append("Meiste Stimmen") }
            t.append(n == 1 ? "1 Stimme" : "\(n) Stimmen")
        }
        if let b = bezug, let la = o.breite, let lo = o.laenge {
            let m = b.lage.entfernung(Lage(breite: la, laenge: lo))
            t.append("\(Wegart.fuss.minuten(m)) Min. zu Fuß von \(b.name)")
        } else if let k = KategorieName.text(o) { t.append(k) }
        return t.joined(separator: " · ")
    }
}
