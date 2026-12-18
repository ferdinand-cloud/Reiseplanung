# 05 Chat: Übersicht, Gespräch, Plus-Panel, Nachricht-Menü, Chat-Info, Gruppen, Reisechat, Abstimmungen, Hinweis-Banner

Maßstab Telefon hoch. Legende und Pflicht: [../FUNKTIONEN.md](../FUNKTIONEN.md). Stand Code: main 13.12.2026.
Datenmodell: `chats/{id}` (members, names, last, at, read, typ, mute, clr, del, pin, hide) + `msgs/`, privat `chcfg/{uid}/c/{chatId}` (arc, pin, unr, Design) – siehe `docs/DATENMODELL.md`. iPhone: `apple/Yovamo/Chat/`.

---

## 5.1 Chat-Übersicht (Leiste › Chats)

**Aufbau:** Kopf „Chats“ mit Suche und **Neuer Chat** (Stift) · fixierte Chats (bis 3) als runde Profilbilder in einer Reihe · Zeile **Archiviert** · Liste neueste zuerst: Profilbild (Gruppe: Gruppenbild), Name, letzte Nachricht bzw. „Entwurf: …“ (rot), Zeit, Punkt/Zahl ungelesen, Stumm-Symbol, „tippt …“. Leer: Hinweis + Freunde finden. Laptop ≥ 1100 px: Liste links, Gespräch rechts.

| Element / Geste | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| Zeile antippen | Gespräch von rechts (Verlauf erst zeigen, wenn geladen) | `08` · chopen · T | ✅ 16.12.: die 8 neuesten Chats sind vorgeladen (Verlauf + Vorschaubilder), öffnen ohne Ladekreis (`Leistung/Vorladen.swift`); Bilder im Verlauf werden im Hintergrund entpackt (`DatenBild`) |
| Wischen **links → rechts** | Knopf **Ungelesen** bzw. **Gelesen**; voller Wisch löst aus | `08i` · chswunr · T | ✅ swipeActions |
| Wischen **rechts → links** | Knöpfe **Mehr** (grau) und **Archivieren**; voller Wisch archiviert | `08i` · chswarc/chswmore · T | ✅ |
| Mehr | Bereich von unten: Kopf mit Profilbild, Name, ×; Insel **Stumm · Info · Fixieren · Leeren**; Insel **Chat löschen** (rot, Rückfrage) | `08i` · C | ✅ `ChatMehrBlatt` (ChatGesten.swift), Wischen links › Mehr |
| **Gedrückt halten** | große Vorschau des Chats oben (nicht als gelesen markiert), Menü darunter; Hochschieben des Menüs verkleinert die Vorschau; Tipp auf Vorschau öffnet | `08i` · chPvHTML/chpvgo · T | ✅ contextMenu mit Vorschau; Menü in Reihenfolge und Wörtern wie Web: Als (un)gelesen markieren · Fixieren/Lösen · Stumm/Stumm aus · Archivieren/Aus dem Archiv holen · Chat löschen (Zeile, fixierter Kreis und Mehr gleich, 16.12.2026) |
| Fixierten Chat **halten, dann ziehen** | Kreise umsortieren (wie Apple Nachrichten), Reihenfolge privat in chcfg pin | `08i` · chFd* · C | ✅ `FixierteReihe` (UIKit, 16.12.2026): Halten = Vorschau + Menü, Halten und Finger bewegen = Kreis hebt ab, andere gleiten beiseite (wie Apple Nachrichten) |
| Archiviert | Liste als Seite von rechts; neue Nachrichten holen Chats nicht zurück | `08i` · charc/charcx · C | ✅ Zeile mit Anzahl rechts (ungelesene blau, sonst alle grau, wie WhatsApp) |
| **Anfragen** (16.12.2026) | Chats von Externen zu einer Ankündigung (`rq`) stehen nicht in der Liste, sondern in der Zeile **Anfragen** (Seite von rechts wie Archiv). Im Chat oben „… möchte dir schreiben · Tipps zu deiner Reise nach … · über @…“ mit **Annehmen · Blockieren · Melden**; Antworten nimmt auch an. Absender sieht „Anfrage gesendet …“ | `09e` · chrq/chrqok/chrqblk/chrqrep · T („Ankündigung weiterleiten und teilen“) | ✅ Zeile „Anfragen“ über „Archiviert“ → Seite (`ChatZiel.anfragen`), `AnfrageBanner` oben im Verlauf, Annehmen löscht `rq` (`anfrageAnnehmen`), Senden nimmt an; Kern `ChatAnfrage`, `Liste.anfragen` (16.12.2026) |
| Suche | Feld; Treffer Chats und Nachrichten (`chopenm` springt zur Nachricht); „Suche beenden“ | `08` · chlsx · C | ✅ Abschnitte Chats + Nachrichten, Suchwort hinterlegt (`Suchmarke`), Treffer springt zur Nachricht (`ChatZiel.nachricht`) |
| Reiter **Chats** erneut antippen | zurück zur Übersicht, Suche/Filter zu | `21b` · tbHome · C | ✅ Stapel zurück (Apple), Suche leer, Filter „Alle“, Auswählen beendet (`reiterNochmal`, 16.12.2026) |
| Neuer Chat | Freunde + bestehende Chats mit Suche, „Neue Gruppe“ | `08` · chnewtog/chnew · C | ✅ `NeuerChat` („An:“, Leiste + · Nachricht · Mikrofon/Senden wie im Chat; + und Mikrofon vor dem ersten Senden mit Hinweis wie der Web-Toast); wie renderChNew: „Neue Gruppe“ erst ab zwei Freunden, Treffer mit „Chat öffnen“/„Neuer Chat“, höchstens 30, Hinweise im Web-Wortlaut (16.12.2026) |
| ⋯ oben links | — (nur iPhone) | — | ✅ `ChatUebersichtMenue` (Ferdinand 14.12.2026, Vorschlag A): **Auswählen** (mehrere Chats, unten Archivieren · Gelesen · Löschen mit Rückfrage), **Alle als gelesen markieren**, **Archivierte Chats** (Anzahl, wenn welche da sind; Seite mit Hinweis wie Web, leer „Keine archivierten Chats“), **Neue Gruppe**, **Chat-Einstellungen** (Lesebestätigungen, Online-Status, Archiv) |
| Haken in der Zeile | — | — | ✅ Zweier-Chat, letzte Nachricht von mir: ✓ gesendet · ✓✓ zugestellt · ✓✓ blau gelesen statt „Du:“ (wie WhatsApp, `UebersichtLesen`, beobachtet `rd/{partner}` der obersten 25) |
| Filter-Kapseln | — (nur iPhone) | — | ✅ `FilterKapseln` unter der Suche: Alle · Ungelesen · Gruppen · Reisen (Ferdinand 14.12.2026, Vorschlag 3; gefiltert ohne Kreise/Archiv-Zeile, Archivierte mit drin) |
| Herunterziehen | aktualisieren (gemeinsamer Kreisel, Liste zuckt nicht) | `08` · T („Herunterziehen zum Aktualisieren“) | ✅ `.refreshable` (holt Chats vom Server, Liste zuckt nicht) |
| Seitenwischen | nur vom Bildschirmrand (Zeilen haben eigene Wischgesten) | `21b` · C | ➖ |
| Zahl am Reiter Chats | ungelesene Chats | `22` · chBadge · C | ✅ `ChatModell.shared.ungelesenAnzahl` als `.badge` am Reiter (`Haupt/Hauptseiten`) |

## 5.2 Gespräch (Vollbild von rechts)

**Aufbau:** Kopf transparent mit Glas: ‹ (Zurück zur Übersicht), Profilbild + Name (+ „online“/„tippt …“; Tipp = Chat-Info), rechts nichts weiter · fixierte Nachricht oben (Tipp springt hin) · Verlauf unten verankert, „Neue Nachrichten“-Linie beim Öffnen, Datumstrenner, Blasen (eigene rechts blau), letzte Blase einer Folge mit Zeit + Haken (Lesebestätigung gegenseitig), Reaktionen unter der Blase, Anhänge als Karten (Ort, Tag, Foto/Album, Sprachnachricht, Abstimmung, Reise, Kontakt, PDF, geteilte Ankunft) · Knopf **Nach unten** (bei Abstand) · unten: **+** · Textfeld (Entwurf bleibt je Chat) · Mikrofon (Sprachnachricht) bzw. **Senden**. Antwort-Leiste über dem Feld mit ×. Orte im Text werden erkannt („als Ort-Karte anhängen ✕“).

| Element / Geste | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| ‹ / Wischen nach rechts | zurück zur Übersicht, Position und Chat bleiben | `08` · chback · T | ✅ |
| Kopf (Bild/Name) | Chat-Info (5.5); Gruppen-/Reisechat rechts Tavi „nur für dich“ (`tvKn`) | `08` · chinfo · C | ✅ (Tavi: `TaviKnopf(kontext: .chat)`) |
| Senden | Nachricht; nicht gesendet: Blase blasser mit rotem !, Tipp sendet erneut; **Fotos erscheinen sofort** (17.12.2026) als eigene Blase mit Ladekreis und Uhr statt Uhrzeit, bis Hochladen und Speichern fertig sind (`CHPEND`) | `08` · chsend/chretry · C | ✅ **Postausgang** (17.12.2026): offline gesendeter Text steht sofort im Verlauf, unter der letzten eigenen Nachricht Uhr + „Wird gesendet, sobald Netz da ist“, geht automatisch raus (auch nach Neustart, Firestore hält ihn fest); Fotoalben liegen sofort in Application Support/postausgang (im Backup) und werden nach Neustart bzw. sobald Netz da ist automatisch gesendet, auch ohne offenen Chat; schon beim Server angekommene werden nicht doppelt hochgeladen (`ChatPostausgang`). Text: blasse Blase, rotes „!“ antippen = erneut senden (Menü: Löschen). **Fotos sofort wie WhatsApp** (17.12.2026): Blase steht gleich nach Senden im Verlauf (eigene Bilder), abgedunkelt mit Ladekreis (× bricht ab), Fotos laden gleichzeitig im Hintergrund hoch, weiterschreiben geht sofort; danach löst die fertige Nachricht die Blase ohne Sprung ab. Fehler: Pfeil im Bild bzw. „Nicht gesendet“ (Erneut senden/Löschen). Vorbereiten (≤ 1600 px) im Hintergrund per ImageIO. **HD-Schalter** (17.12.2026, nur iPhone) vor den gewählten Fotos: aus = 1600 px, an = 2048 px (immer < 2 MB), gilt bis zum Senden; jedes Foto bekommt einen **Blurhash** `bh` (Speicherkonzept) |
| Entwurf | Text bleibt je Chat nach Verlassen und Neustart | `08` · rp-chdr · C | ✅ UserDefaults rp-chdr inkl. Antwort-Bezug, „Entwurf:“ in der Übersicht |
| „Tippt …“ | beim Schreiben, höchstens alle 4 s | `08` · C | ✅ eigenes „schreibt …“ ändert die Ansicht nicht (nur andere werden angezeigt); Tippen zeichnet nur die Eingabezeile neu (`EingabeZeile`) |
| Hochscrollen | ältere Nachrichten nachladen | `08` · chOlder · C | ✅ |
| Nach unten | springt ans Ende | `08h` · chdown · C | ✅ Glas-Knopf mit Zähler neuer Nachrichten (`NachUntenKnopf`), rechts über der Eingabeleiste (nicht über dem Mikrofon) |
| **Nachricht zur Mitte ziehen** | markiert zum Antworten (Zitat), Zitat antippen springt zur Originalnachricht; Zitat wie WhatsApp **in der Blase** (17.12.2026): farbiger Strich, „Du“/Name, Text, bei Fotos Vorschaubild rechts; bei Karten als eigene kleine Blase darüber | `08` · chrejump · T („Nachricht zur Mitte ziehen“) | ⚠️ `AntwortWischen`: alle nach rechts wie iMessage (Web: eigene nach links), Tick an der Schwelle. **Zitat wie WhatsApp IN der Blase** (17.12.2026): farbiger Strich, „Du“ bzw. Name, ein bis zwei Zeilen, bei Fotos „Foto“ mit Kamera und Vorschaubild rechts; ohne die frühere Zeile „Du hast … geantwortet“. Antwort-Leiste über dem Feld im selben Aussehen (`ZitatKasten`) |
| Uhrzeiten | **Uhrzeit in jeder Blase** unten rechts (Ferdinand 17.12.2026, Karte), bei Fotos ohne Text im Bild; Haken unter der letzten eigenen Blase einer Folge; Karten ohne Text: Zeit darunter | `08` · C | ✅ **Uhrzeit in jeder Blase wie WhatsApp** (Ferdinand 17.12.2026, Karte; ersetzt „Zeiten ruhiger“ vom 14.12.): unten rechts am Textende, auf Fotos ohne Text weiß im Bild, bei Sprachnachrichten unter der Welle rechts, Karten ohne Text klein darunter; Datumszeile ohne Uhrzeit, keine Zeitzeilen nach Pausen. „Gelesen/Zugestellt/Gesendet“ weiter nur unter der letzten eigenen Nachricht; Verlauf nach links wischen zeigt die Uhrzeit weiterhin (`BlasenText`, `BildZeit`, Kern `zeilen(zeitInBlase:)`) |
| **Nachricht gedrückt halten** | Reaktionen-Reihe (❤️ 😂 😮 😢 😡 👍 + weitere) über der angehobenen Blase, Datum, Menü **Antworten · Kopieren · Weiterleiten · Fixieren/Fixierung lösen · Info** (eigene) **· Sticker hinzufügen** (bald) **· Melden** (fremde) **· Für dich löschen** (Rückfrage) | `08` · chMsgMenu · T („Nachricht gedrückt halten“) | ✅ eigene Halten-Ebene wie WhatsApp (Ferdinand 14.12.2026): Nachricht hebt sich ab und gleitet nach oben, wenn unten kein Platz ist (zurück beim Schließen); darüber eigene Glas-Kapsel mit 6 Standardreaktionen + **+**; darunter Glas-Menü (Datum, Antworten, Kopieren, Weiterleiten, Fixieren, Info, Für dich löschen, Melden). **+** = Bereich von unten: Suche (deutsch/englisch), Standardreaktionen **Bearbeiten**, Häufig verwendet, alle Emojis nach Kategorien mit Sprungleiste (`NachrichtHalten.swift`, Kern `EmojiKatalog`) |
| Reaktionen antippen | wer hat reagiert | `08` · chrxtap · C | ⚠️ Menü: wer hat reagiert, eigene entfernen, Reaktion wählen (Web: Tipp entfernt eigene) |
| Ort-Karte | Auf der Karte zeigen · Merken · Einplanen · Foto antippen = Galerie | `08` · chmap/chwish/chplan/chplph · C | ✅ |
| Tag-Karte | Stopps antippen, **Tag übernehmen** | `08` · chdystop/chdytake · C | ✅ **Tag übernehmen** (`TagUebernehmenBlatt`: Reise + Tag wählen, alle eigenen offenen Reisen statt nur der aktuellen); Stopp antippen = Ortskarte ✅; Gruppen-Karte (`gn`): **Gruppe übernehmen** ✅ (`GruppeUebernehmenBlatt`, chGrpTake: vorhandene Orte bekommen die Gruppe, fehlende in die Wunschliste) |
| Foto/Album | Fotos + Text + Zitat in **einer Blase** (17.12.2026, 248 px breit, Fotos randlos mit 4 px Rand, hochkant ohne Leerraum); Vollbild wie Apple Fotos (wischen, nach unten schließen); Foto einer Reise zuordnen | `08` · chalv · C | ✅ **wie WhatsApp** (17.12.2026): Einzelfoto volle Breite (240 pt) im eigenen Seitenverhältnis (hochkant schmal und hoch, vorher quadratisch mit leeren Flächen), runde Ecken, Bildunterschrift in DERSELBEN Blase darunter, Uhrzeit im Bild, Zipfel an der letzten Blase; **Weiterleiten-Kreis** neben dem Foto (Fotos werden in den Ziel-Chat kopiert, `fotosWeiterleiten`); Vollbild **zoomen** mit zwei Fingern und Doppeltipp (gezoomt: kein Blättern/Schließen, `ZoomBild`); Halten → Menü schließen öffnet das Foto nicht mehr (`ChatBlase.swift`, `ChatMedien`) **Auf dem Gerät gespeichert** wie WhatsApp (Ferdinand 17.12.2026): große Fotos nach dem ersten Laden/Senden in Application Support/chatfotos (nicht Mediathek, iOS leert nicht von selbst; seit 17.12. im normalen iPhone-iCloud-Backup, Speicherkonzept), ohne Obergrenze, **nie von selbst gelöscht** (Ferdinand 17.12.2026 14:49, vorher 500 MB; `ChatFotoAblage`); Größe und Löschen je Chat/alle unter Einstellungen › Offline und Speicher › Chats auf diesem iPhone. **Nachrichten** bleiben dauerhaft auf dem Gerät (Speicherkonzept 17.12.2026): eigene Ablage Application Support/chats/{chat}.json (`ChatAblage`, im iPhone-Backup), jede einmal gesehene Nachricht mit neuestem Stand, auch wenn der Server sie später löscht; beim Öffnen sofort da (zusätzlich Firestore-Speicher 512 MB) |
| Sprachnachricht | wie WhatsApp (17.12.2026): Abspielen · Welle mit Punkt an der Abspielstelle · darunter Dauer und Uhrzeit · rechts Bild des Absenders mit Mikrofon; abspielen, Stelle wählen; Aufnahme: halten/verwerfen | `08` · chvoplay/chvoseek/vrdel · C | ✅ **wie WhatsApp** (17.12.2026): Abspielen links, Welle mit Punkt an der Abspielstelle, darunter Dauer links und Uhrzeit rechts, rechts Bild des Absenders mit Mikrofon; Antwort auf eine Nachricht steht als Zitat in derselben Blase (`SprachBlase`) |
| Sprachnachricht läuft, Chat verlassen | Web: stoppt beim Verlassen (vpStop in chCloseConv) | `08` · C | ✅ läuft weiter, **Leiste oben** (Glas, erscheint seit 16.12. wirklich – vorher nie, Fehlerprotokoll): Pause/Weiter · Bild mit Mikrofon + Name · ×; Tipp öffnet den Chat, Fortschrittslinie (`SprachLeiste`, Ferdinand 14.12.2026, Vorbild WhatsApp) |
| **Chats auf dem Gerät (Speicherkonzept, 17.12.2026)** | — (Web: Chat nur Text, nächste Zeile) | — | ✅ Wie WhatsApp: jede Nachricht bleibt dauerhaft auf dem iPhone (`ChatAblage`, Application Support/chats, im iPhone-Backup). **Abgleich** (`ChatAbgleich`) beim Start und beim Zurückkehren (höchstens alle 10 min): holt neue Nachrichten aller Chats (bestehende Chats beim ersten Mal ganz), danach fehlende Fotos (`ChatFotoAblage`, ohne Obergrenze – nie von selbst gelöscht, Ferdinand 17.12. 14:49; löschen von Hand in Offline und Speicher › Chats auf diesem iPhone) und Sprachnachrichten (`ChatTonAblage`, Application Support/chatton), höchstens 150 Dateien je Lauf, nicht bei „Wenig Daten“. Sprachnachrichten spielen danach auch offline |
| **Chat nur Text (Speicherkonzept, 17.12.2026)** | Web-App zeigt nur Nachrichten der letzten 30 Tage; Fotos unscharf (Blurhash `bh` aus der App, sonst weichgezeichnete Vorschau) mit „In der App öffnen · 30 Tage verfügbar“, Tipp = Hinweis statt Galerie; Sprachnachricht „in der App anhören“; Fotos/Kamera/Sprache senden gesperrt mit Hinweis. **Ausgeschaltet** (`CHTXT_AN`), Test per `localStorage rp-chtxt=1` | `08k` · chNurText/chTxtFilter/bhBild · T „Speicherkonzept: Chat nur Text“ | — (iPhone hat alles lokal) |
| Abstimmung | Antwort wählen (Mehrfach optional), Stimmen ansehen, Beenden (Ersteller, Rückfrage) | `08` · chvote/chpollwho/chpollend · T | ✅ |
| Reise-Karte | Ansehen bzw. Einladung **Annehmen/Ablehnen** | `08j` · chtrip · C | ✅ Knopf Öffnen/Einladung ansehen/Ansehen: Einladung annehmen/ablehnen (`ReiseEinladung`), Momentaufnahme (`ReiseMomentBlatt`), eigene Reise öffnen |
| Kontakt-Karte | Profil ansehen | `08j` · chct · C | ✅ |
| PDF-Karte | öffnen, teilen/sichern | `08j` · chdoc/chdocshare · C | ✅ `DokumentKarte` |
| Geteilte Ankunft | Ziel + Ankunftszeit, aktualisiert sich | `15` · chEtaCard · C | ⚠️ Empfangen ✅ (`AnkunftKarte`, aktualisiert sich über den Horcher); Senden ✅ aus der eigenen Navigation (`Navigation/AnkunftTeilen.swift`, 14.12.: Empfänger wählen, `eta {n, at, mode, st}`, wird nachgeführt) |
| Herunterziehen oben | aktualisieren | `08` · C | ⚠️ Verlauf ist live (Horcher); ganz oben lädt ältere Nachrichten automatisch, kein eigenes Aktualisieren |

## 5.3 Plus-Panel (+ links neben dem Feld)

**Aufbau:** Tastatur geht zu, Glas-Panel schiebt sich von unten hoch (Tipp außerhalb schließt). **Stufe 1:** Optionen 4×2 – **Fotos · Kamera · Ort teilen · Live-Standort · Abstimmung · Reise teilen · Kontakt · Dokument**, darunter randlos die Vorschau (Fotos aus eigenen Reisen bzw. zuletzt gewählter Reiter). **Stufe 2** (~40 % hochgezogen): Kopf mit Umschalter **Fotos | Orte**, ×. **Stufe 3** (bis unter die Statusleiste): scrollbar, bei Orte mit Suche („Zuletzt angesehen“, „Gemerkt“). Ein Tipp schickt Foto bzw. Ort sofort.
**Reise teilen:** Liste eigener Reisen → Bereich „Wie teilen“: **Nur ansehen** (Momentaufnahme ohne Privates) · **Als Beobachter einladen** · **Als Mitreisende einladen** (gesperrte Zeilen grau mit Schloss + Grund), i-Knopf erklärt je Zeile, **Senden** unten.
**Abstimmung:** Frage, 2–6 Antworten („Antwort hinzufügen“), „Mehrere Antworten erlauben“, Senden; im Reisechat zusätzlich **Platzhalter abstimmen**.

| Option | Web | iPhone |
| --- | --- | --- |
| Panel mit drei Stufen, Ziehen folgt dem Finger | `08j` · T | ⚠️ Apple-Blatt mit zwei Stufen (halb/ganz, `.bereich()`; Hochwischen im Inhalt zieht auf ganz, 17.12.; beim ersten Öffnen der Mediathek fragt iOS nach Fotozugriff), Reiter Mediathek/Reisefotos statt Fotos/Orte (Vorschlag 1, Ferdinand 13.12. 20:39); Orte über Kachel „Ort teilen“ |
| Fotos (eigene Reisefotos; Gerät: Album bis 10) | `08j`/`08` · C | ✅ |
| Kamera | `08j` · cpCam · C | ✅ `KameraAufnahme` |
| Ort teilen | `08j` · C | ✅ |
| Live-Standort | `08j` · „bald“ · C | ✅ (ebenfalls „bald“) |
| Abstimmung / Platzhalter abstimmen | `08`/`08j` · chpoll/rcslots · T | ✅ `UmfrageNeu`; im Reisechat Auswahl „Neue Abstimmung“/„Platzhalter abstimmen“ (`PlatzhalterAbstimmenBlatt`, Platzhalter merkt vote) |
| Reise teilen (3 Arten, i-Knopf) | `08j` · C | ✅ |
| Kontakt | `08j` · C | ✅ |
| Dokument (PDF) | `08j` · cpDoc · C | ✅ |

## 5.4 Hinweis bei neuer Nachricht (Glas-Banner oben)

Profilbild, Name, bis zwei Zeilen (Gruppe: „@Ludwig: …“). **Tippen** = Chat öffnen · **nach oben wischen** = schließen · **nach unten ziehen** = aufklappen mit Antwortfeld (**Schnellantwort**, Senden). Zugeklappt 5 s, aufgeklappt bis gesendet/weggewischt/20 s ohne Eingabe; zweite Nachricht als eigener Banner darüber. Stumme Chats und „Mitteilungen › Chat aus“ zeigen keinen Hinweis.
| Funktion | Web | iPhone |
| --- | --- | --- |
| Banner in der App mit Schnellantwort | `08c` · T („Chat-Hinweis: Glas-Banner …“) | ✅ `ChatHinweis.swift` (`.chatHinweis()` an der Wurzel; Tipp öffnet den Chat als Seite von rechts über der aktuellen Seite, ‹ bzw. Wischen vom linken Rand führt dorthin zurück (`SeiteVonRechts`, 16.12.2026); hoch = weg, runter = Schnellantwort; Push mit Apple-Konto später) |
| **Reaktion/Stimme auf eigene Nachricht** (18.12.2026) | Wer reagiert (bzw. abstimmt), schreibt `ev {k:"rx"\|"pv", from, to, at, mid, e, t, o}` ins Chat-Dokument; nur die Verfasserin („to“) bekommt den Banner „hat mit ❤️ auf „…“ reagiert“ (Gruppe: „Name hat …“), Tipp springt zur Nachricht. Nicht im offenen Chat, nicht stumm, nicht bei „Mitteilungen › Chat aus“ · `08c` chEvSend/chEvSeen · T („Chat-Hinweis: Glas-Banner …“) | ✅ `GespraechModell.reagieren` schreibt `ev` mit (Kern `ChatEreignis`), `ChatHinweis.pruefen` zeigt Reaktionen/Stimmen anderer auf eigene Nachrichten (Tipp öffnet den Chat) – Zweig iphone/chat-reaktion |
| **Push bei Reaktion** (18.12.2026) | Server `reaktionPush` (functions): neue/geänderte Reaktion einer anderen Person → Web-Push an die Verfasserin, Titel wie Chat, Text „Hat mit ❤️ auf „…“ reagiert“ (ohne Vorschau „Hat auf deine Nachricht reagiert“); gleiche Schalter wie Chat-Nachrichten (Chat aus, stumm, blockiert, App offen = Banner statt Push). Service Worker zeigt sie einzeln (`rx`), fasst nicht mit Nachrichten zusammen, zählt den Chat nicht als ungelesen · T („Push bei Reaktion“) | — Push erst mit Apple-Konto (APNs) |

## 5.5 Chat-Info (Seite von rechts)

**Aufbau:** oben weich unscharf das Profilbild, Bild + Name mittig, vier Kreise **Suchen · Profil** (bzw. **Gruppe**) **· Orte-Karte · Stumm** (Reisechat: **Karte · Planer · Suchen · Stumm**, siehe Tabelle) · Inseln **Fotos · Orte · Links · Tage** (je Anzahl → Seite „Geteilt“ mit Reitern; Tag antippen springt zur Nachricht) · **Gemeinsame Reisen** · **Abstimmungen** · **Chat-Design** · **Chat leeren** · **Chat löschen** (rot). Gruppen: Name ändern (Speichern), Mitglieder (antippen = Profil, × entfernen für Admin, Mitglied hinzufügen), Gruppe verlassen, Admin-Nachfolge.
**Suche im Chat:** Feld ersetzt den Kopf, Trefferliste (neueste zuerst), Antippen springt hin, unten „k von n“ mit Pfeilen.
**Chat-Design (nur für mich):** Hintergrund (Farben, eigenes Foto), Blasenfarbe, Schalter, „Auf Standard zurücksetzen“.

| Funktion | Web | iPhone |
| --- | --- | --- |
| Kreise Suchen/Profil/Orte-Karte/Stumm | `08b` · C | ✅ `ChatInfo` |
| Geteilt (Fotos, Orte, Links, Tage) | `08b` · chitab/chijump/chphfull · C | ✅ `ChatInfoSeiten` |
| Orte-Karte (alle geteilten Orte auf kleiner Karte + Liste) | `08` · chPlsOpen/chplsgo · C | ✅ Chat-Info › Orte-Karte (`ChatGeteiltSeite` mit Karte) |
| Gemeinsame Reisen, Abstimmungen | `08b` · chitrip · C | ✅ |
| **Reisechat-Info** (Ferdinand 16.12.2026, Vorschlag A): Kreise **Karte · Planer · Suchen · Stumm** (keine Orte-Karte), Untertitel „Reisechat · Zeitraum · N Mitreisende“, Insel **Reiseseite** und während der Reise **Heute im Plan**; statt „Gemeinsame Reisen“; Liste „N Mitreisende“ | `08b` · chitripmap/chitripplan/chitrippage/chitriptoday · C | ✅ `ChatInfo` (`ReiseVomChat`: Planer/Tagesplan/Reiseseite im Chat-Stapel; Karte über `reiseAufKarte`, aus dem Reisechat-Vollbild schließt sie erst die Seite) |
| Suche im Chat mit „k von n“ | `08b` · chsgo/chsnext/chslist/chsx · C | ✅ „Im Chat suchen“ |
| Chat-Design | `08b` · chlooktg/chlookreset · C | ✅ |
| Gruppe: Name, Mitglieder, entfernen, hinzufügen | `08b` · chgrpren/chgrprm · C | ✅ `ChatVerwalten` |
| Leeren / Löschen (Rückfrage) | `08b` · C | ✅ |
| Herunterziehen: Kopf mit Zurück bleibt fest | `08b` · BEWEGUNG/FALLEN · C | ✅ System |

## 5.6 Gruppen, Reisechat, Tipps holen

- **Neue Gruppe:** Gewählte als runde Profilbilder oben (× entfernen, „n gewählt“), Umschalter **Freunde | Gruppen** (Freundesgruppe übernehmen), Name, „Gruppe mit Freunden erstellen“ (mind. 2). Nie automatisch. Gespeichert wird erst mit 2 Freunden, die übrigen werden gleich danach einzeln hinzugefügt (Regeln 24); sichtbar ist das nicht. `08` · chgrp* · C · iPhone ✅ `NeuerChat`/`ChatVerwalten`, Umschalter Freunde | Gruppen (ganze Freundesgruppe an/ab).
- **Reisechat:** je Reise, nur Mitreisende, folgt der Reise; Systemzeilen zu Platzhaltern; Abstimmung über Alternativen („„…“ übernehmen“, „Auswählen und übernehmen“). `08` · rcOpen/rcslottake/rctakeopen · T · iPhone ✅ „„X“ übernehmen“ und „Auswählen und übernehmen“ an der Abstimmung (Planer-Schreibweg `platzhalterWaehlen`, Systemzeile `PlatzhalterStimmen.uebernommen`).
- **Freunde nach Tipps fragen:** Bereich wie „Reise ankündigen“: Empfänger (Freunde/Gruppen/Alle), „An n Freunde senden“; Antworten (Orte) direkt merken. `08` · ask* · C · iPhone ✅ `TippsHolenBlatt(name:untertitel:)` (Chat/TippsHolen.swift); Einstieg im Entdecken/auf der Reiseseite hängen die Bereiche Fotos/Profil bzw. Planer ein.

---

## Fehlliste iPhone (Chat) → Thread „Chat in der iPhone-App“

1. ~~Nachricht zur Mitte ziehen = Antworten~~ – ✅ 13.12.
2. ~~Hinweis-Banner in der App mit Schnellantwort~~ – ✅ 13.12.
3. ~~Suche in der Übersicht auch in Nachrichten (`chopenm`)~~ – ✅ 13.12.
4. ~~Zahl ungelesener Chats am Reiter~~ ✅ 14.12. (01)
5. ~~„Mehr“ beim Wischen als Bereich~~ – ✅ 13.12.
6. ~~Geteilte Ankunft~~ – Anzeige ✅; Senden ✅ (Navigation, 14.12.)
7. ~~Entwurf je Chat, Nach-unten-Knopf, Herunterziehen~~ – ✅ 13.12.; ~~Tag übernehmen~~ ✅ 13.12.; Orte-Karte ✅
8. ~~Fixierte Chats per Halten und Ziehen umsortieren~~ – ✅ 13.12. (`draggable`/`dropDestination`, Kern `ChatEinstellen.reihenfolge`)
9. Nicht gesendete Nachricht erneut senden – ✅ 13.12. (Text; Fotos/Sprache kommen bei Fehler zurück ins Feld)
