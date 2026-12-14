import SwiftUI
import MapKit
import UIKit
import YovamoKern

/// Eine Nachricht: Blase (eigene rechts in Akzentblau, fremde links grau), darüber Name (Gruppen) und Zitat,
/// Anhänge als Karten, darunter Reaktionen; Zustand (Haken) nur unter der letzten eigenen Nachricht.
struct NachrichtZeile: View {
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
    /// „Gelesen“/„Zugestellt“ darunter – nur an der letzten eigenen Nachricht
    var status = false
    @Environment(\.chatAussehen) private var aussehen

    private var m: ChatNachricht { nachricht }
    /// Schnell-Reaktionen wie CHRX in der Web-App
    static let reaktionen = ["❤️", "😂", "😮", "😢", "😡", "👍"]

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
            if m.weitergeleitet {
                Label("Weitergeleitet", systemImage: "arrowshape.turn.up.right")
                    .font(.caption2)
                    .foregroundStyle(Farbe.leise)
                    .padding(.horizontal, 8)
            }
            if let r = m.antwortAuf {
                Button { aktion(.zitat(r.id)) } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Label(ChatLogik.zitatTitel(m, ich: modell.ich, name: modell.name), systemImage: "arrowshape.turn.up.left")
                            .font(.caption2)
                            .foregroundStyle(Farbe.leise)
                        Text(r.text)
                            .font(.footnote)
                            .foregroundStyle(Farbe.text.opacity(0.8))
                            .lineLimit(2)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Farbe.feld.opacity(0.6), in: .rect(cornerRadius: 14))
                    }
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
            if !m.album.isEmpty { AlbumRaster(bilder: m.album) { aktion(.album($0)) } }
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
            if let v = m.sprache { SprachBlase(cid: cid, nachricht: m.id, vo: v, eigen: eigen, von: m.von) }
            if !m.text.isEmpty {
                Text(m.text)
                    .font(.system(size: aussehen.gross ? 19 : 16))
                    .foregroundStyle(eigen ? Color.white : (aussehen.hintergrund.dunkel ? Color.white : Farbe.text))
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                    .background(eigen ? aussehen.blasenFarbe : (aussehen.hintergrund.dunkel ? Color.white.opacity(0.14) : Farbe.feld), in: .rect(cornerRadius: 18))
                    .textSelection(.enabled)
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
                            ForEach(NachrichtZeile.reaktionen, id: \.self) { e in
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
            // Zeiten ruhiger (Ferdinand 14.12.2026, Vorschlag 1): keine Uhrzeit mehr unter jeder Folge –
            // die steht mittig nach Pausen und erscheint beim Wischen nach links; Zustand nur unter der letzten eigenen
            if status && haken != .keiner {
                HStack(spacing: 4) {
                    HakenZeichen(haken: haken)
                    Text(haken == .gelesen ? "Gelesen" : haken == .zugestellt ? "Zugestellt" : "Gesendet")
                }
                .font(.caption2.weight(.medium))
                .foregroundStyle(Farbe.leise)
                .padding(.horizontal, 6)
                .padding(.bottom, 4)
            } else if ende {
                Color.clear.frame(height: 4)
            }
        }
        .frame(maxWidth: 300, alignment: eigen ? .trailing : .leading)
        .frame(maxWidth: .infinity, alignment: eigen ? .trailing : .leading)
        .contextMenu {
            // Aufbau wie chMsgMenu der Web-App: Reaktionen als Reihe oben, Datum, dann die Befehle
            if kannSchreiben && m.system == nil {
                ControlGroup {
                    ForEach(NachrichtZeile.reaktionen, id: \.self) { e in
                        Button { aktion(.reagieren(e)) } label: { Text(e) }
                            .accessibilityLabel(m.reaktionen[modell.ich] == e ? "\(e), gewählt" : e)
                    }
                }
                .controlGroupStyle(.palette)
            }
            Text(NachrichtZeile.menueDatum(m.at))
            if kannSchreiben && m.system == nil {
                Button("Antworten", systemImage: "arrowshape.turn.up.left") { aktion(.antworten) }
            }
            if !m.text.isEmpty {
                Button("Kopieren", systemImage: "doc.on.doc") { UIPasteboard.general.string = m.text }
            }
            if m.system == nil {
                Button("Weiterleiten", systemImage: "paperplane") { aktion(.weiterleiten) }
            }
            if kannSchreiben && m.system == nil {
                Button(fixiert ? "Fixierung lösen" : "Fixieren", systemImage: fixiert ? "pin.slash" : "pin") { aktion(.fixieren) }
            }
            if eigen && m.system == nil {
                Button("Info", systemImage: "info.circle") { aktion(.info) }
            }
            // „Sticker“ bewusst weggelassen (Ferdinand 13.12.2026 20:39, Vorschlag 3)
            if m.system == nil {
                Button("Für dich löschen", systemImage: "trash", role: .destructive) { aktion(.verbergen) }
            }
            if !eigen && m.system == nil {
                Button("Melden", systemImage: "flag", role: .destructive) { aktion(.melden) }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// ✓ gesendet · ✓✓ grau zugestellt · ✓✓ blau gelesen (wie RDTICK1/RDTICK2 in 08c-lesen.js)
struct HakenZeichen: View {
    let haken: ChatLogik.Haken
    var body: some View {
        HakenForm(doppelt: haken != .gesendet)
            .stroke(haken == .gelesen ? Farbe.akzent : Farbe.leise, style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .round))
            .frame(width: 16, height: 11)
            .accessibilityLabel(haken == .gelesen ? "Gelesen" : haken == .zugestellt ? "Zugestellt" : "Gesendet")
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
    let tippen: (String) -> Void
    private let breite: CGFloat = 240

    var body: some View {
        let n = bilder.count
        let zeig = Array(bilder.prefix(4))
        Group {
            if n == 1, let b = zeig.first {
                let v = b.breite > 0 && b.hoehe > 0 ? max(0.6, min(1.8, b.breite / b.hoehe)) : 1
                kachel(b, 0).frame(width: breite, height: breite / v)
            } else if n == 2 {
                HStack(spacing: 2) { ForEach(0..<2, id: \.self) { kachel(zeig[$0], $0).frame(width: (breite - 2) / 2, height: 160) } }
            } else if n == 3 {
                VStack(spacing: 2) {
                    kachel(zeig[0], 0).frame(width: breite, height: 150)
                    HStack(spacing: 2) { ForEach(1..<3, id: \.self) { kachel(zeig[$0], $0).frame(width: (breite - 2) / 2, height: 110) } }
                }
            } else {
                Grid(horizontalSpacing: 2, verticalSpacing: 2) {
                    GridRow { kachel(zeig[0], 0); kachel(zeig[1], 1) }
                    GridRow { kachel(zeig[2], 2); kachel(zeig[3], 3) }
                }
                .frame(width: breite)
            }
        }
        .clipShape(.rect(cornerRadius: 16))
    }

    private func kachel(_ b: AlbumBild, _ i: Int) -> some View {
        Button { tippen(b.id) } label: {
            Color.clear
                .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                .aspectRatio(bilder.count >= 4 ? 1 : nil, contentMode: .fit)
                .overlay { DatenBild(datenURL: b.vorschau) }
                .overlay {
                    if i == 3 && bilder.count > 4 {
                        ZStack {
                            Color.black.opacity(0.35)
                            Text("+\(bilder.count - 4)").font(.title3.weight(.semibold)).foregroundStyle(.white)
                        }
                    }
                }
                .clipped()
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Foto \(i + 1) von \(bilder.count) ansehen")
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
                ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") } }
            }
        }
        .presentationDetents([.medium, .large])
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
            let km = tag.km > 0 ? (tag.km < 1 ? "\(Int(tag.km * 1000)) m" : String(format: "%.1f km", tag.km).replacingOccurrences(of: ".", with: ",")) : ""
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
                    Button("Beenden") { aktion(.umfrageBeenden) }.font(.caption.weight(.semibold)).foregroundStyle(Farbe.text)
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
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") } } }
        }
        .presentationDetents([.medium, .large])
    }
}

struct AnkunftKarte: View {
    let ankunft: Ankunft
    var body: some View {
        let art = ["walk": "zu Fuß", "bike": "mit dem Rad", "oepnv": "mit Bus und Bahn", "ferry": "mit der Fähre", "car": "mit dem Auto"][ankunft.art] ?? ""
        let uhr = Date(timeIntervalSince1970: Double(ankunft.at) / 1000).formatted(date: .omitted, time: .shortened)
        let t1 = ankunft.zustand == "arr" ? "Angekommen" : ankunft.zustand == "end" ? "Unterwegs beendet" : "Ankunft \(uhr)"
        let ziel = ankunft.ziel.isEmpty ? "Ziel" : ankunft.ziel
        let t2 = ankunft.zustand == "go" ? "Unterwegs zu \(ziel)\(art.isEmpty ? "" : " · \(art)")" : ankunft.zustand == "arr" ? "\(ziel) · \(uhr)" : ziel
        Karte {
            kopfZeile(ankunft.zustand == "arr" ? "checkmark" : "flag", t1)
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

struct KontaktKarte: View {
    let kontakt: GeteilterKontakt
    let modell: ChatModell
    var body: some View {
        let n = kontakt.name.isEmpty ? modell.name(kontakt.uid) : kontakt.name
        Karte {
            HStack(spacing: 10) {
                PersonBild(uid: kontakt.uid, personen: modell.personen, name: n, groesse: 36)
                VStack(alignment: .leading, spacing: 1) {
                    Text(n).font(.subheadline.weight(.semibold)).foregroundStyle(Farbe.text)
                    Text("Yovamo-Profil").font(.caption).foregroundStyle(Farbe.leise)
                }
            }
        }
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
        .buttonStyle(.plain)
    }
}

/// Sprachnachricht: Abspielen, Wellenform füllt sich mit, Tippen auf die Welle springt (`chVoHTML`)
struct SprachBlase: View {
    let cid: String
    let nachricht: String
    let vo: Sprachnachricht
    let eigen: Bool
    var von = ""
    @Environment(\.chatAussehen) private var aussehen
    private var spieler: SprachSpieler { .shared }

    var body: some View {
        let aktiv = spieler.aktuell == nachricht
        HStack(spacing: 10) {
            Button {
                spieler.umschalten(cid: cid, nachricht: nachricht, vo: vo, von: von)
            } label: {
                ZStack {
                    if spieler.laedt == nachricht {
                        ProgressView().tint(eigen ? .white : Farbe.akzent)
                    } else {
                        Image(systemName: aktiv && spieler.spielt ? "pause.fill" : "play.fill")
                    }
                }
                .frame(width: 30, height: 30)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(aktiv && spieler.spielt ? "Sprachnachricht anhalten" : "Sprachnachricht abspielen")
            Group {
                let anteil = aktiv && spieler.dauer > 0 ? spieler.zeit / spieler.dauer : 0
                HStack(alignment: .center, spacing: 2) {
                    ForEach(Array(vo.welle.enumerated()), id: \.offset) { i, w in
                        let an = Double(i) / Double(max(1, vo.welle.count)) < anteil
                        Capsule()
                            .fill((eigen ? Color.white : Farbe.akzent).opacity(an ? 1 : 0.4))
                            .frame(width: 2.5, height: 4 + CGFloat(w) * 2.2)
                    }
                }
                .frame(height: 26)
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .local) { p in
                    guard aktiv else { return }
                    let w = CGFloat(vo.welle.count) * 4.5
                    spieler.springen(anteil: Double(p.x / max(1, w)))
                }
            }
            if let f = spieler.fehler[nachricht] {
                Text(f).font(.caption2)
            } else {
                Text(zeit(aktiv && spieler.zeit > 0 ? spieler.zeit : vo.dauer))
                    .font(.caption.monospacedDigit())
            }
        }
        .foregroundStyle(eigen ? Color.white : Farbe.text)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(eigen ? aussehen.blasenFarbe : Farbe.feld, in: .rect(cornerRadius: 18))
    }

    private func zeit(_ s: Double) -> String {
        let t = Int(s.rounded())
        return "\(t / 60):" + String(format: "%02d", t % 60)
    }
}

/// Nachrichteninfo: wer hat gelesen, wem zugestellt (`rdInfoOpen`), als Bereich von unten
struct NachrichtInfo: View {
    let nachricht: ChatNachricht
    let chat: Chat
    let modell: ChatModell
    let gelesenVon: [String: Int64]
    @Environment(\.dismiss) private var schliessen

    var body: some View {
        let i = ChatLogik.info(nachricht, chat: chat, ich: modell.ich, gelesenVon: gelesenVon, lesebestaetigungAn: modell.lesebestaetigungAn)
        NavigationStack {
            List {
                Section {
                    if !nachricht.kurztext.isEmpty { Text(nachricht.kurztext).lineLimit(4) }
                    Text("Gesendet " + Date(timeIntervalSince1970: Double(nachricht.at) / 1000)
                        .formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute()))
                        .font(.footnote).foregroundStyle(Farbe.leise)
                }
                abschnitt("Gelesen", .gelesen, i.gelesen)
                abschnitt("Zugestellt", .zugestellt, i.zugestellt)
                abschnitt("Noch nicht zugestellt", .gesendet, i.offen)
                Section {
                    Text(modell.lesebestaetigungAn
                         ? "Wer Lesebestätigungen ausgeschaltet hat, erscheint nur unter „Zugestellt“."
                         : "Deine Lesebestätigungen sind aus. Darum siehst du auch bei anderen nicht, ob sie gelesen haben.")
                        .font(.footnote).foregroundStyle(Farbe.leise)
                }
            }
            .navigationTitle("Nachrichteninfo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") } } }
        }
        .presentationDetents([.medium, .large])
    }

    @ViewBuilder
    private func abschnitt(_ titel: String, _ h: ChatLogik.Haken, _ us: [String]) -> some View {
        if !us.isEmpty {
            Section {
                ForEach(us, id: \.self) { u in
                    HStack(spacing: 10) {
                        PersonBild(uid: u, personen: modell.personen, name: modell.name(u), groesse: 32)
                        Text(modell.name(u))
                    }
                }
            } header: {
                HStack(spacing: 6) { HakenZeichen(haken: h); Text(titel) }
            }
        }
    }
}
