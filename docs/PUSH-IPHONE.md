# Push-Mitteilungen der iPhone-App (Apple, APNs)

Stand 25.12.2026 · Thread „Push-Mitteilungen in der iPhone-App bauen“. Gestaltung: `docs/PUSH-DESIGN.md`.

## Aufbau
- **Direkt über Apple (APNs, HTTP/2, Schlüssel-Anmeldung)**, ohne Firebase Cloud Messaging: keine weitere Bibliothek in der App, volle Kontrolle über Stapel, Dringlichkeit und spätere Erweiterungen (Profilbild, Bild, Knöpfe).
- **App** (`apple/Yovamo/Profil/PushGeraet.swift`): nach erteilter Erlaubnis bei jedem Start `registerForRemoteNotifications`, Kennung nach `push/{uid}/ios/{kennung}` = `{env, at, v}` (Regeln (27)). `env` = `dev` im Debug-Bau (Xcode, Apple-Sandbox, `YovamoDebug.entitlements`), `prod` im Release-Bau (TestFlight/App Store). Abmelden löscht die Kennung vorher. Tipp: Chat → Chat, sonst Mitteilungen (auch wenn die App beendet war, 25.12.2026). App offen: Chat ohne iOS-Banner (eigener Hinweis oben), andere Arten mit Banner.
- **Server** (`functions/index.js` › `anIphones`, Logik `functions/lib/apns-logik.js`): Jede Mitteilung, die als Web-Push geht (`pushChat` und alle Arten über `anGeraete`), geht mit derselben Nachricht auch an alle iPhones der Person. Gleiche Schalter (`push/{uid}.off.*`, „Nur Name“ `pv`, stumm, blockiert, App offen `akt`, Notbremse, Ratenbremse). Stapel (`thread-id`): je Chat, je Reise, sonst „sozial“. Herzen leise (`passive`, ohne Ton). Apple-Antwort 410 oder BadDeviceToken → Kennung gelöscht.
- **Schlüssel** in `srv/apns` (nur der Server). Die Action „Firebase Functions“ (Aufgabe `functions-hochladen`) übernimmt ihn bei jedem Hochladen aus den GitHub-Secrets (`functions/scripts/apns-sicher.mjs`, prüft ihn vorher). Ohne Secrets bleibt alles wie bisher (nur Web-Push).

## Eigener Ton (seit 25.12.2026)
- iOS lässt in den iPhone-Einstellungen nur „Töne“ an/aus, keine Auswahl. Deshalb bringt die App ihre Töne selbst mit: `apple/Yovamo/Toene/esel.caf` im App-Bundle.
- Apple-Vorgaben (Doku `UNNotificationSound`): Linear PCM, IMA4, µLaw oder aLaw in `aiff`, `wav` oder `caf`, **unter 30 s** (sonst Standardton), Datei im Haupt-Bundle oder `Library/Sounds`; Push: `aps.sound` = Dateiname. Fehlt die Datei (älterer App-Stand), spielt iOS den Standardton.
- Esel „I-A“: 5 s aus Freesound 157763 „A donkey is braying in his enclosure, in south of France“ von **Felix Blume**, Lizenz **CC0** (frei, auch kommerziell, keine Namensnennung nötig; Kopie auf Wikimedia Commons). Geschnitten 3,5–8,5 s, Hochpass 90 Hz, Ein-/Ausblenden, Lautheit −14 LUFS, Mono 44,1 kHz 16 bit (`ffmpeg … -c:a pcm_s16be esel.caf`).
- Auswahl: Einstellungen › Mitteilungen › **Ton** (`Profil/MitteilungsTon.swift`), Standard Esel. Gespeichert je Gerät in `push/{uid}/ios/{kennung}.ton` (Regeln (28)); der Server (`lib/apns-logik.js` › `TOENE`, `mitTon`) setzt `aps.sound`. Herzen bleiben ohne Ton.
- **Wal, Drache, Biber** (Ferdinand 25.12.2026 per Karte): aus echten Aufnahmen mit Lizenz CC0 oder gemeinfrei geschnitten (Wal = NOAA-Buckelwal; Drache = Löwengebrüll tiefer gestimmt + Feuerstoß; Biber = Nagen + Wasserklatscher, echte Biberlaute gibt es nicht frei lizenziert). Quellen, Urheber, Schnitt: `tools/toene/QUELLEN.md`. Erste, selbst erzeugte Fassungen (`tools/toene/synth.py`) verworfen.
- **Ton je Chat**: Chat-Info › Mitteilungston, `chcfg/{uid}/c/{chat}.ton` (privat, keine neue Regel nötig), geht vor dem Ton des Geräts (`tonFuer` in `lib/apns-logik.js`, `pushChat` reicht ihn an `anIphones`).
- Neuer Ton: Datei nach `apple/Yovamo/Toene/`, Eintrag in `MitteilungsTon`, `TOENE` und Regeln (28)/(29).

## Einmalig einrichten (Ferdinand)
1. developer.apple.com › Certificates, Identifiers & Profiles › **Keys** › + · Name „Yovamo Push“ · **Apple Push Notifications service (APNs)** anhaken › Configure: Umgebung **Sandbox & Production** (falls angeboten; sonst Production und einen zweiten Schlüssel für Sandbox, siehe unten) · Key Restriction **Team Scoped (All Topics)** · Save › Continue › Register.
2. **Download** (`AuthKey_XXXXXXXXXX.p8`, geht nur einmal). Die 10 Zeichen im Dateinamen sind die **Key-ID**.
3. Secrets setzen (Terminal am Mac, Werte bleiben verschlüsselt auf GitHub):
   ```bash
   cd ~/Projekte/Reiseplanung
   gh secret set APNS_KEY_ID      # Key-ID eintippen
   gh secret set APNS_KEY_P8 < ~/Downloads/AuthKey_XXXXXXXXXX.p8
   ```
   `APPLE_TEAM_ID` gibt es schon (TestFlight). Nur bei getrennten Schlüsseln zusätzlich `APNS_KEY_ID_DEV` und `APNS_KEY_P8_DEV` (Sandbox-Schlüssel).
   Danach die `.p8` sicher ablegen und aus „Downloads“ löschen.
4. Action „Firebase Functions“ › `functions-hochladen` starten und freigeben (übernimmt den Schlüssel und lädt den Server hoch). Regeln (27) über `regeln-veroeffentlichen`.
5. App neu aufs iPhone (Xcode) bzw. neuer TestFlight-Build. Xcode schaltet „Push Notifications“ an der App-ID selbst ein (automatische Signierung).

## Prüfen
- Firestore: `push/{uid}/ios` hat nach dem Start der App einen Eintrag (`env` dev bei Xcode-Bau).
- Logs (`service_name="pushchat"`): `pushChat … iphone: 1`; Fehler als „iPhone-Push fehlgeschlagen“ mit Apple-Grund (z. B. `InvalidProviderToken` = Key-ID/Team-ID/Schlüssel passen nicht, `TopicDisallowed` = Push an der App-ID aus).

## Wie WhatsApp (25.12.2026, Ferdinand „Bau das nach wie es bei WhatsApp ist“)
- **Wegräumen** (`Profil/PushAufraeumen.swift`): Ist ein Chat gelesen – in der App geöffnet, ohne die Mitteilung anzutippen, oder auf einem anderen Gerät (Listener `chread/{uid}`) –, verschwinden seine Mitteilungen aus der Mitteilungszentrale. Ungelesene Chats behalten ihre. Läuft gebündelt (0,6 s) nach jeder Änderung der Chats/Lesestellen (`ChatModell.zahlNeu`) und wenn die App nach vorn kommt; erst mit geladener Chatliste, unbekannte Chats bleiben stehen.
- **Zahl am App-Symbol** = ungelesene Chats ohne stumme und archivierte (wie Web `chBadge`). App: `setBadgeCount` beim Wegräumen. Server: bei Chat-Push `aps.badge` (`ungelesenChats` in `lib/apns-logik.js`, `chatZahl` in `index.js`: eigene Chats + `chcfg`, nur für Empfänger mit iPhone).
- **Antworten aus der Mitteilung** (`Profil/PushAntworten.swift`): Kategorie `CHAT` mit Textfeld „Antworten“ (lange drücken/nach unten ziehen). Die App startet kurz im Hintergrund, schreibt Chat + Nachricht wie die Schnellantwort, setzt den Chat auf gelesen und räumt seine Mitteilungen weg. Scheitert es: Mitteilung „Nachricht nicht gesendet“.
- Offen: Wegräumen, während die App ganz geschlossen ist und der Chat woanders gelesen wird (bräuchte stille Push-Mitteilungen) – passiert beim nächsten Öffnen.

## Noch offen (nächste Schritte nach PUSH-DESIGN)
- Notification Service Extension: Profilbild wie iMessage (Communication Notification), Bild rechts.
- Weitere Knöpfe (Gefällt mir, Annehmen …), Content Extension (Chatverlauf, Reisekarte).
- Push-Schalter je Art in der iPhone-App selbst (bisher setzt sie nur die Web-App; sie gelten für beide).
- Tipp öffnet bei Nicht-Chat-Arten direkt den Inhalt statt der Mitteilungsliste.
