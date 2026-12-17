# 02 Karte: Kopf, Kartenknöpfe, Reise-Menü, Karten-Menü, Kartenpunkte, Halten, Ortskarte, Etappen, ÖPNV, Navigation

Maßstab ist das **Telefon hoch** (Web: Kartenansicht V1, `24-karte-v1.js`, `body.k2e`). Legende und Pflicht: [../FUNKTIONEN.md](../FUNKTIONEN.md).
Tageslinie, kompakter Plan und Plan-Bereich → [03-tagesplan.md](03-tagesplan.md). Suche (Leiste und Karte) → [07-entdecken-suche-besucht.md](07-entdecken-suche-besucht.md). Tavi → [08](08-standort-tavi-sonstiges.md).
Stand Code: main 13.12.2026. iPhone: `apple/Yovamo/Karte/` (MapLibre wie Web).

---

## 2.1 Aufbau der Kartenseite

**Herkunft:** Leiste › Karte (Start nach Anmeldung, siehe 01 › 1.7).
**Aufbau (im Testbrowser geprüft, G):**
- **oben:** Kapsel **Reise ⌄** (Titelbild/Kürzel + Name; als Beobachter mit Auge; ohne Reise „Welt“ mit Globus) · Kapsel **Tag ⌄** (Tageskreis in Tagesfarbe + „So 13.“, bei allen Tagen „Alle“) · rechts Umschalter **Planen (Stift) | Unterwegs (Fußgänger)** – nur eigene Reise, nicht Beobachter.
- **Beobachter:** sehen statt der Route den **bisherigen Weg**: je Tag die erlebten Orte (abgehakt, Foto, Bewertung) in Planreihenfolge ab dem Start-Hotel, an vergangenen Tagen zurück zum Hotel, als Linie in Tagesfarbe entlang der Straße (Fuß-/Autoweg, nie Luftlinie; lädt ein Stück noch, fehlt es), ohne Zeiten/Verkehrsmittel/kommende Stopps (`13` obsWayDraw, Ferdinand 16.12.2026). iPhone: ✅ gleiche Logik (Kern `BeobachterWeg`, `KartenWegeModell.beobachterLaden`, Linie gestrichelt in Tagesfarbe, 17.12.2026).
- **links:** Tageslinie (03 › 3.1), daneben bei Bedarf der kompakte Plan.
- **rechts unten:** **Kartenebenen** (Ebenen-Symbol) und **Standort** (Pfeil). Kompass erscheint nur, wenn die Karte gedreht/gekippt ist.
- **unten:** Tavi (rund, links) · Kapsel **Suchen | Gemerkt (Zahl) | Tagebuch/Plan** · **+** (rund, rechts) · darunter die Leiste.

| Element / Geste | Ort · Symbol | Wirkung | Web | iPhone |
| --- | --- | --- | --- | --- |
| Laden und Vorladen der Karte | – (unsichtbar) | Karte steht ab dem Start im Hintergrund (`#gl`); Stil und Kacheln aus dem Zwischenspeicher des Service Workers (Stil sofort, im Hintergrund aufgefrischt; bis 3000 Kacheln) | `10` · map · `sw.js` TILES · C | ✅ 16.12.: Kartenreiter wird unter dem Logo-Start aufgebaut, auch wenn zuletzt ein anderer Reiter offen war (`Hauptseiten` › `reiterNachStart`); Stil aus dem Gerätespeicher ohne Netz, einmal je Start im Hintergrund aufgefrischt, Kachelspeicher 200 MB (`Leistung/KartenStil.swift`); Punkte/Wege der Reise in einem Durchlauf berechnet (`ReiseIndex`) |
| Reise ⌄ | oben links | Reise-Menü (2.3) | `24` · kvtrip · G | ✅ `KartenKopf` → `ReiseMenueBlatt` (`Karte/ReiseMenue.swift`); Bild in der Kapsel wie `k2th`: Titelbild bzw. Buchstaben in der Reisefarbe auf Pastell (`ReiseBildKreis`, 16.12.) |
| Tag ⌄ | oben Mitte | Tag wählen (03 › 3.6) | `24` · daypop · G·T | ✅ anders: Glas-Insel (Popover) direkt an der Tageskapsel statt Bereich von unten – Ferdinand 14.12.2026 Vorschlag 1; eigener Baustein `TagWahlMenue` (nach IMG_3468 kein Apple-Menü mehr: das brach zweizeilig um, ohne Tagesfarben): oben Alle Tage · Rückblick · Teilen, abgesetzt die Tage einzeilig mit farbigem Tageskreis, „Sa 12. Dez.“, darunter Heute/Stopps/erledigt, Haken rechts; bei mehreren Zielen Abschnitte „Ziel · n Tage“; Vorschau `karte-tag` |
| Planen \| Unterwegs | oben rechts | Planen = Bearbeiten (Tageslinie mit +, Gesten, Etappen wählbar); Unterwegs = Ansicht (nächster Stopp mit Gehzeit, Navigation je Stopp, Tagesablauf statt Plan). Gespeichert je Reise (`tripMode`). | `18` · tripmode · G·T | ✅ `ModusUmschalter`; 16.12.: abgeschlossene Reisen starten in Unterwegs, Wechsel von Hand gilt bis zur nächsten Reise (Web finEd) ; 16.12. (Ferdinand): **Schieberegler** – Tipp irgendwo auf den Regler wechselt, Wischen links/rechts setzt die Seite |
| Karte ziehen / Pinch / zwei Finger drehen / kippen | Karte | verschieben, zoomen, drehen, 3D kippen (sofern nicht gesperrt, 2.4) | MapLibre · C | ✅ MapLibre |
| Doppeltipp | Karte | hineinzoomen | MapLibre · C | ✅ |
| Kompass | rechts, nur gedreht | Norden oben, flach | `10` · compass · C | ✅ MapLibre-Kompass rechts über den Kartenknöpfen, erscheint gedreht oder gekippt; Tipp = Norden oben und flach (`MapLibreKarte`) |
| Standort | rechts unten | Standort zeigen (Punkt mit Genauigkeit), Karte fährt hin | `10` · locBtn · C | ✅ (Standort/) |
| Kartenebenen | rechts unten | Karten-Menü (2.4) | `20` · layersBtn · G | ✅ `KartenEbenenBlatt` |
| Tavi | unten links | KI-Bereich (08) | `28` · k2ai · C | ✅ `TaviBlatt` |
| Suchen | Kapsel | Suche als Bereich von unten mit Auswahl-Kapsel **Suche · Gemerkt · Plan** (Umschalten wechselt nur den Inhalt, gleiche Höhe; höchste Stufe direkt unter der Auswahl) | `24` · kvsrch/kvsel · T | ✅ `KartenBereich` |
| Gemerkt (Zahl) | Kapsel | Gemerkt (03 › 3.4) im selben Bereich | `24` · kvwish · T | ✅ Zahl = offene gemerkte Orte wie Web `wishes()`; Knopf nur bei eigener Reise, nicht in Welt/Ziel-Ansicht/als Beobachter (16.12., vorher immer mit Zahl aller ungeplanten Orte) |
| Tagebuch/Plan | Kapsel | Plan-Bereich des Tages (03 › 3.3) | `24` · sheetOpen · T | ✅ bei „Alle Tage“ die Übersicht aller Tage (`AlleTageSeite`, 16.12.), Tipp auf einen Tag öffnet dessen Plan |
| + | unten rechts | **Plus-Fächer**: drei runde Knöpfe auf dem Viertelkreis – **Foto aufnehmen** (Fotospot am Standort im Plan von heute), **Foto aus Mediathek** (danach Wahl „Aktueller Standort – im Plan von heute“ oder „Aufnahmeort aus Metadaten“), **Standort setzen**; Karte dahinter unscharf, Tipp daneben/× schließt | `24` · kvFan · `16` camshot/libpick/locset/libcur/libexif · T | ✅ anders: Apple-Menü am Plus (Foto aufnehmen · Aus Mediathek · Standort setzen · Ort suchen), Karte bleibt sichtbar – Ferdinand 14.12.2026 Vorschlag 2; `KartenUnten` in `Karte/KartenTeile.swift` |
| Erneut auf Reiter Karte | Leiste | schließt Ortskarte/Bereiche/Menüs (01 › 1.8) | `22` · tbHome · C | ✅ `KarteSeite.allesSchliessen` (siehe Fehlliste Nr. 9) |
| Ohne Reise | – | „Welt“: Freunde auf der Karte, Reisen anderer, Reisen als Fotokreise; Tipp öffnet Reise | `15` tmWelt · `09j` · C | ✅ Welt-Ansicht mit Sammelkreisen |
| Ganz rausgezoomt (Globus) | – | wie „Welt“, die gewählte Reise bleibt (Kapsel „Welt“), Reinzoomen bringt sie zurück; Tipp auf Reise/Ziel zoomt hinein, Tipp auf Freund zoomt hinein | `10` globeBg/mapspace · `15` tmWorld · C | ✅ 16.12.: ab ~5000 km Kartenbreite (`amGlobus`), Reise-Kreise antippen = auf deren Ziele zoomen, Freunde antippen = hineinzoomen |

## 2.2 Systemrand und Wischen auf der Karte

| Geste | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| Wischen vom linken Rand (22 px) | Seitenwischen zur vorigen Hauptseite (nur am Rand, sonst bewegt man die Karte) | `21b` · SWP_RAND · C | ➖ (TabView, siehe 01) |
| Wischen vom Home-Balken nach oben | System (keine eigene Geste am unteren Rand) | `20` · BEWEGUNG Block 9 Nr. 16 · C | ✅ System |

## 2.3 Reise-Menü (Tipp auf die Reise-Kapsel)

**Aufbau (G):** Bereich unter der Kopfleiste: Kopf mit Titelbild, Name, „Aktuell · 11.–16. Dez.“, × · runde Knöpfe **Planer** · **Einstellungen** · (iPhone: **Erlebt** = Liste der besuchten Orte, 16.12.) · **Reisechat** · **Ankündigen** · Suchfeld · Abschnitt **Wechseln**: **Welt** („Freunde auf der Karte, Reisen anderer“), eigene und beobachtete Reisen (laufende zuerst, Titelbild, Zeitraum), „Alle Reisen · n ›“ · Hauptaktion **Neue Reise** unten volle Breite. Freunde mit gerade geteilter Reise als Zeile (`tmfr`).

| Element | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| Planer | Planer-Seite (04) | `15` · tmHTML · G | ✅ |
| Einstellungen | Reise-Einstellungen (04) | `15` · G | ✅ |
| Reisechat | Reisechat öffnen (nur Mitreisende) | `15` · rcopen · C | ✅ `ReisechatKnopf`; Knöpfe gleich breit wie `.tm-rb` (16.12.); Chat als Seite von rechts mit ‹ (kein ×), Zurück auf das Reise-Menü (`.reisechatSeite`, 16.12.) |
| Ankündigen | Reise ankündigen (06) | `09e` · C | ✅ `AnkuendigenKnopf`, nicht bei abgeschlossener Reise; Beobachter sehen nur **Reise-Details** (Reiseseite, 16.12.) |
| Suche | filtert die Reisen (Abbrechen) | `15` · tmField/tmabb · C | ✅ 16.12.: Treffer in Abschnitten **Reisen · Ziele · Freunde** (Name, Jahr; Ziele auch nach Städten; Freunde nach Name/Stadt), „Abbrechen“, „Nichts gefunden“ |
| Reise antippen | Reise wird aktiv, Karte springt hin, Tag = heute bzw. erster Tag | `18` · trip · G | ✅ |
| Welt | Welt-Ansicht | `15` · tmwelt · C | ✅ |
| Welt-Kopf / Als Nächstes / Wechseln | Welt: „n Reisen · m Ziele · k Freunde unterwegs“, Karte **Als Nächstes** (laufende eigene, sonst nächste Reise; „Läuft · Tag n von N“ bzw. „In n Tagen · p von N Tagen geplant“, Öffnen), **Weitere Reisen** (3); mit Reise: **Wechseln** = Welt + 3 offene Reisen, Haken an der gewählten | `15` · tmHero/tmNext · C | ✅ 16.12. (Kern `ReiseMenue`) |
| Alle Reisen | „Alle Reisen · n ›“ öffnet zweite Seite im selben Bereich: Aktuell und geplant · Beobachtet · je Jahr mit Anzahl; ‹ oder Wischen nach rechts zurück | `15` · tmall/tmPage · C | ✅ 16.12. |
| Ziele | zwei Spalten „Ziele · gemerkte Orte je Stadt“, Tipp zeigt das Ziel auf der Karte | `15` · tmZieleHTML/scopeset · C | ✅ 16.12. |
| Freunde unterwegs | Reihe seitlich wischbar (Profilbild, Name, Stadt); Tipp = Karte fliegt zum Standort | `15` · tmfr · C | ✅ 16.12. Freunde mit geteiltem Standort (blauer Ring) und Besitzer laufender beobachteter Reisen (Reisebild klein am Profilbild, darunter Reisename); Tipp = Standort, sonst diese Reise (Kern `ReiseMenue.freundeUnterwegs`) |
| Neue Reise | Reise anlegen (04) | `18` · C | ✅ |
| × / Tipp daneben / Wegwischen | schließt | `15`/WEG · G | ✅ |

## 2.4 Karten-Menü „Karte“ (Kartenebenen)

**Aufbau (G, Bild):** Bereich von unten, Titel „Karte“, ×. Oben Insel mit runden Knöpfen: **3D-Ansicht** (mit kleinem Schloss: gesperrt = blass, Schloss blau), **Tagesroute** (nur mit Tag), **Privatsphäre** (nur wenn Standort mit Mitreisenden geteilt wird), **Freunde** (Schalter + ⌄). Darunter „Auf der Karte“ als runde Schalter (blau = an): **ÖPNV** (⌄, „1 von 4“), **Gemerkt** (⌄), **Besucht & Fotospots**, **Alle Orte der Reise**, **Cafés, Lokale & Sehenswertes** (⌄ wenn an), **Bezirke**. Darunter **Bezirk hervorheben** (Auswahl „Bezirk wählen …“, gewählte als Kapseln mit ×, „Alle aufheben“). „Kartenart Karte/Satellit“ ist ausgeblendet (Ferdinand 07.12., `SATAUS`).

| Element | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| 3D-Ansicht | Karte kippen an/aus | `20` · k23d · G | ✅ Symbol gefaltete Karte wie Web, obere Knöpfe gleich breit (16.12.) |
| Schloss an 3D | 3D sperren (Kippen mit Fingern aus) | `20` · k23dlock · C | ✅ kleines Schloss am 3D-Knopf (blau = gesperrt), `MLNMapView.allowsTilting` aus (`KartenEbenenBlatt.schloss`) |
| Tagesroute | alle Stopps des Tages ins Bild | `20` · k2fit · C | ✅ |
| Privatsphäre | Standort kurz verbergen (Geist) | `20` · k2ghost · C | ✅ `Karte/KartenTeile.swift` (Schalter „Privatsphäre“, Symbol eye.slash, nur angemeldet; Meldung unten wie Web) |
| Freunde + ⌄ | Standort mit Freunden ein/aus; ⌄ öffnet Bereich Freunde (08) | `23` · frlToolBtn · C | ✅ `FreundeWerkzeug` |
| ÖPNV ⌄ | zweiter Bereich über dem Menü: Verkehrsmittel (U-Bahn, Bus, Bahn, Fähre …) und Linien einzeln (Alle/Keine, Linien-Pfeil = zweite Seite) | `12` · k2lsub/lsub/lbus/dln · C | ⚠️ ⌄ öffnet wie Web einen zweiten Bereich von unten „ÖPNV“ (`KartenFilterBlatt`, 16.12. statt Apple-Menü): Insel „Verkehrsmittel“ mit Alle · Keine und Kapseln U-Bahn/S-Bahn/Stadtbahn/Tram/Bahn/Fähre/Seilbahn (aus = blass), Zeile „Linien im Bild · n von m ›“ = zweite Seite mit Linien-Kapseln in Linienfarbe (gerade gezeichnete und ausgeschaltete, Schlüssel m:k wie Web DOFF), Schalter Leihrad. Knopf zeigt „n von m“, wenn nur ein Teil der Verkehrsmittel an ist (16.12.) ; seit 16.12. (Ferdinand) Verkehrsmittel als Zeilen mit **Schalter Ein/Aus** und Linienfarbe statt Kapseln |
| Gemerkt ⌄ | Kategorien der gemerkten Orte auf der Karte (Alle/Keine, „wirkt auch auf Gemerkt“) | `14` · lwcat/lwnone · C | ✅ ⌄ öffnet Bereich von unten „Gemerkt“ (`KartenFilterBlatt`, 16.12.): Kategorien als Kapseln mit Anzahl der offenen gemerkten Orte, Alle · Keine; blendet gemerkte Orte auf der Karte aus (`karte.gemerktAus`); wirkt noch nicht auf die Liste Gemerkt (Hinweis deshalb weggelassen) ⌄ an Gemerkt und Cafés nur bei eingeschalteter Ebene, ÖPNV immer (Web k2LayKbs, 16.12.) ; seit 16.12. (Ferdinand) Zeilen mit Symbol und **Schalter Ein/Aus** statt Kapseln |
| Cafés … ⌄ | Kategorien der Orte-Ebene (Alle/Keine) | `14` · poicat/poiall · C | ✅ ⌄ öffnet Bereich von unten „Cafés, Lokale & Sehenswertes“ (`KartenFilterBlatt`, 16.12.): Gruppen der Orte-Ebene als Kapseln, Alle · Keine, Filter direkt in der Kartenebene (`OrteEbene.filter`) ; seit 16.12. (Ferdinand) Zeilen mit Symbol und **Schalter Ein/Aus** statt Kapseln |
| Besucht & Fotospots / Alle Orte / Bezirke | Ebene an/aus | `20` · k2lk · C | ✅ Besucht & Fotospots, Alle Orte; Bezirke ✅ `Karte/BezirkeEbene.swift` + Kern `Bezirke.swift` (Overpass wie nbFetch, Ziel nahe Kartenmitte, Gerätespeicher 60 Tage, gestrichelte Grenzen unter den Namen; öffentliches Overpass nur Testphase) |
| Bezirk hervorheben | Bezirke wählen, hervorheben, einzeln × | `12` · nbrem/nbclear · C | ✅ `KartenTeile.swift` KartenEbenenBlatt.bezirkHervorheben (Apple-Menü statt Auswahlfeld, Kapseln mit ×, „Alle aufheben“ ab zwei; Füllung + Rand violett, auch bei ausgeschalteten Grenzen) |
| (iPhone) Liste „Besucht“ | – (Web: eigener Reiter Besucht in der Leiste) | – | ➖ seit 16.12. nicht mehr im Kartenmenü, sondern als runder Knopf **„Erlebt“** im Reise-Menü (Ferdinand 16.12.) |

## 2.5 Kartenpunkte antippen

| Punkt | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| Stopp / gemerkter Ort / Fotospot | wählt den Ort, **Ortskarte** (2.7) | `13` · select · G | ✅ `OrtBlatt` |
| Name neben dem Stopp | nah herangezoomt alle Stopps beschriftet (ohne Überlappung), der gewählte immer | `13` · mkLbl · G | ✅ 16.12. Ebenen `yv-stopp-name`/`yv-punkt-name` (auch Gemerkt und Orte anderer Tage) ab Zoom 15, gewählter immer (Vorrang beim Platzieren) |
| Hotel | Unterkunft-Karte | `13` · C | ✅ 16.12. Unterkünfte der Reise als dunkles Quadrat mit Bett (`Karte/UnterkunftMarke`, wie mkiHotel; nicht zum Tag gehörende blasser), Unterkunft im Tag ist kein nummerierter Stopp mehr; Tipp öffnet die Ortskarte der Unterkunft |
| Ort der Orte-Ebene (Café …) | Ortskarte „Ort der Karte“ mit **Merken**, **Zur Planung**, Route, Fotos, Mehr, Unterkunft | `14` · poiCard · C | ⚠️ `Karte/OrtTrefferBlatt` (14.12., auch für Suchtreffer): Kopf Kategorie · Adresse, **Zur Planung** (mit Tag; öffnet wie Web `planAsk` „„Name“ einplanen“ mit Tag-Kapseln, Ans Ende, Dazwischen, Als Alternative – `EinplanenBlatt`, Ort wird erst bei der Wahl angelegt, 16.12.), **Merken** (nah: Gemerkt der Reise, weit/ohne Reise: Ziele, 60 km wie Web), **Route** (Apple Karten), **Mehr** (Fürs nächste Mal merken, In Google Maps öffnen); schon vorhanden → Hinweis. Bei Hotels (Kategorie hotel) Hauptknopf **Unterkunft** (Nächte-Wahl wie Planer, 14.12.). 16.12.: über den Knöpfen wie Web die Insel **Freunde/Öffentlich** (`OrtEmpfehlungenInsel`) und Öffnungszeiten/Webseite/Telefon (`OrtInfosInsel`), darunter **ÖPNV · Station · Entfernung** mit Linien in ihrer Farbe und **Hinlaufen** (nächste gezeichnete Station bis 800 m, nicht für Beobachter, `LinienkarteEbene.naechste`); Höhe des Bereichs nach Inhalt. 16.12.: Kapsel **„Gemerkt in „Ziel““** (Web zgem/zFind), Tipp zeigt das Ziel auf der Karte (Web öffnet die Ziele-Seite). Fehlt: Abfahrten (Web nur NYC), Busse, Fotos (Web nur bei Empfehlungen von Freunden) |
| Haltestelle | Abfahrten, Linien, „Hinlaufen“ (Navigation zur Station) | `14` · stationLine/depopen/navsub · C | ⚠️ `Karte/HaltestelleBlatt` (14.12.): Stationen der Linienkarte als weiße Punkte mit Rand in Verkehrsmittelfarbe (ab Zoom 11, Name ab 14, Tram-Halte ab 14), Tipp = Blatt mit Name, Art, Linien an der Stelle, **Hinlaufen** (eigene Navigation zu Fuß, `NavigationModell.vorschau`). Fehlt: Abfahrten (Web nur New York), Bus-Haltestellen (Stadtpakete) |
| Leihrad-Station | Räder/Plätze live, Aktualisieren | `15` · cbCard · C | ⚠️ `Karte/LeihradEbene` + Kern `Leihrad.swift` (14.12.): Schalter „Leihrad“ im ÖPNV ⌄ (aus wie Web), System am Ziel aus dem GBFS-Katalog (Apple-Geocoder statt Photon, eine Woche gemerkt), blaue Punkte (grau ohne Räder) mit Zahl ab Zoom 15, Live-Stand jede Minute; Tipp = Blatt mit Rädern (davon E-Bikes), freien Plätzen, außer Betrieb, Stand/Daten, **Hinlaufen**, So geht’s, Aktualisieren. Rad-Etappen über Stationen ✅ 16.12. (`LeihradEtappe` in Etappe und Tagesplan, 03). Frei abgestellte Räder ✅ 16.12. (GBFS free_bike_status/vehicle_status, nur Fahrrad-Typen, kleine Punkte ohne Zahl, Tipp = Blatt „frei abgestellt“, zählen zum Holen, nicht zum Abgeben; Kern `Leihrad.freieRaeder`). Fehlt: OSM-Stationen ohne Live-Stand |
| Flug (Linie) | Flug-Pop-up „Im Tagesplan zeigen“ | `13` · flday · C | ✅ Flüge als gestrichelter Großkreisbogen mit Flugzeug (am Tag bzw. alle bei „Alle Tage“); Tipp aufs Flugzeug = Blatt mit Strecke, Zeiten, Nummer, **Im Tagesplan zeigen** (`Karte/FlugAufKarte` FlugKartenBlatt); Tipp auf den Bogen selbst öffnet dasselbe Blatt (14.12.) |
| Freund | Freund-Karte (08) | `23` · C | ✅ |
| Tipp auf leere Karte | schließt Ortskarte/Menüs | `10` · C | ✅ |

## 2.6 Halten auf der Karte

| Geste | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| **Eigenen Ort / Fotospot / Stopp 300 ms halten** | Leuchtring, Vibration, Punkt hebt sich (**Verschieben**): Meldung „Verschieben: an die neue Stelle ziehen“, Loslassen = neue Lage, Meldung „„Name“ verschoben“ mit **Rückgängig**. Zieht man auf die **Tageslinie**: einplanen/umsortieren/anderer Tag (03 › 3.1). Nur eigene Orte (nicht gesuchte). | `10` · mvStart (kv 300 ms, sonst 420 ms) · `24` kvDropAt · T | ⚠️ `Karte/MapLibreKarte` (Halten 0,3 s, Vibration, Punkt schwebt über dem Finger, Karte steht still) + Kern `ReiseAenderung.ortVerschieben` (Ort und weitere Besuche `of`), Meldung „„Name“ verschoben“ mit **Rückgängig** (`Gestaltung/UntenMeldung`). Auf die **Tageslinie** gezogen = einplanen/umsortieren (03 › 3.1, `KarteSeite.inLinie`) |
| Wegpunkt halten und ziehen | Wegpunkt der Etappe verschieben | `10` · C | ✅ 16.12. Wegpunkt-Marke halten (MapLibre ziehbar), Finger folgt, Loslassen speichert die neue Lage (Reihenfolge bleibt) |
| **Leere Karte 750 ms halten** | Nadel + Bereich **„Markierter Punkt“** (Adresse per Photon, offline Hinweis): **Zum Tagesplan … hinzufügen** · **Als Wegpunkt für die Gehroute** (wenn Etappen) · **Merken** · **Als Fotospot – Fotos hinzufügen** · **Als Hotel übernehmen**; ohne Reise nur **Für später merken**; Beobachter: „Als Beobachter kannst du nichts übernehmen.“; abgeschlossen: „Zum Übernehmen erst „Reise bearbeiten“ wählen.“ × schließt, Nadel verschwindet | `10` · lpFire/lpRender/planpick/lpvia/lpwish/lpphoto/lphotel/lpmerk · C | ⚠️ `Karte/MarkierterPunkt` (Aufbau wie Web seit 16.12.: Adresse, darunter Knöpfe in voller Breite, „Zum Tagesplan Mi 16.12. hinzufügen“ blau, Rest grau; Halten 0,75 s, Vibration, rote Nadel, Adresse per Apple-Geocoder): Zum Tagesplan Tag n · Merken (sofort als eigener Ort, ohne Formular) · Als Fotospot (Fotos an diese Stelle) · Als Hotel (Unterkunft-Formular des Planers); Beobachter-Hinweis; in der Ansicht (Unterwegs, Web finRO) Hinweis „Zum Übernehmen erst oben auf den Stift (Planen) tippen“ (16.12.). „Für später merken“ (in die Ziele, ohne Reise als einzige Aktion, 14.12.). „Als Wegpunkt für die Gehroute“ (Etappe mit kleinstem Umweg, Kern `besteEtappe`, 16.12.). Ohne Netz Titel „Offline – Adresse folgt mit Internet“ (16.12.). Offline-Hinweis zu Fotos (Web `lpoff`) fehlt bewusst: die App hält Fotos ohne Netz nicht zum späteren Hochladen fest, der Satz wäre falsch |

## 2.7 Ortskarte (Bereich von unten) und Ort-Details

**Herkunft:** Kartenpunkt, Stopp-Zeile, Suchtreffer, Gemerkt-Zeile.
**Aufbau (Stufe Mittel, `renderCardIn`):** Kopf: Kategorie-Kreis, Name, leise Zeile „Tag · Reise“, × · runde Knöpfe **Abhaken** · **Bewerten** · **Route** · **Mehr** (bzw. **Einplanen/Zur Planung**, **Unterkunft**, **Zwischenstopp**) · Fotos als Hochformat-Stapel mit Zahl links (Tipp = alle Fotos zum Wischen, Kachel „Foto hinzufügen“) · eine helle Insel mit Adresse/Notiz, Öffnungszeiten, Freunde/Öffentlich (Bewertungen), ÖPNV in der Nähe · „Details“ (Zahl Fotos+Kommentare).
**Stufe Groß (`15d`):** weiter hochziehen → wächst fingergeführt in die **Ort-Details** (`#jPop`): Uhrzeit, Bewertung (7 Stufen + Highlight/Overrated), Notiz, Sichtbarkeit (Privat · Reise · Freunde · Alle), Fotos-Raster, Kommentare wie Instagram.

| Element / Geste | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| Hochziehen Mittel → Groß (fingergeführt, rastet ein) und zurück | wie Apple Karten, gemeinsame Teile gleiten | `15d` · OG · C | ✅ Sheet-Stufen `OrtBlatt` (Details in hoher Stufe) |
| **Seitlich wischen** | links = nächster, rechts = voriger Stopp des Tages, ohne Nachbarn Gummiband | `26`/`14` · T („Ortskarte seitlich wischen“) | ✅ `Karte/OrtSeiten` (Seitenansicht wie in Fotos über die Stopps des Tages mit Lage, Karte wählt den Stopp und schiebt hin, Zoom bleibt; am Rand federt es) |
| Nach unten wegwischen / × | schließt, Karte/Plan wie vorher (`shRetSave`) | WEG · T | ✅ 16.12. Tavi · (Stift) · × rechts in der Titelzeile wie Web, keine eigene Leiste darüber (`OrtInhalt.kopfKnoepfe`) |
| Kompakt (klein einrasten) | aus Mittel nach unten ziehen rastet erst klein ein (Kopf, Tag/Reise, Knopfleiste), weiter ziehen schließt | `15c` cardMini · C | ⚠️ 16.12. dritte Raststufe 190 pt unter Mittel (`.bereich(klein:)`, öffnet weiter halbhoch); am Gerät prüfen, ob Kopf und Knöpfe in 190 pt passen |
| Abhaken | erledigt an/aus | `18` · done · C | ✅ prüfen |
| Bewerten | Menü Bewertung + Highlight/Overrated (je Person) | `16` · openRatePick/rate · C | ✅ |
| Freunde / Öffentlich (Insel) | „Freunde: keine“ bzw. „n · beste Bewertung“, „Öffentlich: bald“ bzw. „n Empfehlungen“ (Empfehlungen ≤ 40 m oder ≤ 150 m mit gleichem Namensanfang); Tipp = Bewertungen | `09` · rvChips/rvopen · C | ✅ 14.12. `OrtEmpfehlungenInsel` (Kern `OrtEmpfehlungen`), Tipp = Bereich Bewertungen; Mitreisenden-Bewertungen dort nicht mitgezählt; „keine“/„bald“ in normaler Textfarbe wie Web (16.12.) |
| Route | Navigations-Vorschau (2.10) | `18` · go · C | ✅ eigene Vorschau (2.10), auch Ortskarte der Orte-Ebene/Suche, Haltestelle und Leihrad „Hinlaufen“ |
| Einplanen / Zur Planung | Einplanen-Bereich (03 › 3.8) | `18` · planpick/revisit · C | ✅ Tag wählen |
| Fotos / Foto hinzufügen | Galerie / hinzufügen | `14` · cphopen/cphpick · C | ✅ |
| ÖPNV in der Nähe (Zeile) | nächste Station · Entfernung, Linien, „Hinlaufen“ | `14` · stationLine · C | ✅ 16.12. Ortskarte der Karte (Stopps und Suchtreffer): `StationZeile` unter Foto/Angaben, nächste gezeichnete Station ≤ 800 m (nicht als Beobachter) |
| Gemerkte im Bezirk zeigen | | `14` · nbshow/nbtoggle · C | ✅ `Karte/BezirkeEbene` BezirkBlatt (14.12.): Bezirk antippen (bei eingeschalteten Grenzen) = Blatt mit Name, Stadt, „n Orte gemerkt, davon m offen“, Kategorien; **Gemerkte hier zeigen** (Ausschnitt auf den Bezirk, Gemerkt an, Gemerkt-Bereich öffnet „Offen“ nach diesem Bezirk gefiltert wie Web nbshow, 16.12.), **Hervorheben/Hervorhebung aufheben** |
| Mehr → Menü **Planen:** Danach ins Hotel · Zum Tagesplan · Nochmal besuchen · Tag n öffnen · Nur als Wegpunkt · Zurück zu Gemerkt / Diesen Besuch entfernen · Zurückstellen / Wieder zu Gemerkt · **Zuordnen:** Am Tag gruppieren · Als Alternative für … · Gruppe(n) · Als Hotel übernehmen · Als Unterkunft vormerken · Fürs nächste Mal merken · **Teilen:** Im Chat schicken · Als privat markieren (Hotel) · **Infos:** Location (Event) · Webseite/Telefon (Ortsdaten) · In Google Maps öffnen · **Löschen** (rot, mit Rückfrage) | `14` · openCardMore · C | ⚠️ iPhone (`Planer/OrtBlatt.swift`): Tag wählen, Zurück zu Gemerkt, Fürs nächste Mal merken, **Teilen › Im Chat schicken** (16.12. aus der Leiste oben links ins Menü wie Web); 14.12.: Am Tag gruppieren, Danach ins Hotel, Nochmal besuchen (Tag wählen), Zurückstellen/Wieder zu Gemerkt, Als Alternative für … (Platzhalter an/aus), Löschen (rot, Rückfrage; Kern `.nochmalBesuchen`/`.hotelDanach`); Als Hotel übernehmen (Unterkunft-Bereich mit Quell-Ort), Als Unterkunft vormerken/Keine Unterkunft (Kern `.unterkunftVormerken` wie stayMark, `kannUnterkunft` wie canStay); **Gruppe(n) / Zu Gruppe hinzufügen** ✅ 16.12. (Untermenü: Gruppen an/ab mit Haken, Keine Gruppe, „Neue Gruppe …“ = Anlegen & zuordnen; Kern `.ortGruppe`, Besuche zählen für ihren Ort); „Nur als Wegpunkt“ ✅ 16.12. (wie Web stopToVia: Unterort oder leerer Ort ohne Notiz/Fotos/eigene Bewertung/Kommentare wird gelöscht, sonst bleibt er gemerkt; Kommentare per Abfrage geprüft, im Zweifel bleibt er – Ferdinand 16.12.) |
| Ort-Details: Uhrzeit, Name ändern (eigene Orte), Notiz, Sichtbarkeit je Notiz/Foto | `16` · renderJPop/time/rename/vis/itemvispick · C | ✅ `OrtBearbeiten`: Uhrzeit, Umbenennen (nur eigene, `kannUmbenennen`), Notiz; 16.12. Sichtbarkeit der Notiz als Kapsel „Reise ⌄“ neben „Notiz“ (Privat · Reise · Freunde, nie höher als der Ort, privater Ort = „privat“; `Karte/InhaltSichtbarkeit.swift`, Kern `Sichtbarkeit.inhaltSetzen`); je Foto ⚠️ (Baustein bereit, Foto-Vollbild hängt ihn noch nicht ein) |
| Kommentare (Herz, Antworten, Melden, Löschen, Emoji, „Auch für Freunde“) | `16` · cm* · T | ✅ `Fotos/FotoKommentare` / `Chat/OrtKommentare` (Herz, Antworten zugeklappt, Melden/Löschen, „Auch für Freunde“ bei veröffentlichtem Ort) |
| Ansicht/Beobachter | Stift neben × startet Bearbeiten (eigene Reise), Beobachter nur kommentieren | `17` · edPen · C | ✅ 16.12. Karte „Unterwegs“ = Ansicht: Ortskarte nur zum Lesen (keine Bewertung/Uhrzeit/Notiz/Mehr-Planen), Stift links neben dem × schaltet aufs Planen, Ortskarte bleibt offen (Umgebungswert `ansichtStift`) |

## 2.8 Etappen-Menü (Bereich von unten)

**Herkunft:** Verkehrsmittel-Knopf einer Etappe (Plan-Bereich), Etappe im kompakten Plan (Unterwegs).
**Aufbau:** Titel „Unterwegs → Ziel“, ×, Umschalter **Auto · Zu Fuß · ÖPNV · Rad** (+ Fähre) mit Dauer, Start „Ab vorigem Stopp / Mein Standort“ (`lmfrom/lmnone`), **Routenoptionen** als zweite Seite (Zeit Abfahrt/Ankunft `loptt`, bevorzugte Verkehrsmittel `loptp`, Auto-Optionen `loptav`, Zurücksetzen, ✓ Übernehmen).

| Element | Web | iPhone |
| --- | --- | --- |
| Verkehrsmittel wählen (speichert) | `15` · openLegModes/lmode · T | ✅ `EtappenMenue` (speichert, sobald Schreiben frei) |
| Start ab Standort/vorigem Stopp | `15` · lmfrom · C | ✅ `EtappenMenue` (16.12.): Umschalter vorigem Stopp / Mein Standort, Untertitel „Mein Standort → Ziel“, Dauer ab eigenem Standort, „Standort wird bestimmt …“/„nicht freigegeben“; Erlaubnis erst beim Antippen; ÖPNV-Verbindungen ab dem Standort mit Abfahrt jetzt (16.12.); Wahl bleibt gemerkt wie Web `rp-lmfrom` (AppStorage `rp-lmfrom-ich`, Ferdinand 16.12.: nach dem Abhaken ab erledigtem Ort oder Standort) |
| Routenoptionen (Zeit, Verkehrsmittel, Auto) | `11` · lopt* · T | ✅ 16.12.: Zeile „Routenoptionen“ bei Auto/ÖPNV, zweite Seite mit ‹ und ✓ (Zeit-Segment + Uhrzeit, Bevorzugen Bus/U-Bahn/Fähre, Auto Meiden, Zurücksetzen); schreibt `legOpt` wie `loptSave` (Fußweg mit Vorliebe → ÖPNV, `legAlt` fällt weg); Verbindungen nutzen Abfahrt/Ankunft (arriveBy) und ordnen bevorzugte Arten vor, Auto meidet Maut/Autobahn (Valhalla use_tolls/use_highways, OSRM exclude) |
| Linie festlegen („bestimmte Linie für diese Fahrt“) | `11` · lnmenu/lnpick/lnset · C | ❌ bewusst (16.12., Frage in apple/OFFENE-FRAGEN.md): `legLine` beruht auf dem Liniennetz der Web-App, Transitous-Verbindungen passen nicht dazu; Verbindung wählen geht im Bereich „Verbindungen“ |
| Wegpunkte bearbeiten/löschen/zuordnen | `10` · viaedit/viadel/viaclear/viamovepick · C | ✅ Wegpunkt antippen → Menü „Wegpunkt“ (löschen, alle löschen, bearbeiten); Wählmodus mit Kapsel „Fußweg lenken · A → B“ + Fertig, Tipp setzt an günstigster Stelle, Tipp auf Punkt entfernt (`Karte/Wegpunkte.swift`, 16.12.). „Andere Strecke zuordnen“ ❌ |
| Hauptaktion „In Karten öffnen“ | – (keine Hauptaktion) | ✅ entfernt 16.12. wie Web; andere App nur noch über die Navigations-Vorschau (2.10) |

## 2.9 ÖPNV (Transitous) in Etappe und Karte

Wegbeschreibung mit Umstiegen: Abfahrt/Ankunft je Abschnitt, Linienfarbe, Gleis, Zwischenhalte (aufklappbar), Fußwege, Alternativen „Verbindung“ (bis 3), Linie antippen = ganze Strecke auf der Karte, „Route“ je Teilschritt (Navigation). Linienkarte als Ebene (Linien je Ziel aus OSM, Stadtpakete).

| Element | Web | iPhone |
| --- | --- | --- |
| Verbindungen laden und mit Umstiegen zeigen | `11`/`14` · legRoute/transitSteps · T | ✅ `Verbindungen.swift` |
| Alternativen wählen | `18` · legalt · T | ⚠️ 16.12.: Verbindung antippen wählt sie und zeigt sie auf der Karte, wird aber nicht als `legAlt` gespeichert (Nummer gehört zur Web-Liste, Frage in apple/OFFENE-FRAGEN.md) |
| Linie auf der Karte (ganze Strecke) | `11` · lnmenu · C | ✅ 16.12. Linie in der aufgeklappten Verbindung antippen → Menü „Fahrt … zeigen“ (vom Einstieg bis zum Ausstieg, wie Web bei Transitous-Fahrten): Karte zeigt die Fahrt in Linienfarbe mit allen Halten (Einstieg/Ausstieg groß, bis 14 Halte alle beschriftet), Banner oben „A → B · Fahrt · n Stationen“ mit ×, Bereich geht auf klein (`Karte/FahrtZeigen.swift`) |
| Teilschritt navigieren | `11` · rtgo → Vorschau · T | ✅ 16.12. Knopf „Route“ rechts an jedem Schritt der aufgeklappten Verbindung im Etappen-Bereich: Fußweg → Vorschau zu Fuß bis zur Station/zum Ziel, Fahrt → Vorschau mit ÖPNV bis zum Ausstieg (`Karte/Verbindungen.swift`) |
| Hinweis Quelle „Fahrplan: Transitous“ | – | ✅ |

## 2.10 Navigation in der App (alle 7 Stufen live, siehe Memory „navigation-neu“)

**Herkunft:** Route an Stopp/Ortskarte, kvnav, Hinlaufen zur Station.
**Vorschau mit Los** (Bereich von unten): Umschalter **Zu Fuß · ÖPNV · Rad · Auto** mit Dauer (`navpvm`), bis zu **3 Wege** (`navpva`, „Min. · km · Ankunft“), **Wegoptionen** als Kapseln (zu Fuß: Treppen meiden, weniger Steigung; Rad: ruhige Straßen, weniger Steigung; `navpvo`), **Los** (`navlos`), „In anderer App navigieren“ (Apple Karten/Google Maps, `goext/gogo`), Start „Mein Standort“ (`gofrom`).
**Unterwegs:** Hinweis oben (nächster Schritt groß), Bereich unten in Glas-Kapsel (Restzeit, Ankunft), Karte dreht in Fahrtrichtung (Kompass-Knopf = Norden oben), geneigt (2D-Knopf), Pfeil im blauen Kreis, geglätteter Standort, **Schritte** (Liste), **Ansagen** Stumm/Hinweiston/Ansagen (Standard Fuß/Rad/ÖPNV stumm, Auto an), **Ankunft teilen** (Liste mit Suche, auswählen, „Mit n teilen“; Nachricht aktualisiert die Zeit), **Gemerktes am Weg** (Tipp = Umweg in Min., als Zwischenstopp, max. 6), **Ruhe-Anzeige** nach 30 s, **Beenden** (Bereich: Weiter | Beenden nebeneinander).
**Am Ziel:** Abhaken + „Weiter zu <nächster Stopp>“ mit Dauer.

| Funktion | Web | iPhone |
| --- | --- | --- |
| Vorschau mit Los, Wege, Wegoptionen (Valhalla, OSRM-Rückfall) | `15` · navPreview · T | ⚠️ `Navigation/NavigationVorschau` + `NavigationModell` (14.12., Ferdinand: alles selbst): Bereich von unten, Umschalter Zu Fuß · Rad · Auto mit Dauer, bis 3 Wege (Min. · km · Ankunft), Wegoptionen (Treppen meiden, Weniger Steigung, Ruhige Straßen), **Los**, „In Apple Karten öffnen“; Valhalla FOSSGIS mit OSRM-Rückfall wie Web (Kern `Navigation.swift`), gewählter Weg blau, andere grau. Auto meidet Mautstraßen/Autobahnen nach den Routenoptionen der Etappe zum Ziel (16.12., wie carAvoid). **ÖPNV** (14.12.) als erste Kachel: Verbindungen von Transitous mit Umstiegen, Tipp wählt und zeigt sie farbig auf der Karte, **Los** führt entlang der Verbindung (Zu Fuß zu …, Einsteigen Linie/Richtung/Gleis, Aussteigen an …, Kern `Navigation.ausVerbindung`). Fähre: im Web eigene Kachel aus dem New-Yorker Fährplan; im iPhone stecken Fähren in den ÖPNV-Verbindungen von Transitous (Linie „Fähre“, eigene Farbe) – ➖ keine eigene Kachel. Start ist wie im Web (navPreview) immer der eigene Standort. Apple-Wege (MKDirections) dürfen laut Apple-Lizenz nicht auf MapLibre |
| Unterwegs-Führung, Fahrtrichtung, Glättung, Schritte | `15` · navRender/NAVSM · T | ⚠️ `Navigation/NavigationFuehrung` (14.12.): oben nächster Schritt (Pfeil, Entfernung, Text), unten Glas-Kapsel Restzeit · Ankunft · Strecke, Norden/Fahrtrichtung, **Schritte**-Liste, Karte folgt geneigt in Fahrtrichtung, eigener Standort als Pfeil, Neuberechnung nach 8 s > 50 m abseits, Bildschirm bleibt an, Glättung: Pfeil und Karte auf den Weg gezogen (≤ 25 m, Kern `Navigation.aufWeg`) |
| Ansagen 3 Stufen | `15` · navSnd · T | ✅ `NavigationModell.tonWeiter` (14.12.): Knopf in der Kapsel Stumm → Hinweiston → Ansagen, je Gruppe Auto/sonst gemerkt (`rp-navsnd`, Standard Auto an), Vorankündigung 80/150/300 m und „Jetzt“, Ankunft; Sprache Apple (AVSpeech de-DE), andere Töne werden leiser; nur bei offener App |
| Ankunft teilen | `15` · NAVSHP · T | ✅ `Navigation/AnkunftTeilen` (14.12.): Knopf in der Kapsel → Bereich mit Suche, Chats (zuletzt aktiv zuerst) mit Kreis zum Auswählen, Knopf unten „Mit n teilen“ / „Teilen beenden“ / „Fertig“; Nachricht `eta` im Chat, Zeit nachgeführt (≥ 2 Min., höchstens jede Minute), Ankunft = „Angekommen“, Beenden = „beendet“. Nur Ziel und Ankunftszeit, kein Standort |
| Gemerktes am Weg | `15` · navNear · T | ✅ (14.12.) gemerkte Orte der Reise nah am Weg (zu Fuß 250 m, Rad 400 m, Auto 800 m, höchstens 6) als kleine Lesezeichen; Tipp = Rückfrage mit Umweg in Min. → **Als Zwischenstopp** (Weg neu über den Ort, Kern `Navigation.amWeg`) |
| Ruhe-Anzeige | `15` · NAVREST · T | ✅ (14.12.) nach 30 s ohne Berührung (nicht nah an der nächsten Stelle, kein Bereich offen): dunkle Anzeige mit großem Pfeil, Entfernung, Schritt, Restzeit · Ankunft; Tippen weckt auf |
| Beenden mit Rückfrage, Weiter zum nächsten Stopp | `15` · navEndAsk/navnext · T | ⚠️ Beenden mit Rückfrage (Weiter · Beenden), am Ziel **Abhaken** (Ort der Reise), Fertig und **Weiter zu <nächster offener Stopp des Tages>** (hakt ab, öffnet die Vorschau zum nächsten) |
| In anderer App navigieren | `14` · goext · C | ✅ „In Apple Karten öffnen“ in der Vorschau |

---

## Fehlliste iPhone (Karte/ÖPNV) → Haupt-Thread

1. ~~**Halten auf eigenem Ort/Stopp = verschieben** (mit Rückgängig) und **in die Tageslinie ziehen**~~ gebaut
2. ~~Halten auf leerer Karte = „Markierter Punkt“~~ gebaut (`Karte/MarkierterPunkt`); „Für später merken“ gebaut (14.12.); „Als Wegpunkt für die Gehroute“ gebaut (16.12.) – ✅
3. **Eigene Navigation** – ENTSCHIEDEN 14.12.2026 (Ferdinand): alles selbst wie Web. Gebaut: Vorschau mit Los, Wege, Wegoptionen, Führung, Schritte, Beenden, Abhaken am Ziel – ⚠️; offen: Fähre
4. ~~Ortskarte: **seitlich wischen** zum nächsten/vorigen Stopp~~ gebaut (`Karte/OrtSeiten`)
5. Ortskarte „Mehr“-Menü vollständig (Danach ins Hotel, Nochmal besuchen, Nur als Wegpunkt, Zurückstellen, Gruppen, Alternative, Unterkunft, Webseite/Telefon, Löschen) – ⚠️
6. Karten-Menü: ~~Filter ⌄ für ÖPNV-Verkehrsmittel, Gemerkt-Kategorien, Cafés-Kategorien~~ gebaut; 3D-Schloss gebaut (14.12.); ÖPNV-Linien einzeln gebaut (14.12.); Bezirke und Bezirk hervorheben gebaut (14.12.) – ✅
7. Etappen-Menü: Linie festlegen – ❌ (Routenoptionen und Wegpunkte ✅ 16.12.)
8. Kartenpunkte: ~~Haltestelle Linien + Hinlaufen~~ (gebaut 14.12., Abfahrten nur NYC offen), ~~Leihrad-Station~~ (gebaut 14.12., ohne frei abgestellte Räder), ~~Flug-Pop-up~~ (gebaut 14.12., `Karte/FlugAufKarte`), Ort der Orte-Ebene (Grundkarte gebaut 14.12., `Karte/OrtTrefferBlatt`; offen Bewertungen/Fotos) – ⚠️/❌
9. ~~Erneut auf Reiter Karte schließt alles~~ gebaut (`KarteSeite.allesSchliessen`)
10. ~~Kompass: rechts über den Kartenknöpfen, Tipp = Norden und flach~~ ✅ 14.12. (`MapLibreKarte` kompass), erscheint gedreht oder gekippt
