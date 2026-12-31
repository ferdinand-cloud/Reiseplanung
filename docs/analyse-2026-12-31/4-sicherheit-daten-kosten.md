# Teil 4 – Sicherheit, Datenschutz, Daten und Kosten

Stand 31.12.2026. Teil der Gesamtanalyse (sechs Teile, je Thread ein Bericht). Baut auf `docs/analyse-2026-12-19/` auf; dortige Kennungen (S1, D3 …) gelten weiter.

**Umfang:** Datenbank- und Speicherregeln, alle Serverfunktionen, Anmeldung, Web-App, iPhone-App, GitHub-Abläufe, Bibliotheken, Rechtstexte, Kosten, Lizenzen.
**Geprüft mit:** Angriffsskripten und 805 Regeltests im Emulator, Servertests, gezielten Klicktests, Zufallsprüfung der Anzeige mit fremdem Programmcode, 4.000 Zufallsfällen für gleichzeitiges Bearbeiten.
**Grenzen:** Kein Zugriff auf die echten Daten, die Firebase-Konsole oder die Rechnung. Kein echtes iPhone. Die rechtlichen Punkte sind eine technische Einschätzung, keine Rechtsberatung.
**Nicht hier beschrieben:** Einzelheiten noch offener Lücken. Das Repo ist öffentlich; sie stehen in den Projektdateien unter `analyse-2026-12-31/offene-luecken-regeln.md`.

## Das Wichtigste

1. **Drei ernste Lücken in den Datenbankregeln** sind gefunden, geschlossen und getestet. Live wirksam erst nach Freigabe (R1).
2. **Es gibt keine Sicherung der Datenbank**, und die Notbremse bei 5 € trennt die Abrechnung. Google warnt, dass dabei Daten endgültig verloren gehen können (B1, B2).
3. **Vor einem öffentlichen Start** fehlen die fertige Datenschutzerklärung und ein Mindestalter in der App (G1). Mehrere Kartendienste erlauben die geplante Nutzung nicht (L1).
4. **Kosten:** heute rechnerisch 0 €. Bei 1.000 Nutzern grob 15–95 $, bei 10.000 grob 300–1.100 $, bei 100.000 grob 3.200–11.000 $ im Monat. Größter Posten ist das Laden der Bilder.

## 1. Behobene Fehler

| Was war falsch | Wo | Stand |
|---|---|---|
| Kennungen, Farben und Bildadressen aus fremden Reisen konnten Programmcode in die Seite bringen. Bilder von fremden Adressen verrieten die IP-Adresse. | Web, `imgQ`, `esc`, `tripRein` | v1263 · `0b197061`, `dc023c54` |
| „Konto löschen“ ließ Lesestände, Chat-Einstellungen, Markierungen, Blockierungen und Anfragen zurück. | `functions/lib/konto-loeschen.js`, Web nutzt den Server | v1265 · `d3335a96`; Server wartet auf Freigabe |
| Abend-Mitteilungen lasen bei jedem Lauf alle Reisen ohne Obergrenze. | `functions/index.js` | wie oben |
| Push nahm jede beliebige Zieladresse an und wartete ohne Zeitgrenze; Namen in zwei Push-Arten waren frei wählbar. | `functions/index.js` | wie oben |
| Vergleichsprüfung bei jedem Speichern, jetzt etwa jedes 20. Mal (D2, entschieden 19.12.). | `functions/index.js` | wie oben |
| Nach dem Abmelden blieben Suchverlauf, Entwürfe, E-Mail-Adressen, Fotos und der Datenbank-Speicher auf dem Gerät. | Web, `acctGeraetLeeren` | v1266 · `e1bc04a7` |
| Zu große Reise ließ sich ohne Meldung nicht speichern (D1, entschieden 19.12.). Hinweis ab 700 KB, klare Sperre ab 950 KB. | Web und iPhone | v1269 · `babb2aea` |
| „Alle Daten herunterladen“ enthielt keine Kommentare, Ausgaben, Empfehlungen, Stories und Einstellungen. | wie oben | v1269 |
| Letzter genauer Standort blieb in beendeten oder verlassenen Reisen stehen, auch nach „Standort teilen: aus“. | Web, `locWipe`, `locWeg`; iPhone auf Zweig `iphone/sicherheit`, Prüfung wartet | v1272 · `0a8b3b92` |
| App und Datenschutzerklärung sagten „Privat sieht nur du“. Richtig ist: du und deine Mitreisenden dieser Reise. | Web, `recht/datenschutz.html` | v1272 |
| Herz am Kommentar verlor beim Wechsel privat/öffentlich seinen Bezug. | Web, `cmResync` | v1272 |
| Drei GitHub-Abläufe hatten mehr Rechte als nötig (S7). | `.github/workflows/` | `a00b9cdd` |

Ursache, Lösung und Test je Punkt stehen in `docs/FEHLERPROTOKOLL.md`.

## 2. Wartet auf Freigabe

### R1 – Verschärfte Datenbankregeln · hoch · klein · von Ferdinand am 31.12. entschieden
- **Was:** Firestore-Regeln Stand 32 und Speicher-Regeln Stand 8. Schließen drei ernste und vier mittlere Lücken bei Rollen, Absendern, Namen und Blockierten.
- **Beleg:** 805 von 805 Tests grün: 737 bisherige und 68 neue, die vorher durchkamen.
- **Risiko ohne:** Mit Programmierkenntnissen und einer Einladung sind mehr Rechte möglich als vorgesehen.
- **Folge:** Der Name „ferdinand“ ist danach fest vergeben, weil die Verwalter-Rechte daran hängen.
- **Empfehlung:** sofort veröffentlichen.

### R2 – Serverfunktionen hochladen · mittel · klein
- **Was:** die Server-Teile aus Abschnitt 1. **Beleg:** 79 von 79 Servertests grün, Löschen zusätzlich im Emulator.
- **Bis dahin:** Die Web-App löscht ein Konto wie bisher selbst, wenn der Server den neuen Weg noch nicht kennt. **Empfehlung:** nach R1.

## 3. Verbesserungen: Datenverlust und Betrieb

### B1 – Keine Sicherung der Datenbank · hoch · klein
- **Was:** Es ist keine Sicherung eingerichtet: nichts in Repo, Abläufen oder Doku. In der Konsole nachsehen konnte ich nicht.
- **Risiko:** Ein Fehler in der App, ein Versehen oder ein verärgerter Mitreisender kann Reisen unwiederbringlich leeren. Mitreisende dürfen alles ändern.
- **Kosten:** Sicherungen kosten rund 0,03 $ je GB und Monat, Wiederherstellen 0,20 $ je GB. Beim heutigen Umfang also Cent-Beträge, aber nicht im Gratis-Anteil.
- **Empfehlung:** tägliche Sicherung mit 7 Tagen und wöchentliche mit 14 Wochen einschalten; einmal probehalber wiederherstellen. Kostenpflichtig, daher deine Entscheidung. Für Fotos zusätzlich „gelöschte Dateien 7 Tage behalten“ prüfen.

### B2 – Notbremse kann Daten gefährden · hoch · klein
- **Was:** Ab 5 € im Monat trennt `notbremse` das Projekt von der Abrechnung.
- **Beleg:** Google schreibt dazu, dass alle Dienste anhalten, Daten dauerhaft gelöscht werden können und eine Rückkehr nicht garantiert ist.
- **Risiko:** Nach der Rechnung unten sind 5 $ bei etwa 350 Nutzern normal erreicht. Auch ein Fremder könnte die Grenze mit vielen Abfragen auslösen; dann steht die App für alle.
- **Empfehlung:** erst B1. Dann Stufe 2 durch „Server-Funktionen aus und dich benachrichtigen“ ersetzen, Trennen erst bei einem deutlich höheren Betrag. Vor dem öffentlichen Start Pflicht.

### B3 – Server verarbeitet nur wenig gleichzeitig · mittel · klein
- **Was:** Jede Funktion läuft höchstens zweimal gleichzeitig mit je einer Aufgabe und ohne Wiederholung (`maxInstances: 2`, `concurrency: 1`).
- **Risiko:** Das reicht rechnerisch für etwa drei Nachrichten je Sekunde. Ab rund 10.000 Nutzern kommen Pushs zu Stoßzeiten spät oder gar nicht.
- **Empfehlung:** vor dem Wachstum auf 10–20 erhöhen, nachdem B2 geändert ist.

### B4 – iPhone: Reise ohne Netz ändern · mittel · mittel
- **Was:** Änderungen an Reisen ohne Netz scheitern und werden zurückgenommen. Die Web-App hebt sie auf.
- **Empfehlung:** Postausgang wie beim Chat. Gehört zu Teil 2 (iPhone).

**Gut:** Gleichzeitiges Bearbeiten im Web hält. In 4.000 Zufallsfällen (Ort, Notiz, Tagebuch, Unterkunft, Reihenfolge) ging nichts verloren, und beide Geräte kamen zum selben Ergebnis. Zur Gegenprobe verlor das einfache „der Spätere gewinnt“ dieselben Änderungen tausendfach.

## 4. Verbesserungen: Sicherheit

| Nr. | Was | Risiko oder Nutzen | Aufwand | Empfehlung |
|---|---|---|---|---|
| S1 | App Check nicht erzwungen | Skripte können in beliebiger Menge abfragen. | klein | Entschieden 19.12.: nach TestFlight. Dann auch für die Mail-Funktionen. |
| S2 | Keine Content-Security-Policy | Zweite Schutzschicht, falls doch eine Textstelle vergessen wird. | mittel | Nach dem Umzug von GitHub Pages; ein `onclick` in `src/huelle.html` vorher umbauen. |
| S3 | Testzugang mit `eval` im Live-Code | gering | klein | Mit einem eigenen Live-Bau entfernen. |
| S4 | Schlüssel für Satellit und ÖPNV für jedes Konto lesbar | Fremde verbrauchen dein Kontingent. | klein | Beim Anbieter auf die eigene Adresse beschränken. |
| S5 | Profile und Benutzernamen auflistbar | Nutzerliste per Skript abrufbar. | klein | Abfragen in den Regeln auf 20 begrenzen. |
| S6 | Mail-Schlüssel in Firestore | Gesperrt, aber käme in jede Sicherung (B1). | klein | Secret Manager, zusammen mit B1. |
| S8 | Schutzfunktionen von GitHub aus | Versehentlich hochgeladene Schlüssel fallen nicht auf. | klein | Secret Scanning, Push-Schutz und Dependabot einschalten (kostenlos). Aktuell fand ich keine Geheimnisse. |
| S9 | Einige GitHub-Bausteine nur mit Versionsnummer eingebunden | Ein gekaperter Baustein liefe mit. | klein | Auf feste Prüfsummen umstellen. |
| S10 | MapLibre 5.8.0 mit kritischer Warnung (GHSA-jrc7-96c5-q579) | Betrifft die Quellen-Anzeige der Karte, die bei uns aus ist; nicht ausnutzbar. | mittel | Auf 5.24.2 heben, Karte danach ansehen. Übrige Bibliotheken ohne Warnung. |
| S11 | Passwort ab 6 Zeichen | Leicht zu erraten. | klein | Mindestens 8 für neue Konten, dazu Anmeldung mit Apple. |
| S12 | Einmal-Fotos | Ein verändertes Programm könnte öfter als einmal laden. | mittel | So lassen und nicht als absolut sicher bewerben. |
| S13 | Weitere kleine Lücken in den Regeln | Siehe Projektdatei. | klein | In einem späteren Regel-Stand mitnehmen. |

**Gut:** Fotos liegen nie hinter öffentlichen Links. Die Passwort-Mail verrät nicht, ob es ein Konto gibt. Die iPhone-App zeigt keine Webseiten im Inneren. Google-Anmeldung der Abläufe ohne gespeicherten Schlüssel.

## 5. Verbesserungen: Datenschutz und Regeln für Plattformen

### G1 – Vor dem öffentlichen Start fehlt · hoch · mittel
- Datenschutzerklärung, Impressum und Nutzungsbedingungen sind Entwürfe mit 17 Zeilen voller Platzhalter: Name, Anschrift, Kontakt, Behörde, Fristen, Alter.
- In der App wird kein Alter abgefragt. In Deutschland braucht es unter 16 für eine Einwilligung die Eltern.
- Verträge zur Auftragsverarbeitung mit Google und Brevo sind nicht bestätigt.
- **Empfehlung:** Angaben ergänzen, Alter bei der Registrierung bestätigen lassen, einmal rechtlich prüfen lassen.

### G2 – Standort im Web ohne vorherige Frage · hoch · klein
- **Was:** Die iPhone-App fragt vor dem ersten Teilen mit Mitreisenden. Die Web-App teilt, sobald die Ortung an ist. Bei Reisen **ohne Datum** teilen beide Apps dauerhaft, obwohl die Einstellung „nur während einer laufenden Reise“ sagt.
- **Beleg:** `locTargets()` in `07-ziele-suche.js`, `MitreisendeLogik.ziele`.
- **Empfehlung:** im Web dieselbe Frage; Reisen ohne Datum ausnehmen oder eigens fragen; Punkt nach Reiseende automatisch löschen.

### G3 – Was nach „Konto löschen“ bleibt · mittel · mittel
- **Was:** Kommentare, Empfehlungen, Fotos und Nachrichten bleiben als „Gelöschter Nutzer“; das steht so in der App. Dateien von Stories, Chats und älteren Profilbildern löscht der Server nicht, weil ihm das Recht am Dateispeicher fehlt.
- **Risiko:** Das Recht auf Löschung umfasst auch diese Dateien.
- **Empfehlung:** Recht erteilen und Stories, Profilbilder und öffentliche Empfehlungen mitlöschen. Ob Beiträge in gemeinsamen Reisen bleiben, ist deine Entscheidung.

### G4 – Meldungen erreichen dich nicht von selbst · hoch · klein
- **Was:** Die App verspricht Prüfung in 24 Stunden. Meldungen siehst du aber nur, wenn du die Seite öffnest. Entfernen geht nur in der Firebase-Konsole, Sperren einer Person gar nicht in der App.
- **Risiko:** Apple verlangt schnelles Handeln. Das EU-Gesetz über digitale Dienste verlangt auch von kleinen Anbietern ein Meldeverfahren mit begründeter Entscheidung.
- **Empfehlung:** Push an dich bei neuer Meldung, Knöpfe „Entfernen“ und „Sperren“, kurze Antwort an beide Seiten.

### G5 – Aufbewahrung ohne Ende · mittel · klein
- **Was:** Fehlerberichte, Feedback, Meldungen und ungeöffnete Einmal-Fotos werden nicht automatisch gelöscht. Für Freunde-Standorte ist eine Löschung nach Ablauf (TTL) vorgesehen; ob sie in der Konsole eingeschaltet ist, konnte ich nicht sehen. Der 30-Tage-Puffer für Chats ist bis TestFlight gesperrt (entschieden).
- **Empfehlung:** TTL für Standorte prüfen und einschalten, Berichte nach 12, Meldungen nach 6 Monaten.

### G6 – E-Mail-Adressen für Mitreisende sichtbar · mittel · mittel
- **Was:** Mitreisende, Kommentare und Freundschaften tragen die E-Mail-Adresse in den Daten, auch wenn die App sie nicht zeigt.
- **Empfehlung:** bei neuen Einträgen weglassen, der Name genügt.

### G7 – Private Notizen in gemeinsamen Reisen · niedrig · mittel
- **Was:** „Privat“ heißt „nur Mitreisende“. Etwas nur für sich selbst gibt es in einer gemeinsamen Reise nicht. Beim Übergeben einer Reise gehen private Teile mit.
- **Empfehlung:** Text ist richtiggestellt. Eine Stufe „Nur ich“ wäre eine neue Funktion.

### G8 – Fotos in den USA · mittel · groß
- **Was:** Der Dateispeicher liegt in `us-central1`. Rechtlich möglich, aber langsamer und erklärungsbedürftig. Dafür gelten dort Gratismengen.
- **Empfehlung:** vor dem Start entscheiden; mit jedem Foto wird der Umzug teurer.

## 6. Kosten

### Wie gerechnet
Listenpreise von Google in Dollar ohne Steuer. Die Datenbank rechne ich als `eur3` (doppelter Preis der USA); das ist aus der Einrichtung abgeleitet, nicht in der Konsole bestätigt. Den Preis für `eur3` nennen nur zwei Vergleichsseiten übereinstimmend, die Google-Seite zeigt ihn erst nach Auswahl des Orts.

Annahmen, keine Messwerte: Ein Viertel der Nutzer öffnet die App täglich, je 20 Minuten. Dabei 20 Nachrichten, 3 Reise-Änderungen, rund 1.050 gelesene und 165 geschriebene Einträge. Nach sechs Monaten liegen je Nutzer 175 MB Fotos auf dem Server. **Entscheidend ist die Bildmenge je Tag:** 15 MB (niedrig), 45 MB (mittel), 100 MB (hoch).

### Ergebnis je Monat, mittlerer Fall

| Posten | Heute (~20) | 1.000 | 10.000 | 100.000 |
|---|---|---|---|---|
| Bilder laden | 0 $ | 29 $ | 398 $ | 4.092 $ |
| Datenbank: Datenmenge | 0 $ | 5 $ | 61 $ | 623 $ |
| Datenbank: Lesen | 0 $ | 4 $ | 47 $ | 481 $ |
| Datenbank: Schreiben | 0 $ | 1 $ | 22 $ | 225 $ |
| Fotos speichern | 0 $ | 3 $ | 35 $ | 350 $ |
| Serverfunktionen, Anmeldung, Abrufe | 0 $ | 0 $ | 5 $ | 163 $ |
| **Summe Firebase** | **0 $** | **43 $** | **569 $** | **5.933 $** |
| Spanne (wenig bis viele Bilder) | 0 $ | 15–93 $ | 293–1.074 $ | 3.174–10.991 $ |
| Je Nutzer | – | 4 Cent | 6 Cent | 6 Cent |

Dazu ab dem öffentlichen Start feste Kosten für Karten und Suche, siehe Abschnitt 7: grob 100–250 $ im Monat, bei 100.000 Nutzern deutlich mehr. E-Mails sind bis 300 am Tag frei, danach ab 9 $.

### Größte Hebel

| Nr. | Was | Wirkung | Aufwand |
|---|---|---|---|
| K1 | Drei Bildgrößen je Foto (Speicherkonzept, Schritt 4). Heute lädt auch eine kleine Kachel das große Bild. | Bringt den mittleren Fall etwa auf den niedrigen: bei 10.000 Nutzern rund 270 $ weniger. | mittel |
| K2 | Online-Punkt alle 60 s und „App ist offen“ alle 40 s (D5) | Gut ein Viertel aller Schreibvorgänge, dazu Lesen bei allen, die den Punkt sehen. Takt auf 2–3 Minuten oder Realtime Database. | klein |
| K3 | Jede kleine Änderung schickt die ganze Reise an alle Mitreisenden (D1) | Größter Teil der Datenmenge. Tage als eigene Einträge. | groß |
| K4 | Zwei Dauer-Abfragen je Reise für Mitteilungen (D4) | Etwa ein Zehntel der Lesevorgänge. Ein Postfach je Person. | mittel |
| K5 | Kommentare ohne Obergrenze (D3) | Schützt vor Ausreißern bei großen Reisen. | klein |
| K6 | Bildspeicher in der EU oder ein Dienst ohne Gebühr je Abruf | Der Posten „Bilder laden“ entfiele weitgehend, dafür Umbau der Zugriffsrechte. | groß |

**Empfehlung:** K1, K2 und K5 vor dem Start. Danach zuerst die echte Bildmenge messen; sie entscheidet über K6.

## 7. Lizenzen der Karten- und Datendienste

Nachgelesen am 31.12.2026. Für den privaten Test ist der Stand vertretbar, mit Ausnahme von Transitous. Entscheidungen E1–E7 vom 13.12. gelten weiter.

| Dienst | Bedingung | Bewertung vor dem Start |
|---|---|---|
| **Transitous** (ÖPNV) | Kommerziell verboten; Quelltext muss unter offener Lizenz stehen; Absprache ab rund 720 Anfragen am Tag; sichtbarer Quellen-Link | **Schon heute nicht erfüllt:** Das Repo hat keine Lizenz. Ersatz: eigener Server (E1). |
| **Photon** (Suche) | Nur für sehr gelegentliche Suchen, sonst eigener Server | Ersetzen (E4) |
| **Nominatim** | Höchstens 1 Anfrage je Sekunde für die ganze App, keine Vorschläge beim Tippen, muss ohne Update abschaltbar sein | Ersetzen (E4) |
| **OSRM, Valhalla** (Wege) | Spendenbetrieb; Bedingungen waren heute nicht abrufbar | Ersetzen (E4) |
| **Overpass** | Rund 10.000 Anfragen und 1 GB am Tag; ausdrücklich nicht als Unterbau für Apps | Vorab bauen |
| **Transitland** | Gratis-Pläne ohne kommerzielle Nutzung; sonst 1,50 $ je 1.000 Anfragen | Weglassen oder bezahlen (E3) |
| **MET Norway** (Wetter) | Unter 20 Anfragen je Sekunde insgesamt; Apps sollen über einen eigenen Zwischenspeicher gehen; Nennung | Eigene Funktion mit Zwischenspeicher |
| **OpenFreeMap** (Karte) | Keine Zusage zur Verfügbarkeit, kann jederzeit enden | In Ordnung, Ersatz bereithalten |
| **Esri** (Satellit) | 2 Mio. Kacheln im Monat frei, danach 0,15 $ je 1.000 | In Ordnung |
| **GitHub Pages** | Nicht für Geschäftsbetrieb; 100 GB im Monat; keine Passwort-Eingaben | Umziehen (E6) |

**Empfehlung L1:** Für Suche und Wege ist Stadia Maps ab 20 $ (1 Mio. Einheiten) oder 80 $ (7,5 Mio.) im Monat der einfachste Ersatz. **L2:** Lizenz für das Repo entscheiden, solange Transitous genutzt wird; das hängt mit deinem Plan zusammen, das Repo privat zu stellen.

## 8. Noch offen aus der Analyse vom 19.12.

- **Erledigt:** D1, S7, der `esc()`-Teil von S2; D2 auf dem Server nach Freigabe.
- **Offen:** D3, D4, D5, S2 (Policy), S3, S4, S5, S6. Alle oben eingeordnet.
- **Bewusst später:** S1 (nach TestFlight).

## 9. Vorgeschlagene Reihenfolge

1. **Sofort:** R1, R2, dann B1.
2. **Vor TestFlight mit Fremden:** B2, G2, G4, S8, K2, K5.
3. **Vor dem öffentlichen Start:** G1, G3, G5, L1, K1, B3, S1, S4–S6, S10, S11.
4. **Danach:** K3, K4, K6, S2, G6–G8.

## Quellen
[Firestore-Preise](https://cloud.google.com/firestore/pricing) · [eur3-Preise, Vergleich 1](https://techjacksolutions.com/mobile-tools/mobile-backends/firestore-pricing/) · [Vergleich 2](https://mobile-squad.com/apps/firepulse/firestore-cost-estimator/) · [Firebase-Preise](https://firebase.google.com/pricing?hl=EN) · [Cloud Storage](https://cloud.google.com/storage/pricing?e=48754805&hl=en) · [Cloud Run](https://cloud.google.com/run/pricing/?authuser=2) · [Sicherungen](https://firebase.google.com/docs/firestore/backups) · [Abrechnung trennen](https://docs.cloud.google.com/billing/docs/how-to/disable-billing-with-notifications) · [Transitous](https://transitous.org/api/) · [Photon](https://github.com/komoot/photon) · [Nominatim](https://operations.osmfoundation.org/policies/nominatim/) · [Overpass](https://dev.overpass-api.de/overpass-doc/en/preface/commons.html) · [Transitland](https://www.transit.land/plans-pricing/) · [MET Norway](https://docs.api.met.no/doc/TermsOfService) · [OpenFreeMap](https://openfreemap.org/tos/) · [Esri](https://location.arcgis.com/pricing/) · [Stadia Maps](https://stadiamaps.com/pricing/) · [GitHub Pages](https://docs.github.com/en/pages/getting-started-with-github-pages/github-pages-limits) · [Brevo](https://help.brevo.com/hc/en-us/articles/208589409) · [Bundesnetzagentur, Pflichten](https://www.bundesnetzagentur.de/DE/Fachthemen/DSC/1_Themen/PflichtenVermittlunggsdienste/artikel.html)
