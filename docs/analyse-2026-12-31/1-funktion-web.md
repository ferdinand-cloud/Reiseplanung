# Gesamtanalyse 31.12.2026 · Teil 1 von 6: Funktion der Web-App

Stand: Web-App v1283. Gestaltung, Sicherheit, Tempo, iPhone-App und Produkt stehen in den Teilen 2 bis 6.

## Kurzfassung

- **37 eindeutige Fehler behoben**, jeder mit Klicktest. Die sechs schwersten:
  1. Geplante und private Orte einer neuen Reise kamen nie im Konto an, nur auf dem eigenen Gerät (F21).
  2. Bearbeiteten zwei Personen gleichzeitig denselben Ort oder Tag, ging eine Änderung verloren (F8).
  3. „Rückgängig“ nahm auch Änderungen der Mitreisenden zurück (F1).
  4. Eine zurückgenommene Veröffentlichung blieb öffentlich, wenn man dabei kein Netz hatte (F27).
  5. „Sicherung laden“ überschrieb ohne Rückfrage neuere Änderungen aller Mitreisenden (F28).
  6. Beobachter mit nur einer Reise konnten sie nicht verlassen (F34).
- **30 Verbesserungen dokumentiert, nicht gebaut.** Mein Vorschlag für die ersten fünf:
  1. Tagebuchtext eines Tages lässt sich in der Web-App nicht neu schreiben (V1).
  2. Anfragen direkt in den Mitteilungen annehmen (V2).
  3. Nach Mitternacht auf den neuen Tag springen (V3).
  4. Privatsphäre-Einstellungen für alle Geräte statt je Gerät (V4).
  5. Jahr bei vergangenen und jahresübergreifenden Reisen zeigen (V5).
- Die übrigen Wege liefen in fünf Durchgängen ohne JavaScript-Fehler.

## 1 So wurde geprüft

Prüfstand: die echte App mit nachgebautem Server (Firebase-Emulatoren) und den **echten Datenbankregeln**, mehrere Personen gleichzeitig in eigenen Browsern. Keine Daten echter Konten wurden angefasst.

| Durchgang | Was |
|---|---|
| 1 Alles antippen | Automatisch die sichtbaren Knöpfe aller Hauptbereiche, iPhone-Format und Laptop, dazu als Admin und als Beobachter |
| 2 Inhalte | Tagesplan, Notizen, Fotos, Kommentare, Chat, Gruppe, Abstimmung, Stories, Veröffentlichen, Entdecken |
| 3 Zusammen | Einladen, Annehmen, Ablehnen, Freundschaft, Abrechnung, Mitverfolgen-Link, Listen-Link, Ankündigen, Tipps, PDF, Sicherung |
| 4 Grenzfälle | Fünf Zeitzonen, Zeitumstellung, Jahreswechsel, Mitternacht, 130 Orte, sehr lange Namen, 320 bis 1440 Punkt Breite, ohne Netz, langsames Netz, leeres Konto |
| 5 Gegeneinander | Gleichzeitig bearbeiten, entfernen und löschen, während jemand tippt, verlassen, Papierkorb und Wiederherstellen |

**Grenzen:** Der Prüfstand läuft in Chromium. iOS-Safari (Gesten, Tastatur, Kamera, GPS unterwegs), echte Push-Mitteilungen und E-Mails sind nicht geprüft. Ortssuche und Fahrplan waren nachgebaut oder abgeschaltet.

## 2 Behobene Fehler

| Nr | Was | Wo | Version · Commit |
|---|---|---|---|
| F1 | „Rückgängig“ nahm auch Änderungen anderer zurück | überall | v1259 · 07a69300 |
| F2 | Abfahrtszeiten und „jetzt“ außerhalb New Yorks falsch | ÖPNV | v1259 · 07a69300 |
| F3 | „Heute“ nach New Yorker Datum | Profil, Reisepass, Jahresrückblick | v1259 · 07a69300 |
| F4 | Zeitraum falsch beschriftet | Reisen | v1259 · 07a69300 |
| F5 | „Jemand ist in …“ ohne Namen und Nachrichtenknopf | Startbild für Beobachter | v1259 · 07a69300 |
| F6 | „Seit deinem letzten Besuch“ beim allerersten Besuch | Startbild für Beobachter | v1259 · 07a69300 |
| F7 | Koffer-Bild angeschnitten | Konto ohne Reise | v1259 · 07a69300 |
| F8 | Gleichzeitige Änderungen am selben Ort, Tag oder an Unterkünften gingen verloren | Abgleich | v1260 · 4aca8b2d |
| F9 | Beobachter-Hinweis lag unter Griff und × | Karte | v1262 · c76c1b0e |
| F10 | Rundreise zählte nur das Land des ersten Ziels | Reisepass | v1262 · c76c1b0e |
| F11 | „@“ als Anfangsbuchstabe im Kreis | Abrechnung | v1262 · c76c1b0e |
| F12 | Neue Fotos anderer blieben als kaputtes Bild stehen | Ort, Tagesplan | v1267 · ccef3b03 |
| F13 | Offener Ort zeigte Änderungen anderer nicht | Ort | v1267 · ccef3b03 |
| F14 | „Niemand mit diesem Namen“, obwohl Namen noch luden | Kommentar mit @ | v1267 · ccef3b03 |
| F15 | Inseln ab fünf Ausgaben zusammengedrückt | Abrechnung | v1270 · e0910138 |
| F16 | Speichern hing ohne Netz | Abrechnung | v1270 · e0910138 |
| F17 | Falsche Zahlung wurde abgehakt | Abrechnung | v1270 · e0910138 |
| F18 | Einstellungen zweier Personen überschrieben sich | Abrechnung | v1270 · e0910138 |
| F19 | Wechselkurse nach Wechsel der Währung falsch | Abrechnung | v1270 · e0910138 |
| F20 | „×“ statt „€“ bei „Gleich“ | Abrechnung | v1270 · e0910138 |
| F21 | Geplante und private Orte neuer Reisen fehlten auf anderen Geräten und bei Mitreisenden | Abgleich | v1273 · 18bccbf6 |
| F22 | Lange Wörter abgeschnitten | Tagesplan, Ort, Reiseseite | v1273 · 18bccbf6 |
| F23 | Zweite Zeile des Offline-Hinweises unlesbar | Karte | v1277 · c9a5fba4 |
| F24 | Privat markierte Orte steckten im Listen-Link | Gemerkt › Teilen, Ziele › Teilen | v1277 · c9a5fba4 |
| F25 | Anfrage zum Mitverfolgen erschien auf einem neuen Gerät nie | Mitreisende | v1277 · c9a5fba4 |
| F26 | „PERMISSION_DENIED: evaluation error“ bei zweiter Anfrage | Mitverfolgen-Link | v1277 · c9a5fba4 |
| F27 | Zurückgenommene Veröffentlichung blieb öffentlich (ohne Netz oder während des Hochladens), ebenso der Schalter „Veröffentlichte Orte teilen“ | Entdecken | v1278 · 2303bbe8 |
| F28 | „Sicherung laden“ überschrieb neuere Änderungen ohne Rückfrage | Einstellungen › Daten | v1280 · ccec65f2 |
| F29 | Sicherung einer anderen Person legte den Abgleich dauerhaft lahm | Einstellungen › Daten | v1280 · ccec65f2 |
| F30 | „1 Mitglieder“ | Gruppen-Chat | v1280 · ccec65f2 |
| F31 | Wer beim Bearbeiten aus der Reise entfernt wurde, behielt sie mit dauerhaft rotem Abgleich. Jetzt geht sie weg, mit Hinweis | Abgleich | v1281 · be5badd2 |
| F32 | Offenes Profil zog nach der angenommenen Anfrage nicht nach | Profil anderer | v1281 · be5badd2 |
| F33 | „Angefragt“ unten abgeschnitten | Profil anderer | v1281 · be5badd2 |
| F34 | Beobachter mit nur einer Reise konnten sie nicht verlassen | Reise verlassen | v1282 · 451c6296 |
| F35 | Fügten zwei Personen gleichzeitig am selben Ort Fotos hinzu, blieb nur ein Teil davon (Teil 2, V12) | Fotos | v1283 · ccc55efb |
| F36 | Eigene wartende Änderung an einem Ort ging verloren, wenn jemand ihn gerade privat stellte oder den Haken entfernte | Abgleich | v1283 · ccc55efb |
| F37 | Foto landete in der falschen Reise, wenn man während des Hinzufügens die Reise wechselte | Fotos | v1283 · ccc55efb |

Ursache, Lösung und Test stehen je Eintrag in `docs/FEHLERPROTOKOLL.md`. **Zu F21:** Ältere Reisen werden nachgeholt, sobald ein Gerät, das sie noch vollständig hat, die App öffnet.

**Für die iPhone-App zu prüfen** (von mir nicht geprüft): F8, F21, F27, F31 und F34 betreffen Abläufe, die es dort ebenso gibt, ebenso F36 und F37.

## 3 Verbesserungen (nur dokumentiert)

Aufwand: klein = bis ein halber Tag, mittel = ein bis zwei Tage, groß = mehr (grobe Schätzung).

### Zuerst

| Nr | Was | Wo | Beleg | Nutzen | Aufwand | Empfehlung |
|---|---|---|---|---|---|---|
| V1 | Tagebuchtext eines Tages lässt sich nicht neu schreiben. Vorhandener Text steht in der Ansicht, in „Alle Tage“ und im Rückblick, am Handy beim Planen aber nicht. Notizen je Ort gehen. Beobachtern zählt die Startseite trotzdem „Tagebucheinträge“. | Tagesplan | Tag mit und ohne Text am Handy geöffnet: kein Feld. Am Laptop gibt es das Feld nur, wenn schon Text da ist (`journalBlock`) | Tagebuch ist ein Kern der App, heute geht es nur am iPhone | mittel | **Bauen.** Zeile „Wie war der Tag?“ unter dem Plan, wie iPhone-App |
| V2 | Einladungen und Freundschaftsanfragen lassen sich in den Mitteilungen nicht direkt annehmen. Man tippt, landet in einem weiteren Bereich, nimmt dort an. Danach öffnet sich die Reise nicht, die Mitteilung bleibt unverändert. | Mitteilungen | zwei Personen, beide Wege durchgespielt | häufigster Weg neuer Leute in die App | klein bis mittel | **Bauen.** ✓ und × in der Zeile, danach „angenommen“ und „Reise öffnen“ |
| V3 | Bleibt die App über Nacht offen, zeigt sie morgens weiter den gestrigen Tag. | Karte, Tagesplan | Uhr auf 0:05 gestellt, auch nach Zurückkehren in die App | unterwegs jeden Morgen ein Tipp weniger | klein | **Bauen.** Beim Zurückkehren nach Datumswechsel auf heute, wenn vorher „heute“ gewählt war |
| V4 | „Neues startet als privat“ und „Veröffentlichte Orte teilen“ gelten nur auf dem Gerät, auf dem man sie einstellt. | Einstellungen › Privatsphäre | im Quelltext nur auf dem Gerät gespeichert (`rp-defvis`, `rp-recshare`) | wer am Handy „privat“ wählt, erwartet das auch am Laptop | mittel | **Bauen**, auch in der iPhone-App. Neues Feld im privaten Bereich des Kontos |
| V5 | Zeiträume ohne Jahr: „29.12.–2.1.“ bei einer Reise von 2025, „20.3.–5.4.“ für 2027. | Reisen, Planer, Ankündigung | Bilder aus drei Bereichen | Verwechslung bei älteren und späteren Reisen | klein | **Bauen.** Jahr zeigen, sobald es nicht das laufende ist |

### Wege und fehlende Funktionen

| Nr | Was | Wo | Beleg | Nutzen | Aufwand | Empfehlung |
|---|---|---|---|---|---|---|
| V6 | PDF nur vom Erlebten. Vor der Reise lässt sich der Plan nicht drucken. | Reise › PDF | nur erledigte Orte erscheinen | Plan für unterwegs oder Mitreisende ohne App | mittel | Auswahl „Rückblick“ oder „Plan“ |
| V7 | Im PDF liegt die Route als gerade Linie auf leerer Fläche, ohne Karte. | Reise › PDF | erzeugtes PDF | wirkt unfertig, gegen die Regel „keine Luftlinien“ | mittel | Kartenbild einsetzen oder die Fläche weglassen |
| V8 | Löscht der Besitzer die Reise, während andere sie offen haben, verschwindet sie ohne Erklärung. | Karte | zwei Personen | man sucht sonst den Fehler bei sich | klein | „@lena hat die Reise gelöscht“ |
| V9 | Offene Einladungen fehlen auf der Reiseseite, dort steht „Nur du“. | Reiseseite | Einladung verschickt | man lädt doppelt ein | klein | „1 eingeladen“ |
| V10 | Wer einen Listen-Link ohne Konto öffnet, sieht auf der Anmeldeseite keinen Hinweis auf die Liste. Beim Mitverfolgen-Link gibt es ihn. | Anmeldung | Link ohne Anmeldung geöffnet | Grund für das Konto wird klar | klein | gleiche Zeile wie beim Mitverfolgen-Link |
| V11 | Zielorte einer laufenden Reise zählen als besucht, bevor man dort war. | Profil, Reisepass | Reise mit zwei Zielen, zweites ab morgen | Zahlen stimmen | klein | erst ab Ankunftstag zählen |
| V12 | „Mehrere auf einmal“ erkennt genaue Daten nicht („31.12.2023 - 2.1.2024“); die Zeile ist abgewählt. | Reise nachtragen | vier Zeilen eingefügt, eine nicht erkannt | Übernahme aus Listen und Kalender | klein | Datumsangaben mitlesen |
| V13 | „Besucht“ ist bei leerem Konto eine Zeile Text ohne Knopf. | Besucht | leeres Konto | kein totes Ende | klein | „Erste Reise anlegen“ und „Reise nachtragen“ wie im Profil |
| V14 | Beobachter sehen im eigenen Profil „Alle 0“ und „Erste Reise anlegen“, die beobachtete Reise steht versteckt unter „Beobachtet“. | Profil | Konto nur mit beobachteter Reise | Beobachter finden ihre Reise | klein | Gibt es nur beobachtete Reisen, mit „Beobachtet“ starten |
| V15 | Entdecken mischt Beispielkarten vor echte Beiträge, wenn es in der Gegend keine Yovamo-Orte gibt. | Entdecken | Beitrag in Lissabon veröffentlicht, Beispiel stand davor | Echtes zuerst | klein | Beispiele ans Ende oder weg, sobald ein echter Beitrag da ist |
| V16 | Fotos gehen erst hoch, wenn „Text zu den Fotos“ geschlossen ist. Andere sehen so lange einen Platzhalter. | Fotos | zwei Personen | Fotos schneller bei allen | klein | sofort hochladen, Text nachreichen |
| V17 | Belegfotos brauchen Internet. | Abrechnung | Flugmodus | im Restaurant ohne Netz | mittel | Warteschlange wie bei Reisefotos |
| V18 | Schreiben zwei Personen gleichzeitig am selben Notiztext, gewinnt der jüngere Stand. | Notiz, Tagebuch | zwei Personen | seltene, aber ärgerliche Verluste | mittel | beide Fassungen untereinander behalten |

### Hinweise und Anzeige

| Nr | Was | Wo | Beleg | Nutzen | Aufwand | Empfehlung |
|---|---|---|---|---|---|---|
| V19 | „Offline“ verdeckt dauerhaft Reisename und Tagauswahl (bisher gewollt: „bleibt“). | Karte | Bild | Wechsel des Tags ohne Netz | klein | nach einigen Sekunden zu kleinem Symbol schrumpfen |
| V20 | Kartenbeschriftung englisch („Lisbon“). | Karten in Web und iPhone | Kartenstil | deutsche App, deutsche Namen | klein | deutsche Namen der Karte nutzen, sonst örtlicher Name |
| V21 | Konto ohne Reise wartet bei jedem Start bis zu 4 Sekunden auf „Lade deine Reisen …“. | Start | gemessen | erster Eindruck | klein | nach Antwort des Servers sofort weiter |
| V22 | „Fahrplan-Auskunft nicht erreichbar“ in der Etappenzeile abgeschnitten. | Tagesplan | Bild | lesbar | klein | „Kein Fahrplan“ |
| V23 | Hinweis „Blickrichtung nicht erlaubt …“ erscheint schon beim Start. | Karte | Bild | keine Meldung ohne Anlass | klein | erst beim Tipp auf die Blickrichtung |
| V24 | Neue Mitteilung erscheint zusätzlich als Meldung unten, obwohl man auf „Mitteilungen“ ist. | Mitteilungen | Bild | nichts doppelt | klein | dort weglassen |
| V25 | Namen in Mitteilungen mal mit, mal ohne @ („@fremd möchte …“, „lena fährt nach Tokio“). | Mitteilungen, Tipps | Bild | einheitlich | klein | überall @ |
| V26 | Langer Reisename läuft beim Anlegen aus der Zeile. | Neue Reise | Bild | man sieht, was man tippt | klein | Feld wächst auf zwei Zeilen |
| V27 | „E-Mail bestätigen“ ohne Gestaltung; bei zwei Fehlern in der Registrierung ist das falsche Feld rot. | Anmeldung | durchgespielt | erster Eindruck | klein | wie die Anmeldeseite, jedes Feld einzeln prüfen |
| V28 | Für neue Konten erscheinen Einführung, Nutzungsbedingungen und Meldung übereinander. | erster Start | durchgespielt | ruhiger Einstieg | klein | nacheinander |
| V29 | „Gesehen“ einer Story hat das × links, der Reisepass ebenso (Regel: rechts). | Story, Reisepass | Bild | Regel vom 08.12. | klein | nach rechts |
| V30 | Neue Story spricht von „Foto vom iPhone“, auch auf Android und am Laptop. | Neue Story | Bild | stimmt überall | klein | „von deinem Gerät“ |

## 4 Was schon gut ist

- Alle Rollen verhalten sich richtig: Admin, Mitreisende und Beobachter sehen genau die Knöpfe, die sie nutzen dürfen, und die Regeln auf dem Server lehnen den Rest ab.
- Private Orte und Notizen sind für Beobachter und Fremde auf dem Server unsichtbar, nicht nur ausgeblendet.
- 130 Orte mit sehr langen Namen öffnen in 46 bis 71 ms, nichts läuft über den Rand.
- Fünf Zeitzonen und Zeitumstellung zeigen dieselben Tage; nur „heute“ unterscheidet sich, wie es soll.
- Chat, Gruppen, Abstimmungen, Stories, Tipps, Papierkorb: ohne Fund.

## 5 Ältere Berichte

- **08.12.2026:** Aus diesem Bericht habe ich keinen offenen Punkt zur Funktion wiedergefunden.
- **19.12.2026:** Offen sind dort nur Punkte zu Tempo, Sicherheit und Tests; siehe Teile 4 und 5.
- **Rundgang 21.12.:** Lange Listen (Fund H) sind schnell, Entdecken am Laptop (Fund C) steht mittig: beide erledigt.
- **Messenger 25.12.:** Bewusst liegen Gelassenes habe ich nicht wieder geöffnet.

## 6 Offen und nicht nachgestellt

- Der Klicktest „Reisepass mit Weltkugel“ schlug lokal einmal fehl und lief danach. Vermutlich Last auf dem Prüfrechner, nicht belegt.
- Volltest v1282: ein Test rot („Doppeltipp auf Ort/Foto im Plus“). Kein App-Fehler: Gesendet wurde genau einmal, der Test sah zu früh nach. Er wartet jetzt auf das Senden.
