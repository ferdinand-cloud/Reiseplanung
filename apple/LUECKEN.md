# Lückenliste iPhone-App gegenüber Web-App

Stand 13.12.2026. Sortiert nach Wichtigkeit (A = täglich gebraucht, B = wichtig, C = später).
Zuständig nach `ZUSTAENDIGKEIT.md`. Wer einen Punkt fertig hat, setzt `[x]` mit Commit in derselben Zeile (nur die eigenen Zeilen).
Grundsatz bleibt: ERST RECHERCHIEREN, DANN BAUEN; Schreiben nur über `ReiseSpeicher` (Reisen) bzw. nach DATENMODELL.md.

## A – Reise planen und unterwegs nutzen

| | Punkt | Web-App-Vorbild | Zuständig |
|---|---|---|---|
| [x] | Reise anlegen und bearbeiten (Name, Zeitraum, Ziele mit Nächten) ✓ 9972742, b068298 | 16-tagesplan-planer-fotos, 09g | Planer |
| [x] | Ort suchen und zur Reise/zum Tag hinzufügen (Apple-Suche MKLocalSearch statt Photon) ✓ b068298 | 07-ziele-suche, 14-wege-orte | Planer (Suche-Baustein: Haupt) |
| [x] | Tagesplan bearbeiten: Reihenfolge (Menü), Ort auf anderen Tag, löschen, Uhrzeit, Notiz ✓ b068298 | 10-karte, 16 | Planer |
| [x] | Bewerten (7 Stufen, Highlight, Overrated, je Person rateU/overU) und Privat-Markierung ✓ b068298, 320d2e5 (Privat: SichtbarkeitKnopf) | 09-profil, 04 privSet | Planer |
| [x] | Tagebuch je Tag schreiben ✓ b068298 | 16, 20-karte-aufbau | Planer |
| [x] | Fotos zur Reise hochladen (PhotosPicker, Aufnahmeort aus Metadaten, Storage `st:1`, privat-Start) – 9ea8c19f, im Ort-Bereich; Mediathek-Import `.mediathekImport` auf der Reiseseite noch einhängen (Planer) | 16, 16b | Fotos/Profil |
| [x] | Wunschliste und gemerkte Ziele („Gemerkt“) lesen, merken, einplanen ✓ Gemerkt/ (Liste, Verteilen, Ziele, Merken-Knopf, Link teilen) | 17-wunschliste-reise, 07 | Wunschliste/Rückblick |
| [x] | Karte: Ortskarte beim Antippen – öffnet OrtBlatt (91027482); Öffnungszeiten aus OSM, Webseite/Telefon aus Overture ✓ (OrtInfos, Planer) | 13-kartenpunkte, 15d | Haupt |
| [x] | Karte: Wege zu Fuß/Auto zwischen Stopps (MKDirections, Rad als Fußweg), keine Luftlinien (91027482) | 14, 24-karte-v1 | Haupt |
| [x] | Karte: Welt-Ansicht mit allen Reisen beim Rauszoomen (Globus, Sammelkreise mit Foto) | 24-karte-v1, 09j | Haupt |
| [x] | Liste „Besucht“ (Orte/Highlights/Fotos) als Knopf in der Karte; Suche-Reiter (Orte: 08f87c37) | 17, 07 | Haupt |
| [x] | Mitteilungen als Knopf im Profil (Ferdinand 13.12.: kein eigener Reiter) – Glocke mit Zahl, Anfragen annehmen/ablehnen, Wischen gelesen/löschen | 08g, Mitteilungen | Fotos/Profil |
| [x] | Mitreisende/Beobachter einladen, Rollen, Reise verlassen ✓ 320d2e5, Freunde mit einem Tipp 428bfd76 (per Chat: Chat-Thread mit PersonenVerwalten.einladen) | 04, Reise-Einstellungen | Planer |
| [x] | Planer: Reiseziel hinzufügen/entfernen (Ziel-Menü „Ziel entfernen“ mit Rückfrage) – e986bf89; „Auf der Karte zeigen“ im Ziel-Menü ✓ 14.12. | 16 (plZielAdd, PLH-Menü) | Planer |
| [x] | Flüge eintragen/ändern/löschen (Planer-Knopf „Flug“, Flughafen-Suche, Buchungscode/Sitz privat in flB) | 16, 15-fluege | Planer |
| [x] | Unterkünfte: gemerkte oder gesuchte Unterkunft für Nächte einplanen, ändern, „Nicht mehr gebucht“; Check-in/-out, Buchungsdaten privat (stayB) | 16 Unterkünfte-Reiter | Planer |
| [x] | Tagesplan: Stopps per Ziehen umsortieren (⋯ › Reihenfolge ändern), Unterkunft am Tag verschieben (hfree), Anreisetag „Im Hotel starten“ (hsIn) | 16, hotel-verschiebbar | Planer |
| [x] | Platzhalter anlegen (5 Vorlagen + eigener Name) und Alternativen hinzufügen/entfernen; Übernehmen aus Abstimmung (#plhTake) im Platzhalter-Bereich – 04feecff | 17b-platzhalter | Planer |
| [x] | Warnung „laut OpenStreetMap geschlossen“ in der Tageszeile und beim Einplanen (ohRowMark/ohWarn) – Kern OrtInfos.pruefen ist da | 07 ohRowMark | Planer |
| [x] | Reise löschen (nur Besitzer, Rückfrage), Titelbild wählen, eigene Orte umbenennen (canRename) | 09g, 04, ort-herkunft | Planer |

## B – Gemeinsam und sozial

| | Punkt | Web-App-Vorbild | Zuständig |
|---|---|---|---|
| [x] | Chat: Gruppen anlegen, Gruppen-Info (Name, Mitglieder, Admin), Chat-Info-Seite, stumm/archivieren/fixieren – 4f76742 | 08b, 08i, 08f | Chat |
| [x] | Chat: Ort/Reise teilen, Reisechat je Reise, Abstimmung über Platzhalter – 13adb0d, c0da866, 91f3e80 (Einbau Ortskarte/Reiseseite: Planer; Übernehmen des Platzhalters: Planer; Einladen per Chat ✓ d34d501f) | 08j, Reisechat | Chat |
| [x] | Kommentare an Orten (`trips/{id}/comments`, @Erwähnungen, Antworten) – e41aaed (`OrtKommentare`, Einbau: Planer) | 06-kommentare-entdecken | Chat |
| [x] | Online-Status und Lesebestätigungen (gegenseitig) – 18cc493 (Schalter `ChatPrivatsphaere`, Einbau: Profil) | 08c-lesen, 08d | Chat |
| [x] | Veröffentlichen eines Orts (Freunde/Alle, Fotos wählen), Entdecken vollständig – 4ba6f1c0 Sichtbarkeit/Veröffentlichen (Empfehlung recs/pub), 8cfadce7 Entdecken mit Reise-Auswahl; offen: Merken-Zähler | 04 Veröffentlichen, 06 | Fotos/Profil |
| [x] | Stories und Highlights erstellen, Personen markieren – 682222a5 Story/Highlights, 7860eb79 Markieren + Reiter „Mit mir“, fddb4a45 Story aus Reisen/Ort/Gruppe + Archiv, Kamera-Aufnahme in Neue Story | 09c, 09d, 09k | Stories/Ankündigen |
| [x] | Profil bearbeiten (Bild, Name), Freunde/Anfragen/Abos, Einstellungen (Privatsphäre, Kontakt) – 73960c54 Einstellungen/Profilbild/Benutzername, 37971f71 Freunde + Suche, 3da0c3a3 Abos | 09, 09f, Konto-Seite | Fotos/Profil |
| [x] | Reise ankündigen und Tipps sammeln – 682222a5 (Kern `Ankuendigen`, Blatt, Tipps, Merken über ReiseSpeicher), Einstiege Reiseseite/Profil/Entdecken/Mitteilungen 7860eb79 | 09e-ankuendigen | Stories/Ankündigen |
| [x] | Standort mit Freunden teilen (CLLocationManager, `fl/`, `flcfg/`) – 89e0048, cce5415: Knopf „Freunde“ mit ⌄ im Karten-Menü (FreundeWerkzeug, dbfb1dfa), Profilbilder gebündelt, nur bei offener App; Aufbau an Web angeglichen 14.12. | 23-freunde-standort | Standort/Start |
| [x] | Startseite je nach Lage (laufende Reise → Tag; Beobachter → Lebenszeichen, Wetter MET Norway) – 89e0048: nach ≥ 5 Std. Pause auf der Karte | 19b, 19c | Standort/Start |

## C – Später

| | Punkt | Web-App-Vorbild | Zuständig |
|---|---|---|---|
| [ ] | Push-Mitteilungen (APNs/FCM) – braucht bezahltes Apple-Konto | 08g-push | Haupt + Chat |
| [x] | Alte Reise nachtragen ✓ (12d48a1f), Fotos zuordnen, Orte schnell bewerten ✓ d3bcd94f (Checkliste, Orte je Stadt, Orte nachtragen; Datei-Import und Städte/Zeit ändern seit 14./16.12. auch iPhone) | 09i, 09l, 09m | Wunschliste/Rückblick (Fotos zuordnen: Fotos/Profil – gebaut f84cd006, Reiseseite 94b8f27e) |
| [x] | Tagesrückblick mit animierter Route ✓ 66d34b2d | 19-start-rueckblick | Wunschliste/Rückblick |
| [x] | PDF-Export der Reise ✓ Rueckblick/ReisePDF.swift (dazu Reise-Rückblick + Reise-Story) | 05-export-offline | Wunschliste/Rückblick |
| [x] | Offline-Paket (Karte; ÖPNV-Linien, Haltestellen, Bezirke seit 16.12. mit) | 05, offline-modus | Haupt |
| [x] | ÖPNV-Linien/Stadtviertel als Kartenebenen (Linienkarte, Bezirke) | 12-kartenebenen | Haupt |
| [x] | Tavi (Vorschläge in Bereichen): Knopf mit Hinweis in Reiseseite, Zielseite, Ortskarte, Gruppen-/Reisechat, fremdem Profil, Tipps (`Karte/TaviBereiche.swift`) | 28-tavi-bereiche | Haupt |
| [x] | Letzte Aktivitäten auf Reise-/Zielseite ✓ a8cfc5b | 09h | Wunschliste/Rückblick |

## Abgleich 16.12.2026 (Auftrag Ferdinand: „aufwendigst vergleichen, fertig bauen“)

Thread „iPhone-App an Web-App angleichen und fertig bauen“ führt diese Liste; jeder Bereichs-Thread pflegt seinen Block.
Prüfweg: docs/FUNKTIONEN.md + docs/funktionen/*, LIVE-Web-App, Simulator-Bilder (Zweig iphone-bilder),
**neu:** Oberflächentests `YovamoUITests` (Abläufe wie Zurückwischen) mit Bildern je Schritt im Zweig `ablauf-bilder-<zweig>`.
Offene Fragen an Ferdinand: `OFFENE-FRAGEN.md` (selbst entscheiden, notieren, später einzeln fragen; nichts, was Geld kostet).

### Chat (iphone/chat)

| | Punkt | Quelle |
|---|---|---|
| [x] | Aus dem Chat rauswischen führt erst nochmal in den Chat, dann zurück (vor allem archivierte) – behoben, Oberflächentest grün (Lauf 49694612692) | Ferdinand 16.12. |
| [x] | Probleme mit fixierten Chats (Öffnen, Zurück, Halten) – Oberflächentest grün (öffnet den getippten, Zurück, Halten-Menü) | Ferdinand 16.12. |
| [x] | Fixierte Chats per Halten + Ziehen umsortieren wie Web – `FixierteReihe` (UIKit), Oberflächentest grün (Lauf 49706788330) | FUNKTIONEN 5.1 ⚠️ |
| [x] | Menüs (⋯, Zeile halten, Mehr, Nachricht halten) Bild für Bild mit Web verglichen: Reihenfolge/Wörter wie Web (476e0c4c), Profilkreise mit Verlauf wie Web | Ferdinand 16.12. |
| [x] | Übergänge/Flüssigkeit: Chat öffnet unten, Tastatur verdeckt nichts, Halten ohne Sprung (Oberflächentests grün), neue Nachrichten gleiten ein, Schutz gegen doppeltes Öffnen, Gespräch nach kurzer Pause – in main f41da096 | Ferdinand 16.12. |

### Karte und Grundgerüst (iphone/haupt) · Planer, Tagesplan, Gemerkt (iphone/planer, iphone/gemerkt) · Profil, Fotos, Entdecken, Stories, Standort (iphone/fotos-profil, iphone/teilen, iphone/standort)

Je Bereichs-Thread ein eigener Block hier darunter.

## Abgleich 16.12.

Auftrag Ferdinand 16.12.2026 00:31 („aufwendigst vergleichen, kleinste Details“). Je Thread ein eigener Unterabschnitt.
`[x]` = gebaut und im Action-Lauf grün; „prüfen“ = Verhalten nur am Gerät feststellbar.

### Karte und Grundgerüst (Thread „iPhone-Karte und Grundgerüst angleichen“, Zweig `iphone/haupt`)

Verglichen: Simulator-Bilder (Zweig `iphone-bilder`) mit Web-Bildern iPhone-Format (Projektdateien `iphone-karte/web/`), Ferdinands iPhone-Bilder vom 14.12., `docs/funktionen/01` + `02`.

| | Abweichung | Web | iPhone vorher | Stand |
|---|---|---|---|---|
| [x] | Reise-Menü: Aufbau | Welt-Kopf mit Zahlen, „Als Nächstes“, Freunde unterwegs, Wechseln = Welt + 3 Reisen, „Alle Reisen · n ›“ als zweite Seite (Gruppen je Jahr), Ziele zweispaltig, Suche mit Abschnitten Reisen/Ziele/Freunde | Welt + alle Reisen untereinander, Suche nur Namen | gebaut 0533c2da (Kern `ReiseMenue`) |
| [x] | Reise-Menü: Knöpfe | gleich breit (Planer · Einstellungen · Reisechat · Ankündigen), Beobachter nur „Reise-Details“ | mit `Spacer` an den Rändern verteilt, Beobachter sah Planer/Einstellungen | gebaut 0533c2da |
| [x] | Reisebild (Kapsel, Listen) | Titelbild (`tripCover`) bzw. Buchstaben in Reisefarbe (`tripColor`), ein Wort = ein Buchstabe | graues Kürzel, zwei Buchstaben | gebaut 0533c2da (`ReiseBildKreis`) |
| [x] | × in Bereichen | grauer Kreis, dunkles × | Glasknopf mit **blauem** × (App-Farbe) | gebaut 0533c2da (`SchliessenKnopf` in BereichKopf, Suche, Tavi, Reise-Menü); andere Bereiche: Threads stellen auf `SchliessenKnopf` um |
| [x] | Meldungen unten (01 › 1.11) | Insel, Symbol im grauen Kreis, 2 Zeilen + leise Zeile, Aktion rechts, Restzeit-Strich, nach unten wischen, 5 s / mit Aktion 7 s | Kapsel, 2,5 s, nicht wegwischbar, nur „Rückgängig“ | gebaut (`UntenMeldung`, eigene Aktionen möglich) |
| [ ] | Kompakter Plan bei vielen Stopps | Insel bleibt zwischen Kopf und Suchleiste, scrollt innen | iPhone-Bild 14.12.: Insel deckt Reise-/Tag-Kapsel und reicht bis zur Suche | Simulator-Bild 065cdbb (3 Stopps): Insel unter dem Kopf, endet über der Suchleiste; bei vielen Stopps `ViewThatFits` → scrollt innen, unten 8 pt über der Suchleiste. Ferdinands Bild war vor ecaadf7c (Abstand oben 56) – am Gerät noch einmal prüfen |
| [x] | Erneut auf Reiter tippen (Profil, Chats) | Profil zurück auf „Meine“, nach oben; Chats nur in der Übersicht | Apple-Standard (Stapel zurück, nach oben) | Einstieg gebaut: Umgebungswert `reiterNochmal` je Reiter (Haupt/OrtAufKarte.swift); Profil ✅ (fotos-profil, f03364a0: Reiter „Reisen“ + nach oben); Chats ✅ (Suche/Filter/Auswahl zu, iphone/chat 16.12.) |
| [x] | ÖPNV: Teilschritt navigieren (02 › 2.9) | „Route“ je Teilschritt öffnet die Vorschau | fehlt | gebaut (Knopf je Schritt, `Verbindungen.swift`) |
| [x] | Ortskarte eines Cafés/Suchtreffers (02 › 2.5) | Freunde/Öffentlich, Öffnungszeiten, ÖPNV in der Nähe über den Knöpfen | nur Knöpfe | gebaut inkl. ÖPNV-Zeile (nächste Station, Hinlaufen); Höhe nach Inhalt |
| [x] | Karten-Menü oben (02 › 2.4) | vier gleich breite Knöpfe, 3D mit Kartensymbol | Lücken zwischen den Knöpfen, Symbol „3D“ | gebaut df8c223b |
| [x] | Wischen zwischen Hauptseiten (01 › 1.8) | ←/→ wechselt die Seite | TabView kann es nicht | Frage in `OFFENE-FRAGEN.md` |
| [x] | Filter ⌄ im Karten-Menü (ÖPNV, Gemerkt, Cafés) (02 › 2.4) | zweiter Bereich von unten: Abschnitt als Insel mit Alle · Keine, Kapseln mit Farbpunkt/Anzahl, Linien als zweite Seite | Apple-Menü mit Häkchen am Knopf | gebaut (`KartenFilterBlatt`) |
| [x] | Einhängen für Planer: „Route“ aus Ortskarten anderer Reiter | Karte öffnet sich mit der Vorschau | blieb auf dem Reiter | gebaut (`Hauptseiten` wechselt bei `NavigationModell.ziel` auf Karte) |
| [x] | Einhängen für Planer: Reise auf Karte aus Seiten im Karten-Stapel | Karte zeigt die Reise/den Tag | Seite (Unterkünfte, Tagesplan) blieb darüber | gebaut (`KarteSeite` leert `pfad` bei `reiseZiel`) |
| [x] | Gemerkt-Knopf in der Suchleiste (02 › 2.1) | nur bei eigener Reise; Zahl = offene gemerkte Orte | auch in Welt/Ziel/als Beobachter, Zahl inkl. Unterkünfte | gebaut |
| [x] | Einhängen für Profil/Fotos: Ort einer Story auf der Karte öffnen | Karte fliegt hin, Ortskarte | fehlte | gebaut: Umgebungswert `ortAufKarte` (Haupt/OrtAufKarte.swift) |
| [ ] | Ortskarte Suchtreffer › Zur Planung (02 › 2.5) | Frage Tag und Stelle (planAsk) | plante direkt ans Ende des Kartentags | gebaut: `EinplanenBlatt` des Planers, Kern `Ort.init(id:roh:)` öffentlich |
| [ ] | Zurück aus Seite des Reise-Menüs (01 › Ausgangslage) | Reise-Menü ist wieder offen | Karte ohne Menü | gebaut (`menueZurueck`) |
| [ ] | Tageslinie: nächster Stopp (03 › 3.1) | heute Ring um den nächsten offenen Stopp, Unterwegs Name + Wegzeit daneben | fehlte | gebaut (`TagesLinie.naechster`) |
| [ ] | Kartenknöpfe hinter Ortskarte/Suchtreffer (01 › Zweistufige Bereiche) | fahren über die Ortskarte | blieben unten, vom Bereich verdeckt | gebaut (`BlattOben`) |
| [ ] | Etappen-Details (03 › 9, 02 › Wegpunkte) | Wegpunkte (Knopf mit Zahl, Karte im Wählmodus, Wegpunkt antippen = Menü), Auge je Etappe, Stern „Vorschläge auf dem Weg“ | fehlte | gebaut: Knöpfe in der aufgeklappten Etappe des kompakten Plans (`Wegpunkte.swift`, `WegVorschlaegeBlatt.swift`, Kern `WegVorschlaege`, `ReiseAenderung.wegpunkte`); Route über die Wegpunkte; Stern mit Reitern Gemerkt · Ziele · Freunde · Öffentlich |
| [ ] | Tag-Kapsel (02 › oben) | „So 13.“, bei allen Tagen „Alle“ | „Mi. 16.“ / „Alle Tage“ | gebaut |
| [ ] | Tageslinie „+“ | im hellgrauen Kreis | nur Zeichen | gebaut |
| [ ] | Ortskarte der Karte: ÖPNV-Zeile, × und Sichtbarkeit | ÖPNV in der Nähe; × dunkel; Sichtbarkeit grau | ÖPNV fehlte; × und „Reise“ in App-Blau | gebaut (`StationZeile` über Umgebungswert `stationBei`, `.tint`) |
| [ ] | Karten-Menü: ⌄ und ÖPNV-Zahl (02 › 2.4) | ⌄ an Gemerkt/Cafés nur eingeschaltet, ÖPNV „n von m“ | ⌄ immer, keine Zahl | gebaut |
| [ ] | Kompakter Plan: Lage und Datum | Insel mittig auf der Tageslinie, „So 13. Dez“ | oben unter dem Kopf, „Mi. 16. Dez.“ | gebaut |
| [ ] | Tag wählen: vergangene Tage | blass | normal | gebaut |
| [ ] | Suche: Hinweis ohne Suchbegriff | je Quelle (Alles/Nur Reise/Nur neue), Beobachter „die Orte der Reise“ | immer derselbe Satz | gebaut |
| [ ] | Etappen-Menü › Routenoptionen (02 › Etappen-Menü) | Zeile bei Auto/ÖPNV, zweite Seite ‹/✓: Zeit, Bevorzugen, Auto meiden, Zurücksetzen | fehlte | gebaut (Kern `WegOptionen`, `ReiseAenderung.wegOptionen`, `RoutenOptionenSeite`; Verbindungen mit Abfahrt/Ankunft und Vorliebe, Auto meidet Maut/Autobahn) |
| [ ] | Fahrt zeigen (02 › 2.9 lnmenu) | Linie antippen → „Fahrt … zeigen“, Banner mit ×, Halte beschriftet | fehlte | gebaut (`FahrtAnzeige`, `FahrtKapsel`, Marken `fz|…`) |
| [ ] | Unterkünfte auf der Karte (02 › Kartenpunkte Hotel) | Haus-Punkt je Unterkunft, die des Tages kräftig, Tipp = Ortskarte | fehlten; Unterkunft im Tag wurde als nummerierter Stopp gezeichnet | gebaut (`UnterkunftMarke`, Marken `h|…`) |
| [ ] | Punkt antippen bei offenem Plan/Suche/Gemerkt (01 › Ausgangslage) | Plan klappt ein, Ortskarte (auch Café/Haltestelle); danach Plan in derselben Höhe zurück | Ortskarte öffnete nicht (zweites Blatt), Höhe ging verloren | gebaut |
| [ ] | Ansicht/Planen je Reise (02 › Kopf, 2.5 edPen) | abgeschlossene Reise startet in der Ansicht (Unterwegs); Ortskarte dort nur lesen, Stift neben × schaltet aufs Planen | immer Planen; Ortskarte in Unterwegs voll bearbeitbar | gebaut (`modusReise`, Umgebungswert `ansichtStift`) |
| [x] | Kurze Pause: offenes Gespräch und Reiseseite (01 › Ausgangslage) | Chats samt offenem Gespräch, Profil samt Reiseseite | nur Reiter | Reiseseite gebaut (`LetzteLage.profilReise`, `beimStart`); Gespräch gebaut (iphone/chat 16.12.: einmal als Startzustand des Stapels, nie nach Zurück erneut) |
| [ ] | Ortskarte › Mehr › Gruppe(n) (02 › Mehr, grppick) | Gruppen an/ab, Keine Gruppe, Neue Gruppe & zuordnen | fehlte | gebaut (Untermenü in `OrtBlatt`, Kern `.ortGruppe`) |
| [ ] | Ortskarte Kompakt (01 › Zweistufige Bereiche, cardMini) | nach unten ziehen rastet erst klein ein | nur halbhoch/hoch | gebaut (`.bereich(klein: 190)`), am Gerät Höhe prüfen |
| [ ] | Etappe im kompakten Plan aufklappen (03 › legsel) | Etappe ins Bild, andere Wege blass | nichts auf der Karte | gebaut (`etappeZeigen`, Linien-Eigenschaft `blass`) |
| [ ] | Start nach Anmeldung (01 › Laden, renderGate/bootDone) | Anmeldefenster mit Ladeanzeige, bis die Reisen da sind | Karte erschien sofort mit Ladekreis bzw. „Noch keine Reise“ | gebaut: Logo-Start bleibt über den Hauptseiten, höchstens 8 s |
| [ ] | Karten-Menü: Schloss am 3D-Knopf, Symbol „Alle Orte der Reise“ | Schloss immer zu (blau = gesperrt), Tropfen-Nadel | offenes Schloss, Stecknadel | gebaut (`OrtNadelSymbol`) |
| [ ] | Kompakter Plan: ⋯ des Tages | (Web ohne ⋯) | Glasknopf in App-Blau | grauer Kreis, dunkel wie das × |
| [ ] | × in Karten-Blättern (Ortskarte, Besucht, Verbindungen, Ortsuche, Zielkapsel) | dunkel | akzentblau (Mac-Prüfer 16.12.) | gebaut |
| [ ] | Tageslinie: Platzhalter (03 › kvLine) | Kreis mit Punkt ohne Nummer, Nummern zählen nur Orte | Platzhalter als „3“ gezählt | gebaut |
| [ ] | Kompakter Plan: Uhrzeit, Navigation (03 › kvPlan) | Uhrzeit unter dem Namen; Navigation grau, nächster Stopp blau | ohne Uhrzeit, alle blau getönt | gebaut |
| [ ] | Markierter Punkt (02 › lpRender) | Knöpfe in voller Breite, erster blau „Zum Tagesplan Mi 16.12. hinzufügen“ | Liste mit Symbolen | gebaut |
| [ ] | Name neben dem Stopp auf der Karte (02 › mkLbl) | nah herangezoomt und beim gewählten Stopp | nur Nummern | gebaut (`yv-stopp-name`) |

### Profil, Konto, Fotos, Entdecken, Stories, Standort, Startseite, Anmeldung (Thread „iPhone-Profil, Fotos, Entdecken und Stories angleichen“)

Vergleich: Web-Bilder `node tests/vergleich/web-bilder-profil.mjs <ordner>` (gleiche Testreise wie smoke.mjs) gegen Simulator-Bilder (Zweig `iphone-bilder`, `vorschau/*.png`) und Code.

| | Abweichung | Web | Zweig |
|---|---|---|---|
| [x] | Doppeltes Zurück: Ansichts-Links/`isPresented` in Stapeln mit Pfad (Einstellungen › Offline/Gerätezugriff/Feedback/Eingang/Story-Archiv, fremdes Profil › Nachricht, Profil › Story) → nur Wert-Links | – | fotos-profil |
| [x] | Mitteilungen: Abschnitte Heute/Gestern/Diese Woche/Früher fehlten | renderNt .nt-sec | fotos-profil |
| [x] | Entdecken „Wo“: nur eigene Reisen flach, ohne Ziele/Beobachtete | scopeBtns("dc") | fotos-profil |
| [x] | Einstellungen › App und Karte: Erscheinungsbild Auto/Hell/Dunkel fehlte, Reihenfolge; Privatsphäre: Story-Fußzeile, Text „In der Suche auffindbar“ wie Web | s-app, s-priv | fotos-profil |
| [x] | Einstellungen › Mitteilungen: Liste „Was du bekommst“ je Art fehlte; Hinweis oben bei neuer Mitteilung (frToast) fehlte; Konto-Zeilen mit Symbolen wie Web | ntKindsHTML, ntkRender, ntAdd | fotos-profil |
| [x] | App und Karte: Entfernungen Kilometer/Meilen, Navigation in 3D, Karte in Fahrtrichtung drehen | s-app MAPSETS | fotos-profil |
| [x] | App und Karte: „3D beim Hineinzoomen“ (Karte kippt nach Finger-Zoom ab Zoom 15) | v3d | fotos-profil (MapLibreKarte-Koordinator) |
| [x] | Einstellungen: kleine Titel statt große; Profilbild entfernen ohne Rückfrage; „Standort teilen“ fehlte in Privatsphäre | s-konto/s-priv | fotos-profil |
| [x] | Mitteilungen: „Alle als gelesen“/„Alle entfernen“ als Knöpfe unter der Liste statt ⋯ oben | ntread/ntclear | fotos-profil |
| [x] | Mitteilungen: Kommentar/Gefällt mir öffneten nur die Reise – jetzt Ort bzw. Foto über den Mitteilungen | ntOpen › openJPop | fotos-profil |
| [x] | Entdecken: „mehr anzeigen/weniger anzeigen“, aufgeklappt Kommentare + Notizen der anderen | dcTxtHTML/dcx | fotos-profil |
| [x] | Entdecken: „· 3,0 km vom Reiseziel“ unter dem Namen | dcInfoHTML | fotos-profil |
| [x] | Foto-Ansicht: Hintergrund schwarz statt Umgebungslicht aus dem Foto | .pv-amb | fotos-profil |
| [x] | Anmeldung: Bild endet mit harter Kante, Statusleiste leer; Knopf grau statt blau; Bild verschwand mit Tastatur statt kleiner zu werden | #gate, gi-kb | fotos-profil |
| [x] | Fremdes Profil: Reisen als Zeitleiste (Linie, Kreis, „Dez. · 1 Ort“, Fotostreifen) statt Karten mit Pfeil; Zahl Freunde nicht mehr ausgegraut; „@name“ nur, wenn er vom Namen abweicht | 09b pfoTripsHTML | fotos-profil |
| [x] | Standort teilen: „Für 1 Stunde pausieren“ lag als durchsichtiger Glasknopf über der Liste → blaue Hauptaktion auf deckendem Grund | .frl-foot | fotos-profil |
| [x] | Eigene Story: „Deine Story“ + Restzeit, Gesehen/Zu Highlight/Löschen als Reihe unten statt ⋯; Text über dem Ort | stShow .stv-own | fotos-profil |
| [x] | Story: Ort antippen öffnet ihn auf der Karte (stPlace) über ortAufKarte (Haupt) | stPlace | fotos-profil |
| [x] | Neue Story / Highlight mit Web-Bildern verglichen: Aufbau gleich (Teilen unten = Prüfliste Punkt 2, Highlight Schritt 2 mit Zurück wie hlback) | stpg, hlRender | fotos-profil |
| [x] | Standort mit Freunden und Startseite mit Web-Bildern verglichen (web-bilder-profil.mjs: start-*, standort-*): Aufbau gleich; Tag-Kapsel jetzt inhaltsbreit und mittig wie .sts-cap | 23, 19b | fotos-profil |
| [x] | Einstellungen: Unterseiten mit großem Titel wie Web; Privatsphäre „Standort teilen“ fehlte; Profilbild entfernen ohne eigene Rückfrage | accSubHTML, locshareset, avMenu | fotos-profil |
| [x] | Profil › Karte wie Web-Weltkarte: MapLibre-Globus statt Apple Karten, Glas-Kapsel Länder · Städte · Orte, Vollbild, Legende bereist/geplant, „+“ Neue/Vergangene Reise, Kacheln Tage unterwegs · km/mi · Flüge, Länderliste mit Flaggen, Leertext, „Reise öffnen“ am Reise-Kreis | wmHTML, allStats, wmTap | fotos-profil |
| [x] | Foto-Ansicht: × und Knopfspalte (Ort, Senden, ⋯) lagen rechts außerhalb des Bildschirms, Foto nicht mittig (Umgebungslicht machte die Ansicht zu breit, FALLEN 11) | .pv | fotos-profil |
| [x] | Fremdes Profil: ⋯ oben rechts in Akzentblau statt Textfarbe | pfo-more | fotos-profil |
| [x] | Profil › Karte: Reisen als Fotokreise (Titelbild, geplant hell mit gestricheltem Ring, gewählt groß) und besuchte Orte grün wie Web | wmTripImg | fotos-profil |
| [x] | Profil › Karte: bereiste Länder grün gefüllt, geplante gestrichelt umrandet (Web wml/wmlp) über die Länder-Ebene der Karte (Haupt 190c7e6b), eingehängt in `WeltKarteFlaeche` | wmLandGeo | fotos-profil |
| [x] | Mac-Prüfer 16.12.: „Erscheinungsbild“ brach neben Auto/Hell/Dunkel um; „Abmelden“ kräftig systemrot statt gedämpft; Profil › Reisen › Reise in der Vorschau nur Ladekreis (jetzt Beispielreise) | – | fotos-profil |
| [x] | Freunde-Seite war nur eine Liste (Freunde/Anfragen/Angefragt, Suche nach Leuten): jetzt wie Web Freunde \| Gruppen, Freunde · Abos · Anfragen, Gruppen-Knopf und ⋯ je Freund, Gruppen anlegen/bearbeiten/löschen, Leute suchen + Link | friendsPageHTML, fg* | fotos-profil |
| [x] | Einstellungen › Mitteilungen: Abschnitt „Stummgeschaltet“ mit „Wieder an“ fehlte | ntMuted/ntunmute | fotos-profil |
| [x] | Einstellungen › App und Karte: ausgegraute Zeile „Fotoqualität · noch nicht verfügbar“ fehlte; Profil-Weltkarte war im Dunkelmodus schwarz (Web bleibt hell) | s-app, wm | fotos-profil |
| [x] | Gerätezugriff: Reihenfolge Standort · Kamera · Mikrofon · Fotos und Standort-Nadel wie Web; „Zwischenspeicher leeren“ gedämpft rot statt systemrot | s-geraet, s-daten | fotos-profil |
| [x] | × oben rechts in Blättern (Standort, Freunde, Mitteilungen, Kommentare, Hochladen, Markieren, Konto …) war akzentblau statt dunkel wie Web `.sh-x` | sh-x | fotos-profil |
| [x] | Foto-/Story-Ansicht: × akzentblau statt weiß; Anmeldung: Karte „Café Lisboa“ im Bild halb durchsichtig (Maske blendete sie mit aus, Web blendet nur den Hintergrund) | pv-x, gi-bgd | fotos-profil |
| [x] | Privatsphäre: Schalter ohne Symbol mit langen Unterzeilen; Web: Zeilen mit Symbol im Kreis, Erklärungen gesammelt unter dem Abschnitt, Zeile „Kommentare“, Story-Archiv mit Lesezeichen | s-priv | fotos-profil |
| [x] | Konto › Creator-Konto ohne Stern-Symbol; Hilfe › Datenschutz mit Hand statt Schild wie Web | s-konto, s-hilfe | fotos-profil |
| [x] | Tipps: „Merken“ brach als „Mer ken“ um (ohne Symbol); Neue Story: Ort-Kapsel mit blauer Nadel statt dunkler wie Web | tip-card, stc-loc | fotos-profil |
| [x] | App und Karte: Zeilen mit langen Unterzeilen und anderen Symbolen; Web: nur Titel mit Symbol (Download, Karte, Pfeil, Kompass), Erklärungen gesammelt darunter | s-app | fotos-profil |
| [x] | Story: Ort-Kapsel ohne › (Web zeigt, dass sie zur Karte führt); Entdecken: Vollbild-Symbol Pfeile statt Ecken; Foto-Ansicht: heller Streifen unter dem Home-Balken | st-place, dc-full, pv | fotos-profil |
| [x] | Entdecken › Wo: Ziele/Vergangene/Beobachtete Reisen als Untermenüs ohne Suche; Web öffnet je einen Bereich mit Suche (Ferdinand 16.12.: wie Web) | scopePop | fotos-profil |
| [x] | Entdecken › Auswahl oben: Apple-Menü statt Filterbereich von oben wie Web (Suche, Reiter Aktuell/Ziele/Vergangen/Beobachtet, Reise-Kacheln, Knöpfe Planer/Einstellungen/Reisechat/Ankündigen, Darstellung) – ersetzt das Menü samt „Wo“-Bereich (Ferdinand 16.12. 19:30) | fbOpen | fotos-profil |
| [x] | Neue Story: Tastatur des Textfelds ließ sich nicht schließen; Vorschau nicht groß zu öffnen, kein Text direkt aufs Bild (Ferdinand 16.12. 19:29, Web: nur kleine Vorschau + Feld) | st-prev, stTx | fotos-profil |
| [x] | Story-Herz: nach Schließen/Öffnen weg, Ersteller bekommt keine Mitteilung (Web ebenso; Ferdinand 16.12. 20:19); Tipp auf die Mitteilung öffnet im iPhone noch nicht die Story (Web schon) | stLkLoad, stLkWatch | fotos-profil |
| [x] | Story/Foto nach unten schließen: dunkler Schleier fährt nach dem Bild hinterher | stV, pv | fotos-profil |
| [x] | Profil: Ankündigungen als eigene Zeile unter den Highlights; Web: ganz links in derselben Leiste | anOwnCircles, anFriendCircles | fotos-profil |
| [x] | Profil-Foto im Vollbild ohne Herz, Kommentare, Senden, Merken, Ort (Ferdinand 16.12. Variante B) | dcvMeta (dcvlike, dcvsave, dcvmap) | fotos-profil |
| [x] | Passwort zurücksetzen: Erklärung linksbündig statt mittig wie Web; Mitteilungen › Anfrage ablehnen: × akzentblau statt dunkel | pwPop, nt-req | fotos-profil |
| ➖ | Daten: Plan sichern/Sicherung laden, Fehlerprotokoll, Datenmüll prüfen bleiben Web (Daten liegen im Konto; Laden überschreibt Reisen); App-Demo der Web-App: im iPhone seit 24.12. durch den Rundgang „Was kann Yovamo?“ ersetzt (`Yovamo/Rundgang/`) | s-daten | – |
| ➖ | Profil: „Neue Reise“/„Reise nachtragen“ stehen in der Web-Zeitleiste immer, im iPhone im Plus-Menü oben links (Ferdinand 13.12. 21:00), in der Zeitleiste nur ohne Reisen – bleibt so | pf-newrow | – |

### Reiseseite, Planer, Tagesplan, Unterkünfte, Gemerkt, Rückblick (Thread „iPhone-Planer, Tagesplan und Gemerkt angleichen“, Zweig iphone/planer)

Verglichen: Simulator-Bilder (Zweig iphone-bilder) neben LIVE-Web im iPhone-Format (Beispielreise „Lissabon und Porto“), dazu `docs/funktionen/02–04`.

| | Abweichung | Web | Stand |
|---|---|---|---|
| [x] | Liste springt nach Abhaken/Löschen/Einplanen (Änderung kam ohne Animation aus dem Speicher-Task) | gleitet | `ReiseModell.setzen` mit `withAnimation` – d0ffd74 |
| [x] | Gelöschte Reisen › Reise › Zurück landet nicht auf der Liste (Ansichts-Link im Stapel mit Wert-Links) | zurück wie hergekommen | `NavigationLink(value:)` – d0ffd74 (gleiche Falle in Chat/Profil/Standort an Koordinator gemeldet) |
| [x] | Tagesplan: Route am Stopp öffnete Apple Karten | eigene Navigation (Vorschau auf der Karte) | `NavigationModell.vorschau`, außerhalb der Karte über `reiseAufKarte` – 26305b2 |
| [x] | Unterkünfte: Karte-Knopf öffnete Apple Karten | Reise auf der App-Karte am Tag | `reiseAufKarte` – 26305b2 |
| [x] | Tagesplan leer bei Option ohne Termin / ohne gültige Daten: kein Hinweis; Beobachter-Hinweis fehlte | Hinweise | 26305b2 |
| [x] | Gemerkt „Passt zu“ ohne Umweg, Sortierung nur nach Abstand, Einplanen ohne Meldung | „+ n Min.“, Wert nach Umweg/Essen, Meldung „ist jetzt Stopp n“ mit Rückgängig | Kern `GemerktVorschlaege` (+Tests) – 26305b2 |
| [x] | Tagesrückblick hell, Web dunkel und bildschirmfüllend | `rc-*`: Tage-Kapseln, Glanz-Titel, Zeitleiste, Momente, Zitat, Nächster Tag, Wischen | neu gebaut – 0844066 |
| [x] | Reise-Rückblick: Titel ohne wandernden Glanz | `rcShine` 6 s | gemeinsamer `RueckblickGlanz` (RueckblickTeile) |
| [x] | Platzhalter: „Auf der Karte“ fehlte neben Gemerkt/Suche | `slotmap` | `AlternativeKarteBlatt` (PlatzhalterBlatt) |
| [x] | Reisen-Seite: Zeile mit Koffer-Symbol, „Jetzt“-Kapsel, Städten | Status-Wort · Zeitraum · Personen | `ReiseZeile` wie `tripsPageHTML` |
| [x] | Neue Reise: Schalter „gemerkte Orte übernehmen“ fehlte | `nwzt` | `NeueReiseBlatt` |
| [x] | Tagesplan: Flug-Zeile ohne Städte/Landung/Buchung, Knopf „Weg vom Flughafen zur Unterkunft“ fehlte | `flRow`, `flhotel` | `TagesplanSeite.flugZeile` |
| [x] | Gemerkt › Einplanen öffnete „Auf welchen Tag verschieben?“ (Liste) | „„Name“ einplanen“: Tag-Kapseln, Ans Ende, Dazwischen, Als Alternative | `EinplanenBlatt` (Ortskarte der Karte einhängen = Haupt) |
| [x] | ⋯ des Tages: „Tag im Chat schicken“ fehlte | `dayshare` | Kern `ChatTeilen.tagNachricht` (+Tests) |
| [x] | Plan bei „Alle Tage“ zeigte Tag 1 statt Übersicht aller Tage | `renderAllDays` | `AlleTageSeite`, eingehängt vom Haupt-Thread in `KartenTeile` |
| [x] | Route aus Ortskarte im Profil-Reiter zeigt nichts, Karte-Knopf auf Seiten im Karten-Stapel zeigt nichts | wechselt zur Karte | Haupt-Thread: Hauptseiten wechselt zur Karte, KarteSeite leert den Stapel (c5d8baf6) |
| [x] | Bildvergleich 16.12. früh: Reiseseite „Orte & Gemerkt“ zählte Orte mit Kategorie Unterkunft nicht; Planer › Gemerkt-Namen nach Abc statt Reihenfolge des Anlegens; Zeitraum des Ziels brach neben „− 3 Nächte +“ um; Gemerkt-Abschnitte ohne Kategorie-Symbol | `np`, `plGm` (Objekt-Reihenfolge), `.pl-zr`, `gm-sec h4` | angeglichen |
| [x] | Titelbild ohne Foto immer blau-grün statt Farbe der Reise; Unterkunft-Karte kürzte Zeitraum/Check-out mit „…“ | `tripColor`, `.rsp-hero::after`, `.sy-card` | angeglichen (Kern `ReiseMenue.farbe` + `cvPastel`, Test) |
| [x] | Etappen-Menü: Hauptaktion „In Apple Karten öffnen“ (Web: keine), „Mein Standort“ änderte nur das Ziel von Apple Karten; Platzhalter „Alternative hinzufügen“ zweizeilig | `openLegModes` (`lmfrom`, `noMe`), `.plh-addr` | angeglichen |
| [x] | Ortskarte (Tagesplan): Papierflieger oben links | „Im Chat schicken“ in Mehr › Teilen (`chshare`) | ins Menü verschoben |
| [x] | Neue Reise: ein Formular (Name, Schalter Zeitraum, zwei Datumsfelder, Ziele ohne Nächte, ohne Mitreisende) | zwei Schritte `tripnew`: großer Name, Kapseln, Kalender im Bereich; Ziele mit Nächten, Mitreisende, Gemerktes | neu gebaut wie Web (d2eb675) |
| [x] | ⋯ des Tages: andere Reihenfolge, „Rückblick des Tages“ als eigener Knopf | `dayMoreItems`: Rückblick, Route, Wege, Im Hotel starten, Platzhalter, Im Chat schicken · Reihenfolge, Tagebuch | angeglichen (f8733ad) |
| [x] | Etappen-Menü „Mein Standort“: ÖPNV rechnete ab dem vorigen Stopp | `lmfrom` mit eigenem Standort | Verbindungen ab Standort, Abfahrt jetzt (459ae44) |
| [x] | Gemerkt › Ordnen: Filter „Ziel“ (Roadtrip) fehlte | `wfilt zf` | Picker „Filter: Ziel“ mit Anzahl |
| [x] | Gemerkt-Zeile: Entfernung erst unter 200 km, keine Gruppen, Symbol im Kreis | `wishRow` (`wdist`, `grpNames`, `.wi .ico`) | angeglichen |
| [x] | Nachgetragene Reise: Kopfzeile „Nachgetragen“ · Karte · Sichtbarkeit fehlte, Tavi als Funkeln | `rnp-meta`, `TAVI_IMG` | angeglichen (ReiseSeite) |
| [x] | Tagesplan: Uhrzeit am Platzhalter nicht fett | `<b>19:30</b> · Platzhalter` | angeglichen |
| [x] | Nachgetragene Reise: „Genaue Zeit“ und „Städte ergänzen“ zeigten nur „geht in der Web-App“ | `rnpEdit`/`rnpEditSave` | Kern `.nachtragZeit`/`.nachtragBearbeiten` (+Tests), `NachtragenBlatt(bearbeiten:)` |
