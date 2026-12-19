import SwiftUI
import YovamoKern

/// Ziel aus dem Filterbereich: Reiseseite (weg nil), Planer oder Reise-Einstellungen
struct EntdeckenReiseZiel: Hashable {
    let kopf: ReiseKopf
    let weg: ReiseWeg?
}

/// Filterbereich oben in Entdecken wie die Web-App (`fbOpen`, 27-filterbereich.js, Entwurf O3 „Kompakt mit Kacheln“,
/// Ferdinand 16.12.: „soll so sein wie bei der Web-App“): Suchfeld + ×, Reiter Aktuell · Ziele · Vergangen · Beobachtet
/// mit Anzahl, Reisen als waagerechte Kacheln, die Knöpfe der gewählten Reise
/// (Planer · Einstellungen · Reisechat · Ankündigen) und „Beiträge von“ (Alle · Freunde · Abos, Kategorien).
/// Ferdinand 17.12.2026 (Entwurf A + Kapsel A1): „Inspiration · aus aller Welt“ steht als Kapsel immer oben unter der Suche
/// (nicht mehr als Kachel unter „Aktuell“), Alle · Freunde · Abos sind runde Knöpfe mit Text darunter.
/// Auswahl wirkt sofort, kein „Fertig“. Optik Apple (Glas, Feder), nach oben wischen oder Tipp daneben schließt.
struct EntdeckenFilterBereich: View {
    let uid: String
    let reisen: [ReiseKopf]
    let wo: (jetzt: [EntdeckenSeite.WoEintrag], ziele: [EntdeckenSeite.WoEintrag], vergangen: [EntdeckenSeite.WoEintrag], beobachtet: [EntdeckenSeite.WoEintrag])
    @Binding var reiseWahl: String
    @Binding var quelleRoh: String
    @Binding var kategorien: Set<String>
    let vorhanden: Set<String>
    let oeffnen: (EntdeckenReiseZiel) -> Void
    let schliessen: () -> Void

    @State private var reiter = "now"
    @State private var suche = ""
    @State private var zug: CGFloat = 0
    @FocusState private var sucheAktiv: Bool

    private let heute = heuteSchluessel()

    /// Was über die eigene Höhe hinausragt: Grund bis zum oberen Bildschirmrand (Statusleiste/Dynamic Island, bis 62 pt)
    /// plus Schatten (Radius 18, y 6). Um so viel fährt der Bereich beim Öffnen/Schließen zusätzlich (BEWEGUNG Block 2 Nr. 8).
    static let ueberstand: CGFloat = 120

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            suchZeile
            inspiration
            if suche.trimmingCharacters(in: .whitespaces).isEmpty { reiterZeile }
            kacheln
            if let k = gewaehlteReise { knoepfe(k) }
            Divider()
            darstellung
            Capsule().fill(Farbe.leise.opacity(0.35)).frame(width: 36, height: 5)
                .frame(maxWidth: .infinity).padding(.top, 2)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 12)
        .padding(.top, 6)
        .background {
            UnevenRoundedRectangle(bottomLeadingRadius: 28, bottomTrailingRadius: 28, style: .continuous)
                .fill(.regularMaterial)
                .ignoresSafeArea(edges: .top)
        }
        .shadow(color: .black.opacity(0.12), radius: 18, y: 6)
        .offset(y: min(0, zug))
        // nach oben wischen schließt (Web: Bereich von oben, BEWEGUNG Block 2 Nr. 8; Optik Apple)
        .gesture(DragGesture(minimumDistance: 14)
            .onChanged { g in zug = g.translation.height }
            .onEnded { g in
                if g.translation.height < -60 || g.predictedEndTranslation.height < -200 { schliessen() }
                withAnimation(Bewegung.bereich) { zug = 0 }
            })
        .onAppear {
            // Reiter der gewählten Reise öffnen (Web fbTabOf)
            if wo.ziele.contains(where: { $0.id == reiseWahl }) { reiter = "z" }
            else if wo.vergangen.contains(where: { $0.id == reiseWahl }) { reiter = "past" }
            else if wo.beobachtet.contains(where: { $0.id == reiseWahl }) { reiter = "obs" }
        }
    }

    // MARK: Suche + ×

    private var suchZeile: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Farbe.leise)
                TextField("Reisen und Ziele suchen", text: $suche)
                    .focused($sucheAktiv)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                if !suche.isEmpty {
                    Button { suche = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Farbe.leise) }
                        .buttonStyle(.plain).accessibilityLabel("Suche leeren")
                }
            }
            .padding(.horizontal, 14).frame(height: 44)
            .background(Farbe.feld, in: Capsule())
            // × wie in allen Bereichen (Ferdinand 17.12.: war grau hinterlegt – `role: .close` + eigenes Glas am Etikett)
            SchliessenKnopf { schliessen() }
        }
    }

    // MARK: Inspiration (immer oben)

    /// Kapsel über die volle Breite, Text mittig in einer Zeile (Web `.fb-insp`): grau, gewählt blau gefüllt mit Haken rechts
    private var inspiration: some View {
        let an = reiseWahl.isEmpty
        return Button {
            reiseWahl = ""   // wirkt sofort, Bereich bleibt offen
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "safari").font(.system(size: 18, weight: .light))
                Text("Inspiration").font(.system(size: 15.5, weight: .semibold))
                Text("· aus aller Welt").font(.system(size: 14.5))
                    .foregroundStyle(an ? Color.white.opacity(0.88) : Farbe.leise)
            }
            .lineLimit(1)
            .foregroundStyle(an ? Farbe.aufAkzent : Farbe.text)
            .padding(.horizontal, 44)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .akzentWahl(an, sonst: Farbe.feld, in: Capsule())
            .overlay(alignment: .trailing) {
                if an {
                    Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(Farbe.akzent)
                        .frame(width: 24, height: 24)
                        .background(Color.white, in: Circle())
                        .padding(.trailing, 12)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Inspiration, aus aller Welt")
        .accessibilityAddTraits(an ? .isSelected : [])
    }

    // MARK: Reiter

    private var reiterZeile: some View {
        HStack(spacing: 18) {
            reiterKnopf("now", "Aktuell", wo.jetzt.count)
            reiterKnopf("z", "Ziele", wo.ziele.count)
            reiterKnopf("past", "Vergangen", wo.vergangen.count)
            reiterKnopf("obs", "Beobachtet", wo.beobachtet.count)
        }
        .padding(.horizontal, 4)
    }

    private func reiterKnopf(_ k: String, _ titel: String, _ n: Int) -> some View {
        let an = reiter == k
        return Button {
            withAnimation(Bewegung.ruhig) { reiter = k }
        } label: {
            VStack(spacing: 5) {
                (Text(titel).foregroundStyle(an ? Farbe.text : Farbe.leise).fontWeight(an ? .semibold : .regular)
                 + Text(" \(n)").foregroundStyle(Farbe.leise.opacity(0.8)))
                    .font(.system(size: 15.5))
                    .lineLimit(1)
                Capsule().fill(an ? Farbe.akzent : .clear).frame(height: 2.5)
            }
            .fixedSize()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(titel), \(n)")
        .accessibilityAddTraits(an ? .isSelected : [])
    }

    // MARK: Kacheln

    private struct Kachel: Identifiable {
        let id: String
        let name: String
        let unter: String
        let art: String   // "reise", "ziel", "obs"
    }

    private var kachelListe: [Kachel] {
        let q = suche.trimmingCharacters(in: .whitespaces).lowercased()
        func k(_ e: EntdeckenSeite.WoEintrag, _ art: String) -> Kachel { Kachel(id: e.id, name: e.name, unter: unter(e, art), art: art) }
        if !q.isEmpty {
            var gesehen = Set<String>(), aus: [Kachel] = []
            for (l, art) in [(wo.jetzt, "reise"), (wo.ziele, "ziel"), (wo.vergangen, "reise"), (wo.beobachtet, "obs")] {
                for e in l where !gesehen.contains(e.id) && e.name.lowercased().contains(q) { gesehen.insert(e.id); aus.append(k(e, art)) }
            }
            return aus
        }
        switch reiter {
        case "z": return wo.ziele.map { k($0, "ziel") }
        case "past": return wo.vergangen.map { k($0, "reise") }
        case "obs": return wo.beobachtet.map { k($0, "obs") }
        default: return wo.jetzt.map { k($0, "reise") }
        }
    }

    /// Untertitel wie fbTile: „Ziel“, bei Reisen Status · Zeitraum
    private func unter(_ e: EntdeckenSeite.WoEintrag, _ art: String) -> String {
        if art == "ziel" { return "Ziel" }
        guard let r = kopf(e.id) else { return e.unter }
        if art == "obs" { return "Beobachtet" + (e.unter.isEmpty ? "" : " · \(e.unter)") }
        let s = ReiseMenue.statusText(r.status(heute: heute))
        return r.option || e.unter.isEmpty ? s : "\(s) · \(e.unter)"
    }

    private func kopf(_ id: String) -> ReiseKopf? { reisen.first { $0.id == id } }

    @ViewBuilder private var kacheln: some View {
        let l = kachelListe
        if l.isEmpty {
            Text(!suche.trimmingCharacters(in: .whitespaces).isEmpty ? "Nichts gefunden"
                 : reiter == "z" ? "Noch keine Ziele" : reiter == "past" ? "Noch keine vergangenen Reisen"
                 : reiter == "obs" ? "Du beobachtest keine Reise" : "Keine aktuelle oder geplante Reise")
                .font(.system(size: 15)).foregroundStyle(Farbe.leise)
                .frame(maxWidth: .infinity, minHeight: 104, alignment: .leading)
                .padding(.horizontal, 4)
        } else {
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(l) { kachel($0) }
                }
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
    }

    private func kachel(_ k: Kachel) -> some View {
        let an = k.id == reiseWahl
        return Button {
            reiseWahl = k.id   // wirkt sofort, Bereich bleibt offen (Web: kein „Fertig“)
        } label: {
            ZStack(alignment: .bottomLeading) {
                kachelGrund(k)
                LinearGradient(colors: [.clear, .black.opacity(0.4)], startPoint: .center, endPoint: .bottom)
                VStack(alignment: .leading, spacing: 1) {
                    Text(k.name).font(.system(size: 15.5, weight: .semibold)).lineLimit(1)
                    Text(k.unter).font(.system(size: 12.5)).opacity(0.9).lineLimit(1)
                }
                .foregroundStyle(.white)
                .padding(10)
            }
            .frame(width: 138, height: 104)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(alignment: .topTrailing) {
                if an {
                    Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 22, height: 22)
                        .overlay(Circle().stroke(.white, lineWidth: 1.5))
                        .padding(8)
                }
            }
            .overlay {
                if an { RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Farbe.akzent, lineWidth: 2.5) }
            }
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(k.name), \(k.unter)")
        .accessibilityAddTraits(an ? .isSelected : [])
    }

    @ViewBuilder private func kachelGrund(_ k: Kachel) -> some View {
        switch k.art {
        case "ziel":
            LinearGradient(colors: [Farbe.akzent.opacity(0.55), Farbe.akzent.opacity(0.85)], startPoint: .top, endPoint: .bottom)
                .overlay(Image(systemName: "mappin.and.ellipse").font(.system(size: 26, weight: .light)).foregroundStyle(.white.opacity(0.8)).offset(y: -14))
        default:
            if let r = kopf(k.id) {
                let farbe = Color(hex: ReiseMenue.farbe(id: r.id, eigene: r.titelFarbe))
                if let f = r.titelbild {
                    Color.clear.overlay { FotoFlaeche(quelle: .reise(reise: r.id, foto: f), kante: 300) }
                } else {
                    LinearGradient(colors: [farbe, farbe.mix(with: .black, by: 0.35)], startPoint: .topLeading, endPoint: .bottomTrailing)
                        .overlay {
                            if k.art == "obs" {
                                Image(systemName: "eye").font(.system(size: 26, weight: .light)).foregroundStyle(.white.opacity(0.75)).offset(y: -14)
                            } else {
                                Text(ReiseMenue.kuerzel(r.name.isEmpty ? "Reise" : r.name))
                                    .font(.system(size: 30, weight: .semibold)).foregroundStyle(.white.opacity(0.6)).offset(y: -14)
                            }
                        }
                }
            } else {
                Farbe.feld
            }
        }
    }

    // MARK: Knöpfe der gewählten Reise (wie fbActsHTML / Reise-Menü der Karte)

    private var gewaehlteReise: ReiseKopf? {
        guard !reiseWahl.isEmpty, !wo.ziele.contains(where: { $0.id == reiseWahl }) else { return nil }
        return kopf(reiseWahl)
    }

    private func knoepfe(_ a: ReiseKopf) -> some View {
        HStack(alignment: .top, spacing: 0) {
            if a.istBeobachter(uid) {
                rund("person.2", "Reise-Details") { oeffnen(EntdeckenReiseZiel(kopf: a, weg: nil)) }.frame(maxWidth: .infinity)
            } else {
                rund("calendar", "Planer") { oeffnen(EntdeckenReiseZiel(kopf: a, weg: .planer)) }.frame(maxWidth: .infinity)
                rund("gearshape", "Einstellungen") { oeffnen(EntdeckenReiseZiel(kopf: a, weg: .einstellungen)) }.frame(maxWidth: .infinity)
                ReisechatKnopf(reise: a, uid: uid).labelStyle(RundBeschriftet()).buttonStyle(.plain).frame(maxWidth: .infinity)
                if a.status(heute: heute) != .vorbei {
                    AnkuendigenKnopf(reise: a).labelStyle(RundBeschriftet()).buttonStyle(.plain).frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.vertical, 2)
    }

    private func rund(_ s: String, _ t: String, _ aktion: @escaping () -> Void) -> some View {
        Button(action: aktion) { Label(t, systemImage: s) }.labelStyle(RundBeschriftet()).buttonStyle(.plain)
    }

    // MARK: Darstellung

    private var darstellung: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Beiträge von").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise)
            HStack(alignment: .top, spacing: 0) {
                quelleKnopf(.alle, "Alle", "globe")
                quelleKnopf(.freunde, "Freunde", "person.2")
                quelleKnopf(.abos, "Abos", "person.crop.circle.badge.checkmark")
            }
            .padding(.horizontal, 14)
            let ks = Kategorie.alle.filter { vorhanden.contains($0.0) || kategorien.contains($0.0) }
            if !ks.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        chip("Alle", symbol: nil, an: kategorien.isEmpty) { kategorien = [] }
                        ForEach(ks.indices, id: \.self) { i in
                            let k = ks[i]
                            chip(k.1, symbol: Kategorie.symbol(k.0), an: kategorien.contains(k.0)) {
                                if kategorien.contains(k.0) { kategorien.remove(k.0) } else { kategorien.insert(k.0) }
                            }
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .scrollClipDisabled()
            }
        }
    }

    /// Runder Knopf mit Text darunter (Web `.fb-sb`): gewählt blau gefüllt, Symbol weiß, Text in Akzentfarbe
    private func quelleKnopf(_ q: EntdeckenListe.Quelle, _ titel: String, _ symbol: String) -> some View {
        let an = quelleRoh == q.rawValue
        return Button {
            withAnimation(Bewegung.ruhig) { quelleRoh = q.rawValue }
        } label: {
            VStack(spacing: 7) {
                Image(systemName: symbol).font(.system(size: 20, weight: .light))
                    .foregroundStyle(an ? Farbe.aufAkzent : Farbe.text)
                    .frame(width: 52, height: 52)
                    .akzentWahl(an, sonst: Color(uiColor: .systemBackground), in: Circle(), schatten: true)
                    .overlay(Circle().stroke(Farbe.leise.opacity(an ? 0 : 0.2), lineWidth: 0.5))
                Text(titel).font(.system(size: 13.5, weight: an ? .semibold : .medium))
                    .foregroundStyle(an ? Farbe.akzent : Farbe.text)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Beiträge von: \(titel)")
        .accessibilityAddTraits(an ? .isSelected : [])
    }

    private func chip(_ t: String, symbol: String?, an: Bool, _ aktion: @escaping () -> Void) -> some View {
        Button(action: aktion) {
            HStack(spacing: 6) {
                if let symbol { Image(systemName: symbol).font(.system(size: 13)) }
                Text(t).font(.system(size: 15))
            }
            .foregroundStyle(an ? Farbe.aufAkzent : Farbe.text)
            .padding(.horizontal, 14).frame(height: 34)
            .akzentWahl(an, sonst: Farbe.feld, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(an ? .isSelected : [])
    }
}

/// Planer bzw. Reise-Einstellungen direkt aus Entdecken (Web: Knöpfe im Filterbereich), mit eigenem ReiseModell
struct EntdeckenReiseWegSeite: View {
    let kopf: ReiseKopf
    let weg: ReiseWeg
    let uid: String
    @State private var modell = ReiseModell()

    private var beobachter: Bool { kopf.istBeobachter(uid) }

    var body: some View {
        Group {
            if modell.reise != nil {
                ReiseWegZiel(weg: weg, kopf: kopf, modell: modell, beobachter: beobachter)
            } else if let f = modell.fehler {
                ContentUnavailableView("Fehler", systemImage: "exclamationmark.triangle", description: Text(f))
            } else {
                ProgressView()
            }
        }
        .environment(modell)
        .navigationDestination(for: ReiseWeg.self) { w in
            ReiseWegZiel(weg: w, kopf: kopf, modell: modell, beobachter: beobachter)
        }
        .task(id: kopf.id) { modell.starten(id: kopf.id, uid: uid, beobachter: beobachter) }
    }
}
