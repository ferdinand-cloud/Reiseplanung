#if DEBUG
import SwiftUI
import YovamoKern

/// Vorschau der Reise-Seiten ohne Firebase für den Bildvergleich mit der Web-App (Ferdinand 13.12.2026: „1:1 angleichen“).
/// Start mit dem Argument `-vorschau <seite>`: reise, planer, tag, unterkuenfte, einstellungen.
/// Gleiche Beispielreise wie tests/vergleich/web-bilder.mjs (Kern `Beispielreise`). Änderungen bleiben lokal.
struct PlanerVorschau: View {
    let seite: String
    @State private var pfad = NavigationPath()
    private let heute = heuteSchluessel()

    static let seiten = ["reise", "planer", "tag", "unterkuenfte", "einstellungen"]

    /// Seite aus den Startargumenten (`-vorschau planer`), nil = normaler Start
    static var gewaehlt: String? {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-vorschau"), a.indices.contains(i + 1), seiten.contains(a[i + 1]) else { return nil }
        return a[i + 1]
    }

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
