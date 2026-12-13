# App Check – Stand und Weg zum Erzwingen

App Check sorgt dafür, dass Firestore, Storage (und später Auth/Functions) nur Anfragen aus der echten Web-App bzw. iPhone-App annehmen.
Solange in der Firebase-Konsole **nicht „Erzwingen“** gewählt ist, zählt Firebase nur mit (Beobachten) – es wird niemand ausgesperrt.
**Erzwingen nur mit Ferdinands ausdrücklicher Freigabe.** Stand: 13.12.2026.

Quellen (offiziell): [Metriken beobachten](https://firebase.google.com/docs/app-check/monitor-metrics) ·
[Erzwingen](https://firebase.google.com/docs/app-check/enable-enforcement) ·
[Debug-Anbieter Apple](https://firebase.google.com/docs/app-check/ios/debug-provider) ·
[App Attest](https://firebase.google.com/docs/app-check/ios/app-attest-provider)

## Stand

| Teil | Stand |
| --- | --- |
| Web-App | **Läuft seit v1039 (10.12.2026)**: reCAPTCHA Enterprise, Schlüssel „Yovamo Web“ (öffentliche ID in `src/teile/04-konto-freunde.js`), nur auf `ferdinand-cloud.github.io`. Firestore und Storage schicken das Token selbst, eigene `fetch`-Aufrufe (Mail-Functions, Firestore-REST) über `acHdr()`. Test „App Check: nur auf der echten Adresse …“. |
| iPhone-App (`apple/`) | Noch **ohne** App Check. Vorschlag unten (Debug-Anbieter jetzt, App Attest mit bezahltem Apple-Konto). Umsetzung durch den Haupt-Thread „Native iPhone-App aufbauen“ (besitzt `project.yml` und `Yovamo/App/`). |
| Action „iPhone-App“ | Braucht **kein** Debug-Token: ohne `GoogleService-Info.plist` startet Firebase dort gar nicht (`FirebaseStart`). Erst wenn die Action echte Firebase-Aufrufe testet: Token als GitHub-Secret + Umgebungsvariable `AppCheckDebugToken` im Test-Schema. |
| Server (Functions, Actions mit Dienstkonto) | Nicht betroffen: Admin-SDK umgeht App Check. Push an Apple/Browser ebenso. |
| Klicktests (`?rptest`, localhost) | Nicht betroffen: App Check startet dort nicht, Firebase-Aufrufe sind in den Tests nachgebildet. |

## Wer nach dem Erzwingen ausgesperrt wäre

1. **Alte Web-App-Stände vor v1039** (ohne App-Check-Teil). Der Service Worker holt die neue Version beim nächsten Öffnen; in den Metriken als „Veralteter Client“ sichtbar.
2. **iPhone-App ohne App Check** – also jeder Bau vor der Swift-Änderung unten.
3. **iPhone-App im Simulator / per Xcode aufs iPhone** ohne eingetragenes Debug-Token.
4. **iPhone-App bei anderen Personen (TestFlight)** ohne App Attest – braucht das bezahlte Apple-Konto.
5. Web-App lokal am Mac (`localhost`) gegen das echte Firebase. Wird heute nicht genutzt; falls doch nötig: Debug-Anbieter für Web nachrüsten (Token nur im Browser-Speicher, nie im Repo).

## iPhone-App: Vorschlag für den Haupt-Thread

`project.yml` → Abhängigkeit ergänzen:

```yaml
      - package: Firebase
        product: FirebaseAppCheck
```

`Yovamo/App/FirebaseStart.swift` → Anbieter **vor** `FirebaseApp.configure()` setzen:

```swift
import FirebaseAppCheck
…
        guard Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil else { return }
        #if DEBUG
        // Simulator und Xcode-Bauten: Debug-Anbieter. Das Token steht beim Start in der Xcode-Konsole
        // („App Check debug token: …“) und wird in der Firebase-Konsole eingetragen. Nie ins Repo.
        AppCheck.setAppCheckProviderFactory(AppCheckDebugProviderFactory())
        #else
        // Ausgelieferte App (TestFlight/App Store): App Attest (iOS 26 hat es immer).
        AppCheck.setAppCheckProviderFactory(YovamoAppCheckFabrik())
        #endif
        FirebaseApp.configure()
```

```swift
final class YovamoAppCheckFabrik: NSObject, AppCheckProviderFactory {
    nonisolated func createProvider(with app: FirebaseApp) -> AppCheckProvider? { AppAttestProvider(app: app) }
}
```

Für App Attest später (mit bezahltem Konto): Fähigkeit **App Attest** in Xcode bzw. Entitlement
`com.apple.developer.devicecheck.appattest-environment = production` (laut Firebase-Doku nimmt App Check keine Sandbox-Tokens an).
Ohne bezahltes Konto lässt sich kein Release-Bau verteilen – bis dahin laufen alle Bauten als Debug, also mit Debug-Anbieter.

## Anleitung Konsole (Ferdinand)

**A. Jetzt – iPhone-App eintragen und Debug-Tokens (nach dem Swift-Bau):**
1. Firebase-Konsole › Sicherheit › **App Check** › Reiter **Apps**.
2. Bei der iOS-App `com.yovamo.app` ⋮ › **Debug-Tokens verwalten** › Token hinzufügen, Name z. B. „Mac Simulator“, Wert = Zeile „App Check debug token: …“ aus der Xcode-Konsole. Je Gerät/Simulator einmal (das Token bleibt pro Installation gleich; nach Löschen der App neu).
3. Token nirgends weitergeben, nicht ins Repo, nicht in Chats. Bei Verdacht dort löschen.

**B. Mit bezahltem Apple-Konto – App Attest:**
1. Projekteinstellungen › iOS-App › **Team-ID** eintragen.
2. App Check › Apps › iOS-App › **App Attest** registrieren (Token-Gültigkeit 1 h lassen).

**C. Vor dem Erzwingen prüfen (um den 17.12.):**
App Check › Reiter **APIs** › Cloud Firestore bzw. Cloud Storage › Anfragen der letzten 7 Tage:
- „Bestätigt“ (verified) soll fast 100 % sein.
- „Veralteter Client“ / „Unbekannter Ursprung“ / „Ungültig“: Zahl notieren und Claude zeigen (Screenshot).

**D. Erzwingen (nur nach Freigabe, Reihenfolge):**
1. **Cloud Storage** erzwingen → 1 Tag beobachten (Fotos laden in Web-App und iPhone-App).
2. **Cloud Firestore** erzwingen → 1 Tag beobachten.
3. **Authentication** erst zuletzt und nur wenn 1–2 sauber laufen (Anmelden/Registrieren betroffen).
4. Functions (`mailBestaetigen`/`mailPasswort`): Code-Schalter `enforceAppCheck` – eigener Schritt mit Upload.

Wirkt laut Doku **bis zu 15 Minuten** später. Zurück: im selben Menü „Nicht erzwingen“ – dann sofort wieder alle Anfragen erlaubt (ebenfalls mit Verzögerung).

## Bedingung für das Erzwingen

Erzwingen erst, wenn **alle** zutreffen:
- Web: Metriken fast nur „Bestätigt“.
- iPhone-App mit App-Check-Bau läuft auf Ferdinands Geräten mit eingetragenem Debug-Token (Fotos, Chat, Reisen laden).
- Niemand außer Ferdinand nutzt die iPhone-App – oder App Attest ist eingerichtet. **Ohne bezahltes Apple-Konto keine TestFlight-Tester vor dem Erzwingen.**
