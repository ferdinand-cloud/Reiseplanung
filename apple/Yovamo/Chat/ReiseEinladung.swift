import SwiftUI
import FirebaseAuth
import FirebaseFirestore
import YovamoKern

/// Einladung zu einer Reise annehmen/ablehnen (Web invAccept/invDecline in 05-export-offline.js).
/// Gemeinsame Stelle: Chat (Reise-Karte) nutzt sie, Mitteilungen/Reisen können sie mitbenutzen.
enum ReiseEinladung {
    private static var mail: String { AngemeldetesKonto.mail?.lowercased() ?? "" }
    private static func ref(_ id: String) -> DocumentReference { Firestore.firestore().collection("trips").document(id) }

    /// Offene Einladung an mich? nil = keine (mehr); sonst true = als Beobachter
    static func offen(_ id: String) async -> Bool? {
        guard FirebaseStart.an, Kennung.gueltig(id), !mail.isEmpty, let d = try? await ref(id).getDocument(), let v = d.data() else { return nil }
        let inv = (v["invites"] as? [String] ?? []).map { $0.lowercased() }
        guard inv.contains(mail) else { return nil }
        return (v["viewInvites"] as? [String] ?? []).map { $0.lowercased() }.contains(mail)
    }

    static func annehmen(_ id: String, beobachter: Bool) async throws {
        try Beispielschutz.pruefen()
        guard let uid = Auth.auth().currentUser?.uid, !mail.isEmpty else { throw NSError(domain: "Einladung", code: 1) }
        var u: [String: Any] = ["members": FieldValue.arrayUnion([uid]), "invites": FieldValue.arrayRemove([mail]),
                                "memberEmails.\(uid)": mail]
        if beobachter {
            u["viewers"] = FieldValue.arrayUnion([uid])
            u["viewInvites"] = FieldValue.arrayRemove([mail])
        }
        try await ref(id).updateData(u)
    }

    static func ablehnen(_ id: String, beobachter: Bool) async throws {
        try Beispielschutz.pruefen()
        guard !mail.isEmpty else { throw NSError(domain: "Einladung", code: 1) }
        var u: [String: Any] = ["invites": FieldValue.arrayRemove([mail])]
        if beobachter { u["viewInvites"] = FieldValue.arrayRemove([mail]) }
        try await ref(id).updateData(u)
    }
}

/// „Nur ansehen“ (chTripView): Momentaufnahme der Reise als Bereich von unten
struct ReiseMomentBlatt: View {
    let reise: GeteilteReise
    @Environment(\.dismiss) private var schliessen

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if !reise.vorschau.isEmpty {
                        DatenBild(datenURL: reise.vorschau)
                            .frame(maxWidth: .infinity).frame(height: 160).clipped()
                            .listRowInsets(EdgeInsets())
                    }
                    let tage = reise.tage > 0 ? (reise.tage == 1 ? "1 Tag" : "\(reise.tage) Tage") : ""
                    let orte = reise.orteAnzahl > 0 ? (reise.orteAnzahl == 1 ? "1 Ort" : "\(reise.orteAnzahl) Orte") : ""
                    Text([reise.zeitraum, tage, orte].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.subheadline).foregroundStyle(Farbe.leise)
                    if !reise.ziele.isEmpty { Text(reise.ziele.joined(separator: " · ")).font(.subheadline) }
                }
                if reise.momentTage.isEmpty {
                    Text("Noch keine Orte im Tagesplan.").foregroundStyle(Farbe.leise)
                }
                ForEach(Array(reise.momentTage.enumerated()), id: \.offset) { _, t in
                    Section(t.titel) {
                        ForEach(Array(t.orte.enumerated()), id: \.offset) { _, o in
                            Label(o.name, systemImage: kategorieSymbol(o.kategorie))
                        }
                    }
                }
            }
            .navigationTitle(reise.name.isEmpty ? "Reise" : reise.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }.tint(Farbe.text)
                }
            }
        }
        .bereich()
    }
}
