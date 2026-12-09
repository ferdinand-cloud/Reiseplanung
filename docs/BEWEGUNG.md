# Bewegung & Flüssigkeit – Regelwerk

**Die einzige gültige Quelle für Bewegung, Effekte, Übergänge, Wischen, Scrollen und Tastatur in der App.**
Mit Ferdinand Block für Block besprochen und übernommen am 09.12.2026 (Stand App v934).

So ist die Datei aufgebaut:
- **Regeln** = von Ferdinand entschieden. Daran hält sich jeder Thread.
- **Offen** = Widerspruch zum Code, noch nicht gebaut oder beschlossener Umbau. Das ist keine Regel, nur ein Hinweis.
- **Im Code** = wo es liegt und was man bei Neuem eintragen muss (für Threads).

---

## 0 Pflege (Pflicht für jeden Thread)

1. Vor jeder Arbeit an Bewegung, Effekten, Übergängen, Wischen, Scrollen, Tastatur oder Bereichen/Pop-ups diese Datei lesen und sich daran halten.
2. Wer eine Bewegung oder einen Effekt ändert (Tempo, Kurve, Verhalten, neuer Bereich, neue Seite), passt die Regel hier **im selben Commit** an. Eine neue Entscheidung von Ferdinand kommt mit Datum hinein. Code und Regelwerk dürfen nie auseinanderlaufen.
3. Widerspricht ein Wunsch einer Regel, wird Ferdinand zuerst per Entscheidungskarte gefragt. Danach wird die Regel geändert und nicht still umgangen.
4. Nur Entschiedenes ist eine Regel. Vorschläge und noch nicht Gebautes stehen unter „Offen“. Nichts vermischen.
5. Ist ein Punkt unter „Offen“ erledigt, wird er dort gestrichen und, falls nötig, als Regel übernommen.
6. **Fallen:** Zu jedem Block stehen behobene Fehler (Symptom, falsche Ursache, richtige Lösung) in `docs/FALLEN.md` unter derselben Nummer. Vor dem Bauen lesen. Wer so einen Fehler behebt, trägt ihn dort im selben Commit ein (Ferdinand 09.12.2026).
7. Im Projektgedächtnis steht nur ein Verweis auf diese Datei. Die alten Einzelnotizen sind Vorgeschichte, gültig ist diese Datei.

---

## 1 Grundsätze (gelten für jede Bewegung)

*Fallen dazu: `docs/FALLEN.md` Abschnitt 1.*

1. **Grundgefühl:** leicht federnd wie iOS. Federn gibt es nur bei Größe (Pop-ups, Knöpfe, Ploppen). Was von unten kommt, federt nie über die Unterkante hinaus.
2. **Tempo kleiner Effekte:** mittel, etwa 0,3 s (Pop-up öffnen, Rückfedern beim Tippen, Einblenden).
3. **Vier feste Kurven** (neue Effekte nehmen eine davon):
   - Apple-Kurve `cubic-bezier(.32,.72,0,1)`: Bereiche, Seiten, Einrasten, Zurückfedern (schnell los, weich ankommen).
   - Ruhig `cubic-bezier(.2,.8,.2,1)`: Schieben, Einblenden.
   - Feder `cubic-bezier(.34,1.3,.64,1)`: Größe (Knöpfe, Ploppen).
   - Rückfedern nach Druck `cubic-bezier(.34,1.56,.64,1)`.
4. **Nichts springt, flackert oder zuckt.** Schließen geht sofort, ohne Ausblend-Kopie, weil Inhalte beim Ausblenden auf dem iPhone kurz wieder auftauchten.
5. **Flüssig ist nur Verschieben, Vergrößern und Durchsichtigkeit** (`transform`/`translate`/`scale`, `opacity`). Höhe, Abstände, Ränder, `filter` oder `clip-path` werden nie Bild für Bild bewegt. Abdunkeln läuft über eine eigene dunkle Schicht mit `opacity`. Quellen: web.dev „Stick to compositor-only properties“, WebKit-Fehler 185816 (clip-path).
6. **Jede Bewegung startet genau einmal.** Dauer und Kurve stehen fest, bevor das erste Bild gemalt ist. Wird doch umgestellt, läuft sie an derselben Stelle weiter.
7. **Jede laufende Bewegung ist greifbar:** Antippen hält sie an, und sie folgt sofort dem Finger.
8. **„Bewegung reduzieren“** (iPhone-Einstellung, `prefers-reduced-motion`) schaltet alle Bewegungen ab, nur Farbe bleibt. Einen eigenen Schalter in der App gibt es nicht.
9. **Keine Töne.** Haptik erst in der iPhone-App (Capacitor Haptics). Im Web gibt es keinen Trick, vorhandene `navigator.vibrate`-Aufrufe (nur Android) dürfen bleiben.
10. **Zucken wird gemessen, nicht geraten:** Bewegung Bild für Bild aufzeichnen (rAF-Messung der Lage je Element), dann beheben. „Fertig“ erst nach Prüfung im iPhone-Format auf der Live-Seite.

**Im Code:** Kurven `EASE` in `26-effekte.js`; `reduceMotion`; `settle()`/`unrest()` und `upPre` in `01-grund.js`. Neue Namen in `26-effekte.js` vorher mit `grep -n "var NAME\|function NAME" src/teile/*.js` prüfen (Kollisionen). Endlose Animationen filtern Tests über `iterations===Infinity`.

---

## 2 Bereiche von unten

*Fallen dazu: `docs/FALLEN.md` Abschnitt 2.*

1. **Gleiche Geschwindigkeit statt gleicher Dauer:** Alles, was von unten erscheint, fährt mit **1050 px/s** (Dauer = Strecke ÷ 1050, z. B. 694 px ≈ 0,66 s, Grenzen 0,18–1,4 s), mit der Apple-Kurve. Wegfahren geht im selben Tempo. (Verlauf: 700 → 840 → 1050 px/s, Ferdinand 07./08.12.2026.)
2. **Dahinter wird nur abgedunkelt** (0,4 s), ohne Zurückweichen und ohne Weichzeichner. Kartenansicht (Suche · Gemerkt · Plan): halbhoch bleibt die Karte klar, nur ganz hoch wird abgedunkelt.
3. **Jeder Bereich von unten lässt sich nach unten wegwischen:** Er folgt dem Finger 1:1, schließt nach der Wisch-Schwelle (Block 3 Nr. 3), sonst federt er zurück. Geschlossen wird direkt aus der Fingerlage nach unten, nie erst zurück nach oben (Ferdinand 09.12.2026, Ortskarte). Das geht nur, wenn der Inhalt oben am Anfang steht. Bei Bereichen mit kleiner Stufe rastet ein kürzerer Zug dort ein. Ziehen nach unten schließt eine offene Tastatur.
4. **Bereich auf Bereich:** Der untere tritt leicht zurück (93 %, 14 px höher, 12 % dunkler), der neue fährt darüber. Schließt der obere, kommt der untere im selben Bild zurück.
5. **Tagesplan-Bereich: nur zwei Höhen,** halbhoch und hoch. Hoch endet direkt unter der Auswahl Suche · Gemerkt · Plan. Zwischen den Stufen rastet er mit dem Fingertempo ein, ohne Nachschwingen. Das gilt auch für die Ortskarte klein/groß. **Die Unterkante steht dabei fest** (über der Kapsel), der Bereich wächst und schrumpft nur nach oben, dem Finger folgend (Ferdinand 09.12.2026). Abgeschnitten wird durch den festen Rahmen `#sheetClip` (`overflow:hidden`), nie per `clip-path` (lief am iPhone dem `transform` hinterher, die Kante sprang).
6. **Umschalten Suche ⇄ Gemerkt ⇄ Plan** geht ohne Animation. Die Höhe bleibt, und die Karte steht. Seit 09.12.2026 (Ferdinand: „Suche auf Gemerkt-Grundlage neu bauen“) ist die Suche in der Kartenansicht (Telefon hoch) **kein eigener Bereich mehr**, sondern Inhalt desselben Bereichs `#sheet` wie Gemerkt und Plan (`KVSR`, `#srchPop.kvsr` in `#body`): gleiche Höhen, gleicher Griff, gleiches ×, gleiches Ziehen, gleiche Tastatur. Einklappen schließt die Suche. Beim Öffnen fährt der Bereich mit 1050 px/s und Apple-Kurve (vorher lief er durch einen Lesefehler in `applySheet` mit 0,28 s).
7. **Jedes Pop-up mit Kopfzeile (`.pop-head`) ist automatisch ein Bereich von unten,** mit Griff, Titel mittig und × rechts.
10. **Profil › Freunde (auch „Leute suchen“) fährt vom Bildschirmrand hoch über die Leiste** (Ferdinand 09.12.2026): Oberkante wie die anderen Bereiche, unten bis zum Rand verlängert, volle Breite, nur oben abgerundet. Die Leiste bleibt groß an ihrem Platz, liegt darunter und blendet weich aus (0,2 s, nur `opacity`), damit sie nicht durchs Glas scheint; beim Schließen blendet sie wieder ein. Die Leiste wird dabei weder klein (`nbo`) noch versteckt (`nbh`). **Feste Höhe** (Ferdinand 10.12.2026): Der Bereich hat immer die volle Höhe der Bereiche von unten; beim Umschalten Freunde · Abos · Anfragen · Gruppen bleibt die Oberkante stehen, egal wie lang die Liste ist. Der Griff sitzt im festen Kopf und scrollt nie mit dem Inhalt weg.
8. **Bereich von oben (Filterbereich in Liste und Entdecken):** Eingeklappt steht oben nur ein feiner Griff mit dem Reisenamen (ohne „Für“), auf Liste und Entdecken in Größe, Höhe und Lage pixelgleich, damit beim Seitenwechsel nichts springt; Maß ist die Liste (Ferdinand 09.12.2026). **Herunterwischen am Griff** öffnet ebenfalls: Der Bereich folgt dem Finger 1:1 von oben, nach der Wisch-Schwelle (Block 3 Nr. 3) fährt er ganz auf, sonst zurück nach oben (Ferdinand 09.12.2026). Antippen lässt den Bereich von oben herabgleiten, im selben Tempo wie von unten (**1050 px/s**, Dauer = Höhe ÷ 1050, Grenzen 0,18–1,4 s, Apple-Kurve). Dahinter wird nur abgedunkelt (0,4 s). Eine Auswahl wirkt sofort, es gibt kein „Fertig“. Schließen per ×, Tippen daneben (löst darunter nichts aus) oder **nach oben wegwischen**: folgt dem Finger 1:1, schließt nach der Wisch-Schwelle (Block 3 Nr. 3), sonst federt er zurück. Nach unten ziehen geht nur zäh (Gummiband). Seitenwechsel und Knöpfe, die eine andere Ebene öffnen (Planer, Einstellungen, Reisechat, Ankündigen, Stöbern), schließen ihn sofort ohne Bewegung (Ferdinand 09.12.2026, Entwürfe E + O3).
9. **Was am Bereich hängt, fährt mit ihm (Mitläufer):** Die Auswahl-Kapsel (Suche · Gemerkt · Plan) und die Kartenknöpfe rechts fahren beim Öffnen und Schließen in derselben Bewegung wie der Bereich: Endlage einmal setzen, dann per `translate` (nicht `transform`, das ein vorhandenes `translateX(-50%)` zum Zentrieren ersetzen würde) von der alten Lage gleiten, mit gleicher Dauer, gleicher Kurve und gleicher Startzeit. Nie Bild für Bild `top`/`bottom` nachführen, nie vorab an die Endlage springen. Startet die Fahrt des Bereichs nach einem langen ersten Bild später, gilt die Mitfahrt bis zum echten Ende (Ferdinand 09.12.2026, Punkt 1 „Suche und Tagesplan flüssiger öffnen“).
10. **Plus-Panel im Chat wie WhatsApp** (Ferdinand 09.12.2026): Plus schließt die Tastatur, ein runder Bereich fährt von unten (1050 px/s, Apple-Kurve); ist die Tastatur offen, steht das Panel sofort an ihrer Stelle und das Nachrichtenfeld gleitet mit der Tastatur-Bewegung (Block 5) auf das Panel. **Drei Stufen:** (1) Optionen 4×2 + randloses Fotoraster, Feld sitzt sichtbar darüber und fährt mit (`chSetH`, gleiche Dauer und Kurve wie das Panel); (2) Panel ab 40 % Höhe, die Optionen blenden aus, Kopfzeile mit Umschalter Fotos | Orte in der Mitte und × rechts blendet ein, das Panel legt sich **über** das Feld (das Feld wandert nicht mit), Chat dahinter abgedunkelt, Inhalt scrollt nicht; (3) bis unter die Statusleiste, Inhalt scrollt, Orte mit Suche. Das Panel schwebt wie bei WhatsApp mit 8 px Abstand links, rechts und unten, oben und unten abgerundet; unten schneidet es ein fester Rahmen `#cpClip` ab (`overflow:hidden`, wie `#sheetClip`), das Panel gleitet darin nur per `transform` (Ferdinand 09.12.2026). **Zwischen Stufe 1 und 2 folgt der Übergang dem Finger:** Optionen blenden aus, Kopfzeile ein, Inhalt rückt per `transform` hoch, Abdunkeln wächst mit, alles ohne Übergang; beim Loslassen gleitet es mit dem Panel zu Ende (Ferdinand 09.12.2026: „hakelig beim Ziehen zwischen Stufe 1 und 2“). Ziehen folgt dem Finger 1:1, über Stufe 3 Gummiband, Loslassen rastet an der nächsten Stufe ein (Schwung ab Wisch-Schwelle eine Stufe weiter), unter halber Stufe 1 schließt es. Tipp außerhalb schließt. Fotos und Ort teilen öffnen direkt Stufe 2 im passenden Reiter. „Reise teilen“ öffnet ebenso Stufe 2, mit dem Titel „Reise teilen“ statt Umschalter; Tipp auf eine Reise fragt „Nur ansehen / Als Beobachter / Als Mitreisende einladen“ (Rückfrage `askChoice`), die geteilte Reise öffnet „Ansehen“ als Bereich von unten (`#catPop`). „Kontakt“ öffnet Stufe 2 mit Titel „Kontakt teilen“ (Suchfeld + Freunde); Tippen ins Suchfeld zieht das Panel auf Stufe 3, damit die Tastatur die Liste nicht verdeckt. Tipp auf Foto/Ort schickt sofort, das Panel schließt. **Flüssig halten:** Das Panel ist deckend, ohne Weichzeichner (`backdrop-filter` auf einer bewegten, bildschirmhohen Fläche ruckelt am iPhone); Fotos laden erst nach dem Hochfahren und nur, was sichtbar ist (`decoding=async`); ein Stufenwechsel baut den Inhalt nicht neu.

**Im Code:** `UPV`/`UPANIM`/`upPre`/`shIn` und der `animationstart`-Abfang in `01-grund.js`; Rückfall `--in-up`/`--in-dim` am Ende von `app.css`; Wegwischen `WEG` in `15c-wegwischen.js`; Stapel `STK`/`stkSet` in `26-effekte.js`; Stufen `sheetSnap`/`sheetFullH` in `15-blatt-navigation.js`; Einrasten `fxFling`.
Mitläufer: `KVRIDE`/`kvRideOn`/`kvRideAnim` (Wrapper um `applySheet`) in `24-karte-v1.js`, genutzt von `kvSelPlace` und `k2Place` (`20-karte-aufbau.js`), Test „Kartenansicht (Punkt 1) …“.
Bereich von oben: `fbPrep`/`fbOpen`/`fbClose`/Wischen (nach oben zu, am Griff `FBG` nach unten auf) in `27-filterbereich.js` (`FBV` = 1050, `FBEASE`), Tests „Filterbereich oben (Punkt 4) …“ und „Filtergriff (Punkt 4 Runde 2) …“. Der Griff in Entdecken wird per `margin-top` auf die Lage der Liste gesetzt (`body.k2e #dcView .dc-bar.fb-one`); wer einen der beiden Köpfe ändert, misst beide neu (Test vergleicht die Rechtecke).
Plus-Panel: `CX`/`cxOpen`/`cxSet`/`cxComp`/Ziehen `cxTs`–`cxTe` in `08j-chat-plus.js` (eigene Stufen statt `UPANIM`/`WEG`), Schließen beim Tastatur-Abgleich in `chVV` (`08-chat.js`), Test „Plus-Panel im Chat …“.
Über die Leiste fahrende Bereiche: Liste `NB_OVER` in `22-leiste-unten.js` (setzt `body.nbu`), CSS mit gleichem Selektor am Ende von `app.css`; Test „Freunde-Bereich (09.12.) …“.
**Neuer Bereich von unten:** Keyframe mit `translateY(100%)` anlegen und den Namen in `UPANIM` eintragen, Eintrag in `WEG`, Tests „Regel: alles, was von unten erscheint …“ und „Regel: Menüs von unten lassen sich nach unten wegwischen …“.

---

## 3 Seiten von rechts, Zurück, Wischen zwischen Seiten

*Fallen dazu: `docs/FALLEN.md` Abschnitt 3.*

1. **Seiten von rechts** fahren in **0,5 s** mit der Apple-Kurve herein. Die Seite darunter weicht wie bei iOS um 30 % nach links aus und wird **12 % dunkler**. Beim Zurück (Pfeil oder Wischen) kommt sie mit. (Ersetzt seit 09.12.2026 „Seite darunter steht fest“.)
2. **Zurückwischen** von links nach rechts geht auf jeder Vollbildseite, egal wo man ansetzt, Ebene für Ebene bis zur Seite mit Leiste. Die obere Seite folgt dem Finger. Ausgenommen sind Eingaben, Karte, Regler und seitlich wischbare Leisten.
3. **Eine Wisch-Schwelle für alles** (Zurückwischen, Seitenwischen, Wegwischen, Reiter): über die Hälfte gezogen **oder** mit Schwung geschnippt (> 0,35 px/ms), sonst zurückfedern. Bricht iOS die Geste ab (touchcancel statt touchend, z. B. Finger am Bildschirmrand), zählt nur der Weg: über die Hälfte = Ziel, nicht „zurück“ (Ferdinand 09.12.2026, Punkt 2: „nach vollem Wisch springt die Seite zurück“; umgesetzt im Seitenwischen `21b-seitenwischen.js`, beim Rauswischen aus dem Chat und beim Zurückwischen `21-zurueckwischen.js`).
4. **Zurück und Schließen führen genau dorthin, wo man herkam** (Höhe, Reiter, Tag, Scrollstand, offenes Menü, Kartenausschnitt). Ausnahmen: abgeschlossene Aktionen (Reise anlegen, Navigation starten) und der Umschalter Suche · Gemerkt · Plan. Eine Karte, die von einer Seite ganz verdeckt ist (Planer, Reiseeinstellungen auf dem Telefon), bewegt sich währenddessen nicht und steht nach dem Schließen genau wie vorher, auch wenn man dort etwas geändert hat (Ferdinand 09.12.2026).
5. **Wischen zwischen den Hauptseiten der Leiste** folgt dem Finger 1:1. Auf der Karte geht es nur vom rechten Rand aus (22 px). Auf Chat-Zeilen der Chat-Übersicht ebenso nur vom Rand (22 px links/rechts), weil die Zeilen eigene Wischgesten haben (Ferdinand 09.12.2026, Block 9 Nr. 14). Über die erste oder letzte Seite hinaus wirkt ein Gummiband (gebremst ziehen, zurückfedern).
6. **Leisten-Knopf antippen:** Die Seite wechselt sofort. Beim Drücken bläht sich die Auswahl-Kapsel zur Glaslinse auf (größer, heller Glanz) und gleitet federnd unter den Finger, beim Loslassen schrumpft sie zurück, wie bei iOS 26 / WhatsApp, ohne Vibration. **Aufblähen und Schrumpfen dauern je 0,6 s** (Feder-Kurve), die Glasschicht blendet in 0,4 s; das ist bewusst doppelt so langsam wie andere kleine Effekte (Ferdinand 09.12.2026: „blitzt nur kurz auf“, gewählt „Alles doppelt so langsam“). **Erneut antippen** (Punkt ist schon offen): Die Linse pulst an Ort und Stelle, der Bereich springt zur Startansicht und scrollt nach oben. Karte: alles Offene schließt (Ortskarte, Tagesplan-Bereich, Suche, Menüs), der Ausschnitt bleibt stehen. Profil: erster Reiter. Andere Seiten: offene Menüs und Filterbereich zu (Ferdinand 09.12.2026).
7. **Reiter innerhalb einer Seite** schieben, auch per Wisch 1:1, die Kapsel gleitet mit. Am ersten Reiter wirkt ein Wisch nach rechts als Zurück.
8. **Reise öffnen:** Die Kachel wächst zur Reiseseite und schrumpft beim Schließen zurück. Ein Profil, das man aus einem Profilbild öffnet, kommt nur von rechts (kein fliegendes Bild).
9. **Bewusst kein Wischen:** im Chat nicht zum nächsten Chat (links = antworten, rechts = zurück) und im Tagesplan nicht zum nächsten Tag. Der Tageswechsel geht per Tipp, dann schiebt der Tag aus seiner Richtung herein (Folgetag von rechts).
10. **Eigenes Wischen vom linken Rand fängt die Zurück-Geste von iOS ab** (Safari und Home-Bildschirm-App, Rand < 24 px, außer auf Knöpfen). Sonst laufen zwei Gesten gleichzeitig: iOS schiebt sein Bild der vorigen Seite mit, und die Seite erscheint doppelt (Ferdinand 09.12.2026, IMG_3391). Gilt für jede Seite mit eigenem Zurückwischen.

**Im Code:** Rand-Abfang in `21-zurueckwischen.js` (touchstart) und im Chat-Wischen (`08-chat.js`); `swbAdd` in `21-zurueckwischen.js` (neue Vollbildseiten dort eintragen + Test „Regel: Zurückwischen auf Vollbildseiten …“); Verlauf `pgFrom`/`pgBack`, `RETW`, `mapSnap` (neue Bereiche über `[hidden]` direkt unter `body`, dann greift `RETW`); Seitenwischen `21b-seitenwischen.js` (neue Leisten-Seite: `SWP_PG` + `SWP_R`, Zeichenfunktion prüft `SWP.keep`); Seite darunter `underAnim`/`UNDER_X`/`UNDER_B` in `26-effekte.js`, beim Zurückwischen `.swb-dim`, im Chat `.ch-udim` (alle 12 %, Test „Regel BEWEGUNG.md Block 3 …“); Schwelle `wischGo`/`WISCH` in `26-effekte.js`.

---

## 4 Kleine Menüs, Pop-ups, Tippen

*Fallen dazu: `docs/FALLEN.md` Abschnitt 4.*

1. **Kleine Menüs am Knopf** (+, ⋯) wachsen als Ganzes leicht federnd aus dem angetippten Knopf.
2. **Öffnet ein Pop-up direkt mit Tastatur,** blendet es nur ein, ohne Bewegung (sonst schiebt iOS an eine Zwischenstelle).
3. **Tippen außerhalb eines Menüs** schließt nur das Menü. Die Ebene darunter löst dabei nichts aus. Das gilt auch für das Plus-Menü am Globus im Profil (Neue / Vergangene Reise): Ein Tipp auf den Globus schließt nur das Menü (Ferdinand 09.12.2026).
4. **Rückmeldung beim Tippen:** Runde Knöpfe geben auf 92 % nach und federn zurück, Kapseln und Kacheln auf 96 %, große Karten auf 98,5 %. Listenzeilen werden kurz grau hinterlegt, Symbole ohne Fläche und Textverweise kurz blasser. Die Leiste unten hüpft nicht als Ganzes, ihre Rückmeldung ist die Glaslinse (Block 3 Nr. 6, seit 09.12.2026). Ausgenommen sind Eingaben, Karte, Griffe, Chat-Blasen und Foto-/Story-Vollbild.
5. **Langes Drücken:** Das Element drückt kurz ein, hebt sich auf etwa 108 % mit Schatten, der Rest wird dunkler (ohne Weichzeichner), und das Menü federt daneben auf.
6. **An/Aus-Schalter wie iOS 26:** Größe wie iOS, 51 × 31 px, Knopf 27 px (alle Bauarten gleich, Ferdinand 09.12.2026: 25 % größer). **Nur der Schalter reagiert:** Die Zeile darum gibt beim Tippen keine Rückmeldung (kein Grau, kein Nachgeben). Beim Drücken auf den Schalter dehnt sich der Knopf zur Glaslinse (scale aus der Mitte plus translate zur Innenseite, nie `transform-origin` wechseln), er gleitet leicht federnd (0,38 s, nur `transform`), die Fläche wird weich blau (an) bzw. grau (aus) (0,3 s). Wird der Schalter beim Antippen neu gezeichnet, läuft derselbe CSS-Übergang (`swGlide`), keine Web-Animation auf `::after`.

**Im Code:** `FX`/`from()` in `01-grund.js`; Tipp außerhalb `MENUS`/`ABOVE` in `18-aktionen.js` (neue schwebende Menüs ohne Hintergrund dort eintragen; Menüs, die per Klasse statt `hidden` aufgehen, mit Selektor des offenen Zustands, z. B. `.wm-box.addon .wm-addm`, und in `closeMenus` schließen); Tippen `fxp*`/`FXP_SEL`/`FXP_OWN`/`FXP_NO`, `fxLift`, Schalter `SWK`/`swGlide` in `26-effekte.js` (Zeilen mit Schalter sind in `fxp` ausgenommen), Größe und Knopf in der Schicht „REGEL An/Aus-Schalter wie iOS“ am Ende von `app.css`; Test „Schalter wie iOS (09.12.) …“.

---

## 5 Tastatur

*Fallen dazu: `docs/FALLEN.md` Abschnitt 5.*

1. **Die Tastatur verdeckt nie ein aktives Feld** und auch nicht dessen Vorschläge, überall.
2. **Felder und Flächen fahren gleichzeitig mit der Tastatur** auf und zu, nie hinterherspringen.
3. **Flüssig-Regel:** Bei Tastatur auf/zu nie `height`/`padding`/`max-height`/`top`/`bottom` Bild für Bild ändern (weder per rAF noch per CSS-Übergang). Die Endlage wird einmal sofort gesetzt, sichtbar gleitet es nur per `transform` von der alten Lage auf 0 (FLIP). Kurve `--kbease` = `cubic-bezier(.38,.7,.125,1)`, Dauer **0,5 s auf und zu** (wie die iPhone-Tastatur). Bei Unterbrechung geht es von der sichtbaren Lage weiter.
4. **Wird die Tastatur bei offenem Feld höher** (Emoji), gleitet das Feld einmal gleichmäßig über die neue Tastaturkante, wie bei WhatsApp (Ferdinand 09.12.2026). iOS verschiebt dabei selbst den sichtbaren Bereich (`visualViewport.offsetTop`), außerhalb von JavaScript und nicht abstellbar. Seit v960: diese Verschiebung **mitnutzen statt bekämpfen**. Chat-Höhe = sichtbare Höhe + offsetTop, damit fährt die Eingabe mit iOS von selbst flüssig mit; nur der Kopf bleibt per `--cht` stehen. Die App gleitet sofort nur den Rest (Tastatur-Zuwachs minus erwartete Verschiebung, gemerkt je Gerät/Modus in `rp-chkbp` als Zuwachs zur schon bestehenden Verschiebung, denn nach Emoji → Text bleibt die Seite verschoben, v964); höchstens so viel, wie die Seite noch Platz zum Schieben hat, v978, bei Ruhe einmal angleichen. Seite nicht zurücksetzen, bis die Tastatur zugeht (`KBFREE`); beim Schließen nimmt iOS seine Verschiebung selbst zurück, die App misst vorher/nachher mit derselben Verschiebung und setzt erst nach dem Gleiten zurück (v974). Während jedes Gleitens ist der Schreib-Strich unsichtbar (iOS zeichnet ihn sonst schon an der Endlage, v974). Nie gegen iOS zurücksetzen, nie die Eingabe per JavaScript der Verschiebung nachführen. Der Kopf bleibt stehen, indem die App während jedes Wechsels **in jedem Bild** (`requestAnimationFrame`) die Verschiebung liest und `--cht` setzt (`chHdLoop`), nicht nur bei Ereignissen, denn iOS meldet sie nicht immer (Ferdinand 09.12.2026: Kopfzeile rutschte kurz hoch und runter, v995).
5. **Die Kartensuche öffnet ohne Tastatur,** erst Antippen des Felds öffnet sie. Ziehen eines Bereichs nach unten schließt die Tastatur.
8. **Mit offener Tastatur verschiebt sich die Seite nie durch Ziehen** (Ferdinand 09.12.2026, Punkte 1+2). iOS würde sonst die ganze Seite mitziehen, wo kein Inhalt selbst scrollt (z. B. Umschaltleiste Suche · Gemerkt · Plan), und zurückfedern lassen. Die Umschaltleiste steht fest; gezogen wird nur am Griff. Auch senkrechtes Ziehen im Textfeld verschiebt nichts (waagerecht bleibt für Text und Cursor frei). Listen scrollen normal. Ziehen am Griff **nach oben** bei hoher Stufe gibt einen leichten Gummiband-Zug (höchstens 28 px, zäh) und federt zurück; die Tastatur bleibt dabei offen. Nur Ziehen nach unten nimmt sie mit.
6. **Unterer Sicherheitsrand** nur als `var(--sab)` bzw. mit Tastatur als `var(--shsab,var(--sab))`, nie `env(safe-area-inset-bottom)` direkt.
7. **Tests mit Tastatur** erst nach ~450 ms simulieren und in Bereichen von unten mit `{safe:{top:47,bottom:34}}` laufen lassen.

**Im Code:** Chat `chSetH`/`CHKBT` in `08-chat.js`. Alle übrigen Ebenen über die gemeinsame Funktion `kbFlip` in `09-profil.js` (seit v940): `upd`/`kbPin` setzen die Endlage einmal (`sh-kb`/`--shkb`, `kb-dock`/`--dkkb`, `kbFloat`, `kbPlace`, `--kbh`), `kbFlip` misst vorher/nachher und lässt die Flächen (`kbEls`: Bereiche, Pop-ups, feste Fußzeilen, `.kbdock`, schwebende Menüs, Reise-Suche) per `transform` gleiten. Listen, die dabei kürzer werden, bleiben bis zum Ende der Bewegung unten verlängert, stand die Liste am Ende, fährt ihr Inhalt mit hoch (`kbLate`). `.kbnow` schaltet Übergänge für das Setzen kurz aus. Anmeldung: `giFlip`. Höhere Tastatur (Emoji) in Bereichen/Pop-ups: `upd` setzt die Endlage sofort ohne Gleiten, `KBFREE` lässt iOS 650 ms scrollen, danach `kbSettle` (Stand v940; das Warten bis Ruhe wie im Chat, v947, ruckelte am iPhone und ist zurückgenommen, Ferdinand 09.12. 17:44 – neu messen mit `?kbdiag`). Neue Ebenen mit Feldern in `kbEls` aufnehmen (Test „Tastatur überall flüssig …“). **Inhalt ändert sich bei offener Tastatur** (Tippen filtert Treffer, Auswahl fügt Chips ein): Der Bereich wird nie kleiner, sonst wandert das Feld bei jedem Buchstaben nach unten; dafür `kbHold(feld, änderung)` (hält die Höhe als `min-height`, freigegeben im selben Schritt wie `sh-kb`, gleitet also mit). Felder werden dabei nie ersetzt oder verschoben (Fokus und Tastatur bleiben), Knöpfe in solchen Listen nehmen beim Antippen keinen Fokus (`mousedown` → `preventDefault`), und was durch neue Zeilen darüber verrutscht, gleitet (0,3 s, Ruhig) statt zu springen (Ferdinand 09.12.2026, „Neue Gruppe“; Test „Neue Gruppe (Punkt 9) …“). Seit Entwurf B (v994): Die Profilbild-Reihe der Gewählten erscheint/verschwindet oben, Umschalter und Liste darunter gleiten (Anker `.chg-seg`, sonst `.frs`); der Umschalter Freunde | Gruppen wechselt den Inhalt sofort, ohne Übergang. Seite nie verschieben mit Tastatur: `KBPAN`/`kbPanCan` in `09-profil.js` (Ziehen ohne scrollbaren Inhalt wird abgefangen), `#kvSel{touch-action:none}`; Gummiband `SHRB` im Blatt-Ziehen `15-blatt-navigation.js` (Test „Suche groß mit Tastatur …“). Ein Bereich darf sich mit Tastatur kompakter stellen (z. B. „Standort setzen“: Karte wird ein 64-px-Streifen, Kommentar einzeilig, 09.12.2026), aber nur über die einmal gesetzte Klasse `.sh-kb`, nie als Übergang auf Höhen. Diagnose am iPhone: `?kbdiag` in Safari.
**Lehre (Chat, Emoji-Wechsel, `?kbdiag` IMG_3388–3395):** sofort zurücksetzen → Schaukeln; selbst gleiten ohne Ausgleich → iOS scrollt trotzdem; iOS machen lassen und danach angleichen → Feld geht erst zu hoch, dann runter; live per JavaScript ausgleichen → hinkt ein Bild hinterher, zuckt (v955/v957). iOS-Verschiebung und eigene Höhe addieren sich: wer beides macht, schießt um die Verschiebung über. Diagnose auch in der Home-Bildschirm-App: im Chat „/kbdiag“ senden (an/aus). Außerdem (v935): Beim Emoji-Wechsel verschiebt iOS die Seite kurz selbst (`visualViewport.offsetTop`-Zwischenwerte). Diesen Zwischenwerten nie per `transform` folgen (das Feld wandert, iOS rechnet nach, es schaukelt). Während eines Höhenwechsels 500 ms nicht nachführen, danach einmal. Safari hat (Stand 12/2026) weder `interactive-widget=resizes-content` noch die VirtualKeyboard-API, `visualViewport` ist der Weg.

---

## 6 Scrollen und Köpfe

*Fallen dazu: `docs/FALLEN.md` Abschnitt 6.*

1. **Ein fester Kopf oben wackelt nie,** auch nicht beim Überscrollen am Anfang. Behälter mit festem Kopf federn dafür nicht nach.
2. **Scrollkopf wie iOS:** Der große Titel schrumpft beim Scrollen in den Kopf, das Glas im Kopf erscheint erst beim Scrollen. Das Titelbild (Reise, Profil) zieht langsamer mit (Parallaxe). Es wächst nicht beim Herunterziehen, weil das Regel 1 widerspräche.
3. **Keine Seite lässt sich seitlich verschieben.** Ausnahmen sind nur Inhalte, die das brauchen (Karte, Wischleisten).
4. **Der Entdecken-Feed rastet ein wie TikTok,** in voller Höhe, ohne Zoom.
5. **Listen und Suchergebnisse** blenden beim Öffnen alle zusammen weich ein, nicht gestaffelt. Treffer beim Tippen erscheinen sofort, ohne Bewegung.
6. **Herunterziehen zum Aktualisieren** zeigt den iOS-Kreisel, einheitlich in Chats, Entdecken und Mitteilungen.
7. **Leiste unten (Telefon hoch) wird beim Scrollen klein und groß** (nach unten klein, nach oben groß; klein auch bei offenem Bereich von unten). Beide Richtungen gleich: nur per `transform: scale(.8)` von der Unterkante aus, 0,3 s, Kurve Ruhig. Breite, Höhe, Abstände und Symbolgrößen ändern sich nie (Ferdinand 09.12.2026: „Kleinwerden smooth, Großwerden springt“ – vorher liefen `max-width`/`padding`/`height` als Übergang). **Nur ganze Seiten bewegen die Leiste:** Scrollen in einem Fenster innerhalb einer Seite (z. B. die offene Tagesleiste links auf der Karte) lässt sie stehen (Ferdinand 09.12.2026).
8. **Seitliche Leisten scrollen nativ wie iOS:** mit Schwung durchlaufen, am Ende leicht zurückfedern (`overflow-x:auto`, `overscroll-behavior-x:contain`). Die App fängt waagerechtes Wischen darin nie ab und scrollt nie selbst per `scrollLeft` nach, auch nicht mit offener Tastatur (Ferdinand 09.12.2026, Filter-Kacheln der Suche).

**Im Code:** fester Kopf `OVSTK`/`ovMark`/`.ov-fest` (neue Köpfe dort aufnehmen, Test „Regel: fester Kopf oben wackelt …“); Scrollkopf `schApply`; seitlich Test „Regel: keine Seite lässt sich seitlich verschieben“ (neue Seiten ergänzen); Kreisel: gemeinsame Funktion `ptrAdd` in `26-effekte.js` (Kreisel und Inhalt nur per `transform`, einmal je Bild, beim Loslassen gemeinsam mit der Apple-Kurve; neu gezeichneter Inhalt behält während des Ladens seine Lage). Neue Seiten mit Herunterziehen dort anschließen. Entdecken und Mitteilungen laden dabei nichts doppelt (alles kommt ohnehin live), sie zeichnen nur neu. Das gilt auch für die Chat-Übersicht: Ziehen verbindet sie nicht neu (das leerte die Liste kurz → Zucken, 09.12.). Allgemein: Während des Ziehens wird der Inhalt nie geleert oder per FLIP verschoben (`!PTR.g` in `fxListWrap`/`chLsPut`), und das Ziehen startet überall im Inhalt, auch auf Fotos (seitliches Wischen erkennt der erste Zug). Leiste klein/groß: `body.nbsm`/`body.nbo` in `22-leiste-unten.js` (dort auch Glaslinse `.tlens`, Schrumpfen `.tlout`, und `tbHome`; die Linse nie per transform auf `.tabbar`, nur auf `#tbPill`), Fenster in der Seite, die die Leiste nicht bewegen: Liste `NB_WIN` in `22-leiste-unten.js` (neue dort eintragen, Test „… Block 6 Nr. 7 …“); CSS `body.k2e:is(.nbo,.nbsm) .tabbar` in `app.css`; Ziehen auf der verkleinerten Leiste rechnet in `09-profil.js` (`place`) Bildschirm-px in Leisten-px um. Test „Regel BEWEGUNG.md Block 6: Leiste unten …“.

---

## 7 Fotos und Stories

*Fallen dazu: `docs/FALLEN.md` Abschnitt 7.*

1. **Ein Foto fliegt aus dem Vorschaubild ins Vollbild** und beim Schließen zurück an seinen Platz, auch nach dem Herunterziehen.
2. **Wischen nach unten schließt jede Foto- und Story-Vollansicht:** Das Bild folgt dem Finger (auch seitlich) und wird kleiner, der Hintergrund blendet aus, die Knöpfe verschwinden. Ab der Schwelle oder mit Schwung schließt es, sonst federt es zurück.
3. **Fotowechsel** wie in der Fotos-App: schieben, 1:1 mit dem Finger. **Stories zwischen Personen:** Würfel drehen wie Instagram, innerhalb einer Person schnell weiter.
4. **Zoom** federt an der Grenze zurück, Kleinziehen schließt nicht. Kein Safari-Seitenzoom in Vollbildern.
5. **Fotos mehrfach auswählen:** Das Foto schrumpft auf 88 %, und eine blaue Reihenfolge-Nummer ploppt oben rechts.
6. **Hochladen:** Die Vorschau ist sofort da, aber blass. Ein feiner weißer Ring füllt sich, fertig heißt kräftig mit Haken.
7. **Story veröffentlicht:** Sie schrumpft und fliegt in den eigenen Kreis der Stories-Leiste, dort dreht der Ring bis zum Hochladen, dann wird er farbig.
8. **Vollbild im Entdecken (Ferdinand 09.12.2026, Punkt 7):** Dezenter Knopf oben rechts auf dem Foto. Griff, Stories und Leiste unten verschwinden, Foto und Aktionen bleiben, man scrollt weiter durch die Beiträge. Der Feed gleitet von seiner alten an die neue Lage (0,35 s, Apple-Kurve, nur transform), derselbe Beitrag bleibt stehen. **Verlassen nur über denselben Knopf,** kein Wischen (Seitenwischen ist im Vollbild aus; das ist keine Foto-Vollansicht im Sinne von Nr. 2).
9. **Videos im Entdecken (Ferdinand 09.12.2026, Punkt 8):** Nur das Video des sichtbaren Beitrags läuft, stumm und in Schleife; alle anderen stehen, auch beim Verlassen von Entdecken. Tippen aufs Video pausiert bzw. startet es; dabei erscheint in der Mitte kurz ein dezentes Play-/Pause-Symbol (dunkles Glas, 0,75 s: einblenden mit leichtem Wachsen, stehen, ausblenden, Apple-Kurve, nur transform/opacity). Direkt darunter sitzt dauerhaft ein kleiner Ton-Knopf; beide mittig in der freien Fotofläche über dem Text (`dcVidPlace`), nie auf dem Text; Ton an gilt dann für alle Videos. Ein selbst pausiertes Video startet beim Scrollen nicht von allein wieder.
10. **Leiste unten im Foto-/Story-Vollbild ganz weg** (Ferdinand 09.12.2026): Öffnet sich ein Foto oder eine Story im Vollbild (auch aus der Ortskarte oder einem anderen Bereich von unten), verschwindet die Leiste vollständig und erscheint erst nach dem Schließen wieder. Gilt für alle Vollbild-Ansichten (`NB_FULL` in `22-leiste-unten.js`, neue dort eintragen).

**Im Code:** Foto-Flug `phIn`/`phOut` in `01-grund.js`; Schließen `phPull`/`pullDown`/`dragDownClose` in `19-start-rueckblick.js` (neue Foto-Ansichten immer daran anschließen); `noPinch` in `09c-highlights.js`; Upload `UPFX`, Story `STUP` in `26-effekte.js`; Entdecken-Videos `dcVidSync`/`dcVidTap`/`dcVidSnd` in `06-kommentare-entdecken.js`.

---

## 8 Laden und Rückmeldung

*Fallen dazu: `docs/FALLEN.md` Abschnitt 8.*

1. **Erst laden, dann zeigen.** Laden: Der Umriss der kommenden Zeilen atmet ruhig (~1,6 s), ohne Glanzstreifen und ohne Kreisel. Ausnahmen sind nur der drehende Story-Ring und der Kreisel beim Herunterziehen. Fotos blenden weich ein. Diagnosen sind nie sichtbar (nur hinter `?bootdiag`).
2. **Zahlen stehen sofort da,** überall in der App. Nichts zählt oder rollt hoch, weder beim Öffnen noch bei einer Änderung (Ferdinand 09.12.2026, ersetzt „Zahlen rollen“). Das Leistensymbol füllt sich weich, ohne Hüpfen.
3. **Erfolg:** Ein Haken zeichnet sich im blauen Kreis, ein Herz ploppt leicht federnd, das Lesezeichen füllt sich mit kleinem Ploppen. Keine Funken.
4. **Kopiert / Geteilt / Link:** Das Symbol im Knopf wird ~1,5 s zum blauen Haken, ohne Meldung.
5. **Fehler:** Das Feld schüttelt kurz und bleibt gedämpft rot umrandet (#C4584F) bis zur Korrektur, mit einem Satz darunter. Eine nicht gesendete Nachricht wackelt, wird blasser und bekommt ein gedämpft rotes !. Antippen sendet erneut.
6. **Kein Internet:** Eine graue Glasinsel „Offline“ federt oben herein und bleibt. Bei Rückkehr steht kurz „Wieder online“ da.
7. **Feiern:** Konfetti (Pastell-Tagesfarben, ~1,5 s) nur bei großen Momenten (Reise geschafft, neues Land, erste Reise). „Tag erledigt“ bekommt nur einen sanften Schimmer mit wenigen Funken.
8. **Leere Bereiche:** Ein feines Linien-Symbol schwebt langsam (~3 s) auf und ab, darunter stehen Satz und Knopf. **Animierte Symbole** passend je Symbol: Die Glocke wackelt bei neuer Mitteilung, der Papierflieger zischt beim Senden ab und kommt zurück, das Lesezeichen füllt sich.
9. **Weich überblenden:** Hell/Dunkel (~0,4 s, Farben und Karte), nach dem Anmelden (~0,4 s), neues Profil-/Titelbild (0,3 s).
10. **Bewerten:** Die Auswahl gleitet zur Stufe. Bei Outstanding, Must Have und Highlight schimmert kurz der Kreis. **Reise-Fortschritt:** Der Ring füllt sich beim Öffnen der Reiseseite, die Zahl steht sofort da.
11. **„mehr“ bei langem Text** klappt weich auf (~0,3 s), der Inhalt darunter gleitet mit, „mehr“ blendet aus.
12. **Glas:** fester, feiner heller Glanz an der Oberkante, ohne Bewegung.
13. **Wetter-Symbole** (falls die App einmal Wetter zeigt) bewegen sich nur einmal beim Erscheinen.

**Im Code:** `skel()`, `IMGSEEN`, `data-roll` (nur noch Markierung, ohne Animation, Test „Regel BEWEGUNG.md Block 8 Nr. 2 …“), `tbFill`, `netIsland`, `FXT`, `fxCopied`, `fxBad`/`fxErrField`, `confetti`/`sparks`/`fxMilestones`, `emIc`, `fxXfade`/`FXVT`, `fxRateFx`, `rspRing`, `fxExpand` in `26-effekte.js`; Laden nach Anmeldung `bootWait`/`GATELOAD` in `09-profil.js`. Kleine Lade-Zeichen (`.ldspin`, `.loc-st .spin`) atmen mit `skBreath` statt zu drehen (Test „Regel BEWEGUNG.md Block 8 …“).

---

## 9 Listen, Chat, Karte

*Fallen dazu: `docs/FALLEN.md` Abschnitt 9.*

1. **Listen: alles gleitet.** Eine gezogene Zeile hebt sich mit Schatten an, die anderen gleiten aus. Gelöschtes faltet sich zusammen, Neues gleitet herein. **Tagesleiste auf der Karte (Ferdinand 09.12.2026, Punkte 4+5):** Ein hineingezogener Ort schwebt als Karte über dem Finger und folgt ihm 1:1, ohne Einrasten; nur die Einträge gleiten an der passenden Stelle sanft beiseite (mit Ruhezone, kein Hin und Her). Orte in der offenen Leiste hebt man wie Kartenpunkte an: 0,3 s halten, Leuchtring unter dem Finger, dann gleiches Schweben und Beiseitegleiten. Aus der Leiste herausgezogen zeigt die Karte gedämpft rot „Loslassen zum Entfernen“; Loslassen fragt „Nach Gemerkt“ oder „Löschen“ (Abbrechen lässt alles, wie es war). **Die Rückfrage ist ein Menü an der Zeile** (Entwurf C, Ferdinand 09.12.2026): Die Zeile gleitet von der Loslass-/Wischstelle an ihren Platz und hebt sich dort federnd an (108 %, Schatten, 0,32 s), der Rest wird 12 % dunkler (ohne Weichzeichner), das Glas-Menü (Titel „Aus Tag n entfernen“, Nach Gemerkt blau, Löschen gedämpft rot, Abbrechen grau) federt direkt darunter aus der Zeile (darüber, wenn unten kein Platz ist). Tipp daneben = Abbrechen; Schließen sofort.
2. **Neues von anderen** ist kurz zart blau hinterlegt und verblasst in 2 s.
3. **Zeile wischen:** Die Fläche dahinter färbt sich gedämpft (rot löschen, blau gelesen), das Symbol bleibt gleich groß. **Löschen ist überall Wischen von rechts nach links** (Ferdinand 09.12.2026). In der Tagesleiste auf der Karte folgt die Zeile dem Finger, dahinter „Entfernen“; über die Wisch-Schwelle kommt dieselbe Rückfrage wie beim Herausziehen (Gemerkt/Löschen), gelöscht wird erst nach Bestätigung, sonst gleitet die Zeile zurück.
4. **Chat wie iMessage:** Die eigene Blase steigt aus dem Eingabefeld auf, fremde gleiten weich herein, „Tippt“ = drei hüpfende Punkte, eine Reaktion ploppt leicht federnd.
5. **Abstimmung:** Die Balken wachsen weich, die Zahlen stehen sofort da, die eigene Wahl bekommt einen Haken. **Sprachnachricht:** Die Wellen tanzen bei der Aufnahme, beim Abspielen füllt sich die Wellenform von links blau.
6. **Karte lebendig nur beim Wechsel:** Bei Tages-/Reisewechsel zeichnet sich die Route entlang, und die Punkte ploppen nacheinander auf. Beim Schieben und Zoomen bleibt alles ruhig. Der eigene Standort pulsiert.
7. **Kartenflug nach Entfernung:** bis 50 km gleiten (0,8 s), bis 2.000 km Bogen (1,5 s), darüber über den Globus (2,5 s).
8. **Kartenpunkt antippen:** Er wächst federnd zur Nadel mit Symbol und schrumpft beim Schließen zurück. **2D ↔ 3D:** weich kippen ~0,6 s, die Gebäude wachsen mit, keine Feder. **Standorte von Freunden** gleiten ~1 s zur neuen Stelle, ohne Spur.
9. **Ort merken:** Das Lesezeichen ploppt, die Zahl am Gemerkt-Knopf steht sofort da. **Einplanen:** Der Punkt färbt sich in die Tagesfarbe, die Stopp-Nummer ploppt, die Route zeichnet sich weiter. **Abhaken:** Der Haken zeichnet sich, Zeile und Punkt werden blasser, durchgestrichen wird nichts. Bei „Erledigte ausblenden“ faltet sich die Zeile danach weg. Nichts fliegt.
10. **Unterwegs:** Die zurückgelegte Strecke wird blass/grau, die Linie bleibt sonst ruhig.
11. **Ortskarte seitlich wischen** = nächster/voriger Stopp des Tages, die Karte gleitet mit. Der Wisch auf der Ortskarte gewinnt gegen das Seitenwischen vom Rand. **„Auf Karte zeigen“:** Die Seite gleitet weg, die Karte fliegt zum Ort, der Punkt wird zur Nadel, die Ortskarte fährt hoch.
12. **Profil-Weltkarte:** Die Länder färben sich nacheinander (Reihenfolge der Reisen, ~1,5 s), die Zähler stehen sofort da.
13. **Profil-Weltkarte, Fotokreis antippen** (Entwurf A Fotokreise, Ferdinand 09.12.2026): Der Kreis wächst leicht federnd (~0,3 s) und bekommt einen blauen Rand, die Glas-Karte der Reise gleitet unten in der Karte ein (0,3 s, Apple-Kurve). Sammelkreis antippen: Die Karte zoomt hinein (0,65 s), bis die Reisen einzeln stehen.
14. **Chat-Übersicht wie WhatsApp** (Ferdinand 09.12.2026, Punkt 7): Zeile nach rechts wischen zeigt „Ungelesen“ (bei ungelesenen „Gelesen“, blau), nach links „Mehr“ (grau) und „Archivieren“ (gedämpft grün), wie IMG_3398. Die Zeile folgt dem Finger 1:1. Über die Hälfte der Knopfbreite oder Schwung: Knöpfe bleiben offen, sonst federt sie zurück (0,3 s). Über 60 % der Zeilenbreite löst der äußere Knopf direkt aus (füllt die Fläche). Antippen woanders schließt. „Mehr“ öffnet erst beim Antippen einen Bereich von unten im Aufbau von IMG_3399 (Kopf Profilbild + Name + ×, Insel Stumm · Info · Fixieren · Leeren, eigene Insel „Chat löschen“ rot). **Gedrückt halten (0,45 s):** Vorschau des Chats oben (nicht als gelesen markiert), Menü darunter, beide wachsen kurz federnd herein (0,32 s); Hochschieben des Menüs verkleinert die Vorschau gleichmäßig (nur transform). **Fixierte Chats** (bis zu 3) stehen oben als runde Profilbilder in einer Reihe (68 px). **Archiv:** Zeile „Archiviert“ oben, die Liste kommt wie eine Seite von rechts (Block 3 Nr. 1), neue Nachrichten holen Chats nicht zurück; archivierte zählen nicht an der Zahl.

**Im Code:** Tagesleiste `kvDropHint`/`kvDropAt` (Karte `#kvLift` ohne Übergang), Halten/Verschieben/Herausziehen `KVLP`/`KVRD` in `24-karte-v1.js`, Menü an der Zeile `kvRowAsk`/`KVRM`/`#kvRm` (Test „Tagesleiste (Punkte 4+5 …“); `flipSnap`/`flipPlay`, `fxNew`, `fxListWrap`, Chat `chFxSnap`/`chFxPlay`/`chCommit`/`CHFAIL`, Karte `mfxIntro`/`mkiNeedle`/`fxMapPatch`/`FXFLY`/`fxB3dGrow`/`frlGlide`/`mfxPlanFx`, Ortskarte `cardSwList`, Weltkarte `WMFX` in `26-effekte.js` (färbt die Länder-Ebenen `wml`/`wmlp` und die Fotokreise `wmc` nacheinander), Antippen `wmSel` in `09j-weltkarte.js`. In Klicktests (`?rptest`) sind `MFX.on` und `FXFLY.on` aus, eigene Tests schalten sie ein.
Chat-Übersicht: Wischen/Gedrückthalten/Archiv/Fixieren in `08i-chat-gesten.js` (privat in `chcfg`: arc, pin, unr), Test „Chat-Übersicht wie WhatsApp (Punkt 7) …“.

---

## 10 Herkunft (zum Nachschlagen)

Entscheidungen Ferdinand: Effekte-Runden 1–6 (09.12.2026, Notizen `effekte-wuensche`, `effekte-wuensche-2`), Regeln vom 07./08.12.2026 (von unten, Wegwischen, Zurückwischen, Verlauf, Kopf fest, Tastatur), Nachschärfen „zuckt“ (09.12.2026, v921–v925), Tastatur flüssig im Chat (09.12.2026, v931–v934), Tastatur flüssig überall (09.12.2026, v940). Diese Datei fasst alles zusammen. Gültig ist nur der Stand hier.
