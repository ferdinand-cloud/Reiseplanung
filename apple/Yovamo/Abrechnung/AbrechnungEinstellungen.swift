import SwiftUI
import YovamoKern

// Einstellungen der Abrechnung (Web `kstSetRender`, #kstSet): Reisewährung (fest, sobald Einträge da sind),
// feste Kurse je Währung, Gäste ohne Konto mit Namen, eigener PayPal.me-Name. Solange abgeschlossen: nur PayPal.

struct AbrechnungEinstellungen: View {
    @Environment(AbrechnungModell.self) private var modell
    @Environment(\.dismiss) private var schliessen
    @State private var k = Abrechnung.Konfig()
    @State private var kurse: [String: String] = [:]
    @State private var neueWaehrung = ""
    @State private var gast = ""
    @State private var paypal = ""
    @State private var bereit = false
    /// Stand beim Öffnen: gespeichert wird nur, was hier geändert wurde
    @State private var basis = Abrechnung.Konfig()
    @State private var speichert = false

    private var zu: Bool { modell.konfig.zu }
    private var mitEintraegen: Bool { !modell.eintraege.isEmpty }
    /// Währungen, für die ein Kurs gebraucht wird oder eingetragen ist
    private var fremde: [String] {
        let kw = k.waehrung
        var w = Set(modell.eintraege.map(\.waehrung).filter { $0 != kw })
        w.formUnion(kurse.keys.filter { $0 != kw })
        return w.sorted()
    }

    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: "Währung, Kurse, Gäste")
            ScrollView {
                VStack(spacing: 14) {
                    VStack(alignment: .leading, spacing: 8) {
                        InselTitel(text: "Reisewährung")
                        Insel {
                            HStack {
                                Text("Salden in").font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                                Spacer()
                                Picker("Reisewährung", selection: Binding(get: { k.waehrung }, set: { waehrungWechseln($0) })) {
                                    ForEach(Abrechnung.waehrungen, id: \.self) { w in Text("\(Abrechnung.symbol(w)) \(w)").tag(w) }
                                }
                                .tint(Farbe.leise)
                                .disabled(mitEintraegen || zu)
                            }
                            .padding(.leading, 16).padding(.trailing, 8).frame(minHeight: 52)
                        }
                        if mitEintraegen {
                            Text("Fest, sobald Ausgaben eingetragen sind.").font(.system(size: 13)).foregroundStyle(Farbe.leise).padding(.horizontal, 18)
                        }
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        InselTitel(text: "Feste Kurse für die ganze Reise")
                        Insel {
                            ForEach(Array(fremde.enumerated()), id: \.element) { i, w in
                                if i > 0 { InselLinie(einzug: 16) }
                                HStack(spacing: 8) {
                                    Text("1 \(w) =").font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                                    Spacer()
                                    TextField("Kurs", text: Binding(get: { kurse[w] ?? "" }, set: { kurse[w] = $0 }))
                                        .keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 90)
                                        .foregroundStyle((kurse[w] ?? "").isEmpty ? Farbe.loeschen : Farbe.text)
                                    Text(k.waehrung).foregroundStyle(Farbe.leise)
                                }
                                .padding(.horizontal, 16).frame(minHeight: 50)
                            }
                            if !fremde.isEmpty { InselLinie(einzug: 16) }
                            HStack {
                                Text("Kurs hinzufügen").font(.system(size: 15.5)).foregroundStyle(Farbe.leise)
                                Spacer()
                                Picker("Währung", selection: $neueWaehrung) {
                                    Text("Währung").tag("")
                                    ForEach(Abrechnung.waehrungen.filter { $0 != k.waehrung && !fremde.contains($0) }, id: \.self) { Text($0).tag($0) }
                                }
                                .tint(Farbe.akzent)
                                .onChange(of: neueWaehrung) { _, w in
                                    guard !w.isEmpty else { return }
                                    kurse[w] = kurse[w] ?? ""
                                    neueWaehrung = ""
                                }
                            }
                            .padding(.leading, 16).padding(.trailing, 8).frame(minHeight: 50)
                        }
                        .disabled(zu)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        InselTitel(text: "Gäste ohne Konto")
                        Insel {
                            ForEach(Array(k.gaeste.keys.sorted().enumerated()), id: \.element) { i, g in
                                if i > 0 { InselLinie() }
                                HStack(spacing: 12) {
                                    Text(String((k.gaeste[g] ?? "?").prefix(1)).uppercased())
                                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise)
                                        .frame(width: 32, height: 32).background(Farbe.feld, in: Circle())
                                    Text(k.gaeste[g] ?? "Gast").font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                                    Spacer()
                                    // nur entfernen, solange der Gast in keiner Ausgabe vorkommt
                                    if !modell.eintraege.contains(where: { $0.zahler == g || $0.an == g || $0.anteile[g] != nil }) {
                                        Button { k.gaeste[g] = nil } label: {
                                            Image(systemName: "minus.circle").font(.system(size: 20, weight: .light)).foregroundStyle(Farbe.loeschen)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel("\(k.gaeste[g] ?? "Gast") entfernen")
                                    }
                                }
                                .padding(.horizontal, 16).frame(minHeight: 52)
                            }
                            if !k.gaeste.isEmpty { InselLinie() }
                            HStack(spacing: 12) {
                                SymbolKreis(symbol: "person.badge.plus")
                                TextField("Name des Gasts", text: $gast).textInputAutocapitalization(.words).submitLabel(.done)
                                    .onSubmit(gastHinzufuegen)
                                if !gast.trimmingCharacters(in: .whitespaces).isEmpty {
                                    Button("Hinzufügen", action: gastHinzufuegen).tint(Farbe.akzent)
                                }
                            }
                            .padding(.horizontal, 16).frame(minHeight: 52)
                        }
                        .disabled(zu)
                        Text("Gäste sehen nichts und brauchen kein Konto. Du trägst für sie ein.")
                            .font(.system(size: 13)).foregroundStyle(Farbe.leise).padding(.horizontal, 18)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        InselTitel(text: "Dein PayPal.me-Name")
                        Insel {
                            HStack(spacing: 4) {
                                Text("paypal.me/").foregroundStyle(Farbe.leise)
                                TextField("name", text: $paypal).textInputAutocapitalization(.never).autocorrectionDisabled()
                            }
                            .font(.system(size: 15.5))
                            .padding(.horizontal, 16).frame(minHeight: 52)
                        }
                        Text("Andere sehen beim Begleichen einen Link, um dir direkt zu zahlen.")
                            .font(.system(size: 13)).foregroundStyle(Farbe.leise).padding(.horizontal, 18)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
            .weicheKante()
            .scrollDismissesKeyboard(.interactively)
        }
        .hauptAktionUnten {
            HauptAktion(titel: speichert ? "Speichert …" : "Fertig") { speichern() }.disabled(speichert)
        }
        .bereich(nurHoch: true)
        .onAppear {
            guard !bereit else { return }
            bereit = true
            k = modell.konfig
            basis = k
            kurse = k.kurse.mapValues { Abrechnung.kurzText($0) }
            paypal = k.paypal[modell.ich] ?? ""
        }
    }

    /// Kurse gelten je Reisewährung: umrechnen oder neu erfragen (sonst galten die alten für die falsche Währung)
    private func waehrungWechseln(_ neu: String) {
        k.kurse = kurse.compactMapValues { Abrechnung.zahlLesen($0) }.filter { $0.value > 0 }
        k.waehrungWechseln(auf: neu)
        kurse = k.kurse.mapValues { Abrechnung.kurzText($0) }
    }

    private func gastHinzufuegen() {
        let n = gast.trimmingCharacters(in: .whitespaces)
        guard !n.isEmpty, k.gaeste.count < 30 else { return }
        k.gaeste["g_" + Abrechnung.neueId().dropFirst()] = String(n.prefix(40))
        gast = ""
    }

    private func speichern() {
        if !zu { gastHinzufuegen() }   // getippter Name ohne „Hinzufügen“ ging mit „Fertig“ verloren
        var neu = zu ? modell.konfig : k
        if !zu {
            var ku: [String: Double] = [:]
            for (w, t) in kurse {
                // unveränderter Text: genauen Wert behalten, nicht den gerundeten
                if let alt = k.kurse[w], w != neu.waehrung, Abrechnung.kurzText(alt) == t { ku[w] = alt; continue }
                if let r = Abrechnung.zahlLesen(t), r > 0, w != neu.waehrung { ku[w] = r }
            }
            neu.kurse = ku
        }
        let p = Abrechnung.paypalName(paypal)
        neu.paypal[modell.ich] = p.isEmpty ? nil : p
        guard neu != (zu ? modell.konfig : basis) else { schliessen(); return }
        speichert = true
        Task {
            let ok = await modell.konfigSpeichern(neu, basis: zu ? modell.konfig : basis)
            speichert = false
            if ok { schliessen() }
        }
    }
}
