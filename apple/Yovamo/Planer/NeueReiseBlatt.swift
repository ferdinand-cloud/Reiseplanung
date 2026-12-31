import SwiftUI
import FirebaseAuth
import YovamoKern

/// Neue Reise anlegen als Bereich von unten, Aufbau wie die Web-App (`tripnew`, 17-wunschliste-reise.js, zwei Schritte):
/// **Schritt 1** großer Name „Wie heißt die Reise?“, Kapseln „Termin steht · Weiß ich noch nicht“, Kalender direkt im Bereich
/// (zwei Tipps: Anreise, dann Abreise, `nwCalHTML`/`nwDay`), Zusammenfassung, „Weiter“.
/// **Schritt 2** (alles optional, `step===2`): Reiseziele mit Nächten − / + (`nnstep`), Mitreisende (`nwInvHTML`),
/// gemerkte Orte übernehmen (`nwZHTML`), „Anlegen“. iPhone: × rechts, Hauptaktion unten, Schritt 2 als Push (Zurückwischen).
/// Einbinden: `.sheet(isPresented: $neu) { NeueReiseBlatt(uid: uid) { id in … } }`
struct NeueReiseBlatt: View {
    let uid: String
    /// Vorgaben (Web `zPlanTrip`, „Reise planen“ auf der Zielseite): füllen Name und Reiseziele beim Öffnen, nur wenn leer
    var vorlageName = ""
    var vorlageZiele: [ReiseAnlegen.Ziel] = []
    var fertig: (String) -> Void = { _ in }
    @State private var name = ""
    @State private var option = false
    @State private var start = ""
    @State private var ende = ""
    @State private var monat = NeueReiseBlatt.monatsAnfang(heuteSchluessel())
    @State private var schritt2 = false
    @State private var fehler1: String?
    @State private var ziele: [ReiseAnlegen.Ziel] = []
    @State private var naechte: [Int] = []
    /// Nächte von Hand geändert → beim Hinzufügen nicht neu verteilen
    @State private var vonHand = false
    @State private var suche = false
    @State private var laeuft = false
    @State private var meldung: String?
    /// Reise steht schon, eine Einladung nicht: erst die Meldung zeigen, dann schließen (sonst verschwindet sie mit dem Bereich)
    @State private var angelegt: String?
    /// Mitreisende (Web `d.inv`): Mail + uid der Freunde, eingeladen nach dem Anlegen
    @State private var eingeladen: [Mitreisend] = []
    @State private var freundeWahl = false
    @State private var freunde = FreundeModell.shared
    /// Web `nwzt`: gemerkte Orte aus passenden Zielen gleich mit übernehmen (Standard an)
    @State private var zielOrte = true
    @State private var zieleModell = ZieleModell.shared
    @FocusState private var nameFokus: Bool
    @Environment(\.dismiss) private var schliessen

    struct Mitreisend: Hashable { let uid: String; let mail: String }

    private var zeitraumOk: Bool { !start.isEmpty && !ende.isEmpty }
    private var kette: Bool { !option && zeitraumOk && ziele.count > 1 }
    private var gesamt: Int { zeitraumOk ? max(0, Datum.naechte(start, ende)) : 0 }

    var body: some View {
        NavigationStack {
            schritt1
                .navigationDestination(isPresented: $schritt2) { schritt2Seite }
        }
        .presentationDetents([.large])
        .blattGrund()
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(!name.isEmpty || !ziele.isEmpty)
        .task { zieleModell.starten(uid: uid); if !uid.isEmpty { freunde.starten(uid: uid) } }
        .onAppear {
            if name.isEmpty && !vorlageName.isEmpty { name = vorlageName }
            if ziele.isEmpty && !vorlageZiele.isEmpty { ziele = vorlageZiele }
            nameFokus = name.isEmpty
        }
        .alert(meldung ?? "", isPresented: Binding(get: { meldung != nil }, set: { if !$0 { meldung = nil } })) {
            Button("OK", role: .cancel) { if let id = angelegt { fertig(id) } }
        }
    }

    // MARK: Schritt 1

    private var schritt1: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                SchrittPunkte(aktiv: 1).padding(.bottom, 14)
                // Web `.nw-big`: großer Name, Hinweis darunter
                TextField("Wie heißt die Reise?", text: $name)
                    .font(.system(size: 32, weight: .semibold))
                    .focused($nameFokus)
                    .submitLabel(.done)
                    .accessibilityLabel("Name")
                Text("z. B. Portugal im Dezember")
                    .font(.system(size: 15)).foregroundStyle(Farbe.leise).padding(.top, 4)
                // Web `.nw-chips`: Termin steht · Weiß ich noch nicht
                HStack(spacing: 10) {
                    terminKapsel("Termin steht", an: !option) { option = false }
                    terminKapsel("Weiß ich noch nicht", an: option) { option = true }
                }
                .padding(.top, 22)
                if option {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: "calendar").font(.system(size: 18, weight: .light)).foregroundStyle(Farbe.leise)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Als Option anlegen").font(.system(size: 16, weight: .semibold)).foregroundStyle(Farbe.text)
                            Text("Sammle schon Orte. Den Termin trägst du später ein.").font(.system(size: 14)).foregroundStyle(Farbe.leise)
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Farbe.feld, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .padding(.top, 16)
                    .transition(.opacity)
                } else {
                    ReiseKalender(start: $start, ende: $ende, monat: $monat)
                        .padding(.top, 16)
                        .transition(.opacity)
                    // Web `.nw-sum`: „Anreise antippen · dann Abreise“ bzw. Zeitraum · Nächte
                    HStack(alignment: .firstTextBaseline) {
                        Text(start.isEmpty ? "Anreise antippen" : "\(Self.pille(start)) – \(ende.isEmpty ? "…" : Self.pille(ende))")
                            .font(.system(size: 16, weight: .semibold)).foregroundStyle(Farbe.text)
                        Spacer(minLength: 8)
                        Text(zeitraumOk ? Self.naechteText(gesamt) : start.isEmpty ? "dann Abreise" : "Jetzt Abreise antippen")
                            .font(.system(size: 15)).foregroundStyle(Farbe.leise)
                            .contentTransition(.numericText())
                    }
                    .padding(.horizontal, 6)
                    .padding(.top, 14)
                }
                if let fehler1 {
                    Text(fehler1).font(.system(size: 14)).foregroundStyle(Farbe.loeschen).padding(.top, 12)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 6)
            .animation(.smooth(duration: 0.28), value: option)
        }
        .scrollGrundAus()
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle("Neue Reise")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) } }
        .safeAreaInset(edge: .bottom) { HauptAktion(titel: "Weiter") { weiter() } }
        .sensoryFeedback(.selection, trigger: start + ende)
    }

    private func terminKapsel(_ titel: String, an: Bool, _ aktion: @escaping () -> Void) -> some View {
        Button {
            fehler1 = nil
            aktion()
        } label: {
            Text(titel)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(an ? Farbe.aufAkzent : Farbe.leise)
                .padding(.horizontal, 16).frame(height: 40)
                .akzentWahl(an, sonst: Farbe.feld, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(an ? .isSelected : [])
    }

    /// `tfSubmit` Schritt 1: prüfen, dann Schritt 2 (Reiseziel erst über „+ Reiseziel hinzufügen“, keine Tastatur beim Wechsel)
    private func weiter() {
        let f = ReiseAnlegen.fehler(name: name, start: option ? nil : (start.isEmpty ? "-" : start), ende: option ? nil : (ende.isEmpty ? "-" : ende))
        withAnimation(.smooth(duration: 0.25)) { fehler1 = f }
        guard f == nil else { return }
        nameFokus = false
        naechteNeu()
        schritt2 = true
    }

    // MARK: Schritt 2

    private var schritt2Seite: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                SchrittPunkte(aktiv: 2).padding(.bottom, 6)
                // Web `.tf-ctx`: Name fett, Zeitraum · Nächte bzw. „Option ohne Termin“
                VStack(alignment: .leading, spacing: 2) {
                    Text(name.trimmingCharacters(in: .whitespaces)).font(.system(size: 20, weight: .bold)).foregroundStyle(Farbe.text)
                    Text(option ? "Option ohne Termin" : "\(Zeitraum.text(start: start, ende: ende) ?? "") · \(Self.naechteText(gesamt))")
                        .font(.system(size: 15)).foregroundStyle(Farbe.leise)
                }
                .padding(.horizontal, 4).padding(.bottom, 10)

                titel("Reiseziele", optional: !kette)
                Insel {
                    ForEach(Array(ziele.enumerated()), id: \.offset) { i, z in
                        zielZeile(i, z)
                        InselLinie()
                    }
                    Button { suche = true } label: {
                        InselZeile(titel: ziele.isEmpty ? "Reiseziel hinzufügen" : "Weiteres Reiseziel", pfeil: false) {
                            SymbolKreis(symbol: "plus")
                        }
                    }
                    .buttonStyle(.plain)
                }
                if kette && naechte.reduce(0, +) < gesamt {
                    Text("Noch \(Self.naechteText(gesamt - naechte.reduce(0, +))) frei – mit + bei einem Ziel verteilen.")
                        .font(.system(size: 13.5)).foregroundStyle(Farbe.leise).padding(.horizontal, 6)
                }

                if !uid.isEmpty {
                    titel("Mitreisende", optional: true).padding(.top, 10)
                    Insel {
                        ForEach(eingeladen, id: \.self) { p in
                            HStack(spacing: 12) {
                                ProfilBild(uid: p.uid, groesse: 32)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(anzeigeName(p)).font(.system(size: 16, weight: .semibold)).foregroundStyle(Farbe.text).lineLimit(1)
                                    Text("Mitreisende · wird eingeladen").font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                                }
                                Spacer()
                                Button {
                                    withAnimation(.smooth(duration: 0.25)) { eingeladen.removeAll { $0 == p } }
                                } label: {
                                    Image(systemName: "xmark").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise)
                                        .frame(width: 32, height: 32).contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("\(anzeigeName(p)) nicht einladen")
                            }
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            InselLinie()
                        }
                        if freundesListe.isEmpty && eingeladen.isEmpty {
                            Text("Noch keine Freunde – einladen kannst du später unter Mitreisende.")
                                .font(.system(size: 14)).foregroundStyle(Farbe.leise)
                                .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                        } else {
                            Button { freundeWahl = true } label: {
                                InselZeile(titel: "Freunde einladen", pfeil: false) { SymbolKreis(symbol: "person.badge.plus") }
                            }
                            .buttonStyle(.plain)
                            .disabled(freundesListe.isEmpty)
                        }
                    }
                }

                let angebot = zielAngebot
                if !angebot.isEmpty {
                    titel("Gemerkte Orte", optional: false).padding(.top, 10)
                    Insel {
                        Toggle(isOn: $zielOrte) {
                            HStack(spacing: 12) {
                                SymbolKreis(symbol: "bookmark")
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(angebot.count == 1 ? "1 gemerkten Ort übernehmen" : "\(angebot.count) gemerkte Orte übernehmen")
                                        .font(.system(size: 16, weight: .semibold)).foregroundStyle(Farbe.text)
                                    Text(angebotUnter(angebot)).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(2)
                                }
                            }
                        }
                        .tint(Farbe.akzent)
                        .padding(.horizontal, 16).padding(.vertical, 12)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 20)
            .animation(.smooth(duration: 0.3), value: ziele.count)
            .animation(.smooth(duration: 0.25), value: naechte)
        }
        .scrollGrundAus()
        .background(Farbe.grund)
        .navigationTitle("Neue Reise")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) } }
        .safeAreaInset(edge: .bottom) {
            HauptAktion(titel: laeuft ? "Wird angelegt …" : "Anlegen") { anlegen() }
                .disabled(laeuft)
        }
        .sheet(isPresented: $suche) { Group {
            OrtSucheAnsicht(titel: "Reiseziel suchen") { t in
                ziele.append(.init(name: t.name, breite: t.breite, laenge: t.laenge))
                naechteNeu()
            }
        }.blattGrund() }
        .sheet(isPresented: $freundeWahl) { freundeBlatt }
    }

    private func titel(_ t: String, optional: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(t).font(.system(size: 14, weight: .semibold)).foregroundStyle(Farbe.leise)
            if optional { Text("optional").font(.system(size: 13)).foregroundStyle(Farbe.leise.opacity(0.7)) }
        }
        .padding(.horizontal, 6)
    }

    /// Ziel-Zeile (`tf-item zc`): Name, Zeitraum bzw. „ganze Reise“, bei mehreren Zielen „− n Nächte +“; Halten = ordnen/entfernen
    private func zielZeile(_ i: Int, _ z: ReiseAnlegen.Ziel) -> some View {
        let zr = kette ? ReiseAnlegen.zeitraeume(start: start, ende: ende, naechte: naechte) : []
        let nn = i < naechte.count ? naechte[i] : 0
        let unter: String = option ? "Termin offen"
            : !kette ? "ganze Reise"
            : nn > 0 && i < zr.count ? "\(Self.kurzTag(zr[i].von))–\(Self.kurzTag(zr[i].bis))"
            : "ohne Nacht · \(i < zr.count ? Self.kurzTag(zr[i].von) : "")"
        let lageFehlt = z.breite == nil || z.laenge == nil
        return HStack(spacing: 12) {
            SymbolKreis(symbol: "mappin")
            VStack(alignment: .leading, spacing: 2) {
                Text(z.name).font(.system(size: 16.5, weight: .semibold)).foregroundStyle(Farbe.text).lineLimit(1)
                Text(unter + (lageFehlt ? " · Lage fehlt" : "")).font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                    .lineLimit(1).minimumScaleFactor(0.85).contentTransition(.numericText())
            }
            .layoutPriority(1)
            Spacer(minLength: 6)
            if kette {
                HStack(spacing: 2) {
                    nachtKnopf(i, -1, aus: nn == 0)
                    HStack(alignment: .firstTextBaseline, spacing: 3) {
                        Text("\(nn)").font(.system(size: 16, weight: .semibold)).foregroundStyle(Farbe.text).contentTransition(.numericText())
                        Text(nn == 1 ? "Nacht" : "Nächte").font(.system(size: 13)).foregroundStyle(Farbe.leise)
                    }
                    .frame(minWidth: 56)
                    .accessibilityElement(children: .combine)
                    nachtKnopf(i, 1, aus: naechte.reduce(0, +) >= gesamt)
                }
                .padding(.horizontal, 2).frame(height: 36)
                .background(Farbe.feld, in: Capsule())
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 11)
        .contentShape(Rectangle())
        .contextMenu {
            if ziele.count > 1 {
                Button { verschieben(i, -1) } label: { Label("Nach oben", systemImage: "arrow.up") }.disabled(i == 0)
                Button { verschieben(i, 1) } label: { Label("Nach unten", systemImage: "arrow.down") }.disabled(i == ziele.count - 1)
                Divider()
            }
            Button(role: .destructive) { entfernen(i) } label: { Label("Entfernen", systemImage: "trash") }
        }
    }

    private func nachtKnopf(_ i: Int, _ d: Int, aus: Bool) -> some View {
        Button {
            guard i < naechte.count else { return }
            naechte[i] = max(0, naechte[i] + d)
            vonHand = true
        } label: {
            Image(systemName: d < 0 ? "minus" : "plus")
                .font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.text)
                .frame(width: 32, height: 32).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(aus).opacity(aus ? 0.35 : 1)
        .accessibilityLabel(d < 0 ? "Eine Nacht weniger" : "Eine Nacht mehr")
    }

    private func entfernen(_ i: Int) {
        guard ziele.indices.contains(i) else { return }
        ziele.remove(at: i)
        if naechte.indices.contains(i) { naechte.remove(at: i) }
        if !vonHand || naechte.count != ziele.count { naechteNeu() }
    }

    private func verschieben(_ i: Int, _ d: Int) {
        let j = i + d
        guard ziele.indices.contains(i), ziele.indices.contains(j) else { return }
        withAnimation(.smooth(duration: 0.3)) {
            ziele.swapAt(i, j)
            if naechte.indices.contains(i) && naechte.indices.contains(j) { naechte.swapAt(i, j) }
        }
    }

    /// Nächte gleichmäßig verteilen (`ortInit`), solange niemand von Hand geändert hat; sonst neue Ziele mit 0 anhängen
    private func naechteNeu() {
        guard kette else { naechte = Array(repeating: 0, count: ziele.count); vonHand = false; return }
        if vonHand && naechte.count < ziele.count {
            naechte += Array(repeating: 0, count: ziele.count - naechte.count)
        } else {
            naechte = ReiseAnlegen.naechteVorschlag(start: start, ende: ende, anzahl: ziele.count)
            vonHand = false
        }
    }

    // MARK: Mitreisende

    private var freundesListe: [Mitreisend] {
        let k = freunde.kreis
        return k.freunde.compactMap { u in
            guard let m = k.mails[u], ReiseRollen.gueltig(m), u != uid else { return nil }
            return Mitreisend(uid: u, mail: ReiseRollen.normal(m))
        }
    }

    private func anzeigeName(_ p: Mitreisend) -> String {
        let n = ProfilLader.shared.name(p.uid)
        return n.isEmpty ? p.mail : n
    }

    /// Freunde-Auswahl (Web `frsPopOpen("Mitreisende einladen")`): Haken je Person, „Fertig“
    private var freundeBlatt: some View {
        NavigationStack {
            List(freundesListe, id: \.self) { f in
                let an = eingeladen.contains(f)
                Button {
                    withAnimation(.smooth(duration: 0.2)) {
                        if an { eingeladen.removeAll { $0 == f } } else { eingeladen.append(f) }
                    }
                } label: {
                    HStack(spacing: 12) {
                        ProfilBild(uid: f.uid, groesse: 34)
                        Text(anzeigeName(f)).font(.system(size: 16)).foregroundStyle(Farbe.text)
                        Spacer()
                        Image(systemName: an ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 20)).foregroundStyle(an ? Farbe.akzent : Farbe.leise.opacity(0.5))
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(an ? .isSelected : [])
            }
            .navigationTitle("Mitreisende einladen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { freundeWahl = false } label: { Image(systemName: "xmark") }.tint(Farbe.text) } }
            .safeAreaInset(edge: .bottom) { HauptAktion(titel: "Fertig") { freundeWahl = false } }
        }
        .presentationDetents([.medium, .large])
        .blattGrund()
    }

    // MARK: Anlegen

    private func anlegen() {
        let s = option ? nil : start, e = option ? nil : ende
        if let f = ReiseAnlegen.fehler(name: name, start: s, ende: e) { meldung = f; return }
        var roh = ReiseAnlegen.reise(id: ReiseBearbeiten.neueId("t"), name: name, start: s, ende: e, ziele: ziele,
                                     naechte: kette && naechte.count == ziele.count ? naechte : nil)
        // Web tfSubmit `nwZ` → zTake: gemerkte Orte der passenden Ziele gleich in die neue Reise
        if zielOrte {
            let a = GemerktZiele.angebot(fuer: Reise(id: roh["id"]?.text ?? "", roh: roh), ziele: zieleModell.ziele)
            if !a.isEmpty { roh = ReiseAenderung.gemerkt(GemerktZiele.uebernehmen(a) { ReiseBearbeiten.neueId("w") }).anwenden(auf: roh) }
        }
        let mail = Auth.auth().currentUser?.email ?? ""
        let einladen = eingeladen.map(\.mail)
        laeuft = true
        Task {
            defer { laeuft = false }
            do {
                let id = try await ReiseSpeicher.anlegen(roh, uid: uid, mail: mail, heute: heuteSchluessel(),
                                                         minutenOst: TimeZone.current.secondsFromGMT() / 60)
                // Web `nwI` → Einladung je Person nach dem Anlegen (keine E-Mail, die Einladung erscheint in der App)
                var offen = 0
                for m in einladen {
                    do { try await PersonenVerwalten.einladen(reise: id, mail: m, alsBeobachter: false) } catch { offen += 1 }
                }
                if offen > 0 {
                    angelegt = id
                    meldung = offen == 1 ? "Reise angelegt, eine Einladung hat nicht geklappt. Lade unter Mitreisende erneut ein."
                                         : "Reise angelegt, \(offen) Einladungen haben nicht geklappt. Lade unter Mitreisende erneut ein."
                } else {
                    fertig(id)
                    schliessen()
                }
            } catch {
                meldung = (error as? LocalizedError)?.errorDescription ?? "Anlegen hat nicht geklappt. Nichts gespeichert."
            }
        }
    }

    /// Gemerkte Orte aus Zielen, die zu den eingetragenen Reisezielen passen (Web `nwZItems`)
    private var zielAngebot: [GemerktZiele.Angebot] {
        guard !ziele.isEmpty else { return [] }
        let roh = ReiseAnlegen.reise(id: "entwurf", name: name, start: option ? nil : start, ende: option ? nil : ende, ziele: ziele)
        return GemerktZiele.angebot(fuer: Reise(id: "entwurf", roh: roh), ziele: zieleModell.ziele)
    }

    /// „3 in Lissabon · 2 in Porto“: je Reiseziel unter 40 km, sonst Name des gemerkten Ziels (Web `nwZHTML`)
    private func angebotUnter(_ a: [GemerktZiele.Angebot]) -> String {
        var reihe: [String] = [], zahl: [String: Int] = [:]
        for x in a {
            let l = Lage.aus(x.ort.roh)
            let k = ziele.first { z in
                guard let l, let b = z.breite, let g = z.laenge else { return false }
                return Lage(breite: b, laenge: g).entfernung(l) < 40_000
            }?.name ?? x.zielName
            if zahl[k] == nil { reihe.append(k) }
            zahl[k, default: 0] += 1
        }
        return reihe.map { "\(zahl[$0] ?? 0) in \($0)" }.joined(separator: " · ")
    }

    // MARK: Texte

    /// `tfNights`: „5 Nächte“, „Tagesausflug“
    static func naechteText(_ n: Int) -> String { n > 0 ? Datum.naechteText(n) : "Tagesausflug" }

    private static let wt = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]
    private static let mon = ["Jan.", "Feb.", "März", "Apr.", "Mai", "Juni", "Juli", "Aug.", "Sep.", "Okt.", "Nov.", "Dez."]

    /// `tfPillTxt("d")`: „Mi, 16. Dez.“ (anderes Jahr mit „ 27“)
    static func pille(_ k: String) -> String {
        guard let d = ZeitraumBlatt.datum(k) else { return k }
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        let t = c.dateComponents([.weekday, .day, .month, .year], from: d)
        let jahr = Int(heuteSchluessel().prefix(4)) ?? 0
        return "\(wt[(t.weekday ?? 1) - 1]), \(t.day ?? 0). \(mon[(t.month ?? 1) - 1])" + (t.year != jahr ? " \((t.year ?? 0) % 100)" : "")
    }

    /// „14.12.“ (`shortD`)
    static func kurzTag(_ k: String) -> String {
        let t = k.split(separator: "-")
        guard t.count == 3, let m = Int(t[1]), let d = Int(t[2]) else { return k }
        return "\(d).\(m)."
    }

    static func monatsAnfang(_ k: String) -> String { String(k.prefix(7)) + "-01" }
}

/// Zwei Striche oben (Web `.nw-steps`): Schritt 1 von 2
private struct SchrittPunkte: View {
    let aktiv: Int
    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...2, id: \.self) { i in
                Capsule().fill(i <= aktiv ? Farbe.akzent : Farbe.feld).frame(width: 22, height: 4)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement()
        .accessibilityLabel("Schritt \(aktiv) von 2")
    }
}

/// Kalender direkt im Bereich (Web `nwCalHTML`/`nwDay`): Monat mit ‹ ›, Wochentage Mo–So, heute in Akzentfarbe;
/// erster Tipp = Anreise, zweiter = Abreise (früher als Anreise → neue Anreise), dazwischen hinterlegt.
struct ReiseKalender: View {
    @Binding var start: String
    @Binding var ende: String
    /// erster Tag des gezeigten Monats, `JJJJ-MM-01`
    @Binding var monat: String
    private let heute = heuteSchluessel()
    private static let monate = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"]
    private let spalten = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)

    private var jahrMonat: (j: Int, m: Int) {
        let t = monat.split(separator: "-").compactMap { Int($0) }
        return t.count >= 2 ? (t[0], t[1]) : (2026, 1)
    }

    var body: some View {
        let jm = jahrMonat
        let j = jm.j, m = jm.m
        let erster = String(format: "%04d-%02d-01", j, m)
        let naechster = String(format: "%04d-%02d-01", m == 12 ? j + 1 : j, m == 12 ? 1 : m + 1)
        let tage = max(28, Datum.naechte(erster, naechster))
        let vorne = vorlauf(erster)
        VStack(spacing: 6) {
            HStack {
                Text("\(Self.monate[m - 1]) \(String(j))").font(.system(size: 17, weight: .semibold)).foregroundStyle(Farbe.text)
                Spacer()
                Button { blaettern(-1) } label: { Image(systemName: "chevron.left").frame(width: 40, height: 36) }
                    .accessibilityLabel("Voriger Monat")
                Button { blaettern(1) } label: { Image(systemName: "chevron.right").frame(width: 40, height: 36) }
                    .accessibilityLabel("Nächster Monat")
            }
            .font(.system(size: 17, weight: .semibold))
            .tint(Farbe.akzent)
            .padding(.leading, 12)
            LazyVGrid(columns: spalten, spacing: 4) {
                // Eindeutige Kennungen über alle drei ForEach: mit Zahlen (Wochentag 0–6, Tag 1–31) verschluckt
                // LazyVGrid die Tage 1–6 (gleiche id) – FALLEN 9
                ForEach(["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"], id: \.self) { w in
                    Text(w).font(.system(size: 12.5, weight: .medium)).foregroundStyle(Farbe.leise).frame(height: 24)
                }
                ForEach((0..<vorne).map { "leer\($0)" }, id: \.self) { _ in Color.clear.frame(height: 40) }
                ForEach((1...tage).map { String(format: "%04d-%02d-%02d", j, m, $0) }, id: \.self) { k in
                    tagKnopf(k, Int(k.suffix(2)) ?? 0, m)
                }
            }
            .id(monat)
        }
        .padding(.vertical, 12).padding(.horizontal, 8)
        .background(Farbe.feld, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .simultaneousGesture(DragGesture(minimumDistance: 30).onEnded { g in
            if abs(g.translation.width) > abs(g.translation.height) * 1.5 { blaettern(g.translation.width < 0 ? 1 : -1) }
        })
    }

    private func tagKnopf(_ k: String, _ d: Int, _ m: Int) -> some View {
        let istStart = k == start, istEnde = k == ende
        let drin = !start.isEmpty && !ende.isEmpty && k > start && k < ende
        let rand = istStart || istEnde
        let band = Farbe.akzent.opacity(0.14)
        return Button { waehlen(k) } label: {
            Text("\(d)")
                .font(.system(size: 17, weight: rand ? .semibold : .regular))
                .foregroundStyle(rand ? .white : k == heute ? Farbe.akzent : Farbe.text)
                .frame(maxWidth: .infinity).frame(height: 40)
                .background {
                    ZStack {
                        // Band zwischen An- und Abreise (Web `.in`, `.rs`/`.re`)
                        if drin { Rectangle().fill(band) }
                        if istStart && !ende.isEmpty && ende != start {
                            HStack(spacing: 0) { Color.clear; Rectangle().fill(band) }
                        }
                        if istEnde && start != ende {
                            HStack(spacing: 0) { Rectangle().fill(band); Color.clear }
                        }
                        if rand { AkzentGlas(form: Circle()).frame(width: 40, height: 40) }
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(d). \(Self.monate[m - 1])")
        .accessibilityAddTraits(rand ? .isSelected : [])
    }

    /// `nwDay`: ohne Anreise oder mit vollem Zeitraum → neue Anreise; früher als Anreise → neue Anreise; sonst Abreise
    private func waehlen(_ k: String) {
        withAnimation(.smooth(duration: 0.22)) {
            if start.isEmpty || !ende.isEmpty { start = k; ende = "" }
            else if k < start { start = k }
            else { ende = k }
        }
    }

    private func blaettern(_ d: Int) {
        var (j, m) = jahrMonat
        m += d
        if m < 1 { m = 12; j -= 1 } else if m > 12 { m = 1; j += 1 }
        withAnimation(.smooth(duration: 0.25)) { monat = String(format: "%04d-%02d-01", j, m) }
    }

    /// Leere Felder vor dem 1. (Montag = 0)
    private func vorlauf(_ erster: String) -> Int {
        guard let d = ZeitraumBlatt.datum(erster) else { return 0 }
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return (c.component(.weekday, from: d) + 5) % 7
    }
}
