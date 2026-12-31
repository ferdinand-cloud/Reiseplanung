# 08 Standort mit Freunden, Startseite/Beobachter-Start, Tavi, Offline, Export, Sonstiges

Maßstab Telefon hoch. Legende und Pflicht: [../FUNKTIONEN.md](../FUNKTIONEN.md). Stand Code: main 13.12.2026.

---

## 8.1 Standort mit Freunden (auf der Hauptkarte)

**Herkunft:** Karten-Menü › Knopf **Freunde** (Schalter) und ⌄ → zweiter Bereich **„Freunde auf der Karte“** (‹ links, × rechts) mit „Freunde zeigen“, Liste (ausblenden je Person), **Mein Standort teilen ›** (zweite Seite: **Wie lange** 1 Std. · Heute · Immer, **Neue Freunde** Genau/Stadt/Aus, je Freund **Schalter Ein/Aus + Genau/Stadt**, Suche, Pause). Privatsphäre-Modus (Geist) ist Hauptschalter.
**Karte:** nur Profilbilder ohne Namen, nahe Personen gebündelt mit Zahl; jede Person nur einmal (wer als Freund teilt, nur als Profilbild); Mitreisende neben einem Freund zählen in seiner Zahl mit („Auch hier: …“ in seiner Karte), mehrere Mitreisende an einer Stelle = lila Kreis mit Zahl und „Anna +1“ (16.12.); Antippen → am Globus (ganz rausgezoomt) erst hineinzoomen wie bei Reisen (16.12., Web + iPhone), sonst: **ein** Freund → Web seit 20.12.2026 (Ferdinand, Entwurf 3 „Kompakt“, v1205): Menü von unten im festgelegten Stil (grauer Grund, weiße Blöcke, kein Glas) mit Kopf (Profilbild = Profil, Name, Ort · Zeit · Entfernung, × rechts), Kapsel **„Du teilst: Genau/Stadt“** bzw. „Du teilst nicht“ (Tipp = kleine Auswahl am Knopf Genau · Stadt · Aus; ist das Teilen ganz aus → „Mein Standort teilen“), vier Kreisen **Nachricht · Profil · Route · Ausblenden** (Route = Routen-Vorschau zum genauen Standort, bei „nur Stadt“ blass mit Hinweis; Ausblenden = kleine Auswahl am Knopf **1 Stunde · Bis heute Abend · 1 Woche · Bis ich es ändere**, danach Meldung) und Zeile **„Gerade auf Reise“** (laufende Reise, bei der die Person mitreist und die man sehen darf; Tipp öffnet sie); iPhone seit 20.12. gleich (`FreundeHierListe.person`: Kapsel und Ausblenden als `Menu` am Knopf, Route über `NavigationModell.vorschau`, × in der Leiste oben); mehrere → Bereich **„Freunde“** (Hier · n, Weitere): Zeile = auf der Karte zeigen, Sprechblase = Nachricht.
**Regeln:** Nur wer selbst teilt, sieht andere; „Stadt“ rundet auf ~5 km; Position nur bei offener App (Web); Ablauf +24 Std.; Daten `fl/{empfänger}/von/{absender}`, `flcfg/{uid}` (`docs/DATENMODELL.md`).

| Funktion | Web | iPhone |
| --- | --- | --- |
| Schalter Freunde + Bereich „Freunde auf der Karte“ | `23` · k2frl/k2frlsub · C (live mit 2 Konten geprüft, Memory „standort-freunde“) | ✅ `Standort/FreundeEinstellungen`, Knopf `FreundeWerkzeug` im Karten-Menü (Knopf = Schalter, ⌄ = Bereich); zweite Seite ‹ links, × rechts wie Web (14.12.) |
| Mein Standort teilen (Dauer, Genauigkeit je Freund, Pause) | `23` · frlpg/frlpause/frlja/frlje · C | ✅; seit 16.12. (Ferdinand) in Web und iPhone: je Freund **Schalter Ein/Aus** + daneben **Genau/Stadt** (Einschalten = Stadt), **Suche** über der Liste (ab 2 Freunden, „Niemand gefunden“; Web `#frlQ` blendet nur Zeilen aus) |
| Profilbilder auf der Karte, gebündelt, Liste „Hier · n“ | `23` · frlgo/frlchat · C | ✅ `FreundeAufKarte` |
| Person ausblenden | `23` · frlhid · C | ✅ `Standort/FreundeEinstellungen` (Zeile antippen = Haken an/aus, `flcfg.hid` wie Web; geprüft 14.12.) |
| Menü für eine Person (Kompakt): Teilen-Kapsel, Nachricht · Profil · Route · Ausblenden, Gerade auf Reise | `23` · frlOneHtml · frlshare/frlmje, frlroute, frlhide/frlmhid, frltrip · C (20.12.) | ✅ 20.12. `Standort/FreundeAufKarte.swift` (`person`, `teilenKapsel`, `route`), Reise über `StandortLogik.reiseVon`/`tagVon`; am Gerät noch nicht geprüft |
| Ausblenden mit Dauer | `23` · frlHidSet/frlHid · `flcfg.hid[uid]` = Zeitpunkt (ms) statt `true`; im Karten-Menü › Freunde steht „ausgeblendet bis …“, Haken dort zeigt sofort wieder · C (20.12.) | ✅ 20.12. `AusblendDauer`, `StandortEinstellung.ausgeblendetBis`/`istAusgeblendet` (Kern), `FreundeStandort.ausblenden(_:dauer:)`; Liste zeigt „ausgeblendet bis …“ |
| Hintergrund-Standort | ➖ (Web kann es nicht) | ⚠️ später nativ möglich |
| Standort mit Mitreisenden teilen + Privatsphäre-Modus (Geist); Ausschalten löscht den letzten Punkt in allen geteilten Reisen, Verlassen/Entfernen den dieser Reise (31.12.2026) | `07` · Standort teilen / ghostBtn · C | ✅ `Standort/MitreisendeStandort.swift` (laufende gemeinsame Reise ±1 Tag → `trips/{id}/loc/{uid}`, nur bei offener App; lila Marke mit Bild/Buchstabe + Name, blass ab 10 Min., weg nach 45 Min., Tipp → „… war hier · vor N Min.“; iPhone zusätzlich: einmal Hinweis vor dem ersten Teilen, Ferdinand 14.12.2026; Geist ist auch Hauptschalter für Freunde) |

## 8.2 Startseite je nach Lage und Beobachter-Start

**Startseite** (nach Anmeldung oder > 5 Std. Pause, sonst „dort weiter, wo ich aufgehört habe“): **Der Tag** (eigene laufende Reise: Kapsel oben mit dem, was ansteht, Tagesplan öffnen), **Die Reise** (Countdown, Planungsstand je Tag farbig/grau), **Die Welt** (eigene Reisen als Bildkarten), **Beobachter** (siehe unten). Details 01 › 1.7.
**Beobachter-Start** (beobachtete Reise läuft): „Hannah ist in New York“, Tag x von y, „vor 2 Std. aktiv“, Ortszeit + Wetter dort, „Neu seit deinem letzten Besuch“ mit Fotos (als Story), Knöpfe **Ansehen · Herz · Kommentar · Nachricht**; davor „reist in 3 Tagen“, danach „ist wieder zurück“ mit Rückblick-Story. „Nur Erlebtes“: noch nicht erlebte Orte bekommen Beobachter nicht. Danach einmal je Reise fragen, ob man Bescheid bekommen will (Push).

| Funktion | Web | iPhone |
| --- | --- | --- |
| Startseite Tag/Reise/Welt | `19b` · stsPick · T | ✅ `Start/Startseite` (14.12. Bildvergleich: Countdown-Kapseln, „Deine Reisen“ frei über Bildkarten in Reisefarbe `ZielFarbe`, Zeitraum „28. Dez – 1. Jan 2027“, kleines graues ×) |
| Beobachter-Start mit Wetter/Ortszeit, Neu seit Besuch, Knöpfe | `19c` · C | ✅ `Start/BeobachterKarte`, `Wetter` (MET Norway; Ortszeit 24 Std., „Tag 3 von 6 · ● gerade aktiv“, runde Knöpfe mit Beschriftung; „Ansehen“ = Neues als Story „Neu von …“, sonst Reise-Story; „Rückblick ansehen“ = Reise-Story, 14.12.) |
| Push-Frage nach dem Beobachten | `19c` · C | ❌ (Push mit Apple-Konto) |
| Abend-Erinnerung an Reisende (16.12.2026): Reise läuft, hat Beobachter, heute für Beobachter noch nichts zu sehen → 19 Uhr Ortszeit Push an Besitzer/Mitreisende „Tag n in Ziel – noch nichts geteilt · n Personen verfolgen deine Reise …“; aus je Reise in Reise-Einstellungen › Beobachter › **Abends erinnern** (`obsV.erin`) oder Mitteilungen › Reisen (`off.trip`) | Server `beobachterAbend` (erinnerung) · `16` obsvHTML · T („Was Beobachter sehen“) | ⚠️ Schalter „Abends erinnern“ in `ReiseEinstellungen` › Beobachter (16.12.); Push aufs iPhone über Apple seit 24.12.2026 |
| Tipp auf Reise-Mitteilung (`?reise=ID&ort=…`) öffnet Reise/Ort, auch bei geschlossener App (Mitverfolgen-Link heißt seit v1141 `?folgen=`) | `19c` · T („Mitteilung für Beobachter bei geschlossener App“) | ❌ (Universal Links) |
| Tipp auf Push-Mitteilung öffnet den Inhalt (18.12.2026): Ziel je Art vom Server (`functions/lib/mitteilung-logik.js` ziel): `?reise=&ort=` (Kommentar/Herz: Ort, bei Fotos `ort=ph:ID` = das Foto; Herz am Kommentar: Ort/Foto des Kommentars) · `?story=` eigene Story · `?markiert=` Foto/Story mit dir · `?ankuendigung=` · `?tipp=` · `?anfrage=` (Reise teilen) · `?einladungen=1` (Reisen › Anfragen); Chat weiter `?chat=`. Die App wartet bis 30 s auf die Daten, sonst Hinweis + Mitteilungen; die passende Mitteilung gilt als gelesen | `08g` ntZielUrl/ntZiel · T („Tipp öffnet den Inhalt je Art“) | ⚠️ Push aufs iPhone über Apple seit 24.12.2026 (`PushGeraet.oeffnen`): Chat (`?chat=`) öffnet den Chat, alle anderen Arten vorerst die Mitteilungen im Profil (dort öffnet der Tipp auf die Zeile den Inhalt) |

## 8.3 Tavi (KI-Assistent, Oberfläche ohne angebundene KI)

**KI-Bereich** (Tavi-Knopf auf der Karte bzw. Leiste): Chatfenster als Vorschau, Vorschläge mit Musterantworten (als Beispiel gekennzeichnet), **Diktieren** (Spracherkennung des Geräts), Sprachchat („noch nicht verfügbar“), Chat-Verlauf, Neuer Chat, Chat löschen. Tavi-Figur mit Zuständen hört zu / denkt nach / freut sich.
**Tavi in den Bereichen:** Knopf im Kopf von Reiseseite, Zielseite, Ortskarte, Gruppen-/Reisechat, fremdem Profil, Tipps; Anlass (leerer Tag, Reise vorbei, viele gemerkte Orte, viele Tipps) als Glas-Sprechblase ~6 s (einmal am Tag je Anlass), danach Punkt am Knopf; Sprechblase → Vorschlagsblatt zum Abhaken („Kommt bald“, „Mit Tavi anpassen“ → Chat); × schließt nur jetzt.

| Funktion | Web | iPhone |
| --- | --- | --- |
| KI-Bereich (Vorschau), Diktieren, Verlauf | `13` · C | ✅ `Karte/TaviBlatt` |
| Tavi-Knopf in den Bereichen + Sprechblase + Vorschlagsblatt | `28` · tavikn/tavihint/tvSheet · T („Tavi in den Bereichen …“) | ⚠️ Baustein fertig: `TaviKnopf(kontext: .reise/.ziel/.ort/.chat/.profil/.tipps)` mit Punkt, Sprechblase als iOS-Popover (einmal am Tag je Anlass, 6 s), `TaviVorschlagBlatt` zum Abhaken, Chat mit Kontext (`Karte/TaviBereiche`); eingehängt 14.12.: Reiseseite (`Reisen/ReiseAnsicht`, neben dem Zahnrad), Ortskarte (`Planer/OrtBlatt`, neben ×), Gruppen-/Reisechat (`Chat/GespraechAnsicht` rechts im Kopf), fremdes Profil (`Profil/FremdesProfil.swift`, Kopf rechts vor ⋯), Tipps zur Ankündigung (`Teilen/AnkuendigenTipps.swift`, Kopf links), Zielseite (`Gemerkt/ZieleSeite.swift` ZielDetail, Kopf rechts, 14.12.); „Reise dorthin geplant“ (zTripsIn) ✅ 14.12. (`ZieleModell.reisenIn`, `ReiseKopf.zielLagen`) |

## 8.4 Offline, Sicherung, Export

| Funktion | Web | iPhone |
| --- | --- | --- |
| Offline-Paket der Reise (04 › 4.9) | `05` · C | ⚠️ Karte ✅ (`Karte/OfflineKarten.swift`), ÖPNV-Linien/Haltestellen/Bezirke ✅ 16.12., Offline-Routing ❌ |
| Ohne Netz: Plan, Standort, Fotospots, Fotos gehen weiter; Upload später | `16b`/`05` · C | ⚠️ App startet ohne Netz (17.12.): Anmeldung aus dem Schlüsselbund, Reisen/Chats/Profile aus dem Firestore-Speicher, Chat-Fotos aus `ChatFotoAblage`; Kopie auf dem Gerät, Original bleibt auf dem Server (Web unverändert). Upload später: Firestore-Schreiben ja, Fotos ❌ |
| Hinweis ohne Netz | Glasinsel oben „Offline“, bei Rückkehr kurz „Wieder online“ (`netIsland`, BEWEGUNG 8 Nr. 6) · `26` | ✅ gleiche Insel an den Hauptseiten (`Haupt/Netz.swift`, Apple `NWPathMonitor`, nur Anzeige) 17.12. |
| Karte ohne Netz | – (Kacheln aus dem Zwischenspeicher bzw. leer) | ✅ abweichend (Ferdinand 17.12.2026): ohne fertige Offline-Karte (der gezeigten Reise oder an der Kartenmitte, `OfflineKarten.deckt`) Karte abgeblendet, in der Mitte „Keine Internetverbindung“ mit Hinweis auf Chats/Pläne und „Offline verfügbar“; Kopfleiste, Tageslinie und Knöpfe bleiben bedienbar. Mit Offline-Karte normale Karte. Prüfen im Simulator: Startargument `-offline` (Firestore nur aus dem Speicher). Test `KarteAblaufTests.testOhneNetzHinweisStattKarte`, Bild `karte-offline` |
| Plan als Datei sichern / Sicherung laden, alle Daten herunterladen | `09` · export/dlall · C | ⚠️ geprüft 16.12.: „Alle Daten herunterladen“ ✅ (`Profil/DatenExport.swift`); Sicherung sichern/laden nur Web, Entscheidung beim Profil-Thread (06 Nr. 3) |
| PDF (04 › 4.9) | `05` · C | ✅ |
| Liste per Link teilen (`#liste=…`) und empfangen | `17` · lkShare/lkCheck · C | ⚠️ teilen ✅, empfangen ✅ per Einfügen des Links (Gemerkt-Suche, Ziele-Feld; 14.12.), direktes Öffnen ❌ (Universal Links) |

## 8.5 Sonstiges, das überall gilt

| Funktion | Web | iPhone |
| --- | --- | --- |
| Live-Aktualisierung (Profilbild, Stories, Entdecken ohne Neuladen) | `08e` · pfWatch/onSnapshot · C | ✅ Listener prüfen |
| Online-Status, „tippt …“, Lesebestätigungen | `08d`/`08c-lesen` · C | ✅ |
| Erst laden, dann zeigen (keine leeren Zwischenstände) | Memory „erst-laden-dann-zeigen“ · C | ⚠️ prüfen |
| Effekte (Tippen gibt nach, Abhaken, Konfetti, Wisch-Fläche gedämpft) | `26` · T | ➖ Apple-Effekte (Formel) |
| Querformat/Laptop: Leiste oben, Seiten neben der Karte | `20`/`22` · T | ➖ (iPhone hoch; iPad später) |

---

## Fehlliste iPhone (Standort/Tavi/Sonstiges) → Haupt-Thread bzw. Standort (pausiert)

1. Tavi-Knopf in den Bereichen mit Sprechblase und Vorschlagsblatt – ⚠️ 14.12. Baustein `TaviKnopf` gebaut (`Karte/TaviBereiche`); eingehängt: Reiseseite + Ortskarte (Planer), Chat, fremdes Profil + Tipps (Profil-Thread), Zielseite (14.12.); „Reise dorthin geplant“ ✅ 14.12.
2. ~~Standort mit Mitreisenden teilen + Privatsphäre-Modus~~ – ✅ (Schalter „Standort teilen“ in den Konto-Einstellungen fehlt noch, Bereich Profil)
3. Universal Links (Mitteilungen, Mails, Listen-Links) – ❌
4. Offline-Paket: Karte ✅ 16.12. (`Karte/OfflineKarten.swift`, je Reise in Reise-Einstellungen, Reiseseite und Geräte-Einstellungen), ÖPNV-Linien/Haltestellen/Bezirke ✅ 16.12.; Sicherung siehe 06 Nr. 3 – ⚠️
5. ~~Person auf der Karte ausblenden~~ – ✅ geprüft 14.12. (`FreundeEinstellungen`, gleiches Feld `hid`)

## Live-Anzeige und Widget (nur iPhone, Ferdinand 21.12.2026: „Mischung 1 + 2“)

| Funktion | Web | iPhone |
|---|---|---|
| Live-Anzeige „Nächster Stopp“ (Sperrbildschirm, Dynamic Island) | — | ✅ `Unterwegs/UnterwegsModell.swift`, Aussehen `apple/YovamoWidgets/UnterwegsAnzeigeWidget.swift`, Logik Kern `UnterwegsAnzeige`. Läuft eine eigene Reise und ist heute noch ein Stopp offen, startet sie beim Öffnen der App. Zeigt Reise · Tag, „Stopp 3 von 6“, nächsten Stopp, geschätzte Wegzeit **vom vorigen Stopp** (keine Ortung), Zeitleiste in der Tagesfarbe (höchstens 7 Punkte), „Danach …“. Ändert sich beim Abhaken/Umplanen, solange die App läuft (kein Push). Endet nach dem letzten Stopp, am nächsten Tag beim Öffnen, beim Abmelden. Weggewischt = heute nicht wieder. Tipp öffnet die Karte an der Reise |
| Widget „Nächste Reise“ (klein, mittel) | — | ✅ `apple/YovamoWidgets/CountdownWidget.swift`, Kern `WidgetReise`. Titelbild der Reise, „Noch 5 Tage“ / „Morgen“ / „Tag 3 von 6“; mittel zusätzlich Zeitraum und „4 von 6 Tagen geplant“. Laufende vor kommender eigener Reise, keine beobachteten. Zählt um Mitternacht selbst weiter; Daten und Bild legt die App im gemeinsamen Ordner ab (App Group `group.com.yovamo.app`), beim Abmelden geleert. Ohne Reise „Keine Reise geplant“ |
