import SwiftUI
import MapKit

/// Station der Linienkarte (Web rtCard für Haltestellen außerhalb des NYC-Netzes, 15-blatt-navigation.js dstAt):
/// Name, Art, Linien, die dort gezeichnet sind, Hauptaktion „Hinlaufen“.
/// Abfahrten gibt es in der Web-App nur für New York (eigene Fahrplandaten) – hier noch nicht.
nonisolated struct Haltestelle: Identifiable, Equatable, Sendable {
    struct Linie: Equatable, Sendable {
        let name: String
        let farbe: String
    }
    let name: String
    let art: String
    let breite: Double
    let laenge: Double
    let linien: [Linie]
    var id: String { "\(name)|\(breite)|\(laenge)" }
}

struct HaltestelleBlatt: View {
    let station: Haltestelle

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            BereichKopf(titel: station.name, untertitel: station.art)
            if !station.linien.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(station.linien, id: \.name) { l in
                            let c = Self.farbe(l.farbe)
                            Text(l.name)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(Self.hell(l.farbe) ? Color.black : Color.white)
                                .padding(.horizontal, 8).frame(minWidth: 26, minHeight: 24)
                                .background(c, in: RoundedRectangle(cornerRadius: 6))
                        }
                    }
                }
            }
            Spacer(minLength: 0)
            HauptAktion(titel: "Hinlaufen", symbol: "location", aktion: {
                let item = MKMapItem(location: CLLocation(latitude: station.breite, longitude: station.laenge), address: nil)
                item.name = station.name
                _ = item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
            })
        }
        .padding(20)
        .bereich()
    }

    private static func wert(_ s: String) -> UInt32 { UInt32(s.dropFirst(), radix: 16) ?? 0x808183 }
    static func farbe(_ s: String) -> Color { Color(hex: wert(s)) }
    /// heller Grund → dunkle Schrift (Web txtCol)
    static func hell(_ s: String) -> Bool {
        let v = wert(s)
        let r = Double((v >> 16) & 255), g = Double((v >> 8) & 255), b = Double(v & 255)
        return (0.299 * r + 0.587 * g + 0.114 * b) > 170
    }
}
