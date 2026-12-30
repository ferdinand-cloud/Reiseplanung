import Foundation
import Observation
import FirebaseAuth

/// Anmeldung mit E-Mail und Passwort – dieselben Konten wie in der Web-App.
@Observable
final class KontoModell {
    private(set) var uid: String?
    private(set) var email: String?
    private(set) var laedt = true
    var fehler: String?
    var arbeitet = false
    /// Fotos-Thread (docs/funktionen/01 Nr. 1–2): E-Mail bestätigt? Unbestätigt → „E-Mail bestätigen“ statt App (wie authApply).
    var bestaetigt = true
    /// Konto wird gerade erstellt (acct.suBusy): erst Benutzername belegen, dann erst „E-Mail bestätigen“ zeigen
    var erstelltGerade = false
    /// Hinweis auf „E-Mail bestätigen“ (acct.vmsg)
    var bestaetigenMeldung: String?

    @ObservationIgnored private var horcher: AuthStateDidChangeListenerHandle?

    func beobachten() {
        guard FirebaseStart.bereit, horcher == nil else { laedt = false; return }
        horcher = Auth.auth().addStateDidChangeListener { [weak self] _, nutzer in
            MainActor.assumeIsolated {
                // abgemeldet: Chat-Horcher beenden und leeren – sie sterben sonst mit einem Fehler, und nach dem Anmelden mit
                // demselben Konto kam keine Nachricht mehr an (Nachtprüfung 25.12.2026)
                if nutzer == nil && FirebaseStart.an { ChatModell.shared.stoppen() }
                self?.uid = nutzer?.uid
                self?.email = nutzer?.email
                self?.bestaetigt = nutzer?.isEmailVerified ?? true
                self?.laedt = false
            }
        }
    }

    func anmelden(email: String, passwort: String) async {
        fehler = nil
        arbeitet = true
        defer { arbeitet = false }
        do {
            _ = try await Auth.auth().signIn(withEmail: email.trimmingCharacters(in: .whitespaces), password: passwort)
        } catch {
            fehler = Self.text(fuer: error)
        }
    }

    func abmelden() {
        guard !Beispielschutz.an else { return }   // Beispielreise (Rundgang): das echte Konto bleibt angemeldet
        MitteilungenModell.shared.stoppen()
        // erst die Push-Kennung dieses Geräts entfernen (braucht noch die Anmeldung), dann abmelden (Profil/PushGeraet.swift)
        PushGeraet.shared.abmelden {
            PushAufraeumen.abgemeldet()   // Zahl am Symbol und Mitteilungen des alten Kontos weg
            try? Auth.auth().signOut()
        }
    }

    /// Verständliche deutsche Meldungen statt Firebase-Codes
    static func text(fuer fehler: Error) -> String {
        let code = AuthErrorCode(rawValue: (fehler as NSError).code)
        switch code {
        case .wrongPassword, .invalidCredential, .userNotFound, .invalidEmail:
            return "E-Mail oder Passwort stimmt nicht."
        case .tooManyRequests:
            return "Zu viele Versuche. Bitte kurz warten."
        case .networkError:
            return "Keine Verbindung. Bitte Netz prüfen."
        case .userDisabled:
            return "Dieses Konto ist gesperrt."
        default:
            return "Anmelden hat nicht geklappt."
        }
    }
}
