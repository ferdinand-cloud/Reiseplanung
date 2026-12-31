import SwiftUI
import MapKit
import YovamoKern

// Freunde auf der Hauptkarte (Web: frlDraw/frlTap/frlListOpen in 23-freunde-standort.js):
// nur Profilbilder ohne Namen, nahe Personen gebündelt mit Zahl; Antippen öffnet bei einer Person das Menü „Kompakt“
// (Ferdinand 20.12.2026), bei mehreren die Liste „Hier · N / Weitere“.

/// In den Map-Inhalt der Karte: `FreundeAufKarte()`
struct FreundeAufKarte: MapContent {
    var body: some MapContent {
        let m = FreundeStandort.shared
        ForEach(m.gruppen) { g in
            Annotation("", coordinate: CLLocationCoordinate2D(latitude: g.breite, longitude: g.laenge), anchor: .center) {
                Button {
                    m.offen = FreundeStandort.Offen(hier: g.mitglieder.map(\.uid))
                } label: {
                    FreundeGruppeBild(gruppe: g)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(g.mitglieder.count == 1
                                    ? "\(ProfilLader.shared.name(g.mitglieder[0].uid)) auf der Karte"
                                    : "\(g.mitglieder.count) Freunde hier")
            }
            .annotationTitles(.hidden)
        }
    }
}

/// Profilbild (weißer Ring, weicher Schatten); bei mehreren das zweite dahinter und die Zahl als Plakette
struct FreundeGruppeBild: View {
    let gruppe: StandortLogik.Gruppe
    /// Mitreisende direkt daneben (zählen in der Zahl mit, Ferdinand 16.12.2026)
    var extra: [String] = []
    private var anzahl: Int { gruppe.mitglieder.count + extra.count }
    private var zweiter: String? { gruppe.mitglieder.count > 1 ? gruppe.mitglieder[1].uid : extra.first }
    private var alt: Bool { Date().timeIntervalSince1970 * 1000 - gruppe.mitglieder[0].um > 3_600_000 }

    var body: some View {
        ZStack {
            if let z = zweiter {
                ring(z, 30).offset(x: -11, y: -5)
            }
            ring(gruppe.mitglieder[0].uid, 34)
            if anzahl > 1 {
                Text("\(anzahl)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Farbe.aufAkzent)
                    .frame(minWidth: 19, minHeight: 19)
                    .akzentFlaeche(Circle())
                    .overlay(Circle().stroke(.white, lineWidth: 2))
                    .offset(x: 15, y: -15)
            }
        }
        .frame(width: 60, height: 52)
        .contentShape(Circle())
        .opacity(alt ? 0.6 : 1)
    }

    private func ring(_ u: String, _ d: CGFloat) -> some View {
        ProfilBild(uid: u, groesse: d)
            .padding(2.5)
            .background(.white, in: Circle())
            .shadow(color: .black.opacity(0.16), radius: 2, y: 1.5)
    }
}

extension View {
    /// An die Karte hängen (einmal): startet Standort mit Freunden und zeigt beim Antippen eines Profilbilds
    /// den Bereich „Freunde“ (Hier · N / Weitere). `zeigen`: Karte fliegt zur Person (genau = nah, Stadt = weiter weg).
    /// `reisen`/`reiseOeffnen`: für die Zeile „Gerade auf Reise“ im Menü einer Person (Tipp wählt die Reise).
    func freundeAufKarte(uid: String, reisen: [ReiseKopf] = [], reiseOeffnen: @escaping (String) -> Void = { _ in },
                         zeigen: @escaping (CLLocationCoordinate2D, Bool) -> Void) -> some View {
        modifier(FreundeAufKarteModifier(uid: uid, reisen: reisen, reiseOeffnen: reiseOeffnen, zeigen: zeigen))
    }
}

struct FreundeAufKarteModifier: ViewModifier {
    let uid: String
    var reisen: [ReiseKopf] = []
    var reiseOeffnen: (String) -> Void = { _ in }
    var zeigen: (CLLocationCoordinate2D, Bool) -> Void

    func body(content: Content) -> some View {
        @Bindable var mb = FreundeStandort.shared
        content
            .task(id: uid) { FreundeStandort.shared.starten(uid: uid) }
            .sheet(item: $mb.offen) { o in
                FreundeHierListe(uid: uid, hier: o.hier, auch: o.auch, reisen: reisen,
                                 reiseOeffnen: { id in mb.offen = nil; reiseOeffnen(id) }) { v in
                    mb.offen = nil
                    zeigen(CLLocationCoordinate2D(latitude: v.breite, longitude: v.laenge), v.genauigkeit == .genau)
                }
                .bereich(karteFrei: true)
            }
    }
}

/// Knopf „Freunde“ für die Werkzeug-Zeile im Karten-Menü (Web frlToolBtn, Ferdinand 08.12.2026):
/// runder Knopf mit Beschriftung darunter und ⌄. Knopf = Freunde ein/aus (teilt man noch nicht → gleich die Einstellungen),
/// ⌄ = Bereich „Freunde auf der Karte“ als zweiter Bereich von unten.
struct FreundeWerkzeug: View {
    @State private var einstellungen = false
    private var m: FreundeStandort { .shared }

    var body: some View {
        let an = m.aktiv && m.einstellung.zeigen
        VStack(spacing: 6) {
            Button {
                if !m.aktiv { einstellungen = true } else { Task { await m.zeigen(!m.einstellung.zeigen) } }
            } label: {
                Image(systemName: an ? "person.2.fill" : "person.2").fein(19)
                    .foregroundStyle(an ? Farbe.aufAkzent : Farbe.text)
                    .frame(width: 46, height: 46)
                    .background(an ? AnyShapeStyle(Farbe.akzent) : AnyShapeStyle(Farbe.feld), in: Circle())
            }
            .buttonStyle(.plain)
            .overlay(alignment: .bottomTrailing) {
                Button { einstellungen = true } label: {
                    Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Farbe.text)
                        .frame(width: 22, height: 22)
                        .glassEffect(.regular.interactive(), in: Circle())
                        // nur der sichtbare Kreis: der Rahmen 34 × 34 liegt über dem Knopf „Freunde“ und nähme ihm Tipps weg
                        .contentShape(Circle())
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.plain)
                .offset(x: 14, y: 8)
                .accessibilityLabel("Freunde auf der Karte – Einstellungen")
            }
            .accessibilityLabel(an ? "Freunde ausblenden" : "Freunde zeigen")
            Text("Freunde").font(.system(size: 12.5)).foregroundStyle(Farbe.text).lineLimit(1)
        }
        .sheet(isPresented: $einstellungen) { FreundeEinstellungen().bereich() }
    }
}

/// Übergang, bis das Karten-Menü (MapLibre, Haupt-Thread) den FreundeWerkzeug-Knopf hat:
/// runder Glasknopf in der Kopfleiste; hängt auch .freundeAufKarte an.
struct FreundeKnopf: View {
    let uid: String
    var zeigen: (CLLocationCoordinate2D, Bool) -> Void = { _, _ in }
    @State private var einstellungen = false
    private var m: FreundeStandort { .shared }

    var body: some View {
        RundKnopf(symbol: m.aktiv && m.einstellung.zeigen ? "person.2.fill" : "person.2",
                  beschriftung: "Freunde auf der Karte", aktiv: m.aktiv) { einstellungen = true }
            .freundeAufKarte(uid: uid, zeigen: zeigen)
            .sheet(isPresented: $einstellungen) { FreundeEinstellungen().bereich() }
    }
}

extension FreundeStandort {
    /// Liste beim Antippen eines Profilbilds
    nonisolated struct Offen: Identifiable, Equatable {
        let hier: [String]
        /// Mitreisende an derselben Stelle (nicht als Freund geteilt), werden in der Karte des Freundes genannt
        var auch: [String] = []
        var id: String { hier.joined(separator: "+") }
    }
}

/// Bereich von unten „Freunde“: Hier · N, darunter Weitere (nach Entfernung); Tipp zeigt die Person, Sprechblase öffnet den Chat
struct FreundeHierListe: View {
    let uid: String
    let hier: [String]
    var auch: [String] = []
    var reisen: [ReiseKopf] = []
    var reiseOeffnen: (String) -> Void = { _ in }
    var zeigen: (FreundPosition) -> Void
    @State private var chat: ChatZielId?
    @State private var einstellungen = false
    @State private var hinweis: UntenMeldung?
    @Environment(\.dismiss) private var schliessen
    private var m: FreundeStandort { .shared }

    var body: some View {
        let alle = m.sichtbar()
        let h = hier.compactMap { u in alle.first { $0.uid == u } }
        let rest = alle.filter { !hier.contains($0.uid) }.sorted { a, b in
            guard let i = m.ich else { return a.um > b.um }
            return StandortLogik.entfernung(i.latitude, i.longitude, a.breite, a.laenge)
                < StandortLogik.entfernung(i.latitude, i.longitude, b.breite, b.laenge)
        }
        NavigationStack {
            List {
                // Ein Freund angetippt: Menü „Kompakt“ (Ferdinand 20.12.2026, Entwurf 3): Kopf, Kapsel „Du teilst: …“,
                // vier Kreise Nachricht · Profil · Route · Ausblenden, Zeile „Gerade auf Reise“
                if h.count == 1, let v = h.first {
                    Section { person(v) }
                } else if !h.isEmpty {
                    Section("Hier · \(h.count)") { ForEach(h) { zeile($0) } }
                }
                if !rest.isEmpty {
                    Section(h.isEmpty ? "Freunde" : "Weitere") { ForEach(rest) { zeile($0) } }
                }
                if h.isEmpty && rest.isEmpty {
                    Text("Gerade teilt niemand seinen Standort mit dir.")
                        .foregroundStyle(Farbe.leise)
                }
            }
            // Web: Inseln dicht unter dem Titel
            .listSectionSpacing(.compact)
            .contentMargins(.top, 4, for: .scrollContent)
            .profilZiele(uid: uid)
            .navigationTitle(h.count == 1 ? "" : "Freunde")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) }
            }
        }
        .reisechatSeite($chat)
        .sheet(isPresented: $einstellungen) { FreundeEinstellungen().bereich() }
        .untenMeldung($hinweis)
    }

    private func unterzeile(_ v: FreundPosition) -> String {
        [v.stadt.isEmpty ? (v.genauigkeit == .stadt ? "Ungefährer Ort" : "") : v.stadt,
         StandortLogik.vorZeit(v.um, jetzt: Date().timeIntervalSince1970 * 1000), m.entfernung(v) ?? ""]
            .filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func nachricht(_ v: FreundPosition) {
        ChatModell.shared.starten(uid: uid)
        chat = ChatZielId(id: ChatKennung.zweier(uid, v.uid))
    }

    /// Ein Freund (Web frlOneHead/frlOneHtml): Kopf mit Bild (= Profil), Name, Ort · Zeit · Entfernung; Kapsel mit dem eigenen Teilen
    /// (kleine Auswahl am Knopf); vier Kreise; laufende Reise. Fester grauer Grund, weiße Blöcke (Stil der Bereiche von unten).
    @ViewBuilder private func person(_ v: FreundPosition) -> some View {
        let name = ProfilLader.shared.name(v.uid)
        VStack(alignment: .leading, spacing: 16) {
            NavigationLink(value: ProfilZiel(uid: v.uid)) {
                HStack(spacing: 12) {
                    ProfilBild(uid: v.uid, groesse: 48)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(name).font(.system(size: 21, weight: .semibold)).foregroundStyle(Farbe.text).lineLimit(1)
                        Text(unterzeile(v)).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(2)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Profil von \(name)")
            teilenKapsel(v, name)
            if !auch.isEmpty {
                Text("Auch hier: " + ListFormatter.localizedString(byJoining: auch))
                    .font(.system(size: 13)).foregroundStyle(Farbe.leise)
            }
            HStack(alignment: .top, spacing: 0) {
                Button { nachricht(v) } label: { Label("Nachricht", systemImage: "bubble.left") }
                    .labelStyle(RundBeschriftetStil(haupt: true)).buttonStyle(.plain).frame(maxWidth: .infinity)
                NavigationLink(value: ProfilZiel(uid: v.uid)) { Label("Profil", systemImage: "person") }
                    .labelStyle(RundBeschriftetStil()).buttonStyle(.plain).frame(maxWidth: .infinity)
                Button { route(v, name) } label: { Label("Route", systemImage: "point.topleft.down.to.point.bottomright.curvepath") }
                    .labelStyle(RundBeschriftetStil()).buttonStyle(.plain).frame(maxWidth: .infinity)
                    .opacity(v.genauigkeit == .genau ? 1 : 0.4)
                // Ausblenden: kleine Auswahl am Knopf mit der Dauer (Ferdinand 20.12.2026, Entwurf A)
                Menu {
                    Section("\(name) ausblenden für") {
                        ForEach(AusblendDauer.allCases, id: \.self) { d in
                            Button(d.titel) {
                                Task {
                                    await m.ausblenden(v.uid, dauer: d)
                                    let bis = m.ausgeblendetBisText(v.uid)
                                    schliessen()
                                    MitreisendeStandort.shared.meldung = UntenMeldung(bis.isEmpty ? "\(name) ausgeblendet" : "\(name) \(bis)",
                                                                                      symbol: "eye.slash", unter: "Wieder zeigen: Karten-Menü › Freunde")
                                }
                            }
                        }
                    }
                } label: {
                    Label("Ausblenden", systemImage: "eye.slash")
                }
                .labelStyle(RundBeschriftetStil()).buttonStyle(.plain).frame(maxWidth: .infinity)
                .accessibilityIdentifier("freund-ausblenden")
            }
            if let r = StandortLogik.reiseVon(v.uid, reisen: reisen, heute: heuteSchluessel()) {
                Button { reiseOeffnen(r.id) } label: {
                    HStack(spacing: 12) {
                        ReiseBildKreis(reise: r, groesse: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Gerade auf Reise").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Farbe.leise)
                            Text(reiseZeile(r)).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text).lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 10)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("freund-reise")
            }
        }
        .padding(.vertical, 4)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
    }

    /// „New York · Tag 3 von 6“
    private func reiseZeile(_ r: ReiseKopf) -> String {
        let n = r.name.isEmpty ? "Reise" : r.name
        guard let t = StandortLogik.tagVon(start: r.start, ende: r.ende, heute: heuteSchluessel()) else { return n }
        return "\(n) · Tag \(t.tag) von \(t.von)"
    }

    /// Kapsel „Du teilst: Genau“: Tipp öffnet die kleine Auswahl Genau · Stadt · Aus; ist das Teilen ganz aus, die Einstellungen
    @ViewBuilder private func teilenKapsel(_ v: FreundPosition, _ name: String) -> some View {
        let t = m.teilenText(v.uid)
        let bild = HStack(spacing: 6) {
            Circle().fill(t.an ? Color(red: 0.435, green: 0.682, blue: 0.541) : Color.gray.opacity(0.55)).frame(width: 8, height: 8)
            Text(t.text).font(.system(size: 13.5, weight: .medium)).foregroundStyle(Farbe.text)
            Image(systemName: "chevron.up.chevron.down").font(.system(size: 10, weight: .medium)).foregroundStyle(Farbe.leise)
        }
        .padding(.leading, 11).padding(.trailing, 9).frame(height: 32)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: Capsule())
        if m.aktiv {
            let g = m.einstellung.genauigkeit(v.uid)
            Menu {
                Section("\(name) sieht deinen Standort") {
                    ForEach(StandortGenauigkeit.allCases, id: \.self) { w in
                        Button { Task { await m.genauigkeit(w, fuer: v.uid) } } label: {
                            if w == g { Label(w.titel, systemImage: "checkmark") } else { Text(w.titel) }
                        }
                    }
                }
            } label: { bild }
            .buttonStyle(.plain)
            .accessibilityLabel("\(t.text), ändern")
            .accessibilityIdentifier("freund-teilen")
        } else {
            Button { einstellungen = true } label: { bild }
                .buttonStyle(.plain)
                .accessibilityLabel("\(t.text), Einstellungen öffnen")
        }
    }

    /// Route zum genauen Standort (Web navPreview); bei „nur Stadt“ Hinweis statt Route
    private func route(_ v: FreundPosition, _ name: String) {
        guard v.genauigkeit == .genau else {
            hinweis = UntenMeldung("\(name) teilt nur die Stadt – eine Route geht nur zum genauen Standort", symbol: "location.slash")
            return
        }
        schliessen()
        Task {
            // erst den Bereich wegfahren, dann die Vorschau öffnen (zwei Blätter an derselben Ansicht zeigt SwiftUI nicht, FALLEN 2)
            try? await Task.sleep(for: .milliseconds(450))
            NavigationModell.shared.vorschau(.init(id: "fr|\(v.uid)", name: name, lage: Lage(breite: v.breite, laenge: v.laenge)))
        }
    }

    private func zeile(_ v: FreundPosition) -> some View {
        HStack(spacing: 12) {
            Button { zeigen(v) } label: {
                HStack(spacing: 12) {
                    ProfilBild(uid: v.uid, groesse: 42)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(ProfilLader.shared.name(v.uid)).font(.system(size: 16)).foregroundStyle(Farbe.text)
                        Text([v.stadt.isEmpty ? (v.genauigkeit == .stadt ? "Ungefährer Ort" : "") : v.stadt,
                              StandortLogik.vorZeit(v.um, jetzt: Date().timeIntervalSince1970 * 1000)]
                                .filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.system(size: 13)).foregroundStyle(Farbe.leise)
                    }
                    Spacer(minLength: 4)
                    if let km = m.entfernung(v) {
                        Text(km).font(.system(size: 13)).foregroundStyle(Farbe.leise).monospacedDigit()
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(ProfilLader.shared.name(v.uid)) auf der Karte zeigen")
            Button { nachricht(v) } label: {
                // Web: runder grauer Knopf mit Sprechblase
                Image(systemName: "bubble.left").fein(17)
                    .foregroundStyle(Farbe.text)
                    .frame(width: 38, height: 38)
                    .background(Farbe.feld, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Nachricht an \(ProfilLader.shared.name(v.uid))")
            // Profil: kleiner Pfeil rechts (Wert-Link, Profil im selben Blatt)
            NavigationLink(value: ProfilZiel(uid: v.uid)) {
                Image(systemName: "person.crop.circle").fein(17)
                    .foregroundStyle(Farbe.text)
                    .frame(width: 38, height: 38)
                    .background(Farbe.feld, in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Profil von \(ProfilLader.shared.name(v.uid))")
        }
    }
}
