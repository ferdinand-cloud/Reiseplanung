import SwiftUI
import Observation
import FirebaseFirestore
import YovamoKern

/// Seite „Reisen“ wie Web `tripsPageHTML`: Reiter Privat · Gemeinsam · Anfragen (n) · Archiv.
/// Seite von rechts (Zurück oben links, kein ×). Einstieg: Profil.
struct ReisenSeite: View {
    let uid: String
    let reisen: ReisenModell
    @Environment(KontoModell.self) private var konto
    @State private var reiter: Reiter = .privat
    @State private var anfragen = EinladungenModell()
    @State private var neueReise = false

    enum Reiter: Hashable { case privat, gemeinsam, anfragen, archiv }

    /// Fotos-Thread: Start-Reiter wie tripsTab der Web-App (Profil › „Gelöschte Reisen“ → Archiv)
    init(uid: String, reisen: ReisenModell, start: Reiter = .privat) {
        self.uid = uid
        self.reisen = reisen
        _reiter = State(initialValue: start)
    }

    var body: some View {
        List {
            Section {
                Picker("Reiter", selection: $reiter) {
                    Text("Privat").tag(Reiter.privat)
                    Text("Gemeinsam").tag(Reiter.gemeinsam)
                    Text(anfragen.liste.isEmpty ? "Anfragen" : "Anfragen (\(anfragen.liste.count))").tag(Reiter.anfragen)
                    Text("Archiv").tag(Reiter.archiv)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
            switch reiter {
            case .privat, .gemeinsam: reiseListe(gemeinsam: reiter == .gemeinsam)
            case .anfragen: EinladungenAbschnitt(modell: anfragen)
            case .archiv: GeloeschteReisenAbschnitt(uid: uid, reisen: reisen)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Reisen")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $neueReise) {
            NeueReiseBlatt(uid: uid) { _ in neueReise = false }
        }
        .task { anfragen.starten(uid: uid, email: konto.email) }
        .onDisappear { anfragen.stoppen() }
    }

    @ViewBuilder private func reiseListe(gemeinsam: Bool) -> some View {
        let l = reisen.reisen.filter { !$0.istZiel && $0.gemeinsam == gemeinsam }
        if l.isEmpty {
            Section {
                Text(gemeinsam ? "Noch keine gemeinsamen Reisen. Öffne eine Reise und lade unter „Mitreisende“ Freunde ein."
                     : (reisen.reisen.isEmpty ? "Noch keine eigene Reise erstellt." : "Keine privaten Reisen."))
                    .font(.subheadline).foregroundStyle(Farbe.leise)
            }
        } else {
            Section {
                ForEach(l) { r in
                    // Wert statt Ziel-Ansicht: der Profil-Stapel hat einen Pfad; ein Ziel-Link darin wird beim nächsten Wert
                    // (Planer, Tagesplan …) wieder abgeräumt → Zurück sprang an die falsche Stelle (16.12.2026)
                    NavigationLink(value: r) {
                        VStack(alignment: .leading, spacing: 4) {
                            ReiseZeile(reise: r, uid: uid)
                            if let z = Self.zusatz(r, uid: uid) {
                                Text(z).font(.system(size: 12.5)).foregroundStyle(Farbe.leise).padding(.leading, 46)
                            }
                        }
                    }
                }
            }
        }
        if !gemeinsam {
            Section {
                Button { neueReise = true } label: { Label("Neue Reise", systemImage: "plus") }
            }
        }
    }

    /// Web: „mit n Personen“ · „du beobachtest“ · „n Einladungen offen“
    static func zusatz(_ r: ReiseKopf, uid: String) -> String? {
        var t: [String] = []
        let n = r.mitglieder.count
        if n > 1 { t.append("mit \(n - 1) \(n == 2 ? "Person" : "Personen")") }
        if r.istBeobachter(uid) { t.append("du beobachtest") }
        let e = r.einladungen.count
        if e > 0 { t.append("\(e) \(e == 1 ? "Einladung" : "Einladungen") offen") }
        return t.isEmpty ? nil : t.joined(separator: " · ")
    }
}

/// Offene Einladungen an mich (Web `invWatch`): `trips` mit `invites` enthält meine E-Mail,
/// ohne gelöschte, ohne Reisen, in denen ich schon bin, ohne blockierte Absender.
@MainActor
@Observable
final class EinladungenModell {
    struct Einladung: Identifiable, Hashable {
        let id: String
        let name: String
        let zeitraum: String
        let besitzer: String
        let ersatzName: String
        let ziel: Bool
        let beobachter: Bool
        let nachtraeglich: Bool
    }

    private(set) var liste: [Einladung] = []
    @ObservationIgnored private var horcher: ListenerRegistration?

    func starten(uid: String, email: String?) {
        let mail = (email ?? "").lowercased()
        guard FirebaseStart.an, horcher == nil, !mail.isEmpty else { return }
        horcher = Firestore.firestore().collection("trips").whereField("invites", arrayContains: mail)
            .addSnapshotListener { [weak self] s, _ in
                MainActor.assumeIsolated {
                    guard let self, let s else { return }
                    self.liste = s.documents.compactMap { d in
                        let v = JSONWert(beliebig: d.data())
                        let owner = v["owner"]?.text ?? ""
                        guard v["deleted"]?.istWahr != true, !(v["members"]?.textListe ?? []).contains(uid),
                              !Sicherheit.shared.istBlockiert(owner) else { return nil }
                        let j = (v["json"]?.text).flatMap { try? JSONWert(jsonText: $0) }
                        let ziel = j?["ziel"]?.istWahr ?? false
                        let zr = Zeitraum.text(start: j?["start"]?.text ?? "", ende: j?["end"]?.text ?? "") ?? ""
                        return Einladung(id: d.documentID, name: v["name"]?.text ?? j?["name"]?.text ?? "Reise",
                                         zeitraum: ziel ? "Ziel" : zr, besitzer: owner,
                                         ersatzName: v["memberEmails"]?[owner]?.text ?? "", ziel: ziel,
                                         beobachter: (v["viewInvites"]?.textListe ?? []).map { $0.lowercased() }.contains(mail),
                                         nachtraeglich: j?["nach"]?.istWahr ?? false)
                    }
                }
            }
    }

    func stoppen() { horcher?.remove(); horcher = nil }
}

/// Reiter „Anfragen“: Einladungen mit Annehmen/Ablehnen (Web `invacc`/`invdec`)
struct EinladungenAbschnitt: View {
    let modell: EinladungenModell
    @State private var arbeitet: String?
    @State private var meldung: String?

    var body: some View {
        if modell.liste.isEmpty {
            Section {
                Text("Keine offenen Einladungen. Wenn dich jemand zu einer Reise einlädt, erscheint sie hier.")
                    .font(.subheadline).foregroundStyle(Farbe.leise)
            }
            .speicherMeldung($meldung)
        } else {
            Section {
                ForEach(modell.liste) { e in
                    VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(e.name).font(.system(size: 15.5, weight: .medium))
                            Text(unterzeile(e)).font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                        }
                        HStack(spacing: 10) {
                            if arbeitet == e.id {
                                ProgressView()
                            } else {
                                Button(e.nachtraeglich && !e.beobachter ? "Ja, dabei" : "Annehmen") { antworten(e, ja: true) }
                                    .buttonStyle(.borderedProminent)
                                Button("Ablehnen") { antworten(e, ja: false) }
                                    .buttonStyle(.bordered)
                            }
                        }
                        .font(.system(size: 14.5, weight: .semibold))
                        .buttonBorderShape(.capsule)
                        .disabled(arbeitet != nil)
                    }
                    .padding(.vertical, 4)
                }
            }
            .speicherMeldung($meldung)
        }
    }

    private func unterzeile(_ e: EinladungenModell.Einladung) -> String {
        let n = ProfilLader.shared.name(e.besitzer)
        let von = n.isEmpty ? (e.ersatzName.isEmpty ? "jemandem" : e.ersatzName) : n
        let text = e.nachtraeglich && !e.beobachter ? "Warst du dabei? Frage von \(von)"
            : "Einladung von \(von)" + (e.ziel ? "" : " · als \(e.beobachter ? "Beobachter" : "Mitreisende/r")")
        return e.zeitraum.isEmpty ? text : "\(e.zeitraum) · \(text)"
    }

    private func antworten(_ e: EinladungenModell.Einladung, ja: Bool) {
        arbeitet = e.id
        Task {
            do {
                if ja { try await ReiseEinladung.annehmen(e.id, beobachter: e.beobachter) }
                else { try await ReiseEinladung.ablehnen(e.id, beobachter: e.beobachter) }
            } catch {
                meldung = ja ? "Annehmen fehlgeschlagen." : "Ablehnen fehlgeschlagen."
            }
            arbeitet = nil
        }
    }
}
