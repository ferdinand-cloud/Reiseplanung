import SwiftUI
import FirebaseFirestore
import YovamoKern

/// Personen einer Reise verwalten wie die Web-App (05-export-offline.js `invSend`, `memberRemove`, `memberAdmin`, `leaveTrip`):
/// Diese Felder stehen am Reise-Dokument selbst (nicht im JSON), geschrieben mit arrayUnion/arrayRemove wie die Web-App.
/// Es wird keine E-Mail verschickt: die Einladung erscheint der Person in der App.
enum PersonenVerwalten {
    private static func ref(_ id: String) -> DocumentReference { Firestore.firestore().collection("trips").document(id) }

    static func einladen(reise: String, mail: String, alsBeobachter: Bool) async throws {
        try Beispielschutz.pruefen()
        let m = ReiseRollen.normal(mail)
        try await ref(reise).updateData([
            "invites": FieldValue.arrayUnion([m]),
            "viewInvites": alsBeobachter ? FieldValue.arrayUnion([m]) : FieldValue.arrayRemove([m])
        ])
    }

    /// Mehrere auf einmal einladen (Bereich „Einladen“, Web `invpSend`): ein Schreibvorgang für alle Adressen
    static func einladen(reise: String, mails: [String], alsBeobachter: Bool) async throws {
        try Beispielschutz.pruefen()
        let m = mails.map(ReiseRollen.normal)
        try await ref(reise).updateData([
            "invites": FieldValue.arrayUnion(m),
            "viewInvites": alsBeobachter ? FieldValue.arrayUnion(m) : FieldValue.arrayRemove(m)
        ])
    }

    static func zurueckziehen(reise: String, mail: String) async throws {
        try Beispielschutz.pruefen()
        try await ref(reise).updateData(["invites": FieldValue.arrayRemove([mail]), "viewInvites": FieldValue.arrayRemove([mail])])
    }

    static func admin(reise: String, uid: String, an: Bool) async throws {
        try Beispielschutz.pruefen()
        try await ref(reise).updateData(["admins": an ? FieldValue.arrayUnion([uid]) : FieldValue.arrayRemove([uid])])
    }

    /// Person entfernen; ihre Fotos und Kommentare bleiben in der Reise
    static func entfernen(reise: String, uid: String, warAdmin: Bool) async throws {
        try Beispielschutz.pruefen()
        var u: [String: Any] = ["members": FieldValue.arrayRemove([uid]), "viewers": FieldValue.arrayRemove([uid]),
                                "memberEmails.\(uid)": FieldValue.delete()]
        if warAdmin { u["admins"] = FieldValue.arrayRemove([uid]) }
        // letzten Standort vorher löschen (danach fehlt das Recht; darf nur die Person selbst und der Besitzer, sonst ohne Folgen abgelehnt)
        ref(reise).collection("loc").document(uid).delete { _ in }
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

/// Einladen als Bereich von unten (Entwurf B, Ferdinand 20.12.2026; Web `invp*` in 16-tagesplan-planer-fotos.js):
/// Umschalter Mitreisende | Beobachter (normale Mitreisende nur Beobachter), Suche nach Name oder E-Mail filtert live,
/// Antippen wählt aus (mehrere, Kreis rechts), „Ausgewählt“ bleibt beim Suchen oben, eingetippte Adresse als eigene Zeile,
/// schon Beteiligte/Eingeladene erscheinen nicht, „Einladung senden“ unten lädt alle mit einem Schreibvorgang ein.
struct EinladenBlatt: View {
    let modell: ReiseModell
    @State var alsBeobachter: Bool
    @State private var suche = ""
    /// gewählte E-Mail-Adressen in Reihenfolge des Antippens, mit uid (leer = nur Adresse)
    @State private var gewaehlt: [(mail: String, uid: String)] = []
    @State private var laeuft = false
    @State private var meldung: String?
    @State private var erfolg = 0
    @State private var freundeModell = FreundeModell.shared
    @Environment(\.dismiss) private var schliessen

    private var rollen: ReiseRollen { modell.rollen }
    private var darfMitreisende: Bool { rollen.darfVerwalten(modell.ich) }
    private var gewaehltMails: Set<String> { Set(gewaehlt.map(\.mail)) }
    /// nachgetragene Reise: „Wer war dabei?“ ohne Umschalter, die Personen bekommen die Frage „Warst du dabei?“ (Web `INVP.nach`)
    private var nachgetragen: Bool { modell.reise?.roh["nach"]?.istWahr == true }
    private func name(_ u: String, _ mail: String) -> String { let n = ProfilLader.shared.name(u); return u.isEmpty || n.isEmpty ? mail : n }

    var body: some View {
        let treffer = rollen.einladenTreffer(freundeModell.kreis, suche: suche, ohne: gewaehltMails) { ProfilLader.shared.name($0) }
        let adresse = rollen.einladenAdresse(suche, kreis: freundeModell.kreis, meineMail: AngemeldetesKonto.mail)
        let alle = rollen.einladbareFreunde(freundeModell.kreis)
        VStack(spacing: 0) {
            BereichKopf(titel: nachgetragen ? "Wer war dabei?" : "Einladen")
            List {
                Section {
                    if !nachgetragen {
                    Picker("Einladen als", selection: $alsBeobachter) {
                        Text("Mitreisende").tag(false)
                        Text("Beobachter").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .disabled(!darfMitreisende)
                    .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 6, trailing: 16))
                    if !darfMitreisende {
                        Label("Mitreisende können nur Admins einladen.", systemImage: "lock")
                            .font(.footnote).foregroundStyle(Farbe.leise)
                            .listRowInsets(EdgeInsets(top: 0, leading: 20, bottom: 6, trailing: 16))
                    }
                    }
                    Suchfeld(prompt: "Name oder E-Mail-Adresse", text: $suche)
                        .keyboardType(.emailAddress)
                        .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                }
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                if !gewaehlt.isEmpty {
                    Section {
                        ForEach(gewaehlt, id: \.mail) { g in zeile(mail: g.mail, uid: g.uid, unter: g.uid.isEmpty ? "Noch nicht in deinen Freunden" : nil) }
                    } header: {
                        HStack { Text("Ausgewählt"); Spacer(); Text("\(gewaehlt.count)").monospacedDigit() }
                    }
                }
                if let a = adresse, !gewaehltMails.contains(a.mail) {
                    Section("E-Mail-Adresse") {
                        if let grund = a.gesperrt {
                            HStack(spacing: 12) {
                                mailKreis
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(a.mail).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text).lineLimit(1)
                                    Text(grund).font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                                }
                            }
                            .opacity(0.6)
                        } else {
                            zeile(mail: a.mail, uid: "", unter: "Noch nicht in deinen Freunden")
                        }
                    }
                }
                if !treffer.isEmpty {
                    Section {
                        ForEach(treffer, id: \.mail) { f in zeile(mail: f.mail, uid: f.uid, unter: nil) }
                    } header: {
                        HStack { Text("Freunde"); Spacer(); if !suche.isEmpty { Text("\(treffer.count) Treffer") } }
                    } footer: {
                        Text(hinweis)
                    }
                } else {
                    Section {
                    } footer: {
                        Text((!suche.isEmpty && adresse == nil ? "Kein Freund passt zu dieser Eingabe. Du kannst auch eine E-Mail-Adresse eintippen.\n\n"
                              : suche.isEmpty && alle.isEmpty ? (freundeModell.kreis.freunde.isEmpty ? "Noch keine Freunde. Tippe oben eine E-Mail-Adresse ein.\n\n" : "Alle deine Freunde sind schon dabei oder eingeladen. Tippe oben eine E-Mail-Adresse ein.\n\n") : "") + hinweis)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollDismissesKeyboard(.interactively)
        }
        .hauptAktionUnten {
            VStack(spacing: 6) {
                Text(gewaehlt.isEmpty ? " " : "\(gewaehlt.count == 1 ? "1 Person" : "\(gewaehlt.count) Personen")" + (nachgetragen ? "" : " als \(alsBeobachter ? "Beobachter" : "Mitreisende")"))
                    .font(.footnote).foregroundStyle(Farbe.leise)
                HauptAktion(titel: nachgetragen ? "Fragen senden" : "Einladung senden") { senden() }
                    .disabled(gewaehlt.isEmpty || laeuft)
                    .opacity(gewaehlt.isEmpty ? 0.5 : 1)
            }
        }
        .bereich(nurHoch: true)
        .onAppear { if nachgetragen { alsBeobachter = false } else if !darfMitreisende { alsBeobachter = true } }
        .alert(meldung ?? "", isPresented: Binding(get: { meldung != nil }, set: { if !$0 { meldung = nil } })) {
            Button("OK", role: .cancel) {}
        }
        .sensoryFeedback(.success, trigger: erfolg)
    }

    private let hinweis = "Wer schon dabei oder eingeladen ist, erscheint hier nicht. Es wird keine E-Mail verschickt: Die Einladung erscheint in der App bei den Mitteilungen und oben im Profil."

    private var mailKreis: some View {
        Image(systemName: "envelope").font(.system(size: 16, weight: .light)).foregroundStyle(Farbe.leise)
            .frame(width: 40, height: 40).background(Color(.tertiarySystemFill), in: Circle())
    }

    private func zeile(mail: String, uid: String, unter: String?) -> some View {
        let an = gewaehltMails.contains(mail)
        return Button { umschalten(mail, uid) } label: {
            HStack(spacing: 12) {
                if uid.isEmpty { mailKreis } else { ProfilBild(uid: uid, groesse: 40) }
                VStack(alignment: .leading, spacing: 1) {
                    Text(name(uid, mail)).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text).lineLimit(1)
                    if let unter { Text(unter).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(1) }
                }
                Spacer()
                ZStack {
                    if an { Image(systemName: "checkmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(Farbe.aufAkzent) }
                }
                .frame(width: 26, height: 26)
                .akzentWahl(an, sonst: .clear, in: Circle())
                .overlay { if !an { Circle().strokeBorder(Farbe.leise.opacity(0.7), lineWidth: 1.25) } }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(an ? .isSelected : [])
    }

    private func umschalten(_ mail: String, _ uid: String) {
        withAnimation(.smooth(duration: 0.25)) {
            if let i = gewaehlt.firstIndex(where: { $0.mail == mail }) { gewaehlt.remove(at: i) }
            else {
                gewaehlt.append((mail, uid))
                if uid.isEmpty, ReiseRollen.normal(suche) == mail { suche = "" }
            }
        }
    }

    private func senden() {
        guard let id = modell.reise?.id, !gewaehlt.isEmpty else { return }
        laeuft = true
        let mails = gewaehlt.map(\.mail), beob = alsBeobachter
        Task {
            defer { laeuft = false }
            do {
                try await PersonenVerwalten.einladen(reise: id, mails: mails, alsBeobachter: beob)
                erfolg += 1
                schliessen()
            } catch {
                meldung = PersonenVerwalten.meldung(error, "Einladen")
            }
        }
    }
}
