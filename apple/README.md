# Yovamo – native iPhone-App (SwiftUI)

Das **Produkt**. Die Web-App (`index.html`, `src/`) bleibt Prototyp. Beide nutzen dasselbe Firebase (`reiseplan-849ef`)
und halten sich an den Vertrag `docs/DATENMODELL.md`. Das alte Capacitor-Gerüst in `native/` ist davon unabhängig.

## Aufbau

| Pfad | Inhalt |
|---|---|
| `project.yml` | Xcode-Projekt als Text (XcodeGen). Das `.xcodeproj` wird daraus erzeugt und nicht eingecheckt. |
| `Kern/` | Swift-Paket `YovamoKern`: Datenmodelle und Logik ohne Firebase/Oberfläche, Tests mit `swift test`. |
| `Yovamo/` | App: `App/` Start, `Konto/` Anmeldung, `Reisen/` Reisen, `Gestaltung/` Farben der Designsprache. |
| `YovamoTests/` | Tests der App (Simulator). |

Rahmen: iOS 26 (Liquid Glass von iOS), Swift 6, nur Hochformat, Firebase iOS SDK 13 per Swift Package Manager.

## Prüfen ohne Mac

Action **„iPhone-App“** (`.github/workflows/iphone-app.yml`) läuft bei jeder Änderung unter `apple/` auf einem Mac von GitHub:
`swift test` im Kern, Vor-Check (nur übersetzen), Unit-Tests im Simulator, Release-Bau, Start-Check; Oberflächentests nachts über main (siehe unten) oder auf Wunsch (`[ui]`), Bildschirmfotos auf main.

### Zweig je Thread, main nur grün (Ferdinand 13.12.2026)

**Schnell prüfen, direkt nach main, Oberflächentests nachts (Ferdinand 25.12.2026, Karte „Nachts gesammelt“; ersetzt Option 3 + Sammellauf vom 16.12.):**
Ein Push auf `iphone/<bereich>` prüft schnell (Kern-Tests, Übersetzen, Unit-Tests `YovamoTests`, Release-Bau, Start-Check; ca. 10–15 min).
Fertige Stände (`[main]`) führt die Action bei Grün **direkt** in main zusammen. Die langsamen Oberflächentests (`YovamoUITests`, 35–45 min)
laufen **einmal pro Nacht** über main. Grund: so machen es die meisten Teams (schnelle Prüfung je Änderung, UI-Tests nachts/vor Releases),
und niemand wartet je Änderung eine halbe Stunde; GitHub gibt dem kostenlosen Konto außerdem nur 5 Mac-Läufe gleichzeitig.

| Push / Aufruf | Was läuft | nach main |
|---|---|---|
| normaler Push | schnell | nein |
| eine Commit-Nachricht im Push enthält `[main]` | schnell; bei Grün Zweig (mit main zusammengeführt) direkt nach main, danach Lauf auf main | ja, sofort bei Grün |
| Commit-Nachricht enthält `[ui]` | schnell + Oberflächentests (Ablauf-Bilder im Zweig `ablauf-bilder-…`) | nein |
| `workflow_dispatch` auf den Zweig mit `zusammenfuehren=true` bzw. `oberflaechentests=true` | wie `[main]` bzw. `[ui]` | wie dort |
| **Nachtlauf**: Zeitplan jede Nacht 03:17 Uhr (Europe/Berlin) auf main | schnell + Oberflächentests über alles; kein Mac, wenn `apple/` seit dem letzten grünen Nachtlauf unverändert | – |
| Nachtlauf von Hand: `workflow_dispatch` auf main mit `oberflaechentests=true` (GitHub › Actions › iPhone-App › Run workflow) | wie Nachtlauf | – |
| Lauf auf main (nach dem Zusammenführen) | schnell + Simulator-Bilder | – |

Ergebnis je `[main]`-Commit: Commit-Status **„nach main“** (`success` „in main …“ / `failure` bei Konflikt).
Nachtlauf: Commit-Status **„Nachtlauf“** am main-Commit, Ablauf-Bilder im Zweig `ablauf-bilder-nacht`. **Rot →** die Action öffnet das Issue
„Nachtlauf iPhone-Oberflächentests rot“ (bzw. ergänzt es) mit den roten Tests; Ferdinand bekommt dazu eine GitHub-Mitteilung.
Am nächsten Tag behebt der zuständige Thread (`ZUSTAENDIGKEIT.md`) den Fehler auf seinem Zweig und pusht mit `[main]`; der nächste grüne
Nachtlauf schließt das Issue. Bewegt sich main während des Zusammenführens, führt die Action neu zusammen (ohne neue Prüfung) – der Lauf
auf main und der Nachtlauf prüfen den Gesamtstand.

```bash
# fertig für main
git commit -m "Chat: Archiv wischen [main]" && git push origin iphone/<bereich>
# Ergebnis des eigenen Commits
gh api repos/ferdinand-cloud/Reiseplanung/commits/$(git rev-parse HEAD)/statuses \
  --jq '[.[]|select(.context=="nach main")][0]|[.state,.description]|@tsv'
# letzter Nachtlauf / offene Meldung
gh api "repos/ferdinand-cloud/Reiseplanung/actions/workflows/iphone-app.yml/runs?event=schedule&per_page=3" \
  --jq '.workflow_runs[]|[.conclusion,.head_sha[0:7],.html_url]|@tsv'
gh api "repos/ferdinand-cloud/Reiseplanung/issues?state=open" --jq '.[]|select(.title|startswith("Nachtlauf"))|.html_url'
# Nachtlauf von Hand
gh api -X POST repos/ferdinand-cloud/Reiseplanung/actions/workflows/iphone-app.yml/dispatches -f ref=main -f 'inputs[oberflaechentests]=true'
```
Während der Arbeit normal pushen (schnelle Rückmeldung), erst den fertigen Stand mit `[main]`. Wer einen Oberflächentest ändert oder neu
schreibt, prüft ihn vorher mit `[ui]` auf dem eigenen Zweig – sonst fällt ein Fehler erst im Nachtlauf auf.

**Simulator-Bilder (Zweig `iphone-bilder`) entstehen nur noch im Lauf auf main**, den das Zusammenführen anstößt; Thread-Läufe enden direkt nach dem Zusammenführen (Release-Bau ist jetzt Schranke davor).

**Arbeitsweise (Ferdinand 13.12.2026 21:50, „es läuft doch wieder nichts“):** Den Zug nicht beenden, solange Arbeit offen ist. Während ein Prüflauf läuft, am nächsten Punkt weiterarbeiten und den Lauf im selben Zug abwarten (z. B. `gh api …/actions/runs/<id>` in Abständen). Erst melden, wenn ein größerer Teil grün in main ist. Pushes bündeln: jeder neue Push bricht den wartenden Lauf desselben Zweigs ab.

Änderungen unter `apple/` gehen **nie direkt auf main**, sondern auf den eigenen Zweig des Threads (Liste in `ZUSTAENDIGKEIT.md`).
Die Action holt den neuesten main dazu, übersetzt, testet und bringt `[main]`-Stände **nur bei grün** (schnelle Prüfung) direkt nach main; die Oberflächentests laufen nachts.
Rot bleibt auf dem eigenen Zweig und hält die anderen Threads nicht auf. Grund: am 13.12. waren nur 14 von 162 Läufen auf main grün,
108 wurden von neueren Pushes verdrängt (Bewertung: https://claude.ai/artifact/897WVUCx3Sr6kWfbNBsALW).

```bash
# einmalig im Thread
git fetch origin && git checkout -B iphone/<bereich> origin/main
# jedes Mal
git pull --no-edit origin main          # neuesten main dazuholen (mergen, kein Rebase, kein Force-Push)
git push -u origin iphone/<bereich>
# Ergebnis prüfen (Vor-Check meldet Übersetzungsfehler nach wenigen Minuten, ohne Warten auf andere Threads)
gh api "repos/ferdinand-cloud/Reiseplanung/actions/workflows/iphone-app.yml/runs?branch=iphone/<bereich>&per_page=3" \
  --jq '.workflow_runs[] | [.status, .conclusion, .head_sha[0:7]] | @tsv'
```

- Rot: auf dem eigenen Zweig beheben und erneut pushen. Erst wenn der Status „nach main“ am eigenen Commit `success` („in main …“) zeigt, ist die Arbeit auf main. Ein grüner schneller Lauf heißt nur: übersetzt und Unit-Tests grün.
- Konflikt mit main: Lauf bricht mit Hinweis ab → im Thread `git pull origin main`, Konflikt lösen, pushen.
- Änderungen außerhalb `apple/` (Dokumente, `aufgaben/`, Web-App) weiter direkt auf main wie bisher.
- Nach jedem Zusammenführen stößt die Action selbst einen Lauf auf main an. Ist main (oder der Nachtlauf) rot, hat Reparieren Vorrang vor neuen Funktionen: wer es verursacht hat, behebt es sofort oder nimmt die Änderung zurück (`git revert`).
- Der Mac-Prüfer baut weiter main und meldet Fehler an den zuständigen Thread; auf Bitte baut er auch einen Thread-Zweig vor.

## Auf dem eigenen iPhone (Mac mit Xcode)

Einmalig:
1. `brew install xcodegen`
2. Firebase-Konsole › Projekt `reiseplan-849ef` › Projekteinstellungen › „App hinzufügen“ › iOS:
   Bundle-ID `com.yovamo.app`, Spitzname „Yovamo iPhone“. Datei **`GoogleService-Info.plist`** herunterladen
   und nach `apple/Yovamo/App/` legen. Sie wird **nicht eingecheckt** (`.gitignore`): laut Firebase kein Geheimnis,
   aber für die Action unnötig, und so meldet GitHub keinen „offenen Google-Schlüssel“. Angelegt am 13.12.2026.
3. iPhone: Einstellungen › Datenschutz & Sicherheit › Entwicklermodus an (erscheint nach dem ersten Verbinden mit Xcode).

Jedes Mal:
```bash
cd ~/Projekte/Reiseplanung && git pull
cd apple && xcodegen generate && open Yovamo.xcodeproj
```
Team einmalig festlegen, damit es nach `xcodegen generate` erhalten bleibt: Datei `apple/Lokal.xcconfig` mit
`DEVELOPMENT_TEAM = <deine Team-ID>` anlegen (nicht eingecheckt). Team-ID: Xcode › Settings › Accounts › Team, oder in
Xcode einmal unter *Signing & Capabilities* das Team wählen und die ID aus der Fehlermeldung/Build-Einstellung „Development Team“ ablesen.
Dann iPhone oben auswählen, ▶︎.
▶︎ startet die App **ohne Debugger** (seit 19.12.2026, `project.yml` › `run.debugEnabled: false`): Unter dem Xcode-26-Debugger hing das erste Tippen in ein Textfeld sekundenlang. Folge: keine Ausgaben in der Xcode-Konsole. Braucht man sie (Haltepunkte, neuer App-Check-Debug-Token „App Check debug token: …“), in Xcode *Product › Scheme › Edit Scheme › Run* „Debug executable“ einschalten (gilt bis zum nächsten `xcodegen generate`).
Ohne bezahltes Apple-Konto läuft die App 7 Tage, danach erneut ▶︎. Kein Push, kein TestFlight.

Wer welchen Ordner baut: `ZUSTAENDIGKEIT.md`.

## Regeln für diese App

- **Schreiben** von Reisen nur nach docs/DATENMODELL.md „Reise schreiben ohne eigenen Filter“ (nur `priv/data`, Server-Filter pubSchreiben ist seit 13.12.2026 live).
- **Beispielreise im Rundgang speichert nichts** (Ferdinand 24.12.2026): Jede neue Schreibfunktion beginnt mit `try Beispielschutz.pruefen()` bzw. `guard !Beispielschutz.an else { … }`; `BeispielschutzTests` sucht im Quelltext nach Schreibwegen ohne diese Zeile. `Firestore` und `Storage` sind in der App eigene Namen (`Rundgang/Beispielschutz.swift`), die im Beispiel eine leere Datenbank ohne Netz liefern. Wer den Typ braucht, schreibt `FirebaseFirestore.Firestore`. Modelle mit Kontodaten haben zwei Fassungen (`shared` liefert im Rundgang die fürs Beispiel).
- **Ansichten laufen auch ohne Firebase** (Vorschau und Nachtlauf auf GitHub bauen ohne `GoogleService-Info.plist`): `Auth.auth()`, `Firestore.firestore()` und `Storage.storage()` stürzen dort ab. In `body` und berechneten Werten das Konto über `AngemeldetesKonto.uid`/`.mail` lesen; was beim Erscheinen lädt (`.task`, `.onAppear`), beginnt mit `guard FirebaseStart.an`. `FirebaseZugriffTests` sucht im Quelltext danach. Auf dem MacBook liegt die Datei, dort fällt so ein Fehler nicht auf.
- Reise-JSON: unbekannte Schlüssel nie weglassen (siehe DATENMODELL.md).
- Bilder nie per `downloadURL`, sondern `Reference.data` (Regeln).
- **App Check:** Wird es erzwungen, braucht die iPhone-App App Attest (bezahltes Konto) oder einen Debug-Token aus der Konsole – vorher prüfen, sonst ist die App ausgesperrt.
- Gestaltung: „Helles Glas, Pastell-Tage“ (`Gestaltung/Farbe.swift`), gemeinsame Bausteine in `Gestaltung/Bausteine.swift`. Formel (Ferdinand 13.12.2026): **Aufbau = Web-App; Glas, Farben, Tempo und Gesten = Apple.** Designvorschläge nur mit Bild + Entscheidungskarte, bauen erst nach Freigabe.
- **Bereiche von unten im ÖPNV-Stil** (Ferdinand 20.12.2026: „auf den ÖPNV-Stil vereinheitlichen“): fester hellgrauer Apple-Grund, weiße Blöcke mit Trennlinien, graue Abschnittsüberschriften, × oben rechts – kein Glas. Zentral in `.bereich()` (`BlattGrund`); Blätter mit eigenen Höhen nehmen `.blattGrund()`, eigene Inseln `.blattBlock()`. Ohne Ausnahme, auch über der Karte, Ortskarte, Chat-Plus und Tavi (Ferdinand 20.12.2026 „Wirklich alles ÖPNV-Stil“); nur Foto-/Story-Vollbild behalten ihren Grund.
- **Suchfelder einheitlich** (Ferdinand 20.12.2026): überall das graue Apple-Suchfeld wie in der Kartensuche – `Suchfeld(prompt:text:fokus:)`, eigene Felder nur mit `.suchfeldKapsel()` (graue Kapsel `tertiarySystemFill`, 46 hoch, ohne Rand/Glas).

### Prüfliste für jede Seite (Ferdinand 13.12.2026: „denk dran die Regeln einzuhalten“)

Gilt für eigene Seiten UND Apple-Standardblätter (Sheets, NavigationStack-Toolbars). Vor jedem Push durchgehen; der Mac-Prüfer prüft sie in seinen Bildern mit.

**VERBINDLICH (wie Web-App): Aufbau und Bedienregeln**, Punkte 1–9 unten, dazu der Aufbau jeder Seite (was wo liegt) wie im Web.

**NICHT verbindlich, stattdessen Apple-Standard** (Ferdinand 13.12.2026 20:05): alles aus `docs/BEWEGUNG.md` zu Tempo, Kurven und Gesten (1050 px/s, eigenes Wegwischen/Zurückwischen, Tastatur-Animation …), dazu Glas, Farben und Animationen. Hier gelten Liquid Glass, Systemfarben, Apple-Federn (`Bewegung`) und native Gesten (Sheet-Wischen, Rand-Zurückwischen, Systemtastatur). Web-Funktionen, die per Geste laufen, bleiben, aber mit der passenden Apple-Geste.

1. **Schließen (×) immer oben rechts** – nur bei Blättern und Bereichen von unten; Seiten mit ‹ Zurück oben links (Push) bekommen KEIN × (Ferdinand 13.12. 21:44): `Button(role: .close) { … } label: { Image(systemName: "xmark") }` (ohne Label zeigt iOS 27 außerhalb der Toolbar den Text „Schließen“) in `.topBarTrailing` bzw. `BereichKopf`. Kein „Abbrechen“ oder „Fertig“ links oben, kein „Fertig“ als Text oben rechts statt ×. Ausnahme: Apples Systemfenster (Foto-Auswahl, Kamera, Teilen-Blatt) – nicht änderbar.
2. **Hauptaktion unten über die volle Breite** (`HauptAktion`), nicht als Text-Knopf in der Toolbar („Sichern“, „Senden“ …).
3. **Mitte nur für Entscheidungen**: Rückfragen als `.confirmationDialog`/`.alert`; dort ist „Abbrechen“ (role `.cancel`) erlaubt.
4. **Löschen gedämpft rot mit Bestätigung** (`role: .destructive` + `confirmationDialog`), Knopf unten volle Breite.
5. **Gleiche Funktion = gleiches Symbol** (z. B. Gemerkt `bookmark`, Tagebuch `book`, Suche `magnifyingglass`, Teilen `paperplane`); Symbole fein (`Image.fein`).
6. **Keine Emojis in Bedienelementen.**
7. **Zurück führt dorthin, wo man herkam**: Seiten per NavigationStack-Push (Wischen vom Rand = Apple), Schließen eines Blatts stellt den Zustand davor wieder her (offene Menüs, Höhe, Scrollstand).
8. Größere Bereiche als Blatt von unten (`.bereich()`: Griff, Titel mittig, × rechts); kleine Auswahl als `Menu` am Knopf.
9. Vorschau-Funktionen mit „Noch nicht verfügbar“, nie tote Knöpfe ohne Hinweis.
10. **Funktionen wie in `docs/FUNKTIONEN.md`** (Ferdinand 13.12.2026): Vor dem Bau einer Seite dort jede Zeile (Bedienelemente, Gesten wie Halten + Verschieben, Menüeinträge, Zustände, Zurück) nachlesen und alle nachbauen. Im selben Commit die Spalte iPhone auf ✅ setzen bzw. Abweichungen eintragen und den Punkt in der Fehlliste streichen.
11. **Eine Listenzeile = höchstens ein NavigationLink** (Fehler „Fixiert“, 14.12.2026): Mehrere Links oder Knöpfe nebeneinander in EINER `List`-Zeile lösen beim Tippen alle aus. Dort `Button` mit `.buttonStyle(.borderless)` nehmen und per Pfad/`navigationDestination(item:)` öffnen.
12. Kein `.draggable` in `List`-Zeilen (hebt die ganze Zelle an); mehrere Tippflächen in einer Listenzeile per `onTapGesture` + `.accessibilityAddTraits(.isButton)` – `.borderless` wird bei „Tastenformen“ (Bedienungshilfen) unterstrichen.

**Verbesserungsvorschläge zum Aufbau** (Ferdinand 13.12.2026 20:25): Beim Angleichen weiter nach Web-Aufbau bauen, nicht warten. Was umständlich ist oder nativ besser passt, sammeln (je Thread z. B. in `aufgaben/in-arbeit/…` oder einer Notiz) und Ferdinand **gebündelt** vorlegen: Bilder Ist und Vorschlag (Entwürfe mit Fable 5.2, wo möglich) + Entscheidungskarte – nicht einzeln je Kleinigkeit. Gebaut wird erst nach seiner Wahl.
- **Swift 6 / MainActor-Standard – Absturzfalle:** Alles, was UIKit oder SwiftUI im Hintergrund aufruft, muss `nonisolated` sein: dynamische Farben (`UIColor { … }`), `Shape.path`, Layouts, Werte-Typen in `ForEach`/`Map`, `scrollTransition`/`visualEffect`-Closures, `TimelineView`-Inhalte. Sonst EXC_BREAKPOINT in `_dispatch_assert_queue_fail` auf `com.apple.SwiftUI.AsyncRenderer` (13.12.2026, Ursache war `Farbe.dyn`). Der Simulator-Test der Action findet das nicht immer.
