import SwiftUI
import WidgetKit
import YovamoKern

/// Vorschau „unterwegs“ (nicht in vorschau.txt: das Ergebnis steht auf Sperr- und Home-Bildschirm, nicht in der App):
/// startet die Live-Anzeige mit der Beispielreise und legt die nächste Reise fürs Widget ab. Von UnterwegsTests benutzt.
func unterwegsVorschau(_ name: String) -> AnyView? {
    #if DEBUG
    guard name.hasPrefix("unterwegs") else { return nil }
    return AnyView(UnterwegsVorschau(kommend: name.hasSuffix("-kommend")))
    #else
    return nil
    #endif
}

#if DEBUG
struct UnterwegsVorschau: View {
    /// nur eine kommende Reise (Widget „Noch 5 Tage“) statt der laufenden
    let kommend: Bool
    @State private var modell = UnterwegsModell()
    @State private var stufe = 1
    var body: some View {
        VStack(spacing: 24) {
            Text("Live-Anzeige und Widget")
            Button("Stopp abhaken") { stufe += 1; zeigen() }
            Button("Beenden") { UnterwegsModell.leeren() }
            TimelineView(.periodic(from: .now, by: 1)) { _ in Text("laufend: \(LiveAnzeigen.laufend().count)") }
        }
        .task {
            let h = heuteSchluessel()
            let json = kommend ? #"{"name":"New York","start":"\#(Datum.plus(h, 5))","end":"\#(Datum.plus(h, 10))"}"# : ((try? reise.roh.jsonText()) ?? "{}")
            zeigen()
            await modell.widgetAblegen([ReiseKopf(id: "t_vorschau", felder: ["json": json, "owner": "u_me", "members": ["u_me"]])], uid: "u_me")
        }
    }
    private func zeigen() { if kommend { UnterwegsModell.leeren() } else { modell.vorschau(reise) } }

    /// Beispielreise mit sechs Stopps heute, die ersten `stufe` abgehakt
    private var reise: Reise {
        let h = heuteSchluessel(), b = Beispielreise.reise(heute: h)
        guard case .objekt(var o) = b.roh else { return b }
        let ids = ["p1", "p7", "p3", "s1", "p2", "p6"]
        o["order"] = .objekt([h: .liste(ids.map { .text($0) })])
        o["done"] = .objekt(Dictionary(uniqueKeysWithValues: ids.prefix(stufe).map { ($0, .zahl(1)) }))
        return Reise(id: b.id, roh: .objekt(o))
    }
}
#endif
