# 06 Profil und Konto: eigenes Profil, fremdes Profil, Freunde/Abos, Mitteilungen, Konto/Einstellungen, Highlights, Stories, Ankündigen, Markieren, Melden/Blockieren

Maßstab Telefon hoch. Legende und Pflicht: [../FUNKTIONEN.md](../FUNKTIONEN.md). Stand Code: main 13.12.2026. iPhone: `apple/Yovamo/Profil/`, `Teilen/`, `Sicherheit/`.

---

## 6.1 Eigenes Profil (Leiste › Profil)

**Aufbau (G, Bild):** Profilbild groß links, rechts Benutzername (bzw. „Kein Benutzername“) und Zahlen **Freunde · Reise(n) · Land/Länder · Tipps** (je antippbar) · Kapseln **Profil bearbeiten** · **Profil teilen** · Zahnrad (Konto & Einstellungen) · Glocke Mitteilungen liegt in der Leiste (Web) · **Highlights**-Reihe mit „Neu“ · Reiter als Symbole: **Reisen** (Koffer) · **Tipps** (Nadel) · **Fotos** (Raster) · **Karte** (Globus) · **Mit mir** (markiert).
**Reiter Reisen (nur für dich):** Kapseln **Alle n · Beobachtet · Ziele** + Status-Filter (Menü: Alle/Unterwegs/Geplant/Abgeschlossen …) · Umschalter **Zeitleiste | Kacheln** (gemerkt) · **+ Neue Reise** · **Reise nachtragen** · **Reisepass-Leiste** (kleine Kugel, „n Stempel · m Länder“, drei neueste Siegel, Tipp = Reisepass mit Weltkugel) · Zeitleiste: Linie links, Gruppen „Unterwegs/Geplant/Jahr“, je Reise Name, Zeitraum · Sichtbarkeit/Rolle, Fotos-Reihe. Tipp auf Reise = Reiseseite (04). **Dein Reisejahr** als Story.
**Tipps:** veröffentlichte Orte mit Kategorien; **Fotos:** Raster; Foto antippen = Vollbild mit Person oben, rechts **Herz · Kommentare/Bewertungen · Im Chat schicken · Merken · Auf der Karte** (Web dcvMeta v1138, iPhone `FotoGalerie(beitraege:)` › BeitragKnoepfe, Ferdinand 16.12. Variante B); **Karte:** Weltkarte mit Ländern/Orten (gelöschte Reisen aus, Punkt-Pop-up „Reise öffnen“); **Mit mir:** Markierungen anderer.

| Element / Geste | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| Zahl Freunde | Freunde-Seite (6.3) | `09` · pftab · G | ✅ |
| Zahl Reisen/Länder/Tipps | springt zum Reiter | `09` · pftab · G | ✅ |
| Profil bearbeiten | Name, Benutzername, Profilbild (Menü: Foto wählen/aufnehmen/entfernen), Bio | `09` · editprof/avmenu · C | ✅ |
| Profil teilen | Einladungslink (Freundschaft per Link) | `05` · invshare · C | ✅ `ProfilSeite` (ShareLink ?freund=nameLower, gleicher Text wie invShare; ohne Benutzernamen zuerst Benutzername festlegen) |
| Zahnrad | Konto & Einstellungen (6.5) | `09` · openacct · G | ✅ |
| Highlights | eigene Highlights (6.6) | `09c` · C | ✅ |
| Reiter | wechseln | `09` · pftab · G | ✅ `ProfilTeile` |
| Alle / Beobachtet / Ziele / Status | filtern | `09` · pfstat/pfstatpick · G | ✅ `ProfilSeite` (Status-Menü Aktuell/In Planung/Option/Abgeschlossen mit Zahl, Mehrfachauswahl, ab 2 Reisen; iPhone: Status steckt im Alle-Knopf „Alle 11 ⌄“ → „Aktuell 2 ⌄“, eine Zeile, Entscheidung Ferdinand 14.12. Entwurf A, Bilder Projektdateien iphone-planer/profil-filter/) |
| Zeitleiste \| Kacheln | Ansicht umschalten | `09` · pfview · G | ✅ |
| Neue Reise / Reise nachtragen | 04 › 4.3 / 4.7 | `09` · pfnew/rnopen · G | ✅ |
| Reise-Kachel antippen | Reiseseite (Kachel wächst) | `09` · pfopen · G | ✅ |
| Dein Reisejahr | Story aller Reisen des Jahres | `09` · yrstory · C | ✅ `Rueckblick/JahresStory.swift` (Kern `JahresRueckblick` wie yrTrips/yrYear/yrSlides; Knopf unter der Weltkarte in Profil › Karte)
| Weltkarte Vollbild (folgt dem Dunkelmodus, Web seit v1217) | `09j` · wmfull/wmadd · C | ✅ `Profil/Reisepass.swift` EigeneWeltkarte: MapLibre-Globus, Glas-Kapsel Länder · Städte · Orte, Vollbild-Knopf (fullScreenCover), Legende, „+“ Neue/Vergangene Reise, Kacheln Tage unterwegs · ≈ km/mi · Flüge (WeltModell.summe = allStats), Länderliste mit Flaggen, Reisen als Fotokreise mit Titelbild, bereiste Länder grün und geplante gestrichelt (KartenLaender), Reise-Kreis antippen → „Reise öffnen“ |
| Reisepass-Leiste (Reiter Reisen, ersetzt die Länderstempel, Ferdinand 21.12.2026 Runde 2 Variante 3) | Zeile mit kleiner Kugel (zur neuesten Reise gedreht), „n Stempel · m Länder“ (je begonnene eigene Reise mit Lage ein Stempel; Länder aus allen Zielen einer Rundreise), drei neueste Siegel (gewellter Rand um das Titelbild) und „+n“; Tipp öffnet den Reisepass | `09q` · ppopen · C (v1258) | ✅ `Profil/ReisepassKugel.swift` PassLeiste (Kern `PassSiegel`, Daten aus WeltModell.siegel), ersetzt ReisepassLeiste im eigenen Profil |
| Reisepass Vollansicht | dunkel, bildschirmfüllend von unten; × oder nach unten wegwischen schließt. Große Weltkugel (laender.json, bereiste Länder grün, Ziele als Punkte, zum Drehen ziehen), Zahlen Länder · Reisen · Tage, Raster aller Siegel (Ort, Monat Jahr) + „Nachtragen“, Knopf „Weltkarte mit allen Orten“ (Reiter Karte). Tipp auf ein Siegel dreht die Kugel in 0,9 s zum Ziel und zeigt Ort · Land, Zeitraum, Tage und „Reise öffnen“ (Reiseseite) | `09q` · ppOpen/ppWaehlen · C (v1258) | ✅ ReisepassVoll (fullScreenCover, Canvas-Kugel mit Ländern je cc, Ziehen dreht, Wischen am Kopf schließt, „Reise öffnen“ → Reiseseite im Profil-Stapel); Test ReisepassAblaufTests |
| Fremdes Profil: Reisepass | bleibt die Stempelseite je Land (pfPassBox) | `09b` · C | wie bisher |
| Herunterziehen | aktualisieren | `08` · C | ➖ nicht nötig: Profil, Reisen und Beiträge kommen live (Firestore-Beobachter), geprüft 14.12. |
| Nicht angemeldet | „Anmelden“ | `09` · C | ✅ |

## 6.2 Fremdes Profil (Seite von rechts)

**Herkunft:** Chat-Info › Profil, Mitglieder, Suche, Freunde, Entdecken. **Aufbau:** Kopf mit ‹ und ⋯ · Bild, Name, Zahlen (Reisen, Tipps, Freunde) · Knopf **Freund werden / Angefragt / Freunde ⌄** (Menü: Freundschaft beenden …) und **Abonnieren** (Creator) · Highlights · Reiter **Reisen** (Gruppen je Reise, Tipp = Reise mit Orten) · **Tipps** (Kategorien) · **Fotos** · **Gemeinsam** (gemeinsame Reisen). ⋯: **Melden** · **Blockieren** · noch nicht verfügbar. Privates bleibt privat (`pubOf`).

| Funktion | Web | iPhone |
| --- | --- | --- |
| Aufbau, Reiter, Tipps nach Kategorie, Fotos | `09b` · pfo* · C | ✅ `FremdesProfil` |
| Freundschaft anfragen/annehmen/beenden, Abonnieren | `04` · folfol/folacc/folunf/frmenu/abotgl · C | ✅ |
| Reise des anderen ansehen | `09b` · pfotrip/pfoup · C | ✅ prüfen |
| Melden / Blockieren | `09b`/`09n` · pforep/pfoblk · C | ✅ `Sicherheit/` |

## 6.3 Freunde, Gruppen, Abos

**Aufbau:** Reiter **Freunde | Gruppen**; Freunde: Kacheln **Freunde · Abos**, Liste (Tipp = Profil, ⋯ Gruppen für Person), **Anfragen** mit Annehmen/Ablehnen, **Leute hinzufügen** (Suche nach Benutzername, „Per Link einladen“). Gruppen (privat): **Neue Gruppe** (Name, Personen hinzufügen, entfernen, Fertig, Gruppe löschen).

| Funktion | Web | iPhone |
| --- | --- | --- |
| Freunde, Abos, Anfragen | `05`/`04` · frmain/frtab/folacc/folrej · C | ✅ `Profil/FreundeSeite.swift` (16.12.): oben Umschalter Freunde \| Gruppen, Reiter Freunde · Abos · Anfragen mit Zahl, Suchfeld, je Freund Knopf Gruppen (blau = in einer Gruppe, Menü mit Haken je Gruppe + Neue Gruppe) und ⋯ (Abonniert, Freundschaft beenden mit Rückfrage), Anfragen mit ✕/✓; Hinzufügen oben rechts (Seite mit Zurück, kein ×) |
| Leute suchen, per Link einladen | `05` · accview/invshare · C | ✅ `LeuteSuchen` (Benutzername-Präfix, „Per Link einladen“ über das Teilen-Blatt) |
| **Enge Freunde** (Ferdinand 19.12.2026) | Feste Freundesgruppe (ID `enge`), hängt an der Person und gilt überall: Chat-Filter, Story-Sichtbarkeit (grüner Ring, „· Enge Freunde“), Auswahlen. Setzen: Profil › Knopf **Freunde** bzw. Freunde-Liste ⋯ › **Enger Freund** (Haken), oder Gruppen › Enge Freunde (Name fest, nicht löschbar). Steht in allen Gruppenlisten zuerst, auch leer | `05`/`04` · fgset (data-g="enge")/frMenuHTML · T („Chat-Filter (19.12.)“) | ✅ Toggle **Enger Freund** im Freundschaft-Menü (`FremdesProfil`) und Freunde-Liste ⋯ (`FreundeSeite`), Gruppen-Liste mit Enge Freunde zuerst (`GruppenSpeicher.mitEngen`); Story „Enge Freunde“ setzt `cf`. Offen: grüner Ring/„· Enge Freunde“ in der Story-Ansicht (iPhone zeigt Zielgruppen noch nicht) |
| Freundesgruppen anlegen/bearbeiten | `05` · fg* · C | ✅ `GruppeBearbeiten` wie Entwurf B „Mitglieder zuerst“: Profilbilder, Name als Feld, Personen hinzufügen ›, Mitglieder mit −, Gruppe löschen (Rückfrage), Fertig unten; schreibt `users/{ich}/fgroups/{id}` {n, m, at} |

## 6.4 Mitteilungen

**Herkunft:** Glocke in der Leiste (Web) bzw. Glocke im Profil (iPhone, Entscheidung 13.12.). **Aufbau:** Reiter **Alle · Erwähnungen · Antworten · Kommentare · Gefällt mir · Freunde · Einladungen · Mitreisende** (je Zahl) · Liste mit Bild, Text, Zeit; Anfragen/Einladungen mit Annehmen/Ablehnen · „Alle als gelesen“.

| Element / Geste | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| Eintrag antippen | öffnet den Inhalt selbst (18.12.2026): Herz an Story → die Story · Markierung → genau dieses Foto/diese Story (weg → Profil › Mit mir) · Kommentar/Herz/Erwähnung/Antwort → Ort bzw. Foto · neuer Freund → Profil der Person (offene Anfrage → Freunde › Anfragen) · Ankündigung/Tipp → Ankündigung bzw. Tipps · Anfrage zum Mitverfolgen → Reise teilen · Einladung → Reisen › Anfragen · Beitritt → Reise/Ziel; Schließen führt zurück zu den Mitteilungen | `09` ntOpen · T („Foto/Ort aus einer Mitteilung schließen …“, „Tipp öffnet den Inhalt je Art“) | ✅ `MitteilungOrtAnsicht`: Kommentar/Gefällt mir/Erwähnung/Antwort öffnen den Ort (Ortskarte von unten) bzw. das Foto (Fotoansicht) ÜBER den Mitteilungen, Schließen/Wischen = zurück; Freund/Mitreisende → Profil, Einladung → Reise (16.12.); Herz an Story → die Story (auch abgelaufen, wie Archiv), Markierung → genau das Foto/die Story mit dir (18.12., `antippen`); Hinweis oben antippen öffnet die Mitteilungen und darüber gleich den Inhalt (18.12.); Anfrage zum Mitverfolgen → Blatt mit ✓ Annehmen / ✕ Ablehnen (`MitverfolgenAnfrageBlatt`, 16.12.) |
| Abschnitte | Heute · Gestern · Diese Woche · Früher | `09` · renderNt (.nt-sec) · C | ✅ Kern `MitteilungAbschnitte` (16.12.) |
| Alle als gelesen / Alle entfernen | Knöpfe unter der Liste (gelesen nur mit Ungelesenen), Entfernen mit Rückfrage | `09` · ntread/ntclear · C | ✅ unter der Liste wie Web (vorher ⋯ oben rechts, 16.12.) |
| Wischen **links → rechts** | gelesen | `09` · T („Mitteilungen: nach rechts wischen = gelesen …“) | ✅ |
| Wischen **rechts → links** | löschen mit **Rückgängig** | `09` · T | ✅ `Mitteilungen.swift` (Wischen → Löschen, Kapsel „Rückgängig“ 5 s) |
| Reiter nach Art | filtern | `09` · ntkind · C | ✅ `Mitteilungen.swift` (Kern `MitteilungReiter`, ab zwei Arten, Zahl ungelesen) |
| Herunterziehen | aktualisieren (gemeinsamer Kreisel) | `09` · T | ➖ nicht nötig: Mitteilungen kommen live (Beobachter je Art), geprüft 14.12. |
| Zahl an der Glocke | ungelesene | `22` · bellN · C | ✅ (Profil-Reiter-Badge) |

## 6.5 Konto & Einstellungen (Seite von rechts, Unterseiten von rechts)

**Hauptseite:** Profilkopf · Abschnitte **Konto** („Profil, Passwort, Konto löschen“) · **Privatsphäre** („Sichtbarkeit, Standort, Kontakt“) · **Mitteilungen** („Chat, Einladungen, Erinnerungen“) · **App und Karte** („Erscheinungsbild, Karte, Offline, Fotos“) · **Daten** („Sicherung, herunterladen, Fehlerprotokoll“) · **Hilfe und Info** („App-Demo, Hilfe, Version“) · Jetzt abgleichen · **Abmelden**.

| Unterseite / Einstellung | Web | iPhone |
| --- | --- | --- |
| Konto: Benutzername, Profilbild, Passwort ändern, Creator-Konto, **Konto löschen** (Rückfrage, „Gelöschter Nutzer“; beide Apps über den Server, der auch Lesestände, Chat-Einstellungen, Blockierliste, Stories und Highlights entfernt; Web räumt ohne Server selbst ab) | `09` · s-konto/pwopen/creatortgl/acdel · C | ✅ `Einstellungen`/`KontoLoeschen` |
| **Abmelden** gibt das Gerät frei: Suchverlauf, Chat-Entwürfe, Reiseliste, Ordner, Highlights, Chat-Hintergründe, gespeicherte Fotos und der Zwischenspeicher der Datenbank gehen weg; Geräte-Einstellungen und noch nicht hochgeladene Fotos bleiben | `09` · acctGeraetLeeren/acctVorRaus, `04` · fsNachRaus · C | ❌ Zwischenspeicher bleibt (31.12.2026) |
| Privatsphäre: Standard-Sichtbarkeit (`defvis`), In der Suche auffindbar, Standort teilen, Online-Status, Lesebestätigungen, Veröffentlichte Orte teilen, Wer mit dir in Kontakt kommt (`pvset`), Blockiert, Datenschutz | `09` · C | ✅ verglichen 16.12.: „Standort teilen“ (Privatsphäre-Modus, `MitreisendeStandort.geistSetzen`) ergänzt; Unterseiten mit großem Titel wie Web; Profilbild entfernen mit eigener Rückfrage wie avMenu; Schalter-Zeilen mit Symbol im Kreis, Erklärungen gesammelt darunter, Textzeile „Kommentare“ wie Web (16.12.) |
| Mitteilungen: Push an/aus + Arten (`pushset/pushpv/ntkopen`), stumme Chats „Wieder an“ | `08g`/`09` · C | ⚠️ Abschnitt „Push“ (`PushErlaubnis.swift`, 16.12.): noch nie gefragt → „Mitteilungen erlauben“ zeigt die iOS-Abfrage; abgelehnt → derselbe Knopf öffnet Yovamo in den iPhone-Einstellungen (iOS fragt nie ein zweites Mal); erlaubt → Stand „Erlaubt“ + Link. Von selbst gefragt wird beim ersten Öffnen eines Chats (Ferdinand 16.12. per Karte), ohne eigenen Vor-Dialog. Push vom Server über Apple seit 24.12.2026 (`PushGeraet.swift`): nach der Erlaubnis Gerätekennung in `push/{uid}/ios`, gleiche Texte und Schalter wie Web (die Push-Schalter je Art setzt bisher nur die Web-App, sie gelten für beide). Liste „Was du bekommst“ mit Stand-Symbol, Tipp = Bereich von unten mit „Hinweis in der App“ (UserDefaults mitteilungen.aus wie rp-ntoff; wirkt auf Chat-Hinweis und den neuen Hinweis oben bei Mitteilungen, `MitteilungHinweis`, 16.12.); Abschnitt „Stummgeschaltet“ mit „Wieder an“ je stummem Chat wie #ntMuted ✅ 16.12. Push über Apple ✅ 24.12. (Tipp: Chat-Mitteilung öffnet den Chat, alle anderen die Mitteilungen, seit 25.12. auch beim Start der App durch den Tipp; App offen: Chat-Nachrichten nur als eigener Hinweis oben, andere als iOS-Banner) Abschnitt **Ton** (nur iPhone, 25.12.2026, `MitteilungsTon.swift`): Auswahl mit Haken **Esel „I-A“** (Standard, vorausgewählt) · **Wal** · **Drache** · **Biber** (25.12.) · **iPhone-Standard**; je Chat eigener Ton in der Chat-Info (geht vor); Antippen spielt den Ton und speichert ihn am Gerät (`push/{uid}/ios/{kennung}.ton`), gilt für alle Push-Mitteilungen mit Ton auf diesem iPhone, „Gefällt mir“ bleibt ohne Ton. Web: kein eigener Ton (Web-Push kann keinen Ton wählen) |
| App und Karte: Erscheinungsbild (hell/dunkel/auto), Einheiten, Karte (3D beim Hineinzoomen, Navigation in 3D, Fahrtrichtung), Entdecken-Quellen/Beispiele, Story-Dauer, Story-Archiv | `09` · theme/unit/mapset/dcsrcset/dcdemoset/stdur/staropen · C | ✅ „App und Karte“: Erscheinungsbild Auto/Hell/Dunkel (16.12., ganze App; Karte im Dunkelmodus dunkel und hell in Papierfarben wie Web `darkenStyle`/`colorStyle`, `KartenFarben.swift`, 21.12.), Offline/Gerätezugriff, Entdecken zeigt; Story-Dauer/-Archiv unter Privatsphäre wie Web. Entfernungen Kilometer/Meilen (Kern `Einheiten`, wirkt auf `Geo.text`/`Navigation.strecke`/Freunde-Abstand), Karte: 3D beim Hineinzoomen (ab Zoom 15 nach Finger-Zoom einmal kippen, unter 13,5 flach, wie v3dMoveEnd), Navigation in 3D und In Fahrtrichtung drehen (gelten beim Start der Navigation) |
| Offline und Speicher, Gerätezugriff | `09` · C | ⚠️ `GeraetEinstellungen.swift`: Gerätezugriff ✅ (Entwurf A, Ferdinand 17.12.: EINE Liste Standort/Kamera/Mikrofon/Fotos/Mitteilungen, jede Zeile mit Pfeil – noch nie gefragt → iOS-Abfrage, sonst zu Yovamo in den iPhone-Einstellungen; Fotos ohne vollen Zugriff mit blauem „Voller Zugriff empfohlen“ in der Zeile; keine weiteren Gruppen); Speicher: Fotos-Zwischenspeicher mit Größe und Leeren ✅, Offline-Karten je Reise mit Größe und Löschen ✅ (`OfflineKartenListe`, 16.12.), Abschnitt **Hochladen** (17.12.): „Reisefotos hochladen“ Nur über WLAN (Standard) / Auch mobile Daten, wartende Fotos mit Größe, „Jetzt hochladen“ (auch mobil), nach 5 Fehlversuchen „Fotos verwerfen“ ✅ (`HochladenEinstellungen`), Stadtpakete fehlen; „Fotoqualität“ ausgegraut „noch nicht verfügbar“ wie Web ✅ **Chats auf diesem iPhone** (Speicherkonzept, Ferdinand 17.12.2026 „Nie von selbst löschen“): Gesamtgröße (Text, Fotos, Sprache), Seite mit Text-Größe und Fotos/Sprache je Chat (größte zuerst, Tipp = löschen mit Rückfrage) und „Alle Fotos und Sprachnachrichten löschen“; „Zwischenspeicher leeren“ betrifft nur Reisefotos, nie Chat-Fotos |
| **Unterwegs: „Nächster Stopp live“** (21.12.2026, nur iPhone) | — (Web kann das nicht) | ✅ `Einstellungen.swift` › App und Karte: Schalter, Standard an; aus = Live-Anzeige verschwindet sofort |
| Daten: Plan als Datei sichern / Sicherung laden (seit v1280: vorhandene Reisen erst nach Rückfrage ersetzen, unbekannte als neue Reise ohne Fotos), Alle Daten herunterladen (seit 31.12.2026 auch eigene Kommentare, Ausgaben, Empfehlungen, Stories, Highlights, Freundesgruppen, Ankündigungen, Tipps, Blockierte, Abos und Einstellungen), Fehlerprotokoll (Kopieren, Leeren, automatisch senden), Datenmüll prüfen | `09`/`05` · export/dlall/err*/muell* · C | ⚠️ „Alle Daten herunterladen“ ✅ (`Profil/DatenExport.swift`, JSON wie dlAllData, über das Teilen-Blatt); Plan sichern/Sicherung laden, Fehlerprotokoll, Datenmüll prüfen nur in der Web-App (Laden überschreibt Reisen, bewusst nicht in der App) |
| Hilfe und Feedback (Art, senden; Eingegangenes für Admin), Meldungen (Admin), App-Demo, Version | `09`/`09n` · fb*/rep*/demo · C | ⚠️ Feedback senden ✅ `Feedback.swift` (Frage/Fehler/Idee, feedback/{id}); Eingegangenes Feedback und Meldungen für den Verwalter ✅ 14.12. (`Profil/Verwaltung.swift`: Offen/Erledigt, Wischen Erledigt/Löschen mit Rückfrage, Profil der gemeldeten Person); Rundgang „Was kann Yovamo?“ als erste Zeile ✅ 24.12. (`Rundgang/`, 01 Abschnitt 1.6; ersetzt im iPhone die App-Demo der Web-App); Version ✅ |
| Transitland-Schlüssel | `09` · tl* · C | ➖ |
| Nutzungsbedingungen nachträglich | `09` · C | ✅ `Konto/Nutzungsbedingungen` |

## 6.6 Highlights

Eigene Highlights (nur selbst erstellt): **Neu** → Reise wählen (Alle Reisen/einzelne), Fotos auswählen („n Fotos aus …“, Top), Kategorien, **Weiter**, Name, Titelbild, Sichtbarkeit, **Fertig**; Highlight öffnen = Story-Ansicht; Bearbeiten, **Highlight löschen**. Fremde Highlights auf deren Profil.
| Funktion | Web | iPhone |
| --- | --- | --- |
| Anlegen, ansehen, bearbeiten, löschen | `09c` · hl* · C | ✅ `Highlights`/`Teilen/HighlightErstellen` |

## 6.7 Stories

**Leiste** im Entdecken (07): „Deine Story“ + Stories der Freunde (Ring = neu). **Neue Story:** Foto aufnehmen oder wählen (Kamera/Mediathek, Reisefotos je Reise), **Ort anheften** (Suche, „Keinen Ort anheften“), **Unterschrift** (steht unter dem Ort), **Personen markieren**, Sichtbarkeit (Freunde …), **Teilen**. iPhone (19.12.2026, Entwurf story-neu/runde3): Seite 1 Raster – Reiter **Kamera · Mediathek** (Kamera-Kachel oben links, Kapsel **Zuletzt ⌄** = Zuletzt · Nach Tagen · Nach Tagen und Orten, eingeschränkter Zugriff: „Mehr freigeben“, ohne Zugriff: Kamera/Foto wählen/Einstellungen) und **Aus meinen Reisen** (Reise ⌄, Tageskapseln „Alle Tage · 3 Sa 19. …“ seitlich wischen, filtern); Tipp auf ein Foto (einzeln, keine Mehrfachauswahl) → Seite 2 von rechts: Vorschau mit Vollbild-Knopf, Ort (aus dem Aufnahmeort vorgeschlagen), Unterschrift, Personen, Sichtbarkeit; Vollbild = Bearbeitung. **Story ansehen:** antippen links/rechts = zurück/weiter, halten = Pause, nach unten wischen = schließen, nach oben = antworten/Ort; Story-Archiv (abgelaufene, nur für dich).
| Funktion | Web | iPhone |
| --- | --- | --- |
| „Deine Story“ in der Leiste: Plus wie Instagram (dunkler Kreis mit weißem Rand bündig unten rechts am Bild) öffnet „Neue Story“; Tipp aufs Bild öffnet „Neue Story“, wenn man gerade keine Story hat, sonst die eigene Story (19.12.) | `09d` · stRowRender (.st-plus, stnew/stopen) · T „Story-Plus wie Instagram“ | ✅ `Profil/StoriesModell` (`StoriesLeiste`, `StoryPlus`) |
| Story erstellen (Foto, Ort, Markieren, Sichtbarkeit). **Runde 3 (Ferdinand 19.12.2026):** Seite 1 Raster: Reiter **Kamera · Mediathek** (Kamera-Kachel oben links, dann Mediathek, beide öffnen im Web die Systemauswahl von iOS; darunter deine Fotos aus der App, Kapsel **Zuletzt ⌄** = Neueste zuerst · Nach Tagen · Nach Tagen und Orten, gemerkt) und **Aus meinen Reisen** (Reise ⌄, laufende Reise zuerst, Tageskapseln seitlich wischen, Kapsel filtert auf den Tag). Keine Mehrfachauswahl: Tipp aufs Foto → Seite 2 **Foto groß**: Vorschau wie bei Freunden (Ort, darunter **Unterschrift** unten links), Vollbild-Knopf, Zeilen Ort anheften · Unterschrift · Personen markieren · Sichtbar für, „Freunde dürfen teilen“, **Teilen** unten über die volle Breite; ‹ zurück zum Raster. **Vollbild** (Tipp auf die Vorschau): Text (Aa: 3 Stile, Ausrichtung, 6 Farben + Pipette aus dem Foto), Sticker (Ort, Tag, Uhrzeit, @Person = im Menü „Personen markieren“ Gewählte; dort abgewählt verschwindet der Sticker vom Foto, 25.12.2026), ein Finger verschiebt, zwei Finger drehen/vergrößern, auf den Papierkorb ziehen löscht, Tipp auf gewählten Text bearbeitet; **Ausschnitt** (ein Finger verschiebt, zwei Finger zoomen, Drehen, Spiegeln, Ganzes Foto ↔ Füllen, Zurücksetzen; Querformat automatisch ganz mit Farbverlauf-Rand aus den Bildfarben), **Licht** (Filter Original/Hell/Warm/Kühl/S/W/Verblasst, Regler Helligkeit/Kontrast/Wärme), **Zeichnen** (3 Stärken, Farben, Pipette), **Unscharf** (Pinsel über Gesichter/Kennzeichen; Web ohne automatische Gesichtserkennung), **Rückgängig** oben links; × verwirft die Änderungen, „Fertig“ rechnet das Bild auf 1080 × 1920 | `09d` stRender/stPost + `09da` sn*/sf* (sfScene, sfCompose, sfAuto) · T „Neue Story Runde 3 …“, „Neue Story Vollbild Teil 2 …“ | ✅ `Teilen/StoryErstellen` (19.12.2026): Raster `Teilen/StoryFotoRaster` (PhotoKit, Kern `StoryFotoAuswahl`: Tag = Aufnahmedatum im Reisezeitraum, Ort = GPS ≤ 300 m vom nächsten Ort der Reise; Zuletzt = Aufnahmedatum, Neueste zuerst; Sortierung gemerkt `rp-story-sort`), Kamera über `KameraAufnahme`; Feld „Unterschrift“ mit „Fertig“ über der Tastatur |
| Story-Vollbild bearbeiten (nur iPhone, 19.12.2026) | – | ✅ `Teilen/StoryBearbeiten`: × verwerfen (mit Rückfrage), Rückgängig, „Fertig“ rechnet ein Bild 1080 × 1920 (Entwurf bleibt zum Weiterbearbeiten); rechts Werkzeuge **Text** (3 Stile, Ausrichtung, 6 Farben + eigene + Pipette aus dem Foto; Tipp aufs Bild = neuer Text, Tipp auf Text = bearbeiten), **Sticker** (Ort, Tag, Route des Tages, @Person = Markierung: steht auch unter „Personen markieren“, bekommt Mitteilung und sieht die Story; Sticker gelöscht = nicht mehr markiert, außer zusätzlich im Menü gewählt; im Menü abgewählt = Sticker verschwindet vom Foto (25.12.2026), Uhrzeit, Wetter bei Fotos der letzten 3 Std. über MET Norway mit Quellenangabe), **Ausschnitt** (zwei Finger zoomen, ein Finger verschieben, Drehen, Spiegeln, Rand = Farbverlauf aus dem Foto), **Licht** (Helligkeit, Kontrast, Wärme), **Filter** (Original, Warm, Matt, Kühl, Kräftig, Mono), **Zeichnen** (3 Stärken, Farben, Strich zurück), **Gesichter** unscharf (Vision); Ebenen: ziehen, zwei Finger drehen/vergrößern, auf „Zum Löschen hierher ziehen“ ziehen = löschen. Ort und Unterschrift bleiben live unten links (antippbar) |
| Herz an fremder Story bleibt; „… gefällt deine Story“ | `09d` · stLike/stLkLoad/stLkWatch · C | ✅ beide (16.12.): Herz wird in `v/{ich}.lk` gespeichert und beim Öffnen von dort gelesen (Web `stLkLoad`, iPhone `StoryVerwalten.herzLaden`); der Besitzer bekommt je Person und Story eine Mitteilung (Gefällt mir), Web öffnet beim Tipp die Story; Push „… gefällt deine Story“ (Server `storyHerzPush`) öffnet beim Tipp ebenfalls die Story (`?story=`, 18.12.) |
| Story ansehen mit Gesten | `09d` · T („Wischen nach unten schließt …“) | ✅ `Fotos/StoryAnsicht` |
| Eigene Story: Kopf „Deine Story“ + „noch n Std.“, unten Reihe **Gesehen · Zu Highlight · Löschen**; Unterschrift unter der Ort-Kapsel (Runde 3, 19.12.2026, vorher darüber) | `09d` · stShow (.stv-own, stLeft) · C | ✅ `Fotos/StoryAnsicht` (vorher im ⋯-Menü, 16.12.); Ort-Kapsel antippen schließt die Story und öffnet den Ort auf der Karte (stPlace, Haupt `ortAufKarte`, 16.12.) |
| Story-Archiv | `09d` · starshow · C | ✅ |
| **Teilen mit Rückmeldung** (Ferdinand 25.12.2026): sofort zurück zur Leiste, eigener Kreis zeigt „Wird geteilt“, dann „Story geteilt“. Fehler oder kein Netz: Entwurf bleibt, Grund steht dort, Knopf „Erneut versuchen“. Doppeltipp und erneuter Versuch ergeben nie eine zweite Story | `09d` · stPost/stFail/stSid · T („Neue Story teilen: …“) | ✅ `Teilen/StoryHochladen` (25.12.): Seite schließt sofort, eigener Kreis zeigt das Story-Foto, der Ring füllt sich nach Dateigröße, darunter „Wird geteilt“ → „Geteilt“ (Haken); Meldung „Story geteilt · 48 h sichtbar“ mit **Ansehen** (aus Profil/Chat vorher „Story wird geteilt“). Fehler: roter Ring mit „!“, „Nicht geteilt“; ohne Netz Uhr und „Wartet“; Tipp = Erneut versuchen · Story ansehen · Story verwerfen. Bleibt auf dem Gerät, geht bei Netz, App vorn und nach Neustart von selbst weiter (bis 24 h). Stürzt die App mitten im Hochladen ab: „Nicht geteilt“, nur von Hand erneut |
| Neue Story: Schalter **Freunde dürfen teilen** (Standard an) | `09d` · stfw · T („Ankündigung weiterleiten und teilen“) | `StoryErstellen` Schalter in „Einstellungen“ |
| Fremde Story eines Freundes: Knopf **In meiner Story teilen** (Pfeilkreis neben Herz), nur wenn erlaubt und nicht selbst geteilt; geteilte Story zeigt „geteilt von @…“; Ankündigungs-Story teilen = Ankündigung teilen (6.8) | `09d` · stRepost/stCanRepost · T | `StoryAnsicht` Pfeilkreis neben Herz (`StoryVerwalten.teilen`, Ankündigung → `inStoryTeilen`), „geteilt von“ im Kopf |

## 6.8 Reise ankündigen und Tipps

Bereich: Reise, Zeitraum (`andate`), Empfänger (Freunde/Gruppen, „n Freunde gewählt“, Fertig), **Mitteilung senden** (Schalter), **Als Story teilen** (Std. in ihrer Story-Leiste), Senden. Empfänger: **Tipp schicken** (Ort oder Text, Suche). Besitzer: Liste „Tipps aus deiner Ankündigung“ – Behalten/Merken, Ausblenden/Wieder zeigen, Im Chat antworten, Ankündigung beenden, Erneut ankündigen.
| Funktion | Web | iPhone |
| --- | --- | --- |
| Ankündigen, Tipps schicken, Tipps verwalten | `09e` · an* · C | ✅ `Teilen/Ankuendigen*`; Ankündigungs-Kreise im Profil ganz links in der Highlights-Leiste wie Web `anOwnCircles`/`anFriendCircles` (eigenes Profil nach „Neu“, fremdes zuerst; Ferdinand 16.12.: eine Zeile statt zwei) |
| **Freunde dürfen teilen** (Schalter je Ankündigung, Standard an; aus = `fw:false`) | `09e` · anfwok · T („Ankündigung weiterleiten und teilen“) | `AnkuendigenBlatt` Schalter „Freunde dürfen teilen“ |
| Empfänger: **Schreiben** · **Weiterleiten** (Auswahl eigener Freunde, Reisender nicht dabei, schon weitergeleitete abgehakt) · **In meiner Story teilen** (= an alle eigenen Freunde weiterleiten + eigene Story mit der Ankündigung). Weitergeleitete zeigen „Geteilt von @…“ und lassen sich nicht weiterleiten (eine Stufe) | `09e` · anchat/anfw/anfwpick/anfwgo/anrepost · T | `TippSchicken` runde Knöpfe Schreiben · Weiterleiten (`WeiterleitenBlatt`) · In meiner Story; „Geteilt von“ |
| Tipps-Eingang: Filter **Alle · Freunde · Extern** (nur wenn Externe da sind), Externe mit „über @…“, Zeile **Geteilt von** (wer weitergeleitet hat, wie viele erreicht), Chat-Knopf auch bei Externen (als Anfrage) | `09e` · antipf/anFwSumRow · T | `TippsSeite` Segment Alle/Freunde/Extern, Kapsel „über @…“/„Extern“, Zeile „Geteilt von“, Chat-Knopf (Anfrage) |

## 6.9 Personen markieren

Auf Fotos/Stories Personen markieren (Freunde mit Suche, Fertig · n markiert); Markierte sehen „Mit mir“; **Mich entfernen** (mit Rückgängig), „In meinem Profil zeigen“.
| Funktion | Web | iPhone |
| --- | --- | --- |
| Markieren, ansehen, Mich entfernen, im Profil zeigen | `09k` · tg* · C | ✅ `Teilen/Markieren` (Mich entfernen ohne Rückfrage, 5 s „Rückgängig“, erst danach geschrieben – wie Web) |

## 6.10 Melden und Blockieren

Melden (Grund wählen) für Profil, Kommentar, Nachricht, Foto; Blockieren (Rückfrage, „Auch blockieren“ beim Melden); Blockiert-Liste mit **Freigeben**; Admin: eingegangene Meldungen (Profil, Löschen, Status).
| Funktion | Web | iPhone |
| --- | --- | --- |
| Melden / Blockieren / Blockiert-Liste | `09n`/`09f` · rep*/blkoff · C | ✅ `Sicherheit/`, `Profil/` |
| Admin-Meldungen | `09n` · repin · C | ➖ (nur Web) |

---

## Fehlliste iPhone (Profil/Konto) → Thread „Fotos und Profil in der iPhone-App“

1. ~~Mitteilungen: Reiter nach Art, Löschen mit Rückgängig~~ – erledigt 13.12. (iPhone)
2. Einstellungen: ~~Gerätezugriff~~, ~~Zwischenspeicher~~ erledigt 13.12.; Offline-Karten je Reise mit Löschen ✅ 16.12. (`OfflineKartenListe`), Stadtpakete offen
3. Daten: ~~alle Daten herunterladen~~ ✅ 14.12.; Sicherung laden/sichern, Fehlerprotokoll – nur Web (Entscheidung offen, ob nötig)
4. ~~Hilfe und Feedback senden~~ erledigt 13.12.
5. ~~Dein Reisejahr (Story), Status-Filter, Profil teilen per Link~~ erledigt 13.12.
6. Push je Art an/aus – nur Web (iPhone zeigt den Stand der Erlaubnis und verweist auf die Web-App)
