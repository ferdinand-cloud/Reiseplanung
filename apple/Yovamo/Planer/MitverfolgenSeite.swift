import SwiftUI
import FirebaseAuth
import FirebaseFirestore
import YovamoKern

/// Link zum Mitverfolgen und Anfragen annehmen wie die Web-App (Reise-Einstellungen › Teilen › „Link zum Mitverfolgen“,
/// 04-konto-freunde.js `vlBlock`, `vlSet`, `vlShare`, `vlAnswer`; Ferdinand 16.12.2026: „Ja, wie im Web“).
/// Nur der Besitzer schaltet den Link (Regeln: vlinks anlegen/löschen und trips.vlink nur der Besitzer).
/// Wer den Link öffnet, fragt an (`vreqs/{reise}_{person}`); erst das Annehmen macht die Person zum Beobachter.
enum MitverfolgenLink {
    private static var db: FirebaseFirestore.Firestore { Firestore.firestore() }

    /// Link an/aus bzw. neu (an mit altem Schlüssel = neuer Link, der alte gilt nicht mehr). Gibt den neuen Schlüssel zurück.
    @discardableResult
    static func setzen(reise: String, name: String, an: Bool, alt: String, ich: String) async throws -> String {
        try Beispielschutz.pruefen()
        if !alt.isEmpty { try? await db.collection("vlinks").document(alt).delete() }
        let k = an ? Mitverfolgen.schluessel() : ""
        if an {
            try await db.collection("vlinks").document(k).setData([
                "trip": reise, "owner": ich, "name": name.isEmpty ? "Reise" : name, "at": Date().timeIntervalSince1970 * 1000
            ])
        }
        try await db.collection("trips").document(reise).updateData(["vlink": k])
        return k
    }

    /// Annehmen: Person wird Mitglied und Beobachter (wie `vlAnswer`), danach Anfrage löschen
    static func annehmen(_ a: MitverfolgenAnfrage) async throws {
        try Beispielschutz.pruefen()
        var u: [String: Any] = ["members": FieldValue.arrayUnion([a.von]), "viewers": FieldValue.arrayUnion([a.von])]
        if !a.email.isEmpty { u["memberEmails.\(a.von)"] = a.email }
        try await db.collection("trips").document(a.reise).updateData(u)
        try await db.collection("vreqs").document(a.id).delete()
    }

    static func ablehnen(_ a: MitverfolgenAnfrage) async throws {
        try Beispielschutz.pruefen()
        try await db.collection("vreqs").document(a.id).delete()
    }
}

/// Offene Anfragen an meine Reisen (`vreqs` mit owner = ich), live
@Observable
final class MitverfolgenAnfragen {
    /// eigene Fassung für die Beispielreise im Rundgang, damit sich ihre Daten nie mit dem Konto mischen (Beispielschutz)
    static var shared: MitverfolgenAnfragen { Beispielschutz.an ? beispiel : echt }
    private static let echt = MitverfolgenAnfragen()
    private static let beispiel = MitverfolgenAnfragen()
    private(set) var liste: [MitverfolgenAnfrage] = []
    @ObservationIgnored nonisolated(unsafe) private var horcher: ListenerRegistration?
    @ObservationIgnored private var uid = ""

    private init() {}

    func starten() {
        // ohne Firebase (Vorschau, Oberflächentests) stürzt Auth.auth() ab: erst prüfen, dann lesen
        guard FirebaseStart.an else { return }
        let ich = Auth.auth().currentUser?.uid ?? ""
        guard !ich.isEmpty, ich != uid || horcher == nil else { return }
        horcher?.remove()
        uid = ich
        horcher = Firestore.firestore().collection("vreqs").whereField("owner", isEqualTo: ich).addSnapshotListener { [weak self] s, _ in
            MainActor.assumeIsolated {
                self?.liste = (s?.documents ?? []).compactMap { MitverfolgenAnfrage(id: $0.documentID, felder: JSONWert(beliebig: $0.data())) }
                    .sorted { $0.at > $1.at }
            }
        }
    }

    func stoppen() {
        horcher?.remove()
        horcher = nil
        uid = ""
        liste = []
    }

    func fuer(_ reise: String) -> [MitverfolgenAnfrage] { liste.filter { $0.reise == reise } }

    /// sofort aus der Liste nehmen (der Horcher bestätigt es danach)
    func entfernt(_ id: String) { liste.removeAll { $0.id == id } }

    deinit { horcher?.remove() }
}

/// Seite „Link zum Mitverfolgen“ (Web `PL.v === "setl"`): Schalter, Link teilen, Neuer Link, Anfragen mit ✓ / ✕
struct MitverfolgenSeite: View {
    let reise: String
    let name: String
    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @State private var anfragen = MitverfolgenAnfragen.shared
    @State private var arbeitet = false
    @State private var meldung: UntenMeldung?
    @State private var ablehnen: MitverfolgenAnfrage?

    private var ich: String { modell?.ich ?? (FirebaseStart.an ? Auth.auth().currentUser?.uid ?? "" : "") }
    private var schluessel: String { modell?.personen.vlink ?? "" }
    private var an: Bool { !schluessel.isEmpty }
    private var adresse: URL? {
        guard an else { return nil }
        return URL(string: Mitverfolgen.adresse(schluessel: schluessel, von: ProfilLader.shared.name(ich), reise: name))
    }

    var body: some View {
        List {
            Section {
                Toggle(isOn: Binding(get: { an }, set: { neu in setzen(neu, neu: false) })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Link zum Mitverfolgen").font(.system(size: 15.5)).foregroundStyle(Farbe.text)
                        Text("Wer den Link öffnet, braucht ein Konto und fragt an. Du bestätigst jede Person, erst dann ist sie Beobachter.")
                            .font(.system(size: 13)).foregroundStyle(Farbe.leise)
                    }
                }
                .tint(Farbe.akzent)
                .disabled(arbeitet)
                .accessibilityIdentifier("mitverfolgen.schalter")
                if let u = adresse {
                    ShareLink(item: u, subject: Text("Yovamo"), message: Text(Mitverfolgen.teilenText(reise: name))) {
                        Label("Link teilen", systemImage: "square.and.arrow.up")
                    }
                    .accessibilityIdentifier("mitverfolgen.teilen")
                    Button { setzen(true, neu: true) } label: {
                        Label("Neuer Link", systemImage: "arrow.triangle.2.circlepath")
                    }
                    .disabled(arbeitet)
                }
            }
            let offen = anfragen.fuer(reise)
            if !offen.isEmpty {
                Section("Anfragen · \(offen.count)") {
                    ForEach(offen) { a in AnfrageZeile(anfrage: a, annehmen: { annehmen(a) }, ablehnen: { ablehnen = a }) }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Link zum Mitverfolgen")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { anfragen.starten() }
        .alert("Anfrage ablehnen?", isPresented: Binding(get: { ablehnen != nil }, set: { if !$0 { ablehnen = nil } }), presenting: ablehnen) { a in
            Button("Abbrechen", role: .cancel) {}
            Button("Ablehnen", role: .destructive) { abgelehnt(a) }
        } message: { a in
            Text("\(a.anzeige) sieht die Reise dann nicht.")
        }
        .untenMeldung($meldung)
    }

    private func setzen(_ ein: Bool, neu: Bool) {
        guard !arbeitet, !ich.isEmpty, modell?.personen.besitzer == ich else { return }
        arbeitet = true
        let alt = schluessel
        Task {
            do {
                try await MitverfolgenLink.setzen(reise: reise, name: name, an: ein, alt: alt, ich: ich)
                if neu { meldung = UntenMeldung("Neuer Link erstellt – der alte gilt nicht mehr") }
                else if !ein { meldung = UntenMeldung("Link ausgeschaltet – bestehende Beobachter bleiben") }
            } catch {
                meldung = UntenMeldung(PersonenVerwalten.meldung(error, "Link ändern"), symbol: "exclamationmark.triangle", fehler: true)
            }
            arbeitet = false
        }
    }

    private func annehmen(_ a: MitverfolgenAnfrage) {
        Task {
            do {
                try await MitverfolgenLink.annehmen(a)
                anfragen.entfernt(a.id)
                meldung = UntenMeldung("\(a.anzeige) ist jetzt Beobachter")
            } catch {
                meldung = UntenMeldung(PersonenVerwalten.meldung(error, "Annehmen"), symbol: "exclamationmark.triangle", fehler: true)
            }
        }
    }

    private func abgelehnt(_ a: MitverfolgenAnfrage) {
        Task {
            do { try await MitverfolgenLink.ablehnen(a); anfragen.entfernt(a.id) }
            catch { meldung = UntenMeldung(PersonenVerwalten.meldung(error, "Ablehnen"), symbol: "exclamationmark.triangle", fehler: true) }
        }
    }
}

/// Eine Anfrage: Profilbild, Name, „fragt über den Link an“, ✕ und ✓ (wie `vl-rq` im Web)
struct AnfrageZeile: View {
    let anfrage: MitverfolgenAnfrage
    var unter = "fragt über den Link an"
    let annehmen: () -> Void
    let ablehnen: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            ProfilBild(uid: anfrage.von, groesse: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.system(size: 15.5)).foregroundStyle(Farbe.text).lineLimit(1)
                Text(unter).font(.system(size: 13)).foregroundStyle(Farbe.leise).lineLimit(1)
            }
            Spacer(minLength: 8)
            Button(action: ablehnen) {
                Image(systemName: "xmark").font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Farbe.leise).frame(width: 36, height: 36)
                    .glassEffect(.regular, in: .circle)
            }
            .buttonStyle(FlaechenStil())
            .accessibilityLabel("Ablehnen")
            Button(action: annehmen) {
                Image(systemName: "checkmark").font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Farbe.aufAkzent).frame(width: 36, height: 36)
                    .akzentFlaeche(.circle)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Annehmen")
        }
    }

    private var name: String {
        let n = ProfilLader.shared.name(anfrage.von)
        return n.isEmpty ? anfrage.anzeige : "@" + n
    }
}

/// Tipp auf die Mitteilung „… möchte „Reise“ mitverfolgen“: Anfrage annehmen oder ablehnen (statt nur das Profil zu öffnen)
struct MitverfolgenAnfrageBlatt: View {
    /// Kennung der Anfrage (`vreqs/{reise}_{person}`)
    let anfrageId: String
    let reiseName: String
    @State private var anfragen = MitverfolgenAnfragen.shared
    @State private var fertig: String?
    @State private var fehler: String?
    @State private var ablehnenFrage = false
    @Environment(\.dismiss) private var schliessen

    private var anfrage: MitverfolgenAnfrage? { anfragen.liste.first { $0.id == anfrageId } }

    var body: some View {
        NavigationStack {
            List {
                if let a = anfrage {
                    Section {
                        AnfrageZeile(anfrage: a, unter: "möchte „\(a.reiseName.isEmpty ? reiseName : a.reiseName)“ mitverfolgen",
                                     annehmen: { annehmen(a) }, ablehnen: { ablehnenFrage = true })
                    } footer: {
                        Text("Beobachter sehen die Reise und können kommentieren, aber nichts ändern.")
                    }
                } else {
                    Text(fertig ?? "Diese Anfrage ist schon beantwortet.")
                        .font(.system(size: 15.5)).foregroundStyle(Farbe.leise)
                }
                if let fehler { Text(fehler).font(.system(size: 13.5)).foregroundStyle(Farbe.loeschen) }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Anfrage")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }
                        .tint(Farbe.text)
                        .accessibilityLabel("Schließen")
                }
            }
            .alert("Anfrage ablehnen?", isPresented: $ablehnenFrage) {
                Button("Abbrechen", role: .cancel) {}
                Button("Ablehnen", role: .destructive) {
                    guard let a = anfrage else { return }
                    Task {
                        do { try await MitverfolgenLink.ablehnen(a); anfragen.entfernt(a.id); fertig = "Abgelehnt."; schliessen() }
                        catch { fehler = PersonenVerwalten.meldung(error, "Ablehnen") }
                    }
                }
            } message: {
                Text("Die Person sieht die Reise dann nicht.")
            }
        }
        .presentationDetents([.medium])
        .blattGrund()
        .onAppear { anfragen.starten() }
    }

    private func annehmen(_ a: MitverfolgenAnfrage) {
        Task {
            do { try await MitverfolgenLink.annehmen(a); anfragen.entfernt(a.id); fertig = "\(a.anzeige) ist jetzt Beobachter." }
            catch { fehler = PersonenVerwalten.meldung(error, "Annehmen") }
        }
    }
}
