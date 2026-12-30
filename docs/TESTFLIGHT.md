# iPhone-App in TestFlight (Yovamo, `apple/`)

Stand 23.12.2026: Apple Developer Program als Person (Ferdinand) ist **aktiv**. Die einmaligen Schritte unten gehen jetzt. Für die kostenlose App und TestFlight sind **keine Steuer- und Bankdaten** nötig (nur für kostenpflichtige Apps oder In-App-Käufe, Vereinbarung „Paid Apps“). Der DSA-Händlerstatus wird erst für den Store in der EU gebraucht, nicht für TestFlight. Später zieht das Konto auf eine Firma um (Entscheidung 21.12.2026); TestFlight geht vorher schon mit dem Personenkonto.

Erster Bau 23.12.2026: Version 0.1.0 (Build 1001) von main a1679a95 auf Ferdinands Mac per `xcodebuild archive` + `-exportArchive` mit dem ASC-Schlüssel hochgeladen („EXPORT SUCCEEDED“, 16:06 Uhr). Die GitHub-Action bekam an dem Tag keinen Mac (Kapazität, Lauf nach 15 min abgebrochen); der Mac ist der Ersatzweg. Warnungen „Upload Symbols Failed“ für absl/grpc/openssl_grpc (fehlende dSYMs der Firebase-Pakete) sind harmlos. Interne Testgruppe „Ich“ mit automatischer Verteilung angelegt. Nächste Builds brauchen eine höhere Build-Nummer (Mac: `CURRENT_PROJECT_VERSION=…`). Build 1001 ist verarbeitet und auf Ferdinands iPhone installiert (23.12.2026). Upload-Schlüssel auf dem Mac: `~/.appstoreconnect/private_keys/AuthKey_L4YMPTZS44.p8` (Standardort, den xcodebuild/altool selbst finden; nie ins Repo).

## Eckdaten

| Was | Wert |
|---|---|
| Bundle-ID | `com.yovamo.app` (auch in Firebase so registriert) |
| Version / Build | `MARKETING_VERSION` 0.1.0 in `apple/project.yml`; Build-Nummer setzt die Action (1000 + Laufnummer) |
| Mindest-iOS | 26.0; Upload nur mit Xcode 26 / iOS-26-SDK (Apple-Pflicht seit 28.04.2026) |
| Verschlüsselung (Export) | `ITSAppUsesNonExemptEncryption = NO` (nur HTTPS) → App Store Connect fragt nicht je Build nach |
| Datenschutz | `apple/Yovamo/App/PrivacyInfo.xcprivacy`; Angaben für App Store Connect in `docs/STORE.md` Abschnitt 4 |
| App Check | Release-Bau nutzt App Attest; Entitlement `appattest-environment = production` (`apple/Yovamo/App/Yovamo.entitlements`, nur im Release-Bau, damit Debug-Bauten aufs iPhone ohne Mitgliedschaft signieren). App Check wird noch nicht erzwungen (`docs/APP-CHECK.md`) |
| Push | über Apple direkt (APNs, ohne FirebaseMessaging), seit 24.12.2026: `aps-environment` production im Release-Bau, development im Debug-Bau (`YovamoDebug.entitlements`); Schlüssel siehe `docs/PUSH-IPHONE.md` |

## Einmalig (nur Ferdinand)

1. **Vereinbarungen:** https://developer.apple.com/account – oben keine offenen Hinweise „Vereinbarung annehmen“. Sonst annehmen.
2. **Bundle-ID registrieren:** developer.apple.com › Certificates, Identifiers & Profiles › Identifiers › + › App IDs › App ·
   Beschreibung „Yovamo“, Bundle ID **Explicit** `com.yovamo.app` · Capability **App Attest** und **App Groups** (`group.com.yovamo.app`) anhaken · Register.
   Ebenso `com.yovamo.app.widgets` (Widget und Live-Anzeige, seit 21.12.2026) mit **App Groups**, gleiche Gruppe.
   (Meldet Apple „nicht verfügbar“, ist die ID vergeben → im Thread melden, dann neue ID auch in Firebase.)
3. **App anlegen:** https://appstoreconnect.apple.com › Apps › + › Neue App · Plattform iOS · Name „Yovamo“
   (ist der Name im Store vergeben: z. B. „Yovamo – Reisen planen“, später änderbar) · Primäre Sprache Deutsch ·
   Bundle-ID `com.yovamo.app` · SKU `yovamo-ios` · Zugriff Vollzugriff.
4. **API-Schlüssel für die Action:** App Store Connect › Benutzer und Zugriff › Integrationen › App Store Connect API ›
   Team-Schlüssel › + · Name „GitHub TestFlight“ · Zugriff **Admin** (nötig, damit Xcode das Verteilungszertifikat selbst anlegen darf) ·
   Generieren. Notieren: **Key-ID** und oben **Issuer-ID**. **„API-Schlüssel laden“** (`AuthKey_XXXX.p8`, geht nur einmal).
5. **Team-ID:** developer.apple.com/account › Mitgliedschaftsdetails › Team-ID (10 Zeichen).
6. **Secrets in GitHub hinterlegen** (Terminal am Mac, Werte bleiben auf GitHub verschlüsselt, nie ins Repo):
   ```bash
   cd ~/Projekte/Reiseplanung
   gh secret set ASC_KEY_ID          # Key-ID eintippen, Enter
   gh secret set ASC_ISSUER_ID       # Issuer-ID
   gh secret set APPLE_TEAM_ID       # Team-ID
   gh secret set ASC_KEY_P8 < ~/Downloads/AuthKey_XXXX.p8
   gh secret set GOOGLE_SERVICE_INFO_PLIST < apple/Yovamo/App/GoogleService-Info.plist
   ```
   Danach die `.p8` sicher ablegen (z. B. Passwortverwaltung) und aus „Downloads“ löschen.
7. **TestFlight-Gruppe:** App Store Connect › Yovamo › TestFlight › Interne Tests › + · Gruppe „Ich“ · sich selbst hinzufügen,
   „Automatische Verteilung“ an. Auf dem iPhone die App **TestFlight** aus dem App Store laden (gleiche Apple-ID).

## Jeder neue Build

- GitHub › Actions › **TestFlight** › Run workflow (Stand `main`). Oder ein Thread stößt ihn an:
  `gh api -X POST repos/ferdinand-cloud/Reiseplanung/actions/workflows/testflight.yml/dispatches -f ref=main`
- Dauer ca. 20–30 min, danach verarbeitet Apple den Build 5–30 min. Interne Tester bekommen ihn ohne Apple-Prüfung.
- Builds laufen nach 90 Tagen ab.
- Ersatzweg ohne Action: am Mac `cd apple && xcodegen generate && open Yovamo.xcodeproj` › oben „Any iOS Device“ ›
  Product › Archive › Distribute App › **TestFlight & App Store** (Xcode zählt die Build-Nummer selbst hoch).

## Später

- Externe Tester (ohne App-Store-Connect-Zugang, bis 10 000): brauchen Beta-App-Prüfung, Testinformationen
  (Beschreibung, Feedback-E-Mail, Prüf-Konto) – Texte in `docs/STORE.md` Abschnitt 7.
- App Check: in Firebase › App Check die iOS-App für App Attest registrieren (Team-ID nötig), dann erst erzwingen.
