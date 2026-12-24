# 07 Entdecken, Suche, Besucht, Ziele, Fotos, Kommentare, Veröffentlichen

Maßstab Telefon hoch. Legende und Pflicht: [../FUNKTIONEN.md](../FUNKTIONEN.md). Stand Code: main 13.12.2026.

---

## 7.1 Entdecken (Leiste › Entdecken)

**Aufbau (G):** Kopf mit Auswahl **Wo** (laufende/kommende Reisen, Ziele, **Inspiration** = ortsunabhängig) und Quelle (Freunde · Abos · Öffentlich · Beispiele) · **Stories-Leiste** („Deine Story“ + Freunde, Ring = neu) · Beiträge als **Reels** (Vollbild-Fotos/Videos eines Spots) in einer **Karte mit runden oberen Ecken** (28, links/rechts 8 eingerückt, klare Kante mit feinem Schatten statt Verlauf, unten bis zum Rand; im Vollbild randlos; Ferdinand 20.12.2026, Entwurf B; Web v1187, iPhone gleich): rechts Knöpfe wie Reels **Gefällt mir** (Zahl) · **Bewertungen und Kommentare** · **Merken/Übernehmen** („n× gemerkt“) · **Im Chat schicken** · **Mehr** (Melden, Blockieren); unten **nur Schrift, keine Kapseln/Schilder/Kästchen** (Ferdinand 20.12.2026, Entwurf 1; Web v1188, iPhone gleich): großer Ortsname, eine Zeile **Bewertung · Art · Adresse** (Bewertung antippbar = Bewertungen), Text (ausklappbar `dcx`), darunter klein die Person (mit „Beispielkonto“ als Text), Foto-Nachweis leise. Kategorie-Menü (Alle Kategorien …). Leer: „Für „Testreise“ gibt es noch keine Vorschläge. Schau unter „Inspiration“.“ mit **Inspiration**, **Freunde nach Tipps fragen**, **Beispiele einblenden**, „Leute finden“.

| Element / Geste | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| Senkrecht wischen | nächster/voriger Beitrag (einrasten) | `06` · dcList · C | ✅ |
| Seitlich wischen | Fotos desselben Spots | `06`/`07` · C | ✅ `EntdeckenSeite` › VorschlagKarte (Fotos als Seiten, Zähler n/m, Doppeltipp = Gefällt mir) |
| Doppeltipp / Gefällt mir | Like (Spot-Zähler über alle Empfehlungen) | `06` · dclike · C | ✅ |
| Bewertungen und Kommentare | Bereich mit Bewertungen der Freunde/Öffentlich, Kommentare | `06` · dcrate · C | ✅ |
| Merken / Übernehmen | in Gemerkt der gewählten Reise bzw. Ziel; nochmals = zurücknehmen | `06` · dctake · C | ✅ |
| Im Chat schicken | Freundeliste mit Suche | `06` · dcsendto · C | ✅ |
| Mehr | Melden (Grund), Blockieren | `06` · dcmore/dcrepgo · C | ✅ |
| Text am Vorschlag | Notiz + „n empfehlen das“ in 2 Zeilen; **mehr anzeigen** klappt Kommentare und Notizen/Bewertungen der anderen auf; Kategorie · Adresse · „3,0 km vom Reiseziel“ (gewählte Reise, ab 2 km) | `06` · dcTxtHTML/dcx/dcInfoHTML · C | ✅ `VorschlagKarte` (16.12.) |
| Vollbild im Feed | **Knopf oben rechts = zwei diagonale Pfeile** (nach oben links / unten rechts), **ein Tipp aufs Foto im kleinen Modus öffnet das Vollbild** (Knöpfe, Name, Person gehen vor; ein Video öffnet erst das Vollbild, darin pausiert der Tipp). Im Vollbild sind Griff, Stories und Leiste weg, das Reel randlos; **man scrollt darin von oben nach unten durch alle Beiträge**; ein Tipp aufs Foto bleibt ohne Wirkung; **× oben rechts (44 px)** schließt am selben Beitrag, kein Wischen (Ferdinand 09.12. Punkt 7 und 20.12.2026) | `06` · dcFs/DCFSB, dcfsin, dcfs · C | ✅ `EntdeckenSeite` (`vollbild`, Zweig `iphone/entdecken-vollbild`, 20.12.2026): Pfeile `arrow.up.left.and.arrow.down.right`, Tipp aufs Foto (Doppeltipp = Gefällt mir), × 44 pt; ersetzt die Einzel-Galerie (`FotoGalerie`), in der man nicht weiterscrollen konnte. Oberflächentest `testEntdeckenVollbildScrollen` |
| Vollbild (Foto-Ansicht aus dem Profil) | Beitrag im Vollbild, Fotos wischen, ‹ ›; rechts **Herz (Gefällt mir, Zahl)**, Kommentare, Im Chat schicken, **Merken** (immer sichtbar, gefüllt = gemerkt), Auf der Karte (seit v1138, Ferdinand 16.12. Variante B; gilt auch für Profil-Fotos) | `07` · dcFull/dcv* · C | ✅ (Vollbild) prüfen Einzelknöpfe |
| Video | Ton an/aus, Tipp = Pause | `06` · dcvsnd/dcvtap · C | ➖ Videos gibt es nur in den Web-Beispielen („Beispiele einblenden“, dcDemo); echte Beiträge haben kein Video |
| Herunterziehen | aktualisieren (zieht auch auf Fotos) | `06` · T | ✅ `EntdeckenSeite` (.refreshable, fragt öffentliche Empfehlungen neu ab; Freunde laufen live) |
| Wo / Quelle / Kategorie | Filterbereich von oben (Griff mit Name). Aufbau seit v1145 (Ferdinand 17.12.2026, Entwurf A + Kapsel A1): Suchfeld + × (wie in allen Bereichen) · **Kapsel „Inspiration · aus aller Welt“ immer oben mittig** (in jedem Reiter und bei Suche; gewählt blau mit Haken, sonst grau; keine Kachel mehr) · Reiter Aktuell · Ziele · Vergangen · Beobachtet mit Reisekacheln · Knöpfe der gewählten Reise · **„Beiträge von“: drei runde Knöpfe Alle · Freunde · Abos** (gewählt blau gefüllt) · Kategorien. Auswahl wirkt sofort | `06`/`27` · fbOpen, dcscopeset/dcsrc/dccat · C | ✅ wie Web (Ferdinand 16.12. 19:30, Aufbau 17.12. Entwurf A + Kapsel A1): Tipp auf den Titel oben öffnet `EntdeckenFilterBereich` von oben: Suchfeld „Reisen und Ziele suchen“ + × (gemeinsamer `SchliessenKnopf`), **Kapsel „Inspiration · aus aller Welt“ immer oben** (gewählt blau mit Haken), Reiter Aktuell · Ziele · Vergangen · Beobachtet mit Anzahl, waagerechte Kacheln (Titelbild bzw. Reisefarbe mit Kürzel, Haken an der gewählten), Knöpfe der gewählten Reise Planer · Einstellungen · Reisechat · Ankündigen (Beobachter: Reise-Details), **„Beiträge von“ als runde Knöpfe Alle · Freunde · Abos** + Kategorien (nur vorhandene). Auswahl wirkt sofort; ×, Tipp daneben oder nach oben wischen schließt (Apple-Feder, fährt ganz aus dem Bild). Ersetzt Menü und `WoAuswahlBlatt` |
| Freunde nach Tipps fragen | Bereich „Tipps holen“ (05 › 5.6) | `08` · askopen · C | ✅ im leeren Entdecken einer Reise (`Entdecken/EntdeckenSeite.swift` → `TippsHolenBlatt`), dazu „Inspiration“ |
| Stories | 06 › 6.7 | `09d` · C | ✅ |
| Live | Neues ohne Neuladen | `06` · onSnapshot · C | ✅ prüfen |
| Demo-Konten (seit 20.12.2026) | Vier Beispielkonten (hannah/jonas/mira/tom.beispiel, `profiles.demo`) mit öffentlichen Orten in New York, Lissabon, Kyoto, Rom/Wien; am Beitrag gelbes Schild **„Beispielkonto“** und klein **Urheber · Lizenz** der Fotos (`cr`); im fremden Profil „Beispielkonto“ statt „Creator“ + Hinweistext. Lokale Web-Beispiele (dcDemo) nur noch, solange keine Demo-Konten geladen sind. Anlegen/Entfernen: Action „Firebase Functions“ › demo-anlegen/demo-entfernen (`tools/demo-konten`) | `06` · dcInfoHTML/dcCrHTML, `09b` · C | ✅ `VorschlagKarte` (Schild „Beispielkonto“, Foto-Nachweis aus `Beitrag.fotoNachweis`), Profilkopf „Beispielkonto“ (`Profil.demo`, ProfilTeile) |
| Offizielle Yovamo-Empfehlungen (seit 24.12.2026) | Konto **@yovamo** (`profiles.off`, ohne Anmeldung) mit über 200 öffentlichen Orten in 25 Großstädten (Lage und Foto aus Wikipedia/Wikimedia Commons, freie Lizenz); am Beitrag klein **„Offiziell · Stadt“** statt „öffentlich“, Foto-Nachweis (`cr`); im Profil „Offiziell“ statt „Creator“. Lokale Web-Beispiele (dcDemo) aus, sobald solche Beiträge geladen sind. **Inspiration** lädt erst die neuesten 100 öffentlichen Beiträge, 5 vor dem Ende je 100 weitere (`dcNachladen`, höchstens 1000). Anlegen/Entfernen: Action „Firebase Functions“ › yovamo-anlegen/yovamo-entfernen (`tools/yovamo`) | `06` · dcInfoHTML/dcNachladen/pubLoad, `09b` · C | ⏳ iPhone: Zweig `iphone/entdecken-yovamo` („Offiziell“, Inspiration lädt 300) |

## 7.2 Suche (Leiste › Suche)

**Aufbau:** Suchfeld oben, leer: „Suche nach Personen, deinen Reisen, Orten aus allen Reisen und Empfehlungen deiner Freunde.“ Treffer in Gruppen: **Personen** (Benutzername, @), **Reisen** (Titelbild), **Orte aus allen Reisen**, **Empfehlungen** der Freunde. Erneut auf den Reiter: Feld leeren/oben.

| Element | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| Suchfeld oben (20.12.2026) | steht fest, zieht sich beim Herunterziehen nicht mit; beim Runterscrollen der Treffer gleitet es weg, beim Hochscrollen (auch weit unten) sofort wieder herein; oben und mit Tastatur bleibt es (BEWEGUNG 6 Nr. 13) | `07` · gsfScroll/`.gs-weg` · C | ✅ eigenes graues Feld in `.safeAreaBar` statt `.searchable` mit großem Titel (der zog sich samt Feld mit), „Abbrechen“ daneben beim Tippen; Kern `SuchfeldScrollen` |
| Personen-Treffer | fremdes Profil | `07` · gsPeopleSearch/pfoopen · C | ✅ `Haupt/SucheSeite.swift` (ab 2 Zeichen, ohne Blockierte/Versteckte) |
| Reise-Treffer | Reise öffnen | `07` · gstrip · C | ✅ öffnet die Reiseseite |
| Ort-Treffer | Ort in seiner Reise auf der Karte | `07` · gsplace · C | ✅ Ort auf der Karte (Kern `AppSuche`) |
| Empfehlung | Spot/Ort | `07` · gsrec · C | ✅ „Empfehlungen von Freunden“ (aus dem Entdecken-Modell), Tipp zeigt den Ort auf der Karte |
| Ziele / Gemerkte Orte | `07` · zopen/zshow · C | ✅ `Gemerkt/GemerktSuche.swift` (Kern `ZielSuche`, 14.12.): „Ziele · n“ (Name, „n gemerkt“, Tipp = Zielseite), „Gemerkte Orte · n“ (Name, Adresse, Notiz, Kategorie; „gemerkt in „Ziel“ · Kategorie“, Tipp = Ort auf der Karte), höchstens 40 |
| iPhone-Suche | – | – | ✅ zusätzlich Apples Ortssuche (Cafés, Adressen) unter „Orte“ |

## 7.3 Suche auf der Karte (Auswahl „Suche“ im Kartenbereich)

**Aufbau:** Suchfeld (Lupe öffnet ohne Tastatur, „Ort hinzufügen“ fokussiert sofort) · Zeile mit Menüs **Suchen in** (Alle · Meine Reise = Plan & Gemerkt · Neu entdecken = Karte & weitere Orte), **Suchen bei** (Kartenmitte · mein Standort · Hotel · Reiseziel · anderer Ort mit Suche), **Umkreis**, **Art** (Kategorien als Kapseln) · Verlauf · Treffer mit Entfernung (Websuche beim Tippen über Photon, OSM-Punkte) · bei „Ort hinzufügen“ zusätzlich „Platzhalter z. B. Mittagessen – Ort später wählen“. Treffer antippen = Ortskarte; in „Ort hinzufügen“ direkt in den Tag.

| Element | Web | iPhone |
| --- | --- | --- |
| Suchen in / bei / Umkreis | `10` · srsrc/srlocset/srradset · C | ✅ `KartenSuche` (Picker) |
| Art (Kategorie) | `10` · srcat/srcatset · C | ✅ anders: Kategorien als Vorschlagszeilen unter dem Suchfeld, solange nichts getippt ist (wie Apple Karten); gewählte Kategorie als blaue Kapsel mit × – Ferdinand 14.12.2026 Vorschlag 3; `Karte/KartenSuche.swift` |
| Verlauf | `10` · srhist · C | ✅ 16.12. „Zuletzt gesucht“ (höchstens 5, Uhr-Symbol) unter den Art-Vorschlägen, solange nichts getippt ist; Tipp öffnet Ort der Reise bzw. Ortskarte des Treffers; gelöschte Orte fallen weg (Kern `SuchVerlauf`, Gerätespeicher `rp-sr-hist` mit Web-Feldern) |
| Treffer → Ortskarte / in den Tag | `10` · srchgo · T | ✅ |
| Platzhalter aus der Suche | `10` · srslot · C | ✅ über „Ort hinzufügen“-Menü |
| Höhe: halbhoch, hochziehen bis unter die Auswahl, Karte bewegt sich nicht | `24`/`15` · T | ✅ |

## 7.4 Besucht (Leiste › Besucht; iPhone: Reise-Menü › runder Knopf „Erlebt“, seit 16.12.)

**Aufbau (G, Bild):** Kopf = feiner Griff mit Reisenamen; **Ziehen nach unten** öffnet den Bereich von oben „Reise und Darstellung“ (Reiter: Reise wählen mit Suche, Darstellung **Orte · Highlights · Fotos · Alle**, Filter alle besuchten/noch nicht bewertet, Sichtbarkeit) · Tage als Gruppen: Tageskreis, „Tag 2 · Sa 12.12.“, „2 Orte ⌄“ (Tipp klappt zu/auf), Karte-Knopf (Tag auf der Karte) · Zeilen: Foto, Name, „Kategorie · n Fotos“, Bewertung, ›.

| Element / Geste | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| Zeile antippen | Ort-Details | `09` · lsopen · C | ✅ Karte fliegt hin und öffnet die Ortskarte (16.12.); Zeile wie Web: Uhrzeit · Kategorie · Bewertung · n Fotos, Sichtbarkeits-Symbol wenn nicht „Reise“; Start-Darstellung „Orte“ wie Web |
| Foto antippen | Galerie | `09` · lsph · C | ✅ |
| Wischen **rechts → links** | Knöpfe **Karte** und **Sichtbarkeit** | `09` · lsgo/placevispick · C | ✅ `Karte/BesuchtListe.swift` (swipeActions; „Sichtbarkeit“ öffnet einen kleinen Bereich mit dem gemeinsamen `SichtbarkeitKnopf` samt Rückfragen) |
| Tag-Kopf antippen | einklappen | `09` · lsfold · C | ✅ Tag-Kopf mit „n Orte ⌄“ klappt zu/auf |
| Karte am Tag | Tag auf der Karte | `09` · lsday · C | ✅ Kartenknopf im Tag-Kopf (reiseAufKarte) |
| Bewerten | Menü Bewertung | `09` · ratepick · C | ✅ Knopf „Bewerten“ bei „Noch nicht bewertet“ (Stufen wie RATES, schreibt `.bewertung`) |
| Griff nach unten ziehen | Bereich von oben „Reise und Darstellung“ | `27` · fbopen/fbtab · C | ✅ als Menü oben links (Alle · Orte · Highlights · Fotos mit Zahlen, Filter „Noch nicht bewertet“; Apple-Bedienung statt Ziehen), Inhalt Kern `BesuchtUebersicht` |
| Reise wählen | Liste mit Suche (ab 6) | `09` · lstrippick/lstrip · C | ➖ anders: Besucht liegt im iPhone im Reise-Menü („Erlebt“) und folgt der auf der Karte gewählten Reise (Wechsel über das Reise-Menü der Karte, wie Web lstrippick auf der Karte) |
| Stift (Ansicht) | Bearbeiten | `17` · edPen · C | ➖ 16.12. geprüft: Die Besucht-Liste im iPhone hängt nicht am Ansichtsmodus; Bewerten und Sichtbarkeit gehen für Mitreisende immer, ein Stift ist dort nicht nötig (Ortskarte der Karte hat ihn in „Unterwegs“, 02) |

## 7.5 Ziele (Orte für später, auch ohne Reise)

**Liste** (Profil › Ziele): je Ziel Bild, Name, „n gemerkt“; **+ Neues Ziel** (Stadt, Region oder Land), **Liste importieren** (Google Maps Takeout, KML, GPX, CSV).
**Zielseite:** Kopf mit Zahnrad · **Karte** · **Reise planen** · **Ziel ankündigen** / Tipps · Link oder Name einfügen (Google Maps, Apple Maps, Instagram/TikTok → Treffer „Merken“) · Kategorien-Filter (Zurücksetzen) · **Gemerkt** und **Besucht auf Reisen** („Alle anzeigen“), Reisen zu diesem Ziel · Teilen (Link `lkzshare`), mit Freunden teilen (Eingeladene, Zurückziehen, Entfernen).
**Einstellungen:** Name und Gebiet (Gebiete hinzufügen/entfernen), Titelbild, Ziel löschen/verlassen. Ort aus Ziel entfernen (×), verschieben in anderes Ziel.

| Funktion | Web | iPhone |
| --- | --- | --- |
| Liste, neues Ziel, Zielseite mit Gemerkt/Besucht, Kategorie | `07` · z* · C | ✅ `Gemerkt/ZieleSeite` (14.12. Aufbau wie Web): Kacheln + „Neues Ziel“; Zielseite randloses Titelbild mit Gebiet, Kapsel „Ziel · n gemerkt“/„Nur du“, runde Knöpfe, Gemerkt neueste zuerst (4 + „Alle n anzeigen“), Kategorie-Menü, × mit Rückfrage, „Reisen hierhin“. „Besucht auf Reisen“ mit eigener Bewertung (Kern `ZielBesucht`, Tipp = Reise öffnen) und Zahnrad › `ZielEinstellungen` (Titelbild, Name und Gebiet, Mit Freunden teilen, Ziel löschen/verlassen) ✅ 14.12.; Knopf **Karte** (blau, erster runder Knopf) → `zielAufKarte` des Haupt-Threads ✅ 14.12. |
| Liste importieren (Takeout/KML/GPX/CSV) | `07` · zimp/ziPop · C | ✅ Zielseite › Mehr › „Liste importieren“ (14.12., `Gemerkt/ZielImport.swift`): Datei über Kern `OrteDatei`, Orte ohne Lage per Apple-Suche im Gebiet (bis 80 km), Haken mit Alle/Keine, „schon gemerkt“/„nicht gefunden“, „n Orte merken“ mit `imp`; Filter „Nur importierte“ im Kategorie-Menü. Ohne Ziel: Kachel „Liste importieren“ auf Profil › Ziele – jeder Ort ins passende Ziel, sonst neues Ziel je Stadt (`ZieleModell.importieren`) |
| Link/Name einfügen (Maps, Instagram, TikTok) | `07` · zLinkRender/zlkadd · C | ✅ 14.12. `LinkMerkenFeld` wie `zLinkRun`: beim Tippen Treffer (Apple-Suche, auf der Zielseite nur im Gebiet) mit **Merken** bzw. „schon gemerkt in …“; Google-Maps-/Apple-Karten-Link → Name + Lage (Kern `LinkEingabe`), Kurzlinks/Instagram/TikTok mit dem Hinweis der Web-App, Link wird `src`; `#liste=…` öffnet die geteilte Liste |
| Ziel teilen (Mitglieder) | `07` · zShareHTML · C | ✅ Ziel-Einstellungen › Mit Freunden teilen (Personenliste wie bei Reisen: einladen, zurückziehen, entfernen) |
| Ziel ankündigen | `09e` · anopen · C | ✅ runder Knopf neben „Teilen“ auf der Zielseite (`ZielAnkuendigenKnopf(zielId:)`, Teilen-Thread) |
| Reise planen aus Ziel | `07` · zplan/zsplan · C | ✅ Zielseite › „Reise planen“ öffnet „Neue Reise“ mit Name = Ziel und Reisezielen = Gebiete des Ziels (`NeueReiseBlatt(vorlageName:vorlageZiele:)`, 14.12.); anders: Zeitraum ist vorausgewählt (Web leer) |
| Stöbern (Welt ohne Reise: Karte frei, ÖPNV/Bezirke nach Ausschnitt) | `07` · brw/zsclose · C | ✅ Welt-Ansicht |

## 7.6 Fotos (Galerie, Vollbild)

**Vollbild:** wischen links/rechts, nach unten wegziehen schließt (flüssig), kein Seitenzoom; Pinch zoomt das Foto. Unten/rechts: **Gefällt mir**, **Kommentare**, **Auf der Karte**, **Im Chat schicken**, **Mehr** (Text zum Foto, Zuordnen = anderem Ort/Tag, In Fotos sichern, Foto löschen mit Rückfrage), **Sichtbarkeit** (Privat · Reise · Freunde · Alle). Markierte Personen. Erneut laden bei Fehler.

| Funktion | Web | iPhone |
| --- | --- | --- |
| Vollbild, Wischen, nach unten schließen | `16`/`08` · T („Wischen nach unten schließt jede Foto-/Story-Vollansicht“) | ✅ `FotoGalerie` (Hintergrund: Umgebungslicht aus dem Foto wie `.pv-amb` – vergrößert, weich, gesättigt, abgedunkelt; 16.12.) |
| Gefällt mir, Kommentare, Im Chat schicken | `16` · phlike/pvcm/phsend · C | ✅ `FotoSozial`/`FotoKommentare` |
| Mehr: Text, Zuordnen, Sichern, Löschen | `16` · phmore/phmoveto/capedit · C | ✅ |
| Sichtbarkeit je Foto | `16` · itemvispick · C | ✅ |
| Fotos hinzufügen (Kamera, Mediathek, Aufnahmeort aus Metadaten) | `16` · libpick/libexif · C | ✅ `FotoHochladen`; beim ersten Öffnen der Mediathek (Ort „Fotos hinzufügen“, „Foto aus Mediathek“, „Fotos zuordnen“, Chat › Plus › Mediathek bzw. Fotos, Chat-Hintergrund, Story, Profilbild, Fotospot auf der Karte; 17.12.) fragt iOS einmal nach Fotozugriff, dann die Auswahl (`MediathekZugriff`, 16.12.); mit Zugriff Aufnahmeort/-zeit auch aus der Mediathek, wenn die Datei keine hat. **Später hochladen** (Speicherkonzept 17.12.2026, nur iPhone): ohne WLAN, im Stromsparmodus oder mit „Wenig Daten“ bleiben die Fotos auf dem iPhone (Application Support, im iPhone-Backup) und gehen automatisch hoch, sobald es passt, auch nach Neustart; erst danach erscheinen sie in der Reise (Fotospot entsteht sofort). Meldung „Foto hinzugefügt · 1 Foto wartet auf WLAN“. Ohne WLAN einmal die Abfrage „Fotos über mobile Daten hochladen?“ (Nur über WLAN / Mobile Daten nutzen); scheitert ein Hochladen, wartet der Rest ebenso (`HochladenWarteschlange`, Kern `HochladenRegel`). Web: lädt sofort hoch |

## 7.7 Kommentare (Orte und Fotos, wie Instagram)

Liste mit Profilbild, Name, Text, Zeit, **Herz** je Kommentar, **Antworten** (Faden, „weitere Antworten ansehen“), **Melden** (fremde) / **Löschen** (eigene), Emoji-Leiste, @Erwähnungen von Mitreisenden, Schalter **„Auch für Freunde“** (eigener Kommentar bei veröffentlichtem Ort), Antwort abbrechen. **Am Foto (seit 21.12.2026):** Bereich von unten im ÖPNV-Stil (grauer Grund, Gefällt-Zeile und Kommentare als weiße Blöcke, weißes Feld, × rechts), **nur eine Höhe** (halbhoch, Kommentare scrollen darin, Griff/Kopf nach unten ziehen schließt), das Foto verkleinert sich darüber flüssig wie bei Instagram.
| Funktion | Web | iPhone |
| --- | --- | --- |
| Kommentare mit Herz, Antworten, Melden/Löschen, Emoji, @ | `16`/`06` · cm* · T | ✅ `FotoKommentare` (mit Emoji-Leiste) / `Chat/OrtKommentare` (Herz je Kommentar `lc:`, Antworten zugeklappt „N Antworten ansehen“, Melden/Löschen im Halten-Menü, @); **„Auch für Freunde“** ✅ in `OrtKommentare`: Menü über dem Feld beim veröffentlichten Ort, Umschalter an eigenen Kommentaren, Kopien `pubCm` per Reise-Schreibweg (braucht `reiseModell:` vom Aufrufer) |

## 7.8 Veröffentlichen (Sichtbarkeit von Orten)

Sichtbarkeit je Ort: **Privat · Reise** (Standard) **· Freunde · Alle** (mit Rückfrage); Inhalt nie sichtbarer als der Ort; Veröffentlichen erst nach Besuch; Freigabe an einzelne Personen (`privto`); Standard-Sichtbarkeit in den Einstellungen.
| Funktion | Web | iPhone |
| --- | --- | --- |
| Sichtbarkeit wählen (mit Rückfrage bei Alle) | `04` · placevis/placevispick · C | ✅ `Entdecken/Veroeffentlichen` |
| Freigabe an einzelne Personen | `04` · privto/privtopick · C | ✅ `Veroeffentlichen` (Menü der Sichtbarkeit bei „Privat“: „Trotzdem freigeben für“ je Beobachter, Kern `Freigabe` = privTo; share/ schreibt der Server) |

---

## Fehlliste iPhone (Entdecken/Suche/Besucht/Ziele) → Thread „Fotos und Profil“ bzw. „Wunschliste und Rückblick“ (Ziele)

1. Besucht: ~~Wischen „Karte“, Darstellung, Tage einklappen, Tag auf der Karte~~ ✅ 14.12.; ~~„Sichtbarkeit“ per Wischen, Bewerten aus der Liste~~ ✅ 14.12.; Reise wählen in der Liste ➖ bewusst anders (Liste folgt der Reise der Karte, Wechsel über das Reise-Menü, Zeile „Reise wählen“ oben)
2. Suche (Leiste): ~~Personen, Reisen, Orte aus allen Reisen, Empfehlungen~~ ✅ 14.12.; ~~Ziele, Gemerkte Orte~~ ✅ 14.12. (Wunschliste-Thread)
3. Ziele: ~~Liste importieren (auch ohne Ziel), Ziel teilen~~ ✅ 14.12.; ~~Link einfügen: Instagram/TikTok~~ ✅ 14.12.
4. ~~Veröffentlichen: Freigabe an einzelne Personen~~ erledigt 13.12. (Orte; Notiz/Foto einzeln folgt bei Bedarf)
5. Entdecken: ~~Herunterziehen~~ erledigt, Video entfällt (nur Web-Beispiele), ~~Tipps holen~~ ✅ 14.12.
