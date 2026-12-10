# Push-Nachrichten mit Kostenkontrolle – Schritte für Ferdinand

Grundlage: Sicherheitsprüfung 08.12.2026 (Projektdatei `analyse-reifegrad/push-sicherheit-pruefung.md`).
Nichts davon legt einen Schlüssel ins Repo. Server-Code geht nur nach deinem Klick auf „Approve“ live.

## 1. Firebase-Schlüssel einschränken (vor Blaze, 5 Min)
1. https://console.cloud.google.com/apis/credentials?project=reiseplan-849ef öffnen.
2. Den Schlüssel „Browser key (auto created by Firebase)“ antippen.
3. **Anwendungseinschränkungen** → „Websites“ → hinzufügen:
   `https://ferdinand-cloud.github.io/*`
4. **API-Einschränkungen** → „Schlüssel einschränken“ → nur diese anhaken:
   Identity Toolkit API, Token Service API, Cloud Firestore API, Firebase Installations API.
5. Speichern. Danach in der App einmal ab- und anmelden und einen Chat öffnen (muss gehen).

## 2. Blaze + Budget
1. Firebase-Konsole › Zahnrad › Nutzung und Abrechnung › Tarif „Blaze“.
2. https://console.cloud.google.com/billing/budgets › Budget erstellen: nur dieses Projekt, **2 €/Monat**,
   Warnungen bei **50 %, 90 %, 100 %**, E-Mail an Abrechnungsadministratoren an.
3. Das Häkchen „Pub/Sub-Thema verbinden“ kommt erst in Schritt 4.

## 3. Einrichtung in der Cloud Shell (einmal, ca. 3 Min)
1. https://console.cloud.google.com/?project=reiseplan-849ef öffnen, oben rechts das Symbol **„>_“** (Cloud Shell).
2. Diese Zeile einfügen und Enter:
   ```
   git clone --depth 1 -b claude/project-thread-l09ivi https://github.com/ferdinand-cloud/Reiseplanung && bash Reiseplanung/functions/einrichten.sh
   ```
3. Am Ende stehen zwei Zeilen `WIF_PROVIDER=…` und `WIF_SA=…` – an Claude schicken (keine Geheimnisse).

Das Skript legt an: drei Dienstkonten mit nur den nötigen Rechten (Hochladen / Push / Notbremse – keines darf
Abrechnung und Code zugleich), die schlüssellose Anmeldung für GitHub (nur dieses Repo, nur main, nur die Datei
`firebase-functions.yml`, nur nach Freigabe in der Umgebung „produktion“) und das Pub/Sub-Thema `budget-notbremse`.

## 4. Budget mit der Notbremse verbinden
Budget aus Schritt 2 bearbeiten › „Pub/Sub-Thema mit diesem Budget verknüpfen“ anhaken › Thema
`projects/reiseplan-849ef/topics/budget-notbremse` › Speichern.
- Stufe 1 (Kosten ≥ 2 €): nur Push aus, geht im neuen Monat von selbst wieder an.
- Stufe 2 (Kosten ≥ 5 €): Abrechnung wird getrennt, das Projekt läuft im Gratis-Rahmen weiter. Wieder verknüpfen nur von Hand.

## 5. GitHub: Freigabe-Umgebung
1. https://github.com/ferdinand-cloud/Reiseplanung/settings/environments › „New environment“ › Name `produktion`.
2. „Required reviewers“ anhaken › `ferdinand-cloud` › „Prevent self-review“ NICHT anhaken.
3. „Deployment branches and tags“ › „Selected branches“ › `main`.
(Die beiden Werte aus Schritt 3 stehen direkt in der Workflow-Datei, keine Variablen nötig.)

## 6. Firestore-Regeln (15) veröffentlichen
Projektdatei `firestore/firestore-regeln.txt` komplett in Firebase › Firestore › Regeln einfügen › Veröffentlichen.
(Neu: `push/…` nur für die Person selbst, `srv/…` komplett gesperrt.)

## 7. Hochladen
GitHub › Actions › „Firebase Functions“ › Run workflow. Der Lauf wartet auf dich: „Review deployments“ › `produktion` › Approve.

## 8. Am iPhone
App **vom Home-Bildschirm** öffnen › Konto › Einstellungen › Mitteilungen › „Auf dem Sperrbildschirm“ an › Erlauben.
Dort auch „Vorschau“: Text oder nur Name.

## Danach (eigener Schritt)
Firebase App Check (nur die echte App darf auf Firestore zugreifen) – Sicherheitsprüfung K4.

## Nachtrag 10.12.2026: Mitteilungen für Beobachter (beobachterAbend, antwortPush)
Neu: `beobachterAbend` läuft stündlich (Cloud Scheduler, 1 Auftrag – 3 je Konto kostenlos) und schickt Beobachtern
„losgereist“, den Tagesrückblick am Abend (Ortszeit der Reisenden) und „wieder zurück“; `antwortPush`/`antwortPushPriv`
melden Antworten auf eigene Kommentare. Dafür braucht das Hochlade-Konto einmalig das Recht für Cloud Scheduler:
1. Cloud Shell öffnen (wie Schritt 3) und einfügen:
   ```
   rm -rf Reiseplanung && git clone --depth 1 https://github.com/ferdinand-cloud/Reiseplanung && bash Reiseplanung/functions/einrichten.sh
   ```
2. Danach in GitHub den wartenden Lauf „Firebase Functions“ freigeben (Approve).
3. Nach dem Hochladen das Skript noch einmal ausführen (setzt run.invoker für die neuen Funktionen).
4. Regeln (18) veröffentlichen: Action „Firebase Functions“ › Run workflow › `regeln-veroeffentlichen` (erlaubt `push/{uid}.off.reise`).
