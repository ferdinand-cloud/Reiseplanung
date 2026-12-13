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
    private var alt: Bool { Date().timeIntervalSince1970 * 1000 - gruppe.mitglieder[0].um > 3_600_000 }

    var body: some View {
        ZStack {
            if gruppe.mitglieder.count > 1 {
                ring(gruppe.mitglieder[1].uid, 30).offset(x: -11, y: -5)
            }
            ring(gruppe.mitglieder[0].uid, 34)
            if gruppe.mitglieder.count > 1 {
                Text("\(gruppe.mitglieder.count)")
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

/// Runder Glasknopf für die Kopfleiste der Karte: öffnet „Freunde auf der Karte“, hält Liste und Einstellungen.
/// `zeigen`: Karte fliegt zu einer Person (genau = nah, Stadt = weiter weg).
struct FreundeKnopf: View {
    let uid: String
    var zeigen: (CLLocationCoordinate2D, Bool) -> Void = { _, _ in }
    @State private var einstellungen = false
    private var m: FreundeStandort { .shared }

    var body: some View {
        @Bindable var mb = FreundeStandort.shared
        Button { einstellungen = true } label: {
            Image(systemName: m.aktiv && m.einstellung.zeigen ? "person.2.fill" : "person.2")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(m.aktiv ? Farbe.akzent : Farbe.text)
                .frame(width: 40, height: 40)
                .glassEffect(.regular.interactive(), in: Circle())
        }
        .accessibilityLabel("Freunde auf der Karte")
        .task(id: uid) { m.starten(uid: uid) }
        .sheet(isPresented: $einstellungen) {
            FreundeEinstellungen()
                .presentationDetents([.medium, .large])
        }
        .sheet(item: $mb.offen) { o in
            FreundeHierListe(uid: uid, hier: o.hier) { v in
                mb.offen = nil
                zeigen(CLLocationCoordinate2D(latitude: v.breite, longitude: v.laenge), v.genauigkeit == .genau)
            }
            .presentationDetents([.medium, .large])
        }
    }
}

extension FreundeStandort {
    /// Liste beim Antippen eines Profilbilds
    nonisolated struct Offen: Identifiable, Equatable {
        let hier: [String]
        var id: String { hier.joined(separator: "+") }
    }
}

/// Bereich von unten „Freunde“: Hier · N, darunter Weitere (nach Entfernung); Tipp zeigt die Person, Sprechblase öffnet den Chat
struct FreundeHierListe: View {
    let uid: String
    let hier: [String]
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
                if !h.isEmpty {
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
            .navigationTitle("Freunde")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } }
            }
        }
        .fullScreenCover(item: $chat) { z in ReisechatVollbild(cid: z.id) }
    }

    private func zeile(_ v: FreundPosition) -> some View {
        HStack(spacing: 12) {
            Button { zeigen(v) } label: {
                HStack(spacing: 12) {
                    ProfilBild(uid: v.uid, groesse: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(ProfilLader.shared.name(v.uid)).font(.system(size: 15.5, weight: .semibold)).foregroundStyle(Farbe.text)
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
            Button {
                ChatModell.shared.starten(uid: uid)
                chat = ChatZielId(id: ChatKennung.zweier(uid, v.uid))
            } label: {
                Image(systemName: "bubble.left")
                    .font(.system(size: 16))
                    .foregroundStyle(Farbe.akzent)
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Nachricht an \(ProfilLader.shared.name(v.uid))")
        }
    }
}
