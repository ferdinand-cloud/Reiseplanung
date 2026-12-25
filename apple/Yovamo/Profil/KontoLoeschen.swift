import SwiftUI
import FirebaseAuth

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“.
// Konto löschen (App Store 5.1.1 v; docs/STORE.md). Ferdinand 13.12.2026: „Auf dem Server (Function)“.
// Ablauf wie die Web-App (acdelOpen/acctDelete in 09-profil.js): Bereich von unten, Text was bleibt und was weg ist,
// Passwort zur Bestätigung → erneut anmelden (frische Anmeldung) → Function kontoLoeschen (Callable-Protokoll per HTTPS,
// wie mailFn in 04-konto-freunde.js) → abmelden. Der Server räumt ab (functions/lib/konto-loeschen.js).

enum KontoLoeschenDienst {
    /// Region der Functions = Ort der Firestore-Datenbank (wie MAILFN in der Web-App)
    static let adresse = URL(string: "https://europe-west1-reiseplan-849ef.cloudfunctions.net/kontoLoeschen")!

    enum Fehler: LocalizedError {
        case passwort, zuViele, offline, server(String)
        var errorDescription: String? {
            switch self {
            case .passwort: "Das Passwort stimmt nicht."
            case .zuViele: "Zu viele Versuche – bitte später erneut."
            case .offline: "Zum Löschen bitte online gehen."
            case let .server(t): "Löschen fehlgeschlagen: \(t). Bitte erneut versuchen."
            }
        }
    }

    static func loeschen(passwort: String) async throws {
        try Beispielschutz.pruefen()
        guard let u = Auth.auth().currentUser, let mail = u.email else { throw Fehler.server("nicht angemeldet") }
        do {
            _ = try await u.reauthenticate(with: EmailAuthProvider.credential(withEmail: mail, password: passwort))
        } catch {
            let c = (error as NSError).code
            if [AuthErrorCode.wrongPassword, .invalidCredential, .userMismatch].map(\.rawValue).contains(c) { throw Fehler.passwort }
            if c == AuthErrorCode.tooManyRequests.rawValue { throw Fehler.zuViele }
            if c == AuthErrorCode.networkError.rawValue { throw Fehler.offline }
            throw Fehler.server(error.localizedDescription)
        }
        let token = try await u.getIDToken(forcingRefresh: true)
        var anfrage = URLRequest(url: adresse, timeoutInterval: 130)
        anfrage.httpMethod = "POST"
        anfrage.setValue("application/json", forHTTPHeaderField: "Content-Type")
        anfrage.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        anfrage.httpBody = try JSONSerialization.data(withJSONObject: ["data": ["bestaetigt": true]])
        let (daten, antwort): (Data, URLResponse)
        do { (daten, antwort) = try await URLSession.shared.data(for: anfrage) } catch { throw Fehler.offline }
        let j = (try? JSONSerialization.jsonObject(with: daten)) as? [String: Any]
        if (antwort as? HTTPURLResponse)?.statusCode == 200, j?["result"] != nil { return }
        let f = j?["error"] as? [String: Any]
        throw Fehler.server((f?["message"] as? String) ?? "HTTP \((antwort as? HTTPURLResponse)?.statusCode ?? 0)")
    }
}

/// Bereich von unten: Titel mittig, × rechts, Hauptaktion unten volle Breite, gedämpft rot (Designsprache)
struct KontoLoeschenBereich: View {
    var fertig: () -> Void
    @Environment(\.dismiss) private var schliessen
    @State private var passwort = ""
    @State private var meldung: String?
    @State private var arbeitet = false
    @FocusState private var feld: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Dein Konto, dein Benutzername, dein Profilbild und deine Freundesliste werden gelöscht. Kommentare, Empfehlungen, Fotos und Chat-Nachrichten bleiben für andere sichtbar – als „Gelöschter Nutzer“.")
                    Text("Gemeinsame Reisen gehen an deine Mitreisenden über, Reisen nur für dich werden gelöscht. Das lässt sich nicht rückgängig machen.")
                    SecureField("Passwort zur Bestätigung", text: $passwort)
                        .textContentType(.password)
                        .focused($feld)
                        .submitLabel(.done)
                        .padding(12)
                        .background(Farbe.feld, in: RoundedRectangle(cornerRadius: 12))
                        .disabled(arbeitet)
                    if let meldung {
                        Text(meldung).font(.footnote).foregroundStyle(.red.opacity(0.8))
                    }
                }
                .font(.subheadline)
                .padding(20)
            }
            .scrollGrundAus()
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Konto endgültig löschen?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text).disabled(arbeitet)
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button(role: .destructive) { Task { await loeschen() } } label: {
                    Text(arbeitet ? "Lösche …" : "Konto löschen")
                        .fontWeight(.semibold)
                        .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.glass)
                .tint(.red.opacity(0.75))
                .disabled(arbeitet || passwort.isEmpty)
                .padding(.horizontal, 20)
                .padding(.bottom, 8)
            }
        }
        .interactiveDismissDisabled(arbeitet)
        .presentationDetents([.medium, .large])
        .blattGrund()
        .onAppear { feld = true }
    }

    private func loeschen() async {
        guard !passwort.isEmpty, !arbeitet else { return }
        feld = false
        meldung = nil
        arbeitet = true
        Online.shared.gesperrt = Auth.auth().currentUser?.uid
        do {
            try await KontoLoeschenDienst.loeschen(passwort: passwort)
            arbeitet = false
            fertig()
        } catch {
            Online.shared.gesperrt = nil
            arbeitet = false
            meldung = error.localizedDescription
        }
    }
}
