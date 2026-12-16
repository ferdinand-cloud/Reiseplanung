import SwiftUI
import MapKit
import YovamoKern

// Freunde auf der Hauptkarte (Web: frlDraw/frlTap/frlListOpen in 23-freunde-standort.js):
// nur Profilbilder ohne Namen, nahe Personen gebündelt mit Zahl; Antippen öffnet die Liste „Hier · N / Weitere“.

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
                    .foregroundStyle(.white)
                    .frame(minWidth: 19, minHeight: 19)
                    .background(Farbe.akzent, in: Circle())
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
    func freundeAufKarte(uid: String, zeigen: @escaping (CLLocationCoordinate2D, Bool) -> Void) -> some View {
        modifier(FreundeAufKarteModifier(uid: uid, zeigen: zeigen))
    }
}

struct FreundeAufKarteModifier: ViewModifier {
    let uid: String
    var zeigen: (CLLocationCoordinate2D, Bool) -> Void

    func body(content: Content) -> some View {
        @Bindable var mb = FreundeStandort.shared
        content
            .task(id: uid) { FreundeStandort.shared.starten(uid: uid) }
            .sheet(item: $mb.offen) { o in
                FreundeHierListe(uid: uid, hier: o.hier, auch: o.auch) { v in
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
                    .foregroundStyle(an ? .white : Farbe.text)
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
    var zeigen: (FreundPosition) -> Void
    @State private var chat: ChatZielId?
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
                // Ein Freund angetippt: Karte mit Nachricht · Profil · Hinzoomen (Ferdinand 16.12.2026)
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
            .navigationTitle(h.count == 1 ? ProfilLader.shared.name(h[0].uid) : "Freunde")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) }
            }
        }
        .fullScreenCover(item: $chat) { z in ReisechatVollbild(cid: z.id) }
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

    /// Ein Freund: Bild, Ort · Zeit · Entfernung, darunter runde Knöpfe wie im Reise-Menü
    private func person(_ v: FreundPosition) -> some View {
        VStack(spacing: 14) {
            NavigationLink(value: ProfilZiel(uid: v.uid)) {
                VStack(spacing: 6) {
                    ProfilBild(uid: v.uid, groesse: 72)
                    Text(unterzeile(v)).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).multilineTextAlignment(.center)
                    if !auch.isEmpty {
                        Text("Auch hier: " + ListFormatter.localizedString(byJoining: auch))
                            .font(.system(size: 13.5)).foregroundStyle(Farbe.leise).multilineTextAlignment(.center)
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            HStack(alignment: .top, spacing: 0) {
                Button { nachricht(v) } label: { Label("Nachricht", systemImage: "bubble.left") }
                    .labelStyle(RundBeschriftet()).buttonStyle(.plain).frame(maxWidth: .infinity)
                NavigationLink(value: ProfilZiel(uid: v.uid)) { Label("Profil", systemImage: "person.crop.circle") }
                    .labelStyle(RundBeschriftet()).buttonStyle(.plain).frame(maxWidth: .infinity)
                Button { zeigen(v) } label: { Label("Hinzoomen", systemImage: "scope") }
                    .labelStyle(RundBeschriftet()).buttonStyle(.plain).frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 8)
        .listRowBackground(Color.clear)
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
