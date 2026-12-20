import SwiftUI
import YovamoKern

/// Wegpunkte einer Etappe setzen (Web startViaPick/viaBanner/addVia, Datenfeld `via`):
/// Knopf an der Etappe im kompakten Plan → Karte im Wählmodus. Tipp auf die Karte setzt einen Punkt an der günstigsten Stelle,
/// Tipp auf einen Wegpunkt fragt von unten „Wegpunkt löschen?“ mit Löschen/Abbrechen (Ferdinand 20.12.2026, Web askConfirm);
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
    /// Rückfrage „Wegpunkt löschen?“ im Wählmodus: Etappe und Lage des angetippten Punkts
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

/// Rückfrage von unten vor dem Löschen eines Wegpunkts (Web askConfirm „Schwebende Glasinseln“, BEWEGUNG 2 Nr. 16):
/// oben Insel mit Symbol im Kreis, Titel/Text und „Löschen“ (gedämpft rot, volle Breite), darunter eigene Insel „Abbrechen“.
/// Bereich von unten (kein confirmationDialog: iOS 26 zeigt ihn als Blase, FALLEN 4). Wegwischen/Tipp daneben = Abbrechen.
struct WegpunktLoeschFrage: View {
    let loeschen: () -> Void
    @Environment(\.dismiss) private var schliessen

    var body: some View {
        VStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Image(systemName: "trash")
                        .font(.system(size: 17, weight: .regular))
                        .foregroundStyle(Farbe.loeschen)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Farbe.loeschen.opacity(0.14)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Wegpunkt löschen?").font(.headline).foregroundStyle(Farbe.text)
                        Text("Die Route führt dann nicht mehr über diesen Punkt.")
                            .font(.subheadline).foregroundStyle(Farbe.leise)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                Button {
                    loeschen()
                    schliessen()
                } label: {
                    Text("Löschen")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(Capsule().fill(Farbe.loeschen))
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("wegpunkt-loeschen")
            }
            .padding(16)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 30))
            Button { schliessen() } label: {
                Text("Abbrechen")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Farbe.text)
                    .frame(maxWidth: .infinity, minHeight: 56)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 30))
            .accessibilityIdentifier("wegpunkt-abbrechen")
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 8)
        .frame(maxHeight: .infinity, alignment: .bottom)
        .presentationDetents([.height(236)])
        .presentationBackground(.clear)
        .presentationDragIndicator(.hidden)
    }
}

/// Auge je Etappe (Web legHid, localStorage nyc-leg-hid): ausgeblendete Wege, Schlüssel „Tag|>Ziel-ID“, nur in diesem Gerät
enum EtappenAus {
    static let speicher = "karte.etappenAus"
    static func schluessel(tag: String, nach: String) -> String { "\(tag)|>\(nach)" }
}
