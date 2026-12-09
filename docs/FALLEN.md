# Fallen – behobene Fehler, die nie wiederkommen dürfen

**Wozu:** Hier steht zu jedem Block von `docs/BEWEGUNG.md` kurz, was schon einmal schiefging, warum, und wie es richtig gebaut ist. Wer etwas baut, liest vorher den passenden Abschnitt und baut die falsche Lösung nicht wieder ein.

**Pflege (Pflicht):**
1. Vor dem Bauen den Abschnitt zum Thema lesen (gleiche Nummern wie in `BEWEGUNG.md`, dazu 11 Darstellung).
2. Wer einen Fehler bei Bewegung, Effekt oder Darstellung behebt, trägt ihn hier **im selben Commit** ein: eine Zeile, nicht mehr.
3. Form: **Symptom** · *falsch:* Ursache · *richtig:* Lösung · Test · Version. Die ausführliche Geschichte steht im Fehlerprotokoll (`docs/FEHLERPROTOKOLL.md`, zeitlich). Hier nur die Lehre.
4. Kurz halten: Ist eine Lehre zur Regel geworden, steht sie in `BEWEGUNG.md`, und hier bleibt nur der Verweis „→ Regel x Nr. y“.

---

## 1 Grundsätze
- **Bereich fährt eckig nach, Kante springt** · *falsch:* `clip-path`, `height`, `filter` oder Abstände je Bild bewegt (WebKit rechnet das auf dem Hauptfaden, `transform` läuft getrennt, beides gerät aus dem Takt) · *richtig:* nur `transform`/`opacity`, Abschneiden über einen festen Rahmen mit `overflow:hidden` → Regel 1 Nr. 5 · v952.
- **Menü startet doppelt (läuft zweimal ein)** · *falsch:* Klasse `.fx-in` entfernt, dadurch startet die Grund-Animation neu · *richtig:* `settle()`/`unrest()` in `01-grund.js` · Test „Effekte flüssig (09.12.)“ · v921.
- **Bewegung ruckt beim Umstellen von Dauer/Kurve** · *falsch:* Dauer nach dem ersten Bild geändert, Bewegung beginnt neu · *richtig:* `upPre` + Kurven-Rechner `bzAt`/`bzInv`, an derselben Stelle weiter → Regel 1 Nr. 6 · v921.
- **Neue Funktion bricht einen anderen Teil (z. B. ÖPNV, Feedback-Formular)** · *falsch:* Name in `26-effekte.js` doppelt vergeben (`SCH`), in `27-filterbereich.js` `FB` (09.12., gehörte schon dem Feedback), im Plus-Panel `CP` (09.12., gehörte den Stadtpaketen, jetzt `CX`) · *richtig:* vorher `grep -n "var NAME\|function NAME" src/teile/*.js`.
- **Zucken „repariert“, aber am iPhone noch da** · *falsch:* geraten · *richtig:* Bild für Bild messen (rAF-Sampler, Lage je Element, Tempo in px/ms statt px je Bild, sonst schlagen langsame Testbilder an) → Regel 1 Nr. 10.

## 2 Bereiche von unten
- **Unterkante läuft beim Hoch-/Runterziehen mit und springt** · *falsch:* `#sheet` per `clip-path` je Bild abgeschnitten · *richtig:* fester Rahmen `#sheetClip`, Bereich gleitet nur per `transform` · Test „Bereich unten …: Unterkante steht …“ · v952.
- **Bereich fuhr immer 0,28 s statt 1050 px/s** · *falsch:* Regex in `applySheet` erkannte die Dauer nicht · *richtig:* repariert, Tempo aus der Strecke · v942.
- **Suche schießt hoch und springt zurück („Ort hinzufügen“ aus dem aufgeklappten Plan)** · *falsch:* Plan blieb offen und behielt den Fokus, Fokus sprang in ein noch gleitendes Feld, iOS scrollte zum Feld · *richtig:* erst Fokus abgeben und Plan schließen, dann Suche öffnen (wie beim Plus) · v951.
- **× und Knöpfe bleiben stehen, während der Bereich fährt** · *falsch:* nur die Karte animiert, nicht ihre Hülle `.jp-wrap` · *richtig:* die ganze Hülle fährt und wird weggewischt · v779.
- **Unterer Bereich rutscht unter die Leiste** · *falsch:* Raster-Zeile nach Inhalt bemessen (`max-height` in % zählt dort nicht) · *richtig:* `grid-template-rows:minmax(0,1fr)` · v848.
- **Ort-Menü fährt neu ein und hebt das Route-Menü an** · *falsch:* Stapel auch, wenn der neue Bereich gar nicht oben liegt · *richtig:* `stkAbove` prüft z-index/DOM · v917.
- **Ortskarte springt nach schnellem Wegwischen erst hoch, dann zu** · *falsch:* nach dem Wegfahren sofort geprüft, ob der Bereich zu ist (Tipp-Schutz verzögert `renderCard` bis 380 ms nach dem Abheben) und zurückgefedert · *richtig:* unten draußen warten, bis er zu ist (`fin` in `15c-wegwischen.js`) · Test „Ortskarte klein, schnell nach unten gewischt …“ · v963.
- **Karten-Menü springt nach dem Öffnen nach oben** · *falsch:* Hinweis (Bezirke nicht geladen) kam nach dem Öffnen in den unten verankerten Bereich und machte ihn höher · *richtig:* nach dem Öffnen nichts nachschieben, was die Höhe ändert (Hinweis entfernt) · Test „Karten-Menü öffnet ruhig …“ · v961.
- **Karte springt beim Umschalten Suche ⇄ Gemerkt/Plan** · *falsch:* `globePad` kannte die Suche nicht · *richtig:* alle Bereiche zählen (`kvSrchTop`) · v901.
- **Meldung (Glasinsel) liegt über/unter dem falschen Rand** · *falsch:* Ebene in einen Rahmen gepackt (`#sheetClip`), `tPlace` sah nur direkte `body`-Kinder; nur während der Fahrt gemessen · *richtig:* Ebene in `TBOT`, Rahmen in `TSKIP`, `tPlace` bei `transitionend` · Test „Meldungen: Glasinsel …“.
- **Suche/Tagesplan öffnen ruckelt, Kartenknöpfe springen vorab hoch** · *falsch:* Kapsel und Kartenknöpfe per `top`/`bottom` Bild für Bild der Oberkante nachgeführt, Knöpfe sofort auf die Endlage gesetzt; Mitfahrt nur nach Uhrzeit beendet (nach langem ersten Bild lief der Bereich noch) · *richtig:* Endlage einmal, `transform`-Fahrt mit Dauer/Kurve/Startzeit des Bereichs (`kvRideAnim`), Mitfahrt solange dessen Transition läuft · Test „Kartenansicht (Punkt 1) …“ · v983.
- **Umschaltleiste (Suche · Gemerkt · Plan) wächst rechtsbündig mit und springt am Ende in die Mitte** · *falsch:* Mitfahrt per `transform`-Keyframe – ersetzt das `transform:translateX(-50%)`, das die Kapsel mittig hält · *richtig:* Mitfahrt über die eigene Eigenschaft `translate` (setzt sich mit transform zusammen) · Test „Kartenansicht (Punkt 1) …“ (Kapsel in jedem Bild mittig) · v992.

## 3 Seiten von rechts, Zurück, Wischen
- **Beim Rauswischen aus dem Chat erscheint die Übersicht doppelt** · *falsch:* iOS-Zurück-Geste (wegen `pushState`) lief gleichzeitig mit dem App-Wischen · *richtig:* Rand < 24 px per `preventDefault` abfangen, auch in der Home-Bildschirm-App → Regel 3 Nr. 10 · v938.
- **Seite darunter wird beim Wischen grau/ruckelt** · *falsch:* Abdunkeln per `filter` · *richtig:* eigene dunkle Schicht mit `opacity` (12 %) → Regel 1 Nr. 5 · v921/v937.
- **Voller Wisch zur Nachbarseite: Seite erscheint und springt zurück** · *falsch:* `touchcancel` hieß immer „zurück“ (iOS beendet lange Gesten oft mit touchcancel) · *richtig:* bei touchcancel nach Weg entscheiden (halbe Breite), ohne Schwung · Test „Seitenwischen (Punkt 2) …“ · v985; gleich beim Rauswischen aus dem Chat (`08-chat.js`) und beim Zurückwischen (`21-zurueckwischen.js`) v987.

## 4 Kleine Menüs, Pop-ups, Tippen
- **Plus-Menü am Globus (Profil) schließt beim Tipp daneben nicht** · *falsch:* Menü nur per Klasse `.addon` geöffnet und nicht in `MENUS` eingetragen · *richtig:* `.wm-box.addon .wm-addm` in `MENUS`, `closeMenus` nimmt `.addon` weg · Test „Reise nachtragen …“ · v980.
- **Zwei Tipp-Effekte gleichzeitig** · *falsch:* alte `:active`-scale-Regeln neben dem neuen Tippen-Effekt stehen lassen · *richtig:* nur `fxp*` per WAAPI, alte Regeln entfernt · v906.

## 5 Tastatur
- **Chat ruckelt beim Öffnen/Schließen der Tastatur** · *falsch:* Höhe `--chh` je Bild per rAF geändert · *richtig:* Endlage einmal setzen, per `transform` gleiten (FLIP), 0,5 s wie die Tastatur → Regel 5 · v931/v933.
- **Eingabe springt erst nach der Tastatur nach unten** · *falsch:* auf die Höhenmeldung von iOS gewartet (kommt erst am Ende) · *richtig:* beim Verlassen des Felds sofort mitfahren · v836, heute über `kbFlip` · v940.
- **Feld liegt unter der Tastatur (KI)** · *falsch:* erster Abgleich 320 ms nach Fokus nahm `sh-kb` weg, weil die Tastatur noch nicht offen war · *richtig:* `upd` setzt `sh-kb` selbst, Höhe gemessen; Tests Tastatur erst nach ~450 ms öffnen · v831.
- **Lücke über der Tastatur** · *falsch:* Home-Balken-Abstand zusätzlich zur Tastaturhöhe · *richtig:* `var(--shsab,var(--sab))` · v887.
- **Emoji-Wechsel: Feld schaukelt / geht hoch und wieder runter / zuckt** · *falsch:* iOS-Zwischenwerte per `transform` nachgeführt; Seiten-Wächter setzte iOS-Scroll sofort zurück; Endlage gesetzt, während iOS selbst scrollte (Feld schießt um die Verschiebung über); iOS-Verschiebung live per `--cht` am ganzen Chat ausgeglichen (hinkt ein Bild nach) · *richtig:* Verschiebung mitnutzen: Chat-Höhe = sichtbare Höhe + offsetTop, nur Kopf zurück, Rest gleiten, Verschiebung als ZUWACHS merken (`rp-chkbp`; beim zweiten Wechsel steht die Seite schon verschoben, v964) → Regel 5 Nr. 4 · *Test:* „Tastatur im Chat: Leiste und Kopf bleiben …“ 4d · v938–v960.
- **Schnelles Hin- und Herwechseln Text/Emoji: Feld geht runter, dann hoch** · *falsch:* gemerkte iOS-Verschiebung immer eingerechnet · *richtig:* Home-Bildschirm-App scrollt die Seite selbst (innerHeight schrumpft mit, sY = offsetTop); steht sie schon ganz unten, kann iOS nicht weiter → Zuwachs auf den Platz der Seite begrenzen, dann nichts lernen · *Test:* „Tastatur im Chat …“ 4f · v978.
- **Tastatur zu aus Emoji: Feld bleibt auf halbem Weg stehen, springt dann den Rest** · *falsch:* beim Schließen per `scrollTo(0,0)` die iOS-Verschiebung vorweggenommen und nachher mit neuem offsetTop gemessen · *richtig:* iOS nimmt seine Verschiebung beim Schließen selbst zurück; FLIP vorher/nachher mit derselben Verschiebung messen, `KBFREE` erst nach dem Gleiten aus · *Test:* „Tastatur im Chat …“ 4e · v974.
- **Chat-Kopf rutscht beim Emoji-Wechsel kurz hoch und wieder runter** · *falsch:* `--cht` nur bei visualViewport-Ereignissen bzw. der 200-ms-Abfrage gesetzt (ruht während `CHKB.anim`), iOS meldet die Verschiebung aber nicht immer · *richtig:* während des Wechsels jedes Bild per `requestAnimationFrame` `offsetTop` lesen und `--cht` setzen (`chHdLoop`) · *Test:* „Tastatur im Chat …“ 4g · v995.
- **Schreib-Strich (Caret) steht beim Öffnen über dem Feld, springt dann hinein** · *falsch:* Feld gleitet per `transform`, iOS zeichnet den Caret aber an der Endlage · *richtig:* während des Gleitens `caret-color:transparent` (`.kbmv`) · *Test:* „Tastatur im Chat …“ (Caret) · v974.

- **Umschaltleiste lässt sich mit Tastatur herunterziehen, alles zittert beim Hochziehen** · *falsch:* iOS durfte die Seite verschieben (kein Abfangen auf Flächen ohne Scrollen), der Wächter „Seite scrollt nie“ setzte dagegen; Hochziehen am Griff schloss die Tastatur mitten im Ziehen (`kbFlip` setzte den Bereich neu) · *richtig:* mit Tastatur Ziehen ohne scrollbaren Inhalt abfangen (`KBPAN`), nur Ziehen nach unten schließt die Tastatur → Regel 5 Nr. 8 · Test „Suche groß mit Tastatur …“ · v975. Nachtrag: das fokussierte Textfeld war ausgenommen (Lupe/Cursor) → Ansicht verschob sich beim Ziehen im Feld weiter; jetzt nur waagerecht frei · v979.

- **Neue Gruppe: Suchfeld springt beim Tippen nach unten, Auswahl schließt die Tastatur** · *falsch:* Treffer neu gezeichnet → unten angedockter Bereich schrumpft (−152 px); Auswahl zeichnete das ganze Pop-up neu (Feld ersetzt → Fokus weg) · *richtig:* `kbHold` (Höhe halten bis Tastatur zu), nur Teile tauschen (`chGrpPatch`), Knöpfe ohne Fokus (`mousedown`) · Test „Neue Gruppe (Punkt 9) …“ · v976

## 6 Scrollen und Köpfe
- **Filter-Kacheln in der Suche bleiben beim Wischen ruckartig hängen** · *falsch:* eigenes Wischen per `scrollLeft` mit Auslauf (`hsFix`), übernahm nach 14 px, wenn `scrollLeft` sich nicht geändert hatte – auf iOS kommt der Wert verzögert an, die App griff mitten in iOS' Scrollen ein · *richtig:* nativ scrollen lassen wie alle Leisten (`overscroll-behavior-x:contain`), nur Scrollbereich neu anmelden; `kbPanCan` lässt waagerechte Züge in Leisten immer durch → Regel 6 Nr. 8 · Test „Suche: Filter-Kacheln scrollen nativ …“ · v996.
- **Fester Kopf wackelt beim Überscrollen oben** · *falsch:* Kopf per Scroll-Ereignis zurückgeschoben (läuft iOS hinterher) · *richtig:* `overscroll-behavior-y:none`, `ovMark` · v833.
- **Herunterziehen in Chats zuckt** · *falsch:* Ziehen verband die Liste neu (`chWatch` leerte sie kurz) und FLIP lief gegen das Ziehen · *richtig:* nur neu zeichnen, während des Ziehens nichts leeren und kein FLIP (`!PTR.g`) · v943.
- **Kreisel in Entdecken erscheint nur manchmal** · *falsch:* Fotos in der Ausnahmeliste `skip`, sie füllen aber die ganze Karte · *richtig:* Ziehen überall starten, seitliches Wischen erkennt der erste Zug · v943.
- **Leiste unten springt beim Großwerden** · *falsch:* `max-width`/`height`/`padding` animiert (echte Breite endet früher als der Zielwert) · *richtig:* volle Größe im Layout, klein nur per `scale` → Regel 6 Nr. 7 · v944.
- **Profil verliert Scrollstand, Leiste unten wird nicht klein (Profil-Reiter, kurz nach dem Öffnen)** · *falsch:* nachgeladene Daten (Länderformen der Weltkarte) riefen `renderProfile()` auf, auch wenn ein anderer Reiter offen war · *richtig:* nur den betroffenen Teil nachziehen (`wmSoft`/`wmHdr`), nie die ganze Seite neu zeichnen · Test „Regel BEWEGUNG.md Block 6: Leiste unten …“ · v949.
- **Leiste unten wird klein/groß beim Scrollen in der Tagesleiste** · *falsch:* Scroll-Wächter (capture) reagierte auf jedes scrollende Element · *richtig:* Fenster in der Seite ausnehmen (`NB_WIN`) → Regel 6 Nr. 7 · Test „… Block 6 Nr. 7 …“ · v971.
- **Reiter-Zeile im Profil lässt Inhalt durchscheinen** · *falsch:* `sticky; top:0` rechnet ab dem Innenabstand · *richtig:* Abstand messen (`pfStick`), randbündig · v785/v791.

## 7 Fotos und Stories
- **Zoomen im Highlight verzerrt die Seite, App stürzt ab** · *falsch:* Safari-`gesture*` nicht abgefangen, ganze Seite gezoomt · *richtig:* `noPinch(el)`, sehr große Fotos auf 2048 px · v742.
- **Leiste unten bleibt über dem Foto-Vollbild sichtbar (Foto aus der Ortskarte)** · *falsch:* Leiste bei offenem Bereich von unten (`body.nbo`) auf z-index 130 gehoben, Vollbild (`#pvLayer`) liegt mit 68 darunter · *richtig:* offenes Vollbild aus `NB_FULL` setzt `body.nbh` (Leiste ganz weg) → Regel 7 Nr. 10 · Test „Foto-Vollbild aus der Ortskarte …“ · v997.

## 8 Laden und Rückmeldung
- **Zahlen zählen beim Öffnen hoch (Profil-Weltkarte, Reiseseite)** · *falsch:* Zähler beim Öffnen auf „0“ gesetzt, damit sie hochrollen (`ROLLV`, `rollTo`) · *richtig:* Zahl sofort hinschreiben, keine Roll-Animation → Regel 8 Nr. 2 · Test „Regel BEWEGUNG.md Block 8 Nr. 2 …“ · v969
- **Rote Zahl am App-Symbol verschwindet, sobald die Push-Mitteilung erscheint** · *falsch:* Service Worker zählte bei jedem Push neu aus `getNotifications()` und rief bei 0 `clearAppBadge()` – iOS liefert dort die gerade gezeigte Mitteilung oft nicht · *richtig:* App schickt ihre Liste ungelesener Chats (`pushBadgeSw` → `rpBadge`), der Push zählt seinen Chat dazu, der Service Worker löscht nie · Test „Zahl am App-Symbol (Punkt 6) …“ · v984.

## 9 Listen, Chat, Karte
- **Neue Zeilen gleiten aus falscher Lage** · *falsch:* FLIP gemessen, während der Inhalt verschoben ist (Ziehen) · *richtig:* FLIP aussetzen, solange gezogen wird → siehe 6.
- **Planer/Einstellungen schließen: Globus zoomt heraus und wieder hinein** · *falsch:* Karte hinter dem verdeckenden Planer auf alle Ziele geflogen, beim Schließen `fitDay` und danach Rückflug zum alten Ausschnitt · *richtig:* verdeckte Karte nie bewegen (`PLMAP`), kam man von der Karte, nur `pgBack` → Regel 3 Nr. 4 · Test „Karte bleibt stehen: Reise-Menü › Planer …“ · v958.
- **Ort beim Hineinziehen in die Tagesleiste folgt dem Finger nicht, springt von Lücke zu Lücke** · *falsch:* schwebende Karte an der Lücke eingerastet (mit 0,16-s-Übergang) und an die Listenkante geklemmt · *richtig:* Karte 1:1 am Finger, nur die Einträge gleiten (wie Sortieren im Tagesplan) · Test „Tagesleiste (Punkte 4+5 …“ · v977.
- **Halten in der Tagesleiste markiert Text, Ziehen markiert weiter** · *falsch:* kein `user-select:none` an Leiste und Seite während des Ziehens · *richtig:* `#kvPlan`, `body.kvdrag *` ohne Markieren, `selectstart` abfangen · Test „Tagesleiste (Punkte 4+5 …“ · v981.
- **Globus sitzt zu tief** · *falsch:* Kamera-Mitte ohne die unteren Bedienelemente · *richtig:* `globePad` mit freier Fläche · v853.

## 11 Darstellung (Layout, Glas, Statusleiste)
- **Dunkelmodus: gewähltes Symbol weiß auf hellem Grund (Umschalter Planen/Unterwegs)** · *falsch:* `color:var(--bg,#fff)` mit nie gesetztem `--bg` bzw. feste Farben (#fff/#000) auf Flächen, die mit dem Modus wechseln · *richtig:* Paare aus Variablen, die gemeinsam wechseln (`--ink` + `--bg`, `--accent` + `--onac`); `--bg` ist seit v998 gesetzt · Test „Kontrast Dunkelmodus …“ (Helfer `kontrast()`, ≥ 4,5:1) · v998.
- **Dunkelmodus: weiße Schrift auf hellblauem Akzent (eigene Chat-Blase, Senden, Haken, Zähler)** · *falsch:* `background:var(--accent);color:#fff` · *richtig:* `color:var(--onac)`; nur satte Eigenfarben (Profilbild-Verlauf je Person, Chat-Design) bleiben weiß · Test „Kontrast Dunkelmodus: Schrift auf Akzent …“ prüft app.css · v999.
- **Dunkelmodus: gewähltes Feld im Umschalter unsichtbar** · *falsch:* gewählt = `var(--sheet)` (dunkel dunkler als die Spur) · *richtig:* `var(--seg-on)` (dunkel #636366 wie iOS) · gleicher Test · v999.
- **„In Google Maps öffnen“ im Routen-Menü verzerrt (blau, unterstrichen, Symbol darüber)** · *falsch:* Link `<a>` in `#jpMenu`, die Menü-Gestaltung gilt nur für `> button` · *richtig:* eigene Klasse `a.np-ext` als abgesetzte graue Kapsel; Links in Menüs immer selbst gestalten · Test „Navigation zu U-Bahn- und Citi-Bike-Stationen“ · v980.
- **Filtergriff springt beim Wechsel Liste ⇄ Entdecken (8 px tiefer, „Für“ breiter)** · *falsch:* jede Seite eigener Kopf-Abstand (`.ls-head` margin -6 px, `.dc-bar` ohne) · *richtig:* Entdecken per `margin-top` auf die Lage der Liste, nur Reisename · Test „Filtergriff (Punkt 4 Runde 2) …“ vergleicht beide Rechtecke · v973
- **Unten leerer Balken in der Home-Bildschirm-App** · *falsch:* iOS gibt bei `black-translucent` eine zu kurze Fläche · *richtig:* `html` mindestens bildschirmhoch · v859.
- **Oben unscharf (Name, Profilbild)** · nicht die App: iOS 26 „scroll pocket“, im Web nicht abschaltbar · Ferdinand akzeptiert (08.12.) · App-Ebenen dagegen abzuschalten war ein Irrweg (v867/v874).
- **Nach App-Wechsel Chat verschoben, Eingabe auf dem Home-Balken** · *falsch:* iOS meldet Ränder 0 · *richtig:* `saCheck`, `--sab` statt `env()` direkt · v886.
- **Kartenknöpfe hinter der Ortskarte** · *falsch:* Lage nur über dem Tagesplan gerechnet · *richtig:* `k2Place` rechnet mit allem, was offen ist · v846.
- **Glas: Menü darunter scheint durch** · *richtig:* darunterliegenden Inhalt ausblenden, solange der zweite Bereich offen ist (`body.k2sub`).
