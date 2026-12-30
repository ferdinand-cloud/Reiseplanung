import SwiftUI
import YovamoKern

// Blasen wie WhatsApp (Ferdinand 17.12.2026, Bilder IMG_3488–3492): Zitat, Fotos, Sprachnachricht und Text liegen in
// EINER Blase, Fotos mit runden Ecken im eigenen Seitenverhältnis, Uhrzeit unten rechts in der Blase (auf Fotos im Bild).
// Karten (Ort, Tag, Reise …) bleiben eigene Kästen (ChatLogik.eineBlase).
// Form „Weiche Folge“ (Ferdinand 25.12.2026, Entwurf A, Projektdateien nachrichtenblasen/; ersetzt den Zipfel): kein Zipfel,
// Ecken 20 pt, in einer Folge sind die Ecken zur Seite des Absenders klein (6 pt). Uhrzeit UND Häkchen in jeder eigenen Blase.

/// Lage einer Blase in ihrer Folge: `vor` = davor steht eine Blase derselben Folge, `nach` = danach
nonisolated struct BlasenFolge: Equatable, Sendable {
    var vor = false
    var nach = false
}

extension EnvironmentValues {
    /// Lage der Blase dieser Zeile in ihrer Folge (setzt `NachrichtZeile`; ohne Angabe rundum rund)
    @Entry var blasenFolge = BlasenFolge()
    /// Zustand der eigenen Nachricht dieser Zeile: Häkchen neben jeder Uhrzeit (Text, Foto, Sprache, Einmal-Foto, Karte)
    @Entry var nachrichtHaken: ChatLogik.Haken = .keiner
}

/// Blase mit runden Ecken (20 pt); in einer Folge sind die Ecken zur Seite des Absenders klein (6 pt)
nonisolated struct BlasenForm: Shape {
    var eigen: Bool
    var folge = BlasenFolge()
    static let radius: CGFloat = 20
    static let klein: CGFloat = 6

    func path(in r: CGRect) -> Path {
        let gross = min(Self.radius, r.height / 2, r.width / 2)
        let klein = min(Self.klein, gross)
        let oben = folge.vor ? klein : gross, unten = folge.nach ? klein : gross
        let radien = eigen
            ? RectangleCornerRadii(topLeading: gross, bottomLeading: gross, bottomTrailing: unten, topTrailing: oben)
            : RectangleCornerRadii(topLeading: oben, bottomLeading: unten, bottomTrailing: gross, topTrailing: gross)
        return Path(roundedRect: r, cornerRadii: radien, style: .continuous)
    }
}

/// Uhrzeit (mit Stecknadel, wenn fixiert) und daneben das Häkchen der eigenen Nachricht – eine Zeile für alle Blasenarten.
/// `farbe` = Schrift der Uhrzeit und des grauen Häkchens, `gelesen` = Farbe des Gelesen-Häkchens
struct ZeitMitHaken: View {
    let zeit: String
    var farbe: Color = Farbe.leise
    var gelesen: Color = Farbe.akzent
    @Environment(\.nachrichtFixiert) private var fixiert
    @Environment(\.nachrichtHaken) private var haken

    var body: some View {
        HStack(spacing: 3) {
            FixiertMarke.zeit(zeit, fixiert: fixiert).foregroundStyle(farbe)
            if haken != .keiner { HakenZeichen(haken: haken, farbe: farbe, gelesen: gelesen) }
        }
    }
}

/// App-Farbe außerhalb von ChatAussehen holen (dort verdeckt ChatAussehen.Farbe das App-enum Farbe, siehe ChatInfoSeiten)
private var yovamoHakenAufAkzent: Color { Farbe.hakenAufAkzent }
private var yovamoAufAkzent: Color { Farbe.aufAkzent }

extension ChatAussehen {
    /// Gelesen-Häkchen auf der eigenen Blase: hellblau; die Standardblase ist im dunklen Design hell, dort tiefblau
    /// Schrift und Symbole auf der eigenen Blase: Standardblase (Akzent) hell weiß, im Dunkelmodus fast schwarz, weil der
    /// Akzent dort hell ist (weiß hätte nur 2,2:1); eigene Blasenfarben aus dem Chat-Design tragen weiß
    var aufEigen: Color { blase.hex.isEmpty ? yovamoAufAkzent : .white }
    var hakenGelesen: Color { blase.hex.isEmpty ? yovamoHakenAufAkzent : Color(hex: 0xA6E1FF) }
}

/// Stapel, dessen Breite dem breitesten Inhalt folgt (höchstens der angebotenen Breite) und der alle Teile auf diese
/// Breite zieht – so ist das Zitat so breit wie der Text darunter (WhatsApp), ohne die Blase auf volle Breite aufzublähen
struct BlasenStapel: Layout {
    var abstand: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = breite(proposal, subviews)
        let h = subviews.reduce(0) { $0 + $1.sizeThatFits(ProposedViewSize(width: w, height: nil)).height }
        return CGSize(width: w, height: h + abstand * CGFloat(max(0, subviews.count - 1)))
    }

    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = b.minY
        for s in subviews {
            let h = s.sizeThatFits(ProposedViewSize(width: b.width, height: nil)).height
            s.place(at: CGPoint(x: b.minX, y: y), anchor: .topLeading, proposal: ProposedViewSize(width: b.width, height: h))
            y += h + abstand
        }
    }

    private func breite(_ p: ProposedViewSize, _ subviews: Subviews) -> CGFloat {
        let grenze = p.width ?? .infinity
        let ideal = subviews.map { $0.sizeThatFits(ProposedViewSize(width: nil, height: nil)).width }.max() ?? 0
        return min(ideal, grenze)
    }
}

/// Zitat oben in der Blase (WhatsApp): farbiger Strich, Name, ein bis zwei Zeilen, rechts ggf. Vorschaubild
struct ZitatKasten: View {
    let titel: String
    let text: String
    let eigen: Bool
    var vorschau: String?
    var dunkel = false
    @Environment(\.chatAussehen) private var aussehen

    var body: some View {
        let farbe: Color = eigen ? aussehen.aufEigen : Farbe.akzent
        let schrift: Color = eigen ? aussehen.aufEigen : (dunkel ? .white : Farbe.text)
        HStack(spacing: 0) {
            Rectangle().fill(farbe).frame(width: 4)
            VStack(alignment: .leading, spacing: 1) {
                Text(titel)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(farbe)
                    .lineLimit(1)
                Group {
                    if vorschau != nil && (text == "Foto" || text.hasSuffix(" Fotos")) {
                        Label(text, systemImage: "camera.fill")
                    } else {
                        Text(text.isEmpty ? "Nachricht" : text)
                    }
                }
                .font(.footnote)
                .foregroundStyle(schrift.opacity(0.85))
                .lineLimit(2)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            if let vorschau {
                DatenBild(datenURL: vorschau)
                    .frame(width: 46, height: 46)
                    .clipped()
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .background(eigen ? Color.black.opacity(0.14) : (dunkel ? Color.white.opacity(0.10) : Color.black.opacity(0.06)))
        .clipShape(.rect(cornerRadius: 10))
    }
}

/// Uhrzeit auf einem Foto (unten rechts, weiß auf dunkler Kapsel – WhatsApp)
struct BildZeit: View {
    let zeit: String
    var body: some View {
        ZeitMitHaken(zeit: zeit, farbe: .white, gelesen: Color(hex: 0xA6E1FF))
            .font(.caption2.weight(.medium).monospacedDigit())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(.black.opacity(0.35), in: .capsule)
            .padding(6)
            .accessibilityHidden(true)
    }
}

/// Text mit Uhrzeit unten rechts in der letzten Zeile (passt sie nicht mehr, rückt sie in eine eigene Zeile)
struct BlasenText: View {
    let text: String
    let zeit: String
    let farbe: Color
    let gross: Bool
    /// Namen der mit @ Erwähnten: „@Name“ steht halbfett (25.12.2026)
    var erwaehnt: [String] = []
    /// fixierte Nachricht: Stecknadel vor der Uhrzeit (ChatFixiertMarke.swift)
    @Environment(\.nachrichtFixiert) private var fixiert
    /// eigene Nachricht: Häkchen rechts neben der Uhrzeit (Entwurf A, 25.12.2026)
    @Environment(\.nachrichtHaken) private var haken
    @Environment(\.chatAussehen) private var aussehen
    @Environment(\.openURL) private var oeffnen

    /// Links unterstrichen in der Schriftfarbe der Blase, Antippen öffnet die Seite (Ferdinand 25.12.2026, wie Web `chLinkTxt`)
    private func inhalt(_ verweise: [ChatVerweise.Verweis]) -> Text {
        // „@Name“ nie innerhalb eines Links
        let namen = erwaehnt.isEmpty ? [] : ChatErwaehnung.stellen(text, namen: erwaehnt).filter { n in !verweise.contains { $0.bereich.overlaps(n) } }
        guard !verweise.isEmpty || !namen.isEmpty else { return Text(text) }
        var teile: [(bereich: Range<String.Index>, url: URL?)] = verweise.map { ($0.bereich, $0.url) }
        teile += namen.map { ($0, nil) }
        teile.sort { $0.bereich.lowerBound < $1.bereich.lowerBound }
        var a = AttributedString(), ab = text.startIndex
        for v in teile {
            a += AttributedString(String(text[ab..<v.bereich.lowerBound]))
            var l = AttributedString(String(text[v.bereich]))
            if let u = v.url {
                l.link = u
                l.underlineStyle = .single
            } else {
                l.font = .system(size: gross ? 19 : 16, weight: .semibold)
            }
            a += l
            ab = v.bereich.upperBound
        }
        a += AttributedString(String(text[ab...]))
        return Text(a)
    }

    var body: some View {
        let verweise = ChatVerweise.finden(text)
        // unsichtbarer Platzhalter am Textende hält Platz für die Uhrzeit frei; mit Häkchen zwei Geviert-Leerzeichen mehr
        // (2 × 11 pt ≥ 3 pt Abstand + 16 pt Häkchen)
        let platz: String = haken != .keiner && !zeit.isEmpty ? "\u{2003}\u{2003}" : ""
        (inhalt(verweise) + (Text("\u{2002}\u{2002}") + FixiertMarke.zeit(zeit, fixiert: fixiert) + Text(verbatim: platz)).font(.caption2.monospacedDigit()).foregroundStyle(Color.clear))
            .font(.system(size: gross ? 19 : 16))
            .foregroundStyle(farbe)
            .tint(farbe)
            // Vorlesen/Tests: nur der Text (Uhrzeit liest VoiceOver über die Nachrichteninfo); Links als Aktionen
            .accessibilityLabel(text)
            .accessibilityActions {
                ForEach(Array(verweise.enumerated()), id: \.offset) { _, v in
                    Button("\(v.url.host() ?? v.url.absoluteString) öffnen") { oeffnen(v.url) }
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if !zeit.isEmpty {
                    ZeitMitHaken(zeit: zeit, farbe: farbe.opacity(0.75), gelesen: aussehen.hakenGelesen)
                        .font(.caption2.monospacedDigit())
                        .offset(y: 3)
                        .accessibilityHidden(true)
                }
            }
    }
}

/// Eine Blase: Zitat · Fotos · Sprachnachricht · Text (alles optional) – auch für Fotos, die noch hochladen
struct InhaltsBlase: View {
    let eigen: Bool
    var zitatTitel: String?
    var zitatText = ""
    var zitatVorschau: String?
    var album: [AlbumBild] = []
    /// Chat der Fotos (scharfe Kacheln vom Gerät); leer während des Hochladens
    var cid = ""
    var sprache: AnyView?
    var text = ""
    var erwaehnt: [String] = []
    var zeit = ""
    /// über dem Album (Ladekreis beim Senden)
    var ueberAlbum: AnyView?
    var zitatTippen: () -> Void = {}
    var albumTippen: (String) -> Void = { _ in }
    @Environment(\.chatAussehen) private var aussehen
    @Environment(\.blasenFolge) private var folge

    var body: some View {
        // Fotos ohne Rahmen wie WhatsApp (Ferdinand 19.12.2026, IMG_3507/3508): nur Foto = keine Blase drumherum,
        // Foto mit Bildunterschrift = Foto bündig oben und an den Seiten, Text darunter in der Blase.
        // Rahmen (4 pt) nur noch mit Zitat oder Sprachnachricht.
        let art = ChatFotoRahmen.art(fotos: !album.isEmpty, zitat: zitatTitel != nil, sprache: sprache != nil, text: !text.isEmpty)
        let rahmen: CGFloat = zitatTitel != nil || sprache != nil ? 4 : 0
        let nurFoto = art == .nurFoto
        let fotoBuendig = art == .buendig
        let schrift: Color = eigen ? aussehen.aufEigen : (aussehen.hintergrund.dunkel ? .white : Farbe.text)
        let farbe: Color = eigen ? aussehen.blasenFarbe : (aussehen.hintergrund.dunkel ? Color.white.opacity(0.14) : Farbe.feld)
        let form = BlasenForm(eigen: eigen, folge: folge)
        let inhalt = BlasenStapel(abstand: fotoBuendig ? 0 : 4) {
            if let t = zitatTitel {
                Button(action: zitatTippen) {
                    ZitatKasten(titel: t, text: zitatText, eigen: eigen, vorschau: zitatVorschau, dunkel: aussehen.hintergrund.dunkel)
                }
                .buttonStyle(.plain)
            }
            if !album.isEmpty {
                AlbumRaster(bilder: album, cid: cid, ecke: rahmen > 0 ? 16 : 0, tippen: albumTippen)
                    .overlay { ueberAlbum }
                    .overlay(alignment: .bottomTrailing) {
                        if text.isEmpty && !zeit.isEmpty && ueberAlbum == nil { BildZeit(zeit: zeit) }
                    }
            }
            if let sprache { sprache }
            if !text.isEmpty {
                BlasenText(text: text, zeit: zeit, farbe: schrift, gross: aussehen.gross, erwaehnt: erwaehnt)
                    .padding(.horizontal, rahmen > 0 ? 9 : 13)
                    .padding(.top, rahmen > 0 ? 2 : (fotoBuendig ? 6 : 8))
                    .padding(.bottom, rahmen > 0 ? 5 : 8)
            }
        }
        .padding(rahmen)
        // mit Foto so breit wie das Foto: die Bildunterschrift bricht darunter um (wie WhatsApp)
        .frame(maxWidth: album.isEmpty ? nil : AlbumRaster.breite + 2 * rahmen, alignment: .leading)
        if nurFoto {
            // nur Foto: keine Blase, die Ecken folgen trotzdem der Folge
            inhalt.clipShape(form)
        } else if fotoBuendig {
            // Foto reicht bis an den Blasenrand, die Blasenform schneidet die Ecken
            inhalt.background(farbe, in: form).clipShape(form)
        } else {
            inhalt.background(farbe, in: form)
        }
    }
}
