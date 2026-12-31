# 04 Reisen und Planer: Reiseseite, Planer, Reise anlegen/bearbeiten, Einstellungen/Rollen, Unterkünfte, Flüge, Nachtragen, Rückblick, PDF, Offline

Maßstab Telefon hoch. Legende und Pflicht: [../FUNKTIONEN.md](../FUNKTIONEN.md). Stand Code: main 13.12.2026.
Rollen: **Besitzer/Admin** (`canManage`), **Mitreisende** (bearbeiten), **Beobachter** (`isViewerOf`, nur sehen/kommentieren). Siehe Memory „reise-einstellungen-rollen“ und `docs/DATENMODELL.md` (trips, priv/data, share).

---

## 4.1 Reiseseite (Vollbild von rechts)

**Herkunft:** Tipp auf eine Reise-Kachel im Profil (und Reisen-Liste). **Zurück:** ‹ oder Wischen von links → Profil (bzw. dorthin, wo man herkam). Seiten, die von hier aufgehen (Planer, Einstellungen, Chat), führen beim Zurück wieder hierher (`pgFrom().rs`).
**Aufbau (G, Bild geprüft):** Titelbild randlos bis unter die Statusleiste mit ‹ links, rechts Tavi-Knopf (mit Hinweis „Tag 4 ist noch leer – Plan vorschlagen?“) und Zahnrad (Reise-Einstellungen); Name + „11.–16. Dez. · 6 Tage“ · Status-Kapsel mit Fortschrittsring („Läuft · Tag 3 von 6“, „Geplant · in n Tagen“, „Abgeschlossen“, „Option“) und Reisende rechts daneben als **Gesichter-Stapel** (seit 20.12.2026, Entwurf A: eigenes Profilbild, dann Mitreisende, höchstens vier Gesichter überlappend, weitere als „+n“, kleiner Pfeil; allein unterwegs weiter Text „Nur du“) · runde Knöpfe (**laufend:** Karte blau · Planer · Reisechat · Einladen; **geplant:** Planer blau …; **abgeschlossen:** Rückblick blau · Karte · Reisechat; **Beobachter:** Karte · Rückblick) · Insel **Reise ankündigen** („Freunde schicken dir Tipps“ bzw. „Tipps zu deiner Ankündigung“) · **Tage** als Pastellkreise mit „Fr 11.“ (heute umrandet) · **Heute · Ziel** mit den nächsten Stopps und „Tagesplan ›“ (nur laufend) · Insel **Reise:** Orte & Gemerkt (n Orte) · Unterkünfte (n) · Offline-Karte · Insel **Erinnerungen:** Fotos (n) · Rückblick („Bisher: Tag 1–3“) · **Aktivitäten** (Neues von Mitreisenden: Fotos, Kommentare; „Alle“).
Nachgetragene Reise (eigene): Checkliste statt Status (Ort nachtragen, Fotos zuordnen, Bewerten, Wer sieht die Reise, Lücken mit Tavi „Kommt bald“).

| Element / Geste | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| ‹ / Wischen von links | zurück | `09g` · rspclose · swbAdd · C | ✅ NavigationStack |
| Zahnrad | Reise-Einstellungen (4.4) | `09g` · rspgo set · G | ✅ |
| Gesichter-Stapel / „Nur du“ | „Mitreisende & Beobachter“ (4.4) | `09g` · rspFaces · rspgo setm · T („Reiseseite: Reisende als Gesichter-Stapel“) | ✅ `Reisen/ReisendeStapel` (20.12.2026, gleiche Regel: du zuerst, höchstens vier, „+n“; Test `ReisendeStapelTests`) |
| Karte | Karte an der Reise (heute bzw. erster Tag) | `09g` · rspmap · G | ✅ |
| Planer | Planer (4.2) | `09g` · rspgo plan · G | ✅ |
| Reisechat | Reisechat (05) – nur bei mehr als einer Person | `09g` · rspchat · C | ✅ |
| Einladen | Bereich von unten „Einladen“ (4.4, Mitreisende bzw. Beobachter) | `09g` · rspgo seti → invpOpen · C | ✅ |
| Reise ankündigen / Tipps | Ankündigen-Bereich bzw. Tipps-Liste (06) | `09e` · C | ✅ `Teilen/AnkuendigenBlatt` |
| Tageskreis | Karte an diesem Tag | `09g` · rspday · G | ✅ |
| Heute › Tagesplan | Plan-Bereich des Tages | `09g` · C | ✅ |
| Orte & Gemerkt | Listen-Seite Orte/Fotos (07 Besucht-Logik) | `09g` · rspls places · C | ⚠️ iPhone öffnet die Gemerkt-Liste der Reise (vorläufig entschieden 16.12., Frage in apple/OFFENE-FRAGEN.md) |
| Unterkünfte | Unterkünfte im Planer (4.5) | `09g` · rspgo stay · C | ✅ |
| Offline-Karte | Zeile mit Schalter wie in den Reise-Einstellungen (Ferdinand 20.12.2026): Tipp → Rückfrage „Offline verfügbar machen?“ bzw. „Offline-Daten entfernen?“, Schalter springt erst danach um; Unterzeile Stand/Lädt … % (4.9) | `09g`/`05` · rspoff → offToggle, rspOffRow · C | ✅ `Karte/OfflineKarten.swift` (16.12.): MapLibre-Offline-Paket (Kacheln, Schriften, Symbole) für das Gebiet wie offBox/offPlan (Kern `OfflineGebiet`), Stand in der Zeile; `OfflineKarteZeile` als Schalter mit denselben Rückfragen (20.12.); ÖPNV ✅ 16.12. (Ferdinand): Länder-Dateien der Linienkarte im Gebiet (Linien + Haltestellen) aufs Gerät, Bezirke der Ziele gespeichert, Zeile „ÖPNV Land · MB“ |
| Abrechnung | Abrechnung der Reise (4.10), Zeile in der Insel „Reise“ mit Saldo („Du bekommst 52,44 €“); nicht für Beobachter, Ziel-Kacheln, Papierkorb | `09p` · kstopen · T („Abrechnung (Entwurf A, 19.12.2026) …“) | ⚠️ `Abrechnung/AbrechnungBlatt` über `ReiseSeite`; Unterzeile ohne Saldo („Ausgaben teilen, Salden, begleichen“) |
| Fotos | Fotos der Reise (Raster) | `09g` · rspls photos · C | ✅ iPhone seit 21.12.2026 **Fotoübersicht als Bereich von unten** (Entwurf C „Erinnerungen“, `Fotos/FotoUebersichtBlatt`, fast Vollbild, × rechts): **Highlights** groß oben (Fotos von Orten mit Outstanding/Must Have und Tages-Highlights; Tipp öffnet ihr Raster), Wisch-Leiste **Tage** (nur Tage mit Fotos, Pastellkreis, „Mi 21.“, Anzahl), Wisch-Leiste **Orte** (runde Bilder, meiste Fotos zuerst, Besuche zusammengefasst), **Aufgenommen von** (nur Mitreisende bei mehreren Reisenden, Anzahl je Person per Zähl-Abfrage, ohne Tipp), **Alle Fotos** als 4er-Raster; Tag/Ort/Highlights öffnen ein 3er-Raster als Bereich darüber, ein Foto die Vollbild-Galerie; Hauptaktion **Fotos hinzufügen** (nachgetragen: „Fotos zuordnen“) unten. Geöffnet über die Zeile „Fotos“ und die Kachel „+n“; die vier Vorschaubilder öffnen weiter direkt die Galerie. Offen: „Auswählen“ (mehrere Fotos), Filter je Person. Web: weiter Listen-Seite (noch nicht angeglichen). (+ Mediathek-Import als iPhone-Zusatz); Vorschau der letzten 4 Fotos + „+n“ (`FotoVorschauReihe`, Kacheln höchstens 72 pt, schrumpfen auf schmalen iPhones, 20.12.2026) |
| Rückblick | Reise-Rückblick (4.8) | `19` · openTripRecap · C | ✅ `Rueckblick/ReiseRueckblickSeite` |
| Aktivitäten-Zeile | öffnet Foto/Ort | `09h` · aktgo/aktall · C | ✅ `AktivitaetenInsel` |
| Tavi-Hinweis „Plan vorschlagen?“ | Tavi mit Vorschlag für leeren Tag | `28` · tvKn · C | ✅ `TaviKnopf(kontext: .reise)` in `Reisen/ReiseAnsicht.swift` (Sprechblase, Vorschlagsblatt) 14.12. |
| Pull/Scroll | Titelbild mit Parallaxe, Scrollkopf mit Glas | `26` · T („Reise-Kachel wächst zur Reiseseite …“) | ⚠️ Apple-Optik: Titelbild dehnt sich beim Herunterziehen (`TitelBild` visualEffect, 16.12.), Kopf mit Systemleiste; über dem Titelbild keine Scroll-Kante (erst wenn das Bild unter dem Kopf durch ist, 20.12.2026) |
| Kachel wächst zur Seite (Übergang) | Reise-Kachel wächst, schrumpft zurück | `26` · T | ⚠️ Apple-Zoom-Übergang erlaubt |

## 4.2 Planer (Vollbild, „Testreise · Planer“)

**Herkunft:** Reise-Menü › Planer · Reiseseite › Planer. **Zurück:** × oben rechts (bzw. ‹) → Herkunft. Laptop darf Karte zeigen, Telefon ohne Karte.
**Aufbau („Reiseablauf zum Aufklappen“, Design Reisefaden, Ferdinand 20.12.2026; Bilder Projektdateien `planer-route-trennen/`):** Kopf: Titel Reise + „Planer“, × rechts (kein Zahnrad mehr, Ferdinand 20.12.2026: Einstellungen über Reise-Menü und Reiseseite) · „Reiseablauf“ + „11.–16. Dez. · 5 Nächte, alle verteilt“ · **eine Liste in Reihenfolge der Reise** an einer Linie links: **Hinreise** (kleiner Knoten) · je Ziel eine weiße **Karte mit nummeriertem Knoten** (Name, „Fr 11.12. – Mo 14.12.“, Nächte − / +, darunter Angaben „Unterkunft offen · 3 Tage · 6 Stopps“ bzw. Name der Unterkunft, Pfeil ⌄) · zwischen den Karten die **Fahrt** (Knoten mit Symbol, „Zug · ca. 7,5 h ⌄“, rechts **+ Ziel dazwischen**) · **Abreise** · darunter runde Knöpfe **Reiseziel** · **Unterkünfte** (Zahl = Kandidaten) · **Zeitraum** (kein Flug-Knopf mehr). Jedes Ziel steht nur einmal da; aufgeklappt zeigt die Karte **„Unterkunft“** („Hotel Test · 5 Nächte gebucht ›“ bzw. „Nacht 1–2 · noch keine Unterkunft · Suchen“) und **„Tage“** (Gemerkt · n, „1 Fr 11.12. · noch leer ›“) mit eigener Überschrift. Laufendes Ziel und einziges Ziel sind von selbst offen.

| Element / Geste | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| ~~Zahnrad~~ | entfällt seit 20.12.2026 (Web und iPhone); Einstellungen (4.4) über Reise-Menü › Einstellungen und Reiseseite › Zahnrad | – | ✅ entfernt 20.12. (`PlanerSeite`) |
| × | schließt | `18` · C | ✅ |
| Nächte − / + am Ziel | Nacht weniger/mehr; reicht der Zeitraum nicht: Rückfrage „Woher soll die Nacht kommen?“ (anderes Ziel abgeben / Reise verlängern) | `16` · plnn/plEdit · C | ✅ |
| + zwischen Zielen | Ziel dazwischen einfügen (Suche Stadt/Region/Land, Abbrechen) | `16` · pladd/pladdx · C | ✅ |
| Fahrt zwischen Zielen | Verkehrsmittel wählen (Auto, Zug, Bus, Flug, Fähre), Dauer ca.; bei „Flug“ darunter **Flugdaten eintragen** (4.6) | `16` · plleg/plmode/plfl · C | ✅ `PlanerSeite` 20.12.: kleiner Knoten am Faden, Wahl und „Flugdaten eintragen“ (`FlugBlatt`) |
| Hinreise / Abreise (20.12.2026) | Eigene Karte am Anfang bzw. Ende des Fadens mit zartem Akzentton (abgesetzt vom Weiß der Ziele, Knoten und Beschriftung in Akzent; ohne Wahl gestrichelter Rahmen „wählen“; Ferdinand 20.12. Vorschlag 1 · Hintergrund C): Verkehrsmittel wählen („Hinreise · wählen ⌄“ → „Hinreise · Zug“), gespeichert an der Reise (`hinv`/`abv`); bei „Flug“ **Flugdaten eintragen**; ein eingetragener Flug am ersten/letzten Tag steht dort statt der Wahl; Beobachter sehen nur Eingetragenes | `16` · plleg/plmode (data-i hin/ab) · C | ✅ `PlanerSeite.endZeile` 20.12., Karte mit Akzentton wie Web (Kern `ReiseAenderung.anAbreiseVerkehr`, `Reise.hinVerkehr/abVerkehr`) |
| Reiseziel | Reise bearbeiten mit neuem Ziel | `18` · zieladd · C | ✅ „Reiseziel hinzufügen“ |
| Flug (runder Knopf) | entfällt seit 20.12.2026: Flug über Hinreise/Abreise/Fahrt › Flug › „Flugdaten eintragen“; nur ohne Reiseziele steht der Knopf noch da | `16` · plfl · C | ✅ 20.12.: Knopf nur noch ohne Reiseziele |
| Unterkünfte | Unterkünfte-Seite (4.5) | `16` · plstays · G | ✅ `UnterkuenfteSeite` |
| Zeitraum | Kalender (An-/Abreise), Nächte verteilen | `16` · plrng → rngOpen · C | ✅ |
| Angaben-Zeile am Ziel ⌄ | Ziel auf-/zuklappen: zeigt „Unterkunft“ und „Tage“ in der Karte; zugeklappt „Unterkunft offen“ (Akzent) bzw. Name der Unterkunft · Tage · Stopps | `16` · plzt/plZOpen/plZDef · C | ✅ `PlanerSeite.zielKarte/angabenZeile` 20.12.: Reisefaden wie Web, Standard offen wie `plZDef`; Oberflächentest `PlanerAblaufTests.testPlanerReisefaden` |
| Unterkunft-Zeile am Ziel (gebucht · „Nacht n–m, noch keine Unterkunft“ · „Unterwegs“) | öffnet den Bereich von unten **„Unterkunft in <Ziel>“** (4.5 „Nacht für Nacht“, Ferdinand 20.12.2026); offene Zeile wählt ihre Nächte vor | `16` · plstay → `10` · stayZOpen · C | ✅ `Planer/PlanerSeite.swift` · nachtZeile → `Planer/UnterkunftZielBlatt.swift` (Bereich von unten im ÖPNV-Stil, offene Nächte vorgewählt); Beobachter: nur gebuchte Zeilen, Tipp → Unterkünfte-Seite |
| Gemerkt · n | aufklappen | `16` · plgm · C | ✅ `PlanerSeite` geprüft 16.12. |
| Tag-Zeile | aufklappen: Stopps + **„Tag auf der Karte planen ›“** (Karte, Plan halbhoch) | `16` · pltog/plday · C | ✅ „Tag auf der Karte planen“ |
| Ziel entfernen | aus Halten/Menü: Nächte frei, Tagespläne zurück zu Gemerkt | `16` · C | ✅ „Ziel entfernen“ + Rückfrage |
| Ziel verschieben | Reihenfolge der Ziele (Halten, dann ziehen: am Finger der Kopf der Karte, Platz wechselt über der Mitte der anderen Karte; oder Menü Nach oben/unten) | `16` · PLH · C | ✅ „Nach oben/Nach unten“ |
| Ziel auf der Karte zeigen | Halten-Menü „Auf der Karte zeigen“ (PLH) | `16` · plhMenu · C | ✅ Kontextmenü am Ziel → Karte an der Reise, erster Tag des Ziels (`PlanerSeite`) 14.12. |
| Leer | Hinweis „Reiseziele eintragen“ | `16` · zielHint · C | ✅ „Noch keine Reiseziele.“ |
| Beobachter/Ansicht | nur lesen | `16` · isRO · C | ✅ |

## 4.3 Reise anlegen / Reise bearbeiten

**Neue Reise (Bereich von unten):** Name · Zeitraum mit Kalender (Monat ‹ ›, Tage antippen von–bis) oder **„Weiß ich noch nicht“** (Termin offen) · Ziele mit Nächten (Schalter je Ziel „n gemerkte Orte übernehmen“) · **Freunde einladen** (Liste mit Suche, × entfernen) · Hauptaktion **Reise anlegen**. Aus der Welt/Reise-Menü „Neue Reise“.
**Reise bearbeiten (Reiter „Reise“ im Bereich):** Ziele mit Nächten (−/+), Flüge (Formular je Flug: Von/Nach mit Flughafen-Suche, Abflug/Ankunft Ortszeit, Flugnummer, Buchungscode, Sitz; Entfernen), Option ohne Termin (Schalter), Unterkünfte-Hinweis „n von m Nächten gebucht · im Reiter Unterkünfte ›“, „Mitreisende & Beobachter“, **Reise löschen**.

| Funktion | Web | iPhone |
| --- | --- | --- |
| Neue Reise mit Kalender / Termin offen / Ziele / Einladen | `17` · nw* · C | ✅ `NeueReiseBlatt` seit 16.12. in zwei Schritten wie Web: 1 großer Name, „Termin steht · Weiß ich noch nicht“, Kalender im Bereich (Anreise, dann Abreise antippen; ‹ › und Wischen blättern), „Weiter“; 2 (Push, Zurückwischen) Reiseziele mit − n Nächte + (Kern `ReiseAnlegen.naechteVorschlag/zeitraeume`), Halten = Nach oben/unten/Entfernen, Mitreisende optional (Freunde mit Haken, Einladung nach dem Anlegen), gemerkte Orte übernehmen, „Anlegen“ |
| Gemerkte Orte aus Zielen übernehmen | `17` · nwzt · C | ✅ `Planer/NeueReiseBlatt` 16.12.: Abschnitt „Gemerkte Orte“ mit Schalter „n gemerkte Orte übernehmen“ (an, „3 in Lissabon · 2 in Porto“), beim Anlegen gleich in der Reise (Kern `GemerktZiele.angebot/uebernehmen`); sonst Hinweis auf der Reiseseite (`ZieleAngebotHinweis`) |
| Reise bearbeiten (Ziele, Flüge, Option) | `17` · renderTrip/flFormBlk/topt · C | ✅ Planer + `FlugBlatt`; Option: „Termin wieder offen“ im Bereich „Zeitraum“ (14.12.) |
| Titelbild wählen | Einstellungen › Titelbild: Bereich von unten (Entwurf A „Eine Seite“, Ferdinand 20.12.2026) – oben Vorschau wie die Reise-Kachel (Name, Zeitraum), Zeile **Aus Mediathek wählen** (iOS-Fotoauswahl; Mitreisende: Foto wird nur als Titelbild nach Storage `trips/{id}/titel/` hochgeladen, kein Foto der Reise; Beobachter: nur auf dem Gerät), **Fotos der Reise** als Wisch-Leiste + „Alle n ›“ (Raster als zweite Ebene mit ‹), **Motive** im Postkarten-Stil (passende Stadt zuerst, „Paris passt zum Reiseziel“, dann Strand · Stadt · Berge · Roadtrip · Insel · Winter), **Weitere Reiseziele** als Wisch-Leiste, **Ohne Bild:** Automatisch (Kreis; neuestes Foto, ohne Foto das passende Motiv: Stadt, sonst Insel · Strand · Berge · Winter · Roadtrip nach Name und Zielen, sonst Stadt – überall, wo das Titelbild erscheint, 21.12.2026) · Buchstaben › (Farbwahl als zweite Ebene). Tippen zeigt die Wahl sofort in der Vorschau, **Übernehmen** unten speichert („Ist eingestellt“ ohne Änderung) | `09-profil` openCoverPick/renderCoverPick/cvSave, TMO/tmoFor · C | ✅ `TitelbildBlatt` gleicher Aufbau (20.12.2026, Zweig `iphone/titelbild`): Mediathek über die Fotoauswahl von Apple (lange Seite 1280 px, Upload `trips/{id}/titel/<hash>` mit `by`), Reisefotos als Wisch-Leiste + „Alle n“ (Raster als zweite Ebene), Motive als Bilder in der App (Assets `titel-<motiv>`, aus `bilder/titel/*.svg`), passende Stadt wie `tmoFor` (Kern `Titelmotive.passend`), Buchstaben-Farben als zweite Ebene, „Übernehmen“ unten (`ReiseAenderung.titelWahl`). Anzeige überall über `FotoLader` (`mo:`/`st:`). Nur Mitreisende öffnen das Blatt (Beobachter wie bisher ohne „Ändern“) |

## 4.4 Reise-Einstellungen (Vollbild)

**Aufbau (G):** „Reise-Einstellungen“ · Titelbild + Name mit **Ändern** · **Status** direkt darunter (seit 20.12.2026, Ferdinand): Insel mit Zeile „Aktiv · Läuft gerade/In Planung/Option“ bzw. „Abgeschlossen · Bei den vergangenen Reisen“ und Kapsel-Knopf **Abschließen** bzw. **Wieder öffnen** (nur Admin/Besitzer) · **Personen:** Mitreisende (Liste, „Einladen“, Admin/Mitreisend umschalten, Entfernen, Einladung zurückziehen; ohne Anmeldung „Melde dich an, um Reisen zu teilen“) · **Beobachter** („Sehen mit, ändern nichts“) · **Wer sieht die Reise** (Privat · Freunde · Alle, mit Erklärung; „Alle“ mit Rückfrage) · **Offline** (4.9) · **Reise löschen** (rot, Rückfrage; kommt unter „Gelöschte Reisen“) bzw. **Reise verlassen** (Rückfrage, mit „Inhalte löschen“-Wahl).

| Funktion | Web | iPhone |
| --- | --- | --- |
| Name ändern | `16` · plSetHTML · G | ✅ |
| Mitreisende/Beobachter einladen: **Bereich von unten „Einladen“** (Entwurf B, 20.12.2026) mit Umschalter Mitreisende | Beobachter (normale Mitreisende: „Mitreisende“ mit Schloss gesperrt, „nur Admins“), Suche nach Name oder E-Mail filtert live, Antippen wählt aus (mehrere, Kreis rechts), Abschnitt „Ausgewählt“ bleibt beim Suchen oben, eingetippte E-Mail als eigene wählbare Zeile, schon Beteiligte/Eingeladene erscheinen nicht, „Einladung senden“ unten lädt alle auf einmal ein; nachgetragene Reise: Titel „Wer war dabei?“ ohne Umschalter, „Fragen senden“. Rolle, entfernen, zurückziehen wie bisher | `16`/`05` · rsinv → invpOpen/invpsel/invprole/invpsend, madmin/mremove/minvdel · C | ✅ `EinladenBlatt` in `Planer/PersonenVerwalten.swift` (20.12.): „+“ in Mitreisende/Beobachter und Knopf „Einladen“ der Reiseseite öffnen den Bereich (Umschalter als Apple-Segment, ohne Admin-Recht gesperrt mit Schloss-Hinweis), Kern `ReiseRollen.einladenTreffer/einladenAdresse`; nachgetragene Reise: Zeile „Mitreisende“ der Nachtragen-Insel öffnet „Wer war dabei?“ ohne Umschalter, „Fragen senden“ |
| Wer sieht die Reise | `09m` · rnfreiopen · C | ✅ |
| Status Aktiv/Abgeschlossen (unter Name; Knopf Abschließen/Wieder öffnen, Wechsel nur nach Rückfrage „Reise abschließen?“ / „Reise wieder öffnen?“, Abbrechen ändert nichts) | `16` plSetHTML · `18` · pffin · G | ✅ `ReiseEinstellungen` Abschnitt „Status“ direkt unter Name: Zeile mit Symbolkreis, „Aktiv · Läuft gerade/In Planung/Option“ bzw. „Abgeschlossen · Bei den vergangenen Reisen“, Kapsel-Knopf (`einstellungen.status`) mit Rückfrage-Alert wie Web (20.12.2026) |
| Offline: Zeile „Offline verfügbar“ mit Schalter (Ferdinand 20.12.2026, Entwurf A). Schalter springt erst nach Rückfrage um: Einschalten „Offline verfügbar machen?“ mit Kacheln/MB/WLAN-Hinweis → „Jetzt laden“; Ausschalten „Offline-Daten entfernen?“ mit freiwerdenden MB → rot „Entfernen“ (bricht auch ein laufendes Laden ab). Beim Laden dünner Balken + „Abbrechen“ in der Insel; gespeichert: zweite Zeile „Aktualisieren“ (Kacheln, Zoom, ÖPNV). Fußnote, was ohne Netz geht | `05` · offtgl (offToggle)/offload/offstop · G | ✅ `OfflineKarteAbschnitt` nach dem Status (nicht für Beobachter): gleicher Schalter (`offlineSchalter`), Rückfragen als Aktionsblatt unten, Balken mit Abbrechen, Zeile Aktualisieren |
| Reise löschen (Rückfrage) | `18` · pfdel · G | ✅ |
| Reise verlassen (Rückfrage) | `18` · mleave → leaveAsk · C | ✅ |
| **Teilen › Link zum Mitverfolgen** (nur Besitzer): Schalter an/aus, **Link teilen** (`?folgen=<Schlüssel>&von=<Name>&n=<Reise>`), **Neuer Link** (alter gilt nicht mehr), **Anfragen** mit ✓ Annehmen (wird Beobachter) / ✕ Ablehnen (Rückfrage); Zeile zeigt „Aus“ · „An“ · „An · 2 Anfragen“ | `04` · vlBlock/vltoggle/vlshare/vlnew/vlyes/vlno · T („Mitverfolgen per Link“) | ✅ `Planer/MitverfolgenSeite.swift` (Kern `Mitverfolgen`, `MitverfolgenAnfragen` live aus vreqs, 16.12.) |
| Was Beobachter sehen: Nur Erlebtes · Erlebtes und heute · Ganzer Plan; Zuletzt aktiv, Ort von heute, **Abends erinnern** (16.12.) | `16` · obsvHTML · obsvplan/obsvsw · T („Was Beobachter sehen“) | ✅ in `PersonenListe` Beobachter (Abends erinnern 16.12.) |
| Einladung annehmen/ablehnen (Reisen-Seite „Anfragen“) | `05` · invacc/invdec · C | ✅ `Reisen/ReisenSeite.swift` Reiter „Anfragen (n)“ (EinladungenModell wie invWatch, ohne Blockierte; „Ja, dabei“/„Warst du dabei?“ bei nachgetragenen Reisen; Schreiben über `ReiseEinladung`) 14.12. |
| Gelöschte Reisen: Wiederherstellen / Endgültig löschen (Reisen-Seite „Archiv“) | `05` · triprestore/trippurge · C | ✅ `Reisen/GeloeschteReisen.swift` (GeloeschteReisenSeite, Kern `.wiederherstellen`): Wiederherstellen ✅ 13.12.; Endgültig löschen ✅ 14.12. (Freigabe Ferdinand 08:56; rot mit Rückfrage, Reise-Dok json "" + deleted, priv/data und Unter-Sammlungen inkl. Storage-Fotos wie tripPurgeSubs); Einstieg im Profil: Zeile „Gelöschte Reisen“ (nur wenn es welche gibt) öffnet die Reisen-Seite im Reiter Archiv ✅ 14.12. |
| Reisen-Seite mit Reitern Privat · Gemeinsam · Anfragen · Archiv | `05` · tripsPageHTML/tripstab · C | ✅ `Reisen/ReisenSeite.swift` (Seite von rechts, Reiter als Segmente; Privat/Gemeinsam wie isShared; Zeile seit 16.12. wie Web: Status „Aktuell“ (Akzent)/„In Planung“/„Option“/„Abgeschlossen“ · Zeitraum · „mit n Personen · du beobachtest · n Einladungen offen“, ohne Symbol und „Jetzt“-Kapsel, „Neue Reise“ unter Privat; Archiv = Gelöschte Reisen) 14.12.; Einstieg im Profil ✅ 14.12. (Zeile „Gelöschte Reisen“ → Reiter Archiv) |

## 4.5 Unterkünfte (im Planer)

**Aufbau:** Nächte als Leiste (je Nacht Kreis, gebucht = Farbe der Unterkunft, frei = leer; Tipp = Nacht wählen) · gebuchte Unterkünfte (Zeitraum, Nächte, „Auf der Karte zeigen“, Bearbeiten) · Lücken („Fr 11. → Sa 12.: noch keine Unterkunft – Wählen“) · Kandidaten (gemerkte Unterkünfte, sortierbar Preis/Lage/…, „Einplanen“, „Bei Booking.com ansehen“) · + (Unterkunft suchen).
**Unterkunft-Bereich:** Nächte antippen (Check-in/out), **Buchungsdaten** (nur Mitreisende: Buchungsnummer, Preis …), „Nur zur Auswahl merken“, **einplanen**, „Nicht mehr gebucht“, Ziel-Zuordnung.

**Unterkunft je Ziel „Nacht für Nacht“ (Bereich von unten aus dem Planer, Ferdinand 20.12.2026, Entwurf C · Variante 3; Bilder Projektdateien `unterkuenfte-seite/`):** Kopf „Unterkunft in <Ziel>“ + „18.–21. Dez. · 2 von 3 Nächten gebucht“ (mit Nächten unterwegs: „geklärt“), × rechts · **Nächte:** je Nacht eine Zeile (Tageskreis in Tagesfarbe, „Fr 18. → Sa 19.“, darunter Unterkunft / „Unterwegs“ bzw. „Unterwegs · Flug BOS → FRA“ / „noch offen“ in Akzent, rechts Auswahlkreis); Tipp wählt die Nacht an oder ab · **mit Auswahl:** „Unterkunft für die n gewählten Nächte“: schon am Ziel gebuchte Unterkünfte („schon 2 Nächte hier gebucht“) und die zur Auswahl gemerkten dieses Ziels (Entfernung zum Ziel, Preis), je **Wählen**; „Unterkunft suchen“; darunter **Unterwegs** (keine Unterkunft nötig) und **Wieder offen lassen** · **ohne Auswahl:** „Unterkünfte“ des Ziels (Nächte, Zeitraum, Check-in) → Tipp öffnet den Aufenthalt (Uhrzeiten, Buchungsdaten, „Nicht mehr gebucht“), dessen × führt zurück in diesen Bereich. Ein Ziel kann mehrere Unterkünfte haben; nimmt man einer Unterkunft Nächte aus der Mitte, wird sie in zwei Abschnitte geteilt. Meldung mit „Rückgängig“. Eine Nacht ist **unterwegs**, wenn man sie so markiert oder ein eingetragener Flug erst an einem späteren Tag landet; sie zählt nirgends als offen (Planer-Angabe, Lücken der Unterkünfte-Seite).

| Funktion | Web | iPhone |
| --- | --- | --- |
| Unterkunft je Ziel: Nächte anwählen, Wählen, mehrere Unterkünfte, Aufenthalt und zurück | `10` · stayZOpen/stayZHTML/stayzn/stayzpick/stayZAssign/stayzedit/stayzadd · C | ✅ `Planer/UnterkunftZielBlatt.swift`, Kern `UnterkunftNaechte.swift` (`zielNaechte`, `ReiseAenderung.naechteBelegen`); „Unterkunft suchen“ öffnet die Suche über dem Bereich und plant die gewählte gleich ein; ⚠️ kein „Rückgängig“ nach dem Einplanen (Nächte erneut anwählen) |
| Nacht unterwegs (von Hand `stayU`, Nachtflug automatisch), wieder offen lassen | `10` · stayzway/stayznone/nightWay/stayUFl · C | ⚠️ in Arbeit |
| Nächte-Leiste, Lücken, gebuchte Unterkünfte | `10` · renderStay/staynight/staygap/stayedit/stayshow · C | ✅ `UnterkuenfteSeite` |
| Kandidaten, Sortierung, Einplanen | `10` · stayplace/staysort/staybook · C | ✅ prüfen Sortierung |
| Booking.com-Link | `10` · staybk · C | ✅ `UnterkuenfteSeite.swift` bookingLink (Kandidaten und Unterkünfte ohne eigenen Link, wie bkUrl) 14.12. |
| Unterkunft-Bereich mit Buchungsdaten, merken, nicht mehr gebucht | `10` · stayPopHTML · C | ✅ `UnterkunftBlatt` |
| Unterkunft suchen (+) | `10` · stayadd · C | ✅ |

## 4.6 Flüge

Formular wie 4.3; im Tagesplan als Zeile oben/unten, auf der Karte als Bogen (Tipp = „Im Tagesplan zeigen“). „Weg vom Flughafen zur Unterkunft“ im Tagesplan.
| Funktion | Web | iPhone |
| --- | --- | --- |
| Flug anlegen/ändern/entfernen (Flughafen-Suche, Ortszeit) | `17` · flFormBlk/ap* · C | ✅ `FlugBlatt` |
| Flug auf der Karte + Pop-up | `13` · flPop · C | ✅ `Karte/FlugAufKarte.swift` (Haupt, 14.12., siehe 02-karte) |

## 4.7 Reise nachtragen (vergangene Reise)

**Herkunft:** Profil › + › Reise nachtragen. Bereich von unten mit Schritten: Ort(e) suchen (mehrere, × entfernen) · Zeit (Jahr/Saison/Monat, „Genauer“, „Zeit entfernen“, Übernehmen) · **Sichern** · „Mehrere auf einmal“ (Liste einfügen, Vorschau, Reisen anlegen; Tavi „Einfach erzählen“ kommt bald) · Fertig: **Fotos zuordnen** (Fotos mit Datum wählen, übernehmen), **Wer sieht die Reise**, „Noch eine nachtragen“.
Danach auf der Reiseseite: Ort nachtragen (Suche oder **Datei**: Google Takeout, KML, GPX, CSV; Text erkennen; Vorschau mit Auswahl), Bewerten (Stufen, Überspringen).

| Funktion | Web | iPhone |
| --- | --- | --- |
| Nachtragen (Ort, Zeit, Sichern) | `09i` · rn* · C | ✅ `NachtragenBlatt` |
| Mehrere auf einmal (Liste einfügen) | `09i` · rnlist/rnpaste/rnprev/rnmulti · C | ✅ `Planer/NachtragenListeSeite.swift` (Kern `Nachtragen.listeLesen` wie rnParse, Lage über Apple-Suche statt Photon) 14.12. |
| Fotos zuordnen | `09l` · rnph* · C | ✅ `Fotos/FotosZuordnen` |
| Orte aus Datei (Takeout/KML/GPX/CSV) | `09m` · rnplfile/rnpltx · C | ✅ `Rueckblick/NachgetragenInsel.swift` › OrteNachtragenBlatt „Datei wählen“ (Kern `OrteDatei.lesen` wie ziParse, Lage per Apple-Suche, Herkunft als `imp`; Notizen aus der Datei landen wie im Web in `notes`) 14.12. |
| Bewerten nach dem Nachtragen | `09m` · rnrate* · C | ✅ `Rueckblick/NachgetragenInsel.swift` OrteBewertenBlatt (Kapseln, „Dein Tipp“, „Sichern und weiter“, „Überspringen“) – geprüft 14.12. |
| Checkliste auf der Reiseseite | `09m` · rnpHTML · C | ✅ `Rueckblick/NachgetragenInsel`; darüber wie Web (rnp-meta) Kapsel „Nachgetragen“, Kartenknopf und Sichtbarkeit „Privat/Freunde/Alle ⌄“ (Menü, „Alle“ mit Rückfrage) in `Reisen/ReiseSeite.swift`, Tavi-Zeile mit Tavi-Bild statt Funkeln (16.12.); „Genaue Zeit“ öffnet die Zeitwahl der ganzen Reise, „Städte ergänzen“/Haken „n Städte“ das Formular „Reise bearbeiten“ (Name, Städte mit Zeit, Jahr/genauer) wie `rnpEdit`/`rnpEditSave` (16.12., vorher Hinweis „nur Web-App“) |

## 4.8 Rückblick

**Tagesrückblick** (Vollbild): Karte mit animierter Route, Stationen, Fotos, Tagebuch; seitlich wischen = Tag wechseln; Foto öffnet normale Ansicht über alle Tagesfotos, nach unten wegziehen schließt und bleibt im Rückblick; zukünftige Tage ausgegraut mit Hinweis.
**Reise-Rückblick:** Zahlen (Tage, Orte, km, Fotos), Tage (öffnen den Tagesrückblick darüber), Lieblingsorte (Outstanding, Must Have), Tagebuch, Mitreisende als @Namen, Titelbild; als **Story** abspielbar. Beobachter lesen „lenas Reise/Route/Lieblingsorte“ statt „Eure …“ (`trsWhose`; iPhone `Mitverfolgen.wessen` in `ReiseStory`) und im Tagesrückblick nie „geplante Orte“ (16.12.2026; iPhone `TagesRueckblick(nurErlebt:)`).

| Funktion | Web | iPhone |
| --- | --- | --- |
| Tagesrückblick mit animierter Route, Wischen zwischen Tagen | `19` · openRecap · T | ✅ `Planer/TagesRueckblickSeite` – seit 16.12. dunkel wie Web (`rc-*`): Tage-Kapseln „3 Mi“ oben mit × rechts, Kopf mit Foto/Lichtern, „Tag n“ mit Glanz, Ziel · 🛏 Unterkunft, drei Zahlen (sofort), Highlight, Route, Stationen als Zeitleiste mit Bewertung, Momente, Tagebuch-Zitat, „Nächster Tag“/„Rückblick auf die ganze Reise“; seitlich wischen folgt dem Finger (nicht am linken Rand) |
| Reise-Rückblick | `19` · openTripRecap · C | ✅ `Rueckblick/ReiseRueckblickSeite` (Titel mit Glanz wie `rcShine` seit 16.12.) |
| Rückblick als Story | `19` · C | ✅ `Rueckblick/ReiseStory` |

## 4.9 PDF und Offline

| Funktion | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| Reise als PDF | Bereich: Format A5/A4, Fotos je Tag wenige/viele, Private Notizen mit; **PDF erstellen** (Druckdialog). Nur Reisende. | `05` · pdfOpen · C | ✅ `Rueckblick/ReisePDF` |
| Offline-Paket | Karte + ÖPNV des Reisegebiets (~300 Kacheln, ~15 MB) laden, Fortschritt, Abbrechen, Löschen; Hinweis, was ohne Netz geht | `05` · offStart/offHTML · G | ⚠️ Karte ✅ (MapLibre-Offline-Paket, bis 1500 Kacheln, Zoom 10–16 wie Web); ÖPNV-Linien + Haltestellen ✅ 16.12. (ganze Länder-Datei der Linienkarte, `pmtiles://file://`), Bezirke ✅; Stadtpakete/Offline-Routing ❌ |

---

## 4.10 Abrechnung (Bereich von unten, Ferdinand 19.12.2026, Entwurf A „Ruhige Inseln“)

Wie Splitwise/Tricount: Ausgaben erfassen, aufteilen, Salden, wer wem zahlt. Die App bewegt kein Geld. Daten: `trips/{g}/kosten` (Datenmodell › Abrechnung), Belege in Storage `trips/{g}/belege/`. Sehen und eintragen: alle Mitreisenden und Gäste-Namen; Beobachter nie. Ändern/Löschen: Ersteller, Admins, Besitzer.

| Element / Geste | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| Übersicht `#kstPop` | Insel Gesamtkosten (dein Anteil) · „Du bekommst / Du schuldest / Ausgeglichen“; Salden je Person; „Begleichen ›“; Ausgaben nach Tag (Pastellkreis, Tagessumme), Zeile: Titel, „Anna hat bezahlt · gleich/ungleich“, Betrag in Originalwährung + Reisewährung, dein Anteil; Bezahlt-Liste; Einstellungen; Hinweis „App bewegt kein Geld“; „+ Ausgabe hinzufügen“ unten | `09p` · kstRender · T | ✅ `AbrechnungBlatt` |
| Ausgabe hinzufügen/bearbeiten `#kstEd` | Betragsfeld mit Rechnen („62+22“), Währung, Titel, Bezahlt von, Datum (→ Reisetag), Kategorie, Beleg (Foto, optional, bis 5); Aufteilung Gleich · Beträge · Prozent · Anteile; je Person Feld + Kreis (nimmt teil) | `09p` · kstEdRender · T | ✅ `AusgabeBlatt` (Beleg über Fotoauswahl, Datum mit Apples Datumsauswahl) |
| Ohne Internet | Ausgabe, Änderung und „Als bezahlt markieren“ gehen sofort, Meldung „wird gesendet, sobald du wieder Internet hast“; nur Belegfotos brauchen Internet (Web v1268) |
| Eintippen bei Beträge/Prozent | fixiert die Person (Schloss, blauer Rand), der Rest verteilt sich automatisch auf die übrigen (Platzhalter); Feld leeren = wieder automatisch; Fußzeile „Verteilt … ✓“ oder „Noch X offen · Rest verteilen“, Speichern erst bei 0 offen | `09p` · kstEdPaint · T | ✅ Kern `Abrechnung.aufteilen` (Tests `AbrechnungTests`, gleiche Werte wie der Klicktest) |
| Speichern mit fremder Währung ohne Kurs | fragt den festen Kurs für die ganze Reise ab (`kosten/_cfg.ku`) | `09p` · kstAskRate · T | ✅ Rückfrage mit Feld |
| Löschen (im Bearbeiten) | Rückfrage, löscht Ausgabe + Belege | `09p` · kstEdDel · C | ✅ `.confirmationDialog` |
| Begleichen `#kstBg` | wenige Zahlungen (vereinfacht), Kreis je Zahlung, PayPal.me-Link bei eigener Zahlung, eigener PayPal.me-Name; „Als bezahlt markieren“ legt Zahlungen an; ausgeglichen → Admin „Abrechnung abschließen“ (Rückfrage) / „wieder öffnen“ | `09p` · kstBgRender · T | ✅ `BegleichenBlatt` |
| Einstellungen `#kstSet` | Reisewährung (fest, sobald Einträge da sind), feste Kurse je Währung, Gäste mit Namen hinzufügen, eigener PayPal.me-Name | `09p` · kstSetRender · C | ✅ `AbrechnungEinstellungen` |
| Abgeschlossen | Hinweis „Abgeschlossen“, kein Hinzufügen/Ändern, nur Admin öffnet wieder | `09p` · T | ✅ |
| × / Wegwischen | schließt (Bereich auf Bereich bei Bearbeiten/Begleichen/Einstellungen) | `01` buPop · WEG · C | ✅ `.sheet` + `.bereich()` |

## Fehlliste iPhone (Reisen/Planer) → Thread „Planer und Tagesplan“ bzw. „Wunschliste und Rückblick“

1. ~~**Offline-Paket** (Reiseseite + Einstellungen)~~ – Karte ✅ 16.12., ÖPNV-Linien/Haltestellen/Bezirke offline ✅ 16.12., Offline-Routing ❌
2. **Gelöschte Reisen** wiederherstellen ✅ 13.12.; Reisen-Seite mit Reitern Privat · Gemeinsam · Anfragen · Archiv ✅ 14.12. (Einstieg im Profil ✅ 14.12.); endgültig löschen ✅ 14.12.
3. Nachtragen: „Mehrere auf einmal“ ✅ 14.12.; Orte aus Datei (Takeout/KML/GPX/CSV) ✅ 14.12.
4. ~~Flug als Bogen auf der Karte mit Pop-up~~ ✅ 14.12. (`Karte/FlugAufKarte`, Haupt)
5. ~~Tavi-Hinweis „Plan vorschlagen?“ auf der Reiseseite~~ ✅ 14.12.
6. ~~Booking.com-Link bei Unterkünften~~ ✅ 14.12.
7. Planer: Ziel und Gemerkt einklappen, Option ohne Termin – geprüft 13.12.: Gemerkt- und Tageszeilen klappen auf/zu ✅ (`PlanerSeite.swift`); Option: „Zeitraum“ setzen beendet die Option ✅ (Kern `.zeitraum` löscht `opt`); Rückweg „Termin wieder offen“ ✅ 14.12. (im Bereich „Zeitraum“, mit Rückfrage; Kern `.terminOffen` wie saveOptTrip)
