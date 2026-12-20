import SwiftUI
import YovamoKern

/// Wegpunkte einer Etappe setzen (Web startViaPick/viaBanner/addVia, Datenfeld `via`):
/// Knopf an der Etappe im kompakten Plan → Karte im Wählmodus. Tipp auf die Karte setzt einen Punkt an der günstigsten Stelle,
/// Tipp auf einen Wegpunkt: zwei Kreise rahmen ihn ein, Mülleimer rot links vom Punkt (löscht), × rechts (Ferdinand 20.12.2026, Web viaAskOpen);
/// oben die Glas-Kapsel „Fußweg lenken · A → B“ mit „Fertig“.
/// Außerhalb des Wählmodus öffnet ein Tipp auf einen Wegpunkt das Menü „Wegpunkt“ (Web openViaPop).
@MainActor @Observable
final class WegpunkteWahl {
    static let shared = WegpunkteWahl()

    struct Etappe: Equatable {
        let tag: String
        let von: Ort
        let nach: Ort
        let art: Wegart
        static func == (a: Etappe, b: Etappe) -> Bool { a.tag == b.tag && a.von.id == b.von.id && a.nach.id == b.nach.id && a.art == b.art }
    }

    /// laufender Wählmodus
    var etappe: Etappe?
    /// Menü eines angetippten Wegpunkts (außerhalb des Wählmodus): Etappe und Stelle
    var menue: (Etappe, Int)?
    /// Kurze Meldung oben in der Kapsel (Web toast „Wegpunkt gelöscht“)
    var hinweis: String?
    /// Kreise „Löschen“/× neben einem angetippten Wegpunkt im Wählmodus: Etappe und Lage des Punkts
    var loeschFrage: (Etappe, Lage)?

    /// Marken-Kennung „v|<Stelle>|<Tag>|><Ziel-ID>“
    static func kennung(tag: String, nach: String, stelle: Int) -> String { "v|\(stelle)|\(tag)|>\(nach)" }

    static func lesen(_ id: String) -> (tag: String, nach: String, stelle: Int)? {
        let t = id.split(separator: "|", maxSplits: 2).map(String.init)
        guard t.count == 3, t[0] == "v", let i = Int(t[1]), let r = t[2].range(of: "|>") else { return nil }
        return (String(t[2][..<r.lowerBound]), String(t[2][r.upperBound...]), i)
    }

    /// Lage einer Etappe für die Kamera (Start, Ziel, Wegpunkte)
    static func lagen(_ e: Etappe, _ v: [Lage]) -> [Lage] {
        [e.von, e.nach].compactMap { o in o.breite.flatMap { la in o.laenge.map { Lage(breite: la, laenge: $0) } } } + v
    }

    static func titel(_ a: Wegart) -> String {
        switch a {
        case .fuss: "Fußweg lenken"
        case .rad: "Radweg lenken"
        case .auto: "Autoweg lenken"
        case .oepnv, .faehre: "Weg lenken"
        }
    }
}

/// Wegpunkt auf der Karte: kleiner weißer Kreis mit Ring in der Tagesfarbe (Web VIAMK)
struct WegpunktMarke: View {
    let farbe: Color
    let waehlen: Bool
    var body: some View {
        Circle()
            .fill(Color.white)
            .overlay(Circle().stroke(farbe, lineWidth: waehlen ? 3 : 2.5))
            .frame(width: waehlen ? 16 : 13, height: waehlen ? 16 : 13)
            .shadow(color: .black.opacity(0.2), radius: 2, y: 1)
            .padding(10)
            .contentShape(Rectangle())
            .accessibilityLabel("Wegpunkt")
    }
}

/// Kapsel oben während des Wählmodus (Web #pick mit „Fertig“)
struct WegpunkteKapsel: View {
    let e: WegpunkteWahl.Etappe
    let anzahl: Int
    let fertig: () -> Void
    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(WegpunkteWahl.titel(e.art)) · \(e.von.name.isEmpty ? "Start" : e.von.name) → \(e.nach.name.isEmpty ? "Ziel" : e.nach.name)")
                    .font(.system(size: 14, weight: .semibold))
                    .lineLimit(1)
                Text(WegpunkteWahl.shared.hinweis
                     ?? (anzahl > 0 ? "Tippe auf die Karte, um einen Wegpunkt zu setzen, auf einen Wegpunkt, um ihn zu löschen."
                                    : "Tippe auf die Karte, um einen Wegpunkt zu setzen."))
                    .font(.system(size: 12))
                    .foregroundStyle(Farbe.leise)
                    .lineLimit(2)
                    .contentTransition(.opacity)
            }
            Spacer(minLength: 0)
            Button("Fertig", action: fertig)
                .font(.system(size: 15, weight: .semibold))
                .buttonStyle(.glassProminent)
        }
        .padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 10)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 22))
        .padding(.horizontal, 12)
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}

/// Zwei runde Glas-Knöpfe, die einen angetippten Wegpunkt einrahmen (Ferdinand 20.12.2026, IMG_3570, BEWEGUNG 4 Nr. 10, Web `#viaAsk`):
/// Mülleimer gedämpft rot links vom Punkt (löscht sofort), × rechts vom Punkt (schließt). Die Lücke über dem Punkt lässt Tipps durch.
struct WegpunktKnoepfe: View {
    /// Abstand der Kreise: der Punkt liegt mittig dazwischen frei
    static let luecke: CGFloat = 28
    static let breite: CGFloat = 44 + luecke + 44
    let loeschen: () -> Void
    let schliessen: () -> Void

    var body: some View {
        HStack(spacing: WegpunktKnoepfe.luecke) {
            Button(action: loeschen) {
                Image(systemName: "trash")
                    .font(.system(size: 18, weight: .regular))
                    .foregroundStyle(Farbe.loeschen)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Farbe.loeschen.opacity(0.14)))
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel("Wegpunkt löschen")
            .accessibilityIdentifier("wegpunkt-loeschen")
            Button(action: schliessen) {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .regular))
                    .foregroundStyle(Farbe.text)
                    .frame(width: 44, height: 44)
                    .contentShape(.circle)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel("Abbrechen")
            .accessibilityIdentifier("wegpunkt-abbrechen")
        }
        .shadow(color: .black.opacity(0.14), radius: 10, y: 6)
    }
}

/// Auge je Etappe (Web legHid, localStorage nyc-leg-hid): ausgeblendete Wege, Schlüssel „Tag|>Ziel-ID“, nur in diesem Gerät
enum EtappenAus {
    static let speicher = "karte.etappenAus"
    static func schluessel(tag: String, nach: String) -> String { "\(tag)|>\(nach)" }
}
