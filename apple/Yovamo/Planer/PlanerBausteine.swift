import SwiftUI
import YovamoKern

/// Gemeinsame Bausteine für Reiseseite, Planer und Tagesplan („Helles Glas, Pastell-Tage“):
/// weiße Inseln auf grauem Grund, Symbole grau in hellem Kreis, nur Tage farbig, Akzent Blau nur für Hauptaktion/Gewähltes.

/// Weiße Insel mit runden Ecken (wie `.rs-isl`/`.pl-zi` der Web-App)
struct Insel<Inhalt: View>: View {
    @ViewBuilder var inhalt: Inhalt
    var body: some View {
        VStack(alignment: .leading, spacing: 0) { inhalt }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

/// Kleine graue Überschrift über einer Insel
struct InselTitel: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Farbe.leise)
            .padding(.leading, 18)
            .padding(.top, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Symbol grau im hellen Kreis (Kategorien, Unterkunft, Flug)
struct SymbolKreis: View {
    let symbol: String
    var groesse: CGFloat = 32
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: groesse * 0.43, weight: .regular))
            .foregroundStyle(Farbe.leise)
            .frame(width: groesse, height: groesse)
            .background(Farbe.feld, in: Circle())
            .accessibilityHidden(true)   // Schmuck neben dem Namen; VoiceOver las sonst „building.columns“ vor
    }
}

/// Tag als Pastellkreis mit weißer Zahl
/// (`zahl`: andere Zahl in der Tagesfarbe, z. B. Stopp-Nummer)
struct TagKreis: View {
    let nummer: Int
    var groesse: CGFloat = 28
    var erledigt = false
    var zahl: Int? = nil
    var body: some View {
        Group {
            if erledigt { Image(systemName: "checkmark").font(.system(size: groesse * 0.42, weight: .bold)) }
            else { Text("\(zahl ?? nummer)").font(.system(size: groesse * 0.46, weight: .semibold)) }
        }
        .foregroundStyle(.white)
        .frame(width: groesse, height: groesse)
        .background(Farbe.tag(nummer), in: Circle())
    }
}

/// Zeile in einer Insel: Symbol links, Titel + Unterzeile, rechts Wert und ›
struct InselZeile<Links: View>: View {
    let titel: String
    var unter: String? = nil
    /// fett vor dem Untertitel, z. B. Uhrzeit eines Platzhalters (Web `<b>19:30</b> · Platzhalter`)
    var fett: String? = nil
    var wert: String? = nil
    /// z. B. Akzent für „Suchen“ (Web `.pl-such`)
    var wertFarbe: Color? = nil
    var pfeil = true
    /// Aufklappen: Pfeil dreht sich (90 = nach unten)
    var pfeilDrehung: Double = 0
    @ViewBuilder var links: Links

    var body: some View {
        HStack(spacing: 12) {
            links
            VStack(alignment: .leading, spacing: 2) {
                Text(titel)
                    .font(.system(size: 15.5, weight: .medium))
                    .foregroundStyle(Farbe.text)
                    .lineLimit(2)
                if let fett, !fett.isEmpty {
                    Text("\(Text(fett).fontWeight(.semibold).foregroundStyle(Farbe.text))\((unter ?? "").isEmpty ? "" : " · " + (unter ?? ""))")
                        .font(.system(size: 13.5))
                        .foregroundStyle(Farbe.leise)
                        .lineLimit(1)
                } else if let unter, !unter.isEmpty {
                    Text(unter)
                        .font(.system(size: 13.5))
                        .foregroundStyle(Farbe.leise)
                        .lineLimit(1) // Web `.pl-zr small`: eine Zeile mit …
                }
            }
            Spacer(minLength: 6)
            if let wert {
                Text(wert).font(.system(size: 15, weight: wertFarbe == nil ? .regular : .medium)).foregroundStyle(wertFarbe ?? Farbe.leise)
            }
            if pfeil {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Farbe.leise.opacity(0.6))
                    .rotationEffect(.degrees(pfeilDrehung))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }
}

/// Feine Trennlinie in Inseln, eingerückt hinter das Symbol
struct InselLinie: View {
    var einzug: CGFloat = 60
    var body: some View { Divider().padding(.leading, einzug) }
}

/// Runder Knopf mit Text darunter (`.rsp-b`/`.pl-addz`); Hauptaktion blau gefüllt
struct BeschrifteterKnopf: View {
    let symbol: String
    let text: String
    var haupt = false
    var zahl: Int? = nil

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol)
                .font(.system(size: 19, weight: .regular))
                .foregroundStyle(haupt ? Farbe.aufAkzent : Farbe.text)
                .frame(width: 54, height: 54)
                .background(haupt ? AnyShapeStyle(Farbe.akzent) : AnyShapeStyle(Color(uiColor: .secondarySystemGroupedBackground)), in: Circle())
                .overlay(alignment: .topTrailing) {
                    if let zahl, zahl > 0 {
                        Text("\(zahl)")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Farbe.aufAkzent)
                            .padding(.horizontal, 5)
                            .frame(minWidth: 18, minHeight: 18)
                            .akzentFlaeche(Capsule())
                            .offset(x: 2, y: -2)
                    }
                }
            Text(text)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(Farbe.text)
                .lineLimit(1)
        }
        .frame(minWidth: 64)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Label fremder Knöpfe (z. B. Reisechat) als runder Knopf mit Text darunter, gleich wie `BeschrifteterKnopf`
struct RundBeschriftetStil: LabelStyle {
    var haupt = false
    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 6) {
            configuration.icon
                .font(.system(size: 19, weight: .regular))
                .foregroundStyle(haupt ? Farbe.aufAkzent : Farbe.text)
                .frame(width: 54, height: 54)
                .background(haupt ? AnyShapeStyle(Farbe.akzent) : AnyShapeStyle(Color(uiColor: .secondarySystemGroupedBackground)), in: Circle())
            configuration.title
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(Farbe.text)
                .lineLimit(1)
        }
        .frame(minWidth: 64)
        .contentShape(Rectangle())
    }
}

/// Label fremder Knöpfe als Insel-Zeile (Web `.rsp-row` in `.rsp-isl`): Symbol im Kreis (Akzent = blau gefüllt),
/// Titel, Unterzeile, Pfeil
struct InselBeschriftetStil: LabelStyle {
    var unter: String? = nil
    var akzent = false
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 12) {
            configuration.icon
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(akzent ? Farbe.aufAkzent : Farbe.leise)
                .frame(width: 32, height: 32)
                .background(akzent ? AnyShapeStyle(Farbe.akzent) : AnyShapeStyle(Farbe.feld), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                configuration.title
                    .font(.system(size: 15.5, weight: .medium))
                    .foregroundStyle(Farbe.text)
                if let unter {
                    Text(unter).font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                }
            }
            Spacer(minLength: 6)
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Farbe.leise.opacity(0.6))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .frame(minHeight: 52)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .contentShape(Rectangle())
    }
}

/// SF Symbols für Verkehrsmittel und Wege
enum WegSymbol {
    static func ziel(_ v: ZielVerkehr) -> String {
        switch v {
        case .auto: return "car"
        case .zug: return "train.side.front.car"
        case .bus: return "bus"
        case .flug: return "airplane"
        case .faehre: return "ferry"
        }
    }
    static func weg(_ w: Wegart) -> String {
        switch w {
        case .fuss: return "figure.walk"
        case .oepnv: return "tram"
        case .rad: return "bicycle"
        case .auto: return "car"
        case .faehre: return "ferry"
        }
    }
}

/// Ort-Text für Kategorie (grau), wie CATNAME der Web-App
enum KategorieName {
    static func text(_ ort: Ort) -> String? {
        switch ort.kategorie {
        case "essen": return "Restaurant"
        case "cafe": return "Café & Süßes"
        case "bar": return "Bar"
        case "kultur": return "Museum & Kunst"
        case "aussicht": return "Aussicht"
        case "sight": return "Sehenswürdigkeit"
        case "park": return "Park & Spaziergang"
        case "shop": return "Shopping & Markt"
        case "erlebnis": return "Erlebnis & Wellness"
        case "hotel": return "Unterkunft"
        case "event": return "Event"
        default: return nil
        }
    }
}

/// Hinweis für Bearbeiten-Funktionen, solange die App nur liest
struct NurLesenHinweis: View {
    var text = "Ändern geht nur für Mitreisende."
    var body: some View {
        Label {
            Text(text).font(.system(size: 12.5)).foregroundStyle(Farbe.leise)
        } icon: {
            Image(systemName: "lock").font(.system(size: 12)).foregroundStyle(Farbe.leise)
        }
        .padding(.horizontal, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Meldung, wenn nicht gespeichert wurde (die Ansicht ist dann schon auf den vorigen Stand zurückgesprungen)
struct SpeicherMeldung: ViewModifier {
    @Binding var text: String?
    func body(content: Content) -> some View {
        content.alert("Nicht gespeichert", isPresented: Binding(get: { text != nil }, set: { if !$0 { text = nil } })) {
            Button("OK", role: .cancel) { text = nil }
        } message: {
            Text(text ?? "")
        }
    }
}

extension View {
    func speicherMeldung(_ text: Binding<String?>) -> some View { modifier(SpeicherMeldung(text: text)) }
}

extension ReiseModell {
    /// Schreibfunktionen sichtbar? (freigegeben und Mitreisender)
    var kannAendern: Bool { ReiseSpeicher.freigegeben && darfSchreiben && reise != nil }
}

/// Rückfrage vor einer Änderung, bei der Tagespläne wegfallen oder Unterkünfte mitziehen (wie `plMoveText`/`askConfirm`)
struct Rueckfrage: Identifiable {
    let id = UUID()
    let text: String
    let aenderung: ReiseAenderung
}

/// Änderung speichern: erst Fehler zeigen, dann ggf. Rückfrage, sonst sofort.
/// `danach` läuft nur, wenn es geklappt hat: Erfolgsmeldungen („eingeplant“, „gelöscht“) gehören dorthin (31.12.2026)
@MainActor
func reiseAendern(_ a: ReiseAenderung, _ modell: ReiseModell?, frage: Binding<Rueckfrage?>, meldung: Binding<String?>,
                  danach: (@MainActor () -> Void)? = nil) {
    guard let modell, let r = modell.reise else { return }
    if let f = ReiseBearbeiten.fehler(a, in: r.roh) { meldung.wrappedValue = f; return }
    if let t = ReiseBearbeiten.rueckfrage(a, in: r.roh) { frage.wrappedValue = Rueckfrage(text: t, aenderung: a); return }
    Task {
        let f = await modell.aendern(a)
        meldung.wrappedValue = f
        if f == nil { danach?() }
    }
}

/// Zeigt die Rückfrage „Ziele verschoben“ mit „Übernehmen“
struct RueckfrageAnzeige: ViewModifier {
    @Binding var frage: Rueckfrage?
    @Binding var meldung: String?
    let modell: ReiseModell?
    func body(content: Content) -> some View {
        content.alert("Ziele verschoben", isPresented: Binding(get: { frage != nil }, set: { if !$0 { frage = nil } }), presenting: frage) { f in
            Button("Übernehmen") {
                let a = f.aenderung
                Task { meldung = await modell?.aendern(a) }
            }
            Button("Abbrechen", role: .cancel) {}
        } message: { f in
            Text(f.text)
        }
    }
}

extension View {
    func rueckfrage(_ frage: Binding<Rueckfrage?>, meldung: Binding<String?>, modell: ReiseModell?) -> some View {
        modifier(RueckfrageAnzeige(frage: frage, meldung: meldung, modell: modell))
    }
}
