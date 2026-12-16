import SwiftUI
import YovamoKern

// Zuständig: Haupt-Thread (Ortskarte der Karte, Abgleich 16.12.2026). Web 04-konto-freunde.js `openItemVis`/`itemVis`,
// Knopf `.jp-pv` an der Notiz bzw. `.pv-iv` am Foto: „Notiz sichtbar für“ Privat · Reise · Freunde (nie höher als der Ort).

/// Kleiner Knopf „🔒 Privat ⌄“ mit Menü für die Sichtbarkeit einer Notiz oder eines Fotos.
/// Ist der ganze Ort privat, steht nur „privat“ da (Web `jp-pv on`). Speichert über `ReiseModell.aendernMit` (Kern `Sichtbarkeit.inhaltSetzen`).
struct InhaltSichtbarkeit: View {
    let modell: ReiseModell
    let inhalt: Sichtbarkeit.Inhalt
    let ort: String
    @State private var meldung: String?

    private var roh: JSONWert { modell.reise?.roh ?? .objekt([:]) }
    private var ortPrivat: Bool { Sichtbarkeit.istPrivat(roh, ort: ort) }
    private var jetzt: Sichtbarkeit.Stufe { Sichtbarkeit.inhaltStufe(roh, inhalt, ort: ort) }
    private var titel: String { if case .foto = inhalt { return "Foto sichtbar für" }; return "Notiz sichtbar für" }

    var body: some View {
        Group {
            if ortPrivat {
                kapsel(.privat, pfeil: false)
            } else {
                Menu {
                    Section(titel) {
                        ForEach([Sichtbarkeit.Stufe.privat, .reise, .freunde]) { s in
                            let sperre = Sichtbarkeit.inhaltSperre(roh, ort: ort, neu: s)
                            Button {
                                setzen(s)
                            } label: {
                                Label {
                                    Text(s.name)
                                    Text(s == .freunde && sperre != nil ? "Ort ist nicht veröffentlicht" : s == .freunde ? "+ Freunde" : s.unterzeile)
                                } icon: {
                                    Image(systemName: s == jetzt ? "checkmark" : s.symbol)
                                }
                            }
                            .disabled(sperre != nil)
                        }
                    }
                } label: {
                    kapsel(jetzt, pfeil: true)
                }
                .accessibilityLabel("\(titel): \(jetzt.name)")
            }
        }
        .alert(meldung ?? "", isPresented: Binding(get: { meldung != nil }, set: { if !$0 { meldung = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    private func kapsel(_ s: Sichtbarkeit.Stufe, pfeil: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: s.symbol).font(.system(size: 11))
            Text(pfeil ? s.name : "privat").font(.system(size: 12.5, weight: .medium))
            if pfeil { Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold)) }
        }
        .foregroundStyle(Farbe.leise)
        .padding(.horizontal, 9)
        .frame(height: 26)
        .background(Farbe.feld, in: Capsule())
    }

    private func setzen(_ s: Sichtbarkeit.Stufe) {
        guard s != jetzt else { return }
        UISelectionFeedbackGenerator().selectionChanged()
        let i = inhalt, o = ort
        Task {
            if let f = await modell.aendernMit({ Sichtbarkeit.inhaltSetzen($0, i, ort: o, neu: s) }) { meldung = f }
        }
    }
}
