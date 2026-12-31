import Foundation

/// Abgemeldet oder Konto gewechselt: alle Live-Horcher beenden und die Daten des bisherigen Kontos aus dem Speicher nehmen.
///
/// Warum an EINER Stelle: Firestore beendet jeden Horcher beim Abmelden mit einem Fehler, danach meldet er sich nie wieder.
/// Die Modelle merken sich das Konto („läuft schon für diese Person“) und starteten beim Anmelden mit demselben Konto nicht neu:
/// Freunde, Stories, Mitteilungen, blockierte Personen, Ziele … blieben bis zum Neustart der App stehen (Analyse 31.12.2026).
/// Vorher räumte nur der Abmelde-Knopf im Profil einen Teil auf, nicht die übrigen Wege (Passwort geändert, Konto gesperrt, Bestätigen-Seite).
/// Neues Modell mit Horcher je Konto: hier eintragen (Test `KontoAufraeumenTests` sucht danach).
@MainActor
enum KontoAufraeumen {
    static func alles() {
        // immer die Modelle des echten Kontos, auch wenn gerade die Beispielreise offen ist
        Beispielschutz.$echtesKonto.withValue(true) {
            ChatModell.shared.stoppen()
            MitteilungenModell.shared.stoppen()
            FreundeModell.shared.stoppen()   // samt AboModell
            StoriesModell.shared.stoppen()
            EntdeckenModell.shared.stoppen()
            SpotModell.shared.stoppen()
            AnkuendigenModell.shared.stoppen()
            MarkierenModell.shared.stoppen()
            Sicherheit.shared.stoppen()
            ZieleModell.shared.stoppen()
            MitverfolgenAnfragen.shared.stoppen()
            // Ortung aus: sonst liefe sie nach dem Abmelden weiter
            FreundeStandort.shared.stoppen()
            MitreisendeStandort.shared.stoppen()
            if NavigationModell.shared.laeuft { NavigationModell.shared.beenden() }
            ProfilLader.shared.allesStoppen()
            Vorladen.zuruecksetzen()
        }
        geraetLeeren()
    }

    /// Persönliches, das nur auf dem Gerät liegt und nicht zum nächsten Konto gehört (Web `acctGeraetLeeren`, 31.12.2026):
    /// Suchverlauf der Karte, Chat-Entwürfe, Tavi-Chats, letzte Lage, „Gefällt mir“, E-Mail aus „Passwort vergessen“.
    /// Geräte-Einstellungen (Ton, Netz, Ansicht) und noch nicht hochgeladene Fotos bleiben.
    static let persoenlich = ["rp-sr-hist", "rp-chdr", "rp-last", "rp-likes", "rp-obsseen", "rp-fgsent", "reiseplan-ki-chats"]

    static func geraetLeeren(_ d: UserDefaults = .standard) {
        for k in persoenlich { d.removeObject(forKey: k) }
    }
}
