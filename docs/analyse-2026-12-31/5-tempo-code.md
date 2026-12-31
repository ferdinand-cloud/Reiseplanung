# Teil 5 – Tempo, Offline und Code-Qualität (Web-App, Tests, Abläufe)

Stand 31.12.2026, geprüft von v1258 bis v1280. Teil der Gesamtanalyse (sechs Teile, je Thread ein Bericht).

**Gemessen:** Testbrowser (Chromium) im iPhone-Format, Prozessor normal und 4× gebremst, Firebase gesperrt. Große Datenmenge: 15 Reisen mit je 90 Orten, dazu Fotos in den 14 vergangenen Reisen und 60 Freunde.
**Grenzen:** Der Testbrowser hat keinen Grafikchip und ist nicht Safari. Gemessen ist der Rechenanteil der App, nicht die Bildrate am iPhone. Die Zahlen „vorher/nachher“ stammen von derselben Maschine.

## Kurzfassung

- **Größter Fund, behoben:** Beim Öffnen von Seiten und beim Verschieben der Karte rechnete der Browser die ganze Seite immer wieder neu. Seiten öffnen jetzt 2- bis 8-mal schneller (4× gebremst), die Karte kostet die App je Bild rund 2 statt 11 ms.
- **Offline, behoben:** Eine Fehlerseite des Servers ersetzte die App, auch danach ohne Netz. Bei totem Netz blieb der Bildschirm weiß.
- **Daten, behoben:** Gelöschte Mitteilungen kamen wieder, der Abgleich wiederholte sich nach Fehlern immer öfter, Kommentare und Freunde blieben nach einem Fehler bis zum Neuladen stehen.
- **Kein Speicherleck gefunden.**
- **Größte offene Hebel:** App verkleinert ausliefern (T1), Fotos erst laden, wenn sie sichtbar werden (T2), Testdatei aufteilen (Q1).

## 1. Behobene Fehler

Ursache und Lösung stehen ausführlich in `docs/FEHLERPROTOKOLL.md` und `docs/FALLEN.md` (Einträge 31.12.2026). Zu jeder Zeile gibt es einen Klicktest, außer bei 13 bis 15.

| Nr. | Was war falsch | Wirkung (Messwert) | Commit |
|---|---|---|---|
| 1 | Symbole: je Symbol gemessen, geschrieben, wieder gemessen; jedes Schreiben berechnete die ganze Seite neu | Tabelle unten | 7e9a3c6c (v1261) |
| 2 | Fotos im Arbeitsspeicher ohne Grenze, gleiches Foto mehrfach geladen | höchstens rund 48 MB, je Foto ein Abruf | 7e9a3c6c |
| 3 | Bildschleife der Karte lief unter Liste, Profil und Chats mit 60 Bildern je Sekunde weiter | 60 → 4 je Sekunde (Akku) | 7e9a3c6c |
| 4 | Gelöschte Kommentar-Mitteilungen kamen beim nächsten Start als ungelesen zurück; jeder Start las alle Kommentare seit dem ersten Start | liest nur noch ab dem neuesten Kommentar minus einen Tag | 7e9a3c6c |
| 5 | Abgleich: jeder Fehler und jede Eingabe startete eine eigene Wiederholung; eine gescheiterte Reise hielt die anderen auf; erster Abgleich lief doppelt | ein Zeitgeber, 15 s bis 5 min | 7e9a3c6c |
| 6 | Service Worker speicherte Fehlerseiten des Servers als App | 503 → App erscheint, auch offline | 7e9a3c6c |
| 7 | Kein Zeitlimit bei totem Netz | weiß ohne Ende → gespeicherte App nach 4 s (gemessen 5,7 s bis zur Anzeige) | 7e9a3c6c |
| 8 | Neue Version konnte bis zu 10 Minuten alte Dateien aufnehmen; Zeitzonen-Datei und PDF-Anzeige fehlten offline | fragt beim Server nach, beide bleiben nach Benutzung da | 7e9a3c6c |
| 9 | Kommentare, Freunde, eigenes Profil, private Reiseteile und der offene Chat meldeten sich nach einem Datenbank-Fehler nie wieder an | neue Anmeldung nach 15 s bis 5 min, höchstens fünfmal | 7e9a3c6c |
| 10 | Karte verschieben: Messung nach dem Zeichnen, Zeitzonen-Formatierer je Etappe und Bild neu, Prüfung der Leiste bei jedem Bild | Zeichnen je Bild 6,8 → 1,4 ms, App gesamt rund 11 → 2 ms (4× gebremst) | 1925b9fa (v1264) |
| 11 | Voller Gerätespeicher: nur ein Zwischenspeicher wurde geopfert, dann „Speichern fehlgeschlagen“ | drei weitere weichen vorher dem Plan | bbeda1fb (v1268) |
| 12 | Einladung ablehnen, Anfrage zurückziehen, Abstimmung beenden: Fehler ohne jede Meldung | Meldung erscheint (Test für „Ablehnen“) | a2a9cc43 (v1271) |
| 13 | ÖPNV-Daten Lissabon: Quelle seit November weg (404), der wöchentliche Lauf war mindestens fünf Wochen rot | neue Daten sind veröffentlicht: 29 Bahn-, Tram- und Fährlinien, 290 Buslinien (2.11.: 30 mit drei doppelten, 288). Zwischenzeitlich, am 31.12. von 18:42 bis etwa 19:00 UTC, fehlten durch meinen ersten Lauf dort alle Carris-Linien | 7d09de32, b7c74085, bda4d1d0 |
| 14 | Linienkarte: Verbindungsfehler beim Download brach einzelne Länder ab (03.12. Frankreich; am 31.12. trotz fünf Versuchen im Abstand von 20 s Italien, Dänemark, Griechenland, Finnland; deren letzter Stand blieb) | wiederholt jetzt fünfmal im Abstand von einer Minute. Zweiter Lauf am 31.12.: nur Spanien scheiterte, sein Stand vom Lauf davor ist vom selben Tag. Ganz gelöst ist es nicht → Q8 | 7d09de32, 192ae815 |
| 15 | Stadtpakete: unsortierte Fahrpläne wurden zerstückelt und verworfen; ein leeres Paket wurde ungeprüft veröffentlicht | Gegenprobe Barcelona gemischt: 0 → 113 Linien; sortiert unverändert. Ein Paket mit weniger als halb so vielen Linien wird nicht mehr veröffentlicht | b7c74085 |
| 16 | Menü „Suchen bei“ in der Kartensuche sprang beim Schließen der Tastatur um 57 Punkte und blieb dort | bleibt an seiner Stelle | 192ae815 (v1279) |
| 17 | Vier wackelige oder veraltete Klicktests (Foto-Kommentare, Weltansicht, Bildschleife, Platzhalter-Karte) | warten auf Zustände statt auf feste Zeiten | 7e9a3c6c, 1925b9fa |

**Messung zu Nr. 1** (15 große Reisen, 4× gebremst, längste Blockade in ms):

| Ablauf | vorher | nachher |
|---|---|---|
| Liste öffnen | 1408 | 166 |
| Alles neu zeichnen | 797 | 242 |
| Gemerkt | 570 | 139 |
| Tagesplan zeichnen | 547 | 88 |
| Profil öffnen | 422 | 207 |
| Reiseseite öffnen | 395 | 133 |
| Chats öffnen | 187 | 89 |

An den iPhone-Thread gemeldet: Die iPhone-App zieht den Merker aus Nr. 4 ebenfalls nicht mit (nur im Code gelesen).

## 2. Verbesserungen: Tempo und Offline

| Nr. | Was und wo | Messwert | Nutzen | Aufwand | Empfehlung |
|---|---|---|---|---|---|
| T1 | App verkleinert ausliefern (`tools/bauen.mjs`, Pages) | `index.html` 1.407 → 1.015 KB übertragen (−28 %); Rechenzeit beim Start **unverändert** | Seit 19.12. gab es 114 Versionen. Jede lädt die ganze Datei neu; bei langsamem Mobilfunk (1,6 Mbit/s) spart das rund 2 s je Version | mittel | **Ja, zuerst.** Lesbare Quelle bleibt in `src/` |
| T2 | Fotos erst laden, wenn sie fast sichtbar sind (`fillPhotos`, `16-tagesplan-planer-fotos.js`) | geladen/sichtbar: Rückblick 35/4, Profil 51/9, Liste 28/11 | weniger Speicher, Daten und Datenbank-Lesevorgänge | mittel | **Ja.** Vorlauf von etwa einer Bildschirmhöhe, damit nichts nachploppt |
| T3 | Kartenprogramm nicht mehr vor dem ersten Bild laden (`huelle.html`) | 249 KB übertragen, blockiert den Aufbau | Anmeldeseite früher sichtbar | klein bis mittel | Ja, zusammen mit T1 |
| T4 | Start in Etappen | längste Blockade beim Start 0,3 s, 4× gebremst 1,0–1,2 s; Anmeldeseite vollständig nach 2,4 s | App reagiert früher | mittel | Nach T1 und T3 |
| T5 | New-York-Daten aus dem Programm in eine eigene Datei | 134 KB in jeder Version | kleinere Updates für alle ohne New-York-Reise | klein bis mittel | Ja, zusammen mit T1 |
| T6 | Bildschleife auf der Karte nur bei Bewegung | auf der offenen Karte 60 Aufrufe je Sekunde, auch in Ruhe | Akku auf der Hauptseite | mittel | Ja, mit Prüfung am iPhone: der Bereich muss beim Ziehen sauber mitlaufen |
| T7 | Nur die geänderte Reise speichern (`save()`) | 16–56 ms je Änderung bei 15 großen Reisen, 4× gebremst | heute kaum spürbar, wächst mit der Zahl der Reisen | mittel | Später |
| T8 | Reisegröße: Warnung ab 700 KB, Sperre ab 950 KB | große Testreise: 25 KB | Schutz vor dem harten Limit der Datenbank | klein | **Von dir am 19.12. beschlossen, noch nicht gebaut** (Web und iPhone) |

## 3. Verbesserungen: Code und Gestaltung

| Nr. | Was und wo | Messwert | Nutzen | Aufwand | Empfehlung |
|---|---|---|---|---|---|
| C1 | Tote Gestaltungsregeln entfernen (`app.css`) | 236 Regeln ohne Verwendung und 931 überschriebene Angaben, zusammen 45 KB von 1.067 KB | übersichtlicher, etwas kleiner | klein | Ja, in einem ruhigen Moment ohne parallele Threads |
| C2 | Gestaltung in Stufen aufräumen | 9.615 Regeln, 996 `!important`, 157 `:has(`, 428 doppelte Selektoren; seit 19.12. von 962 auf 1.067 KB gewachsen | weniger Nebenwirkungen bei Änderungen | groß | Je Seite, wenn dort ohnehin gearbeitet wird |
| C3 | Alle Datenbank-Hörer auf `fbHorch` umstellen | 7 von rund 40 nutzen es, 3 weitere hatten schon eine Wiederanmeldung | auch Stories, Ankündigungen, Standort und Kosten erholen sich nach Fehlern | mittel | Ja |
| C4 | Verschluckte Fehler ins Fehlerprotokoll der App schreiben | 390 leere `catch`, 126 leere `.catch(…)`; Stichprobe: meist unkritisch (Aufräumen, Anzeige) | Fehler werden überhaupt sichtbar | mittel | Ja, zuerst bei Schreibvorgängen |
| C5 | Alte Datenübernahme beim ersten Start je Gerät (`acctMigrate`) | gilt auch nach einem Fehler als erledigt | alte Reisen könnten auf dem neuen Gerät fehlen | klein | Prüfen, ob noch alte Bestände da sind, dann entfernen |
| C6 | Kommentare ohne Obergrenze | lädt alle Kommentare der offenen Reise | Datenbank-Lesevorgänge | klein | Mit Teil „Sicherheit, Datenschutz und Kosten“ abstimmen |
| C7 | Ein gemeinsamer Bereich für alle Programmteile | 32.332 Zeilen, 4.077 Funktionen, 131 Aufrufe „alles neu zeichnen“ | leichter zu ändern | groß | Kein eigener Umbau, nur bei neuen Teilen trennen |

Unauffällig: toter Programmcode nur rund 4 KB, wortgleiche Funktionen rund 11 KB von 3,6 MB, keine Schaltfläche ohne Funktion, keine bekannten Sicherheitslücken in den geprüften Paketen (App, Tests, Server), Aktualisierungen klein.

## 4. Verbesserungen: Tests und Abläufe

| Nr. | Was und wo | Messwert | Nutzen | Aufwand | Empfehlung |
|---|---|---|---|---|---|
| Q1 | `tests/smoke.mjs` je Bereich aufteilen | 21.394 Zeilen, alle hängen neue Tests ans Ende. Heute zweimal: Zusammenführen ergab eine kaputte Testdatei auf main (einmal durch mich, nach wenigen Minuten behoben) | keine Konflikte, betroffene Tests schneller zu finden | mittel | **Ja** |
| Q2 | Meldung, wenn ein geplanter Lauf rot ist (Stadtpakete, Linienkarte, Ortsdaten) | Stadtpakete seit 30.11. jede Woche rot, niemand sah es; Linienkarte am 3. und 31.12. teilweise rot | veraltete Daten fallen sofort auf | klein | **Ja**, wie beim iPhone-Nachtlauf |
| Q3 | Feste Wartezeiten abbauen | 3.344 Stellen, zusammen 19 Minuten (19.12.: 3.029) | schnellere, stabilere Tests | groß, in Stufen | Bei jedem wackeligen Test mit erledigen |
| Q4 | Langsamste Tests teilen | 99 s, 82 s und 75 s; Mittelwert 11 s | Volllauf etwas kürzer | klein | Ja |
| Q5 | Testlücken | Aufzeichnung aller Klicktests: 3.845 von 4.099 Funktionen laufen mindestens einmal (94 %), 254 nie. „Läuft“ heißt nicht, dass das Ergebnis geprüft wird | Fehler fallen vor dir auf | mittel | Zuerst die Lücken unter der Tabelle |
| Q6 | Klicktests zusätzlich mit Safari-Technik (WebKit) | heute nur Chromium | iPhone-Eigenheiten früher sehen | mittel | Als Nachtlauf mit etwa 20 Kernabläufen |
| Q8 | Gescheiterte Länder der Linienkarte am Ende auf einem neuen Rechner wiederholen | 2. Lauf am 31.12.: 5 Minuten lang jede Verbindung zum Karten-Server abgelehnt, andere Rechner kamen gleichzeitig durch. Vermutlich ist die Adresse des Rechners gesperrt (nicht belegt) | kein Land bleibt einen Monat alt | klein | Ja, zusammen mit Q2 |
| Q7 | Alte Dateien und Zweige aufräumen | Repository 2,1 GB, davon 604 MB Bildschirmfotos in alten Zweigen; 234 Zweige. Veraltete Testkopie `smoke.mjs` im Hauptordner (1,4 MB), `demo-3d.html` ohne Verweis | schnellere Kopien | klein | Ja, nach deiner Freigabe. Die Testkopie wollte ich löschen, das hat die Sicherheitsprüfung nicht zugelassen |

**Nie ausgeführt in den Tests** (Stand v1264, Auswahl nach möglichem Schaden):

- Mitteilungen einschalten (`pushEin`, `pushSave`)
- Einladung annehmen und verschicken (`invAccept`, `invSend`, `invWatch`)
- Sichtbarkeit einzelner Orte ändern (`setItemVis`, `openItemVis`)
- Benutzername ändern (`setUsername`), Nutzungsbedingungen annehmen (`tosAccept`)
- Fotos aus der Fotomediathek übernehmen und verschieben (`libApply`, `phMoveTo`), Datei im Speicher löschen (`spDel`)
- Abrechnung: Eintrag löschen (`kstEdDel`)
- Story weiterverbreiten (`stRepost`)
- Zwischenstopp auf der Karte setzen (`openViaMove2`, `openViaPop`)

**Volllauf auf GitHub:** Von 100 Läufen zwischen 20. und 31.12. waren 45 grün, 23 rot, 31 abgebrochen und 1 lief noch (19.12.: 28 grün, 43 rot, 27 abgebrochen). Ein Lauf dauert rund 11 Minuten. Die Abbrüche sind gewollt, es zählt der neueste Stand.

## 5. Dokumentation

Rund 1.440 im Text genannte Funktions- und Dateinamen gegen den Code geprüft: 24 gibt es nicht mehr oder sind Beispiele, außerdem passen 14 genannte Testnamen nicht wörtlich. Die Pflichtdateien sind also aktuell. `docs/FEHLERPROTOKOLL.md` ist mit 351 KB sehr lang; ein Archiv je Quartal würde reichen (Aufwand klein).

## 6. Stand der Analyse vom 19.12.2026

| Punkt | Stand heute |
|---|---|
| W1 Verkleinern | offen → T1. Neu gemessen: spart Übertragung, nicht Rechenzeit |
| W2 Gestaltung zu groß | offen, um 11 % gewachsen → C1, C2. Die spürbare Folge (Stocken) ist mit Nr. 1 und 10 weitgehend behoben |
| W3 Karte blockiert den Start | offen → T3 |
| W4 lange Blöcke beim Start | offen → T4 |
| W5 speichert alle Reisen | offen, neu gemessen unkritisch → T7 |
| W6 Bereiche komplett neu gezeichnet | offen, seit Nr. 1 deutlich billiger |
| W7 ein Bereich für alles | offen → C7 |
| W8 New-York-Daten für alle | offen → T5 |
| W9 neue Version fragt alles neu an | erledigt: unveränderte Dateien kosten nur eine kurze Rückfrage (304), nachgemessen |
| T1 Volllauf meist rot | deutlich besser (28 → 45 grün) |
| T2 feste Wartezeiten | offen, mehr geworden → Q3 |
| T3 eine Testdatei | offen, größer geworden → Q1 |
| T4 abgebrochene Läufe | gewollt, kein Handlungsbedarf |

## 7. Geprüft und in Ordnung

- **Speicherlecks:** 16 Abläufe je 8× geöffnet und geschlossen. Keine zurückbleibenden Elemente oder Hörer, je Durchlauf 6–95 KB (am meisten Weltkarte und Karten-Menü).
- **Ruhe:** keine laufenden Animationen, keine Neuberechnung, solange niemand tippt.
- **Abmelden:** alle Haupt-Hörer werden beendet.
- **Private Reiseteile bei langsamem Netz:** kommen sie später als 8 s, geht nichts verloren (im Code nachvollzogen).
- **Live geprüft (v1269):** sieben der neuen Tests gegen die Live-Seite, dazu Start, zweiter Start und Start ohne Netz.

## 8. Vorschlag für die Reihenfolge

1. T1 mit T3 und T5: kleinere Updates für alle.
2. Q2 und Q1: Fehler fallen auf, Threads stören sich weniger.
3. T2: Fotos nach Sichtbarkeit.
4. T8: der schon beschlossene Größenschutz.
5. C3 und C1.
