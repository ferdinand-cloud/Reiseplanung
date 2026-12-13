import SwiftUI
import FirebaseAuth
import FirebaseFirestore
import YovamoKern

/// Personen einer Reise verwalten wie die Web-App (05-export-offline.js `invSend`, `memberRemove`, `memberAdmin`, `leaveTrip`):
/// Diese Felder stehen am Reise-Dokument selbst (nicht im JSON), geschrieben mit arrayUnion/arrayRemove wie die Web-App.
/// Es wird keine E-Mail verschickt: die Einladung erscheint der Person in der App.
enum PersonenVerwalten {
    private static func ref(_ id: String) -> DocumentReference { Firestore.firestore().collection("trips").document(id) }

    static func einladen(reise: String, mail: String, alsBeobachter: Bool) async throws {
        let m = ReiseRollen.normal(mail)
        try await ref(reise).updateData([
            "invites": FieldValue.arrayUnion([m]),
            "viewInvites": alsBeobachter ? FieldValue.arrayUnion([m]) : FieldValue.arrayRemove([m])
        ])
    }

    static func zurueckziehen(reise: String, mail: String) async throws {
        try await ref(reise).updateData(["invites": FieldValue.arrayRemove([mail]), "viewInvites": FieldValue.arrayRemove([mail])])
    }

    static func admin(reise: String, uid: String, an: Bool) async throws {
        try await ref(reise).updateData(["admins": an ? FieldValue.arrayUnion([uid]) : FieldValue.arrayRemove([uid])])
    }

    /// Person entfernen; ihre Fotos und Kommentare bleiben in der Reise
    static func entfernen(reise: String, uid: String, warAdmin: Bool) async throws {
        var u: [String: Any] = ["members": FieldValue.arrayRemove([uid]), "viewers": FieldValue.arrayRemove([uid]),
                                "memberEmails.\(uid)": FieldValue.delete()]
        if warAdmin { u["admins"] = FieldValue.arrayRemove([uid]) }
        try await ref(reise).updateData(u)
    }

    /// Reise verlassen (Fotos, Kommentare und Likes bleiben)
    static func verlassen(reise: String, ich: String, warAdmin: Bool) async throws {
        try await entfernen(reise: reise, uid: ich, warAdmin: warAdmin)
    }

    static func meldung(_ e: Error, _ was: String) -> String {
        let code = (e as NSError).code
        if code == FirestoreErrorCode.permissionDenied.rawValue { return "\(was) nicht erlaubt." }
        if code == FirestoreErrorCode.unavailable.rawValue { return "\(was) geht gerade nicht, keine Verbindung." }
        return "\(was) fehlgeschlagen."
    }
}

extension ReiseModell {
    var rollen: ReiseRollen {
        ReiseRollen(besitzer: personen.besitzer, mitglieder: personen.mitglieder, beobachter: personen.beobachter,
                    admins: personen.admins, einladungen: personen.einladungen,
                    beobachterEinladungen: personen.beobachterEinladungen, emails: personen.emails)
    }
}

/// Einladen per E-Mail (Bereich oben in der Personenliste)
struct EinladenFeld: View {
    let modell: ReiseModell
    let alsBeobachter: Bool
    @State private var mail = ""
    @State private var laeuft = false
    @State private var meldung: String?
    @State private var erfolg = 0
    @State private var laeuftFuer: String?
    @State private var freundeModell = FreundeModell.shared

    private var freunde: [(uid: String, mail: String)] { modell.rollen.einladbareFreunde(freundeModell.kreis) }
    @FocusState private var fokus: Bool

    var body: some View {
        Section {
            HStack(spacing: 10) {
                TextField("E-Mail der Person", text: $mail)
                    .keyboardType(.emailAddress)
                    .textContentType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.send)
                    .focused($fokus)
                    .onSubmit(senden)
                Button(action: senden) {
                    if laeuft { ProgressView() } else { Text("Einladen").font(.system(size: 15, weight: .semibold)) }
                }
                .buttonStyle(.borderless)
                .disabled(laeuft || !ReiseRollen.gueltig(ReiseRollen.normal(mail)))
            }
            // Freunde mit einem Tipp einladen (wie die Freunde-Auswahl der Web-App)
            ForEach(freunde, id: \.uid) { f in
                HStack(spacing: 12) {
                    ProfilBild(uid: f.uid, groesse: 32)
                    Text(ProfilLader.shared.name(f.uid).isEmpty ? f.mail : ProfilLader.shared.name(f.uid))
                        .font(.system(size: 15.5)).foregroundStyle(Farbe.text).lineLimit(1)
                    Spacer()
                    Button {
                        einladen(f.mail)
                    } label: {
                        if laeuftFuer == f.mail { ProgressView() } else { Text("Einladen").font(.system(size: 15, weight: .semibold)) }
                    }
                    .buttonStyle(.borderless)
                    .disabled(laeuftFuer != nil)
                }
            }
        } header: {
            Text(alsBeobachter ? "Beobachter einladen" : "Mitreisende einladen")
        } footer: {
            Text("Per E-Mail-Adresse oder aus deinen Freunden. Es wird keine E-Mail verschickt: Die Einladung erscheint in der App bei den Mitteilungen und oben im Profil.")
        }
        .alert(meldung ?? "", isPresented: Binding(get: { meldung != nil }, set: { if !$0 { meldung = nil } })) {
            Button("OK", role: .cancel) {}
        }
        .sensoryFeedback(.success, trigger: erfolg)
    }

    private func einladen(_ m: String) {
        guard let id = modell.reise?.id else { return }
        laeuftFuer = m
        Task {
            defer { laeuftFuer = nil }
            do {
                try await PersonenVerwalten.einladen(reise: id, mail: m, alsBeobachter: alsBeobachter)
                erfolg += 1
            } catch {
                meldung = PersonenVerwalten.meldung(error, "Einladen")
            }
        }
    }

    private func senden() {
        let m = ReiseRollen.normal(mail)
        if let f = modell.rollen.einladungPruefen(m, meineMail: Auth.auth().currentUser?.email) { meldung = f; return }
        guard let id = modell.reise?.id else { return }
        laeuft = true
        Task {
            defer { laeuft = false }
            do {
                try await PersonenVerwalten.einladen(reise: id, mail: m, alsBeobachter: alsBeobachter)
                mail = ""
                erfolg += 1
            } catch {
                meldung = PersonenVerwalten.meldung(error, "Einladen")
            }
        }
    }
}
