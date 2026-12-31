# Gesamtanalyse 31.12.2026 · Teil 3 von 6: Gestaltung und Bedienbarkeit

Stand: Web-App v1276 (main `4a1081a`). Geprüft hauptsächlich die Web-App, dazu die vorhandenen Vergleichsbilder der iPhone-App.

## Kurzfassung

- **Gesamtbild:** Die Designsprache „Helles Glas, Pastell-Tage“ ist weitgehend durchgezogen. Hell und Dunkel sind stimmig, kein Bereich ragt über den Rand, keine Seite lässt sich seitlich verschieben, jeder Knopf hat einen Namen für Screenreader, 131 Ansichten liefen ohne einen einzigen JavaScript-Fehler.
- **14 eindeutige Fehler behoben** (Abschnitt 2), mit neuem Klicktest „Gestaltung 31.12.“.
- **26 Verbesserungen dokumentiert, nicht gebaut** (Abschnitt 3). Die fünf mit dem größten Nutzen:
  1. Leise graue Schrift und weiße Zahlen auf Pastellkreisen sind zu schwach lesbar (V1, V2).
  2. Viele Tippflächen liegen unter 44 Punkt, allen voran die Leiste unten auf der Karte (V3).
  3. Die App folgt der Schriftgröße des iPhones nicht; dazu 34 verschiedene Schriftgrößen (V4, V5).
  4. Einstieg für Neue: Symbole oben und unten erklären sich nicht selbst (V8, V9).
  5. iPad hochkant und kleines iPhone zeigen ein gestrecktes bzw. gequetschtes Handy-Layout (V14, V15).

## 1 So wurde geprüft

Drei Durchgänge, jeder Fund am Bild und an der Messung gegengeprüft.

| Durchgang | Was | Umfang |
|---|---|---|
| 1 Rundgang | 131 Ansichten (Karte, Tagesplan, Reisen, Planer, Rückfragen, Profil, Konto, Entdecken, Chat, Sonstiges) als Bild und Messung | 8 Läufe: iPhone 390×844 hell und dunkel, quer 844×390 hell und dunkel, Laptop 1440×900 hell und dunkel, iPad 820×1180, kleines iPhone 320×568 = 1048 Bilder |
| 2 Messen | Tippflächen, Kontrast (WCAG), Schriftgrößen und -stärken, kräftige Farben, Abgeschnittenes, Überlappungen, Felder ohne Namen; Tastatur und Fokus am Laptop; Screenreader-Auszeichnung | je Ansicht automatisch, dazu Stichproben von Hand |
| 3 Wege und Regeln | Einstieg für Neue, Begriffe, Animationen gegen `docs/BEWEGUNG.md`, Stand der Funde vom 08.12., Vergleich mit iPhone-Bildern vom 21.12. | Quelltext und Bilder |

Werkzeug: `docs/analyse-2026-12-31/3-gestaltung/werkzeug/` (Weiterentwicklung des Messwerkzeugs vom 08.12.). Aufruf: `PROF=phone|quer|laptop|ipad|klein DARK=1 node lauf.mjs`, Auswertung `node auswerten.mjs <ordner> <kategorie>`. Die Ansichtenliste `ansichten.mjs` lässt sich für künftige Rundgänge weiterverwenden.

Kennzahlen je Format (verschiedene Stellen, nicht Ansichten):

| Format | Tippfläche < 44 | Kontrast unter Soll | Schrift < 11 px | abgeschnitten | über den Rand |
|---|---|---|---|---|---|
| iPhone hell | 270 | 402 | 17 | 7 | 0 |
| iPhone dunkel | 270 | 138 | 17 | 7 | 0 |
| quer hell | 214 | 301 | 17 | 5 | 0 |
| Laptop hell | 240 | 399 | 19 | 6 | 0 |
| iPad hell | 268 | 402 | 19 | 4 | 0 |
| kleines iPhone | 249 | 350 | 17 | 21 | 0 |

Grenzen: Geprüft wurde in Chromium, nicht auf einem echten iPhone. Gesten, Tastatur und VoiceOver am Gerät sind nicht abgedeckt. Vier Ansichten ließen sich im Rundgang nicht öffnen (Einplanen, Abonnenten, Story ansehen, Reise ankündigen) und sind nicht bewertet.

## 2 Behobene Fehler

Commits: `21c602d` (v1268 nach Zusammenführung `fa2c196`), `b3df06f` mit Korrektur `7ad9c01` (v1275), `4a1081a` (v1276). Test: „Gestaltung 31.12.“ in `tests/smoke.mjs`. Einträge in `docs/FEHLERPROTOKOLL.md` und `docs/FALLEN.md`.

Vorher: ![Vorher](3-gestaltung/01-fehler-vorher.png)
Nachher: ![Nachher](3-gestaltung/02-fehler-nachher.png)

| Nr | Was | Wo | Lösung | Commit |
|---|---|---|---|---|
| F1 | Umschalter Mitreisende, Beobachter erschien als zwei eckige Systemknöpfe | Reise › Einladen | Graue Kapsel, gewählt hell, wie die übrigen Umschalter | 21c602d |
| F2 | Zweite Zeilen abgeschnitten („dein Anteil“, „ausgeglichen“, Währung) | Reiseseite › Abrechnung | Inseln werden nicht mehr zusammengedrückt | 21c602d |
| F3 | Leiste unten lag über der Demo und verdeckte die Pfeile | Einstellungen › Hilfe › App-Demo | Leiste ist weg, solange die Demo offen ist | 21c602d |
| F4 | Kopf „Alle Tage“ auf Höhe des Griffs, × über dem Pfeil der ersten Zeile | Tag wählen › Alle Tage | Abstand oben, Platz für das × | 21c602d |
| F5 | Elf Stellen mit Schriftstärke 700 trotz Regel „nichts über 600“ | Tageskreise der Kartenansicht, Zähler, Reisepass-Zahlen, Chat | Auf 600; Test prüft jetzt die ganze Gestaltung | 21c602d |
| F6 | Technisches Englisch in der Fehlermeldung: „Weg konnte nicht berechnet werden (Failed to fetch)“ | Navigation unterwegs | Deutscher Text; ohne Netz „Keine Internetverbindung“ | 21c602d |
| F7 | Meldungen unten wurden von Screenreadern nicht vorgelesen | überall (Toast) | Als Statusmeldung ausgezeichnet | 21c602d |
| F8 | Acht Eingabefelder ohne Namen | Chat-Eingabe, Notiz, Neue Gruppe, Einladen per E-Mail, Benutzername, Suche, Gruppenname | Namen ergänzt | 21c602d |
| F9 | Zwei unsichtbare Dateifelder in der Tab-Reihenfolge | Tastaturbedienung am Laptop | Aus der Reihenfolge genommen | 21c602d |
| F10 | Anleitung nach zwei Zeilen abgeschnitten: „Standortzugriff abgelehnt. Erlaube ihn unter Einstellungen › Datenschutz ›…“ | Meldung unten | Bis vier Zeilen | b3df06f |
| F11 | Letzte eckige Kästchen trotz Regel „runder Kreis, keine eckigen Kästchen“ | Erledigte ausblenden, Karten-Menü am Laptop und quer, Registrierung, Rückblick-Story | Runder Kreis, gewählt Akzent mit Haken, im Dunkeln dunkler Haken | b3df06f |
| F12 | Link in fremdem Blau (#3B82F6, die Variable gab es nie) | Registrierung, Nutzungsbedingungen | Akzent | 4a1081a |
| F13 | „Lage gesetzt“ in Grün (Fund 14 vom 08.12., bisher offen) | Reise bearbeiten › Reiseziel | Akzent | 4a1081a |
| F14 | Leertext sprach noch von „Follower“ | Mitteilungen (ältere Fassung) | Gleicher Wortlaut wie im Profil: „neue Freunde“ | 4a1081a |

Kästchen nachher (Laptop hell und dunkel): ![Kästchen](3-gestaltung/03-kaestchen-nachher.png)

Hinweis in eigener Sache: Beim Zusammenführen für `b3df06f` gerieten Konfliktmarken in `src/app.css`. Die Prüfung „Bauen“ schlug an, die Veröffentlichung dieses Stands wurde abgebrochen, die Korrektur `7ad9c01` folgte nach wenigen Minuten. Live war der fehlerhafte Stand nicht.

## 3 Verbesserungen (nur dokumentiert)

Aufwand: klein = unter einer Stunde, mittel = halber Tag, groß = mehr als ein Tag.

### Lesbarkeit

| Nr | Was | Wo | Beleg | Nutzen | Aufwand | Empfehlung |
|---|---|---|---|---|---|---|
| V1 | Leise Schrift #7E8088 erreicht 3,9:1 auf Weiß und 3,5:1 auf dem Grund der Bereiche (Soll 4,5:1). Betrifft zweite Zeilen, Überschriften, Platzhalter. | fast jede Ansicht, hell | Messung: 402 Stellen hell, 138 dunkel | Besser lesbar draußen in der Sonne, gerade unterwegs | klein | Leise Farbe im Hellen auf etwa #6B6D75 abdunkeln (4,9:1). Dunkel passt schon fast. |
| V2 | Weiße Zahl auf Pastell-Tageskreis 2,2 bis 2,9:1 | Tageskreise, Stopp-Nummern, Tag wählen | Messung, z. B. Weiß auf #D8A06C 2,3:1 | Stopp-Nummern sind die wichtigste Zahl im Plan | klein bis mittel | Zahl dunkel (#1C1C1E) statt weiß, oder Pastelltöne etwas abdunkeln. Ändert das Aussehen, deshalb deine Entscheidung. |
| V3 | Akzentschrift #467B95 auf Weiß 4,3:1, „Abmelden“ rot 4,2:1, „Löschen“ weiß auf Rot 3,4:1 (dunkel) | Links, Zeiten, rote Aktionen | Messung | knapp unter Soll | klein | Bei V1 mit erledigen: Akzent als Schrift einen Ton dunkler. |
| V4 | Die App folgt der Schriftgröße des iPhones nicht (feste Pixel, Zoom gesperrt). | überall | `user-scalable=no`, alle Größen in px | Wer am iPhone größere Schrift eingestellt hat, bekommt sie hier nicht | groß | Regel „App zoomt nie“ bleibt. Schrift an die Systemgröße koppeln, in der iPhone-App über Dynamic Type. Erst ab iPhone-App sinnvoll. |
| V5 | 34 verschiedene Schriftgrößen (10 bis 32 px); 17 Stellen unter 11 px (9,6 px Unterkunft-Leiste, 10 px „optional“, Nächte) | überall | Messung | ruhigeres Bild, Kleinstes wird lesbar | mittel | Feste Stufen festlegen (z. B. 11, 12,5, 13,5, 15,5, 17, 21, 26), nichts unter 11. Fund 15 vom 08.12. (Titelgrößen springen) gehört dazu. |

### Tippen

| Nr | Was | Wo | Beleg | Nutzen | Aufwand | Empfehlung |
|---|---|---|---|---|---|---|
| V6 | Tippflächen unter 44 Punkt: Leiste unten auf der Karte 37×35, × in Bereichen 30×30, Auge und Wegpunkt in der Etappenzeile 28 bis 30, Stopp-Kreise 32, Unterknöpfe im Karten-Menü 22×22, Filter in der Suche 22 hoch | 270 Stellen | Messung | weniger Fehltipper, vor allem beim Gehen | mittel | Sichtbare Größe lassen, Trefferfläche unsichtbar auf 44 erweitern (für × und Leiste zuerst). |
| V7 | Zeilen sind als `div` antippbar, ohne Rolle | Stopp-Zeile im Tagesplan und ähnliche | Quelltext (`div.m[data-act=stopopen]`) | Screenreader und Tastatur erreichen die Zeile | klein | Rolle „Knopf“ und Tab-Reihenfolge ergänzen. |

### Verständlichkeit für Neue

![Einstieg](3-gestaltung/04-einstieg.png)
![Menüs](3-gestaltung/05-menues.png)

| Nr | Was | Wo | Nutzen | Aufwand | Empfehlung |
|---|---|---|---|---|---|
| V8 | Leiste unten: sechs Symbole ohne Wort. „Besucht“ (Listensymbol) und der Unterschied Lupe unten zu Lupe über dem Plan erschließen sich nicht. | überall | Neue finden Besucht, Entdecken, Suche schneller | klein bis mittel | Beim ersten Start Wörter unter den Symbolen zeigen, oder das gewählte Symbol dauerhaft mit Wort (wie „Plan“ in der Kapsel darüber). |
| V9 | Oben rechts: schwarzer Stift und Männchen (Planen, Unterwegs) ohne Erklärung. Der gewählte Zustand ist schwarz statt Akzent. | Karte | Wichtigster Umschalter der App wird verstanden | klein | Gewählt in Akzent wie überall. Beim ersten Umschalten kurz das Wort einblenden. |
| V10 | Anmeldeseite ohne Weg zum Ausprobieren. Die App-Demo gibt es, sie liegt aber erst hinter der Anmeldung unter Einstellungen › Hilfe. | Anmeldung | Neugierige sehen die App vor dem Konto | klein | Link „App ansehen“ auf der Anmeldeseite, öffnet die vorhandene Demo. |
| V11 | Begriffe uneinheitlich: „Sichern“ (4) neben „Speichern“ (12), dazu „Fertig“ (18) und „Übernehmen“ (2) für ähnliche Abschlüsse | Reise bearbeiten, Ausgabe, Planer | ein Wort je Bedeutung | klein | „Speichern“ für Speichern, „Fertig“ nur zum Schließen ohne Speichern. |
| V12 | Hilfetexte stehen lose unter Listen („Noch keiner – jetzt festlegen“, lange Erklärabsätze in Privatsphäre und App und Karte) | Konto-Unterseiten | kürzer, direkt an der Zeile | klein | Erklärung als zweite Zeile in die Zeile, Absätze kürzen. ![Konto](3-gestaltung/07-konto-seiten.png) |

### Einheitlichkeit

| Nr | Was | Wo | Nutzen | Aufwand | Empfehlung |
|---|---|---|---|---|---|
| V13 | „Navigieren mit“ (Apple Karten, Google Maps) sieht aus wie ein altes iOS-Aktionsblatt | Route › In anderer App navigieren | letzter Bereich im alten Stil (Fund 8 vom 08.12., weiter offen) | klein | Als zwei Zeilen in einer Insel im Bereich selbst. |
| V14 | „Bezirk wählen …“ ist ein System-Auswahlfeld | Karten-Menü | passt nicht zur Glas-Optik | klein | Zeile mit › und Auswahl als Bereich von unten (gibt es schon: „Bezirk wählen“). |
| V15 | Hauptaktion nicht unten über die volle Breite: „Speichern“ klein neben dem Feld (Benutzername), „Anlegen & zuordnen“ neben dem Feld (Gruppen) | Konto › Benutzername, Gruppen für Ort | Regel „Hauptaktion unten“ | klein | Angleichen. |
| V16 | „Person melden“ ist eine nackte Textliste ohne Inseln und ohne Auswahlkreise | Melden | wie alle anderen Auswahl-Bereiche | klein | Inseln mit rundem Auswahlkreis. |
| V17 | Kräftige Einzelfarben außerhalb der Palette: Bewertungspunkte (sechs Töne), „Overrated“ pink, Sichtbarkeit privat gelb und öffentlich blau, Glocken-Zähler #E5484D statt Löschrot #C4584F | Bewerten, Sichtbarkeit, Profil | Farbzählung: 43 kräftige Töne, davon etwa 12 außerhalb der Regel | klein bis mittel | Entscheidung nötig: Bewertungsfarben als zweite erlaubte Bedeutungsfarbe festschreiben oder grau machen. Rot vereinheitlichen. |
| V18 | Demo und Rückblick nutzen weiter die dunkle, bunte Farbwelt (Fund 19 vom 08.12.) | App-Demo, Rückblick | erster Eindruck passt zur App | mittel | Demo-Handy im hellen Glas-Stil neu zeichnen. Rückblick darf eigen bleiben. |
| V19 | Totes altes Menü im Quelltext (`#mainMenu`, Fund 21 vom 08.12.) | `src/huelle.html` | weniger Altlast | klein | Entfernen (gehört in den Teil Code-Qualität). |

### Formate

| Nr | Was | Wo | Nutzen | Aufwand | Empfehlung |
|---|---|---|---|---|---|
| V20 | iPad hochkant (820 breit) bekommt das gestreckte Handy-Layout: Bereiche über die volle Breite, kleine Schrift, viel Leerraum. Das Breitbild beginnt erst ab 900. | alle Ansichten ![iPad](3-gestaltung/12-ipad.png) | iPad wird brauchbar | mittel | Breitbild ab etwa 700 Punkt, oder Bereiche auf 560 begrenzen und mittig setzen. |
| V21 | Kleines iPhone (320 breit, auch „Anzeigezoom“): Reisename nur „T.“, Kartenknöpfe geraten unter die obere Leiste, 21 abgeschnittene Texte | Karte, Profil, Chats ![klein](3-gestaltung/06-kleines-iphone.png) | App bleibt bedienbar bei großer Anzeige | mittel | Oben nur Reise und Tag zeigen, Umschalter in die zweite Reihe. |
| V22 | Querformat am iPhone: Tagesplan-Spalte nur rund 165 Punkt breit, Beschreibung bricht auf fünf Zeilen, Datum „Do, 31“ abgeschnitten. Hauptknopf schwebt mitten über dem Inhalt (Zeitraum wählen). Seiten von rechts nehmen nur die halbe Breite, dahinter bleibt z. B. das Profil sichtbar. | ![quer](3-gestaltung/11-querformat.png) | Quer wird selten genutzt, wirkt aber unfertig | mittel | Spalte auf 240, im Querformat Bereiche als rechte Spalte mit eigenem Fuß. |
| V23 | Laptop: Navigation unterwegs legt Kopf und Fuß über die ganze Breite und verdeckt die Planspalte. Tagesdatum in der Spalte abgeschnitten („0/3 erledigt · 1…“), obwohl Platz ist. Reiter-Reihe endet angeschnitten („Rüc…“) ohne Hinweis aufs Scrollen. | ![Laptop](3-gestaltung/08-laptop-navigation.png) ![Laptop](3-gestaltung/09-laptop-tagesplan.png) | sauberes Breitbild | klein bis mittel | Navigation auf die Kartenfläche begrenzen, Kopf der Spalte umbrechen lassen. |

### Bewegung, Tastatur, Screenreader

| Nr | Was | Wo | Nutzen | Aufwand | Empfehlung |
|---|---|---|---|---|---|
| V24 | 17 Stellen bewegen Breite, Höhe, Position oder Unschärfe Bild für Bild, gegen `BEWEGUNG.md` Block 1 Nr. 5: Fortschrittsbalken (Abstimmung, Offline-Laden, Demo-Punkte), Foto-Panel-Höhe, Navigations-Knöpfe (`top`), Chat-Hinweis (`top`), Rückblick (Unschärfe 6 px) | `src/app.css` Zeilen 874, 1910, 2352, 3473, 3491, 3711, 4224, 4238, 6218, 7632, 7766, 7795, 7846, 8294, 10447, 10592 | flüssiger auf älteren iPhones | mittel | Balken auf `transform:scaleX` umstellen, `top` auf `translate`, Unschärfe im Rückblick weglassen. Kleine Elemente zuletzt. |
| V25 | Geöffnete Menüs und Bereiche übernehmen den Fokus nicht und halten ihn nicht (Reise-Menü, Suche, Tavi, Einstellungen). Esc schließt überall. | Laptop, Screenreader | Tastatur und VoiceOver landen im geöffneten Bereich | mittel | Eine gemeinsame Funktion: beim Öffnen Fokus auf den Titel, beim Schließen zurück auf den Auslöser. |
| V26 | Tab-Reihenfolge am Laptop beginnt bei Karte und Leiste, die Planspalte links kommt erst nach rund 20 Schritten | Laptop | schnellere Tastaturbedienung | klein | Planspalte im Dokument vor die Kartenknöpfe. |

## 4 Was schon gut ist

- Kein Element ragt über den Rand, keine Seite scrollt seitlich, in allen acht Läufen.
- Kein einziger Knopf ohne Namen für Screenreader, in allen acht Läufen. Fokusrahmen ist überall sichtbar, Esc schließt alle geprüften Ebenen.
- Dunkelmodus: nur ein Drittel der Kontrastfunde des Hellen, in den gesichteten Bögen keine vergessene helle Fläche. ![Dunkel](3-gestaltung/10-dunkel.png)
- Farbdisziplin: Von 43 kräftigen Farbtönen im Hellen sind die häufigsten ausschließlich Akzent, Tagesfarben und echte ÖPNV-Linienfarben.
- × steht in allen geprüften Bereichen oben rechts, Bereiche kommen von unten, Hauptaktion unten (drei Ausnahmen in V15).
- „Bewegung reduzieren“ wird global beachtet.
- Leere Zustände erklären den nächsten Schritt (Noch keine Reise, Chats, Mitteilungen, Story-Archiv).

## 5 Stand der Funde vom 08.12.2026

| Fund | Stand heute |
|---|---|
| 1, 2, 5, 6 alte Pop-ups in der Mitte | erledigt, alles Bereiche von unten |
| 3 × mal links, mal rechts | erledigt |
| 7 Fläche der Bereiche uneinheitlich | erledigt (ÖPNV-Stil seit 20.12.) |
| 8 „In anderer App navigieren“ | offen, siehe V13 |
| 11 drei Arten Auswahlkästchen | jetzt erledigt (F11) |
| 12 Namensfeld Neue Gruppe | erledigt |
| 13 Titelbild-Farben | erledigt (Pastell; das kräftige Blau im Rundgang ist ein Testfoto) |
| 14 „Lage gesetzt“ grün | jetzt erledigt (F13) |
| 15 Titelgrößen springen | offen, siehe V5 |
| 16 Reisename „T…“ | bei 390 erledigt, bei 320 offen (V21) |
| 18 × im KI-Assistenten | Zeichen „✕“ steht noch in `13-kartenpunkte.js`, nicht einzeln nachgeprüft, klein |
| 19 Demo und Rückblick bunt | offen, siehe V18 |
| 21 totes Menü | offen, siehe V19 |

## 6 Vergleich mit der iPhone-App

Grundlage sind die Vergleichsbögen vom 21.12. (Projektdateien `rundgang-2026-12-21-3-abgleich-web-iphone-1.jpg` und `…-2.jpg`). Neuere Bilder der iPhone-App lagen mir nicht vor, den aktuellen Stand prüft der Teil „iPhone-App komplett durchprüfen“.

- Aufbau, Farben, Inseln und Tageskreise stimmen auf den Bögen überein.
- Sichtbare Unterschiede: Kartensuche (iPhone Liste der Kategorien, Web runde Knöpfe in einer Reihe), Platzhalter neu (iPhone Schalter „Uhrzeit“, Web Zeitfeld), Planer (iPhone Seite mit Pfeil zurück, Web Bereich mit ×), Profil (iPhone Glocke und Plus oben).
- Empfehlung: Die Funde V1, V2, V5, V6 gelten für beide Apps. Werte (leise Farbe, Zahl auf Tageskreis, Schriftstufen, 44-Punkt-Trefferfläche) einmal festlegen und in beiden umsetzen.

## 7 Vorschlag für die Reihenfolge

1. V1 bis V3 Kontrast (klein, wirkt überall).
2. V6 Trefferflächen für × und Leiste unten.
3. V8 bis V10 Einstieg für Neue.
4. V13 bis V16 letzte Abweichungen von den Regeln.
5. V20 iPad, danach V21 bis V23.
6. V5 Schriftstufen zusammen mit der iPhone-App, V4 erst dort.
