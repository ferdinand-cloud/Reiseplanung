import SwiftUI
import YovamoKern

// Zuständig: Thread „Reisepass Pass-Leiste“. Vorschauen „reisepass-leiste“ (Zeile im Profil, Tipp öffnet die Vollansicht)
// und „reisepass-voll“ (Vollansicht direkt) mit festen Beispielreisen, ohne Firebase.
func reisepassVorschau(_ name: String) -> AnyView? {
    switch name {
    case "reisepass-leiste": AnyView(ReisepassVorschau(voll: false))
    case "reisepass-voll": AnyView(ReisepassVorschau(voll: true))
    default: nil
    }
}

struct ReisepassVorschau: View {
    let voll: Bool
    @State private var geoeffnet: String?

    static let reisen: [(id: String, name: String, ort: String, la: Double, lo: Double, cc: String, von: String, bis: String, mo: String?)] = [
        ("t_ny", "New York", "New York", 40.71, -74.0, "US", "2026-10-02", "2026-10-09", "mo:newyork"),
        ("t_lis", "Lissabon & Porto", "Lissabon", 38.72, -9.14, "PT", "2026-09-02", "2026-09-10", "mo:lissabon"),
        ("t_kyo", "Kyoto", "Kyoto", 35.01, 135.77, "JP", "2025-04-01", "2025-04-12", "mo:stadt"),
        ("t_dom", "Karibik", "Santo Domingo", 18.47, -69.9, "DO", "2024-02-01", "2024-02-10", "mo:insel"),
        ("t_alg", "Algarve", "Faro", 37.02, -7.93, "PT", "2021-08-05", "2021-08-15", nil)
    ]
    static var koepfe: [ReiseKopf] {
        reisen.map { r in
            let cover = r.mo.map { #","cover":{"mo":"\#($0.dropFirst(3))"}"# } ?? ""
            return ReiseKopf(id: r.id, felder: ["json": #"{"name":"\#(r.name)","start":"\#(r.von)","end":"\#(r.bis)"\#(cover)}"#, "owner": "u_me", "members": ["u_me"]])
        }
    }
    static var siegel: [PassSiegel] {
        PassSiegel.aus(reisen.map { PassSiegel.Stelle(reise: $0.id, name: $0.ort, breite: $0.la, laenge: $0.lo) },
                       zeitJe: Dictionary(uniqueKeysWithValues: reisen.map { ($0.id, $0.von) })) { la, lo in
            reisen.first { $0.la == la && $0.lo == lo }?.cc
        }
    }

    var body: some View {
        if voll {
            ReisepassVoll(siegel: Self.siegel, koepfe: Self.koepfe, oeffnen: { geoeffnet = $0.name }, nachtragen: {}, zurKarte: {})
                .overlay(alignment: .bottom) { if let g = geoeffnet { Text("geöffnet: \(g)").font(.caption).padding(6).background(.white).accessibilityIdentifier("vorschau-geoeffnet") } }
        } else {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        PassLeiste(siegel: Self.siegel, koepfe: Self.koepfe, oeffnen: { geoeffnet = $0.name }, nachtragen: {}, zurKarte: {})
                            .padding(.top, 4).padding(.bottom, 14)
                        if let g = geoeffnet { Text("geöffnet: \(g)").font(.caption).accessibilityIdentifier("vorschau-geoeffnet") }
                    }
                    .padding(.horizontal, 16)
                }
                .scrollGrundAus()
                .background(Farbe.grund)
                .navigationTitle("Profil")
            }
        }
    }
}
