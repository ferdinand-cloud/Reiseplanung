import SwiftUI
import YovamoKern

// Begleichen (Web `kstBgRender`, #kstBg, Ferdinand 19.12.2026: abhaken + PayPal.me-Link, Abschluss durch Admin):
// so wenige Zahlungen wie möglich, Kreis je Zahlung, PayPal-Link bei eigener Zahlung, eigener PayPal.me-Name,
// „Als bezahlt markieren“. Ausgeglichen → Admin „Abrechnung abschließen“ (Rückfrage) bzw. „wieder öffnen“.

struct BegleichenBlatt: View {
    @Environment(AbrechnungModell.self) private var modell
    /// Gewählte Zahlungen nach Inhalt, nicht nach Platz: Trägt jemand anderes gerade etwas ein, ändert sich die Liste,
    /// und die Wahl träfe sonst eine fremde Zahlung.
    @State private var gewaehlt: Set<String> = []
    @State private var bereit = false
    @State private var speichert = false
    @State private var abschliessenFragen = false
    @State private var einstellungen = false

    var body: some View {
        let kw = modell.konfig.waehrung
        let liste = Abrechnung.begleichen(modell.stand)
        let ich = modell.ich
        let zu = modell.konfig.zu
        VStack(spacing: 0) {
            BereichKopf(titel: "Begleichen", untertitel: liste.isEmpty ? "Alles ausgeglichen"
                        : "\(liste.count) \(liste.count == 1 ? "Zahlung gleicht" : "Zahlungen gleichen") alles aus")
            ScrollView {
                VStack(spacing: 14) {
                    if liste.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "checkmark").font(.system(size: 22, weight: .semibold)).foregroundStyle(Farbe.aufAkzent)
                                .frame(width: 48, height: 48).akzentFlaeche(Circle())
                            Text("Alles ausgeglichen").font(.system(size: 17, weight: .semibold)).foregroundStyle(Farbe.text)
                            Text(zu ? "Die Abrechnung ist abgeschlossen." : "Niemand schuldet noch jemandem etwas.")
                                .font(.system(size: 14)).foregroundStyle(Farbe.leise)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 28)
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                InselTitel(text: "Wer zahlt wem")
                                Text("so wenige Zahlungen wie möglich").font(.system(size: 13)).foregroundStyle(Farbe.leise).padding(.top, 6).fixedSize()
                            }
                            Insel {
                                ForEach(Array(liste.enumerated()), id: \.offset) { i, u in
                                    if i > 0 { InselLinie() }
                                    zeile(u, kw: kw, ich: ich, zu: zu)
                                }
                            }
                        }
                        paypal(liste, kw: kw, ich: ich)
                        Label("Die App bewegt kein Geld. Markiere eine Zahlung, sobald sie überwiesen oder bar übergeben wurde.", systemImage: "info.circle")
                            .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
            .weicheKante()
        }
        .hauptAktionUnten {
            if !liste.isEmpty && !zu {
                HauptAktion(titel: speichert ? "Speichert …" : "Als bezahlt markieren") {
                    let sel = liste.filter { gewaehlt.contains($0.kennung) }
                    speichert = true
                    Task {
                        if await modell.bezahlt(sel) { gewaehlt = [] }
                        speichert = false
                    }
                }
                .disabled(!liste.contains { gewaehlt.contains($0.kennung) } || speichert)
            } else if liste.isEmpty && modell.admin && !modell.eintraege.isEmpty {
                if zu {
                    HauptAktion(titel: "Abrechnung wieder öffnen") { Task { await modell.abschliessen(false) } }
                } else {
                    VStack(spacing: 6) {
                        Text("Danach kann niemand mehr etwas ändern, bis ein Admin wieder öffnet.")
                            .font(.system(size: 13)).foregroundStyle(Farbe.leise).multilineTextAlignment(.center).padding(.horizontal, 24)
                        HauptAktion(titel: "Abrechnung abschließen") { abschliessenFragen = true }
                    }
                }
            }
        }
        .bereich(nurHoch: true)
        .onAppear {
            guard !bereit else { return }
            bereit = true
            // eigene Zahlung vorwählen (wie `kstBgOpen`)
            if let u = liste.first(where: { $0.von == ich || $0.an == ich }) { gewaehlt = [u.kennung] }
        }
        .confirmationDialog("Abrechnung abschließen?", isPresented: $abschliessenFragen, titleVisibility: .visible) {
            Button("Abschließen") { Task { await modell.abschliessen(true) } }
        } message: {
            Text("Alles ist beglichen. Danach kann niemand mehr Ausgaben eintragen oder ändern, bis ein Admin wieder öffnet.")
        }
        .sheet(isPresented: $einstellungen) { AbrechnungEinstellungen().environment(modell) }
    }

    private func zeile(_ u: Abrechnung.Ueberweisung, kw: String, ich: String, zu: Bool) -> some View {
        let an = gewaehlt.contains(u.kennung)
        return Button {
            guard !zu else { return }
            if an { gewaehlt.remove(u.kennung) } else { gewaehlt.insert(u.kennung) }
        } label: {
            HStack(spacing: 10) {
                HStack(spacing: 2) {
                    AbrechnungKreis(person: u.von, groesse: 30)
                    Image(systemName: "arrow.right").font(.system(size: 10)).foregroundStyle(Farbe.leise)
                    AbrechnungKreis(person: u.an, groesse: 30)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(modell.name(u.von)) → \(modell.name(u.an))").font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text).lineLimit(1)
                    Text(u.an == ich ? "zahlt an dich" : u.von == ich ? "du zahlst" : "betrifft dich nicht")
                        .font(.system(size: 13)).foregroundStyle(Farbe.leise)
                }
                Spacer(minLength: 4)
                Text(Abrechnung.geld(u.cent, kw)).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                if !zu {
                    Image(systemName: an ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 24, weight: .light))
                        .foregroundStyle(an ? Farbe.akzent : Farbe.leise.opacity(0.6))
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(an ? .isSelected : [])
    }

    @ViewBuilder private func paypal(_ liste: [Abrechnung.Ueberweisung], kw: String, ich: String) -> some View {
        let pp = modell.konfig.paypal
        let zahlen = liste.filter { gewaehlt.contains($0.kennung) && $0.von == ich && pp[$0.an] != nil }
        VStack(alignment: .leading, spacing: 8) {
            InselTitel(text: "Außerhalb der App bezahlen")
            Insel {
                if zahlen.isEmpty {
                    InselZeile(titel: "PayPal", unter: "Wähle eine Zahlung von dir, um PayPal zu öffnen.", pfeil: false) {
                        SymbolKreis(symbol: "arrow.up.right.square")
                    }
                } else {
                    ForEach(Array(zahlen.enumerated()), id: \.offset) { i, u in
                        if i > 0 { InselLinie() }
                        if let name = pp[u.an], let url = Abrechnung.paypalLink(name: name, cent: u.cent, waehrung: kw) {
                            Link(destination: url) {
                                InselZeile(titel: "Mit PayPal an \(modell.name(u.an))", unter: "\(Abrechnung.geld(u.cent, kw)) · paypal.me/\(name)") {
                                    SymbolKreis(symbol: "arrow.up.right.square")
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                InselLinie()
                Button { einstellungen = true } label: {
                    InselZeile(titel: "Dein PayPal.me-Name",
                               unter: pp[ich].map { "paypal.me/\($0)" } ?? "Nicht hinterlegt – andere können dir dann direkt zahlen") {
                        SymbolKreis(symbol: "person")
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }
}
