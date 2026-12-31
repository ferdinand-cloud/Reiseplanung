# Fehlerprotokoll

Regel (Ferdinand, 01.11.2026): Erst herausfinden, **warum** ein Fehler aufgetreten ist, und die Ursache hier festhalten. Danach beheben und die Lösung dazuschreiben.
Lehre daraus zusätzlich in einer Zeile in `docs/FALLEN.md` (Bewegung, Effekte, Darstellung), im selben Commit.
Ein Eintrag je Fehler, neueste oben. Felder: Datum · Meldung · Ursache (mit Beleg) · Lösung · Commit/Version · Test.

---

## 31.12.2026 · Web: Fotos gingen verloren, wenn zwei Personen gleichzeitig welche am selben Ort hinzufügten

**Meldung:** Aus der Gesamtanalyse (Teil 2, V12). Mit zwei Personen am Prüfstand nachgestellt: gleichzeitig und mit einer Person ohne Netz blieb nur ein Foto von zweien.
**Ursache:** 1. `merge3` führte `photos` je Ort zusammen, die Liste eines Orts aber nur als Ganzes: Die jüngere gewann. 2. Dabei gefunden: Verschwindet ein Ort aus dem öffentlichen Teil (Haken weg, letztes Foto weg, privat gestellt), kommt der private Teil erst einen Moment später an. In dieser Lücke hielt `acctMerge` den Ort für gelöscht und verwarf die eigene, noch wartende Änderung daran (Notiz, Foto). 3. `addPhotos` legte das Foto in die gerade offene Reise; wer während des Verkleinerns die Reise wechselte, hatte es in der falschen.
**Lösung:** 1. Fotolisten wie `order` zusammenführen: Neues beider bleibt, Gelöschtes bleibt weg. 2. Hinkt `priv/data` hinterher und wartet eine eigene Änderung, führt erst `acctPush` zusammen, dort werden beide Teile gemeinsam gelesen. 3. `addPhotos` nimmt die Reise, in der es begonnen hat.
**Commit/Version:** v1283. **Test:** „Gleichzeitig bearbeitet …“ (erweitert), „Abgleich: privater Teil kommt später an …“.

## 31.12.2026 · Web: Beobachter mit nur einer Reise konnten sie nicht verlassen

**Meldung:** Beim Durchtesten gefunden: Meldung „Reise … verlassen“, die Reise blieb aber stehen, auf dem Server war die Person weiter dabei.
**Ursache:** `leaveTrip` löschte die Reise und rief `save()`, während `S.cur` noch auf sie zeigte (keine andere Reise da). Der Schutz „Beobachter dürfen nichts ändern“ in `save()` hielt das Löschen für eine unerlaubte Änderung und stellte sie aus `BASE` wieder her. Betroffen waren gerade typische Beobachter: Sie haben oft keine eigene Reise.
**Lösung:** Ist es die einzige Reise, wird zuerst der leere Ausgangsplan gesetzt, dann gespeichert.
**Commit/Version:** v1282. **Test:** „Beobachter verlässt seine einzige Reise …“.

## 31.12.2026 · Web: Abgleich dauerhaft „fehlgeschlagen“ nach dem Entfernen aus einer Reise; offenes Profil zog nach dem Annehmen nicht nach; „Angefragt“ unten abgeschnitten

**Meldung:** Beim Durchtesten gefunden (zwei Personen, eine tippt eine Notiz, während die andere sie entfernt).
**Ursache:** 1. `acctApply` behält Reisen mit wartender Änderung (`pend`), damit nichts verloren geht. Nach dem Entfernen lehnen die Regeln diese Änderung aber für immer ab: Die Reise blieb stehen, jeder Abgleich endete rot. 2. Das Profil anderer lud nach eigenen Aktionen neu (`pfoLater`), nicht nach der Antwort der anderen Person. 3. `.pfo-pl span` mit Zeilenhöhe 1 und `overflow:hidden`.
**Lösung:** Fehlt die Reise in der Server-Liste und wird das Schreiben abgelehnt, geht sie auch auf dem Gerät weg (`acctRaus`), mit Hinweis „Du gehörst nicht mehr zur Reise …“ (auch ohne wartende Änderung); `pfoFrUpd` bei jeder Änderung der Freundschaft; Zeilenhöhe 1,35.
**Commit/Version:** v1281. **Test:** „Aus der Reise entfernt …“, „Profil anderer Personen (D1) …“ (erweitert).

## 31.12.2026 · Web: „Sicherung laden“ überschrieb neuere Änderungen aller Mitreisenden; fremde Sicherung legte den Abgleich lahm; „1 Mitglieder“

**Meldung:** Beim Durchtesten gefunden (Sicherung erstellt, zweite Person ändert, Sicherung geladen).
**Ursache:** `importPlan` setzte jede Reise aus der Datei ohne Rückfrage ein. Der Abgleich hielt den alten Stand für neue eigene Änderungen und spielte ihn allen auf. Gehörte die Kennung einer Reise auf dem Server jemand anderem (Datei von einer anderen Person, neues Konto), lehnten die Regeln das Schreiben dauerhaft ab: „Abgleich fehlgeschlagen“ bei jedem Start.
**Lösung:** Gibt es die Reise schon und weicht sie ab, fragt die App mit Datum der Datei; Reisen, bei denen man nur zuschaut, bleiben unberührt; unbekannte Reisen bekommen eine neue Kennung, ohne Fotos (stecken nicht in der Datei) und ohne Veröffentlichung. Dieselbe Datei lässt sich zweimal wählen. Einzahl bei Gruppen.
**Commit/Version:** v1280. **Test:** „Sicherung laden …“.

## 31.12.2026 · Web: Menü „Suchen bei“ springt beim Schließen der Tastatur

**Meldung:** Gesamtanalyse 31.12. (Teil Tempo), Klicktest „Tastatur überall flüssig“ auf einem Rechner rot.
**Ursache:** Beim Verlassen des Suchfelds wird das Menü wieder normal hoch. Dadurch passte `MFRO` es neu ein, obwohl die sichtbare Höhe noch die mit Tastatur war: Das Menü schien nicht zu passen und sprang um 57 px nach oben, dort blieb es. Je nach Schriftmaß ändert sich die Höhe dabei nicht, darum war der Test auf GitHub grün.
**Lösung:** Solange die Tastatur zufährt (`KBSHUT`), wird nicht neu eingepasst.
**Version:** v1279 · **Test:** „Menü mit Suchfeld (31.12.)“.

## 31.12.2026 · Abläufe: Stadtpaket Lissabon seit Wochen rot, Linienkarte einzelner Länder veraltet

**Meldung:** Gesamtanalyse 31.12. (Teil Tempo), keine Meldung von Nutzern.
**Ursache:** 1. Der Sammel-Fahrplan für Lissabon ist beim Anbieter gelöscht (404), der wöchentliche Lauf brach jedes Mal ab. Nach dem Wechsel auf einzelne Quellen (7d09de32) wurden am 31.12. zwischen 18:42 und dem Folgelauf **0 Buslinien und keine Carris-Straßenbahnen** veröffentlicht: Carris liefert `stop_times.txt` unsortiert, das Programm las jede Zeile als eigene Fahrt und verwarf sie. 2. Der Karten-Server lehnt Verbindungen zeitweise mehrere Minuten ab, der Lauf gab sofort auf. Niemand bekam eine Meldung, weil rote geplante Läufe nirgends auffallen.
**Lösung:** 1. Metro, Fertagus und MTS einzeln laden; verstreute Fahrten vollständig sammeln (Gegenprobe Barcelona: sortiert Byte für Byte gleich, gemischt vorher 0, jetzt alle 113 Linien); `schutz()` lässt eine Stadt scheitern, wenn weniger als halb so viele Linien wie bisher herauskommen. 2. Download bis zu fünfmal im Abstand von einer Minute wiederholen. Eine Meldung bei roten Läufen ist als Verbesserung Q2 vorgeschlagen (`docs/analyse-2026-12-31/5-tempo-code.md`).
**Commit:** 7d09de32 und Folge-Commit · **Test:** Lauf der Action.

## 31.12.2026 · Web: zurückgenommene Veröffentlichung blieb öffentlich (ohne Netz oder während des Hochladens)

**Meldung:** Beim Durchtesten gefunden (Prüfstand mit echten Regeln, Flugmodus).
**Ursache:** `recSync` bricht ohne Netz oder bei laufendem Abgleich (`recBusy`) einfach ab und wird erst bei der nächsten Änderung der Reise wieder gestartet. Wer in dem Moment „Zurücknehmen“ oder „Privat“ wählte, dessen Ort stand weiter in `pub`/`recs`. Ebenso der Schalter „Veröffentlichte Orte teilen“: `recWipe` scheiterte ohne Netz still und ließ die Bilddateien in Storage liegen.
**Lösung:** Merker je Konto (`rp-recoffen-…`), abgearbeitet nach dem laufenden Abgleich, bei Netz und nach dem Laden der Reisen; `recWipe` löscht auch die Bilddateien und sagt, wenn es noch nicht ging.
**Commit/Version:** v1278. **Test:** „Öffentlich: Ort für alle freigeben …“ (erweitert).

## 31.12.2026 · Web: private Orte im Listen-Link, Anfrage zum Mitverfolgen unsichtbar, technischer Fehlertext, Offline-Hinweis blass

**Meldung:** Beim Durchtesten gefunden (vier Personen, echte Regeln im Prüfstand).
**Ursache:** 1. `lkShare` nahm alle angezeigten Orte in den Link, auch als privat markierte (die Weltkarte filtert sie in `wmSharePl`, die Listen nicht). 2. `vlWatch` verwirft Anfragen zu Reisen, die noch nicht geladen sind; auf einem neuen Gerät kommen die Anfragen vor den Reisen an, der Horcher meldet sich danach nicht mehr. 3. Zweites Anfragen über denselben Link überschreibt die offene Anfrage, die Regel erlaubt nur Anlegen; angezeigt wurde „PERMISSION_DENIED: evaluation error“. 4. `.offline.isl small` erbte Grau auf Grau; `overflow-wrap` von v1273 trennte Knopftexte mitten im Wort.
**Lösung:** Private Orte bleiben draußen, mit Hinweis; Anfragen werden nach dem Laden der Reisen neu ausgewertet (`VL.neu`); „Deine Anfrage ist schon da“; Farbe geerbt, Knöpfe ohne Trennung.
**Commit/Version:** v1277. **Test:** „Liste per Link teilen: private Orte …“, „Mitverfolgen per Link …“ (erweitert).

## 31.12.2026 · Web: Geplante Orte einer neuen Reise fehlen auf anderen Geräten und bei Mitreisenden

**Meldung:** Beim Durchtesten gefunden: Reise mit 130 Orten angelegt, nach dem Neuanmelden waren nur die 50 abgehakten da.
**Ursache (mitgeschrieben):** Eine neue Reise mit privaten oder noch nicht besuchten Orten geht seit v1094 in zwei Schritten ins Konto: erst die Reise (ohne diese Orte), dann `priv/data` mit allem. Dazwischen kommt der Server-Stand zurück. `pvCombine` ergänzt ihn aus dem eigenen Gerät, er sieht dadurch gleich aus, und `acctMerge` strich die Vormerkung für Schritt 2. Die Orte standen nur auf diesem Gerät, bis man die Reise wieder änderte. Betroffen: Reisen, die schon Orte haben, wenn sie zum ersten Mal hochgeladen werden (ohne Netz geplant, kopiert).
**Lösung:** Fehlt `priv/data` auf dem Server (Antwort da, kein Fehler) und hat die Reise private Teile, wird sie erneut vorgemerkt. Das holt auch ältere Reisen nach, solange ein Gerät sie noch vollständig hat.
**Commit/Version:** v1273. **Test:** „Abgleich: neue Reise mit privaten Teilen …“ (erweitert).

## 31.12.2026 · Web: letzter Standort blieb in beendeten Reisen stehen; Text „Privat sieht nur du“ stimmte nicht

**Meldung:** Gesamtanalyse 31.12. (Teil Sicherheit), keine Meldung von Nutzern.
**Ursache:** 1. `locWipe()` ging nur über `locTargets()`, also die gerade laufenden Reisen. Wer „Standort teilen“ nach der Reise ausschaltete, sie verließ oder entfernt wurde, ließ den letzten genauen Punkt in `trips/{id}/loc` liegen. 2. „Privat“ heißt seit jeher „nur Mitreisende“ (so steht es an jedem Schalter), die Datenschutz-Seite sagte „nur du“. 3. `cmResync` schrieb beim Verschieben zwischen `comments` und `pcomments` ohne `cby`/`on`.
**Lösung:** Ausschalten löscht in allen geteilten Reisen, Verlassen und Entfernen löscht den Eintrag vorher (`locWeg`); Texte in App und Datenschutzerklärung richtiggestellt; Felder werden mitgenommen.
**Commit/Version:** v1272. **Test:** „Privatsphäre-Modus löscht den letzten Standort …“.

## 31.12.2026 · Web: Abrechnung mit mehreren Ausgaben abgeschnitten, hängt ohne Netz, hakt falsche Zahlung ab

**Meldung:** Beim Durchtesten gefunden (drei Personen, zwei Gäste, USD, Flugmodus).
**Ursache:** 1. `.kst-card` ist ein Flex-Behälter; die Inseln haben `overflow:hidden`, also Mindesthöhe 0, und wurden ab etwa fünf Ausgaben zusammengedrückt statt zu scrollen (Gesamtkosten halb weg). Unter dem Knopf liefen Zeilen durch den Innenabstand der Karte. 2. Firestore bestätigt Schreiben erst, wenn der Server antwortet: Ohne Netz blieb „Speichert …“ für immer stehen. 3. „Begleichen“ merkte sich die Zeilennummer. Nach „Als bezahlt markieren“ rückte die nächste Zahlung auf diese Nummer und war vorgewählt; ein zweiter Tipp hakte sie ab. 4. `kosten/_cfg` wurde ganz geschrieben: Kurs, Gast oder PayPal-Name von zwei Personen gleichzeitig überschrieben sich. 5. Kurse blieben beim Wechsel der Reisewährung stehen und galten dann für die falsche Währung. 6. Bei „Gleich“ stand „×“ statt der Währung hinter dem Betrag.
**Lösung:** Inseln `flex:none`, Fläche unter dem Knopf gedeckt; `kstWeiter` wartet ohne Netz nicht auf den Server; Auswahl nach „wer|an wen|Betrag“ und sofort geleert; nur geänderte Felder mit `merge`; Kurse werden umgerechnet oder neu erfragt.
**Commit/Version:** v1270. **Test:** „Abrechnung mit vielen Ausgaben …“.

## 31.12.2026 · Web: neue Fotos anderer als kaputtes Bild, offener Ort zeigt Änderungen anderer nicht, @-Liste „Niemand mit diesem Namen“

**Meldung:** Beim Durchtesten mit zwei Personen und Beobachter gefunden.
**Ursache:** 1. Die Reise nennt ein neues Foto sofort, die Datei folgt erst nach dem Hochladen und nach dem Bereich „Text zu den Fotos“. Wer in dieser Zeit hinsah, bekam ein gestreiftes Bild mit „liegt nur auf dem Gerät“ und musste „Erneut laden“ antippen; auch das Titelbild in der Kopfzeile blieb leer. 2. `acctApply` zeichnete nach einem neuen Stand alles neu, nur den offenen Bereich des Orts nicht. 3. `personName` lädt Namen beim ersten Bedarf nach; war die @-Liste schon offen, blieb sie auf dem leeren Stand.
**Lösung:** 1. `phSpaeter`: Fotos von heute sieht die App nach 5 s bis 1 min selbst noch einmal nach (höchstens achtmal), der Hinweis heißt solange „wird gerade hochgeladen“. 2. `jpFremd` zeichnet den offenen Ort neu, wartet aber, solange jemand tippt oder ein Menü offen ist; angefangener Kommentar bleibt. 3. Liste zeigt „Namen werden geladen …“ und füllt sich, sobald der Name da ist.
**Commit/Version:** v1267. **Test:** „Fotos anderer laden von selbst …“.

## 31.12.2026 · Web: Nach dem Abmelden blieben Daten des Kontos auf dem Gerät

**Meldung:** Gesamtanalyse 31.12. (Teil Sicherheit), keine Meldung von Nutzern.
**Ursache:** `acctLocalClear()` löschte nur die Reisen. Suchverlauf, Chat-Entwürfe, Reiseliste mit E-Mail-Adressen, Ordner, Highlights, Fotos in der Gerätedatenbank und der Zwischenspeicher von Firestore kamen später dazu und blieben liegen. Suchverlauf und „Gefällt mir“ hingen nicht am Konto und erschienen beim nächsten angemeldeten Konto.
**Lösung:** `acctGeraetLeeren()` räumt beim Abmelden und beim Löschen auf; der Firestore-Speicher wird beim nächsten Start geleert (Merker `rp-raus`, nur wenn alles übertragen war). Geräte-Einstellungen und noch nicht hochgeladene Fotos bleiben.
**Commit/Version:** v1266. **Test:** „Abmelden gibt das Gerät frei …“.

## 31.12.2026 · Konto löschen ließ persönliche Daten stehen; Abend-Mitteilungen übersprangen die neuesten Reisen

**Meldung:** Gesamtanalyse 31.12. (Teil Sicherheit und Daten), keine Meldung von Nutzern.
**Ursache:** 1. `abraeumen()` und `acctWipe()` kannten nur die Sammlungen vom Oktober. Lesestände, Chat-Einstellungen, „Fotos mit mir“, Blockierliste, Stories, Highlights und die private Sammlung `users/{ich}` kamen später dazu und blieben stehen. 2. `beobachterAbend` fragte mit `limit(500)` ohne Sortierung, Firestore liefert dann die ältesten zuerst. 3. Push bei Ankündigung und Tipp nahm den Namen aus dem Eintrag statt aus dem Profil.
**Lösung:** 1. Der Server räumt alles ab, die Web-App ruft jetzt dieselbe Function wie die iPhone-App auf und räumt nur noch selbst ab, wenn der Server nicht erreichbar ist. Fremde Einladungen zieht der Server nur bei bestätigter Adresse zurück. 2. Seitenweise, neueste zuerst. 3. Name aus dem Profil; Push nur an echte Push-Dienste und höchstens 8 s Wartezeit. Dazu `pubVergleich` nur noch bei etwa jeder 20. Speicherung (Ferdinand 19.12., D2).
**Commit/Version:** v1265, Server nach der nächsten Freigabe. **Test:** Servertests „Abräumen …“, „Stichprobe …“, Push-Dienste; Klicktest „Konto löschen: Web-App nutzt den Server“; Abräumen zusätzlich im Firestore-Emulator gelaufen.

## 31.12.2026 · Web: Bildadressen und Kennungen anderer Personen ungeprüft in der Darstellung

**Meldung:** Gesamtanalyse 31.12. (Teil Sicherheit), keine Meldung von Nutzern.
**Ursache:** Texte liefen überall durch `esc()`, Bildadressen, Reaktionen, Kennungen, Farben und die Währung dagegen nicht: Sie galten als „von der App erzeugt“, kommen aber aus Dokumenten, die andere Personen schreiben.
**Lösung:** Neue Funktion `imgQ()` für jede Bildadresse (`src`, `href`, `url(…)`): Sonderzeichen entschärft, fremde Internet-Adressen werden nicht geladen. `tripRein()` bereinigt Kennungen und Farben einer Reise beim Einlesen (`normTrip`), Freitext bleibt unverändert. `cvPastel()` nimmt nur Farbwerte, `kstRein()` prüft Währung und Tag, `esc()` entschärft auch `'`.
**Commit/Version:** v1263. **Test:** „Fremde Inhalte: Bildadressen, Reaktionen, Kennungen und Farben brechen nie aus der Darstellung aus“; dazu ein Suchlauf mit präparierten Daten über alle Anzeigefunktionen.

## 31.12.2026 · Beobachter-Hinweis unter Griff und ×, Reisepass zählt zu wenige Länder, „@“ als Anfangsbuchstabe

**Meldung:** Beim Durchtesten gefunden.
**Ursache und Lösung:** 1. Auf dem Telefon stand „Du beobachtest diese Reise …“ als Kasten vor der ersten Zeile des Tagesplans; diese hält den Platz für Griff und × frei, der Kasten nicht. Jetzt steht „Nur ansehen und kommentieren“ in dieser ersten Zeile (Laptop unverändert). 2. `ppTrips` nahm je Reise nur das Land des ersten Ziels, der Profilkopf alle: Bei einer Rundreise standen auf derselben Seite zwei verschiedene Zahlen. Jetzt zählen alle Ziele; solange die Länder laden, steht keine „0“. 3. `kstInit` nahm das erste Zeichen von „@name“.
**Commit/Version:** v1262. **Test:** „Beobachter-Hinweis liegt neben dem × …“.

## 31.12.2026 · Web: Fehlerseite des Servers ersetzt die App, totes Netz lässt sie weiß
**Meldung:** Gesamtanalyse Teil 5.
**Ursache (nachgestellt mit echtem Service Worker):** `sw.js` speicherte jede Antwort auf die App-Seite, auch eine Fehlerseite (503). Sie erschien statt der App und blieb auch offline stehen. Antwortete der Server gar nicht (volles, aber totes Netz), wartete die Seite ohne Grenze weiß. Neue Versionen übernahmen bis zu 10 Minuten alte Dateien aus dem Browser-Speicher; `tz-lookup.js` und die PDF-Anzeige fehlten offline auch nach Benutzung.
**Lösung:** Nur gute Antworten speichern, bei Serverfehler oder nach 4 s ohne Antwort die gespeicherte App zeigen, beim Einrichten einer Version beim Server nachfragen (`no-cache`, unverändert = 304), Zeitzonen und PDF-Anzeige nach dem ersten Laden behalten.
**Commit/Version:** v1261. **Test:** „Offline 31.12.“ (erster Klicktest, in dem der Service Worker wirklich läuft).

## 31.12.2026 · iPhone: Gesamtanalyse, im Code gefundene Fehler

**Meldung:** Analyse-Auftrag Ferdinand 31.12. (Bericht `docs/analyse-2026-12-31/2-iphone-app.md`). Am Gerät nicht nachgestellt, wo nicht anders vermerkt.
1. **Nach Abmelden und Anmelden mit demselben Konto blieben Freunde, Stories, Mitteilungen, Ziele, Ankündigungen und die Liste blockierter Personen stehen; die Ortung für Mitreisende lief weiter.** Ursache: Firestore beendet Horcher beim Abmelden, die Modelle starteten für dasselbe Konto nicht neu; aufgeräumt wurde nur auf einem von mehreren Wegen. Lösung: `Konto/KontoAufraeumen.swift` am Auth-Horcher. Test `KontoAufraeumenTests`.
2. **Chat etwas hochgeschoben, Tastatur auf: Nachricht hinter dem Feld** (Nachtlauf 26.–31.12. rot, `testProbeHochgeschoben`). Ursache: Ziel aus dem geschätzten Ende gerechnet. Erster Versuch „Stelle plus Tastaturhöhe“ (b577468) machte es im Oberflächentest schlechter (rund 350 statt 30 pt daneben, dazu `testProbeNachScrollenOben` rot), weil iOS 26 die Tastatur doppelt zählt. Lösung: einmal mitfahren, danach an der gemessenen Lage der Nachricht ausrichten. Test `ChatTastaturAnkerTests`, beide Proben.
3. **Reisen des alten Kontos konnten nach dem Abmelden wieder ins Widget geschrieben werden** (abgebrochene Aufgabe schrieb trotzdem). Lösung: vor dem Schreiben auf Abbruch prüfen (`UnterwegsModell.widgetAblegen`).
4. **Profil einer Person lud nach einem Lesefehler nie wieder; Stories, Highlights, Empfehlungen und Abos verschwanden bei einem Lesefehler.** Lösung: Horcher freigeben und nach 1 Minute neu versuchen (`ProfilLader`), sonst letzten Stand behalten.
5. **Speichern gescheitert: Änderung von Mitreisenden, die währenddessen ankam, verschwand wieder.** Lösung: zurück auf den Server-Stand (`ReiseModell.zuruecknehmen`).
6. **Eine unsinnige Zahl, Lage oder Kennung in fremden Daten beendete die App** (Chat-Nachricht mit riesiger Zahl oder „nan“, Breite über 90°, Kennung mit „/“ oder leer; mit einer präparierten Nachricht bei jedem Öffnen des Chats). Ursache: `Int(Double)`, `document("a/b")` und MapLibre brechen dabei ab. Lösung: `Int(sicher:)`, `Kennung.gueltig`, `Lage.gueltig` (Kern `SichereZahlen.swift`); doppelte Kennungen mit `uniquingKeysWith`. Test `SichereZahlenTests`.
7. **Navigation: Nach der ersten Ansage blieb Musik leise und ein Podcast angehalten, bis die Navigation endete.** Ursache: Ton-Sitzung blieb aktiv. Lösung: nach jeder Ansage freigeben (`NavigationModell.ansageFertig`).
8. **Navigation mit dem Auto: Neu berechneter Weg führte über Maut/Autobahn, obwohl an der Etappe „meiden“ steht.** Ursache: Unterwegs ist die Vorschau zu, die Option wurde nur dort gelesen. Lösung: Ziel der Führung nehmen. Dazu: Weg eines schon beendeten Ziels wird nicht mehr übernommen, zwei Weg-Anfragen gehen nie gleichzeitig hinaus.
9. **Live-Anzeige: Eine von iOS nach 8 Stunden beendete Anzeige konnte mit altem Stand neben der neuen stehen.** Lösung: beim nächsten Öffnen wegräumen (`LiveAnzeigen.abgelaufeneWegraeumen`).
10. **Karte: Tippen oder Halten bei offenem Bereich blieb ohne Wirkung, das Blatt kam erst nach dem Schließen.** Betraf markierten Punkt, Sammelliste, Leihrad, Bezirk, Flug, Freunde, bei offener Ortskarte auch Orte der Grundkarte und Haltestellen. Ursache: SwiftUI zeigt an derselben Ansicht nur ein `.sheet`, das zweite wartet. Lösung: alle Blätter der Karte öffnen über `mitPlatz` (macht erst Platz) und holen den Bereich beim Schließen zurück. Test `testMarkierenBeiOffenemBereich`.
11. **Karte: Weg und Dauer fehlen bis zum Neustart, wenn sie einmal ohne Netz geladen wurden.** Ursache: Gescheiterte Wege galten dauerhaft als erledigt (`fehlgeschlagen`). Lösung: Merkliste leeren und neu laden, sobald das Netz wieder da ist.
12. **Offline-Karte „Aktualisieren“ ohne Netz löschte die vorhandene Karte.** Ursache: Das alte Paket wird vor dem Laden entfernt. Lösung: Ohne Netz ist „Aktualisieren“ gesperrt („Geht nur mit Internet“), das Paket bleibt.
13. **Neue Reise ohne Netz: „Wird angelegt …“ ohne Ende, nach dem Beenden der App Reise ohne Ziele und Orte.** Ursache: `ReiseSpeicher.anlegen` wartete auf die Serverantwort zum ersten Teil, bevor der zweite (`priv/data`) vorgemerkt war. Lösung: beide Teile sofort nacheinander vormerken; ohne Netz nicht warten.
14. **„Einladung hat nicht geklappt“ war nie zu sehen.** Ursache: Die Meldung hing an dem Bereich, der sich im selben Moment schloss. Lösung: erst Meldung, bei OK weiter zur Reise.
15. **Dunkelmodus: weiße Schrift und Haken auf hellem Akzent, Symbol im Umschalter Planen/Unterwegs unsichtbar.** 20 Stellen (Filter, Tageswahl, Personenwahl, Story, Ankündigen, Platzhalter, Karte). Lösung: `Farbe.aufAkzent` bzw. `systemBackground`. Test `DunkelmodusKontrastTests`.
16. **Verbindungen (ÖPNV): Uhrzeiten in der Zeitzone des iPhones.** Für New York stand von Deutschland aus 15:00 statt 09:00. Dazu fragte die App im Sommer und abseits des Längengrads bis zu 2 Stunden daneben. Lösung: Zeitzone der Haltestelle (`tz`) lesen, damit anzeigen und bei grober Abweichung einmal genau nachfragen. Test `OEPNVTests.ortszeit`. Die Web-App zeigt richtig an, fragt aber weiter grob ab (im Bericht).
17. **Einstellung „Meilen“ galt nicht in Kartensuche, Orts-Karte, Leihrad, ÖPNV-Fußweg und Chat.** Lösung: dort ebenfalls `Einheiten.meilenText`.
18. **Tavi: Antwort doppelt, wenn gleich nach dem Senden der Verlauf geöffnet wurde; halbe Antwort gespeichert bei „Neuer Chat“.** Lösung: laufende Antwort fertigstellen und nicht erneut anhängen.
19. **Einstellungen: Text „Push kommt mit dem Apple-Entwicklerkonto“ war überholt.** Push läuft seit 16.12.; Text angepasst.
20. **Story: „Gesichter unscharf“ und sofort „Fertig“ gab das Foto mit erkennbaren Gesichtern aus.** Ursache: Die Ausgabe wartete nicht auf die Neuberechnung. Lösung: vor der Ausgabe mit dem letzten Stand rechnen (`StoryBearbeiten.abschliessen`).
21. **Abrechnung: Ausgabe mit ungleicher Aufteilung geöffnet und gespeichert = Aufteilung verloren.** Ursache: `onChange` auf Art und Zahler feuerte auch beim Laden. Lösung: nur bei Bedienung (`Binding`). Test `Pruefung1231Tests.ausgabeBehaeltAufteilung`.
22. **Flug, Unterkunft, Ankündigung: „Bis“ konnte vor „Von“ liegen.** Ursache: `DatePicker(in: von...)` passt den Wert nicht selbst an. Lösung: nachziehen.
23. **Chat, nicht gesendete Nachricht: weiße Schrift im hellen Modus.** Lösung: `Farbe.text`.
24. **Fotogalerie auf der Beobachter-Karte öffnete als Blatt statt als Vollbild.** Test `galerieImmerVollbild`.
25. **Highlight bearbeiten, wenn Original oder Reise gerade nicht lädt: Speichern nahm die Fotos heraus.** Lösung: Hinweis, kein Speichern.
26. **Reisen nachtragen (Liste): nach einem Teilfehler legte der zweite Versuch schon angelegte Reisen doppelt an.** Lösung: angelegte Zeilen abhaken.
27. **Reise-Story auf der Beobachter-Karte: „Tag ansehen“ tat nichts.** Lösung: nur zeigen, wenn es ein Ziel gibt.
28. **Reise-PDF: lange Tagebücher abgeschnitten; Name eines privaten Orts als „Highlight“ sichtbar, obwohl Privates ausgeschlossen war.** Lösung: Text auf Seiten verteilen, Privates auch dort ausblenden. Test `pdfTextGehtNichtVerloren`.
29. **Feedback: „Danke!“ war nie zu sehen** (das Leeren des Felds löschte die Meldung). **Freundesgruppe: zweiter Tipp auf „Fertig“ legte sie doppelt an; vor dem Laden der Freunde geöffnet, speicherte „Fertig“ sie leer.** Lösung: feste Kennung, Sperre, Mitglieder erst filtern, wenn die Freunde da sind.
30. **Profil einer anderen Person aus Chat oder Entdecken: Tipp auf eine gemeinsame Reise ohne Wirkung.** Ursache: kein Ziel für `ReiseKopf` in diesen Stapeln. Lösung: eigenes Ziel in `profilZiele`. Ebenso im Chat, der über den Hinweis oben geöffnet wurde: Kontaktkarte und Mitglieder ohne Wirkung, „Chat löschen“ ließ die Seite offen. Test `gemeinsameReiseHatEinZiel`.
31. **Reise-Einstellungen zeigten E-Mail-Adressen statt Benutzernamen; Hinweise „Ändern geht vorerst in der Web-App“ waren überholt.** Lösung: Name, sonst E-Mail (wie Web); „Ändern geht nur für Mitreisende“.
32. **iPhone: Bearbeiten zwei Personen gleichzeitig denselben Ort, Tag oder die Unterkünfte, ging eine Änderung verloren.** Ursache wie im Web (Eintrag darunter, v1260): Der Abgleich verglich nur ganze Einträge. Lösung: `ReiseAbgleich.felder`/`liste` wie `mergeFeld`/`mergeListe`. Dazu Fotos: Fügten zwei gleichzeitig Fotos am selben Ort hinzu, verschwanden die der einen aus der Reise (im Web noch offen). Tests Kern `gleichzeitigBearbeitetBleibtBeides`, `fotosBeiderPersonenBleiben`.
33. **Begleichen: „Als bezahlt markieren“ konnte die falsche Zahlung treffen.** Ursache: Die Auswahl merkte sich den Platz in der Liste; trug jemand anderes währenddessen etwas ein, stand dort eine andere Zahlung. Lösung: Auswahl nach Inhalt (`Ueberweisung.kennung`). Tests Kern `auswahlTrifftDieselbeZahlung`, App `begleichenWaehltNachInhalt`.
34. **Leihrad: Nach schnellem Wechsel der Stadt blieb „sucht …“ stehen oder die Zahlen fehlten.** Ursache: Die Suche des vorigen Orts setzte den Zustand nicht zurück, und die Abfrage des neuen wurde abgewiesen, solange die alte lief. Lösung: Zustand beim Wechsel zurücksetzen, Abfrage nachholen. Durchsicht, am Gerät nicht nachgestellt.
35. **Gelöschte Mitteilungen kamen nach dem nächsten Start als ungelesen zurück; jeder Start las alle Kommentare seit der Installation neu.** Ursache wie im Web (v1261): kein Merker für Gelöschtes, „Kommentare neuer als“ blieb beim ersten Start stehen. In der iPhone-App betraf es alle Arten (auch Markierungen, Ankündigungen, Tipps). Lösung: gelöschte Kennungen merken (höchstens 300), Älteres als die 100 behaltenen nicht wieder aufnehmen, Merker zieht mit (neuester Kommentar minus ein Tag). Test Kern `geloeschteKommenNichtWieder`.
36. **Reisen, Freunde, Kommentare, offener Chat, Abrechnung und Ankündigungen blieben nach einem einzigen Lesefehler bis zum Neustart stehen; bei Reisen verschwanden dabei die privaten Teile aus der Ansicht.** Ursache: Ein Firestore-Horcher ist nach einem Fehler tot (im Web v1261 behoben, `fbHorch`); am iPhone meldeten sich nur Chat-Liste und Online-Stand neu an. Lösung: `App/DauerHorcher.swift` (`.dauerhaft { … }` statt `.addSnapshotListener { … }`: neue Anmeldung nach 15 s bis 5 min, höchstens fünfmal, Server-Stand setzt zurück); der zuletzt geladene Stand bleibt stehen. Tests `DauerHorcherTests`.
37. **VoiceOver: Beim Veröffentlichen hatten die Fotos in der Auswahl keinen Namen.** Lösung: „Foto 2 von 5“, gewählt wird angesagt.
38. **Reisepass zählte bei Rundreisen nur das Land des ersten Ziels**, der Profilkopf alle (zwei Zahlen auf derselben Seite); die übrigen Länder blieben auf der Kugel grau. Gleicher Fehler wie im Web (v1262). Lösung: `PassSiegel.alleCc`. Test `rundreiseZaehltAlleLaender`.
39. **Zeitraum im Chat und bei Ankündigungen:** „31.–31. Dez.“ für einen einzelnen Tag, „30.–2. Dez.“ für 30.12.2026 bis 2.12.2027, „Mai.“ mit Punkt. Lösung wie Web (v1259). Test `KommentareTests.zeitraum`.
40. **Nach dem Abmelden blieben Suchverlauf der Karte, Tavi-Chats, Chat-Entwürfe, „Gefällt mir“ und die E-Mail aus „Passwort vergessen“ auf dem Gerät** und erschienen teils beim nächsten Konto (Web v1266). Lösung: `KontoAufraeumen.geraetLeeren`. Foto- und Firestore-Speicher bleiben (Bericht V9). Test `persoenlichesAufDemGeraetGehtBeimAbmelden`.
41. **Abrechnung ohne Netz: „Speichert …“ ohne Ende** (Web v1270). Lösung: `AbrechnungModell.weiter` wartet höchstens 2,5 s, eine spätere Ablehnung kommt als Meldung; Belegfotos ohne Netz mit klarem Hinweis.
42. **Abrechnung, Einstellungen:** gleichzeitige Änderungen überschrieben sich; nach Wechsel der Reisewährung galten die alten Kurse für die falsche Währung; getippter Gast ohne „Hinzufügen“ ging mit „Fertig“ verloren; eingefügte PayPal-Adresse ergab einen falschen Link. Lösung: `Konfig.aenderungen`, `waehrungWechseln`, `paypalName`. Tests Kern `einstellungenNurGeaendertes`, `waehrungWechselRechnetUm`, `paypalNameAusAdresse`.
43. **Neues Foto anderer blieb als leere Fläche stehen**, wenn man vor dem Ende ihres Hochladens hinsah (Web v1267). Lösung: `FotoFlaeche` sieht bis zu sechsmal selbst nach.
44. **VoiceOver las Meldungen unten nicht vor.** Lösung: Ansage in `UntenMeldung`.
45. **Liste oder Ziel per Link teilen nahm auch private Orte mit** (Web v1277, dort nur die Liste). Lösung: `Sichtbarkeit.fuerLink`. Test `linkOhnePrivateOrte`.
46. **Zurückgenommene Veröffentlichung konnte öffentlich bleiben**, wenn das Netz in dem Moment weg war (Web v1278). Lösung: Löschen sofort vormerken, Firestore holt es nach (`SichtbarkeitAbgleich.empfehlungWeg`).
47. **Tipps von Freunden: der blaue Knopf „Merken“ war leer** (Simulator-Bild iPhone SE, hell und groß). Ursache: `Label` im Listen-Knopf zeigte nur das Symbol, blau auf blau. Lösung: Symbol und Text einzeln, Schrift `aufAkzent`.
48. **Text lag auf Text unter der Hauptaktion** in „Reise ankündigen“ (auch bei normaler Schrift) und „Konto erstellen“ (große Schrift). Ursache: `safeAreaInset` ohne Grund. Lösung: vorhandener Baustein `hauptAktionUnten`.
49. **Kacheln „Neues Ziel“ und „Liste importieren“:** zweizeiliger Text klebte links am Rand. Lösung: mittig, mit Abstand.
50. **VoiceOver las Symbolnamen vor („building.columns“).** Lösung: `SymbolKreis` ist für VoiceOver Schmuck.
51. **Meldungen stimmten nicht.** „Eingeplant“, „gelöscht“, „zurück in Gemerkt“ und „Reihenfolge geändert“ kamen im Tagesplan auch nach gescheitertem Speichern; ein Fehler beim Weiterleiten hieß „hatten sie schon“ und sperrte den zweiten Versuch; ein gescheiterter Upload hieß „nicht lesbar“; „Gesichter“ sagte nicht, wenn keines erkannt wurde. Lösung: `reiseAendern(… danach:)`, `weiterleitText`, eigene Zählung, Zahl der erkannten Gesichter. Tests `weiterleitenSagtWasGeschah`, `erfolgErstNachDemSpeichern`.
52. **Geteilte Ankunft mit Bahn oder Bus stand beim Empfänger als „zu Fuß“.** Ursache: gesendet wurde die zuletzt gewählte Wegart. Lösung: `Navigation.geteilteArt`. Test `geteilteAnkunftNenntBahn`.
53. **Dunkelmodus: weißes Netz aus Hausumrissen über der ganzen Karte, Straßennamen kaum lesbar** (Simulator-Bild, Web genauso). Ursache: abgedunkelt wurde nur die Füllung der Häuser, der Umriss blieb hellgrau. Lösung: Umriss `#45433E` in `KartenFarben` und `darkenStyle`. Tests `dunkelOhneHelleReste`, Klicktest „Karte dunkel“.
54. **Dunkelmodus: Kopf der Chat-Info blieb hellgrün, Uhrzeit und „4 Mitglieder“ unlesbar.** Lösung: Farbe dort nur zu 35 % wie im Web.
55. **VoiceOver las im Tagesrückblick „Schlafenszeit“** vor dem Namen der Unterkunft. Lösung: Symbol heißt „Unterkunft“.
**Commit/Version:** Zweig `iphone/pruefung-1231`.

## 31.12.2026 · Web: Kommentare, Freunde und offener Chat bleiben nach einem Fehler stehen
**Meldung:** Gesamtanalyse Teil 5.
**Ursache:** Ein Firestore-Horcher ist nach einem Fehler tot. Seit 25.12. meldeten sich nur Chat-Liste, Lesestellen und Chat-Einstellungen neu an, alle anderen nicht.
**Lösung:** Gemeinsame Funktion `fbHorch` (nutzt `fbNeu`: 15 s bis 5 min, höchstens fünfmal, Server-Stand setzt zurück) für Kommentare, eigenes Profil, Freunde, private Reiseteile und den offenen Chat.
**Commit/Version:** v1261. **Test:** „Horcher 31.12.“.

## 31.12.2026 · Web: gelöschte Mitteilungen kommen beim nächsten Start wieder

**Meldung:** Gesamtanalyse Teil 5 (kein Hinweis von Ferdinand).
**Ursache (nachgestellt):** Der Merker `rp-ntcm-…` („Kommentare neuer als“) wurde beim ersten Start gesetzt und nie weitergezogen. Jeder Start las alle Kommentare gemeinsamer Reisen seit damals neu; `ntAdd` erkannte Doppelte nur an den noch vorhandenen Einträgen. Gelöschte (und ab 100 Einträgen auch alte) Mitteilungen erschienen deshalb erneut als ungelesen. Dazu blieb nach einer Ablehnung der zweite Hörer (private Kommentare) offen.
**Lösung:** Merker zieht mit (neuester Kommentar minus ein Tag), gelöschte Kennungen werden gemerkt (`NT.del`, höchstens 300), Älteres als die 100 behaltenen wird nicht wieder aufgenommen, beide Hörer enden gemeinsam.
**Commit/Version:** v1261. **Test:** „Mitteilungen 31.12.“. Die iPhone-App zieht den Merker ebenfalls nicht mit (`Mitteilungen.swift`, `seit`), an den iPhone-Thread gemeldet.

## 31.12.2026 · Web: Abgleich wiederholt sich nach einem Fehler immer öfter

**Meldung:** Gesamtanalyse Teil 5.
**Ursache (nachgestellt):** Jeder fehlgeschlagene Abgleich startete eine eigene 15-Sekunden-Wiederholung, jede weitere Eingabe eine zusätzliche. Scheiterte eine Reise, wurden außerdem die zusammengeführten Stände der anderen weder gespeichert noch gezeigt. Beim Setzen der Ortszeit (`tzo`) lief jeder erste Abgleich doppelt, weil der Vergleichsstand mit verändert wurde.
**Lösung:** Ein einziger Zeitgeber mit wachsendem Abstand (15 s bis 5 min), jede Reise wird für sich abgeschlossen, `tzo` kommt in eine Kopie.
**Commit/Version:** v1261. **Test:** „Abgleich 31.12.“.
## 31.12.2026 · Zwei Personen bearbeiten gleichzeitig denselben Ort oder Tag: eine Änderung ging verloren

**Meldung:** Beim Durchtesten gefunden (zwei angemeldete Personen, Firebase-Emulator).
**Ursache:** `merge3` verglich nur ganze Einträge. Änderte A die Adresse und B die Art desselben Orts, oder schrieb A Tagebuch und B wählte das Highlight des Tages, gewann der spätere Eintrag ganz. Unterkünfte, Flüge und Listen sowie `pubP`/`pubA`/`pubItem` wurden sogar als Ganzes verglichen: zwei gleichzeitig angelegte Hotels, eins war weg.
**Lösung:** `mergeFeld` (je Feld), `mergeListe` (je Kennung), `pubItemM`. Echter Konflikt am selben Feld: der jüngere Stand gewinnt wie bisher. Offen: gleicher Tagebuchtext von zwei Personen, Ziele (`orte`) und die iPhone-App (gleiche Schwäche im Kern).
**Commit/Version:** v1260. **Test:** „Gleichzeitig bearbeitet …“.

## 31.12.2026 · Vier Fehler aus dem Funktionsdurchgang der Web-App (Gesamtanalyse Teil 1)

**Meldung:** Beim Durchtesten gefunden (Prüfstand mit Firebase-Emulator, mehrere Personen gleichzeitig), nicht von Ferdinand gemeldet.
**1 · Rückgängig löschte Änderungen anderer.** Ursache: `undo` setzte den ganzen alten Stand aller Reisen wieder ein. Kam in den 5 Sekunden eine Änderung einer Mitreisenden Person an, galt ihr Fehlen danach als eigene Löschung und ging auch zu ihr. Nachgestellt: Notiz von Person B weg, bei beiden. Lösung: `undoRun` nimmt nur die eigene Aktion zurück (Dreiwege-Abgleich `merge3` mit dem Stand direkt nach der Aktion).
**2 · ÖPNV-Zeiten außerhalb New Yorks.** Ursache: `extWhen` schätzte die Zeitzone nach dem Längengrad (Paris im Sommer 2 Std. daneben, Lissabon im Sommer 2 Std., Delhi 0,5 Std.), und „jetzt“, „Abfahrt jetzt“ und die Vorgabe der Abfahrtszeit rechneten mit der Uhr in New York (`nyNow`). `todayKeySafe` (Profil, Reisepass, Jahresrückblick) nahm ebenfalls das New Yorker Datum, in Europa galt also bis 6 Uhr früh der Vortag. Lösung: `ptTz`/`ptNow` nehmen die Zeitzone am Ort (tz-lookup.js) samt Sommerzeit; `todayKeySafe` = Gerätedatum.
**3 · Startbild für Beobachter: „Jemand ist in Lissabon“ ohne Knopf „Nachricht“.** Ursache: Name und Freundschaft kommen erst nach dem Öffnen vom Server, der Bereich wurde nicht neu gezeichnet. Lösung: `stsRedo`. Beim ersten Besuch steht nicht mehr „seit deinem letzten Besuch“.
**4 · Koffer auf „Noch keine eigene Reise erstellt“ angeschnitten.** Ursache: Klasse `nt-ic` gehört auch dem 32-px-Kreis der Mitteilungen. Lösung: Maße dort zurückgesetzt. Dazu `rangeLabel`: gleicher Monat in verschiedenen Jahren und einzelne Tage („31.–31. Dez.“) richtig.
**Commit/Version:** v1259. **Test:** „Rückgängig nimmt nur die eigene Aktion zurück …“, „ÖPNV-Zeiten in der Ortszeit des Orts …“, „Startbild für Beobachter …“.

## 25.12.2026 · iPhone: Story nach „Teilen“ nicht zu sehen, dadurch doppelt hochgeladen

**Meldung:** Ferdinand 25.12. (Build 1005), Wortlaut im Eintrag „Teil Web“ darunter.
**Ursache (aus dem Code, nicht am Gerät nachgestellt):** 1. `teilen()` lud auf dem Formular hoch und rief danach nur `dismiss` auf; das gehört zur Rasterseite unter dem Formular. Eine Erfolgsmeldung gab es nicht, aus Profil und Chat ist keine Stories-Leiste zu sehen, und der eigene Kreis zeigt nur einen Ring. 2. Jeder Versuch bekam eine neue Kennung, `teilen()` war gegen einen zweiten Aufruf nicht gesperrt, und `batch.commit()` wartet ohne Netz still und schreibt später doch: zweiter Versuch = zweite Story. 3. Bei Fehler oder App-Ende war der Entwurf weg.
**Lösung:** „Teilen“ legt die Story mit fester Kennung auf dem Gerät ab und schließt sofort; `StoryHochladen` lädt im Hintergrund hoch und zeigt den Zustand am eigenen Kreis und als Meldung (siehe `docs/funktionen/06-profil-konto.md` 6.7). Geschrieben wird in einer Transaktion, die eine schon angekommene Story als Erfolg erkennt. Nach 45 s ohne Fortschritt „Nicht geteilt“, Weiterschicken bei Netz, App vorn und Neustart. Fällt der Horcher auf eigene Stories aus, bleibt der letzte Stand stehen.
**Commit/Version:** Zweig `iphone/story-teilen`. **Test:** Kern `StoryPostausgangTests`, `StoryHochladenTests`, Oberfläche `ProfilAblaufTests.testStoryTeilenZeigtFortschrittUndErfolg`, `…FehlerUndErneut`. Am Gerät noch zu prüfen. Schon doppelt geteilte Stories bleiben unangetastet.

## 25.12.2026 · iPhone: per @Sticker markierte Person fehlt in „Personen markieren“

**Meldung:** Ferdinand 25.12. (Build 1005): „Wenn man bei einer Story jemand auf dem Foto markiert ist die Person nicht in dem Menü markiert“.
**Ursache (aus dem Code):** `StorySticker.person` enthielt nur den Namen und wurde als Text ins Bild gerechnet. Die Markierten (`tg`, `tagIn`) kamen allein aus der Menü-Auswahl. Die Person bekam deshalb auch keine Mitteilung, kein Foto unter „Mit mir“ und sah die Story nur, wenn sie ohnehin zum Kreis gehörte.
**Lösung:** Der Sticker trägt die Kennung; Markierte = Sticker + Menü-Auswahl, jede Person einmal (`StoryMarkierung` im Kern). Sticker gelöscht = nicht mehr markiert, außer zusätzlich im Menü gewählt. Im Menü abgewählt = Sticker weg, Bild neu gerechnet (`StoryBearbeiten.rechnen`), wie Instagram: Sticker = Markierung. Schon geteilte Stories bleiben unverändert.
**Commit/Version:** Zweig `iphone/story-markierung`. **Test:** Kern `StoryMarkierungTests`, `StoryMarkierungBildTests`, Oberflächentest `testNeueStoryPersonStickerImMenue`.

## 25.12.2026 · Story nach „Teilen“ nicht zu sehen, dadurch doppelt hochgeladen (Teil Web)

**Meldung:** Ferdinand 25.12. (iPhone-App, Build 1005): „Beim Drücken auf Story teilen erscheint dann nicht die Story nach dem Laden. Und man weiß nicht, ob die Story jetzt hochgeladen wurde oder nicht. Deswegen habe ich gerade eine doppelt hochgeladen.“
**Ursache (aus dem Code, Web mitgeprüft):** Im Web drehte zwar der Ring am eigenen Kreis, der Text blieb aber „Deine Story“. Jeder Versuch bekam eine neue Kennung, und `batch.commit()` wartet ohne Netz still und schreibt später trotzdem: Ein zweiter Versuch nach einem Funkloch ergab eine zweite Story. Fehler standen nur kurz als Meldung da. Die iPhone-App hat dieselbe Schwäche und zusätzlich gar keine Erfolgsanzeige (eigener Eintrag auf Zweig `iphone/story-teilen`).
**Lösung (Web):** Kennung je Entwurf fest (`stSid`), Schreiben in einer Transaktion, die eine schon angekommene Story erkennt; ohne Netz sofort ein Fehler statt stillem Warten, nach 60 s ohne Ergebnis ebenso. Am Kreis steht „Wird geteilt“, bei Fehler kommt der Entwurf mit Grund und „Erneut versuchen“ zurück; während des Teilens lässt sich keine neue Story beginnen. Markierte werden danach je Person einzeln eingetragen (Regel-Grenze 20 Zugriffe). Grenze: Ein Neuladen der Seite während des Teilens verliert im Web den Entwurf.
**Commit/Version:** v1255. **Test:** „Neue Story teilen: Leiste zeigt „Wird geteilt“ …“. Schon doppelt geteilte Stories bleiben unangetastet.

## 25.12.2026 · Web: im Menü abgewählte Person blieb als @Sticker auf dem Story-Foto

**Meldung:** Beim Prüfen der iPhone-Meldung „Person auf dem Foto ist nicht im Menü markiert“ im Web gefunden (dort gibt es nur Sticker für schon im Menü Gewählte, der gemeldete Fall selbst tritt nicht auf).
**Ursache (aus dem Code):** Der Sticker speicherte nur den Namen, nicht die Person. `tgSave` änderte nur `STED.tg`; Sticker und fertig gerechnetes Bild blieben.
**Lösung:** Sticker trägt die Kennung `u`; `sfUntag` nimmt beim Abwählen die Sticker der Person weg und rechnet das Bild neu (wie Instagram: Sticker = Markierung). Nur den Sticker löschen lässt die Menü-Auswahl stehen.
**Commit/Version:** v1251. **Test:** „Neue Story: Person im Menü abwählen nimmt ihren Sticker vom Foto …“.

## 25.12.2026 · Chat: Zipfel der Nachrichtenblase mit Stufen

**Meldung:** Ferdinand 25.12. 11:09, Bild IMG_3646 (eigene Blase mit Zitat, iPhone-App): Kante der Blase am Zipfel unten und an der Seite versetzt.
**Ursache (nachgerechnet, deckt sich mit dem Bild):** `BlasenForm` füllte für den Zipfel nur 14 × 13 pt der runden Ecke. Apples `.continuous`-Ecke mit Radius 18 beginnt aber schon 27,5 pt vor der Ecke; am Rand des gefüllten Stücks war die Blase schon 0,6 pt (unten) und 0,8 pt (Seite) eingezogen. Betraf jede Blase mit Zipfel (Text, Zitat, Foto mit Text, Sprachnachricht, „Tippt …“), eigene wie fremde, hell und dunkel. Web: eigene Form (Maske), dort nur 0,2 px Versatz am Ansatz.
**Lösung:** iPhone: ganzes Viertel bis zur Mitte der Blase füllen, Zipfel läuft tangential aus der Seitenkante. Web: Maske endet genau auf der Kante.
**Test:** `BlasenFormTests` (Kante lückenlos, beide Seiten, drei Größen); Web „Sprechblasen wie WhatsApp“. Am Gerät noch zu prüfen.

## 25.12.2026 · iPhone: ältere Nachrichten fehlten in der Ablage auf dem Gerät

**Meldung:** Ferdinand 25.12. zur Suche: „immer alles. in der nativen app sollten auch alle nachrichten auf dem iphone sein“ – beim Nachprüfen gefunden.
**Ursache (aus dem Code):** Der Abgleich holte nur Nachrichten nach der *neuesten* abgelegten. Wurde ein Chat vorher geöffnet, lagen dort nur die letzten 100; alles davor galt als vorhanden und kam nie. Dasselbe nach mehr als 100 verpassten Nachrichten, wenn das Nachfüllen abbrach.
**Lösung:** Die Ablage merkt sich, bis wohin sie vom Anfang an lückenlos ist (`s`, `ChatAblage.lueckenlosBis`); der Abgleich lädt ab dort. Bestehende Ablagen ohne diese Angabe holt er einmal ganz. Die Suchen in Übersicht und Chat laufen auf diesem Bestand.
**Test:** `ChatVerbesserungenTests.lueckenlosNurOhneLuecke`, `sucheFindetAlles`. Am Gerät noch zu prüfen.

## 25.12.2026 · iPhone-Chat: Tastatur auf, neueste Nachrichten nicht sichtbar

**Meldung:** Ferdinand 25.12. 02:10: „Teilweise, wenn man auf die Tastatur geht in einem geöffneten Chat, sieht man nicht die neusten Nachrichten, sondern ist etwas weiter oben.“ Erneut 25.12. 10:59 MEZ (Build 1005, nur erste Fassung): „… die Tastatur geht über den Chat und man muss dann manuell nach unten scrollen.“
**Stand 25.12. ~11:50: für iOS 26 BEHOBEN** – Ferdinands MacBook, iOS-26.2-Simulator, Aufnahmen vorher/nachher (Projektdateien blatt-video26-main-unten.png, blatt-video26-tastatur-unten.png): auf dem Stand von Build 1005 verdeckt die Tastatur 547–549, mit der 3. Fassung (iphone/chat-tastatur d6d53fcd) stehen sie direkt über dem Feld; weiter oben fährt der sichtbare Teil mit. iOS 27.2 im Simulator: beide Stände richtig. **Offen: Ferdinands Test auf dem echten iPhone (iOS 27.3/27.2.1)** – dort trat der Fehler auf, obwohl der iOS-27-Simulator ihn nicht zeigt. Kandidaten, falls er bleibt: echte Chats mit nachladenden Bildern (Höhen ändern sich während der Tastaturbewegung), langsameres Gerät (keyboardDidShow-Nachprüfung nach 0,8 s zu früh), schwebende/andere Tastatur (Vorschlagsleiste, Diktat), Chat gerade geöffnet (UIScrollView noch nicht gefunden – seit d6d53fcd abgefangen).
**Stand 25.12. ~06:30: NACHGESTELLT auf GitHub (Xcode 26.6, iOS-26.5-Simulator, Lauf 51725287345, Zweig iphone/chat-nachtpruefung mit der ersten Lösung): langer Verlauf (Ludwig, 550), Tastatur auf → „Lang 548/549“ hinter Feld und Tastatur, „Nach unten“ erscheint (Bild tastatur-lang-1 im Zweig ablauf-bilder-iphone-chat-nachtpruefung); ebenso anna (offen ohne/mit „Neue Nachrichten“). Auf Ferdinands MacBook (Xcode 27.3, iOS 27.2) blieben alle 12 Fälle grün, auch ohne Lösung. Die erste Lösung griff unter iOS 26 nicht, weil sie nur auf einen wachsenden unteren Rand achtete.**
**Vermutete Ursache (aus dem Code):** Die Eingabe sitzt in `safeAreaBar(edge: .bottom)`. Geht die Tastatur auf, wächst bei SwiftUI nur der untere Rand des Verlaufs (`contentInsets.bottom`), die Scroll-Fläche selbst bleibt gleich groß. Den Verlauf am Ende hält nur `defaultScrollAnchor(.bottom)`, und diese Rolle gilt laut Apple für Größenänderungen von Inhalt und Fläche (`.sizeChanges`), nicht sicher für einen wachsenden Rand. Bleibt die Stelle (`contentOffset`) stehen, liegen die neuesten Nachrichten um die Tastaturhöhe hinter Feld und Tastatur. Gleiches Bild bei anderen Apps im Apple-Forum (Thread 811057: Liste mit Feld in `safeAreaBar`, letzte Einträge bleiben unter der Tastatur, `scrollTo` beim Fokus wirkungslos). „Teilweise“ passt dazu: im kurzen Verlauf (Oberflächentest `testTastaturVerdecktVerlaufNicht`) hält iOS das Ende; im langen Verlauf schätzt der LazyVStack Höhen, das Ende liegt oft ein paar Punkte daneben, und an „Neue Nachrichten“ geöffnete Chats stehen nie am Ende. Die Web-App ist nicht betroffen: `chSetH` setzt den Verlauf beim Öffnen der Tastatur ans Ende, wenn er bis 80 px davor stand.
**4. Fassung (nach GitHub-Lauf 51767214323, iOS 26.5, d6d53fcd):** erstes Öffnen grün, aber zweites Öffnen (auf-zu-2, lang (2)) und „ungelesen“ rot. Das Ablauf-Protokoll zeigte: iOS schickte dabei KEIN `keyboardWillShow`/`keyboardDidShow`, also liefen die Nachprüfungen nicht; außerdem weicht der Rest laut SwiftUI-Rändern von dem der UIScrollView ab (201 pt, obwohl die letzte Nachricht über dem Feld stand) und nach dem Schließen blieb der Verlauf 124 pt vor dem Ende stehen (knapp über der 120-pt-Grenze). Jetzt: Öffnen wird auch an der schrumpfenden Fläche erkannt (≥ 40 pt, nach der ersten ruhigen Messung), „unten“ nach dem Rest der UIScrollView in Ruhe, und stand der Verlauf beim letzten Öffnen unten und hat der Finger ihn nicht weggezogen, geht er beim nächsten Öffnen wieder ans Ende; Nachprüfungen nach Tastaturdauer + 60 ms, 0,35 s, 0,8 s unabhängig von den Meldungen.
**Stand 25.12. ~13:45: BEHOBEN und belegt.** Nachgestellt unter iOS 27.3 (Simulator iPhone 18 Pro) auf dem Stand von Build 1005: `testProbeHochgeschoben` und `testProbeNachScrollenOben` rot (nach dem Hochscrollen Lang 539–545 sichtbar, Tastatur legt sich über 543–545, Verlauf fährt nicht mit; Bild probe-alt-nach-scrollen-oben.png). Mit iphone/chat-tastatur 0d23c429 + main unter 27.3 und 26.2 alle 5 Proben, `ChatTastaturFaelleTests` (Emoji übersprungen) und `testTastaturLangerVerlaufZeigtNeueste` im ersten Versuch grün. Offen nur Ferdinands Bestätigung am iPhone (Build 1006).
**Hinweis Ferdinand 25.12. 13:17:** „Es ist tatsächlich nur, wenn ich in dem Chat bereits einmal gescrollt habe. Aus der Übersicht geöffnet ist das am Anfang nicht der Fall, erst nach dem Scrollen.“ Kein bisheriger Test scrollte vor dem Tipp ins Feld → neue Tests `ChatTastaturProbeTests.testProbeNachScrollen`/`…NachScrollenOben` (auf Build-1005-Stand: Zweig iphone/chat-tastatur-probe). Vermutung: Nach dem Scrollen merkt sich SwiftUI die Stelle an einer Zeile (ScrollPosition) statt „unten“ und hält beim Öffnen der Tastatur diese Zeile fest. Seit ad5320f4+ rechnet auch das Mitfahren (nicht ganz unten) mit dem Rest der UIScrollView.
**5. Fassung (MacBook iOS 26.2, dc74b61f):** zweites Öffnen schoss 375 pt über das Ende (y 10409, Ende 10034), die letzte Nachricht lag hinter dem Kopf. Ursache: Die Nachprüfung des ersten Öffnens setzte das Ende über SwiftUI (`scrollTo(edge: .bottom)`). SwiftUI merkt sich diese Stelle und setzt sie beim nächsten Öffnen selbst neu, mit doppelt gerechnetem Tastaturrand (sichtbare Höhe −124). Jetzt korrigiert die Nachprüfung über die UIScrollView in beide Richtungen (auch zurück, wenn der Verlauf über dem Ende steht), SwiftUI nur noch ohne gefundene UIScrollView.
**Lösung (3. Fassung, d30efa50/d6d53fcd):** zusätzlich misst der Folger den Abstand zum Ende beim Öffnen (`keyboardWillShow`) direkt an der UIScrollView und prüft nach `keyboardDidShow` dreimal (sofort, 0,35 s, 0,8 s) – ans Ende über SwiftUI (`position.scrollTo(edge: .bottom)`), weil SwiftUI eine nur über UIKit gesetzte Stelle beim nächsten Layout überschreiben kann (GitHub iOS 26: zweites Öffnen blieb stehen); greift auch, wenn die UIScrollView noch nicht gefunden ist. Ablauf-Protokoll (nur `-vorschau`, Kennung „tastatur-protokoll“) steht in roten Testmeldungen. **2. Fassung:** `TastaturFolger` (`Chat/ChatTastaturFolgen.swift`) achtet auf die sichtbare Höhe des Verlaufs (Fläche minus Ränder; je nach iOS wird der Rand größer oder die Fläche kleiner) und prüft nach dem Ende der Tastaturbewegung (`keyboardDidShow`) noch einmal: stand der Verlauf vorher unten, steht er danach sicher am Ende. Erste Fassung: per `onScrollGeometryChange` den Zuwachs des unteren Rands (ab 40 pt = Tastatur) und führt die UIScrollView in einer Bewegung mit Dauer und Kurve der iOS-Tastatur nach: stand der Verlauf bis 120 pt vor dem Ende, ganz ans Ende; sonst um den Zuwachs, sodass dieselben Zeilen über dem Feld bleiben. Hat iOS schon ausgeglichen, passiert nichts. Regel als reine Funktion im Kern (`ChatTastaturAnker`).
**Commit/Version:** in main 0c205c673 (Zweig iphone/chat-tastatur 3739f307b) als vorsorgliche Verbesserung, nicht als behobener Fehler. Letzte Mac-Runde 25.12. ~04:00: Vergleichsstand ohne Lösung (fc3f4819b) und mit Lösung beide ohne rote Tests (Emoji übersprungen, keine Emoji-Taste im Simulator); Bilder in den Projektdateien vorher4-/nachher4-tastatur-*.png. Offen: Ferdinands Bestätigung am iPhone und in welcher Lage es auftrat (u. a. möglich: viele ungelesene Nachrichten, Chat öffnet absichtlich an „Neue Nachrichten“ – dann Gestaltungsfrage, kein Fehler).
**Test:** Oberflächentests `ChatAblaufTests.testTastaturLangerVerlaufZeigtNeueste` und `ChatTastaturFaelleTests` (12 Fälle), Kern `ChatTastaturAnkerTests`.

## 25.12.2026 · Messenger-Nachtprüfung iPhone (Auftrag Ferdinand 25.12.2026)

**Meldung:** Systematische Durchsicht von `apple/Yovamo/Chat`, keine Einzelmeldung. Funde aus dem Code; am Gerät noch nicht nachgestellt.
**Ursachen und Lösungen:** Verlauf: Lücke nach über 100 neuen Nachrichten, Ende aus dem Zwischenspeicher, Ladekreis ohne Ende nach „Chat leeren“, unbestätigte Nachrichten dauerhaft abgelegt, Horcher nach Fehler tot · Springen: Zitat, Foto, Chat-Info und Alle Medien luden nicht nach · Senden: nicht Gesendetes nur bis zum Verlassen des Chats, Sprachnachricht bei Fehler verloren und Senden solange gesperrt, Doppelversand beim HD-Umschalten, Einmal-Foto bei Fehler verloren, angefangener Text von der Bildunterschrift überschrieben, PDF mit Zeit vor dem Hochladen · Ton: Aufnahme nach 2 Minuten verworfen (Web sendet sie), andere Apps blieben nach dem Abspielen stumm, Verlassen des Chats gab die Tonsitzung der laufenden Nachricht frei · Konto: beim Abmelden blieb der Chat-Zustand stehen, Postausgang nicht nach Konto getrennt · Hinweise: Banner für alte Nachrichten beim Start, Banner für den offenen Chat nach Rückkehr aus einem Banner-Chat, keine Meldung bei Abstimmung · Anzeige: Suche der Übersicht fand Gelöschtes, „Neue Nachrichten“ beim Kaltstart falsch, Name weg bei Profilfehler, entfernt aus Gruppe hieß „Dieses Konto wurde gelöscht“, langer Gruppenname, Foto-Vollbild lud endlos.
**Commit/Version:** Zweig `iphone/chat-nachtpruefung`.
**Test:** Kern `ChatOeffnenTests` (4 neue), `ChatEreignisTests.stimmeMeldenWieWeb`; Rest von Hand am iPhone.

## 25.12.2026 · iPhone-App: Nachtlauf der Oberflächentests, Absturz im Rundgang bei „Story“ und „Einladen“

**Meldung:** Probe-Nachtlauf auf main (Issue 1): `testProbenTeilen` und `testProbenUnterwegs` rot, App stürzt ab. Auf dem MacBook waren dieselben Tests grün.
**Ursache:** Vier Absturzberichte, zwei Stellen. `StoryErstellen.dauerLaden()` rief beim Erscheinen `Firestore.firestore()` auf, `EinladenBlatt.body` las `Auth.auth()`, beide ohne vorher zu prüfen, ob Firebase eingerichtet ist. GitHub baut ohne `GoogleService-Info.plist`, dort brechen beide Aufrufe die App ab. Auf dem MacBook liegt die Datei, deshalb fiel es dort nicht auf. Ausgelieferte Bauten (TestFlight) enthalten die Datei immer und richten Firebase vor der ersten Ansicht ein; sie sind nicht betroffen.
**Lösung:** Das Laden prüft zuerst `FirebaseStart.an`; Ansichten lesen das Konto über `AngemeldetesKonto.uid`/`.mail`, das ohne Firebase leer bleibt. Gleiche Lücke an 15 weiteren Zeilen geschlossen (Foto-Galerie, Foto-Kommentare, Story-Ansicht und -Archiv, Markieren, Teilen, PDF im Chat, Einladung).
**Commit/Version:** Zweig iphone/rundgang-absturz.
**Test:** `FirebaseZugriffTests` (sucht im Quelltext nach ungeprüften Zugriffen in Ansichten; schlägt mit dem alten Stand an), dazu der Nachtlauf selbst.

## 25.12.2026 · Messenger-Nachtprüfung Web (Auftrag Ferdinand 25.12.2026)

**Meldung:** Systematische Durchsicht des Web-Chats (08*.js), keine Einzelmeldung. Fehler im Code gefunden und mit Test nachgestellt.
**Ursachen und Lösungen:** Senden war global gesperrt, bis der Server bestätigte · Fotos und Sprachnachrichten gingen bei Fehlern verloren und trugen den Zeitpunkt vor dem Hochladen · Lücke im Verlauf nach über 100 neuen Nachrichten · Stand aus dem Gerätespeicher galt als vollständig (ältere luden nicht nach) · Sprung zu Zitat/Fixiert fand nur Geladenes · Suche und Vorschau zeigten für mich Gelöschtes · „Für mich löschen“ löste die Fixierung für alle · Kontakt/PDF/Reise wurden leer weitergeleitet · Vorschau nannte Fotos und Sprachnachrichten „Ort“ · Stimme/Fixierung wurden bei Fehler nicht zurückgenommen · nicht Gesendetes blieb nach dem Abmelden im Speicher · Meldungen mit Entwicklertext („Firestore-Regeln …“). Einzeln in `docs/FALLEN.md` 9.
**Commit/Version:** v1224.
**Test:** „Messenger-Prüfung (25.12.2026) …“ (zwei Tests).

## 21.12.2026 · Web-Rundgang (dunkel): Weltkarte im Profil hell

**Meldung:** Nächtlicher Rundgang im Dunkelmodus v1214: Profil › Weltkarte zeigt eine helle Karte im dunklen Profil.
**Ursache:** Das Abdunkeln der Kartenfarben (`darkenStyle`) arbeitete fest auf der Hauptkarte `map`. Die Nebenkarten (Weltkarte eigenes/fremdes Profil, Ortskarten im Chat und in der Chat-Info, Standortkarte, Rückblick) laden denselben hellen Positron-Stil und wurden nie abgedunkelt.
**Lösung:** `darkenStyle(m)` nimmt die Karte als Parameter; neue gemeinsame Funktion `mapDarkOn(m)` dunkelt bei `style.load` ab. Alle sechs Nebenkarten werden damit angelegt.
**Commit/Version:** v1217 (ef76170).
**Test:** „Rundgang 21.12.: Weltkarte im Profil folgt dem Dunkelmodus (Nebenkarten wie die Hauptkarte abgedunkelt)“.

## 21.12.2026 · Web-Rundgang (Breitbild): graue leere Zelle in der zweispaltigen Liste

**Meldung:** Nächtlicher Rundgang am Rechner (1280 × 800): Liste „Besucht“, Tag mit 5 Orten – unten rechts steht ein grauer Kasten.
**Ursache:** Ab 1100 px Breite ist die Liste ein Raster aus zwei Spalten; die Trennlinie entsteht, weil das Raster selbst `background:var(--hair)` hat und jede Zeile weiß gefüllt ist. Bei ungerader Zahl bleibt die letzte Zelle leer und zeigt die Linienfarbe als Fläche.
**Lösung:** `::after` des Rasters als Füllzelle mit der Zeilenfarbe; bei gerader Zahl landet sie in einer eigenen Zeile mit Höhe 0.
**Commit/Version:** v1214.
**Test:** „Rundgang 21.12.: Liste am Rechner zweispaltig – bei ungerader Zahl keine graue leere Zelle“.

## 21.12.2026 · Web-Rundgang: Tavi-Bereich noch aus Glas

**Meldung:** Nächtlicher Rundgang v1212: Tavi aus der Reiseseite geöffnet – das braune Titelbild scheint durch den Bereich, obwohl seit 20.12. alle Bereiche von unten im ÖPNV-Stil (fest grau, ohne Glas) sein sollen (iPhone hat Tavi schon so).
**Ursache:** Tavi (`#aiPop > .pop-card`) hat keinen `.pop-head` und fehlte deshalb in der Flächenliste der Schicht „ÖPNV-STIL“. Nach dem Eintragen blieb die Unschärfe: die ältere Regel `#aiPop > .pop-card.ai-chat` (Id + 2 Klassen) ist spezifischer als die `:is()`-Liste.
**Lösung:** In der ÖPNV-Schicht eigene Regel `#aiPop > .pop-card.ai-chat{background:var(--oe-grund) !important;backdrop-filter:none !important}`.
**Commit/Version:** v1213.
**Test:** „ÖPNV-Stil (Ferdinand 20.12.2026) …“ prüft jetzt auch Tavi.

## 21.12.2026 · Web-Rundgang: langer Reisename hart abgeschnitten, kompakter Plan unter der schwebenden Auswahl

**Meldung:** Nächtlicher Rundgang (Auftrag Ferdinand) auf der Live-Seite v1211 im iPhone-Format mit langen Namen und 70 Orten.
**Ursache:** (1) Reise-Menü: `#tripMenu .tm-head .tm-cn b` hat `display:flex` (für das Auge-Symbol der Beobachter) und zugleich `text-overflow:ellipsis` – auf Flex-Behältern wirkt die Ellipse nicht, der Name endet mitten im Wort („Ostküste USA mit einen“). Gleicher Fehler im `::before`-Titel des eingeklappten Reiseseiten-Kopfs. (2) `kvSpace()` rechnete den Platz für Tageslinie und kompakten Plan nur bis zum Tavi-Knopf; bei halb offenem Tagesplan ist der verdeckt und die schwebende Auswahl „Suche · Gemerkt · Plan“ (z-index 62) liegt mitten auf dem Plan. Beim Kürzen schrumpfte außerdem die Tag-Kapsel (Flex-Spalte ohne `flex:none`).
**Lösung:** Name in eigenem `.tm-nm` mit Ellipse; Reiseseiten-Titel `display:block` mit gleicher Lage. `kvSpace(true)` endet für den Plan 8 px über der sichtbaren `#kvSel` (die Linie bleibt stehen); `.kvp-day`/`.kvp-add` `flex:none`.
**Commit/Version:** v1212.
**Test:** „Rundgang 21.12.: lange Reisenamen enden mit … (Reise-Menü, Reiseseite), kompakter Plan endet über der schwebenden Auswahl“.

## 20.12.2026 · iPhone-App: Reiseseite seitlich verschoben (Titel, „Abgeschlossen“, Tage, Personen abgeschnitten)

**Meldung:** Ferdinand 20.12. 21:52 (iPhone-App, IMG_3603, Reise New York): „In der Reiseübersicht ist bei der Darstellung von den Tagen ein Problem“ / „Die Darstellung ist etwas verzogen … Ursache finden und beheben … sicherstellen, dass das nicht wieder passiert.“
**Ursache:** Nicht die Tage-Reihe, sondern die Fotoreihe in der Insel „Erinnerungen“ weiter unten: 4 Fotos + Kachel „+n“ mit fester Breite 72 pt = 5 × 72 + 4 × 6 + 2 × 16 (Insel) + 2 × 16 (Seite) = 448 pt, das iPhone hat 402 pt. Eine feste Breite lässt sich nicht zusammendrücken, also wurde der ganze Inhalt der ScrollView 448 pt breit und mittig gesetzt – links und rechts fehlten je ~23 pt (Titel ab x≈−3, Tag 1 und „Du, Hannah…“ abgeschnitten). Trifft jede Reise mit mehr als 4 Fotos. Die Beispielreise der Oberflächentests hatte keine Fotos, deshalb fiel es nie auf.
**Lösung:** `FotoVorschauReihe`: Kacheln quadratisch, höchstens 72 pt, schrumpfen mit dem Platz. Neue Vorschau `planer-reise-fotos` (Beispielreise mit 12 Fotos) und allgemeiner Oberflächentest, der auf Reiseseite (mit/ohne Fotos) und Profil prüft, dass kein Text/Knopf links über den Rand ragt. Lehre in FALLEN 11.
**Commit/Version:** Zweig `iphone/reiseseite-fotoreihe`.
**Test:** `ReiseFotoReiheTests` (Breite 311–376 pt), `SeitenBreiteTests.testKeineSeiteRagtSeitlichUeberDenRand`.

## 20.12.2026 · Tagesleiste: Wischen nach links öffnet Menü an der Zeile statt Rückfrage von unten

**Meldung:** Ferdinand 20.12. 08:43 (iPhone-App, IMG_3557): „Beim Ziehen in der Tagesleiste nach links kann man einen Ort löschen. Das Menü soll von unten kommen und es soll stehen: löschen oder zurück in Gemerkt.“
**Ursache:** Gestaltungswunsch, kein Fehler im Ablauf: iPhone zeigte nach dem Wischen einen `confirmationDialog` an der Zeile (iOS 26 als Pop-over mit Pfeil) mit Nach oben/Nach unten/Nach Gemerkt/Löschen, Löschen danach mit zweiter Rückfrage; Web das Menü an der Zeile (Entwurf C vom 09.12.).
**Lösung:** Web `kvRowAsk` → `askChoice` (Rückfrage von unten wie alle anderen) mit genau „Zurück in Gemerkt“ und „Löschen“, Abbrechen; altes `#kvRm` entfernt. iPhone `EntfernenBlatt` (Bereich von unten, × rechts, zwei Knöpfe volle Breite). BEWEGUNG.md Block 9 Nr. 1 angepasst.
**Commit/Version:** v1182 (Web), Zweig `iphone/karte-tagesleiste-zoom` (fc1c906).
**Test:** „Tagesleiste (Punkte 4+5 …)“, „Wischrichtung einheitlich (09.12.) …“.

## 20.12.2026 · Karte: Ort aus der Tagesleiste öffnet die Ortskarte, Karte zoomt nicht zum Ort

**Meldung:** Ferdinand 20.12. 08:30 (iPhone-App, main 7b5211f): „Wenn ich in der Karte auf der Tagesleiste links mit den Orten auf einen Ort klicke, geht die Karte des Orts auf, aber die Weltkarte zoomt nicht zu dem Ort hin.“
**Ursache:** iPhone: `TagesLinie`/`KompakterPlan` riefen `ortTippen` → `auswahl = o.id`; das öffnet nur die Ortskarte (`onChange(of: auswahl)` → `ortBlattOeffnen`), eine Kamerabewegung gab es auf diesem Weg nie (anders als „Erlebt“ → `zeigen(o)`). Web: `kvgo` (24-karte-v1.js) rief `map.easeTo({center})` ohne Zoom und ohne Versatz – bei weitem Ausschnitt kein Hineinzoomen, und der Punkt landete in der Bildmitte, die die Ortskarte (halbe Höhe) verdeckt. Alle anderen Einstiege (Suche, Chat, Tagesplan `stopopen`) nutzen `revealPoint(p, 16, true)`.
**Lösung:** Web `kvgo` → `select(id); revealPoint(p, 16, true)`. iPhone neu `KartenSteuerung.ortZeigen` (mind. Zoom 16, näher bleibt; Kamera per `edgePadding` so, dass der Punkt mittig zwischen Kopfleiste und Oberkante der Ortskarte liegt) und `KarteSeite.ortAusLeiste`: sofort fliegen (halbe Höhe angenommen), nach dem Öffnen an der gemeldeten Oberkante (`BlattOben`) nachrichten.
**Commit/Version:** v1181 (Web), Zweig `iphone/karte-tagesleiste-zoom`, siehe Git.
**Test:** „Tagesleiste › Ort antippen: Ortskarte öffnet, Karte zoomt hinein (mind. 16) und der Punkt liegt frei über der Ortskarte“.

## 20.12.2026 · iPhone-App: Suche · Gemerkt · Plan über der Karte gehen von oben nach unten noch etwas hakelig

**Meldung:** Ferdinand 20.12. 02:04: „Das Fenster suchen, gemerkt und Plan gehen noch etwas hakelig von oben nach unten.“
**Messung (MacBook, iPhone-17-Simulator, Instruments):** Gemerkt und Plan verlieren in jedem Zug 1–2 Bilder (~40/26 ms) bei ca. 585 pt Höhe, Suche nicht; beim Einrasten 75–102 ms. Profil Einrasten: fast alles in `ViewGraphRootValueUpdater.render`, darin `KarteSeite.body` (u. a. `Reise.tage`). Beim Ziehen viel `UICollectionView layoutSubviews`.
**Ursache (Einrasten):** Die gewählte Stufe stand als `@State bereichHoehe` in `KarteSeite`, das Sheet schrieb sie beim Einrasten über `$bereichHoehe` → die ganze Kartenseite und mit ihr `KartenBereich` (hält `seite`) samt Tagesplan/Gemerkt rechneten neu. Erster Versuch 0634478 (Inhalt mit fester Höhe) brachte nichts, teils schlechter → zurückgenommen.
**Lösung:** Stufe als feste Klasse `BereichStufe` in `KarteSeite`, gelesen nur im Modifier `.bereich(stufe:)`. Für den Ruckler bei ~585 pt Messhilfe `-ziehlog` (Debug: body-Aufrufe, Größe und sicherer Bereich je Bild). Auswertung 1e0032b: Einrasten 71–80 statt 76–92 ms; beim Ziehen Breite konstant 402 pt, keine body-Aufrufe, Kosten im UICollectionView-Layout der Listen. Vermutung (Log folgt): bei ~585 pt wechselt das Sheet zwischen schwebend und randlos, der untere sichere Bereich springt, die Listen legen alle Zellen neu aus → Inhalt mit `.ignoresSafeArea(.container, edges: .bottom)` und festem `.safeAreaPadding(.bottom)`. Nach dem Einrasten rechnete die Vorschau-Kartenseite 4× neu („reiseZiel, zielKarte changed“): Vorschau übergab `.constant(nil)` (jedes Mal neu); Vorschau hält jetzt feste Bindungen wie `Hauptseiten`.
**Commit/Version:** Zweig `iphone/bereich-hochziehen`, siehe Git.
**Test:** `KarteAblaufTests.testKartenBereichRastetGrossUndHalbhochEin`; Mac-Messung vorher/nachher.

## 20.12.2026 · iPhone-App: Scrollen im Chat verkleinert die (ausgeblendete) Leiste unten

**Meldung:** Ferdinand 20.12. 01:24: „Wenn man in einem Chat nach unten scrollt, wird im Hintergrund die Navigationsleiste kleiner … wenn man aus dem Chat herausgeht, ist sie in der reduzierten Größe. Das Scrollen im Chat darf die Navigationsleiste, die dort gar nicht angezeigt wird, nicht beeinflussen.“
**Ursache:** Nicht Apples `tabBarMinimizeBehavior` (steht auf `.never`), sondern die eigene `LeisteGroesse` (Haupt/Leiste.swift): Ihre Wisch-Erkennung am ganzen Fenster prüfte nur, ob ein Blatt offen ist – nicht, ob die Leiste ausgeblendet ist. Scrollen im Chat-Verlauf setzte darum `sublayerTransform` der versteckten Leiste auf 0,8; beim Zurück kam sie so klein wieder.
**Lösung:** Bei ausgeblendeter Leiste (`isTabBarHidden`) zählt kein Wischen; beim Zurück zur Übersicht setzt `leisteBeimZurueck()` die Leiste auf volle Größe (`LeisteGroesse.shared.gross()`).
**Commit/Version:** Zweig `iphone/chat-oeffnen`, siehe Git.
**Test:** `testChatScrollenLaesstLeisteGross` (Zustand über `accessibilityValue` der Leiste).

## 20.12.2026 · iPhone-App: Chat lässt sich nicht mehr zurückwischen (Rückschritt aus „Leiste beim Öffnen“)

**Meldung:** Mac-Prüfer 20.12. ~00:40 nach Zusammenführen von ff03ffe (main 0657a43): Zurückwischen aus dem Chat geht nicht mehr; `testChatMitteWischenZurUebersicht` und `testArchivierterChatRandWischen` wurden übersprungen statt rot.
**Ursache:** `leisteBeimOeffnen()` rief `tab.setTabBarHidden(true, animated: true)` direkt beim Hereinschieben, außerhalb des Übergangs. Beleg Mac: `viewWillDisappear` kommt beim Wischen gar nicht mehr; ohne diese Zeile geht es wieder. Die Tests merkten es nicht, weil wirkungsloses Wischen als „Geste kam im Simulator nicht an“ übersprungen wird.
**Lösung:** Ausblenden im Übergang: `k.animate(alongsideTransition: { _ in tab.setTabBarHidden(true, animated: false) })`, Abbruch-Teil bleibt (Lösung des Mac-Prüfers: Mitte-Wischen 5/5, Randwischen Archiv 3/3, testChatOeffnenOhneSprung 4/4). Die beiden Wischtests nutzen `pflicht: true` und werden rot statt übersprungen.
**Commit/Version:** Zweig `iphone/chat-oeffnen`, siehe Git.
**Test:** `testChatMitteWischenZurUebersicht`, `testArchivierterChatRandWischen`, `testChatOeffnenOhneSprung`.

## 19.12.2026 · iPhone-App: Beim Öffnen eines Chats bleibt die Leiste unten erst stehen (Pro Max)

**Meldung:** Ferdinand 19.12. 22:51: Auf dem iPhone Pro Max (neueste Version) ist beim Öffnen eines Chats die Leiste unten zuerst noch da, der Chat sitzt zu hoch, Name und Bild im Kopf fehlen; dann verschwindet die Leiste ruckartig und der Chat rutscht nach unten. Auf dem iPhone Pro nicht. Nachtrag: auf dem Pro springen in einem Chat mit Fotos die Nachrichten beim Öffnen.
**Ursache:** Im Simulator (iOS 27.2, 18 Pro/Pro Max, 17 Pro Max, 12 Pro Max) nicht nachstellbar. Gekoppelt sind laut Xcode ein iPhone 18 Pro (iOS 27.3) und ein iPhone 12 Pro Max (iOS 27.2.1) – das Pro Max ist also das deutlich langsamere Gerät. Mit künstlich gebremster App erscheinen Name/Bild im Kopf erst nach dem Einfahren: SwiftUI wendet Kopf und `.toolbar(.hidden, for: .tabBar)` erst nach dem ersten Aufbau der Seite an. Auf langsamem Gerät liegt der Chat darum zuerst mit Leiste darunter (sicherer Bereich zu groß → zu hoch) und springt danach. Vermutung, am Gerät noch nicht bestätigt. Springen der Blasen: im Simulator beim Text-Chat 13–60 pt (LazyVStack schätzt Zeilenhöhen, gleicht in 0,2–0,4 s aus), beim Foto-Chat 0 – Ferdinands Fall nicht nachgestellt.
**Lösung:** `leisteBeimZurueck()` (ChatLeisteZurueck.swift) blendet die Leiste auch beim Öffnen selbst aus: `setTabBarHidden(true, animated: true)` zu Beginn des Hereinschiebens (Apple empfiehlt `setTabBarHidden` statt `hidesBottomBarWhenPushed`, Apple-Forum 789148), Abbruch blendet wieder ein; nur wenn Ziel des Übergangs diese Seite ist (sonst verrutschte das abgebrochene Zurückwischen um 49 pt). Springen der Blasen: offen, wartet auf Bildschirmaufnahme vom Gerät.
**Commit/Version:** Zweig `iphone/chat-oeffnen`, siehe Git.
**Test:** `testChatOeffnenOhneSprung` (neu), `testZurueckWischenAbgebrochen`, `testChatOhneLeiste`; alle 31 Chat-Tests auf 18 Pro Max: 27 grün, 4 übersprungen.

## 19.12.2026 · iPhone-App: Xcode warnt „AVAudioSession Hang Risk“

**Meldung:** Ferdinand 19.12. 23:48 (Bild aus Xcode, zwei Starts): „AVAudioSession Hang Risk – This method can lead to UI unresponsiveness if called on the main thread.“
**Ursache:** `setCategory`/`setActive` liefen auf dem Hauptthread: Sprachnachricht abspielen (`SprachSpieler.umschalten`), aufnehmen (`SprachAufnahme.starten`/`beenden`) und Ansagen der Navigation (`NavigationModell.sprechen`/`beenden`). Die Aufrufe warten auf den Audio-Dienst des Systems und können je nach Lage (Bluetooth, Anruf, andere App spielt) blockieren; Xcodes Thread Performance Checker meldet das. Mit dem Hänger beim ersten Tippen hat es nichts zu tun (dort kein Audio-Aufruf; Ursache Debugger, siehe Eintrag darunter).
**Lösung:** Neu `Leistung/TonSitzung.swift`: alle Sitzungs-Aufrufe auf einer eigenen seriellen Warteschlange (`aktivieren` mit `await`, `beenden` ohne Warten, Reihenfolge bleibt). Abspielen prüft nach dem Warten, ob inzwischen eine andere Nachricht gewählt wurde.
**Commit/Version:** Zweig `iphone/chat-tippen`, siehe Git.
**Test:** `TonSitzungTests` (läuft nicht auf dem Hauptthread, Reihenfolge, Fehler kommen zurück, Quelltext-Wache: `AVAudioSession.sharedInstance()` nur in TonSitzung.swift).

## 19.12.2026 · Chat: Tipp auf die fixierte Nachricht wirkt erst, wenn der Verlauf nicht mehr scrollt

**Meldung:** Ferdinand 19.12. 22:56: „beim Draufklicken erst zur Nachricht kommen, wenn der Chat nicht mehr am Scrollen ist“ (iPhone-App). Dazu Wunsch: fixierte Nachricht im Verlauf dezent mit Stecknadel markieren (iPhone und Web).
**Ursache:** iPhone: Die Leiste „Fixiert“ rief `withAnimation { position.scrollTo(id:) }` direkt auf. SwiftUI bevorzugt die laufende Bewegung vor programmatischem Scrollen und verwirft `scrollTo` still, solange der Verlauf rollt (Apple DTS im Entwicklerforum, Thread 838588: „execute scrollTo in onScrollPhaseChange once the phase becomes .idle“) – derselbe Grund wie beim Knopf „Nach unten“ (behoben mit `stopScrollingAndZooming`). Web: `chReJump` setzte `scrollTo({behavior:"smooth"})` ohne den Schwung anzuhalten; iOS-Safari verwirft gesetzte Stellen während des Schwungs (WebKit-Bug 187449, schon in 08h für „Nach unten“ gelöst, hier nicht übernommen). Markierung: Das Feld `fixiert` kam zwar in `NachrichtZeile` an, wurde aber nirgends gezeichnet; im Web gab es keine Markierung.
**Lösung:** iPhone `zeigeNachricht(id)`: Schwung über die UIScrollView anhalten (`RollFinder`, `stopScrollingAndZooming()`, nur wenn kein Finger liegt = `isTracking`), höchstens 0,3 s auf `.idle` warten, dann mittig `scrollTo(id:)`, nach 420 ms einmal nachsetzen (geschätzte Höhen im LazyVStack). Web `chReJump`: overflow kurz aus (Schwung weg), im nächsten Bild hingleiten – wirkt auch für Zitate und Suchtreffer. Stecknadel: feine `pin` vor der Uhrzeit (iPhone Umgebung `nachrichtFixiert`, `ChatFixiertMarke.swift`; Web `chPinMk`, `.ch-btpin`).
**Commit/Version:** Web v1171, iPhone Zweig `iphone/chat-fixiert`, siehe Git.
**Test:** `ChatAblaufTests.testFixierteNachrichtSofortAuchBeimRollen` (schnell wischen, sofort tippen, Nachricht mittig; Wert „Fixiert“), Web „Chat: Nachricht gedrückt halten …“ (Stecknadel nur an der fixierten, weg nach Lösen; Nachricht nach Tipp im Bild).

## 19.12.2026 · iPhone-App: Erstes Tippen im Chat hängt stark

**Meldung:** Ferdinand 19.12. 22:50: „Wenn ich das erste Mal in einem Chat unten auf die Texteingabe klicke und dann ein Wort eingeben möchte, dann hängt es ganz doll, bis das Wort auch geschrieben wird … die Tastatur ist zwar ausgefahren, aber ich kann da nicht so richtig schreiben.“
**Ursache (bestätigt: Ferdinand 19.12. 22:58 per Karte „hängt nur aus Xcode gestartet“):** Seit iOS 17 läuft die Tastatur in einem eigenen Prozess; jeder Tastendruck kommt über eine Verbindung bei der App an und wird auf dem Hauptthread eingefügt. Ist der Hauptthread beschäftigt, steht die Tastatur schon da, aber die Buchstaben kommen verspätet (WWDC23 „What's new with text and text interaction“, Abschnitt Tastatur außerhalb des Prozesses). Beim **ersten** Fokus nach dem Start lädt iOS in der App die Textbausteine nach (viele Bibliotheken). (1) Unter dem Xcode-Debugger ist das Laden von Bibliotheken seit Xcode 26/iOS 26 stark verlangsamt (Apple-Forum 800067: dlopen 0,10–0,15 s statt 0,02 s, Apple-Mitarbeiter bestätigt, teils behoben in Xcode 26.2; Forum 806173; Forum 808229: erster Tipp in ein TextField friert ein, mit Firebase am häufigsten, ohne Antwort von Apple). Ferdinands Testgerät startet die App aus Xcode im Debug-Bau (ohne Optimierung, mit Debugger). (2) App-Last beim Tippen: 600 ms nach jeder Tipp-Pause setzte `entwurf` den beobachteten Wert `ChatModell.entwuerfe`; jede Zeile der Chat-Übersicht liest ihn („Entwurf: …“), die Übersicht liegt im Navigationsstapel hinter dem Chat und baute sich mitten im Tippen ganz neu auf (beim ersten Entwurf eines Chats kommt zusätzlich die neue Zeile „Entwurf:“).
**Lösung:** (2) Während des Tippens sichert `entwurfSichern` den Entwurf nur auf dem Gerät (UserDefaults `rp-chdr`), ohne `entwuerfe` zu ändern; die Übersicht bekommt ihn beim Verlassen des Chats (`entwurf` in `onDisappear`), nach einem Neustart aus dem Speicher. (1) Vom Home-Bildschirm gestartet hängt nichts. `project.yml` › Schema › `run.debugEnabled: false`: ▶︎ in Xcode startet die App ohne Debugger (README „Auf dem eigenen iPhone“: zum Fehlersuchen „Debug executable“ einschalten). Release-Bau aus Xcode bewusst nicht: dort gilt App Attest statt Debug-Token (FirebaseStart).
**Commit/Version:** Zweig `iphone/chat-tippen`, siehe Git.
**Test:** `ChatEntwurfTests` (YovamoTests): Tippen sichert auf dem Gerät, `entwuerfe` bleibt unverändert bis zum Verlassen.

## 19.12.2026 · iPhone-App: Chat friert nach „Für mich löschen“ oder Stern ein

**Meldung:** Mac-Prüfer 19.12. ~21:45 (Oberflächentest `testLoeschenMitAuswahl`, jedes Mal): Nach „Für mich löschen“ reagiert die App nicht mehr; ein Stern an einer Nachricht löst es ebenfalls aus.
**Ursache:** Jede Änderung an `ChatModell.lokal` (Stern, Ausblenden – beide über `einstellen`) ließ das Ziel in `ChatSeite.navigationDestination(for: ChatZiel.self)` ohne Ende neu bauen. Beleg (sample 3 s): Hauptthread dauerhaft in `_UIHostingView.beginTransaction → GraphHost.flushTransactions → AG::Subgraph::update → GespraechAnsicht.body`; `_logChanges` ~6600 Mal in 10 s „GespraechAnsicht: @self changed“, ohne Änderung an Scrollstand oder „Nach unten“. Nicht verursacht durch den „Nach unten“-Umbau, das Löschen selbst oder `navigationBarBackButtonHidden` (je einzeln ausgeschlossen). Vermutung (nicht bewiesen): die je Aufruf neue Schließung `zurListe` macht das Ziel „geändert“; eine feste Schließung allein half nicht.
**Lösung:** Die drei Chat-Ziele (`.chat`, `.nachricht`, `.info`) stecken in `ChatZielHuelle` (`Equatable` nur über `cid` und Reisen, `.equatable()`), damit das Ziel nur bei Wechsel von Chat oder Reisen neu gilt. Lösung vom Mac-Prüfer gefunden, 3 von 3 Läufen grün (~45 s statt Hänger). Lehre in `docs/FALLEN.md` Abschnitt 9.
**Commit/Version:** Zweig `iphone/chat-loeschen`, siehe Git.
**Test:** `ChatAblaufTests.testLoeschenMitAuswahl` (endet mit „Für mich löschen“ und prüft, dass die Eingabe wieder antippbar ist).

## 19.12.2026 · Chat: Beim Löschen fliegt die Nachricht von oben auf ihren Platz, Rückfrage an falscher Stelle im falschen Design

**Meldung:** Ferdinand 19.12. 19:38 mit Bildern IMG_3528/3529 (Soll: Auswahl mit Kreisen, Glasleiste unten, Rückfrage von unten mit „Für alle löschen“/„Für mich löschen“): „beim Löschen einer Nachricht im Chat fliegt die Nachricht von oben runter auf den Platz, wo sie war, und das Menü erscheint danach an der falschen Stelle und auch im falschen Design.“
**Ursache:** Beide Apps behandelten „Für dich löschen“ wie jeden anderen Menüpunkt des Gedrückthaltens. (1) **Fliegen:** Das Menü hebt die Nachricht als Kopie an und schiebt sie nach oben, wenn darunter kein Platz ist (unten im Chat fast immer). Schließen lässt die Kopie zurück an ihren Platz gleiten – Web `chActClose()` setzt `transform` zurück (0,2 s), iPhone `HaltenEbene.zu()` animiert `da = false` und ruft die Aktion erst danach. Beim Löschen sieht man darum die Nachricht von oben herunterfliegen. (2) **Rückfrage:** iPhone `GespraechAnsicht` hängte `.confirmationDialog("Für dich löschen?")` an die ganze Chatseite – seit iOS 26 eine Blase mit Pfeil auf die Bildschirmmitte (wie FALLEN 4, Abstimmung beenden). Web zeigte die allgemeine Rückfrage `askConfirm` (Glasinseln) statt eines Bereichs mit beiden Löscharten. „Für alle löschen“ und eine Auswahl mehrerer Nachrichten gab es nicht.
**Lösung:** Löschen schließt das Menü **sofort** (Web `chActClose(true)`, iPhone `schliessen()` ohne Animation) und startet die Auswahl mit der gehaltenen Nachricht (Kreise links, × oben rechts, Glasleiste unten mit Papierkorb und „N ausgewählt“). Der Papierkorb öffnet einen Bereich von unten „Nachricht löschen?“ mit × rechts und roten Zeilen „Für alle löschen“ (nur eigene) und „Für mich löschen“. Für alle = Nachricht wird zu `{from, at, del:true}` (DATENMODELL). Web `08m-chat-auswahl.js`, iPhone `ChatAuswahl.swift`. Lehre in `docs/FALLEN.md` Abschnitt 9.
**Commit/Version:** Web v1163 (siehe Git), iPhone Zweig `iphone/chat-loeschen`.
**Test:** „Chat: Löschen wie IMG_3528/3529 …“ (misst: Nachricht bleibt beim Antippen von Löschen auf 1,5 px an ihrem Platz), „Chat: Nachricht gedrückt halten …“, „Chat-Fotoansicht wie WhatsApp …“.

## 19.12.2026 · iPhone-App: Menüs von unten lassen sich nur hakelig hoch- und runterziehen

**Meldung:** Ferdinand 19.12. 09:27 (nach Neubau der iPhone-App aus main): „Das Hoch- und Runterziehen von Menüs, die von unten kommen, ist aktuell sehr hakelig. Das war vorher nicht.“
**Ursache:** Umbau 18.12. (58546a7, Ortskarte erst hoch, dann scrollen). (1) `.bereich()` legte für **alle** Bereiche eine Auswahl der Stufe an und gab sie als `Binding` in die Umgebung. Eine `Binding` lässt sich nicht vergleichen, jedes Neuzeichnen galt als neuer Wert. Die Ortskarte liest sie (`OrtBlatt`), steckt auf der Karte in einer `TabView` `.page` (rechnet beim Ziehen ohnehin alle Seiten neu, Apple-Forum 816696). (2) Bereiche über der Karte melden beim Ziehen in jedem Bild ihre Oberkante (`BlattOben`). `KarteSeite.kartenKnoepfe` las sie im `body` der ganzen Kartenseite → Karte, Sheets und Ortskarte wurden in jedem Bild neu ausgewertet; mit (1) zeichnete die Ortskarte jedes Mal komplett neu. (3) `scrolltErstHoch` sprang beim Überziehen (< −60) mitten im Zug per `withAnimation` auf halbhoch, während Finger und Zurückfedern weiterliefen. Web-App unverändert (keine Änderung an Bereichen seit 18.12.).
**Lösung:** Stufe nur noch bei `.bereich(stufeMelden: true)` (Ortskarte allein, `OrtSeiten`) als feste Klasse `BereichStufe`; alle anderen Bereiche wieder `presentationDetents` ohne Auswahl wie vor dem 18.12., `OrtBlatt` erkennt den umgebenden Bereich am festen Wert `imBereich`. `BlattOben` liest nur noch die kleine View `UeberBlatt`. Halbhoch erst nach dem Loslassen (`onScrollPhaseChange`). `.resizes` bleibt (Ferdinands Wunsch 18.12.).
**Commit/Version:** Zweig `iphone/bereich-hochziehen`, siehe Git.
**Test:** `PlanerAblaufTests.testOrtskarteHochziehenStattScrollen` um Herunterziehen ergänzt; Flüssigkeit am iPhone.

## 19.12.2026 · iPhone-App: Menü beim Beenden einer Abstimmung an falscher Stelle (Bild IMG_3517)

**Meldung:** Ferdinand wollte die untere Abstimmung beenden; die Rückfrage „Abstimmung beenden?“ erschien als Blase oben in der Mitte, mit Pfeil auf das Datum über der oberen Abstimmung.
**Ursache:** `GespraechAnsicht` hängte `.confirmationDialog` an die ganze Chatseite. Seit iOS 26 zeigt das System diese Rückfrage auch am iPhone als Blase mit Pfeil an der Ansicht, an der sie hängt – hier die ganze Seite, also Pfeil auf die Bildschirmmitte, egal welche Abstimmung gedrückt wurde.
**Lösung:** Rückfrage hängt jetzt am Knopf „Beenden“ in `UmfrageKarte` (eigener Zustand `endeFrage`); erst „Beenden“ in der Blase löst `.umfrageBeenden` aus, `GespraechAnsicht` beendet dann direkt. Lehre in `docs/FALLEN.md` Abschnitt 4.
**Commit/Version:** Zweig `iphone/chat` (siehe Git), keine Web-Änderung, keine SW-VERSION.
**Test:** Übersetzen/Unit-Tests der Action „iPhone-App“; Lage der Blase am Gerät (Systemdarstellung, im Simulator-Test nicht messbar).

## 19.12.2026 · Klicktest rot: „Chat-Info: Name antippen öffnet Seite von rechts“ (CI, Lauf auf 718617c)

**Meldung:** „Zurück: Unterseite geht nicht nach rechts weg“, lokal grün, Lauf davor (b20b488) grün.
**Ursache:** Test-Zeitproblem. Der Test prüft den Zwischenstand der Bewegung (alte Seite `.chi-gh` noch da) 40 ms nach dem Antippen. `chiGo` (08b-chat-info.js) entfernt sie nach 540 ms. Unter Last kam die Abfrage nach `page.tap` später. Beleg: mit 700 ms statt 40 ms lokal dieselbe Meldung im alten Test.
**Lösung:** Test schreibt den Zwischenstand per MutationObserver mit (beide Stellen: Unterseite hinein und zurück). App unverändert.
**Commit/Version:** siehe Git (nur `tests/smoke.mjs`).
**Test:** derselbe Klicktest, lokal grün auch mit 700 ms Pause.

## 19.12.2026 · Klicktests rot: „Wischen unter den Reitern wechselt den Reiter (Profil)“ und „Plus-Panel im Chat“ (CI)

**Meldung:** Koordinator 19.12. 08:24: Lauf auf 42202d5 rot bei „Am ersten Reiter führt Wischen nach rechts nicht zur vorigen Seite der Leiste“. Dazu in den Läufen auf 148488c und 9a2a436 „Plus-Panel: Nachrichtenfeld gleitet nicht mit der Tastaturkurve mit:“ (leerer Wert). Lokal beide grün; die Änderungen v1151–v1157 betreffen keinen der beiden Abläufe.
**Ursache (nachgestellt):** Beide Male Test-Zeitproblem unter Last, kein App-Fehler.
- Reiter: Der Test wischt 100 → 300 px. Nach Abzug des Anlaufs sind das ~170 px, weniger als die halbe Breite (195 px) – der Wechsel hing allein am Schwung. `21b-seitenwischen.js` setzt den Schwung auf 0, wenn `touchend` mehr als 120 ms nach der letzten Bewegung kommt (Finger stand still). Im CI kam `touchend` so spät. Beleg: lokal mit 200 ms Pause vor `touchend` genau dieselbe Meldung.
- Plus-Panel: Der Test las `style.transition` des Nachrichtenfelds erst nach dem Antippen per Abfrage. `chKbGlide` (08-chat.js) löscht den Wert nach 540 ms (`fin`). Kam die Abfrage später, war er leer.
**Lösung:** Reiter-Test wischt am ersten Reiter 30 → 370 px (zählt nach Weg). Plus-Panel-Test schreibt die Übergänge per MutationObserver beim Setzen mit. App unverändert.
**Commit/Version:** siehe Git (nur `tests/smoke.mjs`, keine neue VERSION).
**Test:** beide Klicktests lokal grün, auch mit 200 ms Pause vor `touchend` bzw. 800 ms Pause nach dem Antippen.

## 19.12.2026 · Nachrichteninfo (Web): Hinweistext ohne Rand, wenn noch keine Reise angelegt ist (Live-Prüfung v1156)

- **Symptom:** Auf der neuen Seite „Nachrichteninfo“ klebt der Hinweis zu den Lesebestätigungen am linken Bildschirmrand.
- **Ursache:** Ohne Reise trägt `body` die Klasse `notrip`; die Regel `.notrip p` (Rand 0, 14,5 px) ist stärker als `.rdi-note`.
- **Lösung:** Regel als `.chi .rdi-note` (v1157); Test „Lesebestätigungen“ prüft den Rand mit `notrip`. Lehre in `docs/FALLEN.md` Abschnitt 9.

## 19.12.2026 · Klicktests rot: „Kartenansicht V1: mit dem Finger in die Linie ziehen“ (CI, Lauf zu v1151)

**Meldung:** Koordinator 19.12. 07:18: Lauf 50456448543 (v1151, nur Chat-Fotos geändert) rot, auch im 2. Versuch: „Stopp nicht vom anderen Tag verschoben: p2,p4,p1,p6,p3,…“ – p4 landet an Stelle 2 statt 1.
**Ursache (nachgestellt):** Kein App-Fehler, Test zeitabhängig. Schritt 3 legt einen Ort ab; danach schließt `kvDropEnd` den Plan nach 1,7 s von selbst (`kvAutoT = setTimeout(kvPlanClose, 1700)`). Schritt 4 öffnet den Plan, misst die Stelle vor dem 1. Eintrag und legt ab. Unter Last (Test dauerte im CI 83 s statt ~30 s) fiel das Schließen zwischen Messen und Ablegen; `kvDropAt` nahm dann die kompakte Linie statt des Plans (ohne `KVLIFT`) → Stelle 2. Beleg: lokal mit 1,7 s Pause zwischen Messen und Ablegen genau dieselbe Meldung (`p2,p4,p1,p6,p3,…`).
**Lösung:** Test löscht in Schritt 4 vor `kvPlanOpen()` den Zeitgeber `kvAutoT` (wie es ein Tipp in den Plan in der App auch tut). App unverändert.
**Commit/Version:** siehe Git (nur `tests/smoke.mjs`, keine neue VERSION).
**Test:** derselbe Klicktest, lokal grün auch mit eingeschobener 1,7-s-Pause.

## 19.12.2026 · Klicktests rot: „Abgleich: neue Reise mit privaten Teilen wird angelegt“ (CI, dreimal in Folge)

**Meldung:** MacBook-Prüfthread 19.12.: Action „Klicktests“ seit 01:14 UTC dreimal rot, jedes Mal dieser Test: „1. Durchgang soll nur die Reise anlegen“, `log` enthält schon `t/t_abgl,t/t_abgl,t/t_abgl/priv`, `pend` false. Außerhalb von apple/, docs/, aufgaben/ war seit dem letzten grünen Lauf nichts an App oder Tests geändert.
**Ursache (nachgestellt):** Kein App-Fehler – der Test war zeitabhängig. Er wartet mit `wait()` (Abfrage alle 20 ms) auf `pushing===false`, um den Stand nach dem 1. Durchgang zu lesen. Startet in diesen 20 ms ein fremder Abgleich (übrig gebliebener `acctPushSoon`-Zeitgeber `pushT`, Wiederholung `setTimeout(acctPush, 15000)` eines früheren Tests, `acctFlushTrip`), läuft der 2. Durchgang schon, bevor der Test hinsieht; `wait()` endet erst danach. Beleg: lokal mit einem eingeschleusten `setTimeout(acctPush, 0)` nach dem 1. Durchgang genau dieselbe Meldung (`log` mit 3 Einträgen, `pend` false); im CI dauerte der Test 21 s (≥ 15-s-Wiederholung). Dass es ab 19.12. jedes Mal traf, liegt an der Reihenfolge/Last auf dem CI-Teil, nicht an einer Code-Änderung.
**Lösung:** Test zeichnet den Stand des 1. Durchgangs beim Start des 2. Durchgangs auf (Zähler im Ersatz-`runTransaction`), löscht vorher `pushT` und stößt den 2. Durchgang nur selbst an, wenn noch kein fremder lief. App unverändert.
**Commit/Version:** siehe Git (nur `tests/smoke.mjs`, keine neue VERSION).
**Test:** derselbe Klicktest, lokal grün auch mit eingeschleustem Fremd-Abgleich.

## 18.12.2026 · iPhone-App: Karte hakt mit eingeschalteter Ebene „Cafés, Lokale & Sehenswertes“ (Ferdinand)

**Meldung:** Ferdinand 18.12. 16:10 (Sprachchat): Ist im Kartenfilter „Cafés, Lokale & Sehenswertes“ an, ist die Karte sehr hakelig und hängt; ohne die Ebene ist alles flüssig.
**Ursache (Code + MapLibre-Quelltext):** Die Ebene `yv-orte` (`Karte/OrteEbene.swift`) sortiert wie die Web-App mit `symbol-sort-key = rank + 0/20/300`. Der OMT-`rank` hat je Kachel viele verschiedene Werte (1 … 100+). MapLibre Native (`src/mln/layout/symbol_layout.cpp` `addSymbol`: neues Segment bei jedem neuen Sortwert; `render_symbol_layer.cpp`: bei `sortFeaturesByKey` jedes Segment einzeln gezeichnet) legt dadurch je Sortwert, Kachel und Art (Symbol, Text) einen eigenen Zeichenaufruf an – bei ~12 sichtbaren Kacheln tausende je Bild, bei jedem Verschieben/Zoomen. MapLibre GL JS (Web, v5.8.0) trennt Segmente nur bei `allow-overlap` (`canOverlap`, Übernahme von mapbox-gl-js #9751); die Orte überlappen nicht → dort ein Aufruf je Kachel. Darum ist nur die iPhone-App betroffen. Bilder (8 Stück, eins je Gruppe), Filter und Abfragen sind unauffällig: die Ebene wird nicht bei Kamerabewegungen neu gesetzt, `visibleFeatures` läuft nur beim Tippen.
**Lösung:** Sortwert in wenigen Stufen (`OrteEbene.rangStufen`: Rang < 10 / < 20 / < 40 / Rest, Aufschlag Sehenswertes 0 · übrige 2 · Kirchen 30) → höchstens 10 Werte, Vorrang wie bisher (Sehenswertes vor Lokalen, Kirchen zuletzt, wichtiger Rang zuerst).
**Web-App:** gleiche Ebene (`14-wege-orte.js` addPoiLayers), aber gl-js ohne diese Falle – keine Änderung.
**Commit:** Zweig iphone/karte-orte. **Test:** `YovamoTests/OrteEbeneTests` (≤ 12 Sortwerte, Vorrang), am iPhone prüfen.

## 18.12.2026 · Reaktion im Chat löst beim Verfasser weder Push noch Hinweis in der App aus (Ferdinand)

**Meldung:** Ferdinand 18.12. 08:15: „Wenn man im Chat auf eine Nachricht reagiert, bekommt derjenige, bei dem man reagiert hat, keine Push-Benachrichtigung beziehungsweise keine Benachrichtigung auch in der App.“
**Ursache (Code):**
1. **Push:** Der Server kennt nur `pushChat` (`onDocumentCreated` auf `chats/{cid}/msgs/{mid}`). Eine Reaktion ändert nur das Feld `rx` einer bestehenden Nachricht (`update`), es entsteht keine neue Nachricht – also lief nie eine Funktion. Push bei Reaktionen wurde nie gebaut (v749 baute nur den Hinweis in der App).
2. **Hinweis in der App, iPhone reagiert:** Die Web-App schreibt beim Reagieren zusätzlich `ev {k:"rx", to, …}` ins Chat-Dokument (nur das beobachten alle Geräte); daraus zeigt der Empfänger den Banner (`chEvSeen`). Die iPhone-App schreibt nur `rx.{uid}` (`GespraechModell.reagieren`), kein `ev` → beim Verfasser kommt nichts an.
3. **Hinweis in der App, Empfänger auf dem iPhone:** `ChatHinweis.pruefen` wertet nur `last` (neue Nachricht) aus, `ev` gar nicht → nie ein Banner für Reaktionen.
Nur Web → Web zeigte den Banner (und nur, wenn der Chat beim Empfänger nicht gerade offen ist).
Nebenfund: In der Action „Firebase Functions“ fehlte `storyherzpush` (und `pubschreiben`) in der run.invoker-Liste – ohne das Recht antwortet Cloud Run 403 und die Funktion läuft nie (vgl. 08.12.2026).
**Lösung:** (1) Neue Funktion `reaktionPush` (`onDocumentUpdated` auf msgs): Logik `neueReaktion`/`reaktionInhalt` in `functions/lib/push-logik.js` rechnet aus `rx` vorher/nachher die neue fremde Reaktion aus (Empfänger = `from` der Nachricht, nicht fälschbar); gleiche Schalter wie Chat-Push (Chat aus, stumm, blockiert, App offen, Ratenbremse). Service Worker: Mitteilung mit `rx` einzeln zeigen, nicht mit Nachrichten zusammenfassen, Chat nicht als ungelesen zählen. run.invoker-Liste ergänzt. (2)+(3) iPhone: `reagieren` schreibt `ev` wie die Web-App (Kern `ChatEreignis`), `ChatHinweis` zeigt Reaktionen/Stimmen auf eigene Nachrichten (Zweig iphone/chat-reaktion).
**Commit:** v1148 (main), Functions-Upload wartet auf Freigabe. **Test:** `functions/test/push-logik.test.mjs` („neueReaktion“, „reaktionInhalt“), Klicktest „Push bei Reaktion“, Kern `ChatEreignisTests`.

## 16.12.2026 · iPhone-App: Prüfung gegen Apples Leistungsregeln – weitere Verstöße (Ferdinand)

**Meldung:** Ferdinand 16.12. 22:08: „Prüfe auch, ob andere wichtige Apple-Regeln zum Thema Performance nicht eingehalten wurden.“
**Ursache (Code gegen Apple „Understanding and improving SwiftUI performance“, WWDC25 306, NSCache-Doku):**
1. `ReisenModell` entpackte bei jeder Änderung irgendeiner Reise den ganzen Reise-Text aller Reisen neu (Haupt-Thread) und setzte `reisen` auch ohne Änderung – Karte, Leiste und alle Seiten mit Reisen zeichneten neu.
2. Chat-Blasen bekamen eine neue Schließung (`aktion`) und einen neuen Umgebungswert (`nachrichtHalten`) bei jedem Neuzeichnen des Chats – SwiftUI hält sie dann immer für geändert (Scrollen, „Nach unten“-Knopf zeichneten alle sichtbaren Blasen neu).
3. `ChatBilder` rechnete Speicherkosten mit den gepackten Bytes – der Zwischenspeicher hielt so ein Vielfaches seiner 60-MB-Grenze an entpackten Bildern.
4. Reisepass/Profil: Land je Ort per Punkt-in-Polygon bei jedem Neuzeichnen des Profils neu berechnet.
5. Kartenseite setzte nach jeder Kamerabewegung `FreundeStandort.kartenBreite` (beobachtet) ohne Vergleich – die ganze Kartenseite samt Marken rechnete nach jeder Bewegung neu (Prüfung auf Ferdinands Mac).
6. Die Leiste (App-Gerüst) las für die Zahl am Reiter „Chats“ die ganze Chatliste – jedes „schreibt …“ anderer rechnete Leiste und Karte neu.
7. Chat-Hintergrundfoto wurde im `body` auf dem Haupt-Thread entpackt (Hängen beim ersten Öffnen eines Chats mit Foto-Hintergrund).
8. Fotos wurden in voller Größe entpackt (bis ~48 MB je Foto) und erst danach verkleinert – bei vielen Fotos droht Beenden wegen Speichermangel (Apple WWDC18 „Image and Graphics Best Practices“: direkt in Zielgröße mit ImageIO).
9. Mitteilungen hielten je gemeinsamer Reise einen Dauer-Horcher auf `priv/data` und entpackten bei jeder Änderung den ganzen Reise-Text, nur für Namen in Kommentar-Hinweisen (Akku ab App-Start).
10. `WeltModell` (Weltkarte/Reisepass) lief doppelt (Profil und Karte), entpackte bei jeder Änderung alle Reisen neu und baute je erledigtem Ort die Ortsliste neu (Orte × Orte).
11. Fotos im Chat (Mediathek, Kamera) wurden auf dem Haupt-Thread voll entpackt und zweimal neu gezeichnet; bei mehreren Fotos fror der Chat ein (Prüfung auf Ferdinands Mac).
12. Chat-Übersicht und offener Chat lasen bei jeder Änderung alle Chats bzw. alle 100 Nachrichten neu (auch bei einer Reaktion); jetzt nur geänderte Dokumente (`documentChanges`, `gelesenJe`).
**Lösung:** (1) nur geänderte Dokumente neu lesen (`documentChanges`), nur bei Änderung setzen; (2) `NachrichtZeile` Equatable + `.equatable()`, feste Schließung `HaltenWeiche`; (3) Kosten = Breite × Höhe × 4; (4) Land je Stelle gemerkt (`LaenderDienst.land`); (5) nur bei deutlicher Änderung setzen; (6) `ChatModell.reiterZahl` als eigener Wert, nur bei Änderung gesetzt; (7) Hintergrundfoto per `ChatBilder.vorbereiten`; (8) `FotoLader.verkleinert` (CGImageSourceCreateThumbnailAtIndex); (9) Reise-Text nur holen, wenn ein Kommentar kommt (im Hintergrund entpackt); (11) `EntwurfFoto.imHintergrund` mit ImageIO-Verkleinerung, Kamera im Hintergrund; Tagesformat im Chat einmal gebaut; (10) eine geteilte Instanz `WeltModell.geteilt`, Anteil je Reise gemerkt (`documentChanges`), Ortsliste einmal je Reise. Bericht mit allen geprüften Regeln: Projektdatei `leistung/apple-regeln-pruefung.md`.
**Commit:** Zweig iphone/schneller 16.12. **Test:** Kern `ChatTests`, `LeistungTests` (u. a. `fotoDirektInZielgroesse`), Ablauf-Tests Chat.

## 16.12.2026 · iPhone-App: Emojis kommen beim Tippen im Chat stark verzögert an, alles hängt (Ferdinand)

**Meldung:** Ferdinand 16.12. 21:55: „Wenn man einen Chat zum ersten Mal öffnet und dann die Emojis eintippt, dann kommen die sehr, sehr verzögert an und es hängt alles.“
**Ursache (Code, abgeglichen mit Apple „Understanding and improving SwiftUI performance“ und WWDC25 „Optimize SwiftUI performance with Instruments“):**
1. Der Eingabetext war ein `@State` der ganzen `GespraechAnsicht` und wurde in deren `body` gelesen (Textfeld, Mikrofon/Senden, `.onChange(of: text)`). Jeder Tastendruck rechnete daher den ganzen Chat neu: Filter über alle Nachrichten, Kopf, und jede sichtbare `NachrichtZeile` samt Menü, Haken und Reaktionen (die Zeilen bekommen Schließungen übergeben, SwiftUI kann sie nicht als gleich erkennen). Apple: Ansichten sollen nur von dem abhängen, was sie zeigen; Zustand, der Layout nicht betrifft, in eine eigene Ansicht.
2. Beim Tippen schreibt die App alle 4 s „schreibt …“ (`typ.{ich}`) ins Chat-Dokument. Firestore meldet die eigene Änderung sofort zurück, `ChatModell` setzte `chats` jedes Mal neu – damit rechneten Übersicht, Reiter-Zahl und jede Blase (Namen lesen `chats`) neu, obwohl sich für die Anzeige nichts änderte. Apple (WWDC25): Abhängigkeiten von einer ganzen geteilten Liste machen jede Zeile bei jeder Änderung neu.
3. Beim ersten Öffnen kommt beides auf das ohnehin teure erste Aufbauen (Verlauf, Bilder, erste Tastatur und Emoji-Tastatur des Systems).
Nicht am Gerät mit Instruments gemessen (kein Mac-Zugriff auf das iPhone aus der Cloud); Ursache aus dem Code und den Apple-Regeln.
**Lösung:** Eingabezeile als eigene Ansicht `EingabeZeile` mit Text als `@Observable EingabeText` – nur sie hängt vom Text ab; Tippen zeichnet den Verlauf nicht mehr neu. Eigener `typ`-Eintrag wird beim Lesen des Chats weggelassen (`Chat.tippt` ohne mich) und `ChatModell` setzt `chats` nur bei echter Änderung.
**Commit:** Zweig iphone/schneller 16.12. **Test:** `ChatTests.eigenesTippenAendertChatNicht` (Kern), `ChatAblaufTests` (Tippen/Senden).

## 16.12.2026 · iPhone-App: Karte deutlich träger als in der Web-App (Ferdinand)

**Meldung:** Ferdinand 16.12. 21:46: „Generell ist die Karte deutlich unperformanter. Gucke dir an, wie in der Web-App die Karte auch mit dem Vorladen drumherum das gemacht hat.“
**Vergleich Web ↔ iPhone (Code):** Web: Karte entsteht beim Start und bleibt (`#gl`, 10-karte.js); Stil und Kacheln liefert der Service Worker aus dem Zwischenspeicher (Stil sofort + Hintergrund, Kacheln bis 3000, `sw.js`); Punkte/Wege werden nur bei Änderung neu gesetzt. iPhone: (1) jede Karte holte ihren Stil erst aus dem Netz, bevor sie zeichnen konnte (`MapLibreKarte.stilLaden`, auch Profil-Weltkarte, Platzhalter, Standort setzen); (2) war zuletzt ein anderer Reiter offen, baute Apples TabView die Karte erst beim ersten Tipp; (3) MapLibre-Kachelspeicher nur 50 MB (Standard); (4) `KarteSeite.inhalt` lief bei jedem Neuzeichnen der Seite und baute dabei je Tag alle Orte neu (`Reise.stopps`) und je Ort alle Tage samt Kalender (`Reise.tag(von:)`) – Aufwand Tage × Orte.
Ferdinand 16.12. 22:00 ergänzt: auch bei lange offener App dauert der erste Tipp auf den Kartenreiter, bis die Karte überhaupt erscheint – das ist Punkt (2).
Nicht am Gerät gemessen (Auswertung folgt, getrennt nach gemessen/abgeleitet).
**Lösung:** `Leistung/KartenStil.swift` (Stil aus Gerätespeicher sofort, einmal je Start auffrischen, Kachelspeicher 200 MB), Kartenreiter unter dem Logo-Start aufbauen (`Hauptseiten` › `reiterNachStart`), `ReiseIndex` (Kern) für `inhalt` – gleiche Ausgabe, Aufwand Tage + Orte.
**Folgefehler 17.12. (Sammellauf rot, KarteAblaufTests „Tageslinie fehlt“, „Reise-Menü öffnet nicht“):** Mit dem Stil aus dem Gerätespeicher meldet die Karte ihre erste Kamera (ganze Welt) schon, bevor die Reise eingepasst ist; die neue Globus-Erkennung aus main (`amGlobus`, > 5000 km) schaltete dann auf Globus und verhinderte das Einpassen auf die Reise. Lösung: Globus-Erkennung erst nach der Start-Kamera (`startKamera`, nach `allesZeigen` bzw. spätestens 4 s).
**Commit:** Zweig iphone/schneller 16.12. **Test:** `ReiseIndexTests` (Kern), `LeistungTests.kartenStilAufbereiten`.

## 17.12.2026 · iPhone-App bleibt beim Start auf dem Logo stehen, auch nach Neustart (Ferdinand)

**Meldung:** Ferdinand 17.12. 07:47 nach `git pull` + xcodegen: App hängt, lädt danach nicht mehr, Logo bleibt stehen. Xcode zeigte „Fatal error: Range requires lowerBound <= upperBound“ in `Bezirke.swift:41`, aufgerufen aus `BezirkeModell.holen` (`BezirkeEbene.swift:100`).
**Ursache (Code + Xcode-Beleg):** Beim Start lädt die Karte die Bezirke des Reiseziels (Overpass). `Bezirke.kandidaten` ließ Verwaltungsgrenzen der Stufe 4–10 zu. Liegt das Ziel in einer großen Grenze der Stufe 10 (> 4 km), steht sie als feinste zuerst, und `abfrageUnter` baut `(c.stufe + 1...10)` = `11...10` – in Swift ein ungültiger Bereich, das beendet die App sofort (die Web-App baut daraus nur eine leere Liste). Unter Xcode hält der Debugger an dieser Stelle an, darum blieb das Logo stehen; weil das Ergebnis nie zwischengespeichert wurde, kam es bei jedem Start wieder.
**Lösung:** Stufe 10 ist kein Kandidat mehr (darunter gibt es keine feinere Stufe bis 10), und `abfrageUnter` gibt bei Stufe ≥ 10 `nil` zurück; `BezirkeModell.holen` geht dann zum nächsten Kandidaten. **Commit:** Zweig iphone/absturz. **Test:** Kern `BezirkeTests.stufeZehnKeinKandidatUndKeineAbfrage`.

## 16.12.2026 · iPhone-App: Reise-Menü › „Alle Reisen“: runde Reisebilder stehen schon links, der Rest fährt von rechts darüber (Ferdinand)

**Meldung:** Ferdinand 16.12. 21:12: „… die Bilder der Reisen sind schon auf der linken Seite und dann kommt der Rest von rechts …“
**Ursache (Code):** `ReiseMenueBlatt` wechselte die Seiten mit `.transition(.asymmetric(insertion: .move(edge:…).combined(with: .opacity), removal: .opacity))`. Die alte Seite (Hauptteil mit „Weitere Reisen“) blieb also an ihrem Platz und blendete nur aus. Ihre kräftigen runden Reisebilder sah man dabei noch links, während die neue Liste mit denselben Reisen von rechts darüberfuhr und sich auf die alten Bilder legte. Die Web-App schiebt den ganzen Inhalt gemeinsam (`tmPage`), dort tritt es nicht auf.
**Lösung:** Wechsel wie ein Push: neue Seite von rechts, alte Seite gleichzeitig nach links hinaus (zurück umgekehrt). Die Richtung steht in eigenem Zustand `vor` und wird vor dem Wechsel gesetzt, damit die alte Seite beim Entfernen dieselbe Richtung kennt. **Commit:** Zweig iphone/haupt. **Test:** Sichtprüfung am iPhone (Übergänge prüfen die Oberflächentests nicht).

## 16.12.2026 · iPhone-App: Reise-Kachel oben links öffnet das Reise-Menü nicht, wenn Suche, Gemerkt oder Tagesplan unten offen ist (Ferdinand, Sprachchat)

**Meldung:** Ferdinand 16.12. 19:43: Knopf reagiert, Menü geht nicht auf; die Tag-Kapsel funktioniert dagegen.
**Ursache (Code):** Suche/Gemerkt/Plan sind ein Blatt (`bereich`), Reise-Menü/Kartenebenen/Tavi/Rückblick ein zweites (`blatt`) an derselben Ansicht (KarteSeite). SwiftUI zeigt pro Ansicht nur ein Blatt; das zweite wird stumm verworfen. Die Tag-Kapsel ist ein `Menu` am Knopf, kein Blatt – darum ging sie.
**Lösung:** `blattOeffnen` nutzt `mitPlatz` wie die Ortskarte: offener Bereich fährt weg, danach öffnet das Menü; beim Schließen kommt der Bereich in alter Höhe zurück (nicht, wenn eine Seite geöffnet wurde). **Commit:** Zweig iphone/haupt 16.12. **Test:** keiner (Simulator-Oberflächentest möglich, noch offen); FALLEN 2.

## 16.12.2026 · Freund, der seinen Standort teilt, steht doppelt auf der Karte (zwei Zeichen übereinander, verschieden groß) (Ferdinand, Web + iPhone)

**Meldung:** Ferdinand 16.12. 21:10: „Das Standortzeichen von demjenigen, der den Standort mir mitteilt, ist doppelt auf der Karte, übereinander liegend in verschiedenen Größen.“
**Ursache (Code):** Es gibt zwei unabhängige Standort-Wege: „Standort mit Mitreisenden“ (`trips/{id}/loc/{uid}`, Web `drawLocs` lila Kreis r 13, iPhone Marke `r|…`) und „Standort mit Freunden“ (`loc`, Web `frlDraw` Profilbild r 17, iPhone Marke `f|…`). Ist der Freund zugleich Mitreisender der laufenden gemeinsamen Reise (die beiden Testkonten sind das), sendet sein Gerät auf beiden Wegen, und beide Ebenen zeichnen ihn – ohne voneinander zu wissen (`13-kartenpunkte.js`: `drawLocs() + frlDraw()`; iPhone `KarteSeite.marken`). Daher zwei Zeichen an derselben Stelle in zwei Größen.
**Lösung:** Eine Person nur einmal: steht sie schon als Mitreisende (frisch, ≤ 45 Min.) auf der Karte, lässt die Freunde-Ebene sie weg (Web `frlDraw` überspringt Personen aus `LOCMK`; iPhone `FreundeStandort.gruppen(ohne:)` mit den sichtbaren Mitreisenden, gleiche Liste auch für Antippen). **Commit:** main v1133 + Zweig iphone/haupt. **Test:** „Standort mit Freunden: Mitreisender, der auch als Freund teilt, nur einmal auf der Karte“.

## 16.12.2026 · Zwei Personen an derselben Stelle: man sieht nur eine (Ferdinand, Web + iPhone)

**Meldung:** Ferdinand 16.12. 22:21: „Wenn 2 Leute am gleichen Standort sind, wird aktuell nur einer angezeigt.“
**Ursache (Code):** Nur die Freunde-Ebene bündelt nahe Personen mit Zahl (`frlDraw`, iPhone `StandortLogik.buendeln`). Die Mitreisenden-Ebene (`drawLocs`, iPhone Marken `r|…`) zeichnete jede Person einzeln und ohne Rücksicht auf die Freunde. Seit der Korrektur am selben Abend (doppeltes Zeichen) erschien ein Freund, der auch Mitreisender ist, nur noch als lila Mitreisenden-Punkt, also ungebündelt. Stand er neben einem zweiten Freund, lagen ein Profilbild und ein lila Punkt genau übereinander.
**Lösung:** Wer als Freund teilt, erscheint nur als Freund (Profilbild, gebündelt). Mitreisende direkt neben einem Freund zählen in dessen Zahl mit (Web `LOCNEAR`, iPhone `extra`), die Karte des Freundes nennt sie mit „Auch hier: …“. Mehrere Mitreisende an einer Stelle werden ein Kreis mit Zahl und „Anna +1“, beim Antippen „Anna und Ben sind hier“. **Commit:** main v1139 + Zweig iphone/haupt. **Test:** „Standort mit Freunden: mehrere Personen an einer Stelle zeigen eine Zahl“.

## 16.12.2026 · iPhone-App: Seiten sind beim ersten Öffnen langsam (erster Tipp auf „Chats“, erstes Öffnen eines Chats)

**Meldung:** Ferdinand 16.12. 18:26: „App ist generell relativ langsam – vor allem, wenn man Sachen zum ersten Mal aufmacht“, 18:27: „nicht beim Öffnen der App, sondern wenn man das erste Mal auf Chats klickt oder das erste Mal auf einen Chat“.
**Ursache (Code, Apple-/Firebase-Doku):**
1. Apples `TabView` baut einen Reiter erst beim ersten Antippen. `ChatModell.starten` hing am `.task` der `ChatSeite` – die Firestore-Abfragen (`chats`, `chread`, `chcfg`, je Person `profiles`) begannen also erst beim ersten Tipp auf „Chats“. Nebenfund: die Zahl ungelesener Chats am Reiter blieb bis dahin 0.
2. Ein nie geöffneter Chat hat keinen Verlauf im Firestore-Zwischenspeicher; der Horcher (`limit(toLast: 100)`) liefert dann erst nach einer Server-Runde (Firestore gibt einen leeren Zwischenstand nicht aus).
3. Bilder wurden auf dem Haupt-Thread entpackt: `ChatPersonen.uebernehmen` (Base64 + Verkleinern je Profil), `DatenBild` (Base64 im `body` jeder Bild-Nachricht), `FotoLader` (Datei lesen und `UIImage(data:)` im MainActor-Task; `UIImage(data:)` entpackt erst beim ersten Zeichnen, ebenfalls auf dem Haupt-Thread).
Nicht nachgemessen am Gerät (Cloud ohne Mac/iPhone): Messpunkte in der Konsole (Kategorie „Leistung“) zeigen künftig „Vorladen beginnt“, „Chat-Verläufe vorgeladen“, „Chat-Verlauf da nach … ms, aus Zwischenspeicher: …“.
**Lösung:** `Leistung/Vorladen.swift`: 1,2 s nach dem Start Chats, Sperrliste, Freunde, danach Entdecken vorladen; Verläufe der 8 neuesten Chats mit derselben Abfrage in den Zwischenspeicher und als geladenen Verlauf ablegen (liegt schon einer auf dem Gerät, nur Nachrichten nach der letzten gespeicherten = kleine Lesekosten), Vorschaubilder vorbereiten. Entpacken immer im Hintergrund mit `preparingForDisplay()`/`preparingThumbnail` (`ChatBilder.vorbereiten`, `DatenBild`, `FotoLader`, Profilbilder im Chat über `FotoLader`). Nebenfund behoben: Profilbilder im Chat lasen nur das alte Feld `photo`, nicht `photoSt` (Storage) – neue Profilbilder fehlten im Chat. Firestore-Indizes für den Zwischenspeicher selbst anlegen lassen (`enableIndexAutoCreation`).
**Commit:** Zweig iphone/schneller 16.12. **Test:** `YovamoTests/LeistungTests`.

## 16.12.2026 · iPhone-App: untere Leiste nach links verschoben und schmaler („Karte“ am linken Rand, rechts Lücke) (Ferdinand, echtes iPhone, Profil)

**Meldung:** Ferdinand 16.12. 18:25 (Bild): Leiste im Profil nicht mittig, „Karte“ klebt links, rechts Lücke.
**Ursache (Code + Apple-Doku):** `LeisteGroesse` (Haupt/Leiste.swift, b5c01f5c, 14.12.) machte die Leiste beim Scrollen kleiner, indem sie `UITabBar.transform` (Skalierung 0,8 um die Unterkante) setzte. Den Rahmen der Leiste legt aber UIKit selbst fest (Reiterwechsel, Abzeichen, Drehen, Sicherheitsränder). Apple-Doku `UIView.transform`: ist die Transformation nicht die Identität, ist `frame` undefiniert. Setzt UIKit den Rahmen, während die Leiste klein ist, stimmen danach Breite und Mitte nicht mehr – beim Zurücksetzen auf volle Größe bleibt sie schmaler und verschoben. Nicht im Simulator-Test, weil dort nie während des Kleinseins neu ausgelegt wird.
**Lösung:** Rahmen der Leiste nie mehr transformieren; nur die Darstellung der Inhalte (`layer.sublayerTransform`, Feder-Animation) skalieren, eine alte `transform` wird auf Identität gesetzt. Gilt für alle Seiten (eine Leiste). **Commit:** Zweig iphone/haupt 16.12. **Test:** keiner möglich (nur am Gerät); FALLEN 11.

## 16.12.2026 · iPhone-App: Chats › ⋯ › Archivierte Chats bei leerem Archiv = weiße Seite (Mac-Prüfer, main 5e25e460)

**Ursache (Code):** `ChatListe(archiv: true)` zeigte nur `ForEach(l.archiviert)` – ohne archivierte Chats eine leere `List` ohne Hinweis. Die Web-App (`chArcBody`, 08i) zeigt immer den Hinweis „Archivierte Chats bleiben hier …“ und leer „Keine archivierten Chats“.
**Lösung:** Hinweis oben und `ContentUnavailableView("Keine archivierten Chats")` wie Web. **Commit:** Zweig iphone/chat 16.12. **Test:** `testArchivUeberMenue`.

## 16.12.2026 · iPhone-App: Voller Wisch „Archivieren“ zeigt „Ändern fehlgeschlagen“ und nimmt auch das vorherige Fixieren zurück (Mac-Prüfer, Simulator main 253888c6)

**Ursache (Code):** `ChatModell.einstellen` (ChatVerwalten.swift) setzte bei einem Schreibfehler `lokal[cid] = nil` – damit verschwanden auch frühere, noch nicht vom Server bestätigte Änderungen desselben Chats. In der Vorschau ohne Firebase schlug jedes Schreiben fehl.
**Lösung:** ohne Firebase nur lokal (`guard FirebaseStart.an`), bei Fehler nur die eine Änderung zurücknehmen (vorheriger lokaler Stand, falls inzwischen nichts Neues kam). **Commit:** Zweig iphone/chat 16.12. **Test:** Oberflächentests in der Vorschau `chat-ablauf` (Archivieren/Fixieren klickbar).

## 16.12.2026 · iPhone-App: Aus dem (archivierten) Chat rauswischen führt erst wieder ins Archiv bzw. in den Chat, erst danach zurück; Leiste unten im Chat sichtbar (Ferdinand, Sprachchat)

**Meldung:** Ferdinand 16.12.: „Wenn man aus dem Chat rauswischt, kommt man noch mal in den Chat und erst dann zurück – vor allem bei archivierten Chats.“
**Nachgestellt:** neuer Oberflächentest `YovamoUITests/ChatAblaufTests` (Vorschau `chat-ablauf`, Bilder im Zweig `ablauf-bilder-iphone-chat`). Lauf 49686801299: Archiv › Clara › Rauswischen → „Archiviert“ › nochmal Wischen → wieder „Archiviert“ statt „Chats“ (Seite lag doppelt im Stapel).
**Ursache (Code + Apple-Doku):** Die Übersicht war eine `List(selection:)` mit `NavigationLink(value:)`-Zeilen. Mit einer Auswahl-Bindung behandelt SwiftUI den Tipp auf einen Wert-Link zusätzlich als Auswahl und schiebt den Wert erneut auf den Pfad. Dazu kamen Ziele neben dem Pfad (`navigationDestination(item:)` für „Mehr › Info“, Ansichts-Links in der Chat-Info): laut „Understanding the navigation stack“ räumt SwiftUI Ansichts-Ziele beim nächsten Wert-Push ab und schiebt neu. Die Leiste im Chat: die Übersicht setzte `.toolbar(.visible, for: .tabBar)` fest – das gewann gegen `.hidden` im geöffneten Chat.
**Lösung:** Auswahl-Bindung nur im Auswahlmodus (`List(selection:)` nur dann), „Mehr › Info“ als Wert `ChatZiel.info` auf den Pfad, Chat-Info-Unterseiten über ein `navigationDestination(item:)`, Leiste `.automatic` statt `.visible`. Fixierte Kreise als UIKit-Reihe (`FixierteReihe`).
**Commit:** Zweig iphone/chat e396af4 + 8a461d55 (Wischen grün in Lauf 49694612692: testArchivierterChatRandWischen, testArchivierterChatMitteWischen, testArchivZurueck, testChatRandWischen, testFixierteChatsOeffnen), Leiste 16.12. folgend. **Test:** `ChatAblaufTests`.

## 16.12.2026 · iPhone-App: Tavi-Hinweis „Tag 4 ist noch leer – Plan vorschlagen?“ liegt oben links über Zurück und sperrt die Reiseseite (Mac-Prüfer, main 311cb070)

**Meldung:** Mac-Prüfer 16.12., Bild Projektdatei `ablauf-2026-12-16-planer-planer-hinweis-verdeckt-kopf.jpg`: Sprechblase oben links über ‹ und Titel; solange sie da ist, kommt man nicht zurück.
**Ursache:** `TaviKnopf` zeigt die Sprechblase als `.popover` am Knopf. Der Knopf steht in `ToolbarItem` (ReiseAnsicht). Unter iOS 26 werden Toolbar-Inhalte neu eingebettet; verankerte Präsentationen aus Toolbar-Knöpfen sitzen dort falsch bzw. erscheinen gar nicht (Apple-Foren 804298 Bestätigungsdialog, 804587 popoverTip an Toolbar-Knöpfen). Ein Popover ist modal: jeder Tipp daneben schließt nur die Blase, Zurück reagiert nicht.
**Lösung:** `TaviKnopf(mitBlase: false)` im Navigationskopf; neue `TaviHinweisBlase` als Überlagerung oben rechts unter dem Kopf (nicht modal, gleiche Regeln: einmal am Tag je Anlass, ~6 s, Tipp → Vorschlagsblatt). Eingebaut in Reiseseite und Zielseite, Ortskarte ohne Blase (kein Anlass). Andere Toolbar-Stellen (Chat, fremdes Profil, Ankündigen-Tipps) an Koordinator gemeldet.
**Commit:** Zweig iphone/planer (siehe git log „Tavi-Hinweis“). **Test:** keiner automatisch (Mac-Prüfer-Ablauf planer-planer).

## 16.12.2026 · iPhone-App: Listen springen nach jeder Änderung (Tagesplan, Gemerkt, Planer) und Zurück landet an der falschen Stelle (Ferdinand: „unflüssige Übergänge“, Abgleich Planer-Thread)

**Meldung:** Ferdinand allgemein (16.12. Sprachchat): unflüssige Übergänge, Rein-/Rauswischen landet an der falschen Stelle.
**Ursache 1 (Code):** Alle Reise-Änderungen laufen über `reiseAendern` → `Task { await modell.aendern(a) }` (Planer/PlanerBausteine.swift). Der neue Stand wird erst im Task gesetzt (`ReiseModell.zeigen`) bzw. kommt vom Firestore-Horcher (`zusammensetzen`). Ein `withAnimation { reiseAendern(…) }` an der Tippstelle erreicht diese spätere Zuweisung nicht – SwiftUI-`List` übernimmt Änderungen ohne Animation im Vorgang sofort: Zeilen springen (erledigt abhaken, Reihenfolge, Einplanen, Löschen, Nächte). Zusätzlich wurde jeder gleiche Server-Stand neu zugewiesen und alles neu gezeichnet.
**Ursache 2 (Apple-Doku „Understanding the navigation stack“):** „If you attempt to push a value while a view-destination link is on the stack, SwiftUI pops all view destinations and pushes the value's destination.“ Profil › Gelöschte Reisen (`ReisenSeite`) öffnete die Reise mit `NavigationLink { ReiseAnsicht }` in einem Stapel mit Pfad; Planer/Tagesplan/Einstellungen sind Wert-Links → die Reiseseite wurde dabei abgeräumt, Zurück führte nicht zur Reiseseite.
**Lösung:** `ReiseModell.setzen`: gleicher Stand = nichts tun, geänderter Stand derselben Reise = `withAnimation(.smooth)` (gilt für eigene Änderungen und Änderungen anderer). `ReisenSeite` öffnet die Reise per `NavigationLink(value:)` (Ziel `ReiseKopf` im Profil-Stapel).
**Commit:** Zweig iphone/planer 16.12. **Test:** keiner automatisch (Swift-Oberfläche), Prüfung am iPhone.

## 14.12.2026 · iPhone-App: Kompakter Plan zeigt unmögliche Wegzeiten (Auto „1.161 min“, Web 297 min) und × ist abgeschnitten (Ferdinand, IMG_3476/3477)

**Meldung:** Tagesleiste links auf der Karte → Plan: Auto 1.161 / 573 / 575 / 1.181 min, Web zeigt für dieselben Etappen 297 / 143 min. Oben rechts ragt das × über den Rand, ⋯ und × überlappen.
**Ursache (Code):** `KompakterPlan.etappe` (apple/Yovamo/Karte/KartenTeile.swift) zeigte immer `Wegart.minuten(Luftlinie)` – eine Schätzung mit 7 m/s (≈ 25 km/h Stadtverkehr, wie Web `carEst`). Für Etappen über Hunderte km (Las Vegas → Los Angeles) ergibt das ≈ 4-fache Zeit. Die Web-App zeigt stattdessen die Dauer des echten Weges (OSRM/Valhalla) und die Schätzung nur als Rückfall. Die Wege der Karte holte die App zudem über Apples MKDirections – auf einer MapLibre-Karte lizenzrechtlich nicht erlaubt (DPLA Anhang 6) und ohne Dauer an den Plan weitergegeben. Das × war `Button(role: .close)` mit `.glass` + `.controlSize(.small)` neben zwei `fixedSize`-Texten in der Kapsel: die Kopfzeile wurde breiter als die 300-pt-Insel, das × wurde hinausgeschoben.
**Lösung:** `KartenWegeModell` holt die Tageswege über `NavigationModell.wegHolen` (Valhalla, sonst OSRM, nacheinander, wie Web) und liefert Linie UND Sekunden; der Plan zeigt die echte Dauer, solange sie lädt „…“, ohne Ergebnis/ÖPNV die Schätzung. Kopf: Kapsel-Texte kürzen sich (`lineLimit`), ⋯ und × sind feste 30-pt-Kreise.
**Commit:** Zweig iphone/haupt 14.12. **Test:** keiner automatisch (Netz), Prüfung am iPhone.

## 14.12.2026 · iPhone-App: Profil › Reisen – Filter „Beobachtet“ bricht zweizeilig um (Ferdinand, iPhone, per Sprache)

**Meldung:** Im Profil im Reiter Reisen steht in der Filterreihe (Alle · Beobachtet · Ziele …) „Beobachtet“ auf zwei Zeilen.
**Ursache (Code):** `apple/Yovamo/Profil/ProfilSeite.swift`: Kapseln Alle/Beobachtet/Ziele/Status-Menü und rechts der Ansicht-Umschalter lagen in einem festen `HStack` ohne Scrollen. Wird die Reihe zu breit (Zahl an „Alle“ und „Beobachtet“, Status-Kapsel, schmales iPhone), staucht SwiftUI die Kinder; `KapselText` hatte kein `lineLimit(1)`/`fixedSize`, also brach der längste Text („Beobachtet“) um. Web (`.pfo-chips`) lässt die Reihe stattdessen seitlich wischen.
**Lösung:** `KapselText` und Status-Kapsel einzeilig mit `fixedSize()`; Kapseln in einer waagrechten `ScrollView` wie Web (federt nur bei Überbreite), Ansicht-Umschalter bleibt fest rechts.
**Commit:** Zweig iphone/planer 14.12. **Test:** keiner automatisch, Prüfung am iPhone.

## 14.12.2026 · iPhone-App: Profil › Foto-Raster – Tipp auf den Reiter „Stecknadel“ öffnet das Foto darunter (Ferdinand, iPhone)

**Meldung:** Im Profil bei offenem Foto-Raster: Tipp auf das Stecknadel-Symbol der Reiterleiste öffnet ein Foto aus der ersten Rasterzeile statt den Reiter zu wechseln.
**Ursache (Code):** Rasterzellen zeigen das Foto per `FotoFlaeche` (apple/Yovamo/Fotos/FotoLader.swift) mit `.resizable().scaledToFill()` + `.clipped()`. `.clipped()` schneidet nur die Darstellung ab, die Tippfläche bleibt so groß wie das ganze, überstehende Bild. Hochformat-Fotos ragen dadurch unsichtbar nach oben über die Reiterleiste (liegt nur 2 pt über dem Raster), und der Knopf der Zelle fängt den Tipp ab.
**Lösung:** `.contentShape(Rectangle())` direkt nach `.clipped()` in `FotoFlaeche` (gilt für alle Raster) sowie in den Zellen von `BeitragsFotos` und „Fotos zuordnen“. Regel in docs/FALLEN.md (7).
**Commit:** Zweig iphone/fotos-profil 14.12. **Test:** keiner automatisch (Tippflächen im Simulator-Test nicht prüfbar), Prüfung am iPhone.

## 14.12.2026 · iPhone-App: Halten hebt die ganze Fixiert-Zeile an, Kapseln und Namen unterstrichen (Ferdinand, iPhone, Bild IMG_3471)

**Meldung:** Nach dem Fix darunter hob Gedrückthalten eines fixierten Kreises weiter die GANZE Zeile als weißen Balken an; Filter-Kapseln, Namen unter den Kreisen und das „A“ waren unterstrichen.
**Ursache (Code):** (1) `.draggable` (Halten+Ziehen zum Sortieren) gilt in einer `List` für die ganze Zelle – iOS hebt beim Halten die Zelle als Zieh-Vorschau an, die eigene Scrollfläche half nicht. (2) Ferdinand hat in den Bedienungshilfen „Tastenformen“ an: iOS unterstreicht dann Text in Knöpfen mit `.borderless`/`.plain`.
**Lösung:** (1) Kein `.draggable` in Listenzeilen; Umsortieren der fixierten über „Nach links/Nach rechts“ im Halten-Menü. (2) Kreise und Kapseln reagieren per Tippen (`onTapGesture`, als Knopf für VoiceOver gekennzeichnet) statt als `Button` – so keine Unterstreichung und eigene Tippfläche in der Listenzeile; außerhalb von Listen eigener Knopfstil `KreisStil`. Regel in apple/README.md Prüfliste.
**Commit:** Zweig iphone/chat 14.12. **Test:** keiner automatisch (Tastenformen/Halten nur am Gerät), Prüfung am iPhone.

## 14.12.2026 · iPhone-App: Fixierter Chat zeigt beim Halten keine Vorschau, Antippen färbt die ganze Zeile grau (Ferdinand, iPhone)

**Meldung:** Chats › fixierte Kreise: Gedrückthalten zeigt keine Vorschau (anders als bei normalen Chat-Zeilen); Antippen eines Kreises hinterlegt die ganze Zeile grau.
**Ursache (Code):** Die Kreise lagen direkt in EINER Zeile der `List`. Die Liste behandelt die Zeile als ein Ganzes: Tippen hebt die ganze Zelle hervor (grau, bei NavigationLinks erst recht), und das Halten ging an die Zelle bzw. an `.draggable` (Ziehen zum Sortieren) statt an das `contextMenu` mit Vorschau des einzelnen Kreises. Normale Chat-Zeilen haben je Zelle nur ein Element, dort passt es.
**Lösung:** Kreise in eine eigene waagrechte `ScrollView` in der Zeile (`containerRelativeFrame`, federt nur bei Überbreite). Darin bekommen Kreise Tippen, Halten-Vorschau und Ziehen selbst, die Zelle wird nicht mehr hervorgehoben. Zusammen mit dem Eintrag darunter (Knöpfe `.borderless`).
**Commit:** Zweig iphone/chat 14.12. **Test:** keiner automatisch, Prüfung am iPhone.

## 14.12.2026 · iPhone-App: Bei zwei fixierten Chats geht immer der letzte auf, Zurück führt zum davor (Ferdinand, iPhone)

**Meldung:** Chats › Leiste „Fixiert“ mit 2 Chats: Tippen auf einen öffnet immer den zuletzt fixierten; Zurück aus dem Chat führt in den anderen fixierten Chat statt in die Liste.
**Ursache (Code):** `FixierteChats` (apple/Yovamo/Chat/ChatSeite.swift) legte alle Kreise als `NavigationLink(value:)` in EINE Zeile der `List`. SwiftUI macht aus einer Listenzeile mit NavigationLinks eine einzige Tippfläche und löst beim Tippen alle Links der Zeile aus – beide Ziele landen auf dem Pfad, sichtbar ist der letzte, Zurück zeigt den davor. `.buttonStyle(.plain)` ändert daran nichts. Gleiches Muster steckte in den Kreisen im Kopf der Chat-Info (Suchen/Profil/Orte-Karte/Stumm).
**Lösung:** Kreise als `Button` mit `.buttonStyle(.borderless)` (eigene Tippfläche je Knopf) – Fixiert hängt über `\.chatOeffnen` an den Pfad der Chat-Seite an, Chat-Info nutzt ein Ziel (`navigationDestination(item:)`). Regel: in einer Listenzeile nie mehrere NavigationLinks; in apple/README.md Prüfliste ergänzt.
**Commit:** siehe Zweig iphone/chat 14.12. **Test:** keiner automatisch (SwiftUI-Listen-Tippen im Simulator nicht im Test), Prüfung am iPhone.

## 13.12.2026 · Gedrückt gehaltene Chat-Nachricht rutscht unter die Reaktionsleiste (gefunden beim Klicktest, v1124)

**Meldung:** Klicktest „Chat: Nachricht gedrückt halten …“ schlug fehl, nachdem das Menü den Punkt „Melden“ bekam (eine Zeile höher): Reaktionsleiste überdeckte die Nachricht um 12,5 px.
**Ursache (gemessen):** Die Kopie der Nachricht wird per `transform: translateY(dy)` hochgeschoben und von `fxLift` per `scale: 1.08` angehoben. `scale` wirkt um `transform-origin` der Ausgangslage, dadurch wird auch `dy` um ~8 % vergrößert (dy −208 → Blase 19 px höher, dy −253 → 22,5 px). Je weiter die Nachricht wandert, desto mehr rutscht sie unter die Leiste – mit dem längeren Menü über die Grenze.
**Lösung:** `transform-origin` um `dy` versetzen (`chActM.dy`, Wrapper `chActOpen` in `26-effekte.js`), damit die Nachricht um ihre neue Mitte wächst.
**Version:** v1124. **Test:** „Chat: Nachricht gedrückt halten …“ (Menü enthält jetzt „Melden“).

## 12.12.2026 · „Ort merken“ (Karte › Gemerkt › +) springt beim Erscheinen hin und her

**Meldung (Ferdinand 11.12., Sprachchat):** Das Formular „Ort merken“ springt beim Erscheinen hin und her (iPhone).
**Ursache (mit Beleg, Bild-für-Bild-Messung mit vorhergesagter Tastatur):** Der Knopf `newwish` fokussierte das Feld „Name“ im selben Tipp. Im Tipp lässt `kbAutoFocus` den Fokus durch, iOS öffnet die Tastatur mitten ins Einfahren. Der Bereich wuchs dadurch zweimal (Vorhersage bis zur Kapsel 613→730 px, dann beim echten Öffnen 788 px, weil `--nbx` erst mit `body.kb` auf 0 geht), die Tastatur-Bewegung (`kbFlip`, WAAPI) überdeckte das Einfahren (`srup`), danach lief `srup` weiter und am Ende sprang die Oberkante von 441 auf 56 px.
**Lösung:** (1) `kbOpening` in `kbAutoFocus` (`09-profil.js`): Fokus auf ein Feld in einem noch einfahrenden Bereich (`.sh-in`) gilt als Fokus ohne Fingertipp, außer der Finger lag auf dem Feld selbst – gilt für alle Bereiche, die beim Öffnen ein Feld fokussieren (Neue Liste, Neue Reise …). (2) `kbFlip` beendet `.sh-in`, wenn ein einfahrender Bereich für die Tastatur wächst, und gleitet von der sichtbaren Lage in einer Bewegung an die Endlage. (3) `--nbx:0` schon bei der vorhergesagten Tastatur (`.sh-kb[style*=--shkb]`), damit der Bereich nur einmal wächst.
**Version:** v1117. **Test:** „Ort merken (Gemerkt › +): fährt ruhig ein …“.

## 12.12.2026 · Tipp auf Push-Mitteilung öffnet die App abgemeldet

**Meldung (Ferdinand, Sprachchat 12.12.):** Push kommt, Tipp darauf, App öffnet sich – aber abgemeldet statt im Chat. Die App lief vorher im Hintergrund.

**Ursache (wahrscheinlich, am iPhone nicht nachgestellt):** Die App kennt keinen eigenen Abmelde-Weg außer „Abmelden“/„Konto löschen“; die Anmeldung erscheint nur, wenn Firebase `onAuthStateChanged(null)` meldet. Firebase Auth liest die Anmeldung aus IndexedDB (`firebaseLocalStorageDb`). WebKit 277615 (Duplikat von 309386, Fix angekündigt): Liegt eine Home-Bildschirm-App länger im Hintergrund, beendet iOS bei Speicherdruck den Speicher-Prozess; danach ist IndexedDB nicht lesbar („Connection to Indexed Database server lost. Refresh the page to try again“), bis die Seite neu geladen wird. Holt der Tipp die App zurück bzw. lädt er sie neu (navigate), findet Firebase keine Anmeldung → Anmeldeseite, obwohl die Anmeldung auf dem Gerät noch liegt (Discourse-Bericht: „PWA auf iOS verliert Anmeldung, App beenden stellt sie wieder her“). Ausgeschlossen: falsche Adresse im `navigate` (Server und Service Worker nutzen exakt `…/Reiseplanung/`, Groß-/Kleinschreibung geprüft: kleingeschrieben 404), Ladezustand (Anmeldung wird erst nach Antwort von Firebase gezeigt).

**Lösung (v1116):** `authZweifel` in `04-konto-freunde.js`: Meldet Firebase „abgemeldet“, ohne dass die Person sich bewusst abgemeldet hat (Merker `rp-angem`, gelöscht von `authAbsicht()` vor Abmelden/Konto löschen, oder eben noch angemeldet), bleibt die Oberfläche stehen; nach 1,2 s ohne Rückkehr der Anmeldung wird die Seite einmal mit `?rpneu=1` (+ `chat=` aus der Mitteilung) neu geladen. Ist sie danach immer noch abgemeldet (z. B. Passwort woanders geändert), erscheint die Anmeldung – keine Schleife. Jeder Fall steht in `rp-authlog`; „/push“ im Chat zeigt es („Anmeldung auf diesem Gerät“). Damit lässt sich beim nächsten Auftreten belegen, ob es dieser Weg war.

**Test:** „Unerwartet abgemeldet (Push-Tipp) …“.

**Runde 2 (Ferdinand 12.12. 12:22, v1116, Screenshots):** Nach dem Tipp NICHT abgemeldet (keine Anmeldeseite), aber Profil „Kein Benutzername“, 0 Freunde, Chat „Freund“ ohne Nachrichten; die Reisen (lokal auf dem Gerät) sind da. Also: Anmeldung im Speicher der Seite noch da, aber **Firestore liefert nichts mehr**. Gleiche Ursache, anderer Teil: Firestore läuft mit `enablePersistence` über IndexedDB; ist der Speicher-Prozess weg, scheitert Firestore dauerhaft („FIRESTORE INTERNAL ASSERTION FAILED: AsyncQueue is already failed: An internal error was encountered in the Indexed Database server“, Ionic-Forum 170916 „App im Hintergrund, beim Zurückkommen tot, nur Neustart hilft“; firebase-js-sdk 1533) oder Abfragen hängen stumm (firebase-js-sdk 7132). Wahrscheinlich war das auch der eigentliche Zustand in Runde 1 („laut Profil ausgeloggt“). „/push“ ging nicht, weil der Chat ohne Firestore nicht sendet.

**Lösung Runde 2 (v1118):** (1) Fehlerfänger (`errNote`, 01-grund.js): Meldungen wie „AsyncQueue is already failed“/„Indexed Database server“/„Connection to Indexed Database“ → `fsNeuLaden`. (2) Nach > 30 s im Hintergrund beim Zurückkommen `fsPruef`: eigenes Profil am Server abfragen; Speicherfehler/`internal` → neu laden; hängt sie zweimal 8 s trotz Netz → neu laden. Neuladen höchstens alle 2 Min., offener Chat bzw. Chat aus der Mitteilung bleibt (`?chat=`). Diagnose ohne Chat: jeder Schritt steht jetzt auch in Einstellungen › Daten › Fehlerprotokoll („Anmeldung/Datenbank: …“). Test „Datenbank nach Hintergrund tot …“.

**Runde 3 (Ferdinand 12.12. 12:34–12:36, v1118):** Wieder leer. Fehlerprotokoll: „Tipp auf Mitteilung erkannt (angemeldet)“ und in derselben Sekunde „Start mit Chat aus Mitteilung“, **kein** Datenbank-Fehler. Ferdinand: „Wenn ich die App einfach so anklicke, ist alles gut.“ **Ursache (jetzt eingegrenzt):** Tipp aufs Symbol holt die laufende Seite nach vorn; Tipp auf die Mitteilung lädt über `navigate` eine **zweite Seite** mit `?chat=`, während die alte eingefroren weiterlebt. Firestore lief mit `enablePersistence({synchronizeTabs:true})`: Dabei holt nur die „führende“ Seite Daten vom Server, weitere Seiten bekommen sie über den gemeinsamen Speicher. Führend blieb die alte, eingefrorene Seite → die neue bekam nichts, ohne Fehler (vgl. firebase-js-sdk 2555, Tab-Abgleich nach Ruhezustand). Anmeldung und Reisen (eigener Speicher) waren da – passt genau zum Bild. Runde 1/2 hatten dieselbe Ursache; die Vermutung „Speicher-Prozess beendet“ traf nicht den Kern (Schutz bleibt drin).

**Lösung Runde 3 (v1119):** `enablePersistence({synchronizeTabs:false})`: jede Seite lädt selbst; ist der Speicher noch von der alten Seite belegt, läuft Firestore in der neuen ohne Gerätespeicher, aber mit Server. Zusätzlich Prüfabfrage 3 s nach Start über eine Mitteilung, Antwortzeit und Speicherzustand im Fehlerprotokoll.

**Runde 4 (Ferdinand 12.12. 16:58, v1121, Fehlerprotokoll):** 16:58:11 Start aus Mitteilung, Speicher ok (also kein Tab-/Speicherproblem mehr), Prüfabfrage am Server hängt 2 × 8 s → 16:58:38 Neuladen → danach antwortet sie in 9 ms. **Ursache (offizielle Quelle):** Firebase-Issue firebase-js-sdk 9789 „Firestore reads hang ~30 s on Safari 26.4+“: Firebase-Team (dlarocque) hat es nachgestellt – WebKit empfängt die Antwort nach ~100 ms, hält sie aber bis zum nächsten Keep-Alive (~30 s) zurück; Fehler in WebKit (Bug 322545), keine Behebung im SDK geplant. Offizielle Abhilfe: `useFetchStreams: false` in Safari; Nutzer berichten, dass `experimentalForceLongPolling: true` es ganz behebt. Passt zum Bild: Ein frischer Start (Mitteilung) baut die Verbindung neu auf und hängt; das Symbol holt nur die laufende Seite mit bestehender Verbindung nach vorn → „über das Symbol ist alles gut“. Runde 3 (Tab-Abgleich) war damit nicht der Kern.

**Lösung Runde 4 (v1122):** Für WebKit/Safari (iPhone, Mac-Safari) `fbDb.settings({useFetchStreams:false, experimentalForceLongPolling:true})` vor dem ersten Zugriff (`fsWebkit`). Neuladen-Schutz und Protokoll bleiben; Protokoll nennt jetzt „Long-Polling“.

## 11.12.2026 · Freundschaftsanfrage antippen öffnet nicht die Anfrage

**Meldung (Ferdinand 11.12. 16:42):** Wenn eine Freundschaftsanfrage kommt, springt die App beim Antippen nicht direkt auf die richtige Seite.
**Ursache (mit Beleg):** Beide Wege (Push-Ziel `?freunde=1` → `frOpenReq` in `08g-push.js` und Mitteilung Typ `friend` → `ntOpen` in `09-profil.js`) setzten nur `accView = "friends"` und öffneten die Freunde-Seite. Reiter `frTab` und Oberreiter `frMain` blieben auf dem zuletzt gewählten Stand (Standard „Freunde“, oft auch „Gruppen“ oder „Abos“). Die Anfrage mit Haken/X steht aber nur im Reiter „Anfragen“ – man landete also auf der Freundesliste oder den Gruppen. Nachgestellt im Test: `frTab = "ing"; frMain = "grp"` vor dem Push-Ziel → Seite blieb auf Gruppen.
**Lösung:** Gemeinsame Funktion `frShow(reiter)` (`05-export-offline.js`) setzt Oberreiter „Freunde“, den Reiter, leert die Suche und markiert Anfragen als gesehen. Push-Ziel: Reiter „Anfragen“, wenn eine offene Anfrage da ist, sonst „Freunde“ (z. B. „hat angenommen“). Mitteilung: Reiter „Anfragen“, solange die Anfrage dieser Person noch offen ist, sonst „Freunde“.
**Version:** v1106. **Test:** „Push-Tipp bei App im Hintergrund öffnet den Chat …, Freundschafts-Ziel öffnet Freunde“ (Push-Ziel und Mitteilung, offen/angenommen).

## 11.12.2026 · Multitasking-Wisch vom unteren Rand verschiebt die Karte

**Meldung (Ferdinand 11.12. 10:33):** In der Kartenansicht nach oben vom unteren Rand wischen (Multitasking) – der Multitasking-Modus geht an, aber die Karte verschiebt sich dabei.
**Ursache (mit Beleg):** iOS meldet den Anfang einer Systemgeste vom Home-Balken noch an die Webseite (touchstart und erste touchmove, dann touchcancel; vgl. WebKit-Bugs 189586 u. a. zu Berührungen am unteren Rand). Webseiten haben kein Gegenstück zu `preferredScreenEdgesDeferringSystemGestures`, `preventDefault` hält die Systemgeste nicht auf. MapLibre lauscht am Kartenbehälter und begann mit diesen Ereignissen eine Verschiebung. Nachgestellt im Test: Zug von y = Höhe − 4 nach oben verschiebt die Karte (ohne Lösung rot).
**Lösung:** Berührungen, die in der Zone des Home-Balkens (Sicherheitsrand unten, mindestens 20 px) auf einer MapLibre-Karte beginnen, werden in der Capture-Phase am document per `stopPropagation` von der Karte ferngehalten, bis alle Finger weg sind (auch nach touchcancel). Knöpfe in der Zone ausgenommen. Gilt für alle Karten.
**Version:** v1096. **Test:** „Regel BEWEGUNG.md Block 9 Nr. 16: Wischen vom Home-Balken nach oben (Multitasking) verschiebt keine Karte“.

## 11.12.2026 · „Fehlermeldung“ beim Wischen zwischen den Hauptseiten (nur von links nach rechts, z. B. Chats → Lupe)

**Meldung (Ferdinand 10.12., Screenshot IMG_3433 11.12. 00:59):** Beim Wischen nach rechts erscheint eine Fehlermeldung, auch an anderen Stellen, nie in der Gegenrichtung.
**Ursache (mit Beleg):** Keine Programm-Fehlermeldung. Der Screenshot zeigt die Suche zweimal übereinander: links ein abgedunkeltes, versetztes Bild mit eigener Leiste, rechts eine Karte mit großen runden Ecken – das ist die Zurück-Geste von iOS (Bild der vorigen Seite), die gleichzeitig mit dem App-Wischen lief; die übereinanderliegenden Texte („Oehlungen“) wirken wie ein Fehler. iOS bietet die Geste, weil das Öffnen eines Chats einen Verlaufseintrag anlegt (`{rpx}` bleibt danach stehen). Das Seitenwischen (`21b-seitenwischen.js`) lauschte passiv und überließ den linken Rand iOS; im Chat und beim Zurückwischen war der Rand schon abgefangen (Regel 3 Nr. 10, IMG_3391). Nur links → rechts, weil iOS nur diese Zurück-Geste hat. Das mitgeschickte Fehlerprotokoll enthält nur ältere Karten-Fehler (v901/v918, 09.12.), keinen Eintrag zum Wischen – passt dazu.
**Lösung:** touchstart im Seitenwischen nicht mehr passiv; Start < 24 px vom linken Rand (außer auf Knöpfen) per `preventDefault`, die App wischt selbst. Die alte Ausnahme „linker Rand gehört Safari“ entfällt.
**Version:** v1074. **Test:** „Regel BEWEGUNG.md Block 3 Nr. 10: Seitenwischen am linken Rand …“ (ohne Lösung rot auf allen fünf Seiten).

## 10.12.2026 · Volllauf (erster geteilter Lauf aa77c7c): 3 rote Tests

**Ursachen (mit Beleg):**
1. *Regel BEWEGUNG.md Block 2:* `app.css` hatte für Tipps holen / Neue Reise / Ankündigen / Reise nachtragen wieder `animation:srup .65s cubic-bezier(.32,.72,0,1)` – festes Tempo statt `var(--up-t) var(--up-e)` (kam beim Zusammenführen von v1042 und v1045 zurück). In CI zusätzlich: Abdunkeln (::before, 0,4 s) nach T+150 ms unter Last noch nicht fertig.
2. *Tageskopf „Tag im Chat schicken“:* Test wartete, bis `#planPop` gar keine Animation mehr hat. Seit v1045 dunkelt `::before` mit `lmFade … both` ab – die bleibt nach dem Ende als „finished“ in `getAnimations()`, die Bedingung wurde nie wahr. App korrekt.
3. *Suche zurück auf halbhoch:* fester Abstand 900 ms nach dem Loslassen, unter CI-Last ist die Feder (0,65 s) dann noch nicht angekommen. App korrekt.

**Lösung (v1053):** (1) Kurve/Tempo über die Variablen; Test wartet auf das Ende des Abdunkelns. (2) Test zählt nur laufende Animationen. (3) Test wartet bis zu 2 s auf die Endlage. Außerdem melden Zeitüberschreitungen im Test jetzt Wähler und letzten Schritt.

## 10.12.2026 · Tipp auf Push öffnet den Chat nicht · kein Push bei Freundschaftsanfrage

**Meldung (Ferdinand 15:55/15:56):** „Wenn man auf die Push-Benachrichtigung draufklickt, soll man auch zum Chatfenster kommen. Das ist aktuell nicht so.“ und „keine Push-Benachrichtigung, als ich eine Freundschaftsanfrage bekommen habe“.

**Ursache 1 (Tipp):** Läuft die Home-Bildschirm-App schon im Hintergrund, holt iOS sie beim Tipp auf eine Web-Push-Mitteilung nur nach vorn – `notificationclick` feuert nicht, `navigate` wird nicht ausgeführt (bekannter iOS-Fehler: Progressier-Hilfe „why iOS push notifications sometimes don’t redirect“, Apple-Forum 733604/768448). Unser Weg hing allein an diesen beiden (sw.js notificationclick → postMessage, bzw. ?chat= beim Kaltstart). Kaltstart funktioniert, Hintergrund nicht.
**Ursache 2 (Freundschaft):** Der Server schickte Push nur für Chat, Markierungen und Reisen (functions/index.js). Für `follows` (Anfrage `st:"req"`) gab es keine Funktion – die Anfrage erschien nur als Hinweis in der offenen App.

**Lösung:** (1) Der Service Worker merkt sich jede gezeigte Mitteilung (tag, Chat, Ziel) in `reiseplan-badge/__pushoffen` (mit Zeitgrenze, iOS-Regel aus dem Eintrag darunter). Die App vergleicht beim Zurückkommen mit `getNotifications()`: seit dem Verlassen gezeigt, jetzt weg, kein anderer Hinweis desselben Chats mehr da, Chat noch ungelesen → angetippt → Chat öffnen (`pushTapCheck`, danach erst `pushSweep`). Doppeltes Öffnen (falls notificationclick doch kommt) wird abgefangen. Grenze: wer eine Mitteilung wegwischt und die App danach übers Symbol öffnet, landet ebenfalls im Chat. (2) Neue Function `freundPush` (follows geschrieben): Anfrage → „Freundschaftsanfrage · X möchte mit dir befreundet sein“, Annahme → „X hat angenommen“; Ziel `?freunde=1` öffnet Einstellungen › Freunde; abschaltbar per `push/{uid}.off.friend` (Regeln 20). Dazu Mitteilungen-Seite nach Entwurf B (Push je Art eigener Haken).
**Version:** v1052. **Tests:** „Push-Tipp bei App im Hintergrund …“, „Push: Sperrbildschirm-Schalter …“ (Push-Haken je Art), functions-Test „freund“, Regeltest push (20).

## 10.12.2026 · Leiste Suche · Gemerkt · Plan liegt über dem Platzhalter-Bereich und über der KI

**Ursache (mit Beleg):** `#kvSel` hat `z-index:62`, der Platzhalter (`#plhPop`, `.acctpop`) und die KI (`#aiPop`, `.pop`, z-index 40) liegen darunter. `kvSelRender` blendet die Kapsel nur bei einer festen Liste aus (`catPop`, `tripPop`, `acctPop`, `jPop`, `card`) – Platzhalter und KI fehlten, und beim Öffnen solcher Bereiche wird `kvSelRender` gar nicht aufgerufen. Nachgestellt im Test: Kapsel bleibt sichtbar bei offenem Platzhalter.

**Lösung (v1051):** allgemeine CSS-Regel: ist irgendeine Fläche `.pop`, `.bupop` oder `.acctpop.sh-on` (außer der eigenen Suche) offen, ist `#kvSel` unsichtbar und nicht antippbar. Lehre in docs/FALLEN.md Abschnitt 2.

**Test:** „Auswahl-Kapsel Suche · Gemerkt · Plan liegt nie über Platzhalter, KI oder anderen Bereichen von unten (10.12.2026)“.

## 10.12.2026 · Klicktests-Action läuft seit 13:58 ins Zeitlimit (30 min), main ohne Volllauf-Ergebnis

**Meldung:** Läufe 3ec4f28, 4b16239, a9a4c34, f782c87 abgebrochen.

**Ursache (mit Beleg):** Kein hängender Test, sondern gewachsene Laufzeit. Ein Rechner (4 Kerne, `JOBS=4`) brauchte für 491 Tests zuletzt 1602 s Wandzeit (Lauf eba2642: Summe der Einzelzeiten 6233 s), Jobdauer stieg von ~22 min (07:46) über 24–26 min auf 27 min (13:51–14:18). Lauf 4b16239 lief 14:18:45–14:49:01 und wurde beim Zeitlimit beendet. 3ec4f28, a9a4c34 und f782c87 wurden dagegen *wartend* durch neuere Pushes ersetzt (`concurrency` lässt nur den neuesten wartenden Lauf stehen; der laufende wird nicht abgebrochen) – bei 27 min Laufzeit und Pushes alle paar Minuten kommt so fast nie ein Ergebnis zustande.

**Lösung:** Volllauf auf 4 Rechner verteilt (Matrix `teil: 0–3`, neue Variable `TEIL=i/4` in `tests/smoke.mjs`, je Rechner weiter 4 Prozesse, `fail-fast: false`), Zeitlimit je Teil 20 min, Screenshots je Teil eigenes Artefakt. `cancel-in-progress` bleibt `false`: ein laufender Lauf wird nie abgebrochen, nur Zwischenstände werden übersprungen.

**Test:** Lauf der Action nach dem Push (alle 4 Teile mit Ergebnis, Dauer je Teil).

## 10.12.2026 · Chat › Archiviert: großer Leerbereich oben, alte Liste blitzt beim Hereinfahren durch (Ferdinand 15:27, IMG_3419)

**Meldung:** „Wenn man auf Archiviert klickt, haben wir ein Darstellungsproblem. Eigentlich muss die Seite von rechts einfach reinkommen, ohne dass im Hintergrund noch irgendwas zu sehen ist und dann auch noch erscheint und wieder weggeht. Und das Archiviert muss ganz oben stehen, so wie auch das bei Chats.“ Screenshot: Kopf „Archiviert“ rund eine Statusleisten-Höhe tiefer als „Chats“.

**Ursache (mit Beleg):**
1. *Leerbereich:* Der Archiv-Kopf nutzt die Klasse `.chi-top` (aus der Chat-Info). Die bringt `padding-top: env(safe-area-inset-top) + 8px` mit – den Statusleisten-Abstand, den `#chView` (`.profview`) schon selbst hat. Am iPhone also ~59 px doppelt. Die Überschreibung `.ch-arctop` setzte nur links/rechts auf 0.
2. *Aufblitzen:* In `chArcGo` (08i-chat-gesten.js) war die hereinfahrende Seite `.ch-page` durchsichtig (`.pf` ohne Hintergrund) und nur so hoch wie ihr Inhalt. Der Geist der alten Liste lag darunter und schien durch die neue Seite durch, bis er nach 520 ms entfernt wurde („erscheint und geht wieder weg“). Zudem saß der Geist ohne die Ränder von `#chView` (oben Statusleiste + 8 px, seitlich 16 px) – das alte Bild sprang beim Start nach oben und wurde breiter. Beleg: Test mit altem Stand – Geist-Titel 8 px höher als „Chats“, Geist nur 376 px hoch statt bildschirmhoch, keine deckende Fläche hinter der neuen Seite.

**Lösung (v1050):** `.ch-arctop` ohne eigenen oberen Abstand, Kopf steht wie „Chats“. Geist ist jetzt ein bildschirmgroßer Rahmen mit den Rändern von `#chView`, darin das alte Bild an derselben Stelle; hinter der hereinfahrenden Seite fährt eine deckende Fläche `.ch-arcbg` mit (gleiche Bewegung, 0,5 s, Apple-Kurve). Abdunkeln ebenfalls bildschirmhoch an der Scroll-Lage.

**Test:** „Archiv-Seite im Chat (10.12., IMG_3419) …“ (Geist ohne Sprung, Ebenen bildschirmhoch und deckend, Kopf ohne oberen Abstand auf Höhe von „Chats“, Liste direkt darunter, Zurück sauber).

## 10.12.2026 · Push-Mitteilung kommt nicht mehr, aber rote Zahl am App-Symbol (Ferdinand 14:13/14:17)

**Meldung:** „Die Push-Benachrichtigungen funktionieren nicht mehr.“ Danach: „Bei der App auf dem Homescreen ist eine rote 1, aber ich habe keine Push-Benachrichtigung bekommen.“ Mitteilungszentrale leer, kein Fokus, Sperrbildschirm in den iOS-Einstellungen an.

**Ursache (Stand 14:30, siehe Ergebnis unten):** Server und Apple sind in Ordnung. Beleg: Log `pushchat` 14:12:45 „Push angenommen“ ×4 (apns-id), Functions-Uploads heute alle erfolgreich, `pushChat` seit 09.12. unverändert, Regeln (18)/(19) erlauben `push/{uid}` und `subs`, App Check nur beobachtend, Schalter in der App „an“ (wird nur nach gespeichertem Abo gezeigt). Die rote 1 setzt nur der Service Worker im push-Ereignis (`pushBadge`) → das Ereignis lief auf dem iPhone, die Mitteilung blieb aber unsichtbar. Unterschied zum bestätigten Stand 09.12. 12:15 (v926) im Service Worker: Zahl am Symbol aus eigenem Cache (v984), Reise-Ziel `go` (v1021). Ob `showNotification` dort scheitert (dann still geschluckt, auch die Ersatz-Mitteilung) oder die Mitteilung gleich wieder geschlossen wird, war ohne Protokoll vom Gerät nicht feststellbar – bisher protokollierte der Service Worker nichts.

**Schritt 1 (Diagnose):** `sw.js` schreibt die letzten 20 push-Ereignisse mit Weg und Fehlern nach `reiseplan-badge/__pushlog` (Format: Declarative ja/nein, Mitteilungen vorher/nachher, gezeigt nach … ms oder Fehlertext). „/push“ im Chat zeigt das Protokoll plus Erlaubnis, Abo und gespeicherte Kennung dieses Geräts.

**Stand 14:38:** Die rote 1 kam von der App (ungelesener Chat, Ferdinand hatte den Chat nicht geöffnet), nicht vom Service Worker. „/push“ nach einer echten Nachricht 14:34: Erlaubnis da, Abo auf dem iPhone = gespeicherte Kennung, aber **kein push-Ereignis** auf dem Gerät. Server 14:34:54: 4× „Push angenommen“ für eine Nachricht → 4 Abos für Ferdinand gespeichert, nur eines ist das aktuelle iPhone. Apple nimmt auch Pushes für Abos an, die auf dem Gerät nicht mehr gelten. Server las die Geräte ohne Sortierung (`limit(5)` nach Dokument-ID): Ab 6 Abos kann das aktuelle ganz fehlen.

**Schritt 2 (Server):** Geräte nach `at` absteigend (neueste zuerst), Log „Push angenommen“ mit `geraet` (Dokument-ID) und `aboTage` → sichtbar, ob das aktuelle iPhone dabei ist.

**Stand 14:56 (Ergebnis):** Nach Neuanmeldung (neues Abo d1e9zxr0k8gmpq) Log 14:49:55 „Push angenommen“ Status 201 mit `geraet: d1e9zxr0k8gmpq` = genau das iPhone – dort trotzdem kein push-Ereignis (Protokoll leer) und keine Mitteilung, obwohl Declarative Web Push iOS auch ohne Service Worker anzeigen ließe. iOS-Einstellungen (alle Hinweise an), kein Fokus, WhatsApp-Push kommt. Die zweite Person bekommt ebenfalls keinen Push. **Ursache damit: zwischen Apple und iOS-Home-Bildschirm-App, nicht in Server, Regeln, App Check oder App-Code** (Format seit 09.12. unverändert). Genauer Grund nur mit Safari-Inspektor am Mac feststellbar.

**Analyse 15:10 (Ferdinand: „hat schon funktioniert, finde heraus warum nicht mehr“):** Letzter bestätigter Push 09.12. 18:26 MEZ (Thread „Karte, Chat und Filter“, Punkt 6: „erst die 1, dann erscheint die Pushnachricht“). 37 Min. später v984 (aae4963): `pushBadge` wird im push-Ereignis **abgewartet** (`.then(() => pushBadge(cid))`), darin Cache-API und `setAppBadge` – `setAppBadge` ohne Zeitgrenze. Davor lief die Zahl ohne Warten (`.then(() => { pushBadge(); })`). Apple/WebKit: Bei Declarative + mutable zeigt iOS die Mitteilung erst, **wenn das push-Ereignis fertig ist** („iOS holds a declarative notification until the push event settles“, github.com/rexdotsh/declarative-web-push; WWDC25 „Learn more about Declarative Web Push“: Ersatz durch den Service Worker). Wird das Ereignis nicht fertig, zeigt iOS weder unsere noch die vorgeschlagene Mitteilung. Passt zu allen Befunden: Apple 201 für das richtige Gerät, keine Mitteilung, kein Eintrag im SW-Protokoll (das stand hinter der Zahl), beide Personen betroffen, eigene Regel 7 in push-mitteilungen/ios-regeln.md („Badge ohne Warten“) war damit verletzt.

**Lösung (v1046):** Zahl am Symbol wieder ohne Warten; Protokoll mit 400-ms-Grenze; das ganze push-Ereignis spätestens nach 2,5 s fertig (`Promise.race`). Test „Push-Gestaltung“: Ereignis wird auch bei hängendem `setAppBadge`/Cache in < 3 s fertig und zeigt die Mitteilung.

**Bestätigt:** Ferdinand 15:55 MEZ „Hat funktioniert“ (v1046 am iPhone). Die Pause-Entscheidung von 14:58 ist damit hinfällig.

**Entscheidung Ferdinand 14:58:** Web-Push pausieren und mit der nativen App über APNs lösen (Backend-Plan Schritt 6). Diagnose (v1044) und Server-Verbesserung (987a34d) bleiben drin.

**Version:** v1044. **Test:** „Diagnose Push: „/push“ im Chat …“; „Push-Gestaltung …“ (Service Worker läuft auch ohne Cache-API durch).

## 09.12.2026 · Rote Zahl am App-Symbol verschwindet, sobald die Push-Mitteilung erscheint

**Meldung:** Ferdinand 19:26 MEZ (Punkt 6): „Wenn die Pushnachricht erscheint am Homescreen des iPhones geht die rote Eins an dem App-Icon weg (die kommt kurz vorher). Das Gleiche ist in der App selber …: erst erscheint die 1 unten bei dem Chat-Icon und dann erscheint die Pushnachricht in der App und die 1 verschwindet.“

**Ursache (App-Symbol):** `sw.js` `pushBadge()` zählte nach jedem Push neu aus `registration.getNotifications()` (Chats mit offener Mitteilung) und rief bei 0 `clearAppBadge()`. iOS liefert die gerade gezeigte Mitteilung dort oft nicht (Declarative Web Push zeigt iOS selbst; WebKit gibt nur eigene, teils keine Einträge zurück) → leere Liste → Zahl gelöscht, die die App kurz vorher gesetzt hatte.

**Lösung:** Die App schickt bei jeder Änderung ihre Liste ungelesener, nicht stummer Chats an den Service Worker (`pushBadgeSw`, Nachricht `rpBadge`, gespeichert im Cache `reiseplan-badge`). Ein Push zählt seinen Chat dazu und setzt die Zahl; der Service Worker löscht nie. Kleiner wird die Zahl nur in der App (Chat geöffnet).

**Chat-Reiter in der App:** Ursache noch nicht gefunden (die Zahl unten ändert nur `chBadge()`, kleiner nur über `chMarkRead` oder die eigene Lesestelle `chread/{uid}` vom Server). Ferdinand 20:08 MEZ: nur das iPhone angemeldet (kein zweites Gerät). Ohne Nachstellung keine Vermutung als Fix: Diagnose eingebaut – „/zaehler“ im Chat senden zeigt die letzten 40 Änderungen (N neue Nachricht, B Zahl alt→neu mit Aufrufer, R als gelesen markiert, S eigene Lesestelle vom Server), v986.

**Version:** v984. **Test:** „Zahl am App-Symbol (Punkt 6) …“.

## 09.12.2026 · Volltest: Feedback-Formular teilte Zustand mit dem Filterbereich, Meldung lag zu tief, App-Demo fand Entdecken-Knopf nicht

**Meldung:** Koordinator/Nachbar-Thread 18:12–18:19 MEZ nach dem Volllauf auf 0d07d37: „App-Demo … #dcView .dc-tgt nicht gefunden“, „Meldungen: Glasinsel … Meldung liegt über dem Bereich/Umschalter“, dazu Hinweis auf doppeltes `var FB`.

**Ursache:** (1) `27-filterbereich.js` (Punkt 4, v954) legte `var FB` an – denselben Namen hat das Feedback-Formular in `09-profil.js` (eine IIFE, der spätere überschreibt). Name vorher nicht mit grep geprüft. (2) Die App-Demo zeigt auf `#dcView .dc-tgt`, das es seit dem Griff (Punkt 4) nicht mehr gibt. (3) `tPlace` sucht unten liegende Ebenen unter den direkten Kindern von `body`; seit v952 liegt `#sheet` im Rahmen `#sheetClip` (oben 0 bis unten), der als Ganzes nicht mehr passt. Außerdem wurde die Lage nur während der Fahrt gemessen, nicht bei der Ankunft.

**Lösung:** Zustand heißt `FBR`. Demo zeigt auf `#dcView .fb-grip`. `TBOT` enthält `#sheet`, `#sheetClip` steht in `TSKIP`; `tPlace` läuft zusätzlich bei `transitionend` der unteren Ebenen (Bereich angekommen, Auswahl eingeblendet).

**Version:** v966. **Test:** „Meldungen: Glasinsel …“, „App-Demo: jeder Schritt …“, „Hilfe und Feedback …“; Filterbereich-Test misst die Fahrt jetzt über die gesetzten Lagen (unter Last stabil).

## 09.12.2026 · Ortskarte klein, schnell nach unten gewischt: springt erst hoch, schließt dann

**Meldung:** Ferdinand 16:48 UTC (Punkt 3): Zieht man eine Ortskarte aus der kleinen Ansicht schnell nach unten, folgt sie dem Finger, springt dann aber erst wieder nach oben und schließt sich danach.

**Ursache:** Gemessen (rAF, schneller Wisch): Karte fährt in ~0,2 s nach unten, dann ruft `WEG` → `close` → `select(null)`. `renderCard` läuft aber durch den Tipp-Schutz (`guard` in `19-start-rueckblick.js`), der bis 380 ms nach dem Abheben kein Neuaufbauen aus Timern zulässt – die Karte blieb noch sichtbar. `fin` in `15c-wegwischen.js` hielt sie deshalb für „nicht geschlossen“ und federte sie zurück nach oben (191 px), ~320 ms später versteckte der Tipp-Schutz sie.

**Lösung:** `fin` wartet unten draußen (bis 700 ms), bis der Bereich wirklich zu ist, und federt nur zurück, wenn er dann noch offen ist. Gilt für alle Bereiche in `WEG`.

**Version:** v963. **Test:** „Ortskarte klein, schnell nach unten gewischt …“ (Oberkante Bild für Bild).

## 09.12.2026 · Karten-Menü (Knopf rechts unten) springt nach dem Öffnen kurz nach oben

**Meldung:** Ferdinand 16:48 UTC (Punkt 2): Das Menü mit ÖPNV, Besuchte, Fotospots … springt nach dem Öffnen kurz nach oben, vermutlich wegen des Hinweises unter „Bezirk hervorheben“ („Viele Bezirke von Lissabon kamen nicht an …“ + „Erneut versuchen“).

**Ursache:** `#layers` ist auf dem Telefon unten verankert (`bottom:0`, Höhe nach Inhalt). `applyNb` blendete `#nbErr` ein, sobald das Laden der Bezirke scheiterte – das passiert oft erst nach dem Öffnen. Der Hinweis machte das Menü höher, die Oberkante sprang nach oben. Gemessen (rAF): ohne Hinweis steht die Oberkante nach dem Einfahren fest.

**Lösung:** `#nbErr` samt „Erneut versuchen“ entfernt (Ferdinand: keine Meldung), im Auswahlfeld steht bei Fehler „Keine Bezirke gefunden“ statt „Nicht geladen“. Der Schalter „Bezirk hervorheben“ bleibt.

**Version:** v961. **Test:** „Karten-Menü öffnet ruhig …“ (Oberkante Bild für Bild, während das Laden scheitert).

## 09.12.2026 · Reise-Menü › Planer oder Reiseeinstellungen schließen: Globus zoomt heraus und wieder hinein

**Meldung:** Ferdinand 16:48 UTC (Punkt 1): Oben in der Kartenansicht Reise antippen → Reise-Menü → Reiseeinstellungen (× oben rechts) oder Planer schließen: der Globus zoomt aus der Reise heraus und wieder hinein. Die Karte soll stehen bleiben (auch nach Änderungen im Planer, Entscheidung 16:50).

**Ursache:** Beim Öffnen fliegt `plFit` die Hauptkarte auf alle Ziele (`PL.fit`), auch auf dem Telefon, wo der Planer die Karte ganz verdeckt. Beim Schließen (`plclose` in `18-aktionen.js`) liefen dann `closePl` → `fitDay()` (Tag ins Bild) und `pgBack` → `mapRestore` (`easeTo` zurück zum alten Ausschnitt) nacheinander. Sichtbar: heraus (fitDay) und wieder hinein (mapRestore).

**Lösung:** `plFit` bewegt die Karte nur, wenn sie neben dem Planer sichtbar ist (`PLMAP`, Laptop). Kam man von der Karte (`PL.ret.pg==="map"`), ruft weder `closePl` noch `plclose` `fitDay`, `pgBack` stellt den Ausschnitt her (unverändert = keine Bewegung).

**Version:** v958. **Test:** „Karte bleibt stehen: Reise-Menü › Planer/Einstellungen …“ (Kamera Bild für Bild).

## 09.12.2026 · Bereich unten (Suche · Gemerkt · Plan): Unterkante läuft beim Ziehen mit und springt

**Meldung:** Ferdinand 15:35 UTC (Punkt 2): Beim Hochziehen klein → groß und zurück bewegt sich die Unterkante mit und springt; sie soll stehen bleiben.

**Ursache:** Der Bereich `#sheet` fährt per `transform` und wurde unten je Bild per `clip-path: inset(… off px …)` (`sheetClip` in `22-leiste-unten.js`) abgeschnitten, CSS-Übergang auf `transform, clip-path`. WebKit rechnet `clip-path` auf dem Hauptfaden, `transform` auf dem Compositor (WebKit 185816) – beide laufen am iPhone nicht im Gleichschritt, die Kante wandert und springt. Verstößt gegen BEWEGUNG.md Block 1 Nr. 5.

**Lösung:** Fester Rahmen `#sheetClip` (Telefon hoch: `position:fixed`, Unterkante = `--nbs`, `overflow:hidden`, untere Ecken rund), `#sheet` liegt absolut darin und gleitet nur per `transform`. `sheetClip()` setzt kein `clip-path` mehr, z-index sitzt am Rahmen.

**Version:** v952. **Test:** „Bereich unten …: Unterkante steht beim Hoch- und Runterziehen fest …“ (rAF-Messung der Kante). Am iPhone noch zu bestätigen.

## 09.12.2026 · Kompakter Plan aufgeklappt › „Ort hinzufügen“: Suche schießt hoch und springt zurück

**Meldung:** Ferdinand 15:35 UTC (Punkt 1): Ist die Tageslinie links als kompakter Plan aufgeklappt und man tippt unten „Ort hinzufügen“, gehen Suche und Tastatur gleichzeitig auf, die Suche schießt über den oberen Rand und springt zurück. Über das Plus der eingeklappten Linie läuft es harmonisch.

**Ursache:** Beide Wege rufen `dayadd` → `openSearch(true)`. `dayadd` schloss mit `closeMenus()` aber nicht den kompakten Plan (`#kvPlan`, z 24, hält beim Öffnen den Fokus auf dem ersten Stopp). Gemessen (rAF, Chromium iPhone-Format): Plan blieb über der Suche offen (`kvp-on`), Fokus sprang aus dem Plan in das Suchfeld eines noch gleitenden Bereichs. Auf dem iPhone scrollt iOS dabei die Seite zum Feld (nur am Gerät sichtbar) – das Hochschießen. Beim Plus ist der Plan zu, daher ruhig.

**Lösung:** `dayadd` gibt den Fokus aus dem Plan ab und schließt ihn (`kvPlanClose`) vor `openSearch` – danach läuft alles wie beim Plus (gleiche Bahn Bild für Bild).

**Version:** v951. **Test:** „Kompakter Plan aufgeklappt › „Ort hinzufügen“ …“. Am iPhone noch zu bestätigen.

## 09.12.2026 · Emoji-Tastatur in Bereichen/Pop-ups: Feld weicht aus und geht wieder zurück

**Meldung:** Ferdinand 13:36 UTC im Chat („weicht kurz aus und geht dann wieder zurück“). Der Tastatur-Umbau v940 hatte dasselbe Vorgehen für alle übrigen Ebenen übernommen (Hinweis Chat-Thread 15:36).

**Ursache:** `upd` in `09-profil.js` setzte bei höherer Tastatur sofort die Endlage (Layout, ohne Gleiten), während iOS die Seite selbst hochscrollte, und holte die Seite nach 680 ms per `kbSettle` weich zurück. Dadurch lag das Feld erst zu hoch und ging dann wieder runter (gleiches Muster wie im Chat v938).

**Lösung:** Wie `chKbAdopt` im Chat: Solange iOS scrollt, fasst die App nichts an (`KBFREE`, kein Layout). Erst wenn 130–160 ms Ruhe ist (höchstens 1,1 s), setzt `kbAdopt` die Seite auf 0 und die Endlage im selben Bild. Die Lage wird an der sichtbaren Position gemessen (`kbFlip` mit `vis`) und mit 250 ms ausgeglichen, sodass nichts sichtbar zurückgeht. `kbSettle` und das Einfrieren von offsetTop sind entfernt.

**Version:** v947. **Test:** „Tastatur wird höher (Emoji) in Bereichen …“ (Layout in den ersten 100 ms unverändert, danach Feld über der Emoji-Tastatur, kein Rücksprung). Am iPhone noch unbestätigt.

**Nachtrag 09.12. 17:43 MEZ:** Ferdinand: „Jetzt ruckelt und zuckt es wieder“, überall beim Emoji-Wechsel. Ursache am iPhone noch nicht gemessen. Auf seine Wahl hin ist das Warten in Bereichen/Pop-ups zurückgenommen (v956, Stand v940 wieder hergestellt, Test entfernt). Nächster Schritt: Messung mit `?kbdiag` am iPhone, erst dann neu bauen.

## 09.12.2026 · Leiste unten: Kleinwerden flüssig, Großwerden springt (Ferdinand 15:06 UTC)

**Meldung:** Die untere Navigationsleiste wird beim Scrollen klein (nach unten) und groß (nach oben). Kleinwerden läuft weich, Großwerden springt.

**Ursache (Bild für Bild gemessen, rAF-Messung der Lage von Leiste, Pille und Symbol):** Klein/groß lief als CSS-Übergang auf `max-width` (270 ↔ 440 px), `padding`, `height` und Symbolgröße, also Layout-Eigenschaften (Verstoß gegen BEWEGUNG.md Block 1 Nr. 5). Die echte Breite der Leiste endet auf dem Telefon aber bei ~362 px (Bildschirm minus Rand), nicht bei 440. Beim Großwerden ist 362 schon nach gut der Hälfte des Wegs 270→440 erreicht, und die Kurve Ruhig legt diesen Teil in den ersten Bildern zurück: Messung 270 → 311 → 349 → 362 px in drei Bildern (~50 ms), danach Stillstand. Beim Kleinwerden liegt das sichtbare Stück 362→270 dagegen im langsamen Ende der Kurve und wirkt weich. Zusätzlich sprang die Auswahl-Pille in der Höhe (38 → 44 px im ersten Bild) und lief mit eigener Feder-Kurve hinter der Breite her (ResizeObserver setzte sie jedes Bild neu).

**Lösung:** Die Leiste behält immer ihre volle Größe im Layout; klein ist nur noch `transform: scale(.8)` von der Unterkante aus (0,3 s, Kurve Ruhig). Pille und Symbole skalieren mit, nichts wird nachgerechnet; Unterbrechen läuft von der sichtbaren Lage weiter. Ziehen auf der verkleinerten Leiste rechnet Bildschirm-px in Leisten-px um (`place` in 09-profil.js). Regel BEWEGUNG.md Block 6 Nr. 7. Kleine Leiste jetzt ~290 statt 270 px breit (Symbole 19 px wie vorher). Version v944.

**Test:** „Regel BEWEGUNG.md Block 6: Leiste unten wird beim Scrollen klein und groß gleich flüssig …“ (beide Richtungen Bild für Bild: kein Bild mit mehr als 25 % des Wegs, Layout-Breite fest, Unterkante fest, Pille springt nicht).

## 2026-12-09 · Herunterziehen: Chats zucken, in Entdecken fehlt der Kreisel manchmal

**Meldung (Ferdinand, 09.12. 16:04 MEZ):** „Bei Entdecken … der Ladekreis wird nicht immer angezeigt. Bei Chats funktioniert es mit dem Runterziehen auch, aber es springt dann total, es zuckt. Das ist bei Mitteilungen nicht der Fall.“

**Ursache Chats:** `chRefresh` rief für die Übersicht `chWatch()` auf. Das setzt `CH = {list:[]}` zurück und verbindet neu → `renderCh` zeichnete mitten im Ziehen kurz die leere Liste/Laden, danach kam die Liste wieder (Zucken). Dazu lief das Gleiten neuer Zeilen (FLIP in `chLsPut`) gegen die Verschiebung des Ziehens. Mitteilungen zeichnen nur neu, darum dort ruhig.

**Ursache Entdecken:** Die Fotos `.dc-ph` füllen die ganze Karte (`inset:0`) und standen in der Ausnahmeliste `skip` – Ziehen auf einem Foto startete den Kreisel gar nicht, nur auf Kopf/Rand.

**Lösung:** Übersicht kommt ohnehin live (onSnapshot): Ziehen verbindet nur neu, wenn keine Verbindung besteht, und zeichnet danach neu (wie Mitteilungen). Während des Ziehens kein FLIP (`!PTR.g`), ausgetauschter Inhalt springt sofort an dieselbe Lage statt von 0 herzugleiten. `.dc-ph` aus `skip` entfernt (seitliches Wischen erkennt der erste Zug). Regel in BEWEGUNG.md Block 6 ergänzt.

**Version:** v943. **Test:** „Regel BEWEGUNG.md Block 6 (Nachbesserung 09.12.) …“ (schlägt mit altem Stand fehl).

## 2026-12-08 · Filter-Bereiche im Karten-Menü: Kopf als altes Band, Menü scheint durch

**Meldung (Ferdinand, 08.12. 16:27, IMG_3331):** „Hier sind noch welche im falschen Design vorhanden.“ Der Kopf „Freunde auf der Karte“ sitzt als eigenes, abgesetztes Band über dem Bereich; dahinter scheint die Zeile „Auf der Karte“ des Karten-Menüs durch.

**Ursache:** Der zweite Bereich `#laySub` (ÖPNV, Wünsche, Cafés, Freunde) stammt von v741, also vor der Kopf-Regel A „Nahtlos“ (v826). Sein Kopf `.ls-hd` war klebend mit `background:inherit` und Trennlinie – ein eigenes Band. Der Block „Kopf … NAHTLOS“ von v826 erfasste nur `.pop-head`, `.sh-head` und `.fr-head`, nicht `.ls-hd`; auch der Scroll-Zuhörer für `.hd-scr` kannte `#laySub` nicht. Durch das helle Glas des Bereichs schimmerte außerdem der übrige Inhalt des Karten-Menüs (Auf der Karte, Kartenart …) durch, weil er dahinter sichtbar blieb.

**Lösung (für alle Bereiche über #laySub):** `.ls-hd` ohne Band (durchsichtig, ohne Unschärfe und Linie), Titel mittig, × rechts; beim Scrollen weiches Glas mit Verlauf wie bei den übrigen Bereichen (`#laySub` im Scroll-Zuhörer, 15c-wegwischen.js). Solange der zweite Bereich offen ist (`body.k2sub`), ist im Karten-Menü nur noch Kopf und Werkzeug-Zeile sichtbar, leicht abgedunkelt; der Rest ist verborgen und scheint nicht mehr durch.

**Test:** „Kopf der Filter-Bereiche im Karten-Menü (ÖPNV, Wünsche, Cafés, Freunde) nahtlos …“; zwei ÖPNV-Tests, die Bezirke im verdeckten Menü bedienten, schließen dafür jetzt den Bereich.

## 2026-12-08 · Tastatur schließen: Eingabe springt verzögert nach unten (überall)

**Meldung (Ferdinand, 08.12. 13:54):** Beim Schließen fährt die Tastatur runter, das Eingabefeld springt erst danach mit Verzögerung nach unten. Allgemeine Regel: Felder fahren gleichzeitig mit der Tastatur runter, überall.

**Ursache:** Bewusst so gebaut (v280 ff., „festhalten, bis die Tastatur wirklich zu ist, dann eine Bewegung zurück“): `upd()` (09-profil.js) nahm `sh-kb`/`--shkb` (Bereiche von unten, KI), `kbpin` (Pop-ups), `kbfl` (schwebende Menüs) und `kb-dock` (Foto-Kommentare) erst zurück, wenn die gemessene Tastaturhöhe unter 120 lag. iOS meldet die neue Höhe aber erst, wenn die Tastatur schon ganz weg ist → erst Tastatur, dann Sprung des Felds. Der Chat (eigene Logik chVV) glitt schon beim Verlassen mit.

**Lösung (allgemein):** Neuer Zustand `KBSHUT`: Verlässt der Fokus ein Feld und steht danach kein anderes Feld im Fokus, gilt die Tastatur sofort als „geht zu“ – alle vier Mechanismen fahren zurück, während die Tastatur noch runterfährt. `body.kb-shut` gibt dabei allen betroffenen Flächen/Feldern dieselbe Dauer und Kurve wie die iOS-Tastatur (`--kbdur` .25s, `--kbease`); Pop-up-Karten (kbMove) und schwebende Menüs (kbGlide) ebenso. Beim Wechsel in ein anderes Feld bleibt alles stehen. Die echte Höhenmeldung am Ende ändert nichts mehr (kein zweiter Sprung).

**Nachtrag (Volllauf v836):** Die erste Fassung setzte den Übergang per `body.kb-shut` auf alle Flächen (`.acctpop` u. a.) – das überschrieb kurz den Seitenwechsel-Übergang der Konto-Seite, ihre Kopie blieb liegen (Test „Konto-Seite …“ rot). Jetzt markiert `upd()` nur die Flächen, die sich wirklich bewegen (`kb-gl`, 400 ms). Außerdem sprang das KI-Feld mit der Leiste unten beim Schließen erst 58 px hoch: `body.kb` setzt `--nbx` (Abstand zur Leiste) auf 0, und `upd()` erzwang durch eine Messung eine Neuberechnung, bevor `kb-gl` gesetzt war → Abstand und Höhe ohne Übergang. Jetzt bekommen die Flächen `kb-gl` schon im focusout vor dem Abgleich; der Test prüft, dass das Feld nie nach oben springt. Dazu: die Höchsthöhe der Fläche hängt mit der Leiste ebenfalls an `--nbx` und sprang ohne Übergang (Oberkante kurz 58 px tiefer) – `max-height` gleitet jetzt mit; Test prüft auch die Oberkante.

**Test:** „Tastatur schließen: Eingabe fährt gleichzeitig mit der Tastatur nach unten …“ (KI, Passwort, Text zum Foto; Bewegung nach 120 ms begonnen, nach 0,4 s unten, danach kein Nachspringen); Foto-Kommentar-Test auf die neue Regel umgestellt.

## 2026-12-08 · Feste Kopfzeile wackelt beim Überscrollen oben (iPhone)

**Meldung (Ferdinand, 08.12. 12:40):** Auf Seiten mit oben fester Zeile (Konto, Follower, Chats, Liste, Chat-Info, Profilseiten …) wackeln die Inhalte der Kopfzeile, wenn man über den Anfang hinaus nach unten zieht (iOS-Gummiband) und der Inhalt zurückfedert. Sie sollen fest stehen.

**Ursache (im Code belegt):** Seit 07.12. schiebt ein Scroll-Listener (`OVSTK`, 08b-chat-info.js) klebende Köpfe bei negativem `scrollTop` per `transform` zurück, damit sie beim Nachfedern stehen bleiben. iOS scrollt aber außerhalb des Skripts (eigener Scroll-Thread): Der Inhalt samt Kopf bewegt sich zuerst, das Scroll-Ereignis kommt danach, erst dann wird der Kopf zurückgeschoben. Der Kopf läuft so in jedem Bild ein Stück mit und springt zurück → Wackeln, besonders beim Zurückfedern. Ohne Gegenschieben würde der Kopf dagegen ruhig, aber sichtbar mitfedern.

**Lösung (allgemein):** Behälter mit oben festem Kopf federn oben gar nicht mehr nach: `overscroll-behavior-y:none` (iOS ab 16). Per CSS für alle bekannten Seiten (`.profview`, `.chi`, `.ag-card.ag-pg`, Bereiche mit `.fr-head/.sh-head/.frp-h/.chi-top/.zhead/.pl-head`, Rückblick); jeder weitere scrollende Behälter mit festem Kopf wird beim ersten Berühren erkannt und bekommt `.ov-fest` (`ovMark`). Das Gegenschieben bleibt nur als Rückfall für ältere Geräte. Folge: Diese Seiten federn auch unten nicht mehr nach.

**Test:** „Regel: fester Kopf oben wackelt beim Überscrollen nicht …“ – Konto + Unterseiten, Profil bearbeiten, Follower, Profil, Reiseseite, Chats, Liste, Mitteilungen, fremdes Profil: jeder Behälter mit klebendem Kopf hat `overscroll-behavior-y:none`; neuer Behälter wird beim Berühren markiert.

## 2026-12-08 · KI-Assistent: Tastatur verdeckt das Textfeld (iPhone)

**Meldung (Ferdinand, 08.12. 13:17):** Im KI-Assistenten sieht man beim Schreiben nicht, was man tippt – das Feld liegt unter der Tastatur.

**Ursache (nachgestellt):** Bereiche von unten bekommen beim Antippen eines Felds die Klasse `sh-kb` (kbPin) und wachsen dann innen um `--shkb`. Den Wert setzt `upd()` (09-profil.js) – aber nur für Flächen, die `sh-kb` schon haben. Der erste Abgleich läuft 320 ms nach dem Fokus. Auf dem iPhone ist die Tastatur dann oft noch nicht ganz offen (sichtbare Höhe noch fast voll) → `upd()` hielt die Tastatur für zu und nahm `sh-kb` wieder weg. Als die Tastatur danach wirklich offen war, fand `upd()` die Fläche nicht mehr: `--shkb` blieb leer. Die KI-Fläche hat eine feste Höhe und scrollt nicht (overflow hidden, Eingabe ganz unten) – darum blieb das Feld unter der Tastatur. Andere Bereiche scrollen und holten das Feld über `ensureVis` meist noch ins Bild, deshalb fiel es dort kaum auf. Die Tests sahen es nicht, weil sie die Tastatur schon 80 ms nach dem Antippen „öffneten“ (vor dem ersten Abgleich). Beleg: neuer Test mit Tastatur nach 450 ms → Feld bei y 793–828, sichtbarer Bereich endet bei 464.

**Lösung (allgemein):** `upd()` setzt `sh-kb` bei offener Tastatur selbst wieder für die Fläche des aktiven Felds (gemeinsame Auswahl `shKbCard()`, auch von kbPin genutzt). `--shkb` wird gemessen statt angenommen (`shKbH()`: Unterkante der Ebene bis Unterkante des sichtbaren Bereichs) – verkleinert iOS die Seite für die Tastatur selbst, rückt nichts doppelt hoch; die KI-Fläche passt sich dann zusätzlich in die kleinere Seite ein (max-height 100 %). Gilt für alle Bereiche von unten (.pop-head-Pop-ups, .sh-card, .bupop, KI).

**Test:** „Tastatur: Feld bleibt sichtbar, auch wenn die iPhone-Tastatur erst nach dem ersten Abgleich offen ist …“ – KI, Passwort, Text zum Foto, Neues Ziel, Platzhalter, je mit Tastatur über der Seite, mit Vorhersage, mit verschobener und mit verkleinerter Seite.

## 2026-12-08 · Chat-Analyse (Funde H1–H3, M1–M6), Auswahl Ferdinand Punkte 2, 3, 4, 12, 13, 14

**Meldung:** Analyse-Bericht `analyse-2026-12-08/3-chat.md` (Live-Seite v817), Ferdinand wählte die Punkte per Karte am 08.12. 09:28–09:40.

**Ursachen (im Code belegt):**
- Banner-Tipp über fremdem Profil/Konto-Seite (H1): `chPage0()` schloss Profil, Mitteilungen, Liste usw., aber nicht `#pfoView` und nicht `#acctPop` – der Chat ging dahinter auf und galt trotzdem als gelesen.
- Lesekosten (H2): `chWatch()` löschte bei jeder fremden Nachricht in einem nicht offenen Chat den gemerkten Verlauf (`delete CHMC[cid]`) und lud mit `chPre` die letzten 300 neu.
- Private Einstellungen lesbar (H3): `mute/clr/del/hide/look.{uid}` lagen im gemeinsamen Chat-Dokument, das alle Mitglieder abonnieren.
- „[object Object]“ in der Suche (M1): `chSearchHTML` nutzte `m.t || m.place`, `place` ist ein Objekt.
- Weiterleiten-Hinweis (M2): fester Text „Sprachnachrichten …“ auch bei Alben/Abstimmungen.
- Gruppe ohne Admin (M3): `chGrpLeave` entfernte den Ersteller aus `members`, ließ `admin` aber auf ihm stehen; die Regeln erlaubten nur dem Admin Hinzufügen/Entfernen.
- Verlauf bei 300 Schluss (M6): `chQ` immer `limitToLast(300)`, kein Nachladen.

**Lösung:** `openChPage` schließt fremdes Profil/Konto-Seite und merkt sie in CHBK (Zurück öffnet sie wieder, Konto samt Unterseite: `accReturn`). Verlauf nur noch die letzten 100 (`CHN`), ältere beim Hochscrollen (`chOlder`), neue Nachrichten in geschlossenen Chats einzeln (`chFresh`, `startAfter`), Live-Fenster führt ältere mit (`chMerge`). Persönliche Felder privat in `chcfg/{uid}/c/{chatId}` (08f-chat-privat.js) mit Übernahme der alten Einträge; Regeln (13). Suche nutzt `chsText()` wie die Chat-Info. Gruppen-Info nur noch auf der Chat-Info-Seite, Admin-Nachfolge beim Verlassen, verwaiste Gruppen übernimmt das erste Mitglied. „@“ vor Namen im Chat entfernt.

**Tests:** „Chat-Analyse 08.12.: …“ (4 neue), Gruppenchat-/Reisechat-Test angepasst; Regeln: `firestore/regeln-test-chatprivat.mjs` 33/33.
---

## 2026-12-08 · Datenmüll: Löschen von Orten und Reisen ließ Fotos und Unterdaten zurück (Analyse Punkt 5)

**Meldung:** Nacht-Analyse 08.12. (1.2, 1.3).

**Ursache:** (1) Ort löschen gab es zweimal (`deletePlace` beim Wischen, Aktion `delplace` im Menü), beide entfernten nur `places`, `done`, `times` und den Platz im Tag. Liegen blieben Foto-Liste und Foto-Dokumente (`trips/{id}/photos`, Base64 bis 900 KB), Bewertungen (`rating`, `rateU`, `overrated`, `overU`), Notizen, Privat-Merker, Bildunterschriften und Wege-Einstellungen. (2) Reise endgültig löschen schreibt nur die Hülle `{json:"", deleted:true}` und löscht `priv/data`; Firestore löscht Unter-Sammlungen nicht mit, `photos`, `comments`, `pcomments`, `loc`, `share` blieben.

**Lösung:** Eine Löschfunktion `deletePlace` → `placePurge` (alle Felder zu dem Ort) für Wischen und Menü; die Fotos selbst (Gerät + Konto) löscht `phPurge` erst, wenn „Rückgängig“ abgelaufen ist (`undoLater`, Rückgängig verwirft es). Beim endgültigen Löschen einer eigenen Reise leert `tripPurgeSubs` die Unter-Sammlungen in 50er-Schritten (fremde Live-Standorte erst mit Regelsatz (14)). Altbestand: Konto › Daten › „Datenmüll prüfen“ zählt nur lesend (REST count/select, keine Fotodaten); gelöscht wird erst nach Ferdinands Freigabe.

**Tests:** „Altlasten: Ort löschen nimmt …“, „Altlasten: Reise endgültig löschen leert …“, „Altlasten: Datenmüll prüfen …“.

---

## 2026-12-08 · Klicktest rot: Karten-Menü „springt“ beim Öffnen von Wünsche (Analyse Punkt 6)

**Meldung:** Nacht-Analyse 08.12. (Volllauf lokal): „Karten-Menü verändert sich beim Öffnen von Wünsche: 311,533 → 256,588“ (55 px höher).

**Ursache (nachgestellt mit gedrosselter CPU, Zeitleiste aus der Seite):** Nicht das Öffnen von Wünsche verändert das Menü. Unter Last entsteht das Ziel (`DEST`) erst ~4,7 s nach dem Öffnen des Karten-Menüs, erst dann startet `destNeed("nb")` das Laden der Bezirke. Im Test gibt es kein Netz → das Laden scheitert und der Hinweis `#nbErr` „Bezirke … kamen nicht an“ (48 px + Abstand) erscheint im Karten-Menü – zufällig genau in den 400 ms zwischen Messung und Tipp auf Wünsche. Die bisherige Warteschleife („bis 1,5 s ruhig“) sah zu diesem Zeitpunkt noch kein `DEST` und hielt das Menü für ruhig. Ohne Last ist alles schon vor der Messung fertig → Test grün.

**Lösung:** Test wartet gezielt auf den Zustand: `DEST` vorhanden, bereit (`rd`) und Bezirke geladen oder Fehler/offline gesetzt (höchstens 20 s, ohne Last sofort). Danach 5 Läufe mit 4- bis 10-fach gedrosselter CPU grün (vorher etwa jeder zweite rot). Die App selbst ist unverändert: Während der Filter-Bereich offen ist, bleibt die Höhe des Karten-Menüs ohnehin festgehalten.

**Test:** „Karten-Menü: Filter (ÖPNV, Wünsche, Cafés) als zweiter Bereich von unten …“.

---

## 2026-12-08 · „Prototyp zurücksetzen“ noch erreichbar (Analyse Punkt 1)

**Meldung:** Nacht-Analyse 08.12.: Knopf in der alten Reise-Detailansicht (Konto → Reisen → Details ansehen, Beobachter über `opentrip`) ersetzte alle Reisen auf dem Gerät durch die Startreise (`S = fresh()`).

**Ursache:** Überbleibsel aus der Prototyp-Zeit ohne Konto; beim Umbau auf Konto/Abgleich nie entfernt.

**Lösung:** Knopf (`renderTrip`) und Aktion `reset` (18-aktionen.js, auch aus `RO_ACTS`) entfernt. Ferdinand 08.12.: ganz entfernen, auch für Beobachter.

**Test:** „Altlasten: Prototyp zurücksetzen gibt es nicht mehr“.

---

## 2026-12-08 · Reise-Menü › Planer schließen → Karte statt Reise-Menü (Regel VERLAUF allgemein)

**Meldung (Ferdinand, Screenshot iPhone):** Aus dem Reise-Menü (Planer · Einstellungen · Reisechat, „Reise wechseln“) in den Planer und wieder raus landet man nicht im Reise-Menü. „Ich möchte nicht jedes Beispiel einzeln prüfen“ – die Regel soll allgemein gelten.

**Ursache:** Der Verlauf (`pgFrom`/`pgBack`, v712) kannte nur Seiten mit Leiste (Profil, Mitteilungen, Liste …). Kam man von der Karte, war das Ziel einfach „map“ – ohne die Lage darauf. Zusätzlich schließen die Aktionen (`plopen`, `plsetopen`, `anopen`, `rcopen` …) das Reise-Menü mit `closeMenus()` schon, bevor die neue Seite sich etwas merken könnte, und `closeMenus()` setzt auch den Filter (Aktuell/Ziele/Vergangen) zurück. Jede Funktion hätte die Rückkehr einzeln bauen müssen; das war bei den meisten nicht der Fall.

**Lösung (zentral, 21-zurueckwischen.js):** `mapSnap()` hält die Lage auf der Karte fest (Tagesplan-Bereich mit Höhe, Reiter, Tag, Scrollstand; Reise-Menü mit Filter und Scrollstand; Ortskarte; Kartenausschnitt), `mapRestore()` stellt sie her. (1) `pgFrom()` merkt sie jetzt auch, wenn man von der Karte kommt, `pgBack()` stellt sie wieder her (Planer, Chat). (2) Allgemeine Rückkehr `RETW`: Vor JEDEM Tipp auf ein Bedienelement (Klick-Abhörer auf `window`, läuft vor allen Aktionen) wird die Lage gemerkt. Schließt der Tipp dabei das Reise-Menü oder klappt den Tagesplan ein und öffnet etwas Großes direkt unter `<body>` (Seite, Bereich von unten, Pop-up), wartet RETW, bis das wieder zu ist, und stellt dann die Lage her – egal ob ×, Zurück-Pfeil oder Wischen. Ausnahmen: Wechsel auf eine Seite der Leiste dazwischen, und Schließen, das selbst woandershin führt (z. B. „Tag auf der Karte planen“ ändert Tag/Höhe → dessen Ziel gilt). Die Ortskarte aus dem Tagesplan (`SHRET`, v806) nutzt jetzt dieselbe `mapSnap`/`mapRestore`.

**Version:** SW v811. **Tests:** „Regel VERLAUF allgemein: Reise-Menü › Planer/Einstellungen/Ankündigen schließen …“ und „Verlauf: Ort aus dem Tagesplan-Bereich …“.

---

## 2026-12-08 · Ortskarte aus dem Tagesplan schließen → Karte ohne Tagesplan statt zurück

**Meldung (Ferdinand, Screenshot iPhone):** Im Tagesplan-Bereich von unten einen Ort antippen öffnet die Ortskarte. Nach dem Schließen ist man auf der Karte ohne geöffneten Tagesplan statt dort, wo man herkam.

**Ursache:** Die Aktionen `stopopen` (Ort im Plan), `wopen` (Ort unter Gemerkt) und `focus` (18-aktionen.js) klappen auf dem Telefon den Bereich mit `setSheet("min")` ein, damit Punkt und Ortskarte sichtbar sind, merken sich aber nicht, woher man kam. `close` (× und Wegwischen der Ortskarte) ruft nur `select(null)` – der Bereich bleibt eingeklappt. Nur für Event-Orte gab es schon eine Rückkehr (`EVRET`/`evLocBack`). Belegt mit dem neuen Test vor der Änderung: „Schließen führt nicht zum offenen Bereich zurück (day): min“.

**Lösung:** Allgemeine Rückkehr `SHRET` (14-wege-orte.js): `shRetSave(id)` merkt sich vor dem Einklappen Höhe (halbhoch/fast Vollbild), Reiter (Plan/Gemerkt), Tag, Scrollstand und Kartenausschnitt; `shRetBack()` stellt beim Schließen der Ortskarte alles wieder her (Karte fährt zurück). Gilt für alle drei Einstiege; Ort-Details aus der Ortskarte führen wie bisher zur Ortskarte und von dort zurück. Tippt man einen Ort direkt auf der Karte an (Bereich zu), öffnet Schließen den Bereich nicht. `select(null)` von woanders verwirft die Rückkehr.

**Version:** SW v806. **Test:** „Verlauf: Ort aus dem Tagesplan-Bereich (Plan und Gemerkt) öffnen, Ortskarte schließen …“.

---

## 2026-12-08 · Profil: Beim Scrollen scheinen Reise-Kacheln zwischen Leiste und Reiter-Zeile durch

**Meldung (Ferdinand, Screenshot iPhone):** Beim Scrollen der eigenen Profilseite bleibt die Reiter-Zeile (Koffer/Pin/Raster/Globus) nicht bündig unter der oberen Leiste hängen; in der Lücke dazwischen sieht man die Oberkanten der Reise-Kacheln.

**Ursache:** Die Profilseite `.profview` ist ein Vollbild-Scrollbereich mit Innenabstand oben `Notch + 76px`, über ihr schwebt die Leiste `.top`, die bei `Notch + 66px` endet (Hochformat; im Querformat anders). Die Reiter-Zeile `.pfo-tabs` ist `position:sticky; top:0` – sticky rechnet ab dem Innenabstand, also blieb sie bei `Notch + 76px` hängen. Zwischen Leistenunterkante und Reiter-Zeile blieben 10 px (Querformat 12 px) frei, durch die der Inhalt sichtbar weiterscrollte. Nachgestellt im Test: Abstand 10 px.

**Lösung:** `pfStick()` (09-profil.js) misst nach jedem Zeichnen und bei Größenänderung Leistenunterkante minus Innenabstand und setzt `--pf-stick` an `#profView`; `.profview .pfo-tabs` hängt mit `top:var(--pf-stick)` bündig an der Leiste, ein Schatten in Reiterfarbe deckt den Streifen darüber ab. Gemessen statt fest, weil Leiste/Abstand je Notch und Hoch-/Querformat verschieden sind.

**Version:** SW v785. **Test:** „Profil: Reiter-Zeile beim Scrollen bündig unter der Leiste, nichts scheint durch“ (Hoch- und Querformat geprüft).

**Nachtrag (Ferdinand, Screenshot):** Festgehaltene Reiter-Zeile war schmaler als der Bildschirm (Kacheln liefen seitlich vorbei), und hinter/neben der Leiste schien der Inhalt durch. Ursache: Reiter-Zeile lag im Seiten-Innenabstand (16 px je Seite), und über ihr gab es nur die halbdurchsichtige Glasfläche der Leiste. Lösung: `.profview .pf .pfo-tabs` randbündig (`margin: calc(50% - 50vw)`), `pfStuck()` setzt beim Scrollen die Klasse `stuck`, dann deckt `::before` die Fläche bis zum oberen Rand in Reiterfarbe ab (ohne Scrollen nicht, sonst wäre der Profilkopf verdeckt). SW v791, Test erweitert. **Folgefehler:** Test „Querformat: unter der Notch“ schlug fehl, weil die randbündige Reiter-Zeile ihre Knöpfe bis unter die Notch verteilte. Lösung: Fläche bleibt randbündig, Knöpfe per Innenabstand `max(calc(50vw - 50%), env(safe-area-inset-*))` in der Inhaltsspalte.

---

## 2026-12-08 · Ort-Details: × und Auge/Stift fahren nicht mit dem Bereich

**Meldung (Ferdinand, Screenshot):** Beim Öffnen der Ort-Details sind × und Auge schon da, der Bereich fährt dahinter hoch. Beim Herunterziehen bleiben die Knöpfe stehen und verschwinden erst, wenn der Bereich zu ist.

**Ursache:** `renderJPop` (16-tagesplan-planer-fotos.js) setzt × und Stift/Auge neben die Karte in eine Hülle `.jp-wrap` (damit sie nicht mitscrollen). Einfahr-Animation (`cardup`) und Wegwischen (WEG-Eintrag `#jPop.jpsh .ag-card.jp`) bewegten aber nur die Karte, nicht die Hülle. Zwei erste Anläufe (v775/v777) betrafen fälschlich die kleine Ortskarte `#card` – der Screenshot zeigte die Ort-Details.

**Lösung:** Auf dem Telefon fährt die ganze Hülle ein (`#jPop.jpsh > .jp-wrap` mit `cardup`, Karte ohne eigene Animation), WEG wischt `#jPop.jpsh .jp-wrap`. Beim Neuzeichnen bekommt die Hülle `animation:none`. Lehre: Screenshot erst eindeutig der Ansicht zuordnen (Kommentarfeld, Knopfzeile) bevor man sucht.

**Version:** v779 · c7f190c · **Test:** „Ort-Details (Bereich von unten): × und Auge/Stift fahren … mit“.

---

## 2026-12-08 · Privatsphäre-Knopf im Karten-Menü erst im Planungsmodus bedienbar

**Meldung (Ferdinand):** Der Privatsphäre-Knopf im Kartenfilter ist erst im Planungsmodus aktiv, obwohl der eigene Standort (bei erteilter Standortfreigabe) auch vorher schon sichtbar ist.

**Ursache:** `ghostBtn()` (07-ziele-suche.js) blendete `#ghostBtn` mit `b.hidden = !acct.user || isRO()` aus. `isRO()` ist nicht nur für Beobachter wahr, sondern auch im Ansichtsmodus der eigenen (abgeschlossenen) Reise (`finRO()`). `k2Tools()` (20-karte-aufbau.js) zeigt die Kachel „Privatsphäre“ nur, wenn `#ghostBtn` nicht ausgeblendet ist → in der Ansicht fehlte sie. Die Standortfreigabe ist aber eine persönliche Einstellung, unabhängig von Reise und Modus.

**Lösung:** Knopf nur noch ohne Anmeldung ausblenden (`b.hidden = !acct.user`), nicht mehr an `isRO()` gekoppelt. Damit ist Privatsphäre in Ansicht und Planung (und als Beobachter) gleich bedienbar.

**Version:** v774 · **Test:** „Karten-Menü: Privatsphäre auch im Ansichtsmodus bedienbar“.

---

## 2026-12-07 · App-weiter Check: Fertig/Speichern/Schließen führte nicht dorthin zurück, wo man herkam

**Anlass:** Highlight bearbeiten (Eintrag darunter). Ferdinand: Das muss überall gelten.

**Vorgehen:** Alle Stellen gesucht, die beim Öffnen eines Bearbeiten-/Detail-Bereichs die vorige Ansicht schließen (`close…(); …Edit/Open/New(`), und die wichtigsten Abläufe mit einer Sonde im Test-Browser durchgespielt (Profil › Reise bearbeiten › Speichern/Abbrechen, Profil bearbeiten, Planer › Flug/Unterkunft, Ziel bearbeiten, Foto-Text, Story-Editor).

**Gefunden und behoben (v743):**
1. Story › „Neues Highlight“ (und Archiv › Neues Highlight): schloss Story und Archiv; Fertig/× führte aufs Profil/Entdecken. Jetzt zurück in die Story an dieselbe Stelle bzw. ins Archiv (`stHlNew` merkt `HLED.from`, `stBackTo`).
2. Ankündigung › Tipps › „Ändern“: × schloss alles. Jetzt zurück zu den Tipps (`ANED.back`). Speichern führte schon zu den Tipps.
3. Mitteilungen › Ankündigung bzw. Tipp: Die Mitteilungen wurden beim Öffnen geschlossen, × führte zur Karte. Jetzt öffnet der Bereich über den Mitteilungen, × führt dorthin zurück.

**In Ordnung (geprüft):** Reise bearbeiten aus dem Profil (Speichern/Abbrechen bleiben auf dem Profil), Profil bearbeiten (zurück aufs Profil, v712), Planer › Flug/Unterkunft (Planer bleibt), Ziel bearbeiten (Ziel bleibt offen), Foto-Text (Vollbild bleibt), Story-Editor und Seiten von der Reiseseite (pgFrom/pgBack).

**Test:** „Eigene Highlights …“ prüft 1 und 2; „Mitteilungen“-Tests grün.

---

## 2026-12-07 · Highlight: Zoomen ließ die Seite verzerren und die App abstürzen; danach schwarzes Bild in der Story

**Meldung (Ferdinand, iPhone):** Im geöffneten Highlight das Foto mit zwei Fingern zoomen → App stürzt ab, alles verzogen. Nach dem Neuladen zeigt dasselbe Highlight nur Schwarz, oben läuft die Zeitleiste.

**Ursache:** (1) Das Highlight-Vollbild `#hlSt` hatte `touch-action:manipulation` (erlaubt Zwei-Finger-Zoom) und fing Safaris `gesture*`-Ereignisse nicht ab. Safari zoomte deshalb die ganze Seite samt aller Ebenen; bei großen Fotos reicht der Speicher nicht → Absturz. Stories (`#stV`) und Reise-Story (`#trs`) fingen `gesture*` ebenfalls nicht ab. (2) Schwarz: `hlStGo` zeigte nur etwas, wenn das Foto geladen UND dargestellt werden konnte; kam `null` (Foto nicht gefunden/nicht erreichbar) oder ließ sich das Bild nicht dekodieren (sehr große Fotos auf iOS), blieb das Feld leer, ohne Hinweis. Welcher Fall bei Ferdinand vorlag, ließ sich ohne sein Gerät nicht belegen.

**Lösung (v742):** `noPinch(el)` (09c-highlights.js) für Highlight, Stories und Reise-Story: `gesture*` und Mehrfinger-`touchmove` werden abgefangen, `touch-action:none`; zwei Finger halten die Story nur an (wie Instagram). Anzeige: sehr große Fotos (> 2400 px) werden fürs Vollbild auf 2048 px verkleinert; klappt Laden/Darstellen nicht, erst das Vorschaubild, sonst ein sichtbarer Hinweis „Foto konnte nicht geladen werden“ mit Grund, plus Fehlerbericht (errors) mit Foto-Kennung. Daten werden nicht verändert.

**Test:** „Eigene Highlights …“: `gesturestart` wird verhindert, `touch-action:none`; fehlendes Foto zeigt Hinweis statt Schwarz.

---

## 2026-12-07 · Highlight bearbeiten: „Fertig“ führte aufs Profil statt zurück ins Highlight

**Meldung (Ferdinand):** Im Highlight oben auf Bearbeiten, dann „Fertig“ → man landet im Profil und muss das Highlight neu öffnen. Regel: immer dorthin zurück, wo man herkam.

**Ursache:** Der Stift in der Story schloss die Story (`hlStClose`) und öffnete den Bereich `hlEdit(id)`, ohne sich die Herkunft zu merken; `hlClose()` (Fertig, ×, Escape) schloss nur den Bereich – darunter lag das Profil.

**Lösung (v742):** `hlEdit(id, from)` merkt sich `{st:id, i:Fotonummer}`; `hlClose()` öffnet danach die Story wieder an demselben Foto (mit den neuen Daten). Nur nach „Highlight löschen“ geht es aufs Profil (das Highlight gibt es dann nicht mehr).

**Test:** „Eigene Highlights …“: Fertig und × im Bearbeiten führen zurück in die Story, ans selbe Foto.

---

## 2026-12-05 · Pop-up am Punkt der Profil-Weltkarte unaufgeräumt (v528)

**Meldung (Ferdinand, Screenshot Ziel „Lissabon“ im Vollbild, dunkel):** Nicht gut gelöst: Knöpfe weit auseinander, keine erkennbare Logik. Wie kann so etwas passieren?

**Ursache:** Mein Fehler bei Bau und Prüfung (v527/v528):
1. Gebaut aus dem vorhandenen Listen-Menü (`.addmenu`, min. 230 px breit, Zeilen mit Symbolkasten links). Die Aktionen kamen als zusätzliche Zeile darunter mit festen 38-px-Knöpfen und 52 px Einzug links. Sie füllten die Breite nicht aus, sondern klebten links unter dem Text. Bei einem Ziel blieb ein einzelner Knopf übrig, und rechts war viel leerer Platz.
2. Das Kartensymbol links sah wie ein eigener Knopf aus, war aber nur Deko der ganzen Zeile. „Öffnen“ und die übrigen Aktionen hatten verschiedene Formen, deshalb war keine Ordnung erkennbar. Die Symbole hatten kein Wort, also blieb unklar, was sie tun.
3. Geprüft habe ich nur einen Screenshot: hell, eine abgeschlossene Reise, vier Elemente. Ziel und dunkle Darstellung habe ich nicht angesehen. Der Test prüfte nur, ob es die Knöpfe gibt, nicht wie sie angeordnet sind.

**Zur Frage „Lissabon“:** Im Screenshot steht „Lissabon · Ziel“ (lila = gemerkt). Das ist ein Ziel aus Profil › Ziele, nicht die gelöschte Reise. Gelöschte Reisen und archivierte Ziele filtert `wmData()` seit v527 heraus. Ein Ziel bleibt bestehen, wenn eine Reise gelöscht wird.

**Lösung (v529):** Pop-up neu als kleine Karte, 272 px breit. Oben stehen Titelbild bzw. Ziel-Symbol in Reisefarbe, Name und „Status · Datum“ (beim Ziel „Ziel · n gemerkt“), nur zur Info. Darunter folgt eine gleichmäßige Reihe gleich breiter Knöpfe über die ganze Breite, je Symbol + kurzes Wort: **Öffnen** (zuerst, blau hervorgehoben) · Teilen · Personen · Tagebuch. Beim Ziel gibt es Öffnen · Teilen. Teilen erscheint nur, wenn es teilbare Orte gibt. Jede Aktion gibt es genau einmal, es gibt keinen doppelten Öffnen-Weg mehr über die Kopfzeile.

**Test:** Der Weltkarten-Test misst jetzt die Anordnung: Breite ≤ 280 px, alle Knöpfe gleich breit, in einer Zeile, Abstand ≤ 8 px, Reihe füllt die ganze Breite. Das gilt für Reise (4 Knöpfe) und Ziel (2 Knöpfe). Screenshots hell und dunkel liegen in /weltkarte-popup/.

**Commit/Version:** cccdf49 · SW v529

---

## 2026-12-05 · Gelöschte Reisen erscheinen weiter auf der Profil-Weltkarte

**Meldung (Ferdinand, Screenshot Profil › Karte):** Gelöschte Reisen (z. B. Lissabon, Tokio unter „Gelöschte Reisen“) werden auf der Karte noch angezeigt.

**Ursache (Code geprüft):** Löschen setzt nur `t.arch` (Papierkorb, wiederherstellbar); alle Listen filtern über `liveIds()` (`!t.arch`). Die Weltkarte (`wmData()`) lief dagegen direkt über alle `S.trips` und prüfte `t.arch` nur bei Zielen, nicht bei Reisen. Dadurch kamen besuchte Orte, Städte und geplante Orte gelöschter Reisen auf die Karte und in die Zähler (Länder/Städte/Orte). Die Beispielreise (`starter && seed`) wurde dort ebenfalls nicht ausgefiltert.

**Lösung (v527):** `wmData()` überspringt gelöschte Reisen und die Beispielreise wie `liveIds()`. Zusätzlich (Wunsch im selben Auftrag): Punkte sind anklickbar, Pop-up am Punkt mit der/den Reisen dort; „Reise öffnen“ öffnet die Planungskarte und fliegt dorthin.

**Commit/Version:** 4fe6926 · SW v527 · **Test:** „Profil: Weltkarte ohne gelöschte Reisen; Punkt antippen → Pop-up → Reise öffnen …“ (schlägt mit altem Stand fehl: Zahlen zählen Tokio mit).

---

## 2026-11-06 · Konto ohne Benutzernamen: falscher Name statt Mailadresse; Registrierung ohne Benutzernamen möglich

**Meldung:** Ferdinand (Screenshot Mitteilungen 14:53): „@Ferdinand ist „New York“ beigetreten (als Beobachter)“ – das Konto hatte keinen Benutzernamen, erwartet war die Mailadresse. Außerdem: Benutzername soll schon bei der Registrierung Pflicht sein.

**Ursache (Code geprüft):**
1. Die Registrierung (`suForm`) fragte nur E-Mail und Passwort ab. Der Benutzername war freiwillig und wurde erst später im Konto-Menü gesetzt – Konten ohne Namen waren also normal.
2. Für Personen ohne Benutzernamen zeigten mehrere Stellen nicht die Mailadresse, sondern nur den Teil **vor dem @** (`email.split("@")[0]`): Mitteilungen „beigetreten“/Kommentare (`ntName`), Kommentare (`cmList`), Fotos (`phWho`), Beobachter (`viewerName`). Bei einer Adresse wie `ferdinand…@…` sah das wie ein Personenname aus.
3. Offen: Genau „**@**Ferdinand“ (mit @) entsteht in `ntName` nur aus einem gespeicherten Profilnamen (`profiles/{uid}.name`) oder einem Freund mit diesem Namen, nicht aus der Mailadresse. Rückfrage an Ferdinand, welches Konto gemeint war; Profildaten sind von hier nicht lesbar.

**Lösung (v508):**
- Registrierung: Pflichtfeld „Benutzername“ (3–20 Zeichen, gleiche Regel wie bisher). Nach dem Erstellen des Kontos wird der Name sofort per Transaktion belegt (`nameClaim`: `usernames/{klein}` + `profiles/{uid}`). Ist er vergeben oder klappt das nicht, wird das eben erstellte Konto wieder gelöscht und das Formular zeigt „schon vergeben“ – es entsteht kein neues Konto ohne Namen. Währenddessen hält `acct.suBusy` die E-Mail-Bestätigungsseite zurück. Keine neuen Firestore-Regeln nötig (`signedIn()` gilt schon für das unbestätigte Konto).
- Ohne Benutzernamen zeigen alle genannten Stellen die **volle Mailadresse**.
- Bestehende Konten ohne Namen bleiben unverändert (Nachfrage beim nächsten Login: Rückfrage an Ferdinand).

**Commit/Version:** siehe Git-Log „Registrierung: Benutzername Pflicht“ · SW v508 · **Test:** „Registrierung: Benutzername ist Pflicht und eindeutig; ohne Benutzernamen erscheint die Mailadresse“.

## 2026-11-02 · Linienkarte Berlin: S-Bahn doppelt, Knick, Lücke (Friedrichstraße, Ostbahnhof, Hauptbahnhof) – Variante A

**Meldung:** Ferdinand (Screenshots 02:36/02:37, Analysen Opus/Sonnet/Fable, Entscheidung „A“ 07:07): S3/S5/S7/S9 an der Friedrichstraße mit Lücke, am Ostbahnhof doppeltes Bündel, am Hauptbahnhof Knick/Linse.

**Ursache (lokal mit dem Berlin-Auszug nachgebaut und gemessen):**
1. **U1 – S-Bahn rastete auf Fernbahngleise ein.** `grpOf` legte S-Bahn (`light`/`sbahn`) und Regional-/Fernverkehr in eine Gruppe. Auf der Stadtbahn liegen die Gleispaare 12–35 m auseinander, mal unter, mal über dem Einrastabstand (28 m) → Einrasten an/aus im Wechsel, S3 in 260 Stücken mit 10 Bündelgrößen.
2. **U2 – jede Linie zweimal.** In OSM hat jede Linie meist zwei Relationen (Hin/Rück) mit eigenem Gleis. Wo die beiden nicht zusammenrasten, lag dieselbe Linie zweimal nebeneinander (doppeltes Bündel Ostbahnhof, Linse Hauptbahnhof).
3. **U3 – versetzte Lücke Friedrichstraße:** Folge von 1 + 2: am Bahnsteig rastet ein Gleis ein, das andere nicht (Mindestlänge 150 m), die Linie endet und geht 12–16 m daneben weiter.
4. **U4 – Lücke am Zoo (nach Umbau sichtbar):** Ein eingerasteter OSM-Knoten wurde nicht als Anschlussknoten gemerkt (`VK` nur für neue Knoten). Später gebaute kurze Wege (7 m und 9 m, Weichenbereich) fanden ihren Anschluss nicht, das Stück fiel als Insel weg → 16 m Lücke in S3/S5/S7/S9.
5. **U6 – Prüfung sah es nicht:** `pruefen.mjs` prüfte nur Spitzen je Strich, keine doppelten Striche und keine versetzten Enden.

**Lösung (Linienkarten-Bau, keine App-Änderung):**
- S-Bahn ist eine eigene Gruppe `sbahn` (wie U-Bahn). Wege, die S-Bahn und Regionalzüge gemeinsam befahren, bleiben in `rail`.
- `eineRichtung()`: je Linie eine vollständige Relation; von weiteren Relationen nur Abschnitte, die > 40 m von schon behaltenen Gleisen liegen (Äste, Varianten), Wege dafür bei Bedarf geteilt. Richtung zwischen Linien abgestimmt: Linien mit vielen Wegen zuerst, jede weitere nimmt die Relation, die die schon gewählten Gleise mitbenutzt (sonst zerfiel das Bündel im Nord-Süd-Tunnel in zwei).
- Eingerastete OSM-Knoten werden als Anschluss gemerkt (Zoo).
- `pruefen.mjs`: neu `doppelt()` (dieselbe Linie zweimal nebeneinander ≥ 60 m, deckungsgleiche Anschlüsse zählen nicht) und `luecken()` (Linie endet und geht 3–30 m daneben weiter).

**Messung Berlin-Auszug (vorher → nachher):** Spitzen 86 → 29 · doppelte Striche 24 Stellen/2300 m → 3 Stellen/230 m · versetzte Lücken 4 → 0. An den drei gemeldeten Stellen jeweils 0 doppelt, 0 Lücken. Bilder: `bilder/vorher-nachher-berlin-friedrichstr-sbahn-gruppe.png`, `…-ostbahnhof-…`, `…-hbf-…`.

**Bekannte Folge:** Wo S-Bahn- und Ferngleise sehr dicht liegen (Zoo, ~15 m), liegen jetzt zwei Bündel nebeneinander und berühren sich bei Zoom 15–17, wenn S-Bahn und Regionalverkehr gleichzeitig eingeschaltet sind (`bilder/nachher-berlin-zoo-zwei-buendel-z15-z17.png`). Nur S-Bahn eingeschaltet: sauber. Rest doppelt: Gesundbrunnen S1 (90 m), Ostkreuz S5/S7 (70 m).

**Test:** „Linienkarte-Bau: S-Bahn eigene Gruppe, je Linie eine Fahrtrichtung, keine doppelten Striche/Lücken …“; die bisherigen Linienkarte-Bau-Tests bleiben grün.

**Nachtrag Neubau (08:35):** Der Bau Frankreichs lief nach dem Umbau über 70 min (vorher 19 min) und hielt die Veröffentlichung auf; Deutschland war nach 5 min fertig. Vermutete Ursache (ohne Frankreich-Daten nicht lokal nachprüfbar, Zugriff auf geofabrik hier gesperrt): viele kurze Teilstücke der Gegenrichtung (ab 60 m) mit freien Enden → Aufräumen der Inseln vergleicht je Linie alle Stücke miteinander (quadratisch), Frankreich hat Linien mit sehr vielen Relationen. Lösung: Teilstücke erst ab 200 m (`RW.min` 10), Zeitmessung je Schritt im Log, Bau je Land nach 50 min abgebrochen (letzter Stand bleibt, andere Länder werden veröffentlicht). Berlin danach: doppelt 3 Stellen/220 m, Lücken 0, Spitzen 24.

---

## 2026-11-02 · Globus (v504): Stadtpaket beim Ziel-Überblick nicht erkannt, Chat-Tastatur-Test zu langsam

**Meldung:** Volltest nach v504 (Globus beim Rauszoomen): „Ziel Paris ohne Reise … Ziel-Überblick ohne Stadtpaket“ rot, „Tastatur im Chat“ wackelig, GitHub-Lauf nach 20 min abgebrochen.

**Ursache:**
1. **Stadtpaket:** `cpIn()` nimmt ein Paket, wenn es ≥ 15 % des sichtbaren Ausschnitts bedeckt. Der Globus zeigt bei gleicher Zoomstufe etwas mehr Umland (Paris-Überblick: Anteil 14,9 % statt 15,1 % flach) → knapp unter der Grenze, Paket nicht geladen. Beleg: gleicher Testablauf mit/ohne Globus, Ausschnitt und Anteil ausgegeben.
2. **Tastatur-Test:** Ohne Reiseort steht die Karte auf Weltansicht (Zoom 1,2). Ein Globus-Bild braucht im Test-Chromium (Software-Grafik, keine echte GPU) ~200 ms statt ~100 ms flach; das bremst die 200-ms-Bewegung der Eingabezeile, feste Wartezeiten reichen nicht. Bei Stadtzoom (≥ 12) kein Unterschied (gemessen). Auf dem iPhone rechnet die GPU – dort nicht zu erwarten, aber bitte auf Flüssigkeit achten.
3. **Volllauf allgemein:** 17–22 Tests mit Klick-Zeitüberschreitungen, die einzeln alle grün liefen. Viele Tests starten ohne Reiseort in der Weltansicht; mit 4 parallelen Test-Browsern ohne GPU frisst das Globus-Bild die Rechenzeit (lokal 1377 s statt sonst ~200 s, GitHub-Lauf nach 20 min abgebrochen).

**Lösung:** `cpIn()` Grenze 12 % statt 15 %. Weltraum-Hintergrund einfarbig statt Verlauf (weniger Arbeit beim Zusammensetzen). Test „Tastatur im Chat“ stellt die Karte hinter dem Chat auf Stadtzoom und wartet nach jeder Tastatur-Änderung auf das Ende der Bewegung (`CHKB.anim`) statt fester Zeit. Klicktests (`?rptest`) zeichnen die Karte flach (`GLOBE = false`); nur der Test „Globus“ schaltet den Globus ein. Die App für Nutzer zeigt immer den Globus.

**Test:** „Ziel Paris ohne Reise …“, „Tastatur im Chat …“, „Globus: …“.

---

## 2026-11-02 · Fähren dick gestrichelt statt fein (alle Städte)

**Meldung:** Ferdinand 01:23: Fähren sollen nicht dick gestrichelt sein, sondern fein in einem Blauton, der sich vom Wasser abhebt.

**Ursache:** Gestaltungsvorgabe aus der Anfangszeit (NYC-Fähren): `OV.dash.ferry` [3,2], Breite bis 3,2 px plus weißer Rand (`ovCase`) und Himmelblau #1BA1E2, das dem hellen Wasser (#A9D3F2) ähnelt. Paket-Fähren nahmen zudem die Datenfarbe, die Linienkarte zeichnete Fähren so dick wie Bahnen.

**Lösung (v503):** Eine Fährfarbe überall (`OV.col.ferry` = Petrolblau #08809A; auch Stationen und Linienkarte), durchgezogen (Strichelung entfernt), fein (`OV.w.ferry` 0,5–1,7 px, auch in `lnWidth` für die Linienkarte), ohne weißen Rand. Abstand zur Wasserfarbe hell/dunkel deutlich.

**Test:** „Fähren fein in Petrolblau statt dick gestrichelt …“; „Linienfarben …“ angepasst (Rand nur noch unter Bahnen).

---

## 2026-11-02 · Bündel in Kurven: Abstände schwanken, Linien kreuzen, graue Geisterlinie (Chicago Loop, Vergleich Apple)

**Meldung:** Ferdinand 01:22 (3 Screenshots): Bei Apple bleiben die Abstände in der Kurve gleich (konzentrische Bögen). Bei uns kreuzt Grün in der Kurve Lake/Wabash die anderen Linien, Abstände schwanken, an Wells/Van Buren eine graue Linie.

**Ursache (an den echten Chicago-Paketdaten geprüft):**
1. **Jede Linie hat ihren eigenen Verlauf.** Die Stadtpakete übernehmen je Linie den Fahrplan-Verlauf (GTFS-Shape). Auf derselben Strecke liegen diese einige Meter auseinander und schneiden Ecken verschieden ab (Lake/Wabash: 4 verschiedene Eckpunkte für 5 Linien). `line-offset` versetzt aber den eigenen Verlauf jeder Linie → Abstände schwanken, in der Kurve kreuzen sich Linien; der weiße Rand eines abweichenden Verlaufs scheint als graue „Geisterlinie“ durch.
2. **Plätze doppelt vergeben.** `lnSlots` verteilte Plätze stadtweit nach Reihenfolge (bei > 5 Linien `i % 5 − 2`): Brown und Purple hatten beide −1 und lagen im Loop übereinander.
3. **Zeichenrichtung.** `line-offset` wirkt nach rechts der Zeichenrichtung; im Loop fahren Linien gegenläufig → gleicher Platz landet auf verschiedenen Seiten (gefunden beim Gegenprüfen: Brown verschwand unter Orange).

**Lösung (Stadtpaket-Bau `tools/stadtpakete/buendel.mjs`, App v503):**
- Gemeinsame Grundlinie: Linien nacheinander (längste zuerst); läuft eine Linie ≥ 40 m neben schon gelegten (≤ 12 m, ähnliche Richtung), übernimmt sie deren Punkte samt Ecke. Stärker abgeschnittene Ecken werden überbrückt, wenn dieselbe Grundlinie danach passend weitergeht. Kurze Berührungen (flache Kreuzungen) bleiben – Lehre aus Berlin 01.11. Übernahme nur zusammenhängend (kein Sprung auf die Gegenrichtung einer Schleife).
- Einheitliche Richtung: übernommene Abschnitte laufen in Richtung der Grundlinie (gegenläufige werden umgedreht); die App verbindet solche Stücke nur noch Ende an Anfang (`lnClean(…, keep)`), ohne sie umzudrehen.
- Doppelte Stücke derselben Linie (Hin-/Rückrichtung mit verschiedenen Ecken) fallen weg.
- Plätze je Bündel: Linien, die ≥ 100 m teilen, bekommen verschiedene Plätze (0, −1, +1 …), je zusammenhängendem Bündel mittig (2 Linien ±0,5). Im Paket als `O` je Linie; ältere Pakete wie bisher.
- Geprüft: Chicago Loop 5 Linien = 5 Plätze, Lake/Wabash und Wells/Van Buren konzentrisch ohne Kreuzung und ohne Geisterlinie (Bilder `vorher-nachher-chicago-lake-wabash-buendel.png`, `vorher-nachher-chicago-wells-vanburen-buendel.png`, links vorher, rechts nachher). Paris/London/Berlin/Bremen: keine Linie länger als vorher (keine Umwege).

**Wirksam:** sobald die Stadtpakete neu gebaut sind (GitHub Action „Stadtpakete“ nach diesem Push). Linienkarte (Deutschland, PMTiles) hat einen eigenen Bündel-Bau und ist nicht betroffen.

**Test:** „Bündel in Kurven wie Apple Karten: gemeinsame Grundlinie, gleiche Abstände, feste Reihenfolge, keine Geisterlinie (Chicago Loop)“.

---

## 2026-11-01 · Volltests v500/v501: „Tastatur im Chat … Zweites Antippen“ und „Linienkarte Bremen … Ausgeblendete Linie“ (wackelig)

**Meldung:** Klicktests 41362688170 (v501): „Zweites Antippen: Eingabe springt statt zu gleiten: 844,844,844,731,466,…“. Klicktests 41360681163: „Ausgeblendete Linie bleibt in der Linienkarte“ (Bremen); im selben Lauf der Chat-Test erst im 2. Versuch. Beide lokal und in anderen Läufen grün; die App-Änderungen dieser Runde (Karte/Busse) berühren beide Stellen nicht.

**Ursache:** Testaufbau, nicht die App.
- Chat: Die Eingabe gleitet zeitgesteuert (`chSetH`, Ease-out). Zwischen den Bildern 731 (30 %) und 466 (Ziel) lag ein einzelnes langes Bild des CI-Rechners – die Zwischenlagen fallen dann zwangsläufig weg. Der Last-Schutz des Tests zählte nur, ob **mehr als 2** der ersten 12 Bilder > 60 ms dauerten; ein einzelnes langes Bild mitten in der Bewegung blieb unerkannt.
- Bremen: Nach dem Ausblenden wartete der Test fest 300 ms und fragte dann die gezeichneten Linien ab. Unter Last ist das neue Bild dann noch nicht gezeichnet.

**Lösung:** Chat-Test misst die Dauer jedes Bilds; liegt während der Bewegung (vom ersten bewegten Bild bis zum Ziel) ein Bild über 60 ms, wird das Gleiten nicht beurteilt (Endlage wird weiter geprüft). Bremen-Test wartet gezielt, bis die Linie aus dem gezeichneten Bild verschwunden ist (höchstens 4 s), statt fester Wartezeit.

**Commit/Version:** siehe nächster Commit (nur Tests). **Test:** beide Tests lokal grün.

---

## 2026-11-01 · Bushaltestellen beim Rauszoomen unsichtbar (Chicago, Vergleich Apple)

**Meldung:** Ferdinand 00:34 (4 Screenshots): Bushaltestellen erscheinen erst mit dem Symbol; etwas weiter draußen sieht man nicht, wo Busse halten. Apple zeigt davor kleine Punkte.

**Ursache:** Bushaltestellen hängen an `dst-ic` (Symbol) und sind dort erst ab `OV.z.busStop` (15,5) im Filter. Der Kreis `dst` zeigt nur Bahnstationen (`inS` ohne Bus) und endet bei Zoom 14. Zwischen Busliniensichtbarkeit (13,5) und 15,5 gab es also keine Darstellung der Haltestelle.

**Lösung:** Neue Ebene `dbst` (Kreis in Busblau, weißer Rand) für Bushaltestellen von Zoom 14 bis 15,5, danach übernimmt das Symbol. Antippbar (in `DSTL`). Stärken in `OV.w.busDot`/`busDotRim`.

**Commit/Version:** 89c0618 · SW v502 · **Test:** „Busse auf der Straße …“ (Teil Haltestellen: Punkt bei 14,6, Symbol bei 16,2) – schlägt mit dem alten Stand fehl.

---

## 2026-11-01 · Buslinien neben der Straße, durch Häuser, am Fluss, mehrere Striche (Chicago)

**Meldung:** Ferdinand 00:29–00:31 (4 Screenshots): 36 Broadway neben der Wells Dr, Busse an der LaSalle-Brücke über dem Fluss, mehrere Striche nebeneinander. Gewünscht (Antwort „B“): je Fahrtrichtung eine Linie in der Mitte ihrer Fahrbahnseite wie bei Apple am Columbus Dr.

**Ursache:** Die Busverläufe im Stadtpaket kommen aus den GTFS-`shapes` des Betreibers (CTA). Diese sind ungenau (oft 10–30 m neben der Straßenachse, Ecken abgekürzt) und je Richtung ein eigener, leicht versetzter Verlauf → mehrere Striche. OpenStreetMap-Verläufe wurden bisher nur für Linien ohne Verlauf (Luftlinien, `_st`) eingesetzt (`osmFill`). Eine Fahrtrichtung kannte das Paket gar nicht, deshalb konnte die App nicht je Richtung zeichnen.

**Lösung:**
- Paketbau (`tools/stadtpakete/bus.mjs`, `osmBus` in build.mjs): Für jede Buslinie mit OSM-Relation (gleiche Nummer) kommen die Straßenachsen aus OSM. Die Fahrtrichtung je Weg ergibt sich aus der Reihenfolge der Relation (Anschluss an den Vorgänger). Wege, die in beide Richtungen befahren werden, gehen hin und zurück als zwei gerichtete Striche hinaus (`GD = 1`), Einbahnstraßen/getrennte Fahrbahnen (eigener OSM-Weg) mittig (`GD = 0`). Aufeinanderfolgende Stücke werden verkettet. Übernommen wird nur, wenn OSM den GTFS-Verlauf abdeckt (≥ 85 % der Punkte ≤ 40 m), sonst bleibt GTFS.
- App: gerichtete Stücke als eigenes Objekt (`sd = 1`), `line-offset` = 3,5 m rechts der Achse (Rechtsverkehr), in Pixel je Zoom und Breitengrad umgerechnet (exponentiell). Gilt für alle Stadtpakete außer London (dort eigener Bau, Linksverkehr).
- Geprüft mit Testdaten (Wells Dr); echte Pakete baut die Action „Stadtpakete“ neu, Ergebnis im Log „Busse auf der Straße (OpenStreetMap)“.

**Commit/Version:** 89c0618 · SW v502 · **Test:** „Busse auf der Straße wie Apple Karten …“.

---

## 2026-11-01 · Linienkarte Berlin: Spitzen, Zacken, Zickzack und Knick am Abzweig (A100, Freiheit, Westhafen, Bornholmer Straße, Gesundbrunnen)

**Meldung:** Ferdinand 00:17 (6 Screenshots): S41 mit Spitze an der A100, S9 mit Zacke an der Freiheit, S41/S42 laufen bei Westhafen als zwei Striche mit Zickzack, Abzweige an Bornholmer Straße und Gesundbrunnen mit spitzem Knick.

**Ursache (geprüft im Code und im Berlin-Auszug):** In Berlin zeichnet die Linienkarte (`tools/linienkarte/graph.mjs`), nicht das Stadtpaket. Sie legt parallele Gleise zu einer Mittellinie zusammen: Jeder Punkt eines Gleises rastet auf den Knoten eines fremden Gleises ein, wenn der ≤ 28 m quer und ≤ 32° schräg liegt; mit Hysterese hält er bis ~40 m. Eingerastete Läufe wurden erst unter 40 m wieder gelöst.
- Flach kreuzendes fremdes Gleis (A100, Freiheit): die Linie rastet 50–130 m darauf ein → Spitze.
- S-Bahn-Gleise neben Fern-/Regionalgleisen in 25–40 m Abstand (Westhafen): abwechselnd ein- und ausgerastet → Zickzack, zwei Striche.
- Abzweig (Bornholmer Straße): die Hysterese hält die abzweigende Linie im Bündel, bis die Gleise ~40 m auseinander sind, dann springt sie mit Knick hinüber.
Der bisherige Knick-Zähler (nur Knicke > 60°) meldete 0, weil diese Spitzen bei 30–45° liegen. Map-Matching (Vorschlag) hätte nicht geholfen: die Linien liegen schon auf echten OSM-Gleisen.

**Lösung (nur Linienkarten-Bau, bisherige Fixes 941a295/e10e506 unverändert):**
- Zusammengelegt wird nur, was mindestens 150 m nebeneinander läuft (`MINRUN`); kürzere Läufe lösen sich.
- Wo sich die Gleise wirklich trennen (danach ≥ 150 m frei), rollt der Lauf am Ende auf, solange der Abstand schon > 12,6 m ist: der Abzweig verlässt das Bündel früh und im Bogen statt bei 40 m mit Knick.
- Kurze Lücken im Bündel bis 200 m (Bahnhöfe, wo die Gleise kurz auseinanderlaufen) werden überbrückt, wenn beide Seiten am selben Gleis hängen.
- Neue Prüfung `tools/linienkarte/pruefen.mjs`: je Linie (über Stückgrenzen) Abweichung von der Sehne > 5 m auf 50 m = Spitze/Zacke. Berlin-Auszug: Westhafen 3 → 0, Gesundbrunnen/Bornholmer 13 → 10, gesamt 79 → 86 (Rest meist echte Weichenfelder Ostkreuz/Friedrichstraße, dort neu 2 Bündel statt 1). A100 und Freiheit liegen außerhalb des Prüfausschnitts, dort greift dieselbe Regel (Test mit flacher Kreuzung).
- Bilder: `fehlerprotokoll/bilder/vorher-/nachher-berlin-westhafen-linienkarte.png`.

**Offen:** Ostkreuz und Friedrichstraße zeigen weiter Knoten, wo sich Bündel kreuzen bzw. teilen; nach Ferdinands Prüfung auf dem iPhone gezielt weiter.

**Commit/Version:** 9c5877b (nur Linienkarten-Bau, App unverändert) · Linienkarte neu gebaut (GitHub Action „Linienkarte“) · **Test:** „Linienkarte-Bau: keine Spitzen an flach kreuzenden Gleisen …“ – schlägt mit dem alten Stand fehl (2 Spitzen).

---

## 2026-11-01 · Bündel ohne Lücken: Linien liegen direkt aneinander (Chicago Loop, Vergleich Apple)

**Meldung:** Ferdinand 00:25 (Screenshots Apple vs. App): Bei Apple sind zwischen nebeneinanderliegenden Linien kleine weiße Lücken, bei uns nicht.

**Ursache:** Abstand je Platz im Bündel (`OV.w.off`) war kaum größer als die Linienbreite: Zoom 16 Bahn 3 px breit, Abstand 3,3 px → 0,3 px Lücke; Zoom 14: 2 px breit bei ~2,6 px Abstand. Der weiße Rand (`ovCase`, eigene Ebene unter den Linien) lag dadurch vollständig unter der Nachbarlinie.

**Lösung:** `OV.w.off` = Linienbreite + Lücke je Zoom (12: +0,7 · 14: +1,1 · 16: +1,5 · 18: +1,9 px). Die Lücke ist schmaler als der doppelte weiße Rand, also durchgehend weiß. Alles, was mit `OV.w.off` rechnet, wandert mit: New Yorker Versatz in der Form (v491), Linienkarte, Stadtpakete, Transitland, Stationspunkte (v500; Bezug Zoom 16 jetzt `ovAt(OV.w.off, 16)` statt fest 3,3). Bündel werden etwas breiter (5 Linien bei Zoom 16 ≈ 18 statt 13 px).

**Commit/Version:** afad588 · SW v501 · **Test:** „Lücken im Bündel wie Apple Karten …“ – schlägt mit dem alten Stand fehl (Lücke 0,3 px).

---

## 2026-11-01 · Volltest v500: „Grafikkarte … Stationen bleiben nach Ausschalten“ (wackelig)

**Meldung:** Klicktests-Lauf 41356154270 (main 7514d3c, v500): ein Test rot, beide Versuche, Lauf mit 704 s deutlich langsamer als sonst.

**Ursache:** Nicht durch v500 verursacht: Der Commit ändert nur Stadtpaket-Stationspunkte (ddot, dst), nicht die New-Yorker Stationsquelle `subst`, die der Test prüft. Einzeln lokal 4× grün (auch mit dem Vortest „Routenoptionen“), Wiederholung desselben Commits in der Action grün. Genaue Zeitursache unter Last nicht reproduzierbar; Verdacht: Kartenstil wird unter Last nachgeladen, während `stSet(false)` läuft (`mapReady`/alte Quelle).

**Lösung:** Keine Code-Änderung. Wiederholung des Laufs bestanden. Bei erneutem Auftreten: Test auf `mapReady` und frische Quelle warten lassen.

**Commit/Version:** v500 (7514d3c), Lauf 41356154270 Versuch 2 grün.

---

## 2026-11-01 · Chicago Loop anders als Apple: Bündel fehlt, Busnetz zu dicht und dunkel, Nummern scheinbar auf falscher Linie, keine Stationen

**Meldung:** Screenshots 20:10 (App vs. Apple Karten, Loop): Apple zeigt den Hochbahn-Ring als Bündel aus fünf Farben, Bahn kräftig, Busse dünn/hell und in der Übersicht nur wenige, Beschriftung „8 Halsted“; die App einen einzelnen orangen Ring, ein dichtes dunkles Busnetz, lose Nummern in verschiedenen Farben („146/148“ an der roten, „851“ an der blauen Linie), keine Stationen.

**Ursache:**
- Der Screenshot zeigt noch Transitland (Hinweis „ÖPNV: Transitland“ unten): das Chicago-Paket (v497, 19:21 live, Paket 19:31 veröffentlicht) war auf dem iPhone noch nicht geladen (alte App-Version im Speicher). Transitland zeichnet ohne Versatz (`TLO = 0`, Absicht seit 30.10.), deshalb liegen die fünf Loop-Linien deckungsgleich übereinander und nur die oberste ist sichtbar. Mit dem Paket liegen sie nebeneinander (geprüft: Bild nachher-chicago-loop-z14).
- „Falsche Nummern“: die Beschriftung `tl-lbl` war Text in der Datenfarbe der jeweiligen Linie. CTA färbt Expressbusse rot (#B71234), 146/148 fahren auf derselben Straße wie eine Bahnlinie → rote Nummern an einer roten Linie wirken wie deren Name. Die Nummer gehörte zum dünnen Bus daneben.
- Busnetz: alle Buslinien ab Zoom 13,5 gleichzeitig, mit v497 zudem kräftiger und breiter gemacht (Aufgabe 24) – in der Übersicht zu viel.
- Stationen: in Transitland-Städten liefert `tlStopsOf()` Stationen erst ab Zoom 12 und nur aus den gezeichneten Linien; im Paket sind sie da (Name ab Zoom 12, Symbol ab 14).

**Lösung (v498):**
- Busse dünner als jede Bahn (Breite 0,8 px bei Zoom 14 statt 1,3) und etwas durchsichtiger (80 %); Farbe bleibt Busblau (helleres Blau war von der Fähre nicht mehr zu unterscheiden, Test „Linienfarben“).
- Zoomstufen wie Apple: unter Zoom 15 nur Hauptbusse (das Drittel mit dem dichtesten Takt werktags, aus den Wartezeiten `W` des Pakets), ab Zoom 15 alle (`BUSALL`, Filter auf `dbus`/`dbus-lbl`).
- Transitland-Beschriftung als Plakette in der Farbe der eigenen Linie (Busse in Busblau, `TLLBL`), wie bei den Paketen; als Bild statt Kartenschrift, dadurch auch ohne Schriftdatei.
- Bündel für Transitland bleibt aus (Begründung oben); dafür Städte als Paket aufnehmen.

**Nachtrag Stationen (17, Ferdinand 21:47 „Ja, jetzt umsetzen“, v499):** Ursache, warum es bisher keinen Punkt je Linie gab: die Station war ein einzelner Kreis bzw. ein Symbol am Stationsort; die Linien liegen aber per `line-offset` (Platz × `OV.w.off`, wächst mit dem Zoom) neben der Mittellinie, also neben diesem Punkt. Lösung: `lnDots()` sucht je Station und Linie den nächsten Punkt der Linie (≤ 80 m) und die Richtung des Abschnitts; Ebene `ddot` zeichnet dort einen Punkt in Linienfarbe mit weißem Rand. Der Versatz steckt im Bild (`pd|Farbe|Platz`, Bezug Zoom 16), gedreht auf die Seite der Linie (`icon-rotate`, an der Karte ausgerichtet) und mit `icon-size` im selben Verhältnis wie `line-offset` skaliert – der Punkt sitzt so bei jedem Zoom auf seinem Strich. Stationen mit Punkten zeichnen keinen Kreis und kein Symbol mehr darüber (Merkmal `dd`), der Name bleibt. Gilt für Stadtpakete und OpenStreetMap-Linien; die Linienkarte (eigene Versätze im Bau) bleibt wie bisher.
Folgefehler im Volltest (v499, „Stadtpakete: Berlin“): Ursache – die Punkte ersetzten Kreis und Symbol, folgten aber nicht der Zoom-Rangfolge der Stationen (weit weg nur Umstiegsknoten) und waren nicht antippbar (Tipp-Suche `dstAt` kannte nur `dst`/`dst-ic`). Lösung v500: Punkte mit Stationsname und Bedeutung, gleicher Zoomfilter `stZ` wie der Kreis, Ebene `ddot` in `DSTL` (antippbar); Test prüft Antippen.
Nebenbei behoben (beim Prüfen gefunden): ein Zeilenkommentar `//` mitten in der Filterzeile hätte die Filter für Symbol und Name abgeschaltet – vor dem Push korrigiert.
Commit 77a2e68 · SW v499 · Test: „Stationen wie Apple Karten: auf jeder Linie des Bündels ein Punkt in Linienfarbe …“.

**Commit/Version:** c0e5d80 · SW v498 · **Test:** „Busse wie Apple Karten …“ erweitert (Übersicht nur Hauptbus, nah alle; Bus dünner als Bahn; Paket hat Vorrang vor Transitland; Transitland-Plakette).

---

## 2026-11-01 · Buslinien roh gezeichnet: lose Enden, schräge Abkürzungen, neben der Straße, Richtungen übereinander (Chicago, Vergleich Apple Karten)

**Meldung:** Screenshots Chicago N Columbus Dr / E Randolph: Buslinien laufen neben der Straße und über Gehwege, kürzen an Kreuzungen schräg ab, haben lose Enden und Haken; beide Richtungen liegen übereinander; Liniennummern als gedrehter Text auf der Linie. Apple: je Linie ein Strich, jede Richtung auf ihrer Seite, Plakette mit Nummer + Name in Linienfarbe („20 Madison“).

**Ursache:** Busse werden ohne jede Aufbereitung direkt aus den Quellen gezeichnet:
- Transitland (`tl-bus`): die Linie kommt so, wie sie in den Vektorkacheln steht. Die Kacheln enden bei Zoom 14 und sind dafür vereinfacht (Douglas-Peucker); bei Zoom 16–17 werden sie nur vergrößert. Vereinfachte Ecken = schräge Abkürzungen über Kreuzungen und Abweichungen von bis zu einigen Metern neben die Straße. Je Linie liegen Hin- und Rückweg als ein Objekt übereinander; Abweichungen einzelner Fahrten (Umleitungen, Depotfahrten) bleiben als Haken und lose Enden stehen.
- Stadtpakete/OpenStreetMap (`dbus`): je Linie ein Objekt mit allen Verläufen (beide Richtungen) ohne Versatz → übereinander; ebenfalls keine Bereinigung von Stummeln.
- Alle Busebenen (`bus`, `dbus`, `tl-bus`) zeichnen in einer einheitlichen, halb durchsichtigen Busfarbe (`OV.op.bus` 0,5), nicht in der Linienfarbe; Beschriftung über `TPLINE`/`tl-lbl` als gedrehter Text.
- Für Chicago gibt es kein Stadtpaket, nur Transitland – die genauen Verläufe des Fahrplans (CTA-GTFS-Shapes, je Richtung) werden nicht genutzt.

**Beleg:** `index.html`: `tl-bus` = `type:"line"` direkt auf `source:"tl-r"` (maxzoom 14) mit fester Farbe `token("--bus")`; `cpGeo()` baut je Linie ein `MultiLineString` aller Verläufe ohne `o`; `OV.op.bus = .5`. CTA-GTFS (Mobility Database) hat getrennte Verläufe je Richtung (`trips.txt` direction_id, `shapes.txt`, 1,33 Mio. Punkte).

**Lösung (Teil 1, v497):**
- Chicago bekommt ein Stadtpaket aus dem CTA-Fahrplan (8 L-Linien, 125 Buslinien; Bauwerkzeug `tools/stadtpakete/build.mjs`, Eintrag `chicago`). Damit kommen die Busse nicht mehr aus den vereinfachten Transitland-Kacheln, sondern wie in Berlin/Paris/Bremen aus OpenStreetMap-Linienverläufen (Straßenachse, je Einbahnstraße die eigene Fahrbahn) bzw. aus den genauen Fahrplanverläufen.
- Busverläufe in allen Stadtpaketen doppelt so genau (Toleranz 4 m statt 9 m): die gröbere Vereinfachung war die Ursache der schrägen Abkürzungen an Kreuzungen.
- Neue Aufbereitung je Linie in der App (`lnClean`): Spitzen im Verlauf (hin und sofort zurück, z. B. Abstecher in Haltebuchten oder Wenden) werden geglättet, kurze Stücke mit losem Ende (Haken, Stummel bis 60 m) entfallen, aneinanderstoßende Stücke werden zu einem durchgehenden Strich verbunden (runde Ecken statt Kappen an jeder Kreuzung). Gilt für Bus (60 m) und Bahn (25 m).
- Beschriftung wie Apple Karten: Plakette mit der Nummer, daneben der Name in der Linienfarbe („20 Madison“, `tpBus`, Bild `tb|…`), wiederholt entlang der Linie, weicht anderen Beschriftungen aus.
- Farbe: alle Busse in einem kräftigen Busblau (#2F6BC8, dunkel #6FA0EA) mit 90 % Deckkraft statt gedämpft und halb durchsichtig; Linien etwas breiter. Die Datenfarben taugen nicht (CTA: Grau, Schwarz, Expressbusse rot wie die Red Line).

**Lösung (Teil 2, Prüfung mit echten Paketen nach dem Bau am 01.11., 19:31):**
- Chicago-Paket gebaut und veröffentlicht (124 Buslinien). Die CTA-Verläufe sind bereits auf die Straßenachse gelegt und je Richtung getrennt; bei Einbahnstraßen-Paaren (z. B. Madison/Washington) liegt jede Richtung auf ihrer Straße, auf Straßen mit beiden Richtungen ein Strich wie bei Apple (Aufgaben 20–22). OpenStreetMap-Verläufe braucht es dafür nicht (Bau-Log: „OSM-Verläufe Bus 0 ersetzt“ – alle Linien haben eigene Verläufe).
- Bahnbündel (25): dieselbe Aufräum-Funktion `lnClean` (Spitzen, Stummel bis 25 m, durchgehende Striche) gilt auch für Bahnlinien; Farben und Nebeneinander (`lnSlots`) bleiben.
- Haltestellen (27–29): jede Haltestelle trägt ihre eigenen Linien (gegenüberliegende Haltestellen getrennt, also je Straßenseite), sie wird auf ihre Linie gesetzt (`stSnap`, bis 80 m); Busplaketten an der Linie weichen einander und den Stationsnamen aus (MapLibre-Kollision, Abstand 420 px), Bushaltestellen erst ab Zoom 15,5.
- Bilder „nachher“: `/mnt/project-files/fehlerprotokoll/bilder/` (Chicago Loop, Bremen Hbf, Berlin Gesundbrunnen). „Vorher“ = Ferdinands Screenshots; hier nicht nachstellbar, weil Grundkarte und Transitland aus der Testumgebung nicht erreichbar sind (Bilder ohne Straßen).
- Offen: Städte ohne Stadtpaket zeigen Busse weiter aus den vereinfachten Transitland-Kacheln (Zoom 14). Abhilfe dort: Stadt als Paket aufnehmen.
- Nebenbei: Bau-Log der Stadtpakete meldete „Fahrt nicht zusammenhängend“ 600 000-mal (2,5 MB Log) → je Fahrt einmal, höchstens 20.

**Commit/Version:** 1cfbca6 · SW v497 · **Test:** „Busse wie Apple Karten: je Linie ein Strich in Busblau, Plakette mit Name („20 Madison“), ohne Haken und Stückelung (Stadtpaket Chicago)“; „Linienfarben: … Bus kräftiges Busblau …“ angepasst.

---

## 2026-11-01 · Haltestellen nur als Kreis statt Symbol mit Linien (Chicago, Vergleich Apple Karten)

**Meldung:** Screenshots Chicago (Stöbern): Bushaltestellen am N Columbus Dr sind nur Kreise. Gewünscht wie Apple Karten: Symbol des Verkehrsmittels und daneben die Linien als Plaketten, für sämtliche Verkehrsmittel.

**Ursache:** Die Apple-Darstellung (Symbol ab Zoom 14, Name, Linien-Plaketten; v471) hängt an der gemeinsamen Haltestellen-Quelle `dst` (OpenStreetMap/Overpass, Stadtpakete, Linienkarte) und an den New Yorker Stationen (`subst`). Überall, wo Transitland die Linien liefert (Chicago und alle Städte ohne Stadtpaket mit Transitland-Schlüssel), kamen die Haltestellen aber aus eigenen Ebenen `tl-st`/`tl-bst`, die nur Kreise zeichnen. Grund: Transitland-Haltestellen tragen keine Linien; `tlList()` gab deshalb eine leere Haltestellen-Liste an `dst` weiter (`st:[]`), und die Kreise blieben als Ersatz. Zusätzlich kannte das Haltestellen-Symbol (`tpMode`) nur drei Bilder: Bus, Fähre und ein gemeinsames für alle Bahnen (Tram, U-Bahn, S-Bahn, Zug, Seilbahn sahen gleich aus).

**Beleg:** `index.html`: `tl-st`/`tl-bst` sind `type:"circle"`; `tlList()` setzt `VV = {tr:{… st:[] …}}`; `tpMode()` hat nur die Zweige `ferry`, `bus` und „sonst“.

**Lösung:** Alle Haltestellen laufen jetzt über dieselbe Darstellung (`dst`): Symbol des Verkehrsmittels, daneben die Linien als farbige Plaketten, bei Bahnhöfen zusätzlich der Name.
- Transitland: neue Funktion `tlStopsOf()` ordnet jeder Haltestelle die Linien zu, deren Verlauf an ihr vorbeiführt (Bus bis 30 m, Bahnhof bis 120 m, über ein Raster der Linienabschnitte im Ausschnitt), nur eingeschaltete Verkehrsmittel und Linien. `tlList()` gibt sie an `dst` weiter; die Kreis-Ebenen `tl-st`/`tl-bst` bleiben aus. Steht an einer Bahnhaltestelle auch ein Bus, kommen die Buslinien als zweite Reihe dazu (wie bisher bei den Stadtpaketen).
- Bushaltestellen wie bei Apple nur Symbol + Linien, ohne Namen (`dstImg`): sonst verdrängten sich die Namen gegenüberliegender Haltestellen und eine Seite fehlte.
- Eigene Symbole je Verkehrsmittel (`tpMode`): U-Bahn (zwei Frontfenster), Tram/Stadtbahn (Stromabnehmer), Zug/S-Bahn/Regional-/Fernverkehr (runde Front, Schienen), Seilbahn (Kabine am Seil), Bus, Fähre; Farben je Art in `OV.col.sm` (S-Bahn grün, Züge grau).
Gilt für alle Städte und Quellen: Transitland, OpenStreetMap/Overpass, Stadtpakete, Linienkarte. New York nutzt dieselben Symbole.

**Commit/Version:** 1b65e00 · SW v496 · **Test:** „Haltestellen wie Apple Karten: Symbol je Verkehrsmittel und Linien-Plaketten statt Kreis, auch bei Transitland (Chicago)“.

---

## 2026-11-01 · Ort-Detail: „@Hannah_zim Outstanding“ unter Bewertungen · Freunde, mit Ferdinands Fotos, Fotos nicht antippbar

**Meldung:** Ferdinand (Screenshot): Bei einem Ort der gemeinsamen New-York-Reise steht unter „Bewertungen · Freunde · 1“ eine Bewertung von @Hannah_zim. Die Fotos sind seine eigenen, und sie lassen sich nicht antippen.

**Ursache 1 (Bewertung kommt aus der eigenen Reise):** „Freunde“-Bewertungen sind Einträge in `recs/{uid}/items` der Freunde, gefunden nur über die Lage (`friendRecs()`: < 40 m bzw. < 150 m mit gleichem Namensanfang). Hannah ist Freundin **und** Mitreisende. Ihr Eintrag wurde von ihrem Gerät aus der **gemeinsamen** Reise gebaut (`recCollect()` – Schlüssel `{Reise}_{Ort}`). Bewertung (`t.rating`) und Fotos einer Reise gibt es nur einmal für alle Mitreisenden; ihr Eintrag enthält also die Reise-Bewertung und die für Freunde freigegebenen Reise-Fotos (Ferdinands), keine eigene Meinung von Hannah. `friendRecs()` und `dcLoad()` filterten Einträge aus Reisen, die man selbst hat, nicht heraus → die eigene Reise erschien als Empfehlung von Hannah (auch in Entdecken und „… empfiehlt das“).
Warum Hannahs Gerät den Eintrag überhaupt geschrieben hat: Bis v395 gab **jedes** Mitreisenden-Gerät alle veröffentlichten Orte der gemeinsamen Reise weiter (Fehler vom 28.10., Katz's). Seit v396 nur noch das Gerät dessen, der veröffentlicht hat (`pubP[Ort] = uid`); alte Einträge löscht Hannahs Gerät erst beim nächsten Start mit neuer Version. Der Eintrag zeigt „Okt. 2026“, wurde also im Oktober geschrieben – passt zu einem alten, noch nicht aufgeräumten Eintrag. Alternativ hat Hannah die Sichtbarkeit selbst auf „Freunde“ gestellt. Welche der beiden Möglichkeiten zutrifft, ist ohne Zugriff auf die Daten nicht belegbar; die App zeigt es jetzt an (Lösung 3). Daten wurden nicht verändert.

**Ursache 2 (Fotos nicht antippbar):** `rvSection()` gab die Fotos als reine `<img>` ohne Aktion aus; die vorhandene Vollansicht für Empfehlungen (`dcFull`) wurde dort nicht verwendet.

**Lösung:**
1. Neue Funktion `recFromMyTrip(r)`: Empfehlung, deren Schlüssel mit einer eigenen Reise beginnt (`{uid}/{Reise}_…`), ist keine Freundes-Bewertung. Gefiltert in `dcLoad()`, `pubLoad()` und `friendRecs()` – damit überall gleich (Ort-Detail, „empfiehlt das“, Entdecken, Öffentlich).
2. Fotos der Bewertungen sind Knöpfe → Vollansicht `dcFull` (Wischen, ×), Schließen führt zurück zum Ort.
3. Sichtbarkeits-Menü des Orts nennt, wer veröffentlicht hat („Von dir veröffentlicht“ / „Veröffentlicht von @…“).

**Commit/Version:** e987fa0 · SW v494 · **Test:** „Bewertungen Freunde: Empfehlung aus der eigenen gemeinsamen Reise erscheint nicht als Freundes-Bewertung, Fotos antippbar, Veröffentlicher sichtbar“.

---

## 2026-11-01 · ÖPNV im Ebenen-Menü aus, Linien trotzdem auf der Karte (Stöbern, Bremen Hbf)

**Meldung:** Screenshot Stöbern-Modus, Bremen Hbf: Schalter „ÖPNV“ ist aus, RS4/RS30 und weitere Linien werden trotzdem gezeigt. Einschalten/Ausschalten ändert nichts.

**Ursache:** Schalter und Karte schauen auf verschiedene Listen. Außerhalb New Yorks zeichnet die Linienkarte (`lkApply`) jede Verkehrsart, die in den gespeicherten Einstellungen `DL` an ist (z. B. Regionalverkehr, Tram). Der ÖPNV-Schalter (`trSync`, Änderung in `$("lTr")`) zählt aber nur die Verkehrsarten, die gerade im Menü stehen (`trIds()` → `dModes()`), und die kommen aus den Overpass-/Stadtpaket-Daten des Ausschnitts. Sind die noch nicht geladen oder leer (die Linienkarte braucht sie nicht), ist die Liste leer: Der Schalter zeigt „aus“, und Ausschalten schaltet nichts aus, weil er nur Einträge der leeren Liste abhakt.

**Beleg:** Nachgestellt im Klicktest mit der Bremer Test-Linienkarte und leerer Overpass-Antwort: `DL = {tram:1, reg:1}`, `trIds() = []`, Schalter `checked=false`, Ebene `lk-de-ln` sichtbar mit 16 Linienstücken; nach Ein- und Ausschalten unverändert sichtbar.

**Lösung:** Der Schalter richtet sich nach dem, was die Karte zeichnet, nicht nur nach den Menüeinträgen (`index.html`):
- Anzeige (`trSync`): außerhalb New Yorks gilt ÖPNV als an, sobald irgendeine Verkehrsart in `DL` an ist (neue Hilfsfunktion `trDynOn()`), auch wenn das Menü sie noch nicht listet.
- Ausschalten: schaltet **alle** Verkehrsarten in `DL` aus (und Leihräder), merkt sich vorher die Auswahl.
- Einschalten bei noch leerem Menü: stellt die gemerkte Auswahl wieder her; nur ohne gemerkte Auswahl wird wie bisher nach dem Laden die erste Verkehrsart eingeschaltet.
Gilt für Stöbern und Reiseziele außerhalb New Yorks, für Linienkarte, Overpass- und Stadtpaket-Linien (alle hängen an `DL`). New York war nicht betroffen (dort steuern die Schalter die Ebenen direkt).

**Commit/Version:** be87845 · SW v495 · **Test:** „ÖPNV-Schalter zeigt und steuert, was die Karte zeigt – auch wenn das Menü die Verkehrsarten noch nicht listet (Stöbern, Linienkarte Bremen)“ – schlägt mit dem alten Stand fehl.

---

## 2026-11-01 · Berlin Gesundbrunnen/Humboldthain: Ring-Bündel S41/S42 zerfasert, Linien liegen doppelt übereinander

**Meldung:** Screenshot Humboldthain, westlich Gesundbrunnen. Wo S1/S2 nach Südwesten abzweigen, liegt das Ring-Bündel (S41/S42, Fernbahn) auf rund 80 m doppelt und leicht versetzt übereinander.

**Ursache 1 (Überlappung):** Jeder Strich wird am Knoten mit einer kurzen Fortsetzung über das Nachbarstück verlängert (`ext()` in `tools/linienkarte/graph.mjs`, gedacht: 10 m, damit die Ecke am Knoten rund ist). Die Schleife nahm aber immer den **ganzen nächsten Abschnitt** des Nachbarstücks, solange die bisherige Länge unter 10 m lag. Weil die Stücke vorher vereinfacht werden (Douglas-Peucker), sind die Abschnitte auf geraden Strecken oft 50–200 m lang. Die „10 m“ wurden so zu bis zu 200 m. Am Knoten Gesundbrunnen-West treffen das Stück mit 8 Strichen (Ring ohne S1/S2) und das mit 9 Strichen (mit S1/S2) zusammen; beide haben eine andere Bündelmitte. Jedes reichte 37 bzw. 50 m in das andere hinein → S41/S42 zweimal mit leicht unterschiedlichem Versatz übereinander.

**Ursache 2 (S1 quer übers Bündel):** Beim Prüfen der Stelle zeigte sich ein zweiter Fehler: S1 und S15 haben dieselbe Farbe und bilden im Stamm einen Strich. Am Knoten teilt sich der Strich – S15 fährt auf dem Ring weiter, S1 biegt ab. Den Platz am Anfang des Abzweigs nahm `endO()` vom **ersten** Nachbarstück mit derselben Farbe. Das war hier nicht der Stamm (Durchfahrt), sondern das Geschwisterstück (Ring weiter westlich), das am selben Knoten in dieselbe Richtung abgeht. Dessen Platz wurde wie bei einer Gegenrichtung gespiegelt (−3 → +3) → S1 setzte oben am Bündel an und lief schräg über alle Linien. Gleiches galt für die Wahl des Nachbarn beim Glätten und bei der Verlängerung.

**Beleg:** Berlin-Auszug, Bau mit Stand e10e506: Stück n=8 beginnt bei 13.38474,52.54841, Stück n=9 endet bei 13.38348,52.54832, gemeinsamer Knoten bei 13.38402,52.54816 – Überlappung ~85 m. Zählung aller Fortsetzungen im Berliner Bahnnetz: 792 länger als 10 m, davon 457 länger als 30 m, längste 199 m. Systematisch, nicht nur an dieser Stelle.

Zu Ursache 2: S1-Abzweig begann mit Platz +1,7 (oberer Rand), obwohl S1·S15 im Stamm bei −3 liegt.

**Lösung:**
1. `ext()` verlängert genau 10 m: der letzte Abschnitt wird bei 10 m geteilt statt ganz übernommen. Berlin danach: 0 Verlängerungen über 10 m (vorher 792).
2. Neue Hilfsfunktion `thru(i, head)`: Nachbarn am Knoten, Durchfahrt zuerst (Stück endet dort, wo das eigene beginnt, bzw. umgekehrt), Geschwister erst danach. `endO()`, `ext()` und die Nachbarwahl beim Glätten (`bestNb`) nutzen sie. S1 beginnt jetzt bei −1,25 und gleitet auf seinen Platz, unten am Bündel.
Geprüft im Berlin-Auszug: Bündel an der Stelle durchgehend, Knick-Zähler 0, Friedrichstraße/Hackescher Markt unverändert sauber.

**Commit/Version:** 941a295 (nur Linienkarten-Bau, App unverändert) · Linienkarte neu gebaut (GitHub Action „Linienkarte“) · **Test:** „Linienkarte-Bau: Striche reichen nur 10 m über den Knoten, Abzweig setzt auf seiner Seite des Bündels an (Gesundbrunnen S1/S15)“ – schlägt mit dem alten Stand fehl (Strich reichte 1,1 km über den Knoten). Ursache 2 hängt von der Reihenfolge der Nachbarn ab und ließ sich im kleinen Testnetz nicht erzwingen; der Test prüft aber, dass S1 am Abzweig höchstens einen Platz neben seiner Lage im Stamm ansetzt.

---

## 2026-11-01 · Dunkler Stil: Gebäude verdecken ÖPNV-Linien abschnittsweise

**Meldung:** „Die Strecken liegen teilweise unterhalb von Gebäuden oder Straßen und damit sind die Farben nicht durchgängig.“

**Ursache:** Die 3D-Gebäude-Ebene `b3d` wurde vor die erste Beschriftungsebene des Kartenstils gelegt. Der dunkle Stil hat keine frühe Beschriftung, die erste liegt erst nach den eigenen ÖPNV-Ebenen → `b3d` landete über den Linien.

**Lösung:** `apply3d` legt `b3d` vor die erste Beschriftung **oder** die erste eigene Ebene (andere Quelle als die Grundkarte), je nachdem, was zuerst kommt.

**Commit/Version:** 51a9520 · SW v492 · **Test:** „Ebenen-Reihenfolge“ erweitert (b3d unter sub/dtr/lk/rt-case, auch ohne frühe Beschriftung).

---

## 2026-11-01 · Linienkarte (Berlin u. a.): Stufen, Querstreifen, lose Enden, falsche Reihenfolge im Bündel

**Meldung:** Markierte Screenshots: S1 grüne Gabel, Hackescher Markt Querstreifen, U8 schräg im S-Bahn-Bündel. Hinweis Ferdinand: kein Einzelfall, systematisches Problem.

**Ursache:**
- Platzwechsel im Bündel sprangen an Knoten hart (Versatz je Stück fest) → Stufen.
- Stücke wurden einzeln geglättet, Enden trafen sich nicht an derselben Stelle → Versatzsprung zwischen Hauptstrecke und Abzweig.
- Winzige Stücke an Weichen und Fortsetzungen, die am Knoten umkehrten, wurden mit Versatz gezeichnet → Querstriche übers Bündel.
- Nicht eingerastete Parallelgleise, Bahnhofsebenen und Wendeschleifen blieben als lose Stummel/Inseln stehen.
- Reihenfolge im Bündel war fest (Linienliste), nicht nach Abzweigrichtung → unnötige Kreuzungen.
- U-Bahn lag in derselben Gruppe wie die Eisenbahn und rastete an parallelen S-Bahn-Gleisen ein (U8 Alexanderplatz).
- tippecanoe schnitt Linien an Kachelrändern ab; abgeschnittene Enden mit Versatz knickten quer.

**Lösung:** Platzwechsel als Rampe über 60 m, Ausgabe in Stücken ≤ 400 m / ≤ 0,2 Plätze; Glätten über Knoten, danach Knoten auf gemeinsame Stelle; keine eigenen Striche für Stücke < 20 m, keine Fortsetzung bei > 60° Knick; Stummel, Inseln, lose Doppel, kurze Schleifen entfernt; Reihenfolge aus der Geometrie (wer rechts abbiegt, liegt rechts); Seitenzweige mittig; U-Bahn eigene Gruppe; `--no-clipping`. Prüfung mit Knick-Zähler im Berlin-Auszug: 306 → 0.

**Commit/Version:** 001f338, e10e506 (Linienkarte neu gebaut 01.11. 15:45) · **Test:** „Linienkarte-Bau …“ und „Linienkarte-Bau: Reihenfolge im Bündel folgt den Abzweigen …“.

---

## 2026-11-01 · New York U-Bahn: Knicke und Stufen bei nebeneinanderliegenden Linien

**Meldung:** Screenshots NYC: Linien knicken an manchen Stellen, Zweige setzen versetzt an.

**Ursache:** Der Versatz nebeneinanderliegender Linien kam aus MapLibre `line-offset`. Das wird je Kachel berechnet: an Kachelrändern knickt die Linie, und bei jedem Platzwechsel springt der Versatz.

**Lösung:** Versatz in die Linienform selbst gerechnet (`subShare`, `subRamp` gleitet über ±40 m, `subForm` je Viertel-Zoom), kein `line-offset` mehr für die U-Bahn.

**Commit/Version:** 24adb8c · SW v491 · **Test:** NYC-Versatz-Test in `tests/smoke.mjs`.

---

## 2026-11-01 · Klicktests „Ziele“/„Neue Reise“ schlagen im Volllauf gelegentlich fehl

**Meldung:** GitHub Action „Klicktests“ rot bei Ziele-Tests, lokal einzeln grün.

**Ursache:** Unter paralleler Last kam die Anmelde-Rückmeldung erst nach Testbeginn; die Anmeldesperre legte sich dann nachträglich über die Seite. `noTripUser()` wartete – anders als `seed()` – nicht auf `acct.ready`.

**Lösung:** `noTripUser()` wartet wie `seed()` auf `acct.ready || acct.state==="unconf"`.

**Commit/Version:** 0cd3165 · **Test:** Volllauf danach grün (nur der bekannte wackelige Test „Tastatur im Chat“ offen).

---

## 2026-11-01 · Foto aus Mitteilungen schließen landet auf der Karte statt bei den Mitteilungen

**Meldung:** Mitteilungen → „Gefällt mir“ antippen → Foto öffnet sich → nach unten wischen (oder ×) → man landet auf der Karte (Ort-Pop-up über der Karte), nicht wieder bei den Mitteilungen.

**Ursache:** `ntOpen()` (Antippen einer Mitteilung, auch über die eingeblendete Meldung) schloss als Erstes die Mitteilungen-Seite (`closeNtPage()`) und öffnete Foto bzw. Ort-Pop-up dann über der Karte. Außerdem fehlte die Rücksprung-Markierung `jp.ret`: Ohne sie schließt Wischen/× nur das Foto und zeigt das Ort-Pop-up – erst dessen × führte weiter, und zwar zur Karte. Bei Listen (`ret:"list"`), Ortskarte (`"card"`) und Rückblick (`"recap"`) war das schon gelöst, die Mitteilungen waren der einzige Weg, der seine Seite vor dem Öffnen schloss. Gleiches galt für Follower-Anfragen und Einladungen aus den Mitteilungen (Fenster öffnete über der Karte).

**Lösung:** Allgemeine Regel umgesetzt: Wer Foto, Ort-Pop-up oder ein Fenster aus einer Seite heraus öffnet, legt es darüber und lässt die Seite offen. `ntOpen()` schließt die Mitteilungen nicht mehr (nur noch bei echtem Wechsel zur Karte: Mitreisende, Reise), und ein direkt geöffnetes Foto bekommt `jp.ret = "nt"`, damit Wischen nach unten und × ganz zurückführen. Gilt auch für die eingeblendete Meldung über anderen Seiten (Liste, Profil, Chats). Alle übrigen Aufrufe von `openJPop` geprüft: Liste, Ortskarte und Rückblick setzten den Rücksprung schon; die anderen Seiten-Wege („Auf Karte zeigen“ aus Chat, Suche, Liste, Ziele) sind bewusste Wechsel zur Karte.

**Commit/Version:** 56247be · SW v493 · **Test:** „Mitteilungen: Foto/Ort aus einer Mitteilung schließen (Wischen, ×) führt zurück zu den Mitteilungen“ (schlägt mit altem Stand fehl).

---

## 2026-11-06 · Gewähltes Titelbild der Reisenden fehlt bei Beobachtern

**Meldung (Ferdinand):** Ein von den Reisenden gewähltes Titelbild soll auch bei den Beobachtern angezeigt werden.

**Ursache:** `coverSet()` las für Beobachter ausschließlich die eigene Wahl auf dem Gerät (`rp-cover-<id>`) und ignorierte `t.cover` der Reise komplett. Ohne eigene Wahl sah der Beobachter deshalb immer das automatische Titelbild (neuestes Foto). Zweite Lücke dabei gefunden: `pubOf()` gab `t.cover` ungeprüft in den öffentlichen Teil – war das Titelbild ein privates Foto, stand dessen Kennung im für Beobachter lesbaren Dokument (das Bild selbst schützen die Regeln, die Kennung nicht).

**Lösung:** Neue Hilfsfunktion `coverOwn()`; `coverSet()` = eigene Wahl des Beobachters, sonst Titelbild der Reisenden. Im ⋯-Menü steht dann „Wie von den Reisenden gewählt“; „Automatisch“ in der Auswahl löscht nur die eigene Wahl und führt zurück zum Titelbild der Reisenden. `pubOf()` entfernt `cover`, wenn das Foto nicht im öffentlichen Teil vorkommt (privates Foto oder Foto eines privaten Orts) – Beobachter sehen dann das automatische Titelbild. Keine neuen Firestore-Regeln nötig.

**Commit/Version:** 54c6055 · SW v506 · **Test:** „Titelbild der Reisenden gilt auch für Beobachter, private Fotos bleiben verborgen“ (schlägt mit altem Stand fehl).

---

## 2026-12-05 · Absturz beim Hineinzoomen nach dem Umbau der Orte (Cafés, Lokale, Sehenswertes)

**Meldung (Ferdinand):** Nach v524 lässt sich die Karte kaum noch bedienen, beim Hineinzoomen stürzt die App auf dem iPhone ab.

**Ursache:** v524 (88e921e) zeichnete ab Zoom 16 für JEDEN Ort ein eigenes Bild (Symbol + Name als Leinwand, Bildname enthielt den Ortsnamen). MapLibre fordert Bilder für alle Orte der geladenen Kacheln an, nicht nur für die sichtbaren – in Manhattan Tausende. Gemessen mit echter Karte (GitHub Action, Bildschirmdichte 2): East Village 271 → 5.148 Kartenbilder (~222 MB), Midtown danach 6.864 Bilder (~302 MB). Auf dem iPhone (Dichte 3) gut doppelt so viel Speicher; dazu Tausende Leinwände im Hauptthread → Bedienung hängt, Safari beendet die Seite. Die Klicktests sahen das nicht, weil sie keine echte Vektorkarte haben.

**Lösung:** Nur noch ein Bild je Gruppe und Farbschema (höchstens 16, beim Anlegen gezeichnet), Namen als Kartentext mit den Glyphen der Grundkarte (`poiTxt()`, ab Zoom 16, optional). Gemessen: konstant 280 Bilder / ~2 MB bei Zoom 14–18. Design unverändert.

**Commit/Version:** 88e921e (v524, Fehler) · f3a7bfd (v525, zurückgenommen) · e937252 (v526, Korrektur) · **Test:** „Orte der Karte wie Apple Karten … nur wenige Bilder (iPhone-Speicher)“ prüft, dass der Bildname nicht vom Ortsnamen abhängt und höchstens 16 Bilder angelegt werden.

---

## 2026-12-07 · Aufgeklappter Tag im Planer: Stopps zerfallen (Griff, Symbol, Titel zentriert untereinander)

**Meldung (Ferdinand, Screenshot iPhone):** Im Planer („Californian Roadtrip“) stehen beim aufgeklappten Tag Griffpunkte, Kategorie-Symbol und Titel jedes Stopps mittig untereinander statt als Zeile.

**Ursache:** Die neuen Status-Knöpfe „Aktiv / Abgeschlossen“ in den Reise-Einstellungen (b35764a) nutzten dieselbe CSS-Klasse `pl-st` wie die Stopp-Zeilen im Planer. Ihre Regeln (`flex-direction:column; align-items:center; border:0; padding …`) stehen weiter hinten in `app.css` und überschrieben damit die Stopp-Zeilen. Der Test prüfte nur die Anzahl der Stopps, nicht die Anordnung.

**Lösung:** Status-Knöpfe heißen jetzt `pl-stb` (JS + CSS), `pl-st` gehört wieder nur den Stopp-Zeilen.

**Commit/Version:** SW v619 · **Test:** „Planer: eigene Seite als Zeitleiste …“ prüft jetzt, dass eine Stopp-Zeile waagrecht liegt (Titel rechts neben dem Symbol, gleiche Höhe).

---

## 2026-12-07 · Freundesgruppen verschwinden, sobald ein Fährweg berechnet wurde (gefunden beim Bau der Stories)

**Meldung:** Keine – beim Einbau der Story-Sichtbarkeit „Freundesgruppe“ aufgefallen.

**Ursache:** Zwei Programmteile nutzten dieselbe Variable `FG` in der gemeinsamen IIFE: die Freundesgruppen (05-export-offline.js, Liste) und der Fährwege-Graph (14-wege-orte.js, `FG = {n, nodes, adj}`). Beim Laden setzte 14 `FG = null`, und jede Fährweg-Suche überschrieb die Gruppenliste mit dem Graphen (umgekehrt baute die Fährsuche nach dem Laden der Gruppen den Graphen unnötig neu). Folge: Gruppen-Auswahl leer oder Fehler bei `FG.filter`.

**Lösung:** Fährwege-Graph heißt jetzt `FERRYG`; `FG` gehört nur den Freundesgruppen.

**Commit/Version:** siehe Stories-Commit (SW v695) · **Test:** „Stories: …“ nutzt die Gruppen-Auswahl; Freundesgruppen-Test unverändert grün.

---

## 2026-12-07 · Mitteilung „@… ist „Paris“ beigetreten“ öffnet eine ganz andere Reise

**Meldung (Ferdinand, Screenshot Mitteilungen):** Tippt man auf „@Hannah_zim ist „Paris“ beigetreten“ bzw. „… „Portugal“ beigetreten“, öffnet sich nicht diese Reise, sondern eine mit ihm geteilte Reise, in der er Beobachter ist.

**Ursache:** `ntOpen()` setzte für jede Mitteilung mit `trip` einfach `S.cur = it.trip`. Paris/Portugal sind aber **Ziele** (Einträge in `S.trips` mit `ziel:1`), keine Reisen – `ntMembers()` meldet Beitritte für alles in `META`, also auch für geteilte Ziele. Das folgende `renderAll()` ruft `ensureLive()`, das ein Ziel (oder eine archivierte Reise) als aktuelle Reise nicht zulässt und still auf die **Reise mit dem frühesten Startdatum** springt – bei Ferdinand die beobachtete Reise. Nachgestellt im Test (alter Code: „Ziel aus der Mitteilung wechselt still die Reise“). Gleiches galt für Kommentar-/Gefällt-mir-Mitteilungen zu Orten in einem Ziel und für archivierte Reisen.

**Lösung (v723):** `ntOpen()` prüft vor dem Wechsel die Art: Ziel → Mitteilungen schließen und das Ziel im Profil › Ziele öffnen (`openZiele`, wie „Ziel öffnen“ in der Suche); archivierte Reise → Hinweis „… liegt im Archiv“, kein Wechsel. Normale Reisen wie bisher (Beitritt → Reise mit Reiter Mitreisende). v726: × bzw. Tippen neben das Ziel führt zurück zu den Mitteilungen (Zurück-Regel, `zFromNt`/`zCloseUser`).

**Test:** „Mitteilungen: Beitritt öffnet genau die Reise bzw. das Ziel, nicht eine andere Reise“.

---

## 2026-12-07 · Geändertes Profilbild und neue Stories anderer erscheinen erst nach Neuladen

**Meldung (Ferdinand):** Ändert jemand sein Profilbild oder lädt eine Story hoch, sehen die anderen das erst nach Neuladen der App. Vergleichbare Stellen prüfen.

**Ursache:** Profile anderer wurden je Person genau einmal per `get()` geholt und in `CHPROF`/`FRNAMES`/`CREATOR` gemerkt (`chProf`, `nameOf` in frWatch, `aboProfiles`); ein zweites Laden verhinderte der Merker selbst. Das eigene Profil ebenfalls nur einmal (`frWatch`). Stories: `stLoad` holte `stidx` je Person per `get()` höchstens alle 2 Minuten und nur beim Zeichnen von Entdecken. Gleiches Muster bei Highlights auf fremden Profilen (`HLF` einmal je Sitzung) und den Entdecken-Feeds (`dcLoad`/`pubLoad`/`abpLoad`, `get()` mit 2-Minuten-Sperre).

**Lösung (v737):** Zuhörer (`onSnapshot`) statt `get()`, aber nur für Angezeigtes: `pfWatch` (08e-profil-live.js) je angezeigter Person, höchstens 200 gleichzeitig; Bild-Kreise aus `chAv` tragen `data-avu` und werden bei neuem Bild direkt ersetzt. Eigenes Profil live. Stories: Zuhörer je Person auf `stidx/{uid}`, neue Einträge einzeln nachgeladen. Highlights fremder Profile live, solange die Seite offen ist. Entdecken: Abfragen bleiben als Zuhörer offen (LQ); ist der Feed gescrollt, wird erst oben neu gezeichnet. Kosten: Start wie `get()`, danach nur echte Änderungen (günstiger als das bisherige Neuladen alle 2 Minuten). Abmelden beendet alle Zuhörer.

**Test:** „Live: geändertes Profilbild/Name anderer, neue Stories, Highlights und Entdecken-Beiträge …“ (Firestore-Ersatz mit echten Zuhörern).

---

## 2026-12-07 · Stories: „Zu Highlight“ ohne Wirkung, Tipp aufs Bild schließt die ganze Story, Foto ließ sich sichern

**Meldung (Ferdinand, iPhone):** „Zu Highlight“ ist nicht aktiv; bei offenem „Gesehen“ schließt ein Tipp aufs Bild die ganze Story statt nur den Bereich; in Stories darf es kein „Foto sichern/herunterladen“ geben.

**Ursache:** (1) „Zu Highlight“ öffnete das allgemeine Menü (#jpMenu, z-index 90) – es lag unsichtbar UNTER dem Story-Vollbild (#stV, z-index 9000); dasselbe galt für die Löschen-Rückfrage (#cfPop, 99). (2) Der Tipp-Handler der Story prüfte nicht, ob ein Bereich offen ist, und schaltete weiter (bei der letzten Story = schließen). (3) Das Foto war ein normales `<img>`: iOS bietet beim langen Drücken „Sichern/Teilen“ an.

**Lösung:** Highlight-Auswahl als Bereich in der Story selbst (Neues Highlight + vorhandene mit Haken), ⋯-Menü entfernt (Knöpfe unten genügen); Rückfrage bei offener Story über dem Vollbild (body.st-open #cfPop z-index 9100); Tipp bei offenem Bereich schließt nur den Bereich; Foto ohne Zeiger-Ereignisse, `-webkit-touch-callout:none`, Kontextmenü/Ziehen gesperrt (auch in der Highlight-Story #hlSt).

**Test:** „Stories: …“ prüft Tipp bei offenem Bereich, kein Sichern/⋯, Highlight-Auswahl + Hinzufügen + Neues Highlight, Rückfrage über der Story.

## 2026-12-08 · „Ankündigung konnte nicht gespeichert werden (Regeln noch nicht aktiv?)“ trotz veröffentlichter Regeln

**Meldung (Ferdinand, iPhone):** Beim Ankündigen einer Reise kommt der Fehler, obwohl Regelsatz (11) mit Teil (6) veröffentlicht ist.

**Ursache:** Die App schrieb die eigene Ankündigung und die Kopien für ALLE Empfänger in einem Sammel-Schreiben (batch). Die Regel für `planIn` prüft je Empfänger die Freundschaft (`follows` beider Richtungen, ggf. alte `friendReqs`, `subs`). Firestore erlaubt je Sammel-Schreiben höchstens 20 solcher Dokumentzugriffe insgesamt → ab etwa 9 Freunden scheitert das ganze Schreiben mit „permission-denied“. Im Emulator nachgestellt: 5 Freunde ok, ab 9 Fehler. Der Live-Test lief nur mit 1 Freund.

**Lösung:** Eigene Ankündigung zuerst allein, Kopien je Empfänger einzeln (je Schreiben ≤ 10 Zugriffe), Entfernen weiter gesammelt (braucht keine Zugriffe). Scheitern einzelne Empfänger (z. B. einseitige Freundschaft), meldet die App „erreicht N von M Personen“ statt alles abzubrechen. Emulator: 25 Freunde einzeln → 25 ok, einseitiger Kontakt korrekt abgelehnt; 10 Tipps im Sammel-Schreiben ok (gleiche planIn-Kopie zählt einmal).

**Test:** „Reise ankündigen mit vielen Freunden: Kopien einzeln geschrieben …“ (12 Freunde, kein planIn-Anlegen im Sammel-Schreiben).

## 2026-12-08 · Gesuchte/hinzugefügte Orte ließen sich in der Ort-Detailansicht umbenennen

**Meldung (Ferdinand):** Die App muss zwischen selbst gesetzten und gesuchten/hinzugefügten Orten unterscheiden; nur selbst gesetzte dürfen umbenannt werden.

**Ursache:** Das Namensfeld im Kopf der Ort-Detailansicht (`renderJPop`, `.jp-name`, Aktion `rename`) prüfte nur `isRO()` (Beobachter), nicht die Herkunft des Orts. Die Herkunft wird schon gespeichert: `own:1` bei markiertem Ort/eigenem Pin/eigenem Wunsch, `k:"photo"` Fotospot, `k:"spot"` Standort, `k:"slot"` Platzhalter. Orte aus Suche/Karte (OSM), Empfehlungen, Chat, Import haben nichts davon.

**Lösung:** `canRename(p)` (10-karte.js, neben `canMove`): nur bei `own`/photo/spot/slot, Besuchskopien (`of`) zählen wie ihr Ursprung. Sonst Name als Text; der Änderungs-Handler prüft dieselbe Regel. Bestehende Daten unverändert.

**Test:** „Umbenennen nur bei selbst gesetzten Orten …“.

## 2026-12-08 · „Spots gruppieren“ mit riesigen schwarzen Symbolen; Route/Gruppen noch als zentrierte Pop-ups

**Meldung (Ferdinand, IMG_3300–3302):** „Route zu …“, „Gruppen für …“ und „Spots gruppieren“ (aus der Ort-Detailansicht bzw. Ort-Menü „Am Tag gruppieren“/„Zu Gruppe hinzufügen“) sollen wie die anderen Menüs von unten erscheinen; in „Spots gruppieren“ überlagern bildschirmgroße Symbole die Namen.

**Ursache:** (1) Die Kategorie-Symbole in `.dg-list` sitzen in `.cic`, das nur eine Kastengröße hatte – das `<svg>` darin hatte keine eigene Größe und füllte die ganze Breite. (2) Alle Pop-ups in `#catPop`/`#zPop`/`#wishPop` mit `.pop-head` (rund 30) liefen noch über die alte Regel „zentriertes Glas-Pop-up“ (`.pop{align-items:center !important}`), nur „Tag wählen“ war schon umgestellt.

**Lösung:** Allgemein statt einzeln: Schicht am Ende von `src/app.css` – jedes `.pop > .pop-card` mit `.pop-head` ist ein Bereich von unten (unten bündig, helles Glas, Griff, × links, Titel mittig, Kopf klebt). Einfahren nur beim Öffnen (`FX.into` → `shIn`, srup mit UPV 840 px/s), Neuzeichnen ohne erneutes Einfahren. WEG-Eintrag (wegwischen schließt über das × des Kopfs), Tastatur wie bei anderen Bereichen von unten (`sh-kb`/`--shkb`). Sicherheitsnetz: SVGs ohne Größe in diesen Bereichen höchstens 28 px. Route: Verkehrsmittel als runde 52-px-Knöpfe (statt grüner Kacheln), Gruppen-Listen als Insel mit blauem Haken.

**Test:** „Pop-ups mit Kopf als Bereich von unten …“.

## 2026-12-08 · Stift im Gruppen-Menü öffnete ein Formular mitten in der Liste

**Meldung (Ferdinand, IMG_3306):** „Gruppe bearbeiten“ über den Stift soll wie die anderen Menüs von unten aufgehen, nicht in der Liste.

**Ursache:** `openGrpPop` ersetzte die Zeile der Gruppe durch ein Inline-Formular (`form.gedit`: Feld, OK, Löschen, Ort/Thema) – dadurch sprang die Liste, der OK-Knopf war unsichtbar (weiß auf hell).

**Lösung:** Eigener zweiter Bereich von unten `.ge-sh` über dem Gruppen-Menü (wie `#laySub` über dem Karten-Menü): Name, Art Ort/Thema, Anzahl/Fortschritt, „Sichern“, „Gruppe löschen“ (gedämpft rot, volle Breite, mit Rückgängig). Fährt beim Öffnen mit UPV ein (`shIn`), × / Wegwischen / Tipp daneben führen zurück ins Gruppen-Menü (`grpeditx`). Eingetippter Name bleibt beim Umschalten Ort/Thema erhalten.

**Test:** „Pop-ups mit Kopf als Bereich von unten …“ (Abschnitt Stift).

## 2026-12-08 · KI-Assistent noch als zentriertes, leicht durchsichtiges Pop-up

**Meldung (Ferdinand):** Die KI soll wie die anderen Bereiche von unten erscheinen.

**Ursache:** `#aiPop` (openAiChat, 13-kartenpunkte.js) hat keinen `.pop-head` und fiel deshalb nicht unter die allgemeine Regel v789; es galt weiter `.pop{align-items:center}` mit Glas-Karte.

**Lösung:** Eigene Regeln für `#aiPop` am Ende von app.css: unten bündig, fast Vollbild, fast deckendes helles Glas, Griff, × links; `shIn` beim Öffnen (UPV), WEG-Eintrag `#aiPop > .ai-chat`, Tastatur über den sh-kb-Weg (Fläche bleibt angedockt, Eingabe rückt um `--shkb` hoch).

**Test:** „KI-Assistent als Bereich von unten …“.

## 08.12.2026 · v816: Merge-Konfliktmarker in app.css gepusht

**Meldung:** selbst bemerkt nach dem Push (Thread „Gemerkt-Reiter übersichtlicher gestalten“).

**Ursache:** Befehlskette `git commit -am … && git merge … ; … git commit -am` – der Merge mit origin/main lief in einen Konflikt am Ende von `src/app.css` (beide Seiten hatten Regeln angehängt), das folgende `git commit -am` hat die Datei samt `<<<<<<<`/`>>>>>>>` als Merge-Commit übernommen; `bauen.mjs --pruefen` prüft nur index.html = Bau aus src/, nicht Konfliktmarker.

**Lösung:** Konfliktmarker entfernt (beide Regelblöcke behalten), index.html neu gebaut, SW v817. Künftig nach `git merge` den Rückgabewert prüfen und vor dem Commit `grep -n "^<<<<<<<" src/ -r` laufen lassen.

## 08.12.2026 – Datenmüll: Altbestand entfernen (v822)
- Ursache: Vor v818 ließ „Ort löschen“ Bewertung, Notiz und Fotoliste zurück (bei Ferdinand: New York, 3 Einträge zu 2 gelöschten Orten).
- Lösung: Konto › Daten › Datenmüll prüfen hat jetzt „Reste entfernen“ (mit Rückfrage). Gelöscht wird nur, was die Prüfung gezählt hat: verwaiste Einträge, Fotos, die nur an gelöschten Orten hingen, Unter-Sammlungen endgültig gelöschter eigener Reisen. Freigabe Ferdinand per Karte 08.12. 11:10.

## 08.12.2026 – Standort mit Freunden: Freund sieht mich erst nach Neuladen (v841, Live-Test mit zwei Konten)
- Ursache: Beim Einschalten startete die App das Lesen des eigenen Briefkastens (fl/{ich}/von) und das erste Schreiben sofort, noch bevor der Server die Einstellung flcfg.on hatte. Die Regeln (16) prüfen genau dieses Feld → „keine Berechtigung“, der Listener blieb danach aus; das erste Schreiben ging verloren, galt aber als gesendet.
- Lösung (v842): Lesen/Schreiben erst nach bestätigtem Speichern (Promise von set), lokale Zwischenstände (hasPendingWrites) lösen nichts aus; Listener versucht es bei Fehler bis zu 5-mal erneut; fehlgeschlagenes Schreiben wird beim nächsten Takt wiederholt. Live erneut mit zwei Testkonten geprüft.

## 08.12.2026 – Kartenknöpfe rechts liegen hinter der Ortskarte (IMG_3326)
- Ursache: k2Place (20-karte-aufbau.js) setzt die Kartenknöpfe (#ctrl) nur über den Tagesplan-Bereich (sheetVisible). Ist die Ortskarte offen, tritt der Bereich zurück (unsichtbar) – war er klein, lagen die Knöpfe tief und damit hinter der Ortskarte (z 19 über z 15); bei der neuen kleinen Stufe und beim Ziehen bewegten sie sich gar nicht.
- Lösung (v846): k2Place rechnet mit der Oberkante der Ortskarte (cardTopPx, Endlage) → Knöpfe 10 px über der Karte, groß wie klein; beim Öffnen/Schließen/Einrasten gleiten sie mit, beim Wegwischen folgen sie dem Finger (ctrlFollow in 15c-wegwischen.js); Schließen der Ortskarte setzt sie zurück. Test „Kartenknöpfe rechts sitzen immer über der Ortskarte …“.

## 08.12.2026 – Ort-Detailansicht endet nicht über der Leiste unten, Kapsel liegt über dem Kommentarfeld (IMG_3327)
- Ursache: #jPop.jpsh ist ein Raster (place-items:end) mit automatischer Zeile. Bei langem Inhalt (Fotos + Notiz + Kommentarfeld bei geteilten Reisen) maß der Browser die Zeile nach dem Inhalt (max-height in Prozent zählt beim Bemessen der Zeile nicht) → Zeile höher als der Bildschirm, die Hülle rutschte um den Abstand nach unten und das Kommentarfeld lag unter der Kapsel. Ohne Kommentarfeld (kürzer) passte es, daher in den Tests unbemerkt. Kartenknöpfe rechneten die Detailansicht nicht ein.
- Lösung (v848): body.k2e #jPop.jpsh{grid-template-rows:minmax(0,1fr)} → Hülle endet über der Kapsel wie die Ortskarte. k2Place setzt die Kartenknöpfe über die Detailansicht bzw. blendet sie ohne Platz aus; renderJPop/closeJPop rufen placeFloating. Test „Navigationsleiste unten: Ort-Detailansicht mit Kommentarfeld …“.

## 08.12.2026 – Globus sitzt zu tief, oben viel leerer Raum (IMG_3329)
- Ursache: Der Globus liegt immer in der Bildschirmmitte. Mit der Leiste oben passte das (oben Leiste, unten Planungsleiste). Seit die Leiste unten liegt, ist oben nur die Statusleiste, unten aber Kapsel und Planungsleiste. Die freie Fläche liegt also höher als die Bildschirmmitte, und der Globus rutschte nach unten.
- Lösung (v853): globePad (10-karte.js) setzt beim Rauszoomen ein Kamera-Padding. Die Kartenmitte liegt dann mittig zwischen Statusleiste und Oberkante der Planungsleiste (bzw. des Tagesplan-Bereichs), gleitend von Zoom 4 bis 7 (darüber kein Versatz). k2Place ruft es nach Änderungen am Bereich. Test „Globus mittig zwischen Statusleiste und unteren Bedienelementen …“.

## 08.12.2026 – Bereich der Statusleiste am iPhone ist eine leere beige Fläche, Karte endet darunter (IMG_3334)
- Ursache: `apple-mobile-web-app-status-bar-style` stand auf `default`. Damit zeichnet iOS die App vom Home-Bildschirm erst unterhalb der Statusleiste und füllt die Statusleiste selbst mit einer festen Fläche. Die Karte (#map, inset 0) konnte dort nie erscheinen.
- Lösung (v856, Entwurf C „Glas-Unschärfe“): `black-translucent` → Seite reicht bis ganz oben. #sbMap in der Karte macht sie zur Statusleiste hin weich unscharf und leicht getönt (hell/dunkel), #sbBar hält gescrollte Seiteninhalte unter der Uhrzeit unscharf. Beide sind ohne Statusleiste über der Seite 0 px hoch. iOS liest die Einstellung nur beim Hinzufügen zum Home-Bildschirm → App einmal neu hinzufügen. Test „Statusleiste: …“ (2 Tests).

## 08.12.2026 – Nach v856: unten leerer Balken, Leiste zu hoch, Tagesplan-Bereich abgeschnitten; Unschärfe oben beginnt zu früh (IMG_3339)
- Ursache unten: iOS-Fehler (WebKit 301108/301994, iOS 26/27). Reicht die App vom Home-Bildschirm unter die Statusleiste (black-translucent), gibt iOS der Seite eine Fläche, die um die Höhe der Statusleiste zu kurz ist (Bildschirm 874, Seite 812 → 62 px). Die Seite beginnt jetzt ganz oben, endet aber 62 px zu früh – auch fest positionierte Elemente (Karte, Leiste, Bereiche). Den Rest füllt iOS mit der Hintergrundfarbe der Seite. Im Test-Chromium tritt das nicht auf, daher vor dem Push nicht sichtbar.
- Ursache oben: Schleier war 1,9 × Statusleiste hoch (118 px am iPhone 17), die Unschärfe griff sichtbar in die Karte.
- Lösung (v859): html in der installierten App mindestens bildschirmhoch (`min-height:min(100lvh,calc(100% + env(safe-area-inset-top)))`) – ist das Dokument so hoch wie der Bildschirm, gibt iOS die ganze Fläche frei (bekannte Abhilfe, u. a. frappe-ui #1284). Schleier auf 1,35 × Statusleiste gekürzt, starke Unschärfe nur noch hinter Uhrzeit und Symbolen. Test „Statusleiste: App vom Home-Bildschirm füllt den Bildschirm bis unten …“. Am iPhone zu bestätigen.

## 08.12.2026 – Karte rausgezoomt: weiße Kreise, gestrichelte Umrisse, „East Village?“ und schwarze Zahlen übereinander (IMG_3330)
- Ursache: clPlan (17c-gruppen.js) bündelte in drei getrennten Durchläufen (Ortsgruppen-Kapseln, Vorschlags-Kapseln, nahe Punkte je Art). Kapseln prüften nicht, ob dort schon eine andere liegt; Namen hatten keine Kollisionsprüfung. Der Fotostapel (clStack) zeichnete je Ort ohne Foto einen weißen Kreis (bis 5 je Bündel, bis 140 px breit). Automatische Gruppen-Vorschläge (grpSugs, „Name?“) standen wie echte Inhalte auf der Karte. Die schwarze Zahl war die Anzahl der Orte, sah aber wie eine Tagesnummer aus. Alternativen, Hotel und Foto-Punkte wurden nie gebündelt. Zwischen „weit weg“ (Zoom < 9) und „nah“ (ab ca. 14) gab es nur eine Stufe.
- Lösung (v861, Entwurf B „Sammelkreise wie Apple Karten“, von Ferdinand gewählt): EINE Bündelung für Stopps, Gemerktes, Alternativen, Hotels und Foto-Punkte – zusammenfassen, bis sich nichts mehr berührt. Sammelkreis = weißer Kreis, Ring in Anteilen (Tagesfarben, sonst grau), Anzahl in der Mitte; hat ein Ort ein eigenes Foto, steht es in der Mitte und die Anzahl als graues Abzeichen. Stufen nach Maßstab (clStage): Stadt = alles gebündelt, Stadtteile = gewählter Tag/Hotel/Alternativen einzeln und Kreise weichen aus, nah = alles einzeln. Vorschläge nur noch im Gruppen-Menü; Fotostapel und Gruppen-Kapseln entfallen. Test „Rauszoomen: Sammelkreise wie Apple Karten …“ (prüft auch „nichts überlappt“).

## 08.12.2026 – Karte hängt nach Antippen eines Sammelkreises (Meldung Ferdinand 18:18, nach v861)
- Ursache: Die Sammelkreise (v861) wurden wie die alten Fotostapel als SVG in #ov gezeichnet – bei JEDEM Bild beim Verschieben neu aufgebaut, je Kreis mit Schatten-Filter (drop-shadow) und eingebettetem Foto (Daten-URL, wird jedes Mal neu dekodiert); außerdem wurde bei jedem Bild neu gebündelt. Weil die neuen Kreise viel mehr Orte fassen, zoomt ein Tipp nur noch bis zur mittleren Stufe – dort stehen die meisten Kreise (im Messlauf 27 Kreise, 142 KB SVG je Bild), genau dort hing die Karte. Im Test-Browser nicht als Hänger nachstellbar (Software-Grafik überdeckt den Unterschied), gemessen wurde der Aufwand je Bild.
- Lösung (v862): Sammelkreise sind Kartenbilder auf der Grafikkarte (mkiClu, Ebene mk – wie alle Punkte seit v455), in #ov steht davon nichts mehr. Das Bündel-Ergebnis wird wiederverwendet, solange sich nur der Ausschnitt verschiebt (CLC; neu nur bei Zoom/Drehung/Datenänderung). Alte Kreis-Bilder werden freigegeben (clImTrim). Linien-Plaketten und Ein-/Ausstiegspunkte werden nicht auf einen Sammelkreis gezeichnet (clHit). Test „Rauszoomen: Sammelkreise …“ prüft: Kreise als Kartenbild, nichts in #ov, kein Neu-Bündeln beim Verschieben.
- Nachtrag: Der von Ferdinand gemeldete Hänger kam NICHT von den Sammelkreisen (siehe nächster Eintrag). Die Umstellung auf Kartenbilder bleibt als Entlastung bestehen, war aber nicht die Ursache.

## 08.12.2026 – Tipp auf den Reise-Kreis zoomt nicht hinein, danach lässt sich die Karte kaum bewegen (Ferdinand 18:38)
- Ursache: globePad (10-karte.js, v853 „Globus mittig“) setzt den Kamera-Versatz mit map.setPadding. Das ist intern ein jumpTo und bricht jede laufende Kamerafahrt und jede Fingergeste ab. Zwischen Zoom 4 und 7 ändert sich der Versatz gleitend, also bei JEDEM Bild: Die Fahrt nach dem Tipp auf den Reise-Kreis (flyTo/fitBounds) wurde im ersten Bild abgebrochen, und jedes Zoomen/Ziehen mit Schwung in diesem Bereich ebenso. Nachgestellt im Test: easeTo von Zoom 5 auf 6,5 blieb bei 5,02 stehen. Zuerst falsch den Sammelkreisen (v861) zugeschrieben, weil die Meldung „gruppierte Kachel“ lautete und der Ablauf nicht genau nachgestellt wurde – Lehre: erst den gemeldeten Ablauf Schritt für Schritt nachstellen, dann Ursache benennen.
- Lösung (v864): globePad setzt den Versatz nur, wenn die Karte ruht; während einer Bewegung wird er nach deren Ende nachgeholt (kurze weiche Fahrt, 220 ms). Verglichen wird mit dem tatsächlichen Versatz der Karte, damit sich ein abgebrochener Stand selbst heilt. Test „Globus-Versatz bricht keine Kamerafahrt und keine Geste ab …“. REGEL: nie map.setPadding/jumpTo aus einem move-/zoom-Ereignis heraus.

## 08.12.2026 – Volllauf rot nach den Sammelkreisen: „Alle Tage anzeigen“ und „Alle Orte der Reise“ (Lauf 48121508550)
- Ursache: Kein Fehler in der App. Beide Tests prüften rausgezoomt einzelne Punkte (Tagesfarbe im Bildnamen der Stopps, Foto-Punkte p4/p5 in PHMK). Seit v861 gehen sich berührende Punkte in einem Sammelkreis auf; dessen Bildname trug die Farbe ungewandelt (nicht mkCol), und gebündelte Foto-Punkte stehen in CLMK statt PHMK. Vor dem Push waren nur die Tests mit passendem Stichwort gelaufen, der lokale Volllauf brach ab.
- Lösung (v865): Bildname des Sammelkreises nutzt mkCol (einheitlich mit allen Punkten); Test „Karte mit gewähltem Tag …“ akzeptiert Foto-Punkt ODER Sammelkreis. Lehre: nach Änderungen an der Kartendarstellung auch die Tests mit „Karte“/„Tag wählen“ im Namen vor dem Push laufen lassen.

## 08.12.2026 – Profil: Name und Profilbild oben unscharf (IMG_3345)
- Ursache: #sbBar (v856) legte über ALLE Seiten eine Unschärfe in Höhe der Statusleiste, gedacht für gescrollte Inhalte unter der Uhrzeit. Am iPhone reicht die sichtbare Unschärfe aber tiefer als die Statusleiste (Name bei ca. 75–95 pt unscharf, Statusleiste 62 pt): iOS 26/27 legt bei Apps unter der Statusleiste selbst einen weichen Rand darüber (WebKit 301994, Kommentar 20), beides addierte sich. Im Test-Chromium nicht sichtbar.
- Lösung (v867): #sbBar entfernt. Unschärfe gibt es nur noch in der Karte (#sbMap, unter allen Seiten). Test „Statusleiste: Karte reicht bis oben …“ prüft, dass über dem Profil oben nichts mit Unschärfe liegt. Bleibt am iPhone ein Rest, stammt er von iOS selbst → dann Seiteninhalt etwas tiefer beginnen lassen.
- Nachtrag (v874): v867 half nicht, Name und Profilbild blieben unscharf. Suche über ALLE Ebenen (auch solche ohne Tipp-Annahme, die elementsFromPoint nicht findet): im oberen Bereich gibt es außer der Seite selbst nur die drei Unschärfe-Lagen von #sbMap – sie liegen UNTER der Seite (z 3 gegen z 21), reichen aber genau so tief wie die unscharfe Stelle (84 pt). Die Seiten sind selbst Glas (backdrop-filter); iOS-WebKit lässt die darunterliegende, maskierte Unschärfe offenbar auf den Seiteninhalt durchschlagen (im Chromium nicht). Lösung: #sbMap wird abgeschaltet (display:none), sobald oben nicht mehr die Karte zu sehen ist – Seite offen (body.profopen), hoher Tagesplan-Bereich (body.sheetfull) oder irgendetwas anderes an dieser Stelle (sbSync in 22-leiste-unten.js prüft den Punkt in der Statusleiste). Test erweitert.
- Nachtrag 2, eigentliche Ursache: Die Unschärfe kommt nicht aus der App. Seit iOS 26 (Liquid Glass) legt iOS bei Web-Apps, die mit `black-translucent` unter die Statusleiste reichen, einen eigenen Randeffekt („scroll pocket“) über den oberen Rand: progressive Unschärfe ca. 105 pt tief, auch über festen Knöpfen. Web-Apps können ihn nicht abschalten (Belege: github.com/rexdotsh/ios-pwa-top-blur, WebKit 301994 Kommentare 17–20, WebKit 317153). v867/v874 (App-Ebenen abschalten) waren daher ein Irrweg, bleiben aber unschädlich.
- Entscheidung Ferdinand 08.12. 20:24: Unschärfe wird akzeptiert, `black-translucent` bleibt. In der echten iPhone-App (Capacitor, native/) ist der Effekt abschaltbar: `webView.scrollView.topEdgeEffect.isHidden = true` (UIKit ab iOS 26) – beim App-Bau setzen und am Gerät prüfen.

## 08.12.2026 – Home-Bildschirm-App: nach App-Wechsel ist der offene Chat nach unten verschoben, Eingabe zu tief (IMG_3353)
- Meldung: Chat offen, App ins Multitasking, wieder öffnen → Chat nach unten verschoben (Kopf über den ersten Blasen, Eingabe auf dem Home-Balken). Tippen ins Eingabefeld korrigiert es. Nur in der installierten App.
- Ursache (aus den Maßen im Bildschirmfoto + Recherche): iOS 26/27 legt die Home-Bildschirm-App beim Fortsetzen teils so an, als fehle `viewport-fit=cover`: Die Webansicht beginnt erst unter der Statusleiste (62 pt tiefer) und alle Sicherheitsränder melden 0 – oben und unten. Kopf steht daher 62 pt tiefer, die Eingabe hat unten nur 8 px statt 34 + 8 px Abstand und liegt auf dem Home-Balken (Eingabe-Unterkante im Bild 865 statt 832 pt). Gleiches Zustandspaar ist bei anderen Web-Apps belegt (u. a. EnsoCode PR 110: „removing viewport-fit=cover moves the WebView below the status bar, env(safe-area-inset-bottom) becomes 0“; WebKit 301108/301994). Der Tastatur-Fokus lässt iOS die Seite neu anlegen, daher hilft das Antippen. Nicht der Chat-Code: Chat-Tastaturlogik ist ohne Fokus aus; tritt allgemein auf, fällt im Chat (Eingabe unten) nur am stärksten auf.
- Lösung (v886): `saCheck` (01-grund.js) merkt in der installierten App die richtigen Ränder (localStorage `rp-sa`). Melden sie nach pageshow/visibilitychange/resize/focusout plötzlich beide 0 (Hochformat, keine Tastatur), wird die Viewport-Angabe kurz ohne und wieder mit `viewport-fit=cover` gesetzt (bis 2×), damit iOS die Seite neu anlegt. Bleibt der Zustand, ersetzt `--sabfix` den unteren Rand aus dem gemerkten Wert: alle 74 Stellen in app.css (und JS-Messungen) nutzen jetzt `var(--sab)` = max(env(safe-area-inset-bottom), --sabfix). Test „Chat nach App-Wechsel: verliert iOS beim Fortsetzen …“. Am iPhone zu bestätigen (iOS-Zustand im Test-Chromium nicht nachstellbar).

## 08.12.2026 – Kartenansicht: leere Zeile oben in Gemerkt und Plan, Suche blendet Tageslinie und Kartenknöpfe aus (IMG_3374–3376)
- Meldung: Umschalten Suche · Gemerkt · Plan: Bei Gemerkt und Plan steht neben dem × eine leere Zeile. Nur bei Suche verschwinden Tageslinie links und Kartenknöpfe rechts.
- Ursache: Gemerkt und Plan sind der alte Tagesplan-Bereich (#sheet). Dessen Kopfzeile (#grab mit #k2h, 48 px) blieb stehen, nachdem Reise/Tag in die Kopfleiste oben gewandert sind (v871) – übrig war nur das ×. Die Suche ist ein eigener Bereich (#srchPop): body.srch-open blendete die Tageslinie aus, und k2Place rechnete die Kartenknöpfe nur über dem Blatt, nicht über der Suche (sie lagen dahinter).
- Lösung (v899, Entwurf A „Inhalt rückt neben das ×“, Wahl Ferdinand 23:07): Griff-Zeile nur noch 18 px; die erste Zeile des Inhalts steht neben dem × (Gemerkt: Suchfeld · + · ×, Plan/Tagebuch: Stopps · km / erledigt), bleibt beim Scrollen oben (sticky, Glas über .hd-scr an #body). Suche: Tageslinie bleibt sichtbar (außer ganz hoch), Kartenknöpfe folgen der Oberkante der Suche (kvCtrlSync, k2Place). Test „Kartenansicht V1: Kopf von Gemerkt und Plan ohne leere Zeile …“.

## 08.12.2026 – Kartenansicht: Karte springt beim Umschalten Suche ⇄ Gemerkt/Plan, Suche nicht hochziehbar (Ferdinand 23:37)
- Ursache: Rausgezoomt (Globus) verschiebt globePad die Kartenmitte nach dem freien Platz über dem Bereich. Die Suche (#srchPop) zählte dabei nicht – beim Wechsel war das Blatt eingeklappt, also rechnete globePad mit „kein Bereich“ und die Karte sprang. Gemerkt ⇄ Plan ist dasselbe Blatt, deshalb dort kein Sprung. Ziehen: Die Suche stand in WEG nur als „nach unten wegwischen“, ohne zweite Stufe.
- Lösung (v901): globePad nimmt die Oberkante der Suche (kvSrchTop), kvCtrlSync ruft globePad bei offener Suche nach. Suche in WEG mit zwei Stufen (mini = halbhoch, setMini schaltet kv-hi): hochziehen = hohe Stufe unter der Auswahl, runter = halbhoch, von halbhoch runter = schließen. Test „Kartenansicht V1: Umschalten Suche ⇄ Gemerkt/Plan bewegt die Karte nicht …“.
- Nebenbei: Stöbern/Ziel-Kopf hatte nach v899 zwei × übereinander → inneres × ausgeblendet, Kopf steht neben dem × des Bereichs.

## 09.12.2026 – Kartenansicht: Kopf von Gemerkt/Plan sieht anders aus als die Suche, Suche sitzt am iPhone etwas höher (IMG_3378/3379)
- Ursache: Gemerkt/Plan nutzen das alte Blatt (#sheet) mit eigener Glasfläche (--glass-hi), eckigerem Feld (40 px, Ecken 10) und kleinerem grauen × (40 px, Glyphe); die Suche hat das Design „Ruhig · Glas“ (Feld 46 px rund, × 46 px mit Symbol, Fläche --pg-sheet). Höhe: Suche rechnete mit 50dvh/100dvh, das Blatt mit innerHeight – auf dem iPhone (Home-Bildschirm-App) weichen beide ab.
- Lösung (v902, Ferdinand 01:13 „Ja, so bauen“, Bild bereich-kopf/an-suche-angleichen/): Blatt in der Kartenansicht mit Fläche/Feld/+/× der Suche, × an derselben Stelle (SHX-Symbol), Suche rechnet mit --kvh = innerHeight. Dazu Übergang wie Apple Karten: Karte bleibt beim Hochziehen stehen (globePad: halbhoch, solange ein Bereich offen ist), Suche gleitet halbhoch ⇄ hoch mit Einheitsgeschwindigkeit, Tageslinie/Kartenknöpfe blenden weich aus.

## 09.12.2026 – Chat ruckelt beim Öffnen und Schließen der Tastatur (Ferdinand 12:21/12:22)
- Meldung: Scrollen im Chat ist mit offener und geschlossener Tastatur flüssig, aber beim Antippen der Eingabe (Tastatur geht auf) und beim Schließen ruckelt der Chat beim Mitgleiten.
- Ursache: chSetH änderte die Höhe des Chat-Inhalts (--chh) in jedem Bild per requestAnimationFrame (300 bzw. 260 ms ≈ 11 Höhenänderungen) und setzte dabei jedes Mal scrollTop. Jede Änderung baut den ganzen Verlauf (60+ Blasen, Unschärfe-Kopf, Maske) neu auf (Layout + Malen auf dem Hauptthread); auf dem iPhone läuft das hinter der Tastatur-Animation her (die iOS selbst flüssig auf eigenem Thread fährt). Messung im Test: 11 Höhenänderungen je Öffnen.
- Lösung (Regel „Tastatur flüssig“, web.dev „nur transform/opacity animieren“, Margelo „Keyboard handling“: übersetzen statt Größe ändern, gleiche Kurve/Dauer wie die Tastatur): Endlage einmal sofort setzen (Höhe, Verlauf ans Ende), Eingabe und Verlauf per transform von der alten sichtbaren Lage gleiten lassen (FLIP), Kurve --kbease, Öffnen 300 ms, Schließen 250 ms. Beim Öffnen wird der Verlauf oben kurz verlängert (margin-top), damit oben keine Lücke entsteht. Die Emoji-Tastatur (chShift) läuft über dieselbe Funktion. Test „Tastatur im Chat flüssig: …“ (Höhe nur einmal gesetzt, letzte Nachricht bleibt in jedem Bild am selben Abstand zur Eingabe).
- Nachtrag 12:36: Gleichlauf – Chat lief der Tastatur auf beiden Wegen voraus (300/250 ms). Tastatur fährt ≈ 0,5 s (Apple-Entwicklerforum 48088: Tastaturkurve mit doppelter Dauer) → v933 beide Wege 500 ms.
- Nachtrag 12:37 (IMG_3388, ?kbdiag): Wechsel Tastatur → Emoji zittert, zurück nicht. Protokoll: vH 384 → 324, danach 250 ms lang wscroll/vscroll mit vT 14/23/6/16/5/7/0. Ursache: Das Feld gleitet per transform erst nach oben, liegt also im ersten Moment sichtbar unter der höheren Emoji-Tastatur; iOS schiebt deshalb die ganze Seite selbst hoch (offsetTop), und das Gegenrechnen --cht kämpft dagegen. Zurück (Tastatur kleiner) verdeckt nichts → kein Problem. Lösung v934: Wird die Tastatur bei offener Eingabe höher, steht der Chat sofort an der Endlage (kein Gleiten); kleiner werden gleitet weiter. Test im Chat-Tastatur-Test (4c).
- Nachtrag 12:53 (IMG_3389, v934): Zittern bleibt, obwohl das Feld jetzt sofort über der Emoji-Tastatur steht (f276–316 bei vH 324). iOS verschiebt die Seite trotzdem (vT 11/19/14/23/4/4/0, innerHeight sinkt gleich mit). Offizieller Stand: Safari hat kein interactive-widget=resizes-content (nur im WebKit-Quellcode, Bramus 11.09.2026) und keine VirtualKeyboard-API; Standard ist visualViewport (Tastatur verkleinert nur den sichtbaren Bereich, iOS darf ihn verschieben). Ursache des Schaukelns: Die App führt jeden Zwischenwert per transform nach (--cht/--chtop), damit wandert das Feld sichtbar, iOS rechnet neu, usw. Lösung v935: Während ein Höhenwechsel bei offener Tastatur läuft (500 ms), folgt der Chat offsetTop nicht, danach einmal. ?kbdiag zeigt jetzt zusätzlich c = gesetzte Gegenverschiebung. Test 4d.
- Nachtrag 13:29 (IMG_3390, v936): Kein „chscr“ und c0 → weder die Chat-Fläche noch die Gegenverschiebung sind es. Aber zwischendurch sY 4–5: iOS scrollt beim Wechsel die ganze SEITE ein Stück, um das Feld freizuräumen, und der Seiten-Wächter in 09-profil.js („App-Seite scrollt nie“) setzt jedes Mal sofort auf 0 zurück. iOS setzt neu an → vT/innerHeight schaukeln 11/16/5/11/8/14/4/5/0 (wscroll-Zeilen zeigen sY0, weil der Wächter vor dem Protokoll läuft). Lösung v938: Während eines Höhenwechsels bei offener Tastatur (650 ms, KBFREE) setzt der Wächter nicht zurück; danach holt chKbSettle die Seite einmal zurück und lässt den Chat dabei weich nachgleiten. ?kbdiag zeigt W (Rücksetzer Anzahl/Wert) und F (Pause aktiv).

## 09.12.2026 – Rauswischen aus dem Chat: Chat-Übersicht erscheint doppelt (Ferdinand 13:31, IMG_3391)
- Meldung: Beim Wischen aus einem Chat zurück steht links eine um ~30 % verschobene Übersicht, daneben eine zweite als Karte mit runden Ecken, darüber der Chat.
- Ursache: Zwei Gesten gleichzeitig. Das Öffnen eines Chats legt einen Verlaufseintrag an (history.pushState, damit Safaris Zurück zur Übersicht führt). Dadurch bietet iOS am linken Rand seine eigene Zurück-Geste an: iOS schiebt sein Bild der vorigen Seite (Übersicht, um ~30 % versetzt) und die aktuelle Seite als Karte mit runden Ecken, während die App gleichzeitig ihr eigenes Chat-Rauswischen (Unterlage = Übersicht) ausführt. Das Chat-Wischen (08-chat.js) fing den Rand nicht ab; das Zurückwischen der Vollbildseiten (21-zurueckwischen.js) tat es nur im Safari-Browser, nicht in der Home-Bildschirm-App.
- Lösung (v938): Am linken Rand (< 24 px, außer auf Knöpfen) touchstart per preventDefault abfangen (iOS 13.4+ blockiert damit die Navigationsgeste, pqina.nl „Blocking Navigation Gestures On iOS Safari“) – im Chat und auf allen Vollbildseiten, auch in der Home-Bildschirm-App. Regel in docs/BEWEGUNG.md Block 3 Nr. 10. Test „Regel BEWEGUNG.md Block 3 Nr. 10 …“.
- Nachtrag 13:36 (v938): Kein Zittern mehr, aber das Feld „weicht kurz aus und geht dann wieder zurück“ (Ferdinand). Ursache: iOS hat die Seite beim Wechsel hochgescrollt und die App hat das Feld zusätzlich selbst hochgesetzt, danach holte chKbSettle die Seite zurück → Feld erst zu hoch, dann runter. Lösung: Bei höherer Tastatur bewegt nur iOS (die App fasst Layout/Gegenrechnen/Seiten-Scroll nicht an), bis 130–160 ms Ruhe herrscht (höchstens 1,1 s); dann chKbAdopt: Seite auf 0 und Layout auf die neue Höhe im selben Bild, per FLIP ausgeglichen, so dass das Feld stehen bleibt (nur Abweichungen gleiten weich). Test 4c/4d (Feld geht nie nach unten, endet über der Tastatur).
- Nachtrag 17:18/17:36 (IMG_3394, v953): Feld geht beim Emoji-Wechsel hoch, wartet, geht wieder runter. Protokoll: iOS scrollt die Seite selbst sY 32→46 (glatt, ~120 ms), Feld landet bei f…284 (≈ 40 pt über der Tastaturkante 324); danach rückte die App es auf 316 (8 pt Abstand) zurück. iOS scrollt also weiter als nötig. Lösung v955: Die App gleitet das Feld selbst (0,5 s wie beim Öffnen) und hebt das iOS-Scrollen live auf (Chat-Inhalt um visualViewport.offsetTop zurück, --cht/--chtop), ohne den Seiten-Scroll zurückzusetzen (KBFREE). Bei Ruhe im selben Bild Seite auf 0 und Ausgleich weg (chKbAdopt). Neu: „/kbdiag“ im Chat senden schaltet das Protokoll auch in der Home-Bildschirm-App ein/aus. Test 4c/4d.
- Nachtrag 17:43 (v955 „ruckelt und zuckt wieder“): Ursache gefunden: Der allgemeine Tastatur-Abgleich upd() in 09-profil.js lief auch für das Chat-Feld. Sein Zeitgeber (680 ms nach dem Höhenwechsel) setzte KBFREE auf 0 und die Seite per kbSettle zurück – mitten im Ausgleich des Chats (--cht noch auf dem alten Wert) → Zucken. Lösung v957: upd greift bei Feldern im Chat (#chView) nicht ein; der Chat regelt den Emoji-Wechsel allein.
- Nachtrag ~18:00 (IMG_3395, v957 „Zucken unverändert“): Ursache: iOS (WebKit) verschiebt den sichtbaren Bereich selbst, außerhalb von JavaScript; jeder Ausgleich per JavaScript kommt mindestens ein Bild zu spät (f 314→230, dann adopt-Sprung). Quellen: mo4tech „iOS keyboard puzzles and the visualViewport API“ (erzwungenes Scrollen nicht verhinderbar), jmmoser/viewport-lock (scrollTo(0,0) dagegen flackert), wingo-ui (offsetTop in die Rechnung). Lösung v960: Verschiebung mitnutzen. Chat-Höhe = sichtbare Höhe + offsetTop, die Eingabe fährt mit iOS ohne JavaScript; nur Kopf/Angeheftet per --cht zurück. Die App gleitet sofort nur den Rest und merkt sich die Verschiebung je Gerät/Modus (rp-chkbp); Seite bleibt verschoben bis die Tastatur zugeht. Test 4d neu.
- Nachtrag 18:06 (v960): Erster Wechsel Text → Emoji perfekt, nach Emoji → Text → Emoji wieder Zucken (Ferdinand). Ursache: Nach dem Rückwechsel bleibt die Seite um 46 verschoben, iOS schiebt beim nächsten Wechsel von dort weitere 46; die App rechnete mit 46 insgesamt statt 46 zusätzlich und gemerkt wurde der Gesamtwert. Lösung v964: erwartete Verschiebung = bestehende + gemerkter Zuwachs, gemerkt wird nur der Zuwachs. Test 4d prüft beide Wechsel nacheinander.
- Nachtrag 18:58/18:59 (v970, Ferdinand): (a) Schnelles Hin- und Herwechseln zeigt noch Fehler, langsam nicht. (b) Schließen aus der Emoji-Tastatur: Feld fährt runter, bleibt stehen, springt den Rest. Ursache: Beim Schließen setzte die App die Seite per scrollTo(0,0) zurück und maß danach; iOS nimmt die Verschiebung aber erst mit der Tastatur zurück → Ziel um die Verschiebung zu hoch, danach Sprung. Lösung v974: kein scrollTo beim Schließen, FLIP misst vorher/nachher mit derselben Verschiebung, Zurücksetzen erst nach dem Gleiten. (c) Schreib-Strich beim Öffnen erst über dem Feld: iOS zeichnet den Caret an der Endlage, das Feld gleitet per transform hinterher. Lösung v974: Caret während des Gleitens transparent. (a) offen, Diagnose per /kbdiag angefragt.
- Nachtrag 19:09 (IMG_3397, v974, schnelles Wechseln): Home-Bildschirm-App: innerHeight 338 = vH, sY = vT = 376 (iOS hat die Seite beim Öffnen ganz nach unten gescrollt). Beim nächsten Wechsel auf Emoji (Zuwachs nur 14) schob iOS gar nicht mehr (Seite schon am Ende), die App rechnete aber 46 dazu → Feld erst unter die Tastatur, dann hoch. Lösung v978: Zuwachs auf den Platz begrenzen, den die Seite noch hat (scrollHeight − innerHeight − scrollY, nur wenn innerHeight mit schrumpft); begrenzte Fälle werden nicht gelernt. Test 4f.
- Nachtrag 21:11 (Ferdinand, v993): Beim Wechsel auf die Emoji-Tastatur rutscht die Kopfzeile (Zurück, Profilbild, Name) kurz hoch und wieder runter. Ursache: Der Kopf wird per `--cht` um die iOS-Verschiebung zurückgeschoben, aber nur bei Ereignissen (visualViewport resize/scroll) oder der Abfrage alle 200 ms – und die ruht während des Gleitens (`CHKB.anim`, 0,5 s). Meldet iOS die Verschiebung nicht Bild für Bild, fährt der Kopf mit der Seite hoch und kommt erst danach zurück (Test ohne Lösung: Kopf −42 px). Lösung v995: `chHdLoop` liest während jedes Tastatur-Wechsels in jedem Bild (requestAnimationFrame) `offsetTop` und setzt `--cht`/`--chtop` sofort. Test „Tastatur im Chat …“ 4g. Am iPhone offen.

## 09.12.2026 – Dunkelmodus: Symbol im Umschalter Planen/Unterwegs unsichtbar (Ferdinand 21:32)
- Meldung: Kartenansicht oben rechts, gewählter Knopf (Stift/Fußgänger) im Dunkelmodus weiß auf hellem Grund.
- Ursache: `.kv-mode button[aria-pressed=true]{background:var(--ink);color:var(--bg,#fff)}` – `--bg` war nirgends definiert, also immer #fff; `--ink` ist im Dunkelmodus hell (#F5F5F7) → Kontrast 1,1:1. Gleicher Fehler bei × des Plus-Fächers und dem Textschein der Fächer-Beschriftung.
- Lösung (v998): `:root{--bg:var(--sheet)}` am Ende von app.css (folgt hell/dunkel). Test „Kontrast Dunkelmodus: Umschalter …“ (Helfer kontrast()).
- Nachtrag (Prüfung ganze App im Dunkelmodus, ~50 Ansichten gemessen, v999): (a) 53 Regeln setzten `color:#fff` auf `background:var(--accent)` – im Dunkelmodus ist der Akzent hell (#8BA9DD), weiß darauf 2,4:1 (u. a. eigene Chat-Blase, Senden, Haken im Filterbereich, Zähler, Profilbild-Buchstabe). Lösung: `var(--onac)` (hell weiß, dunkel #10151F); Profilbilder mit Farbverlauf je Person und eigene Chat-Design-Farben bleiben weiß. (b) Gewähltes Feld in Umschaltern (Konto › App und Karte u. a.) war `--sheet` = dunkler als die Spur → kaum zu sehen. Lösung `--seg-on` (dunkel #636366 wie iOS). Test „Kontrast Dunkelmodus: Schrift auf Akzent …“ (prüft auch app.css auf #fff auf Akzent).

## 10.12.2026 – Startseite: beobachtete Reise verdrängt die eigene laufende Reise (Analyse „Start für Beobachter“)
- Fund: Läuft die eigene Reise und eine beobachtete Reise hat später begonnen, öffnete die Startseite nach langer Pause die beobachtete. Unter „Deine Reisen“ (Welt) standen auch fremde Reisen; die beobachtete laufende Reise bekam die Planer-Kapsel „Tag 3 · Zuerst: …“ bzw. „1 von 5 Tagen geplant“.
- Ursache: `stsPick`/`stsWeltIds` (19b-willkommen.js) nahmen alle Reisen aus `liveIds()` – dort stecken beobachtete Reisen mit drin –, laufende nur nach Startdatum sortiert.
- Lösung (v1019): eigene und beobachtete Reisen getrennt; Reihenfolge eigene laufende → beobachtete laufende (eigener Bereich „Lebenszeichen“, 19c) → eigene in ≤ 14 Tagen → beobachtete in ≤ 3 Tagen → beobachtete zurück ≤ 2 Tage → Welt; Welt zeigt eigene zuerst, fremde mit „Von …“. Test „Startbild für Beobachter (10.12.) …“.

## 10.12.2026 – Passwort-Link aus der Mail: „Error encountered … 403 Permission denied on the service“ (Ferdinand 11:30)
- Meldung: Neue Yovamo-Mail (Brevo) kommt an (im Spam), Tipp auf „Passwort zurücksetzen“ öffnet die Firebase-Seite `reiseplan-849ef.firebaseapp.com/__/auth/action` mit 403 ACCESS_DENIED identitytoolkit.googleapis.com.
- Ursache (nachgestellt mit curl): Der Web-API-Schlüssel der App (AIzaSyB_s5…) hat eine Websiteeinschränkung nur für `ferdinand-cloud.github.io`. Aufruf mit Referer github.io → normale Antwort (INVALID_OOB_CODE bei Testcode), mit Referer firebaseapp.com oder ohne → 403 „Permission denied on the service“. Die Aktionsseite von Firebase läuft auf firebaseapp.com und nutzt diesen Schlüssel. Betraf auch die alten Firebase-Mails, nicht den neuen Versand.
- Lösung: In der Google-Cloud-Konsole (Anmeldedaten › Schlüssel) Websiteeinschränkung `https://reiseplan-849ef.firebaseapp.com/*` ergänzen (Ferdinand). Regel: Bei jeder Einschränkung des Web-Schlüssels die authDomain mit erlauben.

## 10.12.2026 – Yovamo-Mails landen bei Outlook im Junk-Ordner (Ferdinand 13:23)
- Meldung: Passwort-Mail an outlook.de im Spam, auch nach gebrandeter Subdomain.
- Befund (Kopfzeilen): spf/dkim/dmarc = pass, compauth pass, BCL 0, aber SCL 5 → Junk. Return-Path und Links noch über Brevo-Domains (hb.d.sender-sib.com, *.sendibt2.com) – die Subdomain send.yovamo.com griff bei dieser Mail noch nicht.
- Ursachen im Inhalt: (1) Vorschautext mit 60 unsichtbaren Füllzeichen (&#847;&zwnj;&nbsp;) – typisches Spam-Merkmal „versteckter Text“; (2) Ersatz-Adresse als Link: sichtbarer Text github.io, Ziel nach Brevo-Umschreibung sendibt2.com – „angezeigte Adresse ≠ echtes Ziel“ ist ein Phishing-Merkmal. Dazu: Passwort-Mail mit Link auf github.io (frei nutzbare Hosting-Domain, oft für Phishing missbraucht).
- Lösung: Füllzeichen raus, Ersatz-Adresse als reiner Text (nur der Knopf ist ein Link), Test in functions/test/mail-logik.test.mjs. Später: App auf yovamo.com (Links dann auf eigener Domain).

## 10.12.2026 – „Reise nachtragen“ erscheint nicht nach den Bewegungsregeln (Ferdinand 14:05)
- Befund (Bild-für-Bild-Messung im iPhone-Format): kein Griff; erstes Bild mit altem Tempo `srup .36s` und alter Kurve, erst nach dem Start auf die Feder (0,65 s) umgestellt; Fläche samt Bereich blendet in 0,18 s ein (Regel: nur dahinter abdunkeln, 0,4 s); Namensfeld bekam nach 380 ms den Fokus, seit der Feder mitten in der Fahrt. Wegwischen war in Ordnung.
- Ursache: Bereich als Kopie von „Tipps holen“ gebaut (eigene CSS-Zeilen mit festem Tempo aus der Zeit vor der Feder), `shIn` an der Hülle statt am fahrenden Bereich aufgerufen, Griff gibt es nur beim Bauweg `.pop-head`. Gleiches bei Tipps holen, Neue Reise, Ankündigen.
- Lösung: gemeinsame CSS-Schicht für alle vier, `shIn` bereitet die Feder auch an den Kindern vor, Fokus nach `upDur()`. Lehre in docs/FALLEN.md Abschnitt 2, Regel in docs/BEWEGUNG.md Block 2 Nr. 7.

## 10.12.2026 – Bereiche springen beim Öffnen: hoch, zu weit, wieder runter (Ferdinand 18:28, Konto erstellen)
- Ursache: Ein Feld bekam per `setTimeout` (nach dem Einfahren) den Fokus. iOS öffnet die Tastatur nur bei Fokus im selben Schritt wie ein Fingertipp, die App hob den Bereich aber auf jedes `focusin` hin für die vorhergesagte Tastatur an (`kbPin`, `--shkb`; im Chat `chKbGuess`) und senkte ihn, als keine kam. Gleiches Muster an ~15 Stellen (Reise nachtragen, Neues Ziel, Ziel hinzufügen, Gruppe, Passwort ändern/vergessen, Konto löschen, Suche, Chat nach dem Teilen, Bildunterschrift …), dazu als Regel in BEWEGUNG.md Block 2 Nr. 7.
- Lösung (v1058): gemeinsam statt je Stelle – `kbAutoFocus` in `09-profil.js` merkt, ob gerade ein Tippen/Klick/Tastendruck läuft; Fokus ohne das bei geschlossener Tastatur wird am iPhone/iPad sofort zurückgenommen (vor allen anderen `focusin`-Abnehmern). Regel in BEWEGUNG.md Block 2 Nr. 7 neu, Lehre in FALLEN.md 5, Test „Fokus ohne Fingertipp …“.

## 10.12.2026 – ÖPNV-Navigation ignoriert Wegpunkte (Aufgabe vom 06.12.)
- Ursache: Der Tagesplan rechnet ÖPNV-Etappen mit Wegpunkten je Abschnitt (`legAlts`: Start → Wegpunkt 1 → … → Ziel). Die Führung (`navBuild`) holte für ÖPNV/Fähre aber nur eine Verbindung Standort → Ziel (`navTransit` ohne Wegpunkte); die Wegpunkte gingen nur in Fuß-/Rad-/Autowege ein. Ebenso rechnete die Vorschau (Dauer ÖPNV, Fuß-/Autoweg) ohne Wegpunkte, zeigte also einen anderen Weg als die Etappe.
- Lösung (v1062): `navTransit(from, p, mode, vv)` rechnet wie der Tagesplan je Abschnitt eine eigene Verbindung, Fußwege zu einem Wegpunkt enden dort (`l.pt`, Schritt „Über Wegpunkt n“). Vorschau nutzt dieselben Wegpunkte (`navPvVia`). Test „ÖPNV-Navigation führt durch die Wegpunkte der Etappe“.

## 10.12.2026 – Verdacht „falsche Reise bei alten Chat-Fotos“ (Aufgabe vom 06.12., Board)
- Prüfung: Die gespeicherte Reise-Kennung (`gid`) einer Foto-Nachricht ist seit der ersten Version (626907c, 24.10.) gleich gebildet (`gidFor(S.cur)`, Foto muss im aktuellen Ort liegen) – eine falsch gespeicherte Kennung ist im Code nicht nachweisbar. Echte Nachrichten wurden nicht gelesen.
- Gefunden wurde stattdessen ein Fehler beim Öffnen beim Empfänger: `chFindPh` (08-chat.js) prüfte je Reise zuerst die Orts-Kennung, beginnend mit der gerade offenen Reise, und erst danach das Foto. Orts-Kennungen sind nicht überall eindeutig (alte New-York-Vorlage: a01, r01 … in jedem frühen Konto). Gehört die Reise des Absenders nicht zu den eigenen, öffnete der Tipp auf die Bildzeile den Ort mit gleicher Kennung in der eigenen Reise – auch wenn er anders hieß. Für Ort-Karten gab es die Namensprüfung schon (chPlGal), für Fotos nicht. Im Test nachgestellt.
- Lösung (v1060): Reihenfolge Reise aus der Nachricht (Kennung, Foto, Name) → Foto in allen Reisen → gleiche Orts-Kennung in anderer Reise nur bei gleichem Namen. Test „Chat: geteiltes Foto aus fremder Reise öffnet nie einen anderen Ort mit gleicher Kennung …“.

## 11.12.2026 – Drei Darstellungsfehler aus dem iPhone-Test (Ferdinand)
- Meldung: (1) Etappen-Menü: „Unterwegs“ nicht mittig. (2) Chat-Übersicht: × beim Antippen neben dem Suchfeld, Feld schrumpft. (3) „Alle Reisen“: Zurück-Pfeil nicht mittig im Knopf.
- Ursache: (1) Bei der Regel „× rechts“ (08.12.) wurde das × per `order:3` nach rechts gesetzt, der Ausgleich `margin-right:44px` am Titel (für das × links) blieb – gemessen −44 px. (2) × war als eigener 46-px-Kreis neben dem Feld gebaut. (3) Die alte Regel `.tripmenu button{justify-content:space-between}` schob den Inhalt des runden Grid-Knopfs nach links (−10 px gemessen), wie schon v786 bei × und Lupe.
- Lösung (v1063): (1) Ausgleich links statt rechts. (2) × absolut im Feld (Optik wie das Lösch-X der Suche), Feld behält die Breite. (3) `.tm-back` in die Mitte-Regel der runden Reise-Menü-Knöpfe. Test „Darstellung (11.12.) …“ misst alle drei.

## 10.12.2026 – Standort mit Freunden: beide teilen „Genau“, keiner sieht den anderen (Ferdinand, iPhone-Test, Rückläufer)
- Meldung: Ferdinand und ein Freund haben den Standort gegenseitig geteilt (Stufe Genau), weder auf der Karte noch auf dem Globus ist jemand zu sehen.
- Ursache: `src/teile/26-effekte.js` (Effekt „Standorte gleiten“, R2-15) legte eine zweite `function frlTick()` an – den Bildlauf fürs Gleiten der Profilbilder. Alle Teile liegen in einer gemeinsamen IIFE, die spätere Deklaration ersetzt still die frühere: Das Senden der eigenen Position (`frlTick` in `23-freunde-standort.js`, aufgerufen nach jeder Ortung, alle 60 s und nach jedem Speichern der Einstellungen) lief nie mehr. Lesen und Regeln (16) waren in Ordnung, aber in `fl/{empfänger}/von/{absender}` kam nichts an. Der bisherige Test setzte `FRL.list` von Hand und merkte das deshalb nicht.
- Beim Suchen gleich mitgefunden, gleiche Ursache: `FG` doppelt (Freundesgruppen in 05 und „Passwort vergessen“ in 09-profil, nach dem Laden war `FG` = null bzw. nach „Passwort vergessen“ ein Objekt statt der Gruppenliste), `LMBUS` und `legKey` doppelt (frühere Fassung war toter Code).
- Lösung (v1068): Gleiten heißt jetzt `frlAnim`, Passwort-Zustand `PWF`, tote Doppel entfernt. `tools/bauen.mjs` bricht bei doppelten Namen auf oberster Ebene (function/var/let/const in Spalte 0) ab, auch in der Action „Bauen“ (`--pruefen`) – dieser Fehler kann nicht mehr still entstehen. Test „Standort mit Freunden: eigene Position wird wirklich an Freunde gesendet“ (prüft die geschriebenen Kopien je Freund, Genau/Stadt gerundet). Lehre in FALLEN.md 1.
- Nachstellen mit zwei echten Konten aus der Cloud-Umgebung war nicht möglich: Die Anmeldung braucht reCAPTCHA (www.google.com), das im Netzwerkzugriff der Umgebung gesperrt ist. Prüfung daher am iPhone durch Ferdinand.

## 11.12.2026 – Klicktest „Nächte je Ziel“ läuft nach dem Speichern in die Zeitüberschreitung (Koordinator, aus dem Planer-Umbau gemeldet)
- Symptom: Nach „Übernehmen“ in der Rückfrage „Ziele verschoben“ reagierte die Seite im Test-Chromium rund 5 s nicht, der Tipp auf `#cfPop .cf-ok` lief in die 6-s-Grenze. Der Fehler bestand schon vor dem Planer-Umbau (mit dem Stand davor nachgestellt).
- Ursache (per Profil gemessen): Nach dem Speichern zeigt die Karte alle Ziele, zum ersten Mal wird ein Sammelkreis gezeichnet. `mkImg` las die kleine Marker-Leinwand mit `getImageData` aus (4,0 s in einem Aufruf), danach `thumbOf` das Vorschaubild mit `toDataURL` (4,6 s). Beide Leinwände lagen auf der Grafikkarte; das Zurücklesen wartete, bis die gleichzeitig beschäftigte Kartenzeichnung fertig war. Gemessen nur im Test-Chromium (Software-Grafik); ob das iPhone dabei spürbar hängt, ist nicht gemessen.
- Lösung (v1078): Beide Leinwände mit `getContext("2d", {willReadFrequently:true})` anlegen. Sie werden nur gezeichnet, um sofort ausgelesen zu werden, und bleiben so im Arbeitsspeicher. Danach im Profil keine Wartezeit mehr, Test besteht im ersten Versuch. Lehre in FALLEN.md 9.

## 11.12.2026 – Planer „Route und Tage“: Gemerktes lässt sich nicht auf den letzten Tag ziehen (Volllauf v1075)
- Symptom: Klicktest „Planer: eigene Seite …“ in der Action: „Gemerkter Ort nicht auf den Tag gezogen“.
- Ursache: Im neuen Aufbau enden die Tage am Seitenende (die runden Knöpfe stehen jetzt oben). Die Meldung „… verschoben · Rückgängig“ lag dadurch über dem letzten Tag; das Ziehen sucht den Tag unter dem Finger und fand die Meldung.
- Lösung (v1080): 92 px Luft unter dem letzten Abschnitt, der letzte Tag lässt sich über die Meldung hochscrollen. Test im selben Klicktest ergänzt. Lehre in FALLEN.md 11.

## 11.12.2026 – Volllauf v1075: „Navigation Schritte und Ankunft teilen“ – Meldung liegt auf dem Bereich unten
- Befund: In der Action zweimal rot, lokal (auch unter Last) nicht nachstellbar. Die Meldung zu dem Zeitpunkt ist „Blickrichtung nicht erlaubt …“ (kommt verzögert, wenn der Kompass verweigert wird). Lage der Meldung wird nur bei DOM-Änderungen (`MutationObserver` auf childList/hidden/class), `transitionend` und Größenänderung des Fensters neu berechnet. Ändert ein Bereich unten seine Höhe ohne solche Änderung (Schrift nachgeladen, Stil-Attribut, Umbruch), blieb die Meldung bis zur nächsten DOM-Änderung liegen; außerdem misst der Test auch, während die Meldung einfährt bzw. in die neue Lage gleitet.
- Lösung (v1082): `ResizeObserver` (TRO in `18-aktionen.js`) auf die Bereiche aus TBOT, die `tPlace` misst → Meldung rückt sofort mit. Test wartet, bis die Meldung steht, gibt bei Fehler Text und Lage aus und prüft zusätzlich „Bereich unten wird höher ohne DOM-Änderung“. Falls er in der Action wieder rot wird, zeigt die Meldung jetzt die Werte.

## 11.12.2026 – Klicktest „Meldungen: Glasinsel unten …“ rot (Koordinator 01:38)
- Symptom: „Meldung liegt über dem Bereich/Umschalter“ oder „Kartenknöpfe verdeckt“, wechselnd.
- Ursache: kein Fehler der Meldung selbst. Seit v1078 (Marker-Leinwand ohne Wartezeit) ist die Seite im Test schneller; der Test maß nach festen Wartezeiten, während Kartenknöpfe noch auswichen bzw. bevor der Umschalter über dem Bereich stand und die Meldung nachgerückt war. Mitgeschrieben: Endlage nach rund 250 ms richtig (Meldung 352 über Umschalter 362). Gegenprobe ohne v1078: Test grün.
- Lösung: Test wartet auf den Zustand statt auf eine feste Zeit (nur `tests/smoke.mjs`, App unverändert). Offen als Schönheitsfehler: Die Meldung steht nach dem Öffnen des Bereichs bis zu rund 250 ms zu tief, bevor sie über den Umschalter rückt.

## 11.12.2026 – Volllauf v1081: zwei rote Tests nach „Tavi in den Bereichen“
- Symptom 1: „Reise-/Zielseite: Zurück und Zahnrad bleiben beim Scrollen oben …“ meldet drei statt zwei Kopfknöpfe. Ursache: neuer Tavi-Knopf im Kopf (gewollt, Mischform E). Lösung (v1082): Test erwartet Zurück, Tavi und Zahnrad, alle oben und antippbar.
- Symptom 2: „Kontrast Dunkelmodus“: Haken im Vorschlagsblatt fest weiß auf Akzent. Ursache: `color:#fff` statt `var(--onac)`. Lösung (v1082): `.tv-row[aria-pressed=true] .tv-ck` mit `var(--onac,#fff)`.

## 11.12.2026 – Platzhalter öffnete im Plan die Ortskarte
- Symptom: Tipp auf einen Platzhalter im Plan der Kartenansicht öffnete die normale Ortskarte (leer, ohne Alternativen). Ursache: `kvgo` (24-karte-v1.js) ruft `select(id)` für jeden Eintrag, auch für `k:"slot"`. Lösung (v1086): `select()` leitet Platzhalter immer auf die Platzhalter-Karte (`slotOpen`) um; Test „Platzhalter-Karte (Entwurf F, 11.12.2026) …“.

## 11.12.2026 – Reisechat: Platzhalter-Abstimmung ließ sich ohne Rückfrage beenden
- Symptom (Ferdinand): Im Reisechat beendete „Beenden“ die Abstimmung sofort; übernommen wurde mit einem Tipp auf „„X“ übernehmen“, anders als in der Platzhalter-Karte.
- Lösung: `chPollEndAsk` fragt immer nach; bei Platzhalter-Abstimmungen „Auswählen und übernehmen“ (öffnet `#plhTake` über dem Chat, `rcTakeOpen`, auch für eine andere als die gewählte Reise) oder „Ohne Übernahme beenden“ (`rcPollStop`: `vote.end` am Platzhalter, Notiz `pollend`). Alle Mitreisenden dürfen beenden. Test „Reisechat: Abstimmung über die Alternativen …“, v1093.

## 11.12.2026 – Platzhalter-Karte: Leiste fehlt, Karte starr, Alternative nicht angefahren
- Symptom (Ferdinand, iPhone): Bei offener Platzhalter-Karte fehlte die Leiste unten und die Karte ließ sich nicht bewegen; Tipp auf eine Alternative öffnete die Ortskarte, ohne zum Ort zu fahren.
- Ursache: `#plhPop` ist eine bildschirmfüllende Fläche (fängt alle Tipps); alte Regel blendet `#tabbar` bei jedem `.trippop.sh-on` aus; `slotAltCard` rief nur `select()`.
- Lösung: Fläche ohne Tipps (`pointer-events:none`, Bereich selbst `auto`), Platzhalter-Karte von der Leisten-Regel ausgenommen, `revealPoint(…, 16)` nach dem Öffnen der Alternative. Test „Platzhalter-Karte (Entwurf F …)“, v1094.

## 11.12.2026 – Konto: dauerhaft „Abgleich fehlgeschlagen – wird erneut versucht“ (Ferdinand, iPhone, IMG_3442, v1093)
- Symptom: In Einstellungen steht unter dem Konto immer der rote Punkt „Abgleich fehlgeschlagen“, auch nach „Jetzt abgleichen“.
- Ursache: `acctPush` las und schrieb bei Reisen mit privaten Teilen (`privOf`) in derselben Transaktion `trips/{id}/priv/data`. Für eine **noch nicht angelegte** Reise lehnen die Regeln das ab: `tripEditor()` liest die Reise per `get()` im Stand **vor** der Transaktion, die Reise gibt es dort noch nicht → `permission-denied`. Die Reise blieb in `pend`, alle 15 s derselbe Fehler, für immer. Seit 10.12. (Beobachter-Start, v1076ff.) zählt `obsHid(t)` in `privOf` mit: Geplante, noch nicht besuchte Orte sind für Beobachter verborgen, seit v1086 Platzhalter immer – damit hat praktisch **jede neue Reise/jedes neue Ziel mit Orten** private Teile, und jede neu angelegte Reise löste den Dauerfehler aus. Vorher war eine neue Reise beim ersten Abgleich meist leer. Im Regel-Emulator nachgestellt (`regeln/tests/regeln-test-abgleich.mjs`), Klicktest mit dem alten Stand rot.
- Lösung (v1095): `acctPush` liest erst die Reise und `priv/data` nur, wenn es die Reise schon gibt. Neue Reise: im ersten Durchgang nur das Reise-Dokument (öffentlicher Stand `pubOf`, Privates bleibt draußen), Reise bleibt vorgemerkt, im direkt folgenden Durchgang kommt `priv/data` dazu. Keine Regeländerung nötig. Abgleich-Fehler stehen jetzt zusätzlich mit Code und Reise im Fehlerprotokoll (Einstellungen › Daten), damit die Ursache beim nächsten Mal sofort sichtbar ist. Tests: Klicktest „Abgleich: neue Reise mit privaten Teilen …“ (Ersatz-Server verhält sich wie die Regeln), Regeltest `regeln-test-abgleich.mjs`.

## 11.12.2026 – „Ort einplanen“ bot Platzhalter anderer Tage an
- Symptom (Ferdinand, IMG_3443): Oben „So 13.12.“ gewählt, unter „Als Alternative für einen Platzhalter“ stand „Mittagessen · Sa 12.12.“.
- Lösung: `planSlotOpts(k)` zeigt nur Platzhalter des gewählten Tags (bd6f9cd). Test „Ort als Alternative zum Platzhalter …“, v1097.

## 11.12.2026 – Menü am Knopf ragt oben über den Bildschirm
- Symptom (Ferdinand, IMG_3445/3446): Gemerkt groß, Menü „Nach Kategorie“ klappt nach oben und liegt unter Statusleiste/Dynamic Island, „Bezirk“ nicht bedienbar.
- Ursache: `jpPopover` klemmte beim Umklappen nur auf top ≥ 10 px – ohne Statusleiste, ohne Leiste unten, ohne Fall „passt weder unter noch über den Knopf“. Ähnlich `.jp-vmenu`, Entfernen-Menü der Tagesleiste (`kvRm`), Plus-Menü.
- Lösung (Ferdinand: „Ausweichen wie iOS“): gemeinsame `menuFrame`/`menuFit`/`menuKeep` (16-tagesplan-planer-fotos.js) nach Floating UI flip → shift → size; wächst ein Menü nachträglich, passt `menuWatch` es neu ein. Regel BEWEGUNG.md Block 4 Nr. 9, Test „Menüs ganz im Bildschirm (11.12.) …“, v1098.

## 11.12.2026 – Griffzone bleibt beim Scrollen ein heller Balken über der festen Zeile
- Symptom (Ferdinand, IMG_3447): Gemerkt geöffnet und gescrollt – die feste Zeile (Suchfeld · + · ×) wird zu Glas, die Zeile mit dem Griff darüber bleibt in der Grundfarbe → sichtbarer Balken.
- Ursache: Griffzone `#grab` war eine eigene Zeile über `#body`; nur der Inhalt in `#body` scrollt unter der festen Zeile durch, hinter dem Griff lief nie etwas → zwei verschiedene Flächen. Eine bloße Füllfarbe am Griff reicht nicht, weil das Glas der Zeile vom durchlaufenden Inhalt abhängt.
- Lösung: In der Kartenansicht (Gemerkt, Plan, Suche) schwebt `#grab` durchsichtig über `#body`, `#body` beginnt an der Oberkante, die feste Zeile reicht bis zur Kante (`--kvgh`, padding-top). Griff und Zeile = eine Glasfläche, Lage von Feld/×/+ unverändert. Regel BEWEGUNG.md Block 6 Nr. 10, Test „Griffzone färbt sich beim Scrollen mit …“, v1099.

## 11.12.2026 – Fremdes Profil über den Chat geöffnet: Leiste unten fehlt
- Symptom (Ferdinand, iPhone-Test): Chat › Name › Profil – unten keine Navigationsleiste.
- Ursache: `#pfoView` liegt mit z-index 69 über allen Seiten und damit auch über der Leiste (z 30); über dem Chat-Gespräch blendet zusätzlich `body:has(#chView.conv) .top` die Leiste aus und `NB_GONE` setzt `nbg`.
- Lösung: Bei offenem Profil liegt `.top` auf z 70, die Ausblende-Regel und `NB_GONE` greifen nicht, solange das Profil offen ist (`pfoUp()` in `22-leiste-unten.js`); Antippen der Leiste schließt Profil und Chat-Info; Inhalt endet über der Kapsel. Test „Profil anderer Personen (D1) …“ (Leiste über dem Chat sichtbar und antippbar, Leiste schließt Profil). v1103.

## 11.12.2026 – Adresssuche: Vorschläge erst bei fertiger Adresse
- Symptom (Ferdinand): Beim Tippen einer Adresse erscheinen keine Vorschläge, erst die vollständige Adresse findet etwas.
- Ursache: `srchWeb` startete bei jedem Tastendruck einen neuen 350-ms-Wecker, die Eingabe leerte `srch.web`, Antworten zu einem älteren Text wurden verworfen → beim Tippen kam nie ein Ergebnis an. Dazu harte 10-km-Grenze (bbox) auch für Adressen; Photon ergänzt keine Hausnummern; Feld „Adresse“ in „Ort merken“ ohne Vorschläge.
- Lösung (Weg A, Logik wie Apple Karten, docs/ADRESSSUCHE.md): Treffer bleiben bis neue da sind, 180 ms, alte Anfrage abbrechen, Zwischenspeicher; eigene Adress-Anfrage (layer house/street) mit Suchort als Vorrang; Gruppe „Adressen“ mit Nadel; Hausnummer, die OSM nicht kennt, als „Lage ungefähr“ auf der Straße; gleiche Vorschläge im Feld Adresse. v1109.
- Test: „Adressen beim Tippen wie Apple Karten …“.

## 12.12.2026 – Adresssuche: Adressen außerhalb des Umkreises fehlen ganz
- Symptom (Ferdinand, iPhone-Test v1109): Mit Umkreis 5 km erscheinen Adressen außerhalb nicht, sollten laut Entscheidung A nur weiter unten stehen.
- Ursache: Die Adress-Anfrage hatte zwar keine Grenze (bbox), aber starken Suchort-Vorrang (`zoom=14`, `location_bias_scale=0.2`) und nur 8 Treffer – Photon füllt sie mit ähnlich klingenden Straßen in der Nähe, die gesuchte Adresse weiter weg kommt gar nicht vor. Der Test bildete das nicht ab (Nachbildung lieferte die ferne Adresse immer).
- Lösung: zusätzlich je eine Anfrage ohne Suchort (nach Bekanntheit), Ergebnisse zusammengeführt; innerhalb des Umkreises oben, außerhalb darunter (`srAdrMerge(adr, q, rad)`), bis 8 Adressen; gleich im Feld Adresse. v1115.
- Test: „Adressen beim Tippen wie Apple Karten …“ (Nachbildung liefert die ferne Adresse nur ohne lat/lon, prüft Reihenfolge bei 5 km).

## 12.12.2026 – Scrollbare Bereiche von unten lassen sich nicht wegziehen (v1120, IMG_3458)
- Symptom: Gemerkt (auch Suche/Plan und andere scrollbare Bereiche von unten): Inhalt steht oben, Zug nach unten → nur der Inhalt überscrollt und federt zurück, der Bereich bleibt.
- Ursache: (1) `#sheet` ließ sich nur am Griff ziehen, nicht aus dem Inhalt. (2) `15c-wegwischen.js` übernahm erst ab 8 px und ließ die ersten touchmove durch; iOS-Safari beginnt dann das Scrollen/Federn und liefert alle weiteren touchmove mit `cancelable=false`.
- Lösung: Ziehen aus dem Inhalt für `#sheet` (wie Apple Karten/UISheetPresentationController), erster touchmove nach unten bei Inhalt oben wird abgefangen; Schwung verfällt nach 90 ms Stillstand. Übergabe mitten im Scrollen geht in Safari nicht (neu ansetzen).
- Test: „Bereich von unten mit scrollbarem Inhalt …“.

## 16.12.2026 – iPhone-App: Zurück aus Profil-Unterseiten braucht zwei Schritte bzw. springt doppelt (Profil, Einstellungen, fremdes Profil)
- Symptom (Ferdinand allgemein für die iPhone-App: „man kommt noch mal hinein und erst dann wieder raus“): Gefahr in jedem Stapel mit Pfad, in dem Wert-Links und Ansichts-Links gemischt sind.
- Ursache (Apple-Doku `NavigationStack`, Hinweis des Planer-Threads): Wird ein Wert gepusht, während ein Ansichts-Link (`NavigationLink { Ziel } label:`) auf dem Stapel liegt, entfernt SwiftUI alle Ansichts-Ziele; `navigationDestination(isPresented:)` neben einem Pfad-Stapel verhält sich ähnlich. Im Profil: Einstellungen › App und Karte › Offline/Gerätezugriff, Hilfe › Feedback/Eingang, Privatsphäre › Story-Archiv, fremdes Profil › Nachricht und Plus › Story waren Ansichts-Links bzw. isPresented.
- Lösung: nur Wert-Links (`EinstellungenZiel` mit neuen Seiten, `ZweierChatZiel` in `profilZiele`, `StoryNeuZiel` im Profil-Pfad). Prüfung im Simulator-Lauf der Action; am iPhone zu testen.

## 16.12.2026 – iPhone-App: Bau bricht auf dem Mac ab „unable to type-check this expression in reasonable time“ (KarteSeite.swift:194)
- Symptom: Ferdinands Mac (Xcode 27.3, Debug/Simulator) baut main 0a0a95e4 nicht; die Action (Xcode 26) war grün.
- Ursache: `KarteSeite.body` hing an einem einzigen Ausdruck: NavigationStack mit rund 20 Modifikatoren plus `.task` und neun `.onChange` dahinter. Jeder weitere Modifikator (zuletzt caa9a2a9 und meine `pfad`-Zeilen in `.onChange(of: reiseZiel)`/`suchZiel`) vergrößert den Ausdruck; der neuere Typprüfer gibt früher auf. Bekannte Falle (Merker „body am Limit“), aber nicht durchgesetzt.
- Lösung: `.task` als Funktion `reiseStarten()`, die `.onChange`-Kette in zwei eigene `ViewModifier` (`KartenBeobachterA/B` → `beobachterA/B` in einer Erweiterung). Regel: an `KarteSeite.body` keine Modifikatoren mehr anhängen, neue in eigene Modifier.
- Test: Action „iPhone-App“ übersetzt; am Mac mit Xcode 27.3 neu bauen.

## 16.12.2026 – iPhone-App: Nach dem Abhaken fehlt im Tagesplan der Weg zum nächsten Stopp
- Symptom (Mac-Prüfer, main 6e445abf): planer-tag, Stopp 1 abhaken → klappt zu „1 erledigt · zeigen“, die Etappe vor Stopp 2 verschwindet.
- Ursache: `TagesplanSeite.plan(_:)` filterte beim Einklappen jeden Weg mit eingeklapptem Start ODER Ziel; zudem rechnete Kern `planZeilen` Wege vom zuletzt besuchten statt vom vorigen offenen Stopp (Web `dayLegs`: prevOpen || Standort || lastAny).
- Lösung: nur Wege zu eingeklappten Stopps ausblenden; Kern startet Wege am vorigen offenen Stopp, Heimweg vom letzten offenen.
- Test: Kern `wegeMitErledigten`; Ablauf-Test Abhaken prüft, dass ein Weg vor dem zweiten Stopp bleibt.

## 16.12.2026 – iPhone-App: Kalender „Neue Reise“ ohne die Tage 1–6
- Symptom: Simulator-Bild `planer-neu` (Dezember 2026): erste Woche leer, Kalender beginnt mit dem 7.
- Ursache: `ReiseKalender` hatte im selben `LazyVGrid` Wochentage mit id 0–6 (Index) und Tage mit id 1–31; doppelte Kennungen 1–6 lässt das Raster weg.
- Lösung: Tage mit Schlüssel „JJJJ-MM-TT“, Wochentage mit Namen, Leerfelder „leerN“ als Kennung.
- Test: Simulator-Bild `planer-neu` nach dem nächsten main-Lauf prüfen.


## 16.12.2026 – iPhone-Oberflächentests: Chat-Tests scheitern zufällig („Lost connection“, Zeitüberschreitung)
- Symptom: Lauf 49774327818 (Zweig iphone/fotos-profil): `testChatZurueckKnopf` „Lost connection to the application“, `testNachrichtHaltenOhneSprung` „Timed out while evaluating UI query“; im Lauf davor auf iphone/chat beide grün. Seit ~08:00 kam dadurch kaum ein Zweig nach main.
- Ursache: Absturzbericht im Zweig ablauf-bilder-iphone-fotos-profil zeigt keinen App-Fehler, sondern eine Ausnahme in XCTest selbst (`XCElementSnapshot _fetchSimpleValueForKey` beim Lesen der Kennung) während der Abfrage `descendants(.any).matching(identifier: "chat-eingabe")` über den ganzen Verlauf.
- Lösung: Eingabefeld nur unter Text-Elementen suchen (Typ vor Kennung, 6b6648fc auf iphone/chat); Action wiederholt fehlgeschlagene Tests einmal (`-retry-tests-on-failure -test-iterations 2`, 949a34d1). Zusätzlich „Nach unten“-Knopf nur, wenn die letzte Nachricht nicht im Bild ist (weniger Neuzeichnen beim Scrollen).
- Test: nächste Läufe aller iphone/-Zweige.

## 16.12.2026 – iPhone-App: Chat-Zeile nach links wischen › „Mehr“ öffnet keinen Bereich
- Symptom: Oberflächentest `testWischenLinksMehr` (Lauf 49805110592): Tipp auf „Mehr“ klappt die Zeile zu, der Bereich „Mehr“ erscheint nicht.
- Ursache (vermutet, aus dem Ablauf): das Blatt wird gesetzt, während die Wisch-Knöpfe der Zeile noch zufahren; iOS verwirft die Darstellung dann.
- Lösung: „Mehr“ setzt das Blatt erst nach 350 ms (ChatSeite.swift, iphone/chat).
- Test: `testWischenLinksMehr`.

## 16.12.2026 – iPhone-App: Reisechat aus dem Reise-Menü – KI-Knopf doppelt, × daneben
- Symptom (Ferdinand am iPhone, 19:47): im Reisechat oben rechts der Tavi-Knopf „doppelt“ (ein Kreis, dahinter etwas Querliegendes), links daneben ein ×.
- Ursache: (1) `TaviKnopf` ist selbst ein Glas-Kreis; als `ToolbarItem` legt iOS 26 zusätzlich die gemeinsame Leisten-Kapsel dahinter. (2) `ReisechatVollbild` setzte ein × in dieselbe rechte Gruppe – die Kapsel umfasste × und Tavi.
- Lösung: `.sharedBackgroundVisibility(.hidden)` an allen Tavi-Kopfknöpfen (Chat, fremdes Profil, Reiseseite, Zielseite); Reisechat aus Reise/Karte/Beobachter/Ankündigung als Seite von rechts mit ‹ wie der Chat aus dem Banner (`.reisechatSeite`), kein ×.
- Test: am iPhone prüfen (Reise-Menü › Reisechat); Simulator-Bild im nächsten Lauf.

## 16.12.2026 – iPhone-App: Neue Story – Tastatur lässt sich nicht schließen, Bild nicht groß
- Symptom (Ferdinand am iPhone, 19:29): Nach „Text hinzufügen“ und Eingabe geht die Tastatur nicht mehr weg, man kommt aus dem Feld nicht heraus. Außerdem lässt sich das gewählte Foto im Story-Menü nicht mehr groß anzeigen, um Text darauf zu setzen.
- Ursache: Das Textfeld ist mehrzeilig (`axis: .vertical`), Return fügt dort eine Zeile ein statt zu schließen; die Liste hatte weder „Fertig“ über der Tastatur noch Schließen beim Ziehen. Die Vorschau war ein reines Bild ohne Tipp-Aktion (Web: ebenso nur kleine Vorschau `.st-prev`).
- Lösung: „Fertig“ über der Tastatur + `.scrollDismissesKeyboard(.interactively)`; Tipp auf die Vorschau öffnet `StoryEntwurfVoll` (Story im Vollbild wie beim Ansehen, „Aa“ schreibt Text direkt aufs Bild). Teilen/StoryErstellen.swift.
- Test: `testNeueStoryTextUndVollbild` (YovamoUITests/ProfilAblaufTests).

## 16.12.2026 – Story-Herz geht nach Schließen verloren, Ersteller erfährt nichts (Web + iPhone)
- Symptom (Ferdinand): Herz an einer Story ist nach Schließen/Öffnen weg; wer die Story geteilt hat, bekommt keine Mitteilung.
- Ursache: Das Herz wurde schon immer in `stories/{besitzer}/items/{sid}/v/{ich}.lk` gespeichert, aber die Anzeige las nur einen Zustand im Speicher der offenen Ansicht (`STV.lk` bzw. `@State herz`), nie den gespeicherten Wert. Der Besitzer sah Herzen nur in „Gesehen“, eine Mitteilung gab es nicht.
- Lösung: Beim Öffnen `v/{ich}` lesen (Web `stLkLoad`, iPhone `StoryVerwalten.herzLaden`, Zwischenspeicher je App-Start); Besitzer beobachtet `v` mit `lk == true` seiner laufenden Stories und bekommt „… gefällt deine Story“ (Web `stLkWatch`, iPhone `MitteilungenModell.eigeneStories`, Kern `MitteilungText.storyHerz`). Regeln unverändert (Betrachter darf sein `v` lesen, Besitzer alle).
- Test: Klicktest „Stories: Leiste …“ (Herz nach erneutem Öffnen, vom Server, Mitteilung), Kern-Test `weitereArten`.

## 16.12.2026 – iPhone-App: Story nach unten schließen – dunkler Schleier fährt hinterher
- Symptom (Ferdinand): Beim Runterziehen ist erst das Bild weg, danach fährt ein halbtransparenter dunkler Bereich von oben nach unten weg.
- Ursache: Nach dem Wegziehen schloss `dismiss()` das Vollbild mit der Standard-Animation; die Abdunklung (bis 10 % Rest) stand noch und fuhr als Ganzes nach unten.
- Lösung: Abdunklung in derselben Animation wie das Bild auf 0, danach ohne Animation schließen (StoryAnsicht, FotoGalerie gleich).
- Test: am Gerät; FALLEN §11.


## 16.12.2026 – iPhone-App: Chat nach abgebrochenem Zurückwischen verrutscht
- Symptom (Ferdinand am iPhone, 20:29): im Einzelchat Zurückwischen anfangen, dann doch im Chat bleiben → die letzte Nachricht rutscht ganz nach oben hinter die Kopfzeile.
- Ursache (aus dem Ablauf, nicht im Simulator gesehen): beim abgebrochenen Übergang erscheint die Seite ein zweites Mal (Leiste/Ränder wechseln kurz); die Inhaltshöhe des `LazyVStack` wird neu geschätzt, die Scrollstelle bleibt dabei hinter dem Ende des Verlaufs stehen.
- Lösung: steht der Verlauf in Ruhe mehr als 60 pt hinter seinem Ende, ohne Bewegung zurück ans Ende; beim zweiten `onAppear` (abgebrochenes Zurück) ans Ende, wenn er vorher unten stand. Kurzer Verlauf zählt nicht als „hinter dem Ende“.
- Test: `testZurueckWischenAbgebrochen` (YovamoUITests/ChatAblaufTests), am iPhone prüfen.

## 16.12.2026 – iPhone-App: Trennstriche in der Chat-Übersicht ungleich lang
- Symptom (Ferdinand am iPhone, 20:42): die Striche zwischen den Chats sind mal lang, mal kurz, ohne erkennbare Logik.
- Ursache: SwiftUI beginnt den Trennstrich einer Listenzeile am ersten Text der Zeile. Bei Personen ohne Foto zeigt `PersonBild` die Initialen als Text im Kreis → Strich ab dem Kreis (lang); mit Foto ab dem Namen (kurz).
- Lösung: `ChatZeile` und `NachrichtTreffer` setzen `.alignmentGuide(.listRowSeparatorLeading)` fest auf den Textbeginn (Bild 54 pt + 12 pt bzw. 52 + 14).
- Test: Simulator-Bild `chat-liste`, am iPhone prüfen.

## 16.12.2026 – iPhone-App: Sprachnachricht läuft nach Verlassen des Chats ohne Leiste oben
- Symptom (Ferdinand am iPhone, 20:42): Sprachnachricht im Chat starten, Chat verlassen → keine Zeile oben (Web/WhatsApp zeigen sie).
- Ursache: `SprachLeiste` war seit 14.12. gebaut, die Bedingung „Chat der Nachricht ist nicht mehr offen“ las aber `ChatModell.offenerChat`, das als `@ObservationIgnored` markiert war. Beim Verlassen änderte sich nur dieser Wert → die Schicht an der Wurzel zeichnete nicht neu, die Leiste kam nie.
- Lösung: `offenerChat` beobachtet (nur bei echter Änderung setzen).
- Test: am iPhone prüfen (Abspielen braucht echten Ton; im Simulator-Vorschauweg nicht nachstellbar).

## 16.12.2026 – Tipp auf Beobachter-Mitteilung bei geschlossener App öffnet die Reise nicht (Web)
- Symptom (Analyse „Reise teilen und Rückblick mit Polarsteps vergleichen“, live v1140 nachgestellt): Ziel der Mitteilung `…/?reise=<Reise-ID>&ort=…` öffnet die Reise nicht; nach der Anmeldung kommt „Dieser Link gilt nicht mehr – frag nach einem neuen“.
- Ursache: Mitverfolgen-Link (`?reise=<Schlüssel>`) und Mitteilungsziel (`?reise=<Reise-ID>`) hießen gleich. `VLIN` in `04-konto-freunde.js` läuft vor `19c-beobachter-start.js`, nahm jeden 8–40 Zeichen langen Wert als Schlüssel (Reise-IDs `t…` haben 13), merkte ihn als `rp-vlink` und entfernte `reise=` aus der Adresse → `obsGoUrl` sah nichts, `vlCheck` fand keinen Link. Tests riefen `obsGoUrl` nur direkt auf, nie über die Adresse beim Start.
- Lösung (v1141): Neue Links `?folgen=<Schlüssel>` (`vlUrl`); `vlFromUrl` nimmt `?reise=` nur noch als Schlüssel, wenn er genau dem Format von `vlKey` entspricht (16 Zeichen ohne l/o), sonst bleibt er für `obsGoUrl`.
- Test: Klicktest „Mitteilung für Beobachter bei geschlossener App (16.12.)“ (Seite mit `?reise=<ID>&ort=` laden → Reise und Ort offen, kein `rp-vlink`; `?folgen=` wird gemerkt).


## 19.12.2026 – iPhone-App: Chat-Fotos im Verlauf unscharf, obwohl heruntergeladen
- Symptom (Ferdinand, IMG_3509): Fotos in der Chat-Blase wirken weich/verwaschen, auch wenn das große Foto schon im Vollbild geladen und auf dem Gerät abgelegt ist.
- Ursache: `AlbumRaster.kachel` (NachrichtAnsicht.swift) zeigte immer nur `DatenBild(datenURL: b.vorschau)`, also die Vorschau `th` aus der Nachricht (lange Seite 260 px, JPEG 0,6), auf 240 pt Breite = 720 px Bildschirm hochgezogen. Das große Foto (`ChatFotoAblage`/Storage) nutzte nur das Vollbild. Bei eigenen, eben gesendeten Fotos fiel es nicht auf (720-px-Bild unter dem Vorschau-Schlüssel, `merkeVorschau`), nach Neustart bzw. bei empfangenen Fotos schon.
- Lösung (iphone/chat): `AlbumKachelBild` zeigt erst die Vorschau, dann das große Foto vom Gerät (sonst einmal geladen wie das Vollbild und abgelegt), verkleinert auf 720 px (`ChatBilder.kachel`, eigener Schlüssel `k…`, Kosten im NSCache). `AlbumRaster`/`InhaltsBlase` bekommen `cid`; die Blase beim Hochladen bleibt ohne.
- Test: YovamoTests `ChatFotoAblageTests.kachelScharfVomGeraet` (Foto in der Ablage → Kachel 720 px, im Speicher).

## 19.12.2026 – iPhone-App: Knopf „Nach unten“ im Chat tut nichts
- Symptom (Ferdinand, IMG_3510): Der runde Knopf ⌄ über dem Mikrofon reagiert nicht; gewünscht zusätzlich mittig wie WhatsApp.
- Ursache: Der Knopf hing als `overlay` an der Eingabeleiste in `safeAreaBar(edge: .bottom)` und wurde per `.offset(y: -56)` über die Leiste geschoben. Er lag damit außerhalb des Rahmens der Leiste; Tipps dort erreichten die Leiste nicht, sondern gingen an den Verlauf darunter. Der UI-Test prüfte nur, dass der Knopf verschwindet, nie einen Tipp darauf.
- Lösung (iphone/chat): Knopf als `overlay(alignment: .bottom)` am Verlauf (kennt die Leiste als sicheren Bereich, steht direkt darüber, mittig); Tipp springt zur letzten Nachricht und dann ans Ende (`ganzNachUnten`). Web ebenfalls mittig.
- Test: XCUITest `ChatAblaufTests.testNachUntenKnopfMittigUndWirkt` (Knopf mittig, über der Eingabe, Tipp → Knopf weg); Klicktest „Chat: Knopf „Nach unten“ …“ prüft die Mitte.

## 19.12.2026 – iPhone-App: Leiste unten erscheint nach dem Verlassen eines Chats zu spät
- Symptom (Ferdinand): Zurück aus einem Chat zur Chat-Übersicht – die Übersicht steht erst ohne Leiste da, die Leiste kommt verspätet.
- Ursache: Das Gespräch blendet die Leiste mit `.toolbar(.hidden, for: .tabBar)` (`ohneLeiste`) aus. SwiftUI gibt sie erst frei, wenn der Zurück-Übergang (Pfeil oder Wischen) vollständig fertig ist; sie fährt also erst danach herein. UIKit (`hidesBottomBarWhenPushed`) lässt sie mit dem Übergang mitlaufen – SwiftUI-NavigationStack bietet das nicht.
- Lösung (iphone/chat): `leisteBeimZurueck()` (Chat/ChatLeisteZurueck.swift) am Gespräch und an „Neuer Chat“: beginnt der Übergang zurück zur ersten Seite des Stapels, blendet `UITabBarController.setTabBarHidden(false, animated: true)` die Leiste sofort ein; bricht das Zurückwischen ab, wird sie wieder versteckt. Nicht beim Öffnen von Chat-Info/Profil/Vollbild.
- Test: XCUITest `ChatAblaufTests.testChatOhneLeiste` (im Chat keine Leiste, nach dem Zurückwischen gleich wieder bedienbar). Den genauen Zeitpunkt im Übergang misst XCUITest nicht (wartet auf Ruhe) – am iPhone prüfen.

## 19.12.2026 – iPhone-App: Sprachnachricht zeigt „?“ statt Absenderbild, Bild liegt über Uhrzeit
- Symptom (Ferdinand, IMG_3516): Empfangene Sprachnachrichten von Ludwig: rechts ein lila Kreis mit „?“, er liegt über Uhrzeit und Mikrofon, die Blasen sind unterschiedlich breit.
- Ursache: (1) `SprachBlase` rief `PersonBild(uid:personen:groesse:)` ohne `name` auf – ohne Profilbild zeigt PersonBild die Initiale des Namens, bei leerem Namen „?“. (2) Die Welle hatte einen Balken je gespeichertem Wert (18 bis über 60): lange Nachrichten wurden breiter als die Blase erlaubt, das Bild rutschte über Welle und Uhrzeit; das Mikrofon war zusätzlich 4 pt nach links über die Uhrzeit geschoben.
- Lösung (iphone/chat): Name des Absenders wird mitgegeben (`modell.name`, sonst `personen.name`); Welle immer 30 Balken (Kern `ChatSprachWelle.angepasst`, Höchstwert je Abschnitt), alle Sprachnachrichten gleich breit; Bild 4 pt Abstand, Mikrofon nur 2 pt versetzt.
- Test: Kern `ChatSprachWelleTests` (feste Balkenzahl, Spitzen bleiben).

## 19.12.2026 – iPhone-App: „Nach unten“ wirkt nicht, solange der Verlauf noch rollt
- Symptom (Ferdinand): Der Knopf geht nur, wenn der Chat still steht.
- Ursache: `ganzNachUnten` scrollte animiert (`withAnimation … scrollTo`); während der Schwung des Verlaufs noch läuft, setzt sich der Schwung durch und das Ziel geht verloren.
- Lösung (iphone/chat): rollt der Verlauf (`rollPhase` ≠ idle), erst ohne Animation an die letzte Nachricht springen (stoppt den Schwung), danach ans Ende.
- Test: am iPhone (XCUITest tippt erst nach Ende des Schwungs).

## 19.12.2026 – Chat: beim Wischen nach links nur Haken, keine Uhrzeit
- Symptom (Ferdinand): Neben den blauen bzw. grauen Haken fehlt die Uhrzeit.
- Ursache: Die Lesezeit je Nachricht wird erst seit dem 19.12. gespeichert (`rd/{uid}.h`) und nur von Geräten mit neuer Version. Für alles davor Gelesene war keine Zeit da, die App zeigte dann bewusst nur die Haken; bei alten Nachrichten konnte außerdem der erste spätere Eintrag aus `h` als Lesezeit erscheinen.
- Lösung (v1158, iPhone iphone/chat): `rdLesezeit` / `ChatLogik.lesezeit` – ohne passenden Eintrag gilt die späteste mögliche Zeit (nächste Nachricht des Gegenübers danach bzw. Lesestelle `r`), immer der früheste Zeitpunkt ab der Sendezeit. Zugestellt ohne gespeicherte Zustellzeit bleibt ohne Uhrzeit (dazu gibt es keinen Anhaltspunkt).
- Test: „Chat: Lesebestätigungen …“ (Web), `lesemarkeImZweierChat` (Kern).

## 19.12.2026 – iPhone-App: Oberflächentest „Nach unten“ im Sammellauf dauerhaft rot
- Symptom: `testNachUntenKnopfMittigUndWirkt` scheitert in vier Sammelläufen („Tipp auf Nach unten bringt den Verlauf nicht ans Ende“), alle wartenden Zweige blockiert.
- Ursache: Seit der Änderung vom Morgen springt `ganzNachUnten` bei rollendem Verlauf einmal ohne Animation ans Ende. Der Test tippt direkt nach schnellem Wischen, der Verlauf rollt noch – der einzelne Sprung (und das eine Nachsetzen nach 0,38 s) verliert gegen den Schwung, der Verlauf bleibt oben. Auf GitHub lief der Test mit dieser Änderung nie grün.
- Lösung (iphone/chat): `ganzNachUnten` wiederholt in kurzen Schritten, bis der Verlauf steht und am Ende ist; fasst der Finger wieder an, hört es auf. Test wartet auf den Zustand (Knopf weg, bis 6 s) statt fest 2 s und prüft, dass der Verlauf unten bleibt.
- Test: `testNachUntenKnopfMittigUndWirkt`. Hier nicht übersetzbar, Prüfung im Mac-/Sammellauf.

## 19.12.2026 – iPhone-App: Tagesleiste auf der Karte scrollt nicht, Stopp bleibt blau, Verschieben anders als im Web
- Symptom (Ferdinand, IMG_3520/3521): Die geöffnete Tagesleiste (kompakter Plan) lässt sich nicht scrollen; beim Versuch wird eine Station blau umrandet angezeigt und bleibt so. Verschieben verhält sich anders als im Web.
- Ursache: (1) Jede Zeile hatte `.simultaneousGesture(DragGesture(minimumDistance: 24))` für das Wischen nach links. Seit iOS 18 blockiert ein DragGesture an Inhalten einer ScrollView deren Scrollen (Apple-Forum 760035). (2) Weil die Liste nicht scrollte, blieb der Finger liegen, nach 0,3 s griff `LongPressGesture.sequenced(before: DragGesture)` und hob die Zeile an (blauer Rand). Bricht das System diese Geste ab, ruft SwiftUI kein `onEnded` – `gehoben` blieb gesetzt, die Zeile blau. (3) Beim Ziehen hob sich die Zeile selbst und das Ziel wurde nur hellblau markiert; im Web schwebt eine Karte über dem Finger („wird Stopp n“), die anderen Einträge gleiten an der Lücke beiseite, die Liste rollt am Rand mit, Loslassen ohne Bewegung tut nichts.
- Lösung (iphone/tagesleiste): Gesten als UIKit-Erkenner (`Karte/TagesleisteGesten.swift`): Halten 0,3 s mit 8 pt Spielraum (vorher bewegt = Scrollen), Wischen nur bei klar seitlicher Bewegung nach links; Abbruch setzt zurück. Verschieben wie Web: blasser Platz, schwebende Karte 52 pt über dem Finger mit künftiger Nummer, Lücke 46 pt mit Ruhezone 10 pt (Kern `TagesleisteZiehen`), Rand-Mitrollen nach 0,28 s, herausgezogen rot „Loslassen zum Entfernen“ → Menü an der Zeile; Wischen nach links zeigt rot „Entfernen“. Neue Reihenfolge erscheint sofort.
- Test: Kern `TagesleisteZiehenTests`; XCUITest `KarteAblaufTests.testTagesleisteScrollenUndVerschieben` (Mac-/Sammellauf).

## 19.12.2026 – iPhone-App: Leiste unten kommt nach Schließen von Tagesplan (Suchen, Gemerkt) über der Karte verspätet und ruckartig
- Symptom (Ferdinand): Kartenansicht › Suchen, Tagesplan oder Gemerkt öffnen und wieder schließen – die Navigationsleiste unten erscheint sehr verspätet und unflüssig.
- Messung (Simulator auf Ferdinands Mac, Video, `-vorschau leiste`): beim Plan verschwindet die Leiste, sobald der Bereich offen ist; nach dem Wegwischen fehlt sie noch 0,32–0,36 s und ist dann schlagartig da, Suchleiste und Kartenknöpfe springen mit. Suchen und Gemerkt allein: Leiste bleibt hinter dem Bereich stehen. Weil Suchen · Gemerkt · Plan ein gemeinsamer Bereich mit Umschalter ist, reicht einmal Plan im offenen Bereich, damit es auch nach Suchen/Gemerkt auftritt. Web-App gemessen (Playwright, je Bild): Leiste immer sichtbar, wächst nach dem Schließen in 0,3 s – nicht betroffen.
- Ursache: `TagesplanSeite` hat `.ohneLeiste()` (= `.toolbar(.hidden, for: .tabBar)`, gedacht für die Seite aus Planer/Reiseseite). Im Bereich über der Karte liegt dieselbe Seite in einem Blatt; SwiftUI reicht die Ausblendung aus dem Blatt an die Leiste darunter weiter und gibt sie erst nach dem Ende des Schließens frei (wie beim Chat-Zurück). Nicht durch afe0ff3 entstanden.
- Lösung (iphone/leiste-kartenmenue): `ohneLeiste()` als Modifier, der in Bereichen von unten nichts tut (`.bereich()` setzt die Umgebung `imBlatt`) – gilt damit für alle Seiten, die in einem Blatt liegen.
- Test: XCUITest `KarteAblaufTests.testLeisteNachKartenBereichSofortDa` (Leiste steht bei offenem Bereich an ihrer Stelle, nach dem Wegwischen sofort bedienbar).

## 19.12.2026 – iPhone-App: gehaltener Stopp der Tagesleiste schwebt höher als seine Zeile
- Symptom (Ferdinand, IMG_3530/3531): Beim Gedrückthalten von „El Pollo Loco“ (Stopp 4) erscheint die Karte auf Höhe von Stopp 3, darunter klafft eine Lücke über „8 min“, der eigene Platz steht blass daneben.
- Ursache: übernommen aus dem Web: Karte 52 pt über dem Finger (KVLIFT, für das Hineinziehen von der Karte gedacht, damit der Finger den Ort nicht verdeckt) und zusätzlich 46 pt Lücke ab der Einfügestelle – samt der Etappe davor –, während der eigene Platz blass stehen blieb.
- Lösung (iphone/tagesleiste): Beim Anheben den Abstand Finger → Zeilenoberkante merken; die Karte liegt Mitte auf Zeilenmitte und folgt dem Finger. Der eigene Platz (Zeile + Etappe davor) wird leer, die anderen rücken um genau dessen Höhe hoch bzw. runter wie in iOS-Listen. Lücke nach Kartenmitte (Kern `TagesleisteZiehen.luecke`), beim Anheben = eigene Stelle, nichts bewegt sich.
- Test: `KarteAblaufTests.testTagesleisteScrollenUndVerschieben` (Halten ohne Bewegung ändert nichts, Ziehen über die Mitte des ersten Stopps).

## 19.12.2026 – iPhone-App: „Nach unten“ springt, danach ist der Verlauf etwa 5 s unruhig
- Symptom (Ferdinand): Der Knopf springt ans Ende, statt schnell hinunterzuscrollen; unten wackelt der Verlauf sekundenlang.
- Ursache: Die Korrektur vom Mittag (60b73e0) wiederholte das Ansteuern in einer Schleife mit bis zu 14 Runden. Jede Runde fuhr erst zur letzten Nachricht (`scrollTo(id:)`) und dann ans Ende (`scrollTo(edge:)`) – zwei Ziele, die ein paar Punkte auseinanderliegen. Die Schleife endete nur bei „Rest ≤ 2 Punkte und Phase idle“; traf das nicht zu, lief sie weiter und schob den Verlauf bis zu 9 s hin und her. Rollte der Verlauf beim Tippen noch, wurde ohne Animation ans Ende gesetzt = Sprung.
- Lösung (iphone/chat): rollenden Verlauf an Ort und Stelle anhalten, dann einmal weich in 0,32 s ans Ende; nachsetzen nur, wenn der Verlauf danach wirklich nicht am Ende steht (höchstens vier Anläufe, immer dasselbe Ziel). Lehre in FALLEN 9.
- Test: `testNachUntenKnopfMittigUndWirkt` prüft zusätzlich, dass der Verlauf nach dem Ankommen still steht. Hier nicht übersetzbar, Prüfung im Mac-Lauf.
- Nachtrag (Mac-Prüfung im Simulator, Stand b4672ec nicht nach main): Verlauf zuckte nach dem Ankommen noch etwa 1,5 s (sprang zwei- bis dreimal 70–100 pt zurück). Ursache: Das Ende war an `untenRest` gemessen, der Wert ist ganz unten 198 statt 0, also liefen immer alle vier Anläufe, und jedes weitere animierte `scrollTo(edge: .bottom)` springt erst zurück. Aus dem Rollen sprang er weiter, weil 40 ms nach dem Anhalten zu kurz sind. Lösung: einmal anhalten, 150 ms warten, einmal weich ans Ende, nach 450 ms einmal ohne Animation nachsetzen; das Ende hängt nicht mehr an `untenRest`. Der Test misst jetzt das Zurückspringen direkt nach dem Tipp. Offen: `untenRest` selbst (Schwellen 120/320 für den Knopf, −60 in `ueberEndeZurueck`) rechnet ganz unten 198 statt 0 – wirkt bisher nur als Schwelle, nicht geändert.
- Nachtrag 2 (Mac-Prüfung, Stand 2e1a85b nicht nach main): Zucken weg, aber der Verlauf sprang weiter in einem Bild ans Ende (aus dem Rollen 3 von 3, im Stand 1 von 3; alte Zeilen lagen etwa 0,1 s über den neuen). Ursache: Das animierte `scrollTo(edge: .bottom)` von SwiftUI ist in diesem Verlauf (LazyVStack) nicht verlässlich weich; zudem versetzte das Anhalten mit `scrollTo(y: contentOffset.y)` den Verlauf um den oberen Rand (116 pt), weil `scrollTo(y:)` ohne ihn rechnet. Die 198 im alten Abstand sind oberer plus unterer Rand (116 + 82). Lösung: Die App führt die Bewegung selbst Bild für Bild ohne Animation (0,4 s, kubisch auslaufend); am Mac 6 von 6 Mal weich und danach ruhig, je 3 im Stand und aus dem Rollen.



## 19.12.2026 – iPhone-App: gehaltener Stopp der Tagesleiste schwebt höher als seine Zeile
- Symptom (Ferdinand, IMG_3530/3531): Beim Gedrückthalten von „El Pollo Loco“ (Stopp 4) erscheint die Karte auf Höhe von Stopp 3, darunter klafft eine Lücke über „8 min“, der eigene Platz steht blass daneben.
- Ursache: übernommen aus dem Web: Karte 52 pt über dem Finger (KVLIFT, für das Hineinziehen von der Karte gedacht, damit der Finger den Ort nicht verdeckt) und zusätzlich 46 pt Lücke ab der Einfügestelle – samt der Etappe davor –, während der eigene Platz blass stehen blieb.
- Lösung (iphone/tagesleiste): Beim Anheben den Abstand Finger → Zeilenoberkante merken; die Karte liegt Mitte auf Zeilenmitte und folgt dem Finger. Der eigene Platz (Zeile + Etappe davor) wird leer, die anderen rücken um genau dessen Höhe hoch bzw. runter wie in iOS-Listen. Lücke nach Kartenmitte (Kern `TagesleisteZiehen.luecke`), beim Anheben = eigene Stelle, nichts bewegt sich.
- Test: `KarteAblaufTests.testTagesleisteScrollenUndVerschieben` (Halten ohne Bewegung ändert nichts, Ziehen über die Mitte des ersten Stopps).

## 19.12.2026 – Tagesleiste: angehobener Stopp zeigt „wird Stopp 8“, obwohl er noch Stopp 7 ist (Web und iPhone)
- Symptom (Ferdinand, IMG_3540): Grand Central Market (Stopp 7) angehoben → Kreis und Text „8 / wird Stopp 8“, ohne Verschieben.
- Ursache: Die künftige Nummer war „Lücke + 1“, die Lücke zählt alle Einträge davor – auch den Platzhalter „Mittagessen“, der in der Leiste keine Nummer trägt (Web `kvDropHint` nt = g + 1, iPhone `(luecke ?? 0) + 1`).
- Lösung: Nummer wie die Zeilen zählen (Platzhalter und Unterkünfte nicht): Web `kvNoAt` (v1168), iPhone Kern `TagesleisteZiehen.nummer` (iphone/tagesleiste). Wird ein Platzhalter gezogen, zeigt die Karte keine Nummer („Umsortieren“).
- Test: „Tagesleiste: künftige Stopp-Nummer beim Anheben zählt Platzhalter nicht mit …“ (Web), Kern `nummerZaehltPlatzhalterNicht`.

## 19.12.2026 – iPhone-App: „Nach unten“ am Gerät unflüssig
- Symptom (Ferdinand, am iPhone): Das Runterscrollen mit dem Knopf ist sehr unflüssig; soll sein wie bei WhatsApp.
- Ursache: Die App führte die Bewegung selbst in einer 8-ms-Schleife mit SwiftUI-`scrollTo(y:)`. Die Schleife läuft nicht im Takt des Bildschirms (bis 120 Bilder/s), und jeder Schritt legt den ganzen SwiftUI-Verlauf neu aus. Im Simulator fiel das nicht auf.
- Recherche: SwiftUI bietet keine verlässliche fertige Bewegung – `scrollTo` wirkt nicht, solange der Verlauf rollt (Apple-Techniker im Entwicklerforum, developer.apple.com/forums/thread/838588), und sprang hier im LazyVStack. Die fertige Apple-Funktion ist UIKit: `UIScrollView.setContentOffset(_:animated:)` („animate the transition at a constant velocity“) und `stopScrollingAndZooming()` zum Anhalten des Schwungs (ab iOS 17.4). Zu WhatsApp gibt es keine offizielle Beschreibung der Bewegung; WhatsApp ist eine UIKit-App, die Systembewegung von UIKit ist das, was man dort sieht.
- Lösung (iphone/chat): UIScrollView hinter dem SwiftUI-Verlauf merken (`RollFinder`) und direkt ansteuern: Schwung anhalten, bei mehr als drei Bildschirmen Strecke ohne Bewegung bis 1,5 Bildschirme vor das Ende, dann gleitet das System ans Ende. Die Schleife bleibt nur als Ersatz, falls die UIScrollView nicht gefunden wird.
- Test: `testNachUntenKnopfMittigUndWirkt` (Ende erreicht, kein Zurückspringen, Stillstand). Flüssigkeit am Gerät prüft Ferdinand.
- Nachtrag (Mac-Messung, Stand e550228 nicht nach main): Aus dem Rollen wirkte der Tipp in 3 von 4 Fällen nicht – die Abfrage `isDragging` ist beim Ausrollen weiter wahr (gemessen 9 von 9), darum nur noch `isTracking`. Im Stand hielt der Verlauf 84–175 pt vor dem Ende etwa 0,15 s an, weil die geschätzte Inhaltshöhe unterwegs wächst und erst nach 420 ms nachgesehen wurde; jetzt wird alle 16 ms geprüft und beim Erreichen sofort weitergeglitten (höchstens dreimal). Bekannt: bei sehr weiter Strecke landet das Versetzen wegen der Höhenschätzung näher am Ende als geplant (Sprung, dann kurzes Gleiten).

## 20.12.2026 – iPhone-App: gewählter Tag springt nach Reiterwechsel zurück
- Symptom (Ferdinand, iPhone 18 Pro): Auf der Karte einen Tag wählen, über die Leiste aufs Profil, zurück auf die Karte – der Tag springt immer auf denselben Tag (heute bzw. Starttag). Soll bleiben, egal wovon man zurückkommt.
- Ursache: Die Kartenseite startet die Reise in `.task(id: kopf?.id) { reiseStarten() }`. SwiftUI bricht `.task` beim Verschwinden ab und startet sie bei jedem Erscheinen neu – auch im `TabView`, wenn man nur den Reiter wechselt, und beim Zurückkehren aus einer Seite im eigenen Stapel. `reiseStarten` setzte dabei `tag = nil` und danach `tag = startTag(k)`, also den heutigen Tag. Die Web-App war nicht betroffen (Tag `cur` bleibt beim Seitenwechsel stehen, jetzt per Test belegt).
- Lösung (iphone/karte-tag-behalten): `reiseStarten` merkt sich die Reise (`gestartetFuer`) und läuft bei erneutem Erscheinen derselben Reise nicht noch einmal; Tag, Auswahl und Modell bleiben. Eine andere Reise startet wie bisher.
- Test: Oberflächentest `KarteAblaufTests.testGewaehlterTagBleibtNachReiterwechsel` (Alle Tage wählen, Profil/Chats/Entdecken und zurück), Web „Kartenansicht: gewählter Tag bleibt nach Wechsel über die Leiste“.

## 20.12.2026 – iPhone: „Zu Favoriten hinzugefügt“ erst nach dem Verlassen des Chats
- Symptom (Ferdinand): Im Chat Favorit setzen (Chat-Info-Kreis oder ⋯), beim Zurück zur Übersicht erscheint dort das Pop-up „Zu Favoriten hinzugefügt“.
- Ursache: `ChatModell.favorisieren` setzt immer `modell.hinweis`; angezeigt wird der nur als Alert in `ChatSeite` (Übersicht). Im geöffneten Chat sieht man ihn nicht, er wartet bis zum Zurück.
- Lösung (iphone/chat-kopf): `favorisieren(_:_:hinweisen:)`, aus dem Chat mit `hinweisen: false` – dort zeigt der Kreis (blau/Stern) den Zustand. Halten-Menü in der Übersicht meldet weiter.
- Test: Mac-Prüfer (Chat-Info › Favorit, zurück zur Übersicht, kein Alert).

## 20.12.2026 – iPhone-App: Tagesleiste nach links wischen öffnet den kompakten Plan statt einzuklappen
- Symptom (Mac-Prüflauf, `KarteAblaufTests.testTagesleisteEinklappenUndAusklappen`, Bild tagesleiste-eingeklappt): Nach dem Wischen nach links ist der kompakte Plan offen und keine Punktlinie zu sehen.
- Ursache: Die Linie folgt beim Wischen dem Finger (`offset`). Der Kreis-Knopf bleibt dadurch unter dem Finger, SwiftUI zählt das Loslassen als Tipp und öffnet den Plan; die eingeklappte Punktlinie liegt dann unsichtbar unter dem offenen Plan. Die Web-App ist nicht betroffen (kein `click` nach einem Zug, zusätzlich Sperre `kvSwT`, Test prüft „Plan bleibt zu“).
- Lösung (iphone/tagesleiste-einklappen): `WischSperre` – während eines seitlichen Zugs und 0,45 s danach zählen Tipps auf Kreise, Stapel und „+“ nicht (Plan öffnen, Ort zeigen, Hinzufügen).
- Test: Oberflächentest prüft nach dem Wischen, dass „kplan-name“ fehlt und die Punktlinie da ist.
- Test: Oberflächentest `ChatAblaufTests.testFavoritImChatOhneSpaetenHinweis` (Chat-Info › Favorit an/aus, zurück zur Übersicht, kein Alert).

## 20.12.2026 – iPhone: Kreis „Favorit“ schaltet erst nach der Server-Meldung um
- Symptom (Mac-Prüfer, testFavoritImChatOhneSpaetenHinweis rot): Tipp auf den Kreis „Favorit“ in der Chat-Info ändert ihn nicht (bleibt „aus“), in der App erst nach der Firestore-Rückmeldung.
- Ursache: `ChatModell.einstellen` übernimmt Änderungen „sofort anzeigen“ nur für bekannte Felder; `fav` fehlte (beim Bau von Favoriten am 19.12. nicht ergänzt) – ohne Firebase (Vorschau/Tests) schaltet er nie.
- Lösung: `case "fav": e.favorit = (v as? Bool) ?? false` im Sofort-Block.
- Test: `ChatAblaufTests.testFavoritImChatOhneSpaetenHinweis`.

## 20.12.2026 – iPhone: Entdecken-Vollbild öffnen/schließen verschiebt den Beitrag
- Symptom (Ferdinand, IMG_3577/IMG_3578): Im Vollbild beginnt der Beitrag erst in der Mitte, oben scheint der vorige mit Person/Nachweis durch, × und 1/3 sitzen mitten im Bild. Nach dem Schließen ist das Foto oben abgeschnitten, darunter schwarz, der nächste Beitrag schon im Bild.
- Ursache: Vollbild an/aus ändert die Höhe des seitenweise einrastenden ScrollViews (jede Seite = Feldhöhe). Der Versatz bleibt dabei in alten Punkten (Index × alte Höhe), passt also nicht mehr zu den neuen Seiten. Das `scrollTo` im `onChange` der Höhe lief vor dem Neu-Layout (der Wechsel war animiert) und wirkte nicht; zusätzlich sprang `aktuell` (scrollPosition) auf den vorigen Beitrag. Web nicht betroffen (`dcFs` setzt `scrollTop = i·Höhe` nach dem Klassenwechsel, Test prüft das).
- Lösung (iphone/entdecken-vollbild): angetippten Beitrag merken (`vollbildZiel`), Wechsel ohne Animation, `scrollPosition(id:anchor: .top)`, `scrollTo` sofort, nach dem nächsten Layout und 0,15 s später, immer ohne Bewegung. Regel docs/FALLEN.md 6.
- Test: `ProfilAblaufTests.testEntdeckenVollbildScrollen` prüft × oben, Name im Bild, nach dem Schließen nur eine Karte im Bild unter der Auswahl.

## 20.12.2026 – iPhone: × im Entdecken-Vollbild meldet 34 statt 44 pt (Mac-Prüflauf)
- Symptom: `testEntdeckenVollbildScrollen` rot, „× im Vollbild kleiner als 44 pt“ (gemessen 34); im Bild ist das × richtig groß.
- Ursache: Seit dem Wechsel ohne Animation (791e58ee) behält der Bedienungshilfen-Rahmen des Knopfs nach dem Größenwechsel die alte Größe.
- Lösung (iphone/entdecken-vollbild, Vorschlag Mac-Prüfer): `.id(vollbild)` am Knopf, SwiftUI legt ihn je Zustand neu an; `contentTransition` entfernt. Regel docs/FALLEN.md 6.
- Test: derselbe Oberflächentest, auf dem Mac mit dieser Zeile grün.

## 20.12.2026 – iPhone: Kopf der Bereiche von unten grau abgesetzt, Inhalt weiß (harte Kante)
- Symptom (Ferdinand, IMG_3581–3583): Reise-Menü, Karten-Menü und ÖPNV zeigen einen grauen Kopf über weißem Inhalt mit harter Kante; die weißen Blöcke sind nicht mehr zu sehen, im ÖPNV-Bereich klebt „Verkehrsmittel“ am Kopf und „Alle · Keine“ wirken verrutscht.
- Ursache: Seit dem ÖPNV-Stil (iphone/blatt-stil, 20.12.) setzt `BlattGrund` `.scrollContentBackground(.visible)` für das ganze Blatt, damit Listen grau-weiß zeichnen. Das gilt über die Umgebung auch für einfache `ScrollView`s: sie malen einen eigenen weißen Grund über das Grau. Kopf und Fußknopf liegen außerhalb und bleiben grau. Belegt an den Ablauf-Bildern: `oepnv-filter.png` vom 16.12. Rand grau (242,242,247), vom 20.12. weiß (255,255,255).
- Lösung: alle 110 `ScrollView`s der App mit `.scrollGrundAus()`; unter einem `BereichKopf` und im Reise-Menü `.weicheKante()` (Wahl A: Inhalt läuft beim Scrollen weich aus). ÖPNV-Bereich: Abstand über der Überschrift, „Alle · Keine“ in der Zeile der Überschrift, wenn kein Hinweistext da ist.
- Test: `BlattGrundTests.jedeScrollViewOhneEigenenGrund`, `KarteAblaufTests.testKartenMenueFilterBereich`.

## 20.12.2026 – iPhone: Reise-Einstellungen stürzen in der Vorschau ab (Mac-Prüflauf)
- Symptom: `testReiseMenueSeiteZurueckMenueSofortDa` rot, Absturz sobald die Einstellungen aus dem Reise-Menü öffnen.
- Ursache: `MitverfolgenAnfragen.starten()` (beim Erscheinen von `ReiseEinstellungen`) rief `Auth.auth()` vor der Prüfung `FirebaseStart.an` auf; in der Vorschau ist Firebase nicht gestartet. Bisher öffnete kein Oberflächentest die Einstellungen.
- Lösung (iphone/menue-zurueck, c546aa5): Prüfung zuerst, ebenso in `MitverfolgenSeite.ich`. Regel docs/FALLEN.md 8.
- Test: derselbe Oberflächentest im Sammellauf.

## 20.12.2026 – Web: Planer, Zeile „Nacht n–m · noch keine Unterkunft · Suchen“ am Ziel tut nichts
- Symptom: Tipp auf die offene Unterkunft-Zeile eines Ziels im Planer (Reisefaden) öffnet nichts. Beim Bau von „Nacht für Nacht“ gefunden.
- Ursache: `plstay` rief `stayOpen({f, t})` ohne Ort auf; `stayOpen` kennt nur `hid`/`pid`/`poi`/`pt` und kehrte still zurück.
- Lösung (v1204): Die Zeilen öffnen den Bereich „Unterkunft in <Ziel>“ (`stayZOpen`), offene Nächte sind vorgewählt.
- Test: „Unterkunft je Ziel „Nacht für Nacht“ …“.

## 20.12.2026 – iPhone: Chat mit einer Person (Hannah_Zimmermann) lässt sich nicht öffnen, App friert ein
- Symptom: Tipp auf den Chat (Kreis oder Zeile) → App hängt, iOS beendet sie. Auch vom Home-Bildschirm, nicht nur aus Xcode. Nur dieser eine Chat.
- Ursache: Vier Absturzberichte vom iPhone 18 Pro (18:16, 21:31, 21:31, 21:34, Watchdog 0x8BADF00D): Haupt-Thread jedes Mal in `GespraechAnsicht.body` → `ChatGeteilt.init` → `NSDataDetector`. Das Ziel „Alle Medien“ (`.navigationDestination(isPresented:)`, seit 18.12. 95b63e9f) berechnete `ChatGeteilt` samt Link-Suche über alle Texte bei jedem Neuaufbau des Chats, auch geschlossen; dazu die Suche im Chat. In diesem Chat stehen offenbar sehr lange Texte bzw. ein langer Verlauf → Sekunden je Neuaufbau.
- Lösung (iphone/chat-haenger): `ChatGeteilt` als Klasse mit `lazy`-Teilen, Erzeugen filtert nur; Ziel „Alle Medien“ als eigene Ansicht `AlleMedienZiel` (rechnet erst beim Erscheinen); Suche nur mit `ChatGeteilt.sichtbar`; Chat-Info nutzt Zwischenspeicher `ChatGeteilt.fuer`; Link-Suche je Text höchstens 20 000 Zeichen. Regel docs/FALLEN.md 9.
- Test: `YovamoTests/ChatGeteiltTests` (3 000 Nachrichten + 2-MB-Text: 50 Neuaufbauten < 1 s).

## 20.12.2026 – Klicktest „Effekte … Wisch-Fläche färbt sich gedämpft“ lokal rot (rgba(194,89,80,.906))
- Symptom: Der Test meldet für die Wisch-Fläche die Farbe rgba(194, 89, 80, 0.906) statt rgb(196, 88, 79). Vermutet wurde das neue Einklappen der Tagesleiste.
- Ursache: Kein App-Fehler und nicht die Tagesleiste (deren Änderung betrifft nur `.kvline`/`.kv-mini`). Der Test las die Farbe nach festen 350 ms; der Farbübergang der Fläche dauert 0,22 s und war auf einem ausgelasteten Rechner noch nicht fertig – der Wert liegt genau zwischen Grau und dem gedämpften Rot. Auf aktuellem main dreimal nacheinander grün.
- Lösung: Der Test wartet gezielt, bis der Übergang fertig ist und die Zielfarbe steht (statt fester Wartezeit).

## 20.12.2026 – iPhone: Chat mit Hannah_Zimmermann hängt weiter (nach Fix 43555006)
- Symptom: Stand d9333bb9 auf dem iPhone, Chat öffnet weiter nicht; App muss aus dem Multitasking beendet werden.
- Ursache: Vier neue Berichte (23:13–23:17, Bau 6D3510E0 = neuer Stand): ChatGeteilt/NSDataDetector ist weg, jetzt hängt das erste Layout beim Hereinschieben (`_UINavigationParallaxTransition` → SwiftUI-Layout → `AG::Subgraph::update`, Zeilen aus `GespraechAnsicht.nachrichtZeile` werden ständig neu gebaut). Ablage auf dem iPhone: Hannahs Chat hat 537 gespeicherte Nachrichten (alle anderen ≤ 26); seit dem Speicherkonzept 17.12. kamen sie beim Öffnen alle auf einmal in den Verlauf. Daten selbst sauber (keine doppelten IDs/Zeiten, Texte ≤ 261 Zeichen).
- Lösung (iphone/chat-langer-verlauf): beim Öffnen nur die neuesten 100 (`ChatLogik.beimOeffnen`), Rest als Reserve fürs Hochscrollen; Suche im Chat über Reserve + Verlauf, Sprung lädt vorher nach. Regel docs/FALLEN.md 9.
- Test: Kern `ChatOeffnenTests`, Oberflächentest `ChatAblaufTests.testLangerVerlaufOeffnet` (550 Nachrichten).

## 21.12.2026 – iPhone-Oberflächentests im GitHub-Sammellauf immer rot (Karte/Entdecken), am Mac grün
- Symptom: In jedem Sammellauf seit ~19.12. rot: `testKartenBereichRastetGrossUndHalbhochEin`, `testKartenBereichXObenRechts` („gemerkt: Bereich öffnet nicht“), `testEntdeckenVollbildScrollen` („× kleiner als 44 pt“, 14 pt), `testTagesleisteWischenOhneMenue` („Meldung ohne Rückgängig“).
- Ursache: Aufnahme + Tipp-Ereignis im Bilder-Zweig `ablauf-bilder-sammellauf`: der Tipp auf „Gemerkt“ (Mitte des Bedienelements, 274,2/754,9) lag genau in der Lücke zwischen Lesezeichen-Symbol (bis x 274,0) und Zahl (ab x 274,7) – bei `.buttonStyle(.plain)` ist nur das Gezeichnete antippbar, nicht der 40×48-Rahmen. Am Mac-Simulator (anderes Gerät) traf die Mitte das Symbol. Entdecken-×: gleiche Ursache (Knopf nur so groß wie das ×). Tagesleiste: Abfragen im GitHub-Simulator so langsam, dass die Meldung (7 s) vor dem Tipp auf „Rückgängig“ verschwand.
- Lösung (iphone/tests-stabil): `.contentShape` für Gemerkt, Tagebuch und Vollbild-× (ganze Fläche antippbar, auch am iPhone); Test sucht und tippt „Rückgängig“ zuerst. Regel docs/FALLEN.md 4.

## 25.12.2026 – Chat stand 12 px zu weit links (Web, v1226)
- Symptom: Nach dem Antippen der Eingabe und dem Sprung zu einer zitierten Nachricht war der ganze Chat samt Kopf und Eingabeleiste um 12 px nach links gerutscht und blieb so (Durchklicken der Live-Seite im iPhone-Format).
- Ursache: `#chView` ist mit `overflow:hidden` begrenzt, der Inhalt ist aber 12 px breiter; der Browser schiebt solche Behälter trotzdem, um ein Element zu zeigen. Der Wächter setzte nur `scrollTop` zurück.
- Lösung: Der Wächter setzt auch `scrollLeft` auf 0. Test „Chat-Fläche rutscht nie seitlich“.

## 25.12.2026 – Klicktest „Seitenwischen“ rot im Volllauf (35c8f17)
- Ursache: kein App-Fehler. Auf dem ausgelasteten Prüfrechner kamen die Fingerbewegungen so langsam an, dass zu Recht kein Schwung gemessen wurde (mit 12-facher Bremse nachgestellt).
- Lösung: Test schickt beide Wische mit festen Zeitstempeln.

## 25.12.2026 – iPhone-Chat, Nachtprüfung Teil 2 (Durchsicht der Nebenseiten, am Gerät nicht nachgestellt)
- „Tipps holen“: Ging die Nachricht an einen Freund nicht raus und man tippte noch einmal auf Senden, bekamen alle anderen sie doppelt. Jetzt geht sie nur noch an die, die sie nicht bekommen haben; blockierte Personen stehen nicht mehr zur Wahl.
- Online-Punkt und Haken in der Übersicht: Nach einem Lesefehler (z. B. Status beim Gegenüber gerade aus) blieb die Person bis zum Neustart der App ohne Status, weil der tote Horcher seinen Platz behielt. Jetzt wird er freigegeben und beim nächsten Öffnen neu verbunden; beim Kontowechsel wird alles beendet.
- Chat-Design: Nach dem Wechsel des eigenen Hintergrundfotos blieb das alte stehen; ein nicht ladbares Foto gab keine Meldung; Foto wurde dreifach zu groß gezeichnet.
- Neue Abstimmung: Entfernen der letzten Antwortzeile konnte abstürzen (Zugriff hinter dem Ende der Liste).

## 25.12.2026 – iPhone-Chat, Nachtprüfung Teil 3 (eigene Korrekturen gegengelesen, Rest durchgesehen; am Gerät nicht nachgestellt)
- Meldungen aus dem offenen Chat (weitergeleitet, Nachricht nicht mehr da, Einmalansicht schon geöffnet, Aufnahme nach 2 Minuten gesendet) erschienen erst beim Zurückgehen in die Übersicht. Jetzt dort, wo man gerade ist (`ChatMeldung`).
- Entwurf: Text gesendet und den Chat innerhalb von 0,6 s verlassen → der gesendete Text blieb auf dem Gerät gespeichert und stand nach dem Neustart wieder im Feld. Test: `gesendeterTextBleibtNichtAlsEntwurf`.
- „Für alle löschen“ bei älteren Nachrichten (vor den neuesten 100): Auf dem eigenen iPhone kam der alte Inhalt beim nächsten Öffnen aus der Ablage zurück. Jetzt wird die Ablage mitgeschrieben; lehnt der Server ab, steht die Nachricht wieder da und es gibt eine Meldung.
- Sprachnachricht: Startete die Aufnahme nicht, blieb die Tonsitzung an (Musik anderer Apps blieb stumm). „Nicht mehr blockieren“ meldet jetzt einen Fehler.
## 25.12.2026 – Chat (Web), Nachtprüfung Teil 3 (v1227)
- Plus › Ort/Foto: Doppeltipp schickte alles zweimal, solange das Vorschaubild lud; nach einem Chatwechsel in dieser Zeit ging es in den falschen Chat. Jetzt einmal und nur in den Chat, in dem getippt wurde (`cxSendOnce`).
- Plus › Kontakt: Dieselbe Suche fand beim zweiten Öffnen niemanden mehr (gemerktes Suchwort nicht zurückgesetzt).
- Filter auf eine Freundesgruppe, die inzwischen gelöscht ist: Übersicht blieb leer, ohne sichtbaren Filter. Neue Gruppe: Freundesgruppe wählen hält jetzt die Höchstzahl ein.
- Test: „Messenger-Prüfung: Doppeltipp auf Ort/Foto …“ (vorher rot: Ort zweimal geschickt).

## 25.12.2026 – Chat (Web), Nachtprüfung Teil 4 (v1228)
- Fotoansicht: Eine wieder entfernte Reaktion blieb unten markiert, sobald der Server den Verlauf neu geliefert hatte (Ansicht hielt die alten Nachrichten-Objekte). Test: „Messenger-Prüfung: Reaktion in der Fotoansicht …“ (vorher rot).
- Online-Punkt in der Übersicht: Nach einem Lesefehler blieb die Person bis zum Neuladen ohne Punkt (wie iPhone Teil 2). Jetzt nach 5 Minuten beim nächsten Abgleich neu.
- Chat-Design: nicht ladbares Hintergrundfoto gab keine Meldung.

## 25.12.2026 – Chat (Web), Nachtprüfung Teil 5 (v1229)
- Gelesen, ohne hinzusehen: War ein Chat offen und die App nicht zu sehen (anderer Tab, Bildschirm gesperrt), setzte jede neue Nachricht sofort die Lesestelle. Die andere Person bekam blaue Haken, die eigene Zahl und die Push-Mitteilung verschwanden. Jetzt nur bei sichtbarer App (`chSeen`), beim Zurückkommen nachgeholt. Die iPhone-App machte es schon richtig.
- Chat-Liste, Stumm/Ausgeblendet, Lesestellen und Namen blieben nach einem Lesefehler von Firestore bis zum Neuladen stehen; auch Herunterziehen half nicht, weil der tote Horcher noch als angemeldet galt. Jetzt höchstens fünf neue Versuche mit wachsendem Abstand (`fbNeu`).
- Lesezeiten: War die eigene Liste ohne Netz nicht zu holen, überschrieb das Lesen sie mit der reinen Lesestelle, alle früheren Uhrzeiten waren weg. Jetzt wird nur ergänzt (merge). iPhone genauso behoben.
- Test: „Messenger-Prüfung: offener Chat gilt nur bei sichtbarer App als gelesen …“

## 25.12.2026 – Chat (iPhone), Nachtprüfung Teil 5 (per Durchsicht gefunden, nicht am Gerät nachgestellt)
- Antwort aus der Mitteilung: Die geteilte Lesestelle `rd` fehlte. Der Chat galt danach als gelesen, beim Öffnen schrieb sie niemand mehr, die andere Person behielt graue Haken. Jetzt mitgeschrieben (merge).
- Antwort aus der Mitteilung scheitert: Der Text war weg. Jetzt liegt er als Entwurf im Chat.
- Abmelden: Zahl am App-Symbol und Mitteilungen des alten Kontos blieben stehen; ohne Netz blieb das Gerät bei Apple angemeldet. Jetzt räumt `PushAufraeumen.abgemeldet` auf und das Gerät meldet sich bei Apple ab.
- Zahl am Symbol: kurz nach dem Start zählte jeder Chat als ungelesen, bis die Lesestellen geladen waren.
- Gruppe anlegen brach ab, wenn sich eine Person nicht hinzufügen ließ (wie Web v1230).
- Schnellantwort im Hinweis-Banner: ließ den Chat bei der anderen Person ungelesen (graue Haken), und eine angefangene Antwort war nach 20 s ohne Eingabe oder beim Wegwischen weg. Jetzt gilt der Chat als gelesen, das Banner bleibt bei angefangenem Text stehen, Wegwischen legt ihn als Entwurf in den Chat.
- Nachricht aus dem Funkloch trug die Uhrzeit vom Tippen: hatte die andere Person inzwischen gelesen, kam sie dort ohne Zähler und mit blauen Haken an. Jetzt zählt der Zeitpunkt des Rausgehens (`spaetRaus`, wie Web `chSpaet`, dort mit zwei Sitzungen nachgestellt).
- Runde Knöpfe im Chat reagierten nur auf dem dünnen Symbol, nicht auf der ganzen Fläche (`.buttonStyle(.plain)` ohne `contentShape`): „Nach unten“, „Fixiert“, Zurück in der Fotoansicht und rund 20 weitere. Beleg: Bilder des Nachtlaufs, der Tipp auf die Mitte geht durch; dieselbe Ursache wie bei „Gemerkt“ am 21.12. Jetzt `FlaechenStil`. Der nächste GitHub-Lauf muss es bestätigen.
- Halten-Menü: bei sehr großer Schrift abgeschnitten; VoiceOver las den Verlauf dahinter und jede Zeile doppelt vor.
- Sprachnachricht: Nach einem Anruf mittendrin zeigte die Blase weiter „läuft“; beim Abziehen der Kopfhörer lief sie laut über den Lautsprecher weiter. Jetzt hält sie in beiden Fällen an derselben Stelle an.

## 25.12.2026 – Chat (iPhone), Nachtprüfung Teil 6 (per Durchsicht gefunden, nicht am Gerät nachgestellt)
- Einmal-Foto: Wer die Ansicht bei langsamem Netz schloss, bevor das Foto geladen war, bekam es nie zu sehen, trotzdem galt es als geöffnet und war verloren (der Ladevorgang lief nach dem Schließen weiter und trug „geöffnet“ ein). Jetzt bricht `laden()` nach dem Schließen ab, das Foto bleibt ungeöffnet.
- Hinweis bei neuem Foto: „Foto · Foto“ bzw. „Foto · 3 Fotos“; in der Übersicht trugen Kontakt, PDF, Reise und Tag die Ortsnadel (wie Web v1237).

## 25.12.2026 – Chat (Web), Nachtprüfung Teil 6 (v1230)
- Plus-Bereich, PDF-Karte, Kontakt, geteilte Reise, Einmal-Ziffer: 16 Schriftangaben waren unwirksam (`font: … var(--f-ui,inherit)`, `inherit` ist in der Kurzform nicht erlaubt und `--f-ui` gab es nie). Sichtbar: „PDF“ ragte aus dem Symbol, Suchfeld unter 16 px (Safari zoomt beim Antippen). Jetzt `var(--f-body)`.
- Gruppe anlegen: Ließ sich eine Person nicht hinzufügen, brach das Anlegen ab und meldete „nicht erstellt“, obwohl die Gruppe halb fertig in der Liste stand. Jetzt entsteht sie mit den übrigen und nennt, wer fehlt.
- Entfernen/Verlassen nahm die Mitgliederliste von vor der Rückfrage; ging währenddessen jemand, lehnte der Server ab.
- Test: „Messenger-Prüfung: Schriftgrößen im Plus-Bereich …“

## 25.12.2026 – Chat (Web), Nachtprüfung Teil 7 (v1231)
- Wer in einem Chat weit zurückgeblättert hatte, bekam danach bei jedem Öffnen und jeder neuen Nachricht den ganzen geladenen Verlauf neu gezeichnet (1.500 Nachrichten: rund 200 ms je Zeichnen am Rechner, am Handy deutlich mehr). Jetzt behält der Chat beim nächsten Öffnen die neuesten 100 bzw. alles ab der ersten ungelesenen (`chKurz`). Test: „weit zurückgeblätterter Chat …“.

## 25.12.2026 – Chat (Web), Nachtprüfung Teil 8 (v1232)
- Festgestellte Sprachaufnahme: Bei einem Anruf oder beim Wechsel aus der App lief die Uhr weiter; nach 2 Minuten ging die Aufnahme ungefragt raus, sofort beim Zurückkommen. Jetzt hält sie an (`vrHalt`), das Mikrofon wird frei, Senden oder Verwerfen entscheidet die Person; die Dauer zählt die Unterbrechung nicht mit.
- Roter Aufnahmepunkt lag seit 17.12. am Rand der Leiste statt neben der Zeit, und der Punkt an der Abspielstelle blinkte: zwei Regeln für `.ch-vdot`. Die Aufnahme heißt jetzt `.ch-vrdot`.
- Test: „Messenger-Prüfung: unterbrochene Aufnahme …“ (mit nachgebautem Mikrofon; echter Anruf nicht nachgestellt).

## 25.12.2026 – Chat (iPhone), Nachtprüfung Teil 4
- Nach einem Lesefehler von Firestore standen Chat-Liste, Stumm/Archiv und Lesestellen, bis man die Chat-Seite neu öffnete; dabei war die Liste kurz leer. Jetzt neue Anmeldung mit wachsendem Abstand (`ChatModell.neuVerbinden`), die Liste bleibt stehen. Nicht am Gerät nachgestellt.
- Lesezeiten: ohne Netz überschrieb das Lesen die eigene Liste (`setData` ohne `merge`), wie im Web (dort im Test nachgestellt).

- Schnellantwort im Banner (v1233): Die Lesezeit der beantworteten Nachricht fehlte, weil der Chat erst nach dem Senden als gelesen galt. Jetzt vorher.
- Suche im Chat (v1233): Ein Treffer in einer Blase mit Foto oder Zitat ersetzte den ganzen Inhalt durch den Text, Foto, Zitat und Uhrzeit verschwanden bis zum nächsten Treffer. Kam eine neue Nachricht, war die Markierung weg. Jetzt markiert `chsMark` nur das Wort. Test: „Suche im Chat lässt Foto … stehen“.
- Suche im Chat (v1234): Die Suchen-Taste und der Kalender sprangen im langen Verlauf nicht zum Treffer, der Chat blieb am Ende stehen (Schließen der Tastatur setzte die Lage danach neu). Jetzt erst Tastatur zu, dann springen (`chsBlur`).

## 25.12.2026 – Chat (Web), Nachtprüfung Teil 9 (v1235, v1236), mit zwei Sitzungen gegen Firestore-Emulator und echte Regeln nachgestellt
- Nachricht aus dem Funkloch trug die Uhrzeit vom Tippen. Hatte die andere Person inzwischen gelesen, kam sie dort ohne Zähler an und zeigte sofort blaue Haken, obwohl niemand sie gesehen hatte; die Übersicht sprang auf einen älteren Stand zurück. Jetzt setzt `chSpaet` nach später Bestätigung (ab 8 s) den Zeitpunkt des Rausgehens. Rest: Wird die App im Funkloch beendet, bleibt die alte Uhrzeit.
- Fotos aus dem Chat weiterleiten, teilen, kopieren, in die Story oder als Profilbild (v1236): scheiterte mit „atob …“ bzw. „Foto nicht verfügbar“, sobald das Foto aus Storage geladen war (alle Fotos anderer und eigene nach einem Neustart). Ursache: `d2blob` erwartet data:, `spLoad` liefert blob:. Jetzt `chAlDaten`. Seit der Umstellung der Chat-Fotos auf Storage.
- Aus der offenen Gruppe entfernt oder die Person selbst blockiert (v1236): Eingabe blieb stehen, Senden endete mit „keine Berechtigung“. Jetzt steht der Grund statt der Eingabe (`chRausUpd`, `chBlkUpd`), wie am iPhone; nach Wiederaufnahme lädt der Verlauf von selbst.
- Hinweis bei neuer Nachricht (v1237): Bei Fotos stand „Foto · Foto“ bzw. „Foto · 3 Fotos“; Kontakt, PDF, Reise und Tag trugen dort und in der Übersicht die Ortsnadel. Jetzt `chLastIc` mit passendem Symbol.
- PDF (v1237): Wer ein großes PDF schloss und ein zweites öffnete, sah nach dem späten Laden das erste und teilte das falsche Dokument. Jetzt wird ein spätes Ergebnis verworfen.
- Gelöschtes Konto (v1238): Im Kopf stand unter „Gelöschter Nutzer“ weiter „online“ bzw. „zuletzt online …“, in der Übersicht der grüne Punkt (der Eintrag in `pres` überlebt das Löschen). Jetzt ausgeblendet (`chGone`).
- Ortskarte im Chat (v1239): Mit vier Knöpfen (Merken, Einplanen, Lesezeichen, Karte) ragte der Kartenknopf über den Rand und war abgeschnitten. Jetzt breitere Karte und Umbruch auf schmalen Geräten.
- Hinweis-Banner (v1239): Öffnete man den Chat im Moment, in dem die Nachricht kam, lag der Hinweis 5 s über dem offenen Chat. Jetzt erscheint er dann nicht.
- Konto ohne Reise (v1240): Der `body` trägt dann selbst die Klasse `notrip`; die Regeln des Leer-Kastens (`.notrip p`, `.notrip .btn`, `display:grid`, Innenabstand) trafen dadurch die ganze App. Sichtbar z. B. im Chat-Design: Hinweistext klebte am Rand. Jetzt `div.notrip`.
- Chat-Anfragen (v1240) standen im Filter „Ungelesen“ und zählten bei Favoriten/Gruppen mit, obwohl sie nur unter „Anfragen“ gehören (iPhone war richtig).
- ⋯ › Stumm im neuen Chat ohne Nachricht (v1240) meldete „Ton wieder an“, ohne etwas zu tun; Favorit tat still nichts. Beides gilt jetzt sofort, wie am iPhone.
- Neuer Chat (v1241): „online“ fehlte im Kopf, bis man den Chat neu öffnete. Der Server erlaubt das Lesen erst, wenn es den Chat gibt; der abgelehnte Horcher war danach tot. Jetzt verbindet er sich von selbst neu (`presPause`: dreimal bald, dann alle 5 min).
- Nachrichten auswählen im Dunkelmodus (v1241): Der Haken war weiß auf weiß (Regel hing an `.dark`, die Klasse gibt es nicht).
- Dateiname beim Teilen von Chat-Fotos hieß „jovamo-foto“ (v1241), jetzt „yovamo-foto“.
- Chat-Design im Dunkelmodus (v1242): Mit hellem Hintergrund stand weiße Schrift in weißen Blasen, + und Mikrofon waren unsichtbar; mit dunklem Hintergrund im hellen Modus waren Karten kaum lesbar. Jetzt nimmt der Chat die Farbtabelle, die zum gewählten Grund passt (`.chlk-bg`/`.chlk-dk`), auch in der Vorschau.
- Kopf der Bereiche „Mehr“ (Chat-Zeile) und „Foto teilen“ (v1242): Das 44er Bild ragte aus der 36er Spalte und berührte den Namen.
- Lange Verläufe im Chat zäh (v1243, gemessen mit 700 Nachrichten und vierfach gebremstem Prozessor): (1) `.sh-card:has(> .sh-foot) > *` ließ den Browser bei jeder Änderung an der Seite alle Elemente neu gestalten (betraf die ganze App) → Klasse `shf` (footPlace). (2) Knopf „Nach unten“ schrieb in jedem Bild beim Rollen seinen Zähler neu und löste damit `nbSync` samt Neuberechnung aus → nur bei Änderung schreiben. (3) Eingabe maß bei jedem Buchstaben mit `height:auto` nach → nur wenn sich die Zeilenzahl ändern kann. Rollen 7 → 37 Bilder/s, Neuberechnung je Buchstabe 2 × 190 ms → keine.
- iPhone-Chat (25.12.2026, per Durchsicht/Oberflächentest, am Gerät nicht nachgestellt): Farben richten sich nach dem Chat-Hintergrund statt nach dem Dunkelmodus (`chatFarben`, wie Web v1242). Tipp auf „Fixiert“ während der Verlauf rollt: Auf GitHub (iOS 26) blieb die Nachricht am unteren Rand stehen (Test `testFixierteNachrichtSofortAuchBeimRollen`), auf dem Mac (iOS 27.2) grün. **Ursache** (Video des Laufs 51759058972): `scrollTo` landet erst weit daneben, weil der Verlauf die Zeilenhöhen schätzt, die Zielzeile existiert dann noch nicht; das eine Nachsetzen holte sie nur an den Rand. Längeres Warten und ein leicht anderer Anker halfen nicht. **Behoben:** `einmitten` wiederholt (höchstens fünfmal) mit der gemessenen Stelle der Zeile (`ZielMarke`), auch bei Suchtreffern.
- Viele Chats (v1243): Mit 60 Chats meldeten sich beim Öffnen der Übersicht 120 Zuhörer (Profil, Online) auf einmal an; die Nachrichten eines danach geöffneten Chats kamen am Testserver erst nach gut 4 s (bei 200 Chats über 10 s), jetzt nach etwa 1 s. Es sind höchstens 8 unbeantwortete Anmeldungen gleichzeitig (`pfReihe`).
- iPhone-Chat, Sprachnachricht (25.12.2026, Mac-Prüfung): VoiceOver erreichte den Tempo-Knopf nicht einzeln, weil `NachrichtZeile` jede Nachricht zu einem Element zusammenfasst (`.combine`). Sprachnachrichten sind jetzt ein Behälter (`.contain`), „Reagieren und mehr“ hängt am Abspielknopf. Test `testSprachnachrichtTempo`.
- iPhone-Chat, Aufnahme einer Sprachnachricht (25.12.2026): Ein Tipp auf den Namen oben verwarf die laufende Aufnahme, weil `onDisappear` auch beim Darüberschieben einer Seite kommt. Jetzt hält sie an und lässt sich fortsetzen. Die Grenze von 2 Minuten misst die App selbst; `record(forDuration:)` passt nicht zu Pausen. Am Gerät noch zu prüfen.
- Kleine Messenger-Punkte (v1248, Ferdinand „Alle bauen“): Text einer für alle gelöschten Nachricht blieb im Zitat und in der Suche lesbar (jetzt `chats.gel`); blaue Haken wurden grau, sobald jemand in die Gruppe kam (jetzt zählen nur damalige Mitglieder); die Übersicht zeigte die nur für mich gelöschte Nachricht weiter (`chcfg.hl`); Nachrichten Blockierter in Gruppen waren im Web sichtbar; derselbe Tag im Such-Kalender löste kein zweites Mal aus (Feld wird geleert); PDF und Abstimmung gingen bei einem Fehler verloren (rotes !); beim Konto-Löschen blieb der Online-Eintrag stehen. Tests „Kleine Messenger-Punkte“, „Online-Status (25.12.2026)“.

## 25.12.2026 – iPhone-App: Knöpfe außerhalb des Chats vorsorglich auf ganzer Fläche antippbar (Fehler nicht nachgestellt)
- Vermutete Ursache wie im Chat: `.buttonStyle(.plain)` ohne eigene Fläche, antippbar ist dann nur das Gezeichnete. Von 40 Knöpfen aus der Textsuche hatten 19 diese Bauweise, 21 hatten schon eine Fläche; dazu 9 weitere Stellen gleicher Bauweise (u. a. Tavi auf der Karte, Knöpfe rechts am Foto, runde Knöpfe der Zielseite).
- Vorsorglich geändert: `FlaechenStil` bzw. `.contentShape` am Etikett. Test: `KnopfFlaecheTests` (prüft nur die Quellen, nicht das Antippen).
- **Nicht nachgestellt:** Am MacBook (Simulator iPhone 18 Pro, iOS 27.2) reagierten die geprüften Knöpfe auch im Stand davor (main 4e0ee2d53) in der Mitte und 3 pt innerhalb jeder Kante. Mit der Änderung ebenso, Aussehen pixelgleich; beim × der Story wuchs die VoiceOver-Fläche von 14×14 auf 40×40. Ob der Fehler am iPhone bestand, ist offen. Ungeprüft: Papierflieger und Stift an einer Gruppe im Tagesplan, runde Knöpfe der Navigation, Herz am Kommentar.

## 25.12.2026 – iPhone-Chat: Häkchen an den Nachrichten fehlen (Build 1005)
- Symptom (Ferdinand am iPhone): Seit Linksziehen im Zweier-Chat die Nachrichteninfo öffnet, stehen keine Häkchen mehr an den Nachrichten.
- Ursache: In der iPhone-App standen Haken je Nachricht nur in der Lesezeit-Spalte beim Linkswischen (seit 19.12.), dauerhaft nur „Gelesen/Zugestellt/Gesendet“ unter der letzten eigenen Nachricht. Mit der Spalte (6b731c2) fielen sie weg. Web nicht betroffen: dort stehen die Haken unter der letzten Blase jeder eigenen Folge (`rdTickHTML`).
- Lösung: iPhone zeigt die Haken wie das Web unter jeder eigenen Folge (`HakenZeichen` in `NachrichtZeile`), die Nachrichteninfo bleibt zusätzlich. Tests: Web „Nachricht zur Mitte ziehen“ (Haken neben der Nachrichteninfo, dazu langsameres kurzes Ziehen gegen Schwung), iPhone `testNachrichtInfoSeite`.

## 25.12.2026 – iPhone-App: Absturz beim Antippen einer Push-Mitteilung (Build 1006)
- Symptom (Ferdinand am iPhone): Yovamo stürzt ab, wenn man eine Push-Mitteilung antippt, die keine Chat-Nachricht ist.
- Ursache (drei gleiche Absturzberichte vom iPhone, Build 1006, iOS 27.3): `PushAppDelegate` nutzte die `async`-Fassung von `userNotificationCenter(_:didReceive:)` als `nonisolated`. Swift meldet das Ende dann auf einem Hintergrund-Thread an iOS; UIKit erneuert dabei den Schnappschuss der App (`_updateSnapshotAndStateRestorationWithAction` → `_performBlockAfterCATransactionCommitSynchronizes`), prüft auf den Haupt-Thread und bricht ab (SIGABRT). Chat-Mitteilungen laufen durch dieselbe Methode; warum es nur bei den anderen auffiel, ist offen.
- Zweiter Fehler, im Code gefunden: Ohne Chat zählt der Tipp nur `MitteilungenModell.oeffnen` hoch. War die App beendet oder das Profil noch nie offen, gab es die Profilseite noch nicht und die Mitteilungen gingen nicht auf.
- Lösung: Fassung mit `completionHandler`, Meldung immer auf dem MainActor (`PushAppDelegate.verarbeiten`); das Öffnen bleibt vorgemerkt, bis das Profil es abholt (`seiteOeffnen`/`oeffnenAbholen`). Tests: `PushAntippenTests`, Oberflächentest `PushAblaufTests`.

## 31.12.2026 – Analyse Gestaltung und Bedienbarkeit: neun eindeutige Fehler (v1268)
- Gefunden beim Rundgang durch 131 Ansichten in sechs Formaten (Bericht `docs/analyse-2026-12-31/3-gestaltung.md`).
- Einladen: Umschalter Mitreisende | Beobachter ohne Gestaltung. Ursache: Klassen `pl-stseg`/`pl-stb` ohne CSS. Lösung: graue Kapsel, gewählt hell.
- Abrechnung: zweite Zeilen („dein Anteil“, „ausgeglichen“, Währung) abgeschnitten. Ursache: Inseln in der Flex-Spalte zusammengedrückt. Lösung: `flex-shrink:0`.
- App-Demo: Leiste unten lag über der Demo und verdeckte die Pfeile. Lösung: Leiste ist weg, solange die Demo offen ist.
- Alle Tage: Kopf auf Höhe des Griffs, × über dem Pfeil der ersten Zeile. Lösung: Abstand oben und rechts.
- Regel „nichts über 600“: elf Stellen mit Schriftstärke 700 (Tageskreise der Kartenansicht, Zähler, Reisepass-Zahlen …) auf 600.
- Navigation: Fehlermeldung zeigte technisches Englisch „(Failed to fetch)“. Lösung: deutscher Text, ohne Netz „Keine Internetverbindung“.
- Screenreader: Meldungen unten (Toast) wurden nicht vorgelesen (`aria-live` fehlte); acht Felder ohne Namen; zwei unsichtbare Dateifelder in der Tab-Reihenfolge.
- Nachtrag v1274: Meldung unten schnitt lange Anleitungen nach zwei Zeilen ab („Standortzugriff abgelehnt. Erlaube ihn unter Einstellungen › Datenschutz ›…“), jetzt bis vier Zeilen. Letzte eckige Systemkästchen (Erledigte ausblenden, Karten-Menü im Breitbild, Registrierung, Rückblick-Story) sind runde Kreise mit Akzent-Haken (Regel Designsprache).
- Nachtrag v1276: Link „Nutzungsbedingungen“ in der Registrierung stand in fremdem Blau (#3B82F6, Variable `--acc` gab es nie), „Lage gesetzt“ in Grün; beides jetzt Akzent. Leertext der Mitteilungen sprach noch von „Follower“.
- Test: „Gestaltung 31.12.“.
