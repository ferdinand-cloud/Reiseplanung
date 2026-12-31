import SwiftUI
import MapKit
import UIKit
import YovamoKern

/// Eine Nachricht: Blase (eigene rechts in Akzentblau, fremde links grau), darüber Name (Gruppen) und Zitat,
/// Anhänge als Karten, darunter Reaktionen; Uhrzeit und Häkchen in jeder eigenen Blase („Weiche Folge“, 25.12.2026).
/// Equatable: Ändert sich am Gespräch etwas anderes (Scrollstand, Knopf „Nach unten“, Entwurf), bleibt die Blase stehen.
/// Die Schließung `aktion` zählt nicht mit (SwiftUI kann Schließungen nicht vergleichen und zeichnete sonst jede sichtbare
/// Blase bei jedem Neuzeichnen des Chats neu; Apple „Understanding and improving SwiftUI performance“ › closures).
/// Daten aus `modell` (Namen, Profilbilder) zeichnen die Blase über Observation weiterhin neu.
struct NachrichtZeile: View, Equatable {
    nonisolated static func == (a: NachrichtZeile, b: NachrichtZeile) -> Bool {
        MainActor.assumeIsolated {
            a.nachricht == b.nachricht && a.eigen == b.eigen && a.ende == b.ende && a.anfang == b.anfang && a.absender == b.absender
                && a.cid == b.cid && a.kannSchreiben == b.kannSchreiben && a.haken == b.haken
                && a.fixiert == b.fixiert && a.status == b.status && a.modell === b.modell && a.gesucht == b.gesucht
                && a.zitatWeg == b.zitatWeg && a.einzeln == b.einzeln
        }
    }

    let nachricht: ChatNachricht
    let eigen: Bool
    let ende: Bool
    let absender: Bool
    let cid: String
    let kannSchreiben: Bool
    let haken: ChatLogik.Haken
    let modell: ChatModell
    let aktion: (NachrichtAktion) -> Void
    var fixiert = false
    /// letzte eigene Nachricht: Hinweis „Wird gesendet, sobald Netz da ist“ darunter, solange sie wartet
    var status = false
    /// erste Blase ihrer Folge (sonst kleine Ecke oben zur Seite des Absenders)
    var anfang = true
    /// Vorschaubild der zitierten Nachricht (Foto), rechts im Zitat wie WhatsApp
    var zitatVorschau: String?
    /// zitierte Nachricht wurde für alle gelöscht: „Nachricht gelöscht“ statt ihres Texts (Ferdinand 25.12.2026)
    var zitatWeg = false
    /// gewählter Treffer der Suche im Chat: Rahmen um die Blase (wie Web `.chs-cur`)
    var gesucht = false
    /// einzeln gezeigt (Halten-Ebene, Nachrichteninfo): rundum rund, ohne Folge
    var einzeln = false
    @Environment(\.chatAussehen) private var aussehen
    @Environment(\.nachrichtHalten) private var halten
    @State private var rahmenSpeicher = RahmenSpeicher()

    private var m: ChatNachricht { nachricht }
    private var folge: BlasenFolge { einzeln ? BlasenFolge() : BlasenFolge(vor: !anfang, nach: !ende) }
    /// Zitat, Fotos, Sprache und Text in einer Blase (WhatsApp, 17.12.2026), solange keine Karte dabei ist
    private var eine: Bool { ChatLogik.eineBlase(m) }
    /// Uhrzeit in jeder Blase (Ferdinand 17.12.2026, Karte)
    private var zeit: String { ChatLogik.uhrzeit(m.at) }
    /// Mitglieder für „von n von m geöffnet“ (Zweier-Chat aus der Kennung)
    private var einmalMitglieder: [String] {
        modell.chat(cid)?.mitglieder ?? cid.split(separator: "_").map(String.init)
    }

    private var inhaltsBlase: some View {
        InhaltsBlase(
            eigen: eigen,
            zitatTitel: m.antwortAuf.map { ChatLogik.zitatName($0, ich: modell.ich, name: modell.name) },
            zitatText: zitatWeg ? "Nachricht gelöscht" : m.antwortAuf?.text ?? "", zitatVorschau: zitatVorschau,
            album: m.album,
            cid: cid,
            sprache: m.sprache.map { AnyView(SprachBlase(cid: cid, nachricht: m.id, vo: $0, eigen: eigen, von: m.von, name: modell.name(m.von),
                                                         zeit: m.text.isEmpty ? zeit : "", personen: modell.personen,
                                                         mitHintergrund: false, mehr: { halten?(m, rahmenSpeicher.rahmen) })) },
            text: m.text, erwaehnt: Array(m.erwaehnungen.values), zeit: zeit,
            zitatTippen: { if let r = m.antwortAuf { aktion(.zitat(r.id)) } },
            albumTippen: { aktion(.album($0)) })
        .overlay {
            if gesucht { BlasenForm(eigen: eigen, folge: folge).stroke(Farbe.akzent.opacity(0.55), lineWidth: 2.5) }
        }
        // Weiterleiten-Kreis neben Fotos (WhatsApp)
        .overlay(alignment: eigen ? .leading : .trailing) {
            if !m.album.isEmpty {
                Button { aktion(.fotoWeiterleiten) } label: {
                    Image(systemName: "arrowshape.turn.up.right.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(Farbe.text.opacity(0.75))
                        .frame(width: 34, height: 34)
                        .glassEffect(.regular.interactive(), in: .circle)
                }
                .buttonStyle(FlaechenStil())
                .accessibilityLabel("Foto weiterleiten")
                .offset(x: eigen ? -46 : 46)
            }
        }
    }

    /// Kopf des Halten-Menüs wie die Web-App: „So., 13. Dez., 11:01“
    static func menueDatum(_ ms: Int64) -> String {
        menueFormat.string(from: Date(timeIntervalSince1970: TimeInterval(ms) / 1000))
    }
    /// einmal gebaut statt je Zeile und Neuzeichnen (Halten-Menü wird mit der Zeile aufgebaut)
    private static let menueFormat: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateFormat = "EEE, d. MMM, HH:mm"
        return f
    }()

    var body: some View {
        VStack(alignment: eigen ? .trailing : .leading, spacing: 4) {
            if absender {
                Text(modell.name(m.von))
                    .font(.caption)
                    .foregroundStyle(Farbe.leise)
                    .padding(.horizontal, 12)
                    .padding(.top, 6)
            }
            if m.geloescht {
                // für alle gelöscht (19.12.2026, ChatAuswahl.swift): nur der Hinweis
                GeloeschtBlase(eigen: eigen, zeit: zeit)
            }
            if m.weitergeleitet {
                Label("Weitergeleitet", systemImage: "arrowshape.turn.up.right")
                    .font(.caption2)
                    .foregroundStyle(Farbe.leise)
                    .padding(.horizontal, 8)
            }
            if !eine, let r = m.antwortAuf {
                // mit Karte (Ort, Tag …): Zitat als eigene kleine Blase darüber
                Button { aktion(.zitat(r.id)) } label: {
                    ZitatKasten(titel: ChatLogik.zitatName(r, ich: modell.ich, name: modell.name), text: zitatWeg ? "Nachricht gelöscht" : r.text, eigen: eigen,
                                vorschau: zitatVorschau, dunkel: aussehen.hintergrund.dunkel)
                        .padding(4)
                        .frame(maxWidth: 260)
                        .background(eigen ? aussehen.blasenFarbe : Farbe.feld, in: .rect(cornerRadius: 14))
                        .fixedSize(horizontal: true, vertical: false)
                }
                .buttonStyle(.plain)
            }
            if let s = m.story {
                VStack(alignment: eigen ? .trailing : .leading, spacing: 4) {
                    Text(s.besitzer == modell.ich ? "Antwort auf deine Story" : eigen ? "Antwort auf \(modell.name(s.besitzer))s Story" : "Antwort auf eine Story")
                        .font(.caption2).foregroundStyle(Farbe.leise)
                    if !s.vorschau.isEmpty {
                        DatenBild(datenURL: s.vorschau).frame(width: 90, height: 160).clipShape(.rect(cornerRadius: 12))
                    }
                }
            }
            if let e = ChatGrossEmoji.liste(m) {
                // nur 1–3 Emojis: groß ohne Blase, bewegt (GrossEmoji.swift)
                GrossEmojiBlase(emojis: e, nachricht: m.id, zeit: zeit, eigen: eigen, gesucht: gesucht)
            } else if eine && (m.antwortAuf != nil || !m.album.isEmpty || m.sprache != nil || !m.text.isEmpty) {
                inhaltsBlase
            }
            if !eine && !m.album.isEmpty { AlbumRaster(bilder: m.album, cid: cid) { aktion(.album($0)) } }
            if let b = m.bild {
                Button { aktion(.bild) } label: {
                    DatenBild(datenURL: b).frame(width: 220, height: 220).clipShape(.rect(cornerRadius: 16))
                }
                .buttonStyle(.plain)
            }
            if let u = m.umfrage {
                UmfrageKarte(umfrage: u, modell: modell, kannAbstimmen: kannSchreiben,
                             kannBeenden: kannSchreiben && !u.beendet && (eigen || u.platzhalter), aktion: aktion)
            }
            if let f = m.foto { FotoKarte(foto: f) }
            if let o = m.ort { OrtKarteKlein(ort: o) { aktion(.ort(o)) } }
            if let a = m.ankunft { AnkunftKarte(ankunft: a) }
            if let t = m.tag { TagKarte(tag: t, roh: m.tagRoh, von: m.von, vonName: modell.name(m.von), kannUebernehmen: kannSchreiben) }
            if let r = m.reise { ReiseKarte(reise: r) }
            if let k = m.kontakt { KontaktKarte(kontakt: k, modell: modell) }
            if let d = m.dokument { DokumentKarte(dokument: d) { aktion(.dokument(d)) } }
            if let e = m.einmal {
                // Foto zur Einmalansicht (ChatEinmal.swift): nur Symbol und Zustand, nie ein Bild
                EinmalBlase(zustand: ChatEinmal.zustand(e, von: m.von, ich: modell.ich, mitglieder: einmalMitglieder),
                            eigen: eigen, zeit: zeit) { aktion(.einmal) }
            }
            if !eine, let v = m.sprache { SprachBlase(cid: cid, nachricht: m.id, vo: v, eigen: eigen, von: m.von, name: modell.name(m.von), zeit: zeit, personen: modell.personen,
                                                                  mehr: { halten?(m, rahmenSpeicher.rahmen) }) }
            if !eine && !m.text.isEmpty {
                BlasenText(text: m.text, zeit: zeit, farbe: eigen ? aussehen.aufEigen : (aussehen.hintergrund.dunkel ? .white : Farbe.text), gross: aussehen.gross,
                           erwaehnt: Array(m.erwaehnungen.values))
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                    .background(eigen ? aussehen.blasenFarbe : (aussehen.hintergrund.dunkel ? Color.white.opacity(0.14) : Farbe.feld),
                                in: BlasenForm(eigen: eigen, folge: folge))
            } else if !eine && m.sprache == nil && m.einmal == nil {
                // Karte ohne Text: Uhrzeit klein darunter (WhatsApp zeigt sie in der Karte)
                // eigene Karte: Häkchen daneben
                ZeitMitHaken(zeit: zeit).font(.caption2.monospacedDigit()).padding(.horizontal, 6)
            }
            if !m.reaktionen.isEmpty {
                // Antippen (chrxtap): wer hat reagiert, eigene entfernen, selbst reagieren
                Menu {
                    Section("Reaktionen") {
                        ForEach(m.reaktionen.sorted { ($0.key == modell.ich ? "" : modell.name($0.key)) < ($1.key == modell.ich ? "" : modell.name($1.key)) },
                                id: \.key) { u, e in
                            Text("\(e)  \(u == modell.ich ? "Du" : modell.name(u))")
                        }
                    }
                    if kannSchreiben {
                        if let mein = m.reaktionen[modell.ich] {
                            Button("Deine Reaktion entfernen", systemImage: "xmark") { aktion(.reagieren(mein)) }
                        }
                        ControlGroup {
                            ForEach(Reaktionswahl.shared.standard, id: \.self) { e in
                                Button { aktion(.reagieren(e)) } label: { Text(e) }
                            }
                        }
                        .controlGroupStyle(.palette)
                    }
                } label: {
                    Reaktionen(rx: m.reaktionen, ich: modell.ich)
                }
                .buttonStyle(.plain)
                .padding(.top, -8)
                .accessibilityHint("Zeigt, wer reagiert hat")
            }
            // Häkchen stehen seit 25.12.2026 (Entwurf A) neben der Uhrzeit in jeder eigenen Blase (`ZeitMitHaken`), nicht mehr
            // unter der Folge. Darunter bleibt nur der Hinweis, solange die letzte eigene Nachricht auf Netz wartet.
            if status && haken == .wartet {
                Text("Wird gesendet, sobald Netz da ist")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(Farbe.leise)
                    .padding(.horizontal, 6)
                    .padding(.bottom, 4)
            } else if ende {
                Color.clear.frame(height: 6)
            }
        }
        .frame(maxWidth: 300, alignment: eigen ? .trailing : .leading)
        .frame(maxWidth: .infinity, alignment: eigen ? .trailing : .leading)
        // Halten: eigene Ebene wie WhatsApp (NachrichtHalten.swift) statt contextMenu – Reaktionen als eigene Kapsel
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { rahmenSpeicher.rahmen = $0 }
        .onAppear { NachrichtRahmen.dazu(rahmenSpeicher, cid: cid, id: m.id) }
        // gleichzeitig, damit auch Fotos, Karten und Zitate (eigene Knöpfe) gehalten werden können;
        // die Ebene erscheint mitten in der Berührung, dadurch löst der Knopf darunter nicht mehr aus
        .simultaneousGesture(LongPressGesture(minimumDuration: 0.35).onEnded { _ in halten?(m, rahmenSpeicher.rahmen) })
        .accessibilityAction(named: "Reagieren und mehr") { halten?(m, rahmenSpeicher.rahmen) }
        // Sprachnachricht: Abspielen und Tempo einzeln erreichbar (Mac-Prüfung 25.12.2026: zusammengefasst traf VoiceOver nur die
        // ganze Blase, das Tempo ließ sich nicht umschalten); alle anderen Nachrichten bleiben ein Element
        .accessibilityElement(children: m.sprache == nil ? .combine : .contain)
        // fixierte Nachricht: Stecknadel vor der Uhrzeit (ChatFixiertMarke.swift); VoiceOver/Tests lesen „Fixiert“ als Wert
        // dazu der Zustand der eigenen Nachricht (die Häkchen in der Blase sind für VoiceOver ausgeblendet)
        .accessibilityValue([fixiert ? "Fixiert" : "", m.geloescht ? "" : HakenZeichen.wort(haken)].filter { !$0.isEmpty }.joined(separator: ", "))
        .environment(\.nachrichtFixiert, fixiert)
        .environment(\.nachrichtHaken, m.geloescht ? .keiner : haken)
        .environment(\.blasenFolge, folge)
    }
}

/// ✓ gesendet · ✓✓ grau zugestellt · ✓✓ blau gelesen (wie RDTICK1/RDTICK2 in 08c-lesen.js)
struct HakenZeichen: View {
    let haken: ChatLogik.Haken
    /// gesendet/zugestellt/wartet (in der Blase: Schriftfarbe der Uhrzeit)
    var farbe: Color = Farbe.leise
    /// gelesen (in der eigenen Blase: hellblau, `ChatAussehen.hakenGelesen`)
    var gelesen: Color = Farbe.akzent

    /// Wort zum Zustand fürs Vorlesen und für Tests
    static func wort(_ h: ChatLogik.Haken) -> String {
        switch h {
        case .gelesen: "Gelesen"
        case .zugestellt: "Zugestellt"
        case .gesendet: "Gesendet"
        case .wartet: "Wird gesendet"
        case .keiner: ""
        }
    }

    var body: some View {
        if haken == .wartet {
            // Postausgang: kleine Uhr wie WhatsApp, bis der Server die Nachricht hat
            Image(systemName: "clock")
                .font(.system(size: 10, weight: .regular))
                .foregroundStyle(farbe)
                .frame(width: 16, height: 11)
                .accessibilityLabel("Wird gesendet")
        } else {
            HakenForm(doppelt: haken != .gesendet)
                .stroke(haken == .gelesen ? gelesen : farbe, style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .round))
                .frame(width: 16, height: 11)
                .accessibilityLabel(Self.wort(haken))
                .accessibilityIdentifier("chat-haken")
        }
    }
}

nonisolated private struct HakenForm: Shape {
    let doppelt: Bool
    func path(in r: CGRect) -> Path {
        let sx = r.width / 16, sy = r.height / 11
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x * sx, y: r.minY + y * sy) }
        var w = Path()
        if doppelt {
            w.move(to: p(1, 5.6)); w.addLine(to: p(4.3, 8.9)); w.addLine(to: p(10.9, 1.5))
            w.move(to: p(6.6, 7.7)); w.addLine(to: p(7.8, 8.9)); w.addLine(to: p(14.4, 1.5))
        } else {
            w.move(to: p(1.5, 5.8)); w.addLine(to: p(4.6, 8.9)); w.addLine(to: p(11, 1.5))
        }
        return w
    }
}

/// Reaktionen: häufigste zuerst, höchstens 3 Emojis, Zahl ab 2 (`chRxHTML`)
struct Reaktionen: View {
    let rx: [String: String]
    let ich: String
    var body: some View {
        var zahl: [String: Int] = [:]
        for e in rx.values { zahl[e, default: 0] += 1 }
        let reihe = zahl.keys.sorted { (zahl[$0]!, $1) > (zahl[$1]!, $0) }
        return HStack(spacing: 1) {
            Text(reihe.prefix(3).joined())
            if rx.count > 1 { Text("\(rx.count)").font(.caption).foregroundStyle(Farbe.leise).padding(.leading, 2) }
        }
        .font(.footnote)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(.regularMaterial, in: .capsule)
        .overlay(Capsule().stroke(rx[ich] != nil ? Farbe.akzent.opacity(0.5) : .clear, lineWidth: 1))
        .padding(.horizontal, 8)
    }
}

/// Raster wie iMessage: 1 groß, 2 nebeneinander, 3 = eins groß + zwei, ab 4 ein 2×2-Raster mit „+n“ (`chAlHTML`)
struct AlbumRaster: View {
    let bilder: [AlbumBild]
    /// Chat der Fotos: mit ihm zeigt die Kachel das große Foto vom Gerät statt der unscharfen Vorschau (19.12.2026)
    var cid = ""
    var ecke: CGFloat = 16
    let tippen: (String) -> Void
    static let breite: CGFloat = 240
    private var breite: CGFloat { Self.breite }

    var body: some View {
        let n = bilder.count
        let zeig = Array(bilder.prefix(4))
        Group {
            if n == 1, let b = zeig.first {
                // volle Breite im Seitenverhältnis des Fotos (hochkant schmal und hoch wie WhatsApp, Ferdinand 17.12.2026)
                kachel(b, 0).frame(width: breite, height: ChatLogik.einzelHoehe(breite: breite, bildBreite: b.breite, bildHoehe: b.hoehe))
            } else if n == 2 {
                HStack(spacing: 2) { ForEach(0..<2, id: \.self) { kachel(zeig[$0], $0).frame(width: (breite - 2) / 2, height: 160) } }
            } else if n == 3 {
                VStack(spacing: 2) {
                    kachel(zeig[0], 0).frame(width: breite, height: 150)
                    HStack(spacing: 2) { ForEach(1..<3, id: \.self) { kachel(zeig[$0], $0).frame(width: (breite - 2) / 2, height: 110) } }
                }
            } else {
                Grid(horizontalSpacing: 2, verticalSpacing: 2) {
                    GridRow { kachel(zeig[0], 0).frame(width: (breite - 2) / 2, height: (breite - 2) / 2) ; kachel(zeig[1], 1).frame(width: (breite - 2) / 2, height: (breite - 2) / 2) }
                    GridRow { kachel(zeig[2], 2).frame(width: (breite - 2) / 2, height: (breite - 2) / 2) ; kachel(zeig[3], 3).frame(width: (breite - 2) / 2, height: (breite - 2) / 2) }
                }
                .frame(width: breite)
            }
        }
        .clipShape(.rect(cornerRadius: ecke))
    }

    /// Kachel füllt den Rahmen, den der Aufrufer setzt. Früher `.aspectRatio(nil, .fit)` an einer flexiblen Fläche:
    /// SwiftUI nahm dafür 1:1 – das Foto stand quadratisch mitten im hohen Rahmen, oben und unten leer (FALLEN 7)
    private func kachel(_ b: AlbumBild, _ i: Int) -> some View {
        Button { tippen(b.id) } label: {
            Color.clear
                .overlay { AlbumKachelBild(cid: cid, bild: b) }
                .overlay {
                    if i == 3 && bilder.count > 4 {
                        ZStack {
                            Color.black.opacity(0.35)
                            Text("+\(bilder.count - 4)").font(.title3.weight(.semibold)).foregroundStyle(.white)
                        }
                    }
                }
                .clipped()
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Foto \(i + 1) von \(bilder.count) ansehen")
        .accessibilityIdentifier("album-\(b.id)")
    }
}

/// Rahmen der Anhang-Karten (Ort, Tag, Reise …): heller Hintergrund, abgerundet
private struct Karte<Inhalt: View>: View {
    @ViewBuilder let inhalt: Inhalt
    var body: some View {
        VStack(alignment: .leading, spacing: 6) { inhalt }
            .padding(12)
            .frame(width: 250, alignment: .leading)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Farbe.feld, lineWidth: 1))
    }
}

func kategorieSymbol(_ c: String) -> String {
    switch c {
    case "essen": return "fork.knife"
    case "cafe": return "cup.and.saucer"
    case "bar": return "wineglass"
    case "kultur": return "theatermasks"
    case "aussicht": return "binoculars"
    case "sight": return "building.columns"
    case "park": return "leaf"
    case "shop": return "bag"
    case "erlebnis": return "sparkles"
    case "hotel": return "bed.double"
    case "event": return "ticket"
    default: return "mappin"
    }
}

/// Bewertungen wie RATES in der Web-App
private func bewertungText(_ r: String) -> String? {
    ["1": "Outstanding", "2": "Must Have", "6": "Very Good", "3": "Nice", "4": "Okay", "7": "Not So Good", "8": "Bad"][r]
}

private func kopfZeile(_ symbol: String, _ titel: String) -> some View {
    HStack(spacing: 8) {
        Image(systemName: symbol)
            .font(.system(size: 13))
            .foregroundStyle(Farbe.leise)
            .frame(width: 24, height: 24)
            .background(Farbe.feld, in: .circle)
        Text(titel).font(.subheadline.weight(.semibold)).foregroundStyle(Farbe.text).lineLimit(2)
    }
}

struct OrtKarteKlein: View {
    let ort: GeteilterOrt
    let tippen: () -> Void
    @Environment(\.chatReisen) private var reisen

    /// Ort für „Merken“ (zMkBtn der Web-App) im Format von MerkenKnopf
    private var merkOrt: JSONWert {
        var o: [String: Any] = ["n": ort.name, "c": ort.kategorie]
        if let la = ort.breite, let lo = ort.laenge { o["la"] = la; o["lo"] = lo }
        if !ort.adresse.isEmpty { o["addr"] = ort.adresse }
        return JSONWert(beliebig: o)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !ort.vorschau.isEmpty {
                DatenBild(datenURL: ort.vorschau).frame(width: 250, height: 130).clipped()
            } else if let la = ort.breite, let lo = ort.laenge {
                // kleine Kartenvorschau wie ein Standort in iMessage (Vorschlag 2, Ferdinand 13.12.2026 20:39)
                OrtKartenBild(breite: la, laenge: lo)
                    .frame(width: 250, height: 120)
                    .accessibilityHidden(true)
            }
            VStack(alignment: .leading, spacing: 4) {
                kopfZeile(kategorieSymbol(ort.kategorie), ort.name)
                // wie chPlaceCard: „Kategorie · Adresse · Bewertung“, darunter rechts Merken und Karte als runde Knöpfe
                let unter = [ort.kategorie.isEmpty ? "" : Kategorie.name(ort.kategorie), ort.adresse, bewertungText(ort.bewertung) ?? ""]
                    .filter { !$0.isEmpty }.joined(separator: " · ")
                if !unter.isEmpty { Text(unter).font(.caption).foregroundStyle(Farbe.leise).lineLimit(2) }
                if ort.hatLage {
                    HStack(spacing: 8) {
                        if ChatTeilen.inReise(name: ort.name, breite: ort.breite, laenge: ort.laenge, reisen: reisen) != nil {
                            Label("In deiner Reise", systemImage: "checkmark")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Farbe.akzent)
                                .labelStyle(.titleAndIcon)
                        }
                        Spacer()
                        MerkenKnopf(ort: merkOrt) { rund("bookmark") }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Merken")
                        Button(action: tippen) { rund("map") }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Auf der Karte zeigen")
                    }
                    .padding(.top, 2)
                }
            }
            .padding(12)
        }
        .frame(width: 250, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Farbe.feld, lineWidth: 1))
        .clipShape(.rect(cornerRadius: 16))
        .contentShape(.rect(cornerRadius: 16))
        .onTapGesture { if ort.hatLage { tippen() } }
    }

    private func rund(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 14, weight: .light))
            .foregroundStyle(Farbe.leise)
            .frame(width: 32, height: 32)
            .background(Farbe.feld, in: .circle)
    }
}

/// Kartenbild (MKMapSnapshotter, kein lebendes Map im Verlauf) mit Stecknadel; je Ort und Farbschema zwischengespeichert
struct OrtKartenBild: View {
    let breite: Double
    let laenge: Double
    @Environment(\.colorScheme) private var schema
    @Environment(\.displayScale) private var massstab
    @State private var bild: UIImage?

    private static let speicher = NSCache<NSString, UIImage>()

    var body: some View {
        ZStack {
            Farbe.feld
            if let bild {
                Image(uiImage: bild).resizable().scaledToFill()
                Image(systemName: "mappin.circle.fill")
                    .font(.system(size: 26))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(.white, Farbe.akzent)
                    .shadow(color: .black.opacity(0.2), radius: 2, y: 1)
            }
        }
        .clipped()
        .task(id: "\(breite),\(laenge),\(schema == .dark)") { await laden() }
    }

    private func laden() async {
        let schluessel = "\(breite),\(laenge),\(schema == .dark)" as NSString
        if let b = Self.speicher.object(forKey: schluessel) { bild = b; return }
        let o = MKMapSnapshotter.Options()
        o.region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: breite, longitude: laenge),
                                      latitudinalMeters: 450, longitudinalMeters: 900)
        o.size = CGSize(width: 250, height: 120)
        o.scale = massstab
        o.traitCollection = UITraitCollection(userInterfaceStyle: schema == .dark ? .dark : .light)
        o.pointOfInterestFilter = .excludingAll
        guard let s = try? await MKMapSnapshotter(options: o).start() else { return }
        Self.speicher.setObject(s.image, forKey: schluessel)
        bild = s.image
    }
}

/// Geteilter Ort auf Apple Karten, als Bereich von unten
struct OrtKarte: View {
    let ort: GeteilterOrt
    @Environment(\.dismiss) private var schliessen
    var body: some View {
        NavigationStack {
            Group {
                if let b = ort.breite, let l = ort.laenge {
                    let p = CLLocationCoordinate2D(latitude: b, longitude: l)
                    Map(initialPosition: .region(MKCoordinateRegion(center: p, latitudinalMeters: 900, longitudinalMeters: 900))) {
                        Marker(ort.name, systemImage: kategorieSymbol(ort.kategorie), coordinate: p).tint(Farbe.akzent)
                    }
                }
            }
            .navigationTitle(ort.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }.tint(Farbe.text) }
            }
        }
        .presentationDetents([.medium, .large])
        .blattGrund()
    }
}

struct FotoKarte: View {
    let foto: GeteiltesFoto
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Group {
                if !foto.vorschau.isEmpty {
                    DatenBild(datenURL: foto.vorschau)
                } else if !foto.reise.isEmpty && !foto.foto.isEmpty {
                    FotoKachel(reise: foto.reise, foto: foto.foto, kante: 250)
                } else {
                    DatenBild(datenURL: "")
                }
            }
            .frame(width: 250, height: 190)
            .clipped()
            VStack(alignment: .leading, spacing: 2) {
                kopfZeile(kategorieSymbol(foto.kategorie), foto.name.isEmpty ? "Foto" : foto.name)
                if !foto.reiseName.isEmpty { Text(foto.reiseName).font(.caption).foregroundStyle(Farbe.leise) }
            }
            .padding(12)
        }
        .frame(width: 250, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
        .clipShape(.rect(cornerRadius: 16))
    }
}

struct TagKarte: View {
    let tag: GeteilterTag
    var roh: JSONWert? = nil
    var von = ""
    var vonName = ""
    var kannUebernehmen = false
    @Environment(\.chatReisen) private var reisen
    @State private var uebernehmen = false
    @State private var ortOffen: GeteilterOrt?

    var body: some View {
        Karte {
            HStack(spacing: 8) {
                Text("\(tag.nummer)")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(Farbe.tag(tag.nummer), in: .circle)
                Text(tag.gruppenName.isEmpty ? tag.titel : tag.gruppenName)
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Farbe.text).lineLimit(2)
            }
            let n = tag.stopps.count
            let km = tag.km > 0 ? (Einheiten.meilen ? Einheiten.meilenText(tag.km * 1000) : tag.km < 1 ? "\(Int(tag.km * 1000)) m" : String(format: "%.1f km", tag.km).replacingOccurrences(of: ".", with: ",")) : ""
            Text([tag.reiseName, n == 1 ? "1 Stopp" : "\(n) Stopps", km].filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.caption).foregroundStyle(Farbe.leise)
            VStack(alignment: .leading, spacing: 5) {
                ForEach(Array(tag.stopps.enumerated()), id: \.offset) { i, s in
                    // Stopp antippen = Ortskarte (chdystop)
                    Button { ortOffen = ChatTeilen.stoppOrt(roh, i) } label: {
                        HStack(spacing: 8) {
                            Text("\(i + 1)").font(.caption2.monospacedDigit()).foregroundStyle(Farbe.leise).frame(width: 16)
                            Image(systemName: kategorieSymbol(s.kategorie)).font(.caption).foregroundStyle(Farbe.leise).frame(width: 16)
                            Text(s.name).font(.footnote).foregroundStyle(Farbe.text).lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(ChatTeilen.stoppOrt(roh, i)?.breite == nil)
                }
            }
            .padding(.top, 2)
            // Tag übernehmen (chdytake): Stopps in einen eigenen Tag einplanen; Gruppe (chgrptake): Orte als Gruppe in eine Reise
            if kannUebernehmen, roh != nil, !reisen.filter({ !$0.istZiel && !$0.geloescht && !$0.abgeschlossen }).isEmpty {
                Button { uebernehmen = true } label: {
                    Label(tag.gruppenName.isEmpty ? "Tag übernehmen" : "Gruppe übernehmen",
                          systemImage: tag.gruppenName.isEmpty ? "calendar.badge.plus" : "square.stack.3d.up")
                        .font(.footnote.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .padding(.top, 4)
            }
        }
        .sheet(item: $ortOffen) { o in OrtKarte(ort: o) }
        .sheet(isPresented: $uebernehmen) {
            if let roh, !tag.gruppenName.isEmpty {
                GruppeUebernehmenBlatt(roh: roh, von: von, vonName: vonName,
                                       reisen: reisen.filter { !$0.istZiel && !$0.geloescht && !$0.abgeschlossen })
            } else if let roh {
                TagUebernehmenBlatt(roh: roh, von: von, vonName: vonName,
                                    reisen: reisen.filter { !$0.istZiel && !$0.geloescht && !$0.abgeschlossen })
            }
        }
    }
}

struct UmfrageKarte: View {
    let umfrage: Umfrage
    let modell: ChatModell
    var kannAbstimmen = false
    var kannBeenden = false
    var aktion: (NachrichtAktion) -> Void = { _ in }
    @State private var werOffen = false
    /// Rückfrage „Abstimmung beenden?“ hängt am Knopf „Beenden“ dieser Karte: iOS 26 zeigt sie als Blase mit Pfeil
    /// an der Ansicht, an der sie hängt (Ferdinand 19.12.2026, IMG_3517 – vorher an der ganzen Chatseite, Pfeil in der Mitte)
    @State private var endeFrage = false

    var body: some View {
        let z = umfrage.zaehlung
        let mein = Set(umfrage.stimmen[modell.ich] ?? [])
        let offen = kannAbstimmen && !umfrage.beendet
        Karte {
            // Kopf wie ch-pollh: feines blaues Symbol ohne Kreis, Frage fett
            HStack(spacing: 8) {
                Image(systemName: "chart.bar").font(.system(size: 14, weight: .light)).foregroundStyle(Farbe.akzent)
                Text(umfrage.frage.isEmpty ? "Abstimmung" : umfrage.frage).font(.body.weight(.semibold)).foregroundStyle(Farbe.text).lineLimit(3)
            }
            .padding(.bottom, 2)
            // Antworten wie chPollHTML: graue Kapsel, Füllung = Anteil der Stimmen, Bilder der Wählenden, Zahl
            ForEach(Array(umfrage.antworten.enumerated()), id: \.offset) { i, a in
                antwortZeile(a, stimmen: z[i], gewaehlt: mein.contains(a.schluessel), offen: offen)
            }
            HStack(spacing: 12) {
                Text(fussText)
                    .font(.caption).foregroundStyle(Farbe.leise)
                Spacer()
                if umfrage.teilnehmer > 0 {
                    Button("Stimmen ansehen") { werOffen = true }.font(.caption.weight(.semibold)).foregroundStyle(Farbe.text)
                }
                if kannBeenden {
                    Button("Beenden") { endeFrage = true }.font(.caption.weight(.semibold)).foregroundStyle(Farbe.text)
                        .confirmationDialog("Abstimmung beenden?", isPresented: $endeFrage, titleVisibility: .visible) {
                            Button("Beenden", role: .destructive) { aktion(.umfrageBeenden) }
                            Button("Abbrechen", role: .cancel) {}
                        } message: {
                            Text("Danach kann niemand mehr abstimmen.")
                        }
                }
            }
            .padding(.top, 2)
            // Reisechat (rcslottake/rctakeopen): führende Alternative direkt übernehmen oder eine auswählen und übernehmen
            if umfrage.platzhalter && !umfrage.beendet && kannAbstimmen && !umfrage.reise.isEmpty && !umfrage.platzhalterId.isEmpty,
               let erste = umfrage.nachStimmen.first {
                HStack(spacing: 8) {
                    if umfrage.teilnehmer > 0 {
                        Button("„\(erste.text)“ übernehmen") { aktion(.platzhalterUebernehmen(erste.schluessel, erste.text)) }
                            .buttonStyle(.bordered).controlSize(.small)
                            .lineLimit(1)
                    }
                    Menu("Auswählen und übernehmen") {
                        ForEach(umfrage.nachStimmen, id: \.schluessel) { a in
                            Button(a.text) { aktion(.platzhalterUebernehmen(a.schluessel, a.text)) }
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .controlSize(.small)
                }
                .padding(.top, 4)
            }
        }
        .sheet(isPresented: $werOffen) { StimmenAnsicht(umfrage: umfrage, modell: modell) }
    }

    private func antwortZeile(_ a: Umfrage.Antwort, stimmen: Int, gewaehlt: Bool, offen: Bool) -> some View {
        let anteil = umfrage.teilnehmer > 0 ? CGFloat(stimmen) / CGFloat(umfrage.teilnehmer) : 0
        let wer = umfrage.stimmen.filter { $0.value.contains(a.schluessel) }.map(\.key).sorted()
        return Button {
            if offen { aktion(.abstimmen(a.schluessel)) }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: gewaehlt ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 19, weight: .light))
                    .foregroundStyle(gewaehlt ? Farbe.akzent : Farbe.leise)
                Text(a.text).font(.subheadline).foregroundStyle(Farbe.text).multilineTextAlignment(.leading)
                Spacer(minLength: 4)
                if !wer.isEmpty {
                    HStack(spacing: -6) {
                        ForEach(wer.prefix(3), id: \.self) { u in
                            PersonBild(uid: u, personen: modell.personen, name: modell.name(u), groesse: 20)
                                .overlay(Circle().stroke(Color(uiColor: .systemBackground), lineWidth: 1.5))
                        }
                    }
                }
                Text("\(stimmen)").font(.subheadline.monospacedDigit()).foregroundStyle(Farbe.leise)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(alignment: .leading) {
                GeometryReader { g in
                    Rectangle().fill(Farbe.akzent.opacity(gewaehlt ? 0.22 : 0.12))
                        .frame(width: g.size.width * anteil)
                }
            }
            .background(Farbe.feld, in: .rect(cornerRadius: 12))
            .clipShape(.rect(cornerRadius: 12))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!offen)
        .accessibilityValue(gewaehlt ? "gewählt, \(stimmen) Stimmen" : "\(stimmen) Stimmen")
    }

    /// „2 Stimmen · Mehrfachauswahl · beendet“ (ch-pollf)
    private var fussText: String {
        var t = umfrage.teilnehmer == 1 ? "1 Stimme" : "\(umfrage.teilnehmer) Stimmen"
        if umfrage.mehrere { t += " · Mehrfachauswahl" }
        if umfrage.beendet { t += " · beendet" }
        return t
    }
}

/// Wer hat was gewählt (chPollWho)
struct StimmenAnsicht: View {
    let umfrage: Umfrage
    let modell: ChatModell
    @Environment(\.dismiss) private var schliessen

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(umfrage.antworten.enumerated()), id: \.offset) { _, a in
                    let wer = umfrage.stimmen.filter { $0.value.contains(a.schluessel) }.map(\.key)
                        .sorted { ($0 == modell.ich ? 0 : 1, modell.name($0)) < ($1 == modell.ich ? 0 : 1, modell.name($1)) }
                    Section("\(a.text) · \(wer.count == 1 ? "1 Stimme" : "\(wer.count) Stimmen")") {
                        if wer.isEmpty { Text("Noch niemand").foregroundStyle(Farbe.leise) }
                        ForEach(wer, id: \.self) { u in
                            HStack(spacing: 10) {
                                PersonBild(uid: u, personen: modell.personen, name: modell.name(u), groesse: 32)
                                Text(u == modell.ich ? "Du" : modell.name(u))
                            }
                        }
                    }
                }
            }
            .navigationTitle(umfrage.frage.isEmpty ? "Stimmen" : umfrage.frage)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }.tint(Farbe.text) } }
        }
        .presentationDetents([.medium, .large])
        .blattGrund()
    }
}

struct AnkunftKarte: View {
    let ankunft: Ankunft
    var body: some View {
        let art = ["walk": "zu Fuß", "bike": "mit dem Rad", "oepnv": "mit Bus und Bahn", "ferry": "mit der Fähre", "car": "mit dem Auto"][ankunft.art] ?? ""
        let uhr = Date(timeIntervalSince1970: Double(ankunft.at) / 1000).formatted(date: .omitted, time: .shortened)
        let zustand = ankunft.anzeige(jetzt: ChatLogik.jetztMs())   // 1 Std. nach der Ankunftszeit beendet (25.12.2026)
        let t1 = zustand == "arr" ? "Angekommen" : zustand == "end" ? "Unterwegs beendet" : "Ankunft \(uhr)"
        let ziel = ankunft.ziel.isEmpty ? "Ziel" : ankunft.ziel
        let t2 = zustand == "go" ? "Unterwegs zu \(ziel)\(art.isEmpty ? "" : " · \(art)")" : zustand == "arr" ? "\(ziel) · \(uhr)" : ziel
        Karte {
            kopfZeile(zustand == "arr" ? "checkmark" : "flag", t1)
            Text(t2).font(.caption).foregroundStyle(Farbe.leise)
        }
    }
}

struct ReiseKarte: View {
    let reise: GeteilteReise
    @Environment(\.chatReisen) private var reisen
    @Environment(\.reiseAufKarte) private var reiseAufKarte
    @State private var ansehen = false
    @State private var einladung: Bool?   // offen: true = als Beobachter
    @State private var meldung: String?
    @State private var laeuft = false

    /// Knopf wie chTripCard: Öffnen (Reise schon da) · Einladung ansehen · Ansehen
    private var lokal: Bool { reisen.contains { $0.id == reise.id } }
    private var knopf: String { lokal ? "Öffnen" : reise.istEinladung ? "Einladung ansehen" : "Ansehen" }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !reise.vorschau.isEmpty {
                DatenBild(datenURL: reise.vorschau).frame(width: 250, height: 120).clipped()
            }
            VStack(alignment: .leading, spacing: 4) {
                kopfZeile("suitcase", reise.name.isEmpty ? "Reise" : reise.name)
                let tage = reise.tage > 0 ? (reise.tage == 1 ? "1 Tag" : "\(reise.tage) Tage") : ""
                Text([reise.zeitraum, tage, reise.ziele.prefix(3).joined(separator: ", ")].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.caption).foregroundStyle(Farbe.leise)
                if reise.istEinladung {
                    Text(reise.rolle == "member" ? "Einladung zum Mitplanen" : "Einladung als Beobachter")
                        .font(.caption.weight(.medium)).foregroundStyle(Farbe.akzent)
                }
                Button { Task { await tippen() } } label: {
                    if laeuft { ProgressView().controlSize(.small) } else { Text(knopf).font(.footnote.weight(.semibold)) }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .padding(.top, 4)
                .disabled(laeuft)
            }
            .padding(12)
        }
        .frame(width: 250, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
        .clipShape(.rect(cornerRadius: 16))
        .sheet(isPresented: $ansehen) { ReiseMomentBlatt(reise: reise) }
        .confirmationDialog("Einladung zu „\(reise.name.isEmpty ? "Reise" : reise.name)“",
                            isPresented: Binding(get: { einladung != nil }, set: { if !$0 { einladung = nil } }),
                            titleVisibility: .visible, presenting: einladung) { b in
            Button("Annehmen") { Task { await antworten(b, annehmen: true) } }
            Button("Ablehnen", role: .destructive) { Task { await antworten(b, annehmen: false) } }
            Button("Abbrechen", role: .cancel) {}
        } message: { b in
            Text(b ? "Als Beobachter siehst du die Reise und kannst kommentieren." : "Als Mitreisende planst du die Reise mit.")
        }
        .alert(meldung ?? "", isPresented: Binding(get: { meldung != nil }, set: { if !$0 { meldung = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    /// chTripTap: offene Einladung → Annehmen/Ablehnen · eigene Reise → öffnen · Momentaufnahme → ansehen
    private func tippen() async {
        if reise.istEinladung {
            laeuft = true
            let o = await ReiseEinladung.offen(reise.id)
            laeuft = false
            if let o { einladung = o; return }
        }
        if lokal, let f = reiseAufKarte { f(reise.id, nil); return }
        if !reise.momentTage.isEmpty || reise.rolle == "view" { ansehen = true; return }
        meldung = "Diese Einladung gilt nicht mehr"
    }

    private func antworten(_ beobachter: Bool, annehmen: Bool) async {
        laeuft = true
        defer { laeuft = false }
        do {
            if annehmen { try await ReiseEinladung.annehmen(reise.id, beobachter: beobachter) } else { try await ReiseEinladung.ablehnen(reise.id, beobachter: beobachter) }
            meldung = annehmen ? "Einladung angenommen" : "Einladung abgelehnt"
        } catch {
            meldung = annehmen ? "Annehmen fehlgeschlagen" : "Ablehnen fehlgeschlagen"
        }
    }
}

/// Geteilter Kontakt: Tipp auf die ganze Karte öffnet das Profil (Ferdinand 20.12.2026, Web `chCtCard`/chct).
/// Ziel `ProfilZiel` hängt an der Wurzel des Chat-Stapels (`.profilZiele` in ChatSeite/ChatEinstiege): fremd → FremdesProfil,
/// eigenes → eigene Profilansicht; Zurück führt in den Chat.
struct KontaktKarte: View {
    let kontakt: GeteilterKontakt
    let modell: ChatModell
    var body: some View {
        let n = kontakt.name.isEmpty ? modell.name(kontakt.uid) : kontakt.name
        NavigationLink(value: ProfilZiel(uid: kontakt.uid)) {
            Karte {
                HStack(spacing: 10) {
                    PersonBild(uid: kontakt.uid, personen: modell.personen, name: n, groesse: 36)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(n).font(.subheadline.weight(.semibold)).foregroundStyle(Farbe.text)
                        Text("Yovamo-Profil").font(.caption).foregroundStyle(Farbe.leise)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Farbe.leise)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(kontakt.uid.isEmpty)
        .accessibilityLabel("Profil von \(n) öffnen")
        .onAppear { modell.personen.beobachten([kontakt.uid]) }
    }
}

struct DokumentKarte: View {
    let dokument: ChatDokument
    let tippen: () -> Void
    var body: some View {
        Button(action: tippen) {
            Karte {
                HStack(spacing: 10) {
                    Image(systemName: "doc.richtext")
                        .font(.system(size: 22, weight: .light))
                        .foregroundStyle(Farbe.loeschen)
                        .frame(width: 36, height: 44)
                        .background(Farbe.feld, in: .rect(cornerRadius: 6))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(dokument.name.isEmpty ? "Dokument" : dokument.name)
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Farbe.text).lineLimit(2)
                        Text("PDF" + (dokument.groesse > 0 ? " · " + ByteCountFormatter.string(fromByteCount: Int64(dokument.groesse), countStyle: .file) : ""))
                            .font(.caption).foregroundStyle(Farbe.leise)
                    }
                }
            }
        }
        .buttonStyle(FlaechenStil())
    }
}

/// Sprachnachricht wie WhatsApp (Ferdinand 17.12.2026): Abspielen links, Wellenform mit Punkt an der Abspielstelle,
/// darunter Dauer links und Uhrzeit rechts, rechts das Bild des Absenders mit kleinem Mikrofon. Tippen auf die Welle springt.
struct SprachBlase: View {
    let cid: String
    let nachricht: String
    let vo: Sprachnachricht
    let eigen: Bool
    var von = ""
    /// Name des Absenders für die Initiale, wenn er kein Profilbild hat (vorher fehlte er: „?“, Fehler 19.12.2026)
    var name = ""
    var zeit = ""
    var personen: ChatPersonen?
    var mitHintergrund = true
    /// VoiceOver-Aktion „Reagieren und mehr“ am Abspielknopf (die Blase ist hier kein einzelnes Element, siehe NachrichtZeile)
    var mehr: (() -> Void)?
    @Environment(\.chatAussehen) private var aussehen
    @Environment(\.blasenFolge) private var folge
    private var spieler: SprachSpieler { .shared }

    var body: some View {
        let aktiv = spieler.aktuell == nachricht
        let farbe: Color = eigen ? aussehen.aufEigen : (aussehen.hintergrund.dunkel ? .white : Farbe.text)
        let welle: Color = eigen ? aussehen.aufEigen : Farbe.akzent
        let anteil = aktiv && spieler.dauer > 0 ? min(1, spieler.zeit / spieler.dauer) : 0
        // feste Balkenzahl: jede Sprachnachricht gleich breit, Bild rechts rutscht nie über Welle und Uhrzeit (19.12.2026)
        let balken = ChatSprachWelle.angepasst(vo.welle)
        let breite = CGFloat(balken.count) * 4.5 - 2
        HStack(spacing: 10) {
            Button {
                spieler.umschalten(cid: cid, nachricht: nachricht, vo: vo, von: von)
            } label: {
                ZStack {
                    if spieler.laedt == nachricht {
                        ProgressView().tint(welle)
                    } else {
                        Image(systemName: aktiv && spieler.spielt ? "pause.fill" : "play.fill")
                            .font(.system(size: 22))
                    }
                }
                .frame(width: 32, height: 40)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(aktiv && spieler.spielt ? "Sprachnachricht anhalten" : "Sprachnachricht abspielen")
            .accessibilityAction(named: "Reagieren und mehr") { mehr?() }
            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .center, spacing: 2) {
                    ForEach(Array(balken.enumerated()), id: \.offset) { i, w in
                        let an = Double(i) / Double(max(1, balken.count)) < anteil
                        Capsule()
                            .fill(welle.opacity(an ? 1 : 0.45))
                            .frame(width: 2.5, height: 4 + CGFloat(w) * 2.2)
                    }
                }
                .frame(height: 26)
                // Punkt an der Abspielstelle (WhatsApp)
                .overlay(alignment: .leading) {
                    Circle().fill(welle).frame(width: 11, height: 11)
                        .offset(x: CGFloat(anteil) * breite - 5.5)
                }
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .local) { p in
                    guard aktiv else { return }
                    spieler.springen(anteil: Double(p.x / max(1, breite)))
                }
                HStack {
                    if let f = spieler.fehler[nachricht] {
                        Text(f)
                    } else {
                        Text(dauer(aktiv && spieler.zeit > 0 ? spieler.zeit : vo.dauer)).monospacedDigit()
                    }
                    Spacer(minLength: 8)
                    if !zeit.isEmpty { ZeitMitHaken(zeit: zeit, farbe: farbe.opacity(0.75), gelesen: aussehen.hakenGelesen).monospacedDigit() }
                }
                .font(.caption2)
                .foregroundStyle(farbe.opacity(0.75))
                .frame(width: max(breite, 120))
            }
            if aktiv {
                // Tempo an der Stelle des Bildes, solange die Nachricht läuft oder angehalten ist (wie WhatsApp)
                Button { spieler.tempoWeiter() } label: {
                    Text(ChatSprachWelle.tempoText(spieler.tempo))
                        .font(.system(size: 13, weight: .semibold)).monospacedDigit()
                        .frame(width: 42, height: 28)
                        .background(farbe.opacity(0.16), in: .capsule)
                        .frame(width: 42, height: 42)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .padding(.leading, 4)
                .accessibilityLabel("Tempo \(ChatSprachWelle.tempoText(spieler.tempo)), ändern")
                .accessibilityIdentifier("chat-sprache-tempo")
            } else if let personen, !von.isEmpty {
                PersonBild(uid: von, personen: personen, name: name.isEmpty ? personen.name(von) : name, groesse: 42)
                    .padding(.leading, 4)
                    .overlay(alignment: .bottomLeading) {
                        Image(systemName: "mic.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(aktiv ? Farbe.akzent : (eigen ? aussehen.aufEigen : Farbe.akzent))
                            .padding(3)
                            .background(eigen ? aussehen.blasenFarbe : Farbe.feld, in: .circle)
                            .offset(x: -2, y: 2)
                    }
            }
        }
        .foregroundStyle(farbe)
        .padding(.leading, 6)
        .padding(.trailing, 10)
        .padding(.vertical, 6)
        .background {
            if mitHintergrund {
                BlasenForm(eigen: eigen, folge: folge)
                    .fill(eigen ? aussehen.blasenFarbe : (aussehen.hintergrund.dunkel ? Color.white.opacity(0.14) : Farbe.feld))
            }
        }
    }

    private func dauer(_ s: Double) -> String {
        let t = Int(sicher: s.rounded())
        return "\(t / 60):" + String(format: "%02d", t % 60)
    }
}

/// Nachrichteninfo als eigene Seite von rechts (Entwurf A „wie WhatsApp“, Ferdinand 19.12.2026; Web `rdInfoOpen`):
/// oben die Nachricht, darunter „Gelesen von“ mit Lesezeit je Person, „Zugestellt an“ mit Zustellzeit, „Noch nicht zugestellt“.
/// Einstieg: eigene Nachricht nach links ziehen (Gruppe und Zweier-Chat, seit 25.12.2026), sonst Halten › Info. Zurück: ‹ oder Wischen vom linken Rand.
struct NachrichtInfoSeite: View {
    let nachricht: ChatNachricht
    let chat: Chat
    let modell: ChatModell
    let gespraech: GespraechModell
    let zurueck: () -> Void

    var body: some View {
        let i = ChatLogik.infoMitZeiten(nachricht, chat: chat, ich: modell.ich, gelesenVon: gespraech.gelesenVon,
                                        lesezeiten: gespraech.lesezeiten, lesebestaetigungAn: modell.lesebestaetigungAn,
                                        nachrichten: gespraech.nachrichten)
        VStack(spacing: 0) {
            kopf
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    buehne
                    abschnitt("Gelesen von", .gelesen, i.gelesen)
                    abschnitt("Zugestellt an", .zugestellt, i.zugestellt)
                    abschnitt("Noch nicht zugestellt", .gesendet, i.offen)
                    Text(modell.lesebestaetigungAn
                         ? "Wer Lesebestätigungen ausgeschaltet hat, erscheint nur unter „Zugestellt“."
                         : "Deine Lesebestätigungen sind aus. Darum siehst du auch bei anderen nicht, ob sie gelesen haben.")
                        .font(.footnote)
                        .foregroundStyle(Farbe.leise)
                        .padding(.horizontal, 22)
                        .padding(.top, 14)
                        .padding(.bottom, 24)
                }
            }
            .scrollGrundAus()
        }
        .background(Farbe.grund.ignoresSafeArea())
        // .contain: sonst vererbt sich die Kennung an alle Kinder und überschreibt „nachrichteninfo-zurueck“ (UI-Test 19.12.2026)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("nachrichteninfo")
    }

    private var kopf: some View {
        ZStack {
            Text("Nachrichteninfo")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            HStack {
                Button(action: zurueck) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Farbe.text)
                        .frame(width: 44, height: 44)
                        .background(Color(uiColor: .secondarySystemGroupedBackground), in: .circle)
                }
                .accessibilityLabel("Zurück")
                .accessibilityIdentifier("nachrichteninfo-zurueck")
                Spacer()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
    }

    /// Die Nachricht selbst auf zartem Chat-Grund, darüber der Tag
    private var buehne: some View {
        let haken = ChatLogik.haken(nachricht, chat: chat, ich: modell.ich, gelesenVon: gespraech.gelesenVon,
                                    lesebestaetigungAn: modell.lesebestaetigungAn, beitritte: gespraech.beitritte)
        return VStack(spacing: 8) {
            Text(ChatLogik.tagTitel(nachricht.at))
                .font(.caption.weight(.semibold))
                .foregroundStyle(Farbe.leise)
            NachrichtZeile(nachricht: nachricht, eigen: nachricht.von == modell.ich, ende: false, absender: false, cid: chat.id,
                           kannSchreiben: false, haken: haken, modell: modell, aktion: { _ in }, einzeln: true)
                .allowsHitTesting(false)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .background(Farbe.akzent.opacity(0.12))
    }

    @ViewBuilder
    private func abschnitt(_ titel: String, _ h: ChatLogik.Haken, _ leute: [ChatLogik.InfoEintrag]) -> some View {
        if !leute.isEmpty {
            HStack(spacing: 6) {
                HakenZeichen(haken: h)
                Text(titel)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Farbe.leise)
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
            .padding(.bottom, 7)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(leute.enumerated()), id: \.element.id) { nr, e in
                    if nr > 0 { Divider().padding(.leading, 64) }
                    HStack(spacing: 12) {
                        PersonBild(uid: e.uid, personen: modell.personen, name: modell.name(e.uid), groesse: 38)
                        Text(modell.name(e.uid))
                            .font(.body.weight(.medium))
                            .foregroundStyle(Farbe.text)
                            .lineLimit(1)
                        Spacer(minLength: 8)
                        if let z = e.zeit {
                            let t = ChatLogik.infoZeit(z)
                            HStack(spacing: 5) {
                                if !t.tag.isEmpty { Text(t.tag).foregroundStyle(Farbe.leise) }
                                Text(t.uhr).foregroundStyle(Farbe.text)
                            }
                            .font(.subheadline)
                            .monospacedDigit()
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .accessibilityElement(children: .combine)
                }
            }
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
            .padding(.horizontal, 14)
        }
    }
}
