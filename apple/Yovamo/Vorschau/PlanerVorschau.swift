import SwiftUI
import YovamoKern

#if DEBUG

/// Vorschau der Reise-Seiten ohne Firebase für den Bildvergleich mit der Web-App (Ferdinand 13.12.2026: „1:1 angleichen“).
/// Namen (apple/vorschau.txt): planer-reise, planer-planer, planer-tag, planer-unterkuenfte, planer-einstellungen.
/// Gleiche Beispielreise wie tests/vergleich/web-bilder.mjs (Kern `Beispielreise`). Änderungen bleiben lokal.
struct PlanerVorschau: View {
    let seite: String
    @State private var pfad = NavigationPath()
    private let heute = heuteSchluessel()


    var body: some View {
        let r = Beispielreise.reise(heute: heute)
        let json = (try? r.roh.jsonText()) ?? "{}"
        let kopf = ReiseKopf(id: r.id, felder: ["json": json, "owner": "u_me", "members": ["u_me"]])
        NavigationStack(path: $pfad) {
            ReiseAnsicht(kopf: kopf, uid: "u_me", vorschau: r)
        }
        .onAppear {
            switch seite {
            case "planer": pfad.append(ReiseWeg.planer)
            case "tag": pfad.append(ReiseWeg.tag(heute))
            case "unterkuenfte": pfad.append(ReiseWeg.unterkuenfte)
            case "einstellungen": pfad.append(ReiseWeg.einstellungen)
            default: break
            }
        }
    }
}
#endif

/// Einhängen in `Vorschau.quellen` (im Release-Bau immer nil)
func planerVorschau(_ name: String) -> AnyView? {
    #if DEBUG
    guard name.hasPrefix("planer-") else { return nil }
    let seite = String(name.dropFirst("planer-".count))
    guard ["reise", "planer", "tag", "unterkuenfte", "einstellungen"].contains(seite) else { return nil }
    return AnyView(PlanerVorschau(seite: seite))
    #else
    return nil
    #endif
}

#if DEBUG
#Preview("Reiseseite") { planerVorschau("planer-reise") ?? AnyView(Text("fehlt")) }
#Preview("Planer") { planerVorschau("planer-planer") ?? AnyView(Text("fehlt")) }
#Preview("Tagesplan") { planerVorschau("planer-tag") ?? AnyView(Text("fehlt")) }
#Preview("Unterkünfte") { planerVorschau("planer-unterkuenfte") ?? AnyView(Text("fehlt")) }
#Preview("Reise-Einstellungen") { planerVorschau("planer-einstellungen") ?? AnyView(Text("fehlt")) }
#endif
