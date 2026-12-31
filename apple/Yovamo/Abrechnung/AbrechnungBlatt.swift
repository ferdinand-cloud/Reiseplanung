import SwiftUI
import YovamoKern

// Übersicht der Abrechnung (Web `kstRender`, #kstPop, Entwurf A „Ruhige Inseln“, Ferdinand 19.12.2026):
// Insel Gesamtkosten · „Du bekommst/schuldest“, Salden je Person mit „Begleichen ›“, Ausgaben nach Tag (Pastellkreis),
// Bezahlt-Liste, Einstellungen, Hinweis „Die App bewegt kein Geld“, Hauptaktion „Ausgabe hinzufügen“.
// Ausgabe, Begleichen und Einstellungen öffnen als Bereich über diesem Bereich (BEWEGUNG Block 2 Nr. 4/22).

struct AbrechnungBlatt: View {
    let reise: Reise
    let personen: ReiseModell.Personen
    let ich: String
    /// Aus dem Plus der Karte (Ferdinand 20.12.2026): sobald geladen, gleich „Ausgabe hinzufügen“ darüber öffnen (Web kstQuick)
    var neueAusgabe = false
    @State private var neuGezeigt = false
    @State private var modell = AbrechnungModell()
    @State private var ausgabe: AusgabeWahl?
    @State private var begleichen = false
    @State private var einstellungen = false

    var body: some View {
        let es = modell.ausgaben
        VStack(spacing: 0) {
            BereichKopf(titel: "Abrechnung", untertitel: "\(reise.name.isEmpty ? "Reise" : reise.name) · \(es.count) \(es.count == 1 ? "Ausgabe" : "Ausgaben")")
            ScrollView {
                VStack(spacing: 14) {
                    if !modell.geladen {
                        ProgressView().padding(.top, 40)
                    } else if let f = modell.fehler {
                        Text(f).foregroundStyle(Farbe.leise).padding(.top, 40)
                    } else {
                        inhalt
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
            .scrolltErstHoch()
            .weicheKante()
        }
        .hauptAktionUnten {
            if modell.geladen && modell.fehler == nil && !modell.konfig.zu {
                HauptAktion(titel: "Ausgabe hinzufügen", symbol: "plus") { ausgabe = AusgabeWahl(eintrag: nil) }
                    .accessibilityIdentifier("abrechnungHinzufuegen")
            }
        }
        .bereich()
        .environment(modell)
        .onAppear { modell.personenDaten = personen }
        .onChange(of: personen) { _, p in modell.personenDaten = p }
        .task(id: reise.id) { modell.starten(reise: reise.id, ich: ich) }
        .onDisappear { modell.stoppen() }
        .onChange(of: modell.geladen, initial: true) { _, g in
            guard neueAusgabe, g, !neuGezeigt, modell.fehler == nil, !modell.konfig.zu else { return }
            neuGezeigt = true
            // erst nach dem Hochfahren des Bereichs, sonst verwirft iOS das zweite Blatt („presentation in progress“)
            Task { try? await Task.sleep(for: .milliseconds(450)); ausgabe = AusgabeWahl(eintrag: nil) }
        }
        .sheet(item: $ausgabe) { w in
            AusgabeBlatt(reise: reise, eintrag: w.eintrag).environment(modell)
        }
        .sheet(isPresented: $begleichen) { BegleichenBlatt().environment(modell) }
        .sheet(isPresented: $einstellungen) { AbrechnungEinstellungen().environment(modell) }
        .speicherMeldung(Binding(get: { modell.meldung }, set: { modell.meldung = $0 }))
    }

    @ViewBuilder private var inhalt: some View {
        let kw = modell.konfig.waehrung
        let st = modell.stand
        let mein = st.saldo(ich)
        if modell.konfig.zu {
            Insel {
                HStack(spacing: 12) {
                    SymbolKreis(symbol: "lock")
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Abgeschlossen").font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                        Text("Alles ist beglichen. Änderungen sind gesperrt.").font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                    }
                    Spacer(minLength: 6)
                    if modell.admin {
                        Button("Wieder öffnen") { Task { await modell.abschliessen(false) } }
                            .font(.system(size: 14, weight: .medium)).tint(Farbe.akzent)
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 11)
            }
        }
        if !modell.fehlendeKurse.isEmpty {
            Button { einstellungen = true } label: {
                Text("Kurs fehlt für \(modell.fehlendeKurse.joined(separator: ", ")) – jetzt eintragen ›")
                    .font(.system(size: 13.5, weight: .medium)).foregroundStyle(Farbe.loeschen)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
            }
            .buttonStyle(.plain)
        }
        Insel {
            HStack(spacing: 0) {
                summe(titel: "Gesamtkosten", wert: Abrechnung.geld(st.gesamt, kw), farbe: Farbe.text, unter: "dein Anteil \(Abrechnung.geld(st.meins, kw))")
                Divider()
                summe(titel: mein > 0 ? "Du bekommst" : mein < 0 ? "Du schuldest" : "Dein Saldo", wert: Abrechnung.geld(abs(mein), kw),
                      farbe: mein > 0 ? Farbe.plus : mein < 0 ? Farbe.loeschen : Farbe.text, unter: mein == 0 ? "ausgeglichen" : nil)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        let andere = modell.personen.filter { $0 != ich }
        if !andere.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    InselTitel(text: "Salden")
                    Button("Begleichen ›") { begleichen = true }
                        .font(.system(size: 14, weight: .medium)).tint(Farbe.text).padding(.top, 6)
                }
                Insel {
                    ForEach(Array(andere.enumerated()), id: \.element) { i, p in
                        if i > 0 { InselLinie() }
                        let b = st.saldo(p)
                        HStack(spacing: 12) {
                            AbrechnungKreis(person: p)
                            Text(modell.name(p)).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text).lineLimit(1)
                            Spacer(minLength: 6)
                            VStack(alignment: .trailing, spacing: 1) {
                                Text(b > 0 ? "bekommt" : b < 0 ? "schuldet" : "ausgeglichen").font(.system(size: 13)).foregroundStyle(Farbe.leise)
                                if b != 0 {
                                    Text(Abrechnung.geld(abs(b), kw)).font(.system(size: 15.5, weight: .medium))
                                        .foregroundStyle(b > 0 ? Farbe.plus : Farbe.text)
                                }
                            }
                        }
                        .padding(.horizontal, 16).padding(.vertical, 10).frame(minHeight: 52)
                    }
                }
            }
        }
        ausgabenListe(kw)
        let zs = modell.zahlungen
        if !zs.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                InselTitel(text: "Bezahlt")
                Insel {
                    ForEach(Array(zs.enumerated()), id: \.element.id) { i, z in
                        if i > 0 { InselLinie() }
                        HStack(spacing: 12) {
                            SymbolKreis(symbol: "checkmark")
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(modell.name(z.zahler)) → \(modell.name(z.an))").font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                                Text(Date(timeIntervalSince1970: Double(z.datum) / 1000).formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "de_DE"))))
                                    .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                            }
                            Spacer(minLength: 6)
                            Text(Abrechnung.geld(z.betrag, z.waehrung)).font(.system(size: 15)).foregroundStyle(Farbe.text)
                        }
                        .padding(.horizontal, 16).padding(.vertical, 10)
                        .contextMenu {
                            if modell.darfAendern(z) {
                                Button("Zahlung entfernen", systemImage: "trash", role: .destructive) { Task { await modell.loeschen(z) } }
                            }
                        }
                    }
                }
            }
        }
        VStack(alignment: .leading, spacing: 8) {
            InselTitel(text: "Einstellungen")
            Insel {
                Button { einstellungen = true } label: {
                    InselZeile(titel: "Währung, Kurse, Gäste",
                               unter: ([kw] + modell.konfig.kurse.keys.sorted()).joined(separator: " · ")) { SymbolKreis(symbol: "globe") }
                }
                .buttonStyle(.plain)
            }
        }
        Label("Die App bewegt kein Geld. Sie rechnet nur und merkt sich, was bezahlt ist.", systemImage: "info.circle")
            .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
    }

    private func summe(titel: String, wert: String, farbe: Color, unter: String?) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(titel).font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
            Text(wert).font(.system(size: 24, weight: .semibold)).foregroundStyle(farbe).minimumScaleFactor(0.6).lineLimit(1)
                .contentTransition(.numericText())
            if let unter { Text(unter).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(1) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16).padding(.vertical, 14)
    }

    /// Ausgaben nach Reisetag (neueste zuerst), ohne Tag unter „Weitere“
    @ViewBuilder private func ausgabenListe(_ kw: String) -> some View {
        let es = modell.ausgaben.sorted { $0.datum != $1.datum ? $0.datum > $1.datum : $0.angelegt > $1.angelegt }
        if es.isEmpty {
            Text("Noch keine Ausgaben. Trag ein, was jemand für die Gruppe bezahlt hat.")
                .font(.system(size: 14)).foregroundStyle(Farbe.leise).multilineTextAlignment(.center)
                .frame(maxWidth: .infinity).padding(.vertical, 18)
        } else {
            let gruppen = Dictionary(grouping: es) { $0.tag }
            let tage = gruppen.keys.sorted { a, b in a == 0 ? false : b == 0 ? true : a > b }
            ForEach(tage, id: \.self) { t in
                let liste = gruppen[t] ?? []
                let summe = liste.reduce(0) { $0 + Int(sicher: (Double($1.betrag) * modell.konfig.kurs($1.waehrung)).rounded()) }
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        if t > 0 { TagKreis(nummer: t, groesse: 22) }
                        Text(t > 0 ? tagText(liste[0].datum) : "Weitere").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise)
                        Spacer()
                        Text(Abrechnung.geld(summe, kw)).font(.system(size: 13)).foregroundStyle(Farbe.leise)
                    }
                    .padding(.horizontal, 6).padding(.top, 6)
                    Insel {
                        ForEach(Array(liste.enumerated()), id: \.element.id) { i, e in
                            if i > 0 { InselLinie() }
                            Button { ausgabe = AusgabeWahl(eintrag: e) } label: { ausgabeZeile(e, kw) }
                                .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func tagText(_ ms: Int) -> String {
        Date(timeIntervalSince1970: Double(ms) / 1000).formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(Locale(identifier: "de_DE")))
    }

    private func ausgabeZeile(_ e: Abrechnung.Eintrag, _ kw: String) -> some View {
        let r = modell.konfig.kurs(e.waehrung)
        let mein = e.anteile[ich] ?? 0
        return HStack(spacing: 12) {
            SymbolKreis(symbol: Abrechnung.kategorieSymbol(e.kategorie))
            VStack(alignment: .leading, spacing: 2) {
                Text(e.titel.isEmpty ? "Ausgabe" : e.titel).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text).lineLimit(1)
                Text("\(e.zahler == ich ? "Du hast" : modell.name(e.zahler) + " hat") bezahlt · \(e.art == .gleich ? "gleich" : "ungleich")\(e.belege.isEmpty ? "" : " · Beleg")")
                    .font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(1)
            }
            Spacer(minLength: 6)
            VStack(alignment: .trailing, spacing: 1) {
                if e.waehrung != kw { Text(Abrechnung.geld(e.betrag, e.waehrung)).font(.system(size: 13)).foregroundStyle(Farbe.leise) }
                Text(r > 0 ? Abrechnung.geld(Int(sicher: (Double(e.betrag) * r).rounded()), kw) : "Kurs fehlt")
                    .font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                if mein > 0 && r > 0 {
                    Text("Dein Anteil \(Abrechnung.geld(Int(sicher: (Double(mein) * r).rounded()), kw))").font(.system(size: 13)).foregroundStyle(Farbe.leise)
                }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

struct AusgabeWahl: Identifiable {
    let id = UUID()
    let eintrag: Abrechnung.Eintrag?
}

/// Person als Kreis: Profilbild bzw. Anfangsbuchstabe; Gäste grau
struct AbrechnungKreis: View {
    let person: String
    var groesse: CGFloat = 32
    @Environment(AbrechnungModell.self) private var modell

    var body: some View {
        if modell.istGast(person) {
            Text(String(modell.name(person).prefix(1)).uppercased())
                .font(.system(size: groesse * 0.42, weight: .semibold))
                .foregroundStyle(Farbe.leise)
                .frame(width: groesse, height: groesse)
                .background(Farbe.feld, in: Circle())
        } else {
            ProfilBild(uid: person, groesse: groesse)
        }
    }
}

extension Farbe {
    /// „Du bekommst“ (gedämpftes Grün wie Web `.kst-card .pos`)
    nonisolated static let plus = Color(hex: 0x5E9A72)
}
