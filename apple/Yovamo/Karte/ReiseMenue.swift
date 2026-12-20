import SwiftUI
import YovamoKern

// Reise-Menü an der Reise-Kapsel der Karte – Aufbau wie Web `tmHTML` (15-blatt-navigation.js, „Ein Blatt“ 10.12.2026).
// Abgleich 16.12.2026: vorher nur „Welt“ + alle Reisen untereinander; jetzt wie Web:
//  Welt:  Kopf „Welt · n Reisen · m Ziele“ · Als Nächstes · Freunde unterwegs · Weitere Reisen (3) · Alle Reisen › · Ziele · Neue Reise
//  Reise: Kopf mit Titelbild · Knöpfe (Beobachter nur „Reise-Details“) · Suche · Freunde unterwegs · Wechseln (Welt + 3) · Alle Reisen › · Ziele · Neue Reise
//  „Alle Reisen“ als zweite Seite im selben Bereich (‹ zurück, Wischen nach rechts): Aktuell und geplant · Beobachtet · je Jahr
//  Suche: Abschnitte Reisen · Ziele · Freunde (nur Freunde, die gerade auf der Karte stehen), „Abbrechen“
//  Bereiche als Karten mit Kopfzeile (Ferdinand 20.12.2026, Entwurf B, IMG_3590): grauer Grund, jeder Bereich eine weiße Karte
//  mit der Überschrift IN der Karte; Reise-Kopf + Knöpfe = erste Karte; Freunde und Ziele als wischbare Kapseln;
//  „Alle · n ›“ rechts im Kopf von „Wechseln“ (Web `tmKarte`, CSS „Karten mit Kopfzeile“)

struct ReiseMenueBlatt: View {
    let uid: String
    let reisen: [ReiseKopf]
    /// gewählte Reise (nil in der Welt oder bei gezeigtem Ziel)
    let aktuell: ReiseKopf?
    /// gezeigtes Ziel (Ziel-Ansicht der Karte)
    var ziel: String? = nil
    let beobachter: Bool
    let vorschau: Bool
    let wechseln: (String) -> Void
    let welt: () -> Void
    let oeffnen: (ReiseWeg) -> Void
    /// Beobachter: Reiseseite (Web `opentrip` „Reise-Details“)
    var details: (ReiseKopf) -> Void = { _ in }
    /// Ziel auf der Karte zeigen (Web `scopeset`)
    var zielZeigen: (String) -> Void = { _ in }
    /// Freund antippen: zu seinem Standort, sonst zu seiner laufenden Reise (Web `tmfr`, nie das Profil)
    var freundZeigen: (FreundPosition) -> Void = { _ in }
    /// Liste der besuchten Orte der Reise („Erlebt“, früher im Kartenmenü, Ferdinand 16.12.2026)
    var erlebt: () -> Void = {}
    let neueReise: () -> Void
    /// Inhalt der Seiten aus dem Menü (Planer, Einstellungen, Reise-Details). Gesetzt: die Seite fährt von rechts ÜBER das
    /// offene Menü (wie der Reisechat), Zurück legt sie wieder frei – das Menü steht sofort da, ohne neu hochzufahren
    /// (Ferdinand 20.12.2026, IMG_3586). Nil: alter Weg (Menü schließen, `oeffnen`/`details`).
    var seitenInhalt: ((ReiseMenueSeite) -> AnyView)? = nil

    @State private var suche = ""
    @State private var alleSeite = false
    /// offene Seite über dem Menü (`seitenInhalt`)
    @State private var offeneSeite: ReiseMenueSeite?
    /// Richtung des Seitenwechsels; wird VOR dem Wechsel gesetzt, damit alte und neue Seite dieselbe Richtung kennen
    @State private var vor = true
    @FocusState private var sucheAktiv: Bool
    /// Inhalt gescrollt: Knöpfe sind unter dem Kopf weg, der Kopf wird allein zur runden Karte (Web `.tm-scr .tm-head`)
    @State private var gescrollt = false
    @Environment(\.dismiss) private var schliessen

    private var heute: String { heuteSchluessel() }
    private var listen: ReiseMenue.Listen { ReiseMenue.listen(reisen, uid: uid, heute: heute) }
    private var weltAn: Bool { aktuell == nil && ziel == nil }
    private var zielReisen: [Reise] { ZieleModell.shared.ziele }

    var body: some View {
        VStack(spacing: 0) {
            kopf
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if mitKnoepfen, let a = aktuell { knoepfe(a).padding(.bottom, 10) }
                    suchFeld
                    Group {
                        if !suche.trimmingCharacters(in: .whitespaces).isEmpty {
                            treffer
                        } else if alleSeite {
                            alleReisen
                        } else {
                            hauptteil
                        }
                    }
                    // Wie ein Push: neue Seite von der Seite rein, alte Seite schiebt sich gegenüber hinaus.
                    // Vorher nur Ausblenden der alten Seite: deren runde Reisebilder blieben links stehen,
                    // während die neue Seite darüberfuhr (Ferdinand 16.12., FALLEN 3)
                    .transition(.asymmetric(insertion: .move(edge: vor ? .trailing : .leading),
                                            removal: .move(edge: vor ? .leading : .trailing)))
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
            }
            .onScrollGeometryChange(for: Bool.self) { $0.contentOffset.y + $0.contentInsets.top > 2 } action: { _, neu in gescrollt = neu }
            .weicheKante(unten: true)
            .scrollDismissesKeyboard(.interactively)
            if !alleSeite && suche.isEmpty {
                // Heller Glasknopf wie die runden Knöpfe oben statt blauer Hauptaktion (Ferdinand 19.12.2026, Wahl A:
                // der blaue Knopf war zu präsent; Web `.tm-new`)
                Button { schliessen(); neueReise() } label: {
                    Label("Neue Reise", systemImage: "plus")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(Farbe.text)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .contentShape(Capsule())
                        .glassEffect(.regular.interactive(), in: Capsule())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }
        }
        .background(Color(.systemGroupedBackground))
        .simultaneousGesture(DragGesture(minimumDistance: 30).onEnded { g in
            // „Alle Reisen“: Wischen nach rechts führt zurück (Web tmPage)
            if alleSeite, g.translation.width > 70, abs(g.translation.width) > abs(g.translation.height) * 1.5 { seite(false) }
        })
        .task {
            ZieleModell.shared.starten(uid: uid)
            ChatModell.shared.personen.beobachten(freunde.map(\.uid))
        }
        // Seite von rechts über dem Menü: ohne Apples Bewegung von unten, die Seite fährt selbst von rechts herein
        .fullScreenCover(item: $offeneSeite) { s in
            if let inhalt = seitenInhalt {
                ReiseMenueSeitenBild(start: s, inhalt: inhalt, menueZu: { schliessen() }) {
                    ReiseMenueSeite.ohneBewegung { offeneSeite = nil }
                }
                .presentationBackground(.clear)
            }
        }
        .bereich()
    }

    /// Planer, Einstellungen, Reise-Details: über dem Menü öffnen (sonst alter Weg über die Karte)
    private func seiteOeffnen(_ s: ReiseMenueSeite) {
        guard seitenInhalt != nil else {
            schliessen()
            switch s {
            case .weg(let w): oeffnen(w)
            case .details(let k): details(k)
            }
            return
        }
        ReiseMenueSeite.ohneBewegung { offeneSeite = s }
    }

    /// Knöpfe der Reise unter dem Kopf (bilden mit ihm eine Karte)
    private var mitKnoepfen: Bool { !alleSeite && aktuell != nil }

    private func seite(_ alle: Bool) {
        suche = ""
        vor = alle
        // erst im nächsten Durchlauf wechseln: die alte Seite muss mit der neuen Richtung gezeichnet sein
        DispatchQueue.main.async { withAnimation(Bewegung.bereich) { alleSeite = alle } }
    }

    // MARK: Kopf (steht fest)

    private var kopf: some View {
        HStack(spacing: 12) {
            if alleSeite {
                Button { seite(false) } label: {
                    Image(systemName: "chevron.left").font(.system(size: 17, weight: .semibold)).foregroundStyle(Farbe.text)
                        .frame(width: 46, height: 46).background(Farbe.feld, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Zurück")
            } else if let a = aktuell {
                ReiseBildKreis(reise: a, groesse: 46, stil: .kapsel)
            } else if let z = ziel, let zr = zielReisen.first(where: { $0.id == z }) {
                Text(ZielFarbe.kuerzel(zr.name)).font(.system(size: 16, weight: .semibold)).foregroundStyle(.white)
                    .frame(width: 46, height: 46).background(ZielFarbe.von(z), in: Circle())
            } else {
                Image(systemName: "globe").fein(22).foregroundStyle(Farbe.leise)
                    .frame(width: 46, height: 46).background(Farbe.feld, in: Circle())
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    if !alleSeite && aktuell != nil && beobachter {
                        Image(systemName: "eye").font(.system(size: 15)).foregroundStyle(Farbe.leise)
                    }
                    Text(titel).font(.system(size: 20, weight: .semibold)).foregroundStyle(Farbe.text).lineLimit(1)
                }
                untertitel.font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(1)
            }
            Spacer(minLength: 8)
            SchliessenKnopf { schliessen() }
        }
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .padding(.bottom, 12)   // fest: sonst springt der Inhalt beim Scrollen
        // Erste Karte: Kopf oben rund; mit Knöpfen darunter unten eckig (die Knöpfe schließen die Karte), gescrollt ganz rund
        .background(Color(.secondarySystemGroupedBackground),
                    in: UnevenRoundedRectangle(topLeadingRadius: 16, bottomLeadingRadius: mitKnoepfen && !gescrollt ? 0 : 16,
                                               bottomTrailingRadius: mitKnoepfen && !gescrollt ? 0 : 16, topTrailingRadius: 16))
        .animation(Bewegung.ruhig, value: gescrollt)
        .padding(.horizontal, 16)
        .padding(.top, 16)
        .padding(.bottom, mitKnoepfen ? 0 : 10)
    }

    private var titel: String {
        if alleSeite { return "Alle Reisen" }
        if let a = aktuell { return a.name.isEmpty ? "Reise" : a.name }
        if let z = ziel { return zielReisen.first { $0.id == z }?.name ?? "Ziel" }
        return "Welt"
    }

    @ViewBuilder private var untertitel: some View {
        let n = ReiseMenue.alle(listen, heute: heute).count
        if alleSeite {
            Text("\(n == 1 ? "1 Reise" : "\(n) Reisen") · neueste zuerst")
        } else if let a = aktuell {
            if beobachter {
                Text(beobachtetText(a))
            } else {
                let s = a.status(heute: heute)
                (Text(ReiseMenue.statusText(s)).foregroundStyle(s == .jetzt ? Farbe.akzent : Farbe.leise).fontWeight(s == .jetzt ? .semibold : .regular)
                 + Text(a.option ? "" : " · " + (Zeitraum.text(start: a.start, ende: a.ende) ?? "")))
            }
        } else if ziel != nil {
            Text("Ziel")
        } else {
            Text(ReiseMenue.weltText(reisen: n, ziele: zielReisen.count, freunde: freunde.count))
        }
    }

    // MARK: Knöpfe der Reise (gleich breit wie Web `.tm-rb flex:1`)

    @ViewBuilder private func knoepfe(_ a: ReiseKopf) -> some View {
        HStack(alignment: .top, spacing: 0) {
            if beobachter {
                rund("person.2", "Reise-Details") { seiteOeffnen(.details(a)) }.frame(maxWidth: .infinity)
            } else {
                rund("calendar", "Planer") { seiteOeffnen(.weg(.planer)) }.frame(maxWidth: .infinity)
                rund("gearshape", "Einstellungen") { seiteOeffnen(.weg(.einstellungen)) }.frame(maxWidth: .infinity)
                // Listen-Symbol wie der Reiter „Besucht“ der Web-Leiste (Ferdinand 19.12.2026, IMG_3514), nicht mehr der Haken
                rund("list.bullet", "Erlebt") { schliessen(); erlebt() }.frame(maxWidth: .infinity)
                if !vorschau {
                    ReisechatKnopf(reise: a, uid: uid).labelStyle(RundInKarte()).buttonStyle(.plain).tint(Farbe.text).frame(maxWidth: .infinity)
                    if a.status(heute: heute) != .vorbei {
                        AnkuendigenKnopf(reise: a, kurz: true).labelStyle(RundInKarte()).buttonStyle(.plain).tint(Farbe.text).frame(maxWidth: .infinity)
                    }
                } else {
                    // Bildvergleich ohne Firebase: gleiche Knöpfe ohne Aktion, damit der Aufbau wie in der App aussieht
                    rund("bubble.left", "Reisechat") {}.frame(maxWidth: .infinity)
                    rund("paperplane", "Ankündigen") {}.frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.top, 2)
        .padding(.bottom, 12)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity)
        // untere Hälfte der ersten Karte (oben schließt der feste Kopf an)
        .background(Color(.secondarySystemGroupedBackground),
                    in: UnevenRoundedRectangle(topLeadingRadius: 0, bottomLeadingRadius: 16, bottomTrailingRadius: 16, topTrailingRadius: 0))
    }

    private func rund(_ s: String, _ t: String, _ a: @escaping () -> Void) -> some View {
        Button(action: a) { Label(t, systemImage: s) }.labelStyle(RundInKarte()).buttonStyle(.plain)
    }

    // MARK: Suche (klebt oben im Web; hier oben im Inhalt)

    private var suchFeld: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Farbe.leise)
                TextField(alleSeite ? "Reisen suchen" : "Reisen, Ziele, Freunde", text: $suche)
                    .focused($sucheAktiv)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            }
            .suchfeldKapsel()
            if !suche.isEmpty {
                Button("Abbrechen") { suche = ""; sucheAktiv = false }
                    .font(.system(size: 15.5)).foregroundStyle(Farbe.akzent)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(Bewegung.ruhig, value: suche.isEmpty)
    }

    // MARK: Hauptteil

    @ViewBuilder private var hauptteil: some View {
        let naechste = weltAn ? ReiseMenue.naechste(listen, heute: heute) : nil
        if let n = naechste {
            karte("Als Nächstes") {
                Button { waehlen(n.id) } label: {
                    HStack(spacing: 12) {
                        ReiseBildKreis(reise: n, groesse: 52, stil: .liste)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(n.name.isEmpty ? "Reise" : n.name).font(.system(size: 16.5, weight: .semibold)).foregroundStyle(Farbe.text).lineLimit(1)
                            Text(ReiseMenue.naechsteText(n, heute: heute)).font(.system(size: 13)).foregroundStyle(Farbe.leise).lineLimit(1)
                        }
                        Spacer(minLength: 6)
                        Text("Öffnen").font(.system(size: 14, weight: .semibold)).foregroundStyle(Farbe.akzent)
                            .padding(.horizontal, 12).frame(height: 30).background(Farbe.akzent.opacity(0.1), in: Capsule())
                    }
                    .padding(.horizontal, 14).padding(.bottom, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        freundeKarte
        let weitere = ReiseMenue.weitere(listen, heute: heute, ohne: Set([naechste?.id, aktuell?.id].compactMap { $0 }))
        let alle = ReiseMenue.alle(listen, heute: heute).count
        if !weltAn || !weitere.isEmpty {
            karte(weltAn ? "Weitere Reisen" : "Wechseln", rechts: { alleKnopf(alle) }) {
                VStack(spacing: 0) {
                    if !weltAn {
                        zeile(symbol: "globe", titel: "Welt", unter: Text("Freunde auf der Karte, Reisen anderer"), pfeil: true) { welt(); schliessen() }
                    }
                    ForEach(Array(weitere.enumerated()), id: \.element.id) { i, r in
                        if i > 0 || !weltAn { Divider().padding(.leading, 62) }
                        reiseZeile(r)
                    }
                }
                .padding(.bottom, 2)
            }
        } else if alle > 1 {
            karte("Reisen", rechts: { alleKnopf(alle) }) { EmptyView() }
        }
        zieleKarte(zielReisen)
    }

    /// „Alle · n ›“ rechts im Kopf der Karte „Wechseln“ (öffnet die Seite „Alle Reisen“)
    @ViewBuilder private func alleKnopf(_ n: Int) -> some View {
        if n > 1 {
            Button { seite(true) } label: {
                HStack(spacing: 3) {
                    Text("Alle · \(n)")
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold))
                }
                .font(.system(size: 14.5, weight: .medium))
                .foregroundStyle(Farbe.akzent)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Alle Reisen · \(n)")
        }
    }

    // MARK: Seite „Alle Reisen“

    @ViewBuilder private var alleReisen: some View {
        let g = ReiseMenue.gruppen(listen)
        if g.isEmpty {
            leer("Noch keine Reisen")
        }
        ForEach(g) { gr in
            HStack {
                Text(gr.titel)
                Spacer()
                if let n = gr.anzahl { Text("\(n)") }
            }
            .font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Farbe.leise)
            .padding(.horizontal, 6).padding(.top, 16).padding(.bottom, 7)
            insel {
                ForEach(Array(gr.reisen.enumerated()), id: \.element.id) { i, r in
                    if i > 0 { Divider().padding(.leading, 60) }
                    reiseZeile(r)
                }
            }
        }
    }

    // MARK: Treffer der Suche

    @ViewBuilder private var treffer: some View {
        let q = suche.trimmingCharacters(in: .whitespaces)
        let rs = ReiseMenue.alle(listen, heute: heute).filter { ReiseMenue.passt($0, q) }
        let zs = alleSeite ? [] : zielReisen.filter { z in
            ([z.name] + (z.roh["orte"]?.liste ?? []).compactMap { $0["n"]?.text }).joined(separator: " ").localizedCaseInsensitiveContains(q)
        }
        let fs = alleSeite ? [] : freunde.filter { f in
            name(f.uid).localizedCaseInsensitiveContains(q) || (f.position?.stadt ?? "").localizedCaseInsensitiveContains(q)
                || (f.reise?.name ?? "").localizedCaseInsensitiveContains(q)
        }
        if rs.isEmpty && zs.isEmpty && fs.isEmpty {
            leer("Nichts gefunden")
        }
        if !rs.isEmpty {
            ueberschrift("Reisen")
            insel {
                ForEach(Array(rs.enumerated()), id: \.element.id) { i, r in
                    if i > 0 { Divider().padding(.leading, 60) }
                    reiseZeile(r)
                }
            }
        }
        if !zs.isEmpty {
            ueberschrift("Ziele")
            insel {
                ForEach(Array(zs.enumerated()), id: \.element.id) { i, z in
                    if i > 0 { Divider().padding(.leading, 60) }
                    Button { zielZeigen(z.id); schliessen() } label: {
                        HStack(spacing: 12) {
                            Text(ZielFarbe.kuerzel(z.name)).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                                .frame(width: 36, height: 36).background(ZielFarbe.von(z.id), in: Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                Text(z.name).font(.system(size: 16, weight: .semibold)).foregroundStyle(Farbe.text)
                                Text("Ziel · \(ZielDetail.offen(z).count) gemerkt").font(.system(size: 13)).foregroundStyle(Farbe.leise)
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 12).padding(.vertical, 10).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        if !fs.isEmpty {
            ueberschrift("Freunde")
            insel {
                ForEach(Array(fs.enumerated()), id: \.element.id) { i, f in
                    if i > 0 { Divider().padding(.leading, 60) }
                    Button { if let p = f.position { freundZeigen(p); schliessen() } else if let r = f.reise { waehlen(r.id) } } label: {
                        HStack(spacing: 12) {
                            PersonBild(uid: f.uid, personen: ChatModell.shared.personen, name: name(f.uid), groesse: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(name(f.uid)).font(.system(size: 16, weight: .semibold)).foregroundStyle(Farbe.text)
                                Text(f.reise?.name ?? (f.position.map { "Standort geteilt" + ($0.stadt.isEmpty ? "" : " · \($0.stadt)") } ?? "")).font(.system(size: 13)).foregroundStyle(Farbe.leise)
                            }
                            Spacer()
                        }
                        .padding(.horizontal, 12).padding(.vertical, 10).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: Freunde unterwegs (Web Entwurf B: Reihe seitlich wischbar)

    /// Web `tmFriends`: Freunde mit sichtbarem Standort und Besitzer laufender Reisen, die ich beobachte
    private var freunde: [ReiseMenue.FreundUnterwegs] {
        vorschau ? [] : ReiseMenue.freundeUnterwegs(FreundeStandort.shared.sichtbar(), listen, heute: heute)
    }

    @ViewBuilder private var freundeKarte: some View {
        if !freunde.isEmpty {
            karte("Freunde unterwegs") {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(freunde) { f in
                            // Antippen: zum Standort, sonst zu seiner laufenden Reise (Web tmfr, nie das Profil)
                            Button {
                                if let p = f.position { freundZeigen(p); schliessen() } else if let r = f.reise { waehlen(r.id) }
                            } label: {
                                kapsel(unter: f.reise?.name ?? (f.position.map { $0.stadt.isEmpty ? "Standort geteilt" : $0.stadt } ?? ""), titel: name(f.uid)) {
                                    PersonBild(uid: f.uid, personen: ChatModell.shared.personen, name: name(f.uid), groesse: 38)
                                        .overlay {
                                            if f.position != nil { Circle().strokeBorder(Farbe.akzent, lineWidth: 1.5).padding(-2) }
                                        }
                                        .overlay(alignment: .bottomTrailing) {
                                            // Web tm-fb: Bild der Reise klein unten rechts am Profilbild
                                            if let r = f.reise {
                                                ReiseBildKreis(reise: r, groesse: 18)
                                                    .overlay(Circle().strokeBorder(Color(.secondarySystemGroupedBackground), lineWidth: 2))
                                                    .offset(x: 3, y: 3)
                                            }
                                        }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 12)
                    .padding(.top, 2)
                }
                .scrollGrundAus()
                .scrollIndicators(.hidden)
            }
        }
    }

    /// Kapsel in einer Wischreihe (Freunde, Ziele): Bild links, daneben Name und zweite Zeile, grauer Grund
    private func kapsel<B: View>(unter: String, titel: String, markiert: Bool = false, @ViewBuilder bild: () -> B) -> some View {
        HStack(spacing: 9) {
            bild()
            VStack(alignment: .leading, spacing: 1) {
                Text(titel).font(.system(size: 15, weight: .medium)).foregroundStyle(Farbe.text).lineLimit(1)
                Text(unter).font(.system(size: 12.5)).foregroundStyle(Farbe.leise).lineLimit(1)
            }
            .frame(maxWidth: 150, alignment: .leading)
        }
        .padding(.leading, 4).padding(.trailing, 14).padding(.vertical, 4)
        .background(Farbe.feld, in: Capsule())
        .overlay { if markiert { Capsule().strokeBorder(Farbe.akzent, lineWidth: 1.5) } }
        .contentShape(Capsule())
    }

    private func name(_ u: String) -> String { ChatModell.shared.personen.name(u) }

    // MARK: Ziele (Web `tmZieleHTML`: Karte mit wischbaren Kapseln, Entwurf B 20.12.2026)

    @ViewBuilder private func zieleKarte(_ zs: [Reise]) -> some View {
        if !zs.isEmpty {
            karte("Ziele", zusatz: "gemerkte Orte je Stadt") {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(zs, id: \.id) { z in
                            Button { zielZeigen(z.id); schliessen() } label: {
                                kapsel(unter: "\(ZielDetail.offen(z).count) gemerkt", titel: z.name, markiert: ziel == z.id) {
                                    Image(systemName: "bookmark").fein(15).foregroundStyle(.white)
                                        .frame(width: 38, height: 38).background(ZielFarbe.von(z.id), in: Circle())
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 12)
                    .padding(.top, 2)
                }
                .scrollGrundAus()
                .scrollIndicators(.hidden)
            }
        }
    }

    // MARK: Teile

    private func waehlen(_ id: String) { wechseln(id); schliessen() }

    private func beobachtetText(_ r: ReiseKopf) -> String {
        let von = ChatModell.shared.personen.personen[r.besitzer]?.name ?? ""
        return "Beobachtet" + (von.isEmpty ? "" : " · von @\(von)")
    }

    private func ueberschrift(_ t: String) -> some View {
        Text(t).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Farbe.leise)
            .padding(.horizontal, 6).padding(.top, 16).padding(.bottom, 7)
    }

    private func leer(_ t: String) -> some View {
        Text(t).font(.system(size: 14)).foregroundStyle(Farbe.leise)
            .frame(maxWidth: .infinity).padding(.vertical, 28)
    }

    /// Bereich als Karte mit Kopfzeile (Entwurf B): Überschrift in der Karte, rechts optional ein Link
    private func karte<I: View, R: View>(_ titel: String, zusatz: String? = nil, @ViewBuilder rechts: () -> R,
                                         @ViewBuilder _ inhalt: () -> I) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(titel).font(.system(size: 15, weight: .semibold)).foregroundStyle(Farbe.text)
                if let zusatz { Text(" · " + zusatz).font(.system(size: 13)).foregroundStyle(Farbe.leise).lineLimit(1) }
                Spacer(minLength: 8)
                rechts()
            }
            .padding(.horizontal, 14).padding(.top, 12).padding(.bottom, 8)
            inhalt()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
        .padding(.top, 10)
    }

    private func karte<I: View>(_ titel: String, zusatz: String? = nil, @ViewBuilder _ inhalt: () -> I) -> some View {
        karte(titel, zusatz: zusatz, rechts: { EmptyView() }, inhalt)
    }

    private func insel<I: View>(@ViewBuilder _ inhalt: () -> I) -> some View {
        VStack(spacing: 0) { inhalt() }
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }

    private func reiseZeile(_ r: ReiseKopf) -> some View {
        let istAktuell = !weltAn && r.id == aktuell?.id
        let obs = r.istBeobachter(uid)
        let unter: Text = obs
            ? Text(beobachtetText(r) + (r.status(heute: heute) == .jetzt ? " · läuft" : ""))
            : (Text(ReiseMenue.statusText(r.status(heute: heute)))
                .foregroundStyle(r.status(heute: heute) == .jetzt ? Farbe.akzent : Farbe.leise)
               + Text(r.option ? "" : " · " + (Zeitraum.text(start: r.start, ende: r.ende) ?? "")))
        return zeile(reise: r, titel: r.name.isEmpty ? "Reise" : r.name, auge: obs, unter: unter, haken: istAktuell) { waehlen(r.id) }
    }

    private func zeile(symbol: String? = nil, reise: ReiseKopf? = nil, titel: String, auge: Bool = false, unter: Text,
                       pfeil: Bool = false, haken: Bool = false, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            HStack(spacing: 12) {
                if let symbol {
                    Image(systemName: symbol).fein(18).foregroundStyle(Farbe.leise).frame(width: 36, height: 36).background(Farbe.feld, in: Circle())
                } else if let reise {
                    ReiseBildKreis(reise: reise, groesse: 36, stil: .liste)
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        if auge { Image(systemName: "eye").font(.system(size: 12)).foregroundStyle(Farbe.leise) }
                        Text(titel).font(.system(size: 15.5, weight: .semibold)).foregroundStyle(Farbe.text).lineLimit(1)
                    }
                    unter.font(.system(size: 13)).foregroundStyle(Farbe.leise).lineLimit(1)
                }
                Spacer(minLength: 6)
                if haken {
                    Image(systemName: "checkmark").font(.system(size: 14, weight: .semibold)).foregroundStyle(Farbe.akzent)
                } else if pfeil {
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Farbe.leise)
                }
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// Rundes Reisebild wie Web `k2th` (Kapsel: Pastell 22 % mit Buchstaben in der Reisefarbe) bzw. `tm-tt` (Liste: volle Reisefarbe, weiße Buchstaben);
/// mit Titelbild (`tripCover`) das Foto
struct ReiseBildKreis: View {
    enum Stil { case kapsel, liste }
    let reise: ReiseKopf
    var groesse: CGFloat = 36
    var stil: Stil = .liste

    var body: some View {
        let farbe = Color(hex: ReiseMenue.farbe(id: reise.id, eigene: reise.titelFarbe))
        Group {
            if let f = reise.titelbild {
                FotoFlaeche(quelle: .reise(reise: reise.id, foto: f), kante: groesse)
            } else {
                Text(ReiseMenue.kuerzel(reise.name.isEmpty ? "R" : reise.name))
                    .font(.system(size: groesse * 0.38, weight: .semibold))
                    .foregroundStyle(stil == .kapsel ? farbe : .white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(stil == .kapsel ? farbe.opacity(0.22) : farbe)
            }
        }
        .frame(width: groesse, height: groesse)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }
}

/// Seite, die aus dem Reise-Menü aufgeht
enum ReiseMenueSeite: Hashable, Identifiable {
    case weg(ReiseWeg)
    /// Beobachter: Reiseseite (Web `opentrip`)
    case details(ReiseKopf)
    var id: Self { self }

    static func ohneBewegung(_ tun: () -> Void) {
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t, tun)
    }
}

/// Seite aus dem Reise-Menü als Seite von rechts über dem offenen Menü (Aufbau wie `ReisechatVollbild`): ‹ oben links und
/// Wischen vom linken Rand legen das Menü wieder frei, genau wie es war (Regel VERLAUF, Ferdinand 20.12.2026: „direkt diese
/// Ansicht wieder da, nicht dass das Menü erst wieder hochfährt“). Seiten darin (Planer › Tag, › Einstellungen …) schieben
/// sich im eigenen Stapel weiter; dort gilt Apples Zurückwischen, der Randstreifen der Seite von rechts ruht dann.
/// „Auf der Karte zeigen“ aus einer Seite: erst die Seite schließen, dann das Menü, dann die Karte an Reise/Tag.
struct ReiseMenueSeitenBild: View {
    let start: ReiseMenueSeite
    let inhalt: (ReiseMenueSeite) -> AnyView
    let menueZu: () -> Void
    let fertig: () -> Void
    @Environment(\.reiseAufKarte) private var aufKarte
    @State private var pfad = NavigationPath()
    /// nach dem Schließen auszuführen (Karte zeigen)
    @State private var danach: (() -> Void)?

    var body: some View {
        SeiteVonRechts(randAktiv: pfad.isEmpty) { zu in
            NavigationStack(path: $pfad) {
                Group {
                    if case .weg = start {
                        inhalt(start).navigationDestination(for: ReiseWeg.self) { w in inhalt(.weg(w)) }
                    } else {
                        // Reiseseite trägt ihr eigenes Ziel für ReiseWeg
                        inhalt(start)
                    }
                }
                .navigationBarBackButtonHidden()
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { zu() } label: { Image(systemName: "chevron.left") }
                            .tint(Farbe.text)
                            .accessibilityLabel("Zurück")
                    }
                }
            }
            .environment(\.reiseAufKarte, aufKarte.map { weiter in { @MainActor @Sendable id, tag in danach = { weiter(id, tag) }; zu() } })
        } fertig: {
            let d = danach
            fertig()
            if let d { menueZu(); d() }
        }
    }
}

/// Runder Knopf mit Text darunter in der ersten Karte des Reise-Menüs (Entwurf B): grauer Kreis auf der weißen Karte statt Glas;
/// Text darf breiter als die Spalte sein (fixedSize), damit „Einstellungen“ nicht abgeschnitten wird (IMG_3590 „Einstellun…“)
struct RundInKarte: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(spacing: 6) {
            configuration.icon
                .font(.system(size: 19, weight: .light))
                .foregroundStyle(Farbe.text)
                .frame(width: 52, height: 52)
                .background(Farbe.feld, in: Circle())
            configuration.title
                .font(.system(size: 12.5))
                .foregroundStyle(Farbe.text)
                .lineLimit(1)
                .fixedSize()
        }
        .frame(minWidth: 60)
        .contentShape(Rectangle())
    }
}
