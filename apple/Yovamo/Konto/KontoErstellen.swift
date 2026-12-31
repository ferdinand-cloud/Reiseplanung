import SwiftUI
import FirebaseAuth
import FirebaseFirestore
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (docs/funktionen/01 Nr. 1–2, Abschnitte 1.3–1.5).
// Konto erstellen, Passwort vergessen und „E-Mail bestätigen“ wie die Web-App (09-profil.js openSignup/suCreate,
// fgOpen/fgSend, renderGate; 04-konto-freunde.js mailFn/sendVerify/sendReset/nameClaim).
// Mails: gestaltete Mail über die Functions mailBestaetigen/mailPasswort (Callable-Protokoll per HTTPS wie KontoLoeschenDienst);
// sind sie nicht erreichbar, nimmt die App wie die Web-App die Firebase-Mail. Nur „zu viele“ wird nicht umgangen.

enum MailDienst {
    static let basis = "https://europe-west1-reiseplan-849ef.cloudfunctions.net/"
    /// Ziel der Links in der Mail = Web-App (wie appURL); bis Universal Links stehen, öffnet der Link dort
    static let appAdresse = "https://ferdinand-cloud.github.io/Reiseplanung/"

    struct ZuViele: Error {}

    private static func aufrufen(_ name: String, daten: [String: Any], token: String?) async throws {
        var a = URLRequest(url: URL(string: basis + name)!, timeoutInterval: 15)
        a.httpMethod = "POST"
        a.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token { a.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        a.httpBody = try JSONSerialization.data(withJSONObject: ["data": daten])
        let (d, antwort) = try await URLSession.shared.data(for: a)
        let j = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any]
        if (antwort as? HTTPURLResponse)?.statusCode == 200, j?["result"] != nil { return }
        let f = j?["error"] as? [String: Any]
        if (f?["status"] as? String) == "RESOURCE_EXHAUSTED" { throw ZuViele() }
        throw URLError(.badServerResponse)
    }

    /// Bestätigungs-Mail an die angemeldete Person (sendVerify)
    static func bestaetigungSenden() async throws {
        guard let u = Auth.auth().currentUser else { return }
        do {
            let t = try await u.getIDToken()
            try await aufrufen("mailBestaetigen", daten: ["url": appAdresse], token: t)
        } catch is ZuViele {
            throw ZuViele()
        } catch {
            try await u.sendEmailVerification()
        }
    }

    /// Link zum neuen Passwort (sendReset)
    static func passwortLink(an mail: String) async throws {
        do {
            try await aufrufen("mailPasswort", daten: ["email": mail, "url": appAdresse], token: nil)
        } catch is ZuViele {
            throw ZuViele()
        } catch {
            try await Auth.auth().sendPasswordReset(withEmail: mail)
        }
    }
}

extension KontoModell {
    /// Deutsche Texte wie acctErr der Web-App
    static func kontoText(_ e: Error) -> String {
        if e is MailDienst.ZuViele { return "Zu viele Versuche. Bitte kurz warten." }
        switch AuthErrorCode(rawValue: (e as NSError).code) {
        case .emailAlreadyInUse: return "Für diese E-Mail gibt es schon ein Konto – melde dich an."
        case .weakPassword: return "Das Passwort ist zu schwach (mindestens 8 Zeichen)."
        case .invalidEmail: return "Die E-Mail-Adresse ist ungültig."
        case .networkError: return "Keine Verbindung. Versuch es gleich noch einmal."
        case .tooManyRequests: return "Zu viele Versuche. Bitte kurz warten."
        default: return text(fuer: e)
        }
    }

    /// suCreate: erst das Konto, sofort danach den Benutzernamen belegen. Ist er vergeben, wird das neue Konto wieder gelöscht.
    /// Liefert einen Fehlertext und ob er den Benutzernamen betrifft.
    func erstellen(email: String, name: String, passwort: String) async -> (text: String, name: Bool)? {
        if Beispielschutz.an { return (Beispielschutz.text, false) }
        erstelltGerade = true
        defer { erstelltGerade = false }
        let u: User
        do {
            u = try await Auth.auth().createUser(withEmail: email, password: passwort).user
        } catch {
            return (Self.kontoText(error), false)
        }
        if let f = await BenutzernameSeite.belegen(uid: u.uid, name: name, alt: nil) {
            try? await u.delete()
            return (f == "taken"
                ? "Der Benutzername @\(name) ist schon vergeben. Bitte wähle einen anderen."
                : "Benutzername konnte nicht gespeichert werden. Bitte versuche es noch einmal.", true)
        }
        // Zustimmung (Häkchen) festhalten
        try? await Firestore.firestore().collection("profiles").document(u.uid)
            .setData(["tos": Recht.version, "tosAt": Int64(Date().timeIntervalSince1970 * 1000)], merge: true)
        do { try await MailDienst.bestaetigungSenden() } catch {
            bestaetigenMeldung = "Bestätigungs-E-Mail konnte nicht gesendet werden: " + Self.kontoText(error)
        }
        bestaetigt = u.isEmailVerified
        return nil
    }

    /// verifyCheck: Konto neu laden; bestätigt → Anmelde-Schlüssel erneuern (sonst sperren die Regeln) und hinein
    func bestaetigungPruefen(vonHand: Bool) async {
        guard FirebaseStart.an, let u = Auth.auth().currentUser else { return }
        do {
            try await u.reload()
            if Auth.auth().currentUser?.isEmailVerified == true {
                _ = try? await Auth.auth().currentUser?.getIDToken(forcingRefresh: true)
                bestaetigenMeldung = nil
                bestaetigt = true
            } else if vonHand {
                bestaetigenMeldung = "Noch nicht bestätigt. Tippe zuerst auf den Link in der E-Mail."
            }
        } catch {
            if vonHand { bestaetigenMeldung = Self.kontoText(error) }
        }
    }
}

// MARK: - Konto erstellen (Bereich von unten, 1.4)

struct KontoErstellenBereich: View {
    var email: String
    @Environment(KontoModell.self) private var konto
    @Environment(\.dismiss) private var schliessen
    @State private var mail = ""
    @State private var name = ""
    @State private var pw1 = ""
    @State private var pw2 = ""
    @State private var zeigen = false
    @State private var zugestimmt = false
    @State private var fehler: String?
    @State private var arbeitet = false
    @FocusState private var feld: Feld?

    enum Feld { case mail, name, pw1, pw2 }

    /// Text mit Links auf recht/ (öffnen in Safari)
    static let zustimmung: AttributedString = (try? AttributedString(markdown:
        "Ich stimme den [Nutzungsbedingungen](\(Recht.nutzungsbedingungen.absoluteString)) zu (keine Beleidigungen, Belästigung oder anstößigen Inhalte) und habe die [Datenschutzerklärung](\(Recht.datenschutz.absoluteString)) gelesen."))
        ?? AttributedString("Ich stimme den Nutzungsbedingungen zu (keine Beleidigungen, Belästigung oder anstößigen Inhalte) und habe die Datenschutzerklärung gelesen.")

    private var falsch: Bool { KontoRegeln.passwoerterFalsch(pw1, pw2, endgueltig: false) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(spacing: 0) {
                        zeile("envelope") {
                            TextField("E-Mail", text: $mail)
                                .textContentType(.username).keyboardType(.emailAddress)
                                .textInputAutocapitalization(.never).autocorrectionDisabled()
                                .focused($feld, equals: .mail).submitLabel(.next).onSubmit { feld = .name }
                        }
                        Divider().padding(.leading, 46)
                        zeile("at") {
                            TextField("Benutzername", text: $name)
                                .textContentType(.nickname).textInputAutocapitalization(.never).autocorrectionDisabled()
                                .focused($feld, equals: .name).submitLabel(.next).onSubmit { feld = .pw1 }
                            if KontoRegeln.benutzernameGueltig(name) {
                                Image(systemName: "checkmark").font(.footnote.weight(.semibold)).foregroundStyle(Farbe.akzent)
                                    .accessibilityLabel("Benutzername passt")
                            }
                        }
                        Divider().padding(.leading, 46)
                        zeile("lock") {
                            passwortFeld("Passwort", text: $pw1).focused($feld, equals: .pw1).submitLabel(.next).onSubmit { feld = .pw2 }
                            Button { zeigen.toggle() } label: {
                                Image(systemName: zeigen ? "eye.slash" : "eye").foregroundStyle(Farbe.leise)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(zeigen ? "Passwörter verbergen" : "Passwörter zeigen")
                        }
                        Divider().padding(.leading, 46)
                        zeile("lock") {
                            passwortFeld("Passwort bestätigen", text: $pw2).focused($feld, equals: .pw2).submitLabel(.go).onSubmit(absenden)
                        }
                    }
                    .background(Farbe.feld, in: RoundedRectangle(cornerRadius: 18))
                    .disabled(arbeitet)

                    Group {
                        if let fehler { Text(fehler).foregroundStyle(Farbe.loeschen) }
                        else if falsch { Text("Die Passwörter stimmen nicht überein.").foregroundStyle(Farbe.loeschen) }
                        else { Text("Benutzername: 3–20 Zeichen aus a–z, 0–9 und . _ -\nPasswort: mindestens 8 Zeichen").foregroundStyle(Farbe.leise) }
                    }
                    .font(.footnote)
                    .padding(.horizontal, 6)

                    HStack(alignment: .top, spacing: 10) {
                        Button { zugestimmt.toggle() } label: {
                            Image(systemName: zugestimmt ? "checkmark.square.fill" : "square")
                                .font(.title3).foregroundStyle(zugestimmt ? Farbe.akzent : Farbe.leise)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Nutzungsbedingungen zustimmen")
                        .accessibilityAddTraits(zugestimmt ? .isSelected : [])
                        Text(Self.zustimmung)
                            .font(.footnote).foregroundStyle(Farbe.text).multilineTextAlignment(.leading)
                            .tint(Farbe.akzent)
                    }
                    .padding(.horizontal, 6)
                }
                .padding(20)
            }
            .scrollGrundAus()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Konto erstellen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text).disabled(arbeitet)
                }
            }
            .hauptAktionUnten {   // weicher Grund: Text liegt nie auf Text (große Schrift)
                VStack(spacing: 8) {
                    HauptAktion(titel: arbeitet ? "Wird erstellt …" : "Konto erstellen", aktion: absenden)
                        .disabled(arbeitet)   // wie Web: immer blau, Prüfung beim Absenden mit Hinweis am Feld
                    Text("Danach bestätigst du deine E-Mail über einen Link.")
                        .font(.caption).foregroundStyle(Farbe.leise).multilineTextAlignment(.center)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
            }
        }
        .interactiveDismissDisabled(arbeitet)
        .presentationDetents([.large])
        .blattGrund()
        .presentationDragIndicator(.visible)
        .onAppear { if mail.isEmpty { mail = email } }   // kein Fokus von selbst (Ferdinand 10.12.)
    }

    private func zeile<Inhalt: View>(_ symbol: String, @ViewBuilder _ inhalt: () -> Inhalt) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 15)).foregroundStyle(Farbe.leise).frame(width: 22)
            inhalt()
        }
        .font(.system(size: 15.5))
        .padding(.horizontal, 12)
        .frame(minHeight: 50)
    }

    @ViewBuilder private func passwortFeld(_ titel: String, text: Binding<String>) -> some View {
        if zeigen { TextField(titel, text: text).textContentType(.newPassword).textInputAutocapitalization(.never).autocorrectionDisabled() }
        else { SecureField(titel, text: text).textContentType(.newPassword) }
    }

    private func absenden() {
        fehler = nil
        guard KontoRegeln.emailGueltig(mail) else { fehler = "Die E-Mail-Adresse ist ungültig."; feld = .mail; return }
        guard KontoRegeln.benutzernameGueltig(name) else { fehler = "3–20 Zeichen: Buchstaben, Zahlen, Punkt, Minus oder Unterstrich."; feld = .name; return }
        guard pw1.count >= 8 else { fehler = "Das Passwort ist zu kurz (mindestens 8 Zeichen)."; feld = .pw1; return }
        guard !KontoRegeln.passwoerterFalsch(pw1, pw2, endgueltig: true), !pw2.isEmpty else { fehler = "Die Passwörter stimmen nicht überein."; feld = .pw2; return }
        guard zugestimmt else { fehler = "Bitte stimme den Nutzungsbedingungen zu."; return }
        feld = nil
        arbeitet = true
        let m = mail.trimmingCharacters(in: .whitespaces), n = KontoRegeln.benutzername(name)
        Task {
            let f = await konto.erstellen(email: m, name: n, passwort: pw1)
            arbeitet = false
            if let f { fehler = f.text; if f.name { feld = .name } } else { schliessen() }
        }
    }
}

// MARK: - Passwort vergessen (Bereich von unten, 1.3)

struct PasswortVergessenBereich: View {
    var email: String
    var zurAnmeldung: (String) -> Void
    @Environment(\.dismiss) private var schliessen
    @AppStorage("rp-fgsent") private var gespeichert = ""
    @State private var mail = ""
    @State private var gesendet = false
    @State private var arbeitet = false
    @State private var fehler: String?
    @State private var sperreBis: Double?
    @FocusState private var fokus: Bool

    private var sendungen: MailSendungen {
        let z = (try? JSONDecoder().decode([String: [Double]].self, from: Data(gespeichert.utf8))) ?? [:]
        return MailSendungen(zeiten: z)
    }

    private static func jetzt() -> Double { Date().timeIntervalSince1970 * 1000 }

    var body: some View {
        NavigationStack {
            ScrollView {
                if gesendet { gesendetAnsicht } else { formular }
            }
            .scrollGrundAus()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle(gesendet ? "" : "Passwort zurücksetzen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text).disabled(arbeitet)
                }
            }
            .safeAreaInset(edge: .bottom) { fuss.padding(.horizontal, 20).padding(.bottom, 8) }
        }
        .interactiveDismissDisabled(arbeitet)
        .presentationDetents([.medium, .large])
        .blattGrund()
        .presentationDragIndicator(.visible)
        .onAppear {
            mail = email
            // Schon in der letzten Minute an diese Adresse geschickt: gleich die Bestätigung (kein zweiter Versand aus Versehen)
            let s = sendungen.zustand(mail, jetzt: Self.jetzt())
            if !mail.isEmpty, s.anzahl > 0, s.ab > Self.jetzt() { gesendet = true }
            else if mail.isEmpty { fokus = true }
        }
    }

    private var formular: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Wir schicken dir einen Link, mit dem du ein neues Passwort festlegst.")
                .font(.subheadline).foregroundStyle(Farbe.leise)
                .multilineTextAlignment(.center).frame(maxWidth: .infinity)   // wie Web (#pwPop mittig)
            HStack(spacing: 12) {
                Image(systemName: "envelope").foregroundStyle(Farbe.leise)
                TextField("E-Mail", text: $mail)
                    .textContentType(.username).keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .focused($fokus).submitLabel(.send).onSubmit { senden() }
            }
            .modifier(Kapselfeld())
            .disabled(arbeitet)
            if let fehler { Text(fehler).font(.footnote).foregroundStyle(Farbe.loeschen).padding(.horizontal, 6) }
        }
        .padding(20)
    }

    private var gesendetAnsicht: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let s = sendungen.zustand(mail, jetzt: Self.jetzt(), sperreBis: sperreBis)
            let zusatz = s.anzahl > 1 ? " · \(s.anzahl). Mail" : ""
            VStack(spacing: 12) {
                Image(systemName: "checkmark.circle")
                    .font(.system(size: 46, weight: .light)).foregroundStyle(Farbe.akzent)
                    .symbolEffect(.bounce, value: s.anzahl)
                Text("Mail ist unterwegs").font(.title3.weight(.semibold)).foregroundStyle(Farbe.text)
                Text("an \(Text(mail).bold())\(zusatz)")
                    .font(.subheadline).foregroundStyle(Farbe.leise)
                VStack(alignment: .leading, spacing: 14) {
                    hinweis("tray", "Nichts da?", "Schau auch im Spam-Ordner nach und prüfe die Adresse. Absender: Yovamo")
                    if s.grenze {
                        hinweis("clock", "Erst einmal genug Mails", "Neue Mail wieder ab \(Self.uhr(s.ab)) möglich. Nimm den Link aus der neuesten Mail.")
                    } else {
                        hinweis("link", "Nur der neueste Link gilt", "Sendest du erneut, sind ältere Links ungültig.")
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Farbe.feld, in: RoundedRectangle(cornerRadius: 18))
                if let fehler { Text(fehler).font(.footnote).foregroundStyle(Farbe.loeschen) }
            }
            .padding(20)
        }
    }

    @ViewBuilder private var fuss: some View {
        if gesendet {
            VStack(spacing: 6) {
                HauptAktion(titel: "Zur Anmeldung") { zurAnmeldung(mail); schliessen() }
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    let t = sendungen.knopfText(mail, jetzt: Self.jetzt(), sperreBis: sperreBis, uhr: Self.uhr)
                    Button(arbeitet ? "Sende …" : t) { senden() }
                        .font(.subheadline)
                        .disabled(arbeitet || t != "Erneut senden")
                }
            }
        } else {
            HauptAktion(titel: arbeitet ? "Sende …" : "Link senden") { senden() }.disabled(arbeitet)
        }
    }

    private func hinweis(_ symbol: String, _ titel: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol).foregroundStyle(Farbe.leise).frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(titel).font(.subheadline.weight(.semibold)).foregroundStyle(Farbe.text)
                Text(text).font(.footnote).foregroundStyle(Farbe.leise)
            }
        }
    }

    private static func uhr(_ ms: Double) -> String {
        Date(timeIntervalSince1970: ms / 1000).formatted(date: .omitted, time: .shortened)
    }

    private func senden() {
        guard !arbeitet else { return }
        let m = mail.trimmingCharacters(in: .whitespaces)
        mail = m
        guard KontoRegeln.emailGueltig(m) else {
            fehler = m.isEmpty ? "Bitte gib deine E-Mail ein." : "Die E-Mail-Adresse ist ungültig."
            gesendet = false
            fokus = true
            return
        }
        let s = sendungen.zustand(m, jetzt: Self.jetzt(), sperreBis: sperreBis)
        if s.anzahl > 0, s.ab > Self.jetzt() { gesendet = true; return }
        fokus = false
        fehler = nil
        arbeitet = true
        Task {
            do {
                try await MailDienst.passwortLink(an: m)
                var neu = sendungen
                neu.gesendet(m, jetzt: Self.jetzt())
                if let d = try? JSONEncoder().encode(neu.zeiten) { gespeichert = String(decoding: d, as: UTF8.self) }
                gesendet = true
            } catch is MailDienst.ZuViele {
                sperreBis = Self.jetzt() + MailSendungen.stunde
                gesendet = true
            } catch {
                fehler = KontoModell.kontoText(error)
            }
            arbeitet = false
        }
    }
}

// MARK: - E-Mail bestätigen (1.5)

struct EmailBestaetigenAnsicht: View {
    @Environment(KontoModell.self) private var konto
    @Environment(\.scenePhase) private var phase
    @State private var arbeitet = false
    @State private var sendet = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Image(systemName: "envelope.badge")
                    .font(.system(size: 44, weight: .light)).foregroundStyle(Farbe.akzent)
                    .padding(.top, 72)
                Text("E-Mail bestätigen").font(.title2.weight(.semibold)).foregroundStyle(Farbe.text)
                Text("Wir haben dir einen Bestätigungslink an \(Text(konto.email ?? "deine E-Mail").bold()) geschickt. Tippe in der Mail auf den Link, dann geht es hier weiter.")
                    .font(.subheadline).foregroundStyle(Farbe.text).multilineTextAlignment(.center)
                Text("Nichts da? Schau auch im Spam-Ordner nach. Absender: Yovamo")
                    .font(.footnote).foregroundStyle(Farbe.leise).multilineTextAlignment(.center)
                if let m = konto.bestaetigenMeldung {
                    Text(m).font(.footnote).foregroundStyle(Farbe.loeschen).multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, 28)
        }
        .scrollGrundAus()
        .background(Farbe.grund.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                HauptAktion(titel: arbeitet ? "Prüfe …" : "Ich habe bestätigt") {
                    arbeitet = true
                    Task { await konto.bestaetigungPruefen(vonHand: true); arbeitet = false }
                }
                .disabled(arbeitet)
                Button(sendet ? "Sende …" : "E-Mail erneut senden") {
                    sendet = true
                    Task {
                        do {
                            try await MailDienst.bestaetigungSenden()
                            konto.bestaetigenMeldung = nil
                        } catch is MailDienst.ZuViele {
                            konto.bestaetigenMeldung = "Gerade erst gesendet – bitte ein paar Minuten warten."
                        } catch {
                            konto.bestaetigenMeldung = KontoModell.kontoText(error)
                        }
                        sendet = false
                    }
                }
                .font(.subheadline)
                .disabled(sendet)
                Button("Abmelden") { konto.abmelden() }
                    .font(.subheadline)
                    .foregroundStyle(Farbe.leise)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 8)
        }
        // wie verifyTimer: alle 5 s nachsehen, solange die App vorne ist
        .task(id: phase) {
            guard phase == .active else { return }
            while !Task.isCancelled {
                await konto.bestaetigungPruefen(vonHand: false)
                try? await Task.sleep(for: .seconds(5))
            }
        }
    }
}
