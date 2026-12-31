# 03 Tagesplan: Tageslinie, kompakter Plan, Plan-Bereich, Stopps, Gemerkt, Platzhalter, Gruppen, Tag wählen, Einplanen

Maßstab ist das **Telefon hoch** (Web: `body.k2e`, Kartenansicht V1 `kv()`). Legende und Pflicht: [../FUNKTIONEN.md](../FUNKTIONEN.md).
Unterkünfte stehen nur noch im Planer → [04-reisen-planer.md](04-reisen-planer.md). Etappen-Menü, Navigation, ÖPNV-Schritte → [02-karte.md](02-karte.md).
Stand Code: main 13.12.2026.

Begriffe: **Planen** = Bearbeiten (`tripmode edit`, `!isRO()`), **Unterwegs/Ansicht** = nur lesen (`isRO()`), **Beobachter** = `isViewerOf(S.cur)` (immer nur lesen, keine Etappen/Routen, kein Gemerkt).

---

## 3.1 Tageslinie links auf der Karte (`#kvLine`)

**Herkunft:** Kartenseite mit gewählter Reise und gewähltem Tag (nicht bei „Alle Tage“).
**Aufbau:** Senkrechte Kette runder Punkte am linken Rand, mittig zwischen Kopfleiste und Tavi-Knopf. Je Stopp ein Kreis in Tagesfarbe mit Stoppnummer (Platzhalter: gestrichelter Kreis ohne Zahl). **Erledigte Stopps** stehen nicht mehr einzeln in der Linie, sondern oben als **ein blasser Stapel** (Kreis mit Haken, zwei angedeutete Kreise dahinter, kleine Zahl oben rechts; Ferdinand 20.12.2026, Entwurf A „Gestapelt“). Tipp auf den Stapel öffnet den kompakten Plan wie jeder Kreis (kein Fächer, Ferdinand 20.12.2026 IMG_3574). Der Stapel gehört zur Liste: iPhone rollt er mit weg, Web verschwindet er beim Weiterblättern mit „+n“ (Web `kv-dg`, iPhone `TagesLinie.stapel`). Heute ist der nächste offene Stopp hervorgehoben (`.nx`); **Unterwegs** steht neben ihm sein Name und die Gehzeit („12 min“ mit Verkehrsmittel-Symbol). Passen nicht alle Stopps hin (40 px je Punkt), zeigen „+n“ oben/unten die verdeckten. Unten ein **+** (nur Planen).

| Element / Geste | Ort · Symbol | Wirkung | Web | iPhone |
| --- | --- | --- | --- | --- |
| Stopp antippen | Kreis in der Linie | Öffnet/schließt den **kompakten Plan** (3.2) | `24-karte-v1.js` · kvplan · G·T | ✅ `Karte/KartenTeile.swift` (Tipp öffnet Plan); heute nächster offener Stopp mit Ring in Tagesfarbe, Unterwegs daneben Name · Symbol · „12 min“ (16.12., wie Web kv-nxl) |
| „+n“ oben/unten | kleine Kapsel über/unter der Kette | Blättert den sichtbaren Ausschnitt (`kvOff`) | `24` · kvshift · C | ⚠️ iPhone anders (Ferdinand 20.12.2026: „Scrollen in der kleinen Tagesleiste soll flüssig sein“): kein „+n“, die Linie **rollt flüssig** mit dem Finger (höchstens 8 Kreise sichtbar, weiche Kanten oben/unten, wo noch etwas kommt; öffnet um den nächsten Stopp). Vorher Blättern in Achterschritten erst nach dem Loslassen (sprang). Web blättert weiter mit „+n“ (`Karte/KartenTeile` TagesLinie, `KarteSeite.zeileInLinie`) |
| + | unter der Kette (nur Planen) | „Ort hinzufügen“: öffnet die Suche mit Quelle „neu“, Treffer landen im gewählten Tag | `18-aktionen.js` · dayadd · C | ✅ (über Plan „Ort hinzufügen“) |
| Leer und Planen | nur das + | Tag ohne Stopps zeigt nur + | `24` · kvLineRender · C | ✅ nur „+“; in der Ansicht (Unterwegs/Beobachter) keine Linie (16.12.) |
| **Linie nach links wischen** (Ferdinand 20.12.2026, Entwurf C „Punktlinie“) | irgendwo auf der Linie | Die Linie folgt dem Finger und **klappt ein**: am linken Rand bleibt eine 18 px schmale Glaslinie mit einem Punkt je Stopp (erledigte blass, nächster heute mit Ring, Platzhalter hohl) und dem Ausklapp-Pfeil › darunter. Kurzes Wischen gleitet zurück. Gemerkt je Gerät (`rp-kvmini`). | `24` · kvMiniSet/KVSW · G·T | ✅ `Karte/TagesLinieEinklappen.swift` (`TagesLinieEinklappbar`, `TagesPunktlinie`), Rechnung Kern `TagesleisteEinklappen`; beim Hineinziehen eines Kartenpunkts zeigt sich die ganze Linie |
| **Punktlinie antippen / nach rechts ziehen** | eingeklappte Linie (Tippziel 44 px) | **Klappt wieder aus** zur normalen Linie; öffnet dabei nicht den Plan | `24` · kvmini · G·T | ✅ gleich |
| Leer und Ansicht | – | Linie und kompakter Plan verschwinden | `24` · C | ✅ |
| Kartenpunkt **in die Linie ziehen** | Ort auf der Karte 300 ms halten, dann auf die Linie ziehen | Schwebende Karte folgt dem Finger 1:1 (`kvDropHint`), Punkte der Linie gleiten an der Einfügestelle auseinander; Loslassen = an dieser Stelle **einplanen** (gemerkter Ort, Ort der Karte, Stopp eines anderen Tages = verschieben). Loslassen auf einem **Platzhalter** = als Alternative hinzufügen. Meldung mit Rückgängig. | `10-karte.js` mvStart · `24` kvDropAt · G·T („mit dem Finger in die Linie ziehen“) | ✅ `Karte/KarteSeite.inLinie`: Ort der Reise 0,3 s halten, auf die Linie ziehen, dort geht an der Einfügestelle eine gestrichelte Lücke auf (Vibration je Stelle); Loslassen = einplanen / vom anderen Tag holen / umsortieren, Meldung mit **Rückgängig**. Loslassen auf einem Platzhalter (mittlere Hälfte) = gemerkter Ort wird Alternative (14.12., `alsAlternative`). Orte der Grundkarte (Cafés …) 0,3 s halten und in die Linie ziehen = neuer Ort an der Stelle (14.12., `poiInLinie`); ein schon vorhandener Ort gleichen Namens (< 120 m) wird stattdessen eingeplant. |
| Stopp halten (iPhone) | – | – | – | ⚠️ iPhone: Kontextmenü „Auf der Karte zeigen“ (gibt es im Web nicht; Web: Halten = Verschieben im kompakten Plan) |
| Tag/Reise wechseln | – | Ausschnitt springt wieder um den nächsten Stopp | `24` · kvCur0 · C | ✅ |

## 3.2 Kompakter Plan (`#kvPlan`, Tipp auf die Linie)

**Herkunft:** Stopp in der Tageslinie antippen.
**Aufbau:** Glasinsel rechts neben der Linie, auf Höhe der Linie, höchstens bis zum Tavi-Knopf; bei halb offenem Tagesplan endet sie über der schwebenden Auswahl „Suche · Gemerkt · Plan“ (Web 21.12.2026). Tag-Kapsel und „+ Ort hinzufügen“ behalten ihre Höhe, nur die Stopps scrollen. Oben links **Tag-Kapsel** (Tagesfarbe, Nummer, „Mo 14. Dez“, „· Ganzer Plan“ bzw. Unterwegs „· Tagebuch“), oben rechts **×**. Darunter die Stopps als Zeilen (Kreis mit Nummer/Haken, Name, kleine Uhrzeit bzw. „2 Alternativen“ bei Platzhaltern). Zwischen zwei Stopps die **Etappe** (Verkehrsmittel-Symbol + Minuten). Unten „+ Ort hinzufügen“ (nur Planen).

**iPhone (14.12.2026, Ferdinand IMG_3476/3477):** Die Leiste wächst an derselben Stelle zur Glas-Insel (kein Popover mit Pfeil, Leiste solange ausgeblendet), gestrichelte Linie zwischen den Stopps, Wege als Kapseln mit echter Dauer (Valhalla/OSRM wie Web, lädt „…“, ohne Weg Schätzung), Platzhalter mit leerem Kreis und „n Alternativen“, Kopf mit ⋯ und × als gleich große Kreise.

| Element / Geste | Ort · Symbol | Wirkung | Web | iPhone |
| --- | --- | --- | --- | --- |
| × | oben rechts | Plan schließen | `24` · kvplanx · G | ✅ |
| Tipp daneben (Karte) | überall außer Plan/Linie/Menüs/Meldung | Schließt den Plan, der Tipp wirkt nicht weiter | `24` · pointerdown · C | ✅ Tipp daneben schließt nur den Plan (14.12.: Insel statt Popover) |
| Tag-Kapsel | oben links | Planen: **Ganzer Plan** = Plan-Bereich (3.3) halbhoch öffnen. Unterwegs: Tagebuch des Tages | `24` · kvfull · G | ✅ „Ganzer Plan“, nur lesend (Beobachter) „Tagebuch“ wie Web `isRO` (16.12.) |
| Stopp-Zeile antippen | Zeile | Plan schließt, Ort wird gewählt (Ortskarte), Karte **zoomt hinein** (mind. Zoom 16, näher bleibt) und legt den Punkt mittig in die freie Fläche über der Ortskarte (Ferdinand 20.12.2026; vorher nur Mitte ohne Zoom, Punkt unter der Ortskarte) | `24` · kvgo → revealPoint(p, 16, true) · G·T („Tagesleiste › Ort antippen …“) | ✅ 20.12.: `KarteSeite.ortAusLeiste` → `KartenSteuerung.ortZeigen` (mind. Zoom 16, Punkt zwischen Kopfleiste und Ortskarte; nach dem Öffnen an deren echter Oberkante nachgerichtet); gilt auch für „Auf der Karte zeigen“ im Halten-Menü der Tageslinie. Vorher nur Ortskarte, Karte blieb stehen |
| Etappe antippen (Planen) | Zeile zwischen Stopps | Klappt darunter den Umschalter **Zu Fuß · ÖPNV · Rad · Auto** auf; Auswahl speichert das Verkehrsmittel der Etappe | `24` · kvleg / lmode · G·T | ✅ |
| Etappe antippen (Unterwegs) | – | Öffnet das Etappen-Menü als Bereich von unten (Routenoptionen) | `24` · kvlegm → openLegModes · T | ✅ 16.12.: Tipp öffnet das Etappen-Menü (vorher klappte auch Unterwegs der Umschalter auf) |
| Navigation je Stopp (Unterwegs) | Knopf an der Zeile | Startet die Navigations-Vorschau zu diesem Stopp | `24` · kvnav → openGo · T | ✅ `KompakterPlan` (14.12.): blauer Standort-Knopf rechts an jedem offenen Stopp im Modus Unterwegs → eigene Vorschau mit Los (02 › 2.10), am Ziel Abhaken |
| **Halten + Ziehen** (umsortieren) | Stopp-Zeile **300 ms halten** | Leuchtring unter dem Finger, kurze Vibration, Zeile hebt sich als schwebende Karte; ziehen = die anderen Zeilen gleiten sanft beiseite; Loslassen in der Liste = **neue Reihenfolge** (gespeichert in `order[tag]`). Scrollt die Liste vorher oder bewegt sich der Finger > 8 px, startet nichts. Nur wenn der Ort im Tag geplant werden darf (`kvCanPlan`). | `24` · KVLP/lift/kvDropAt · G·T („Tagesleiste … Ort gedrückt halten, verschieben“) | ✅ 19.12. wie Web: 0,3 s halten (vorher > 8 pt bewegt = Liste scrollt), Karte hebt genau an der Stelle der Zeile ab und folgt dem Finger („wird Stopp n“, Ferdinand 19.12. IMG_3531: nicht höher als vorher), ihr Platz bleibt leer, die anderen Einträge gleiten in ihn bzw. machen an der Lücke Platz (Ruhezone), am Rand rollt die Liste mit, Loslassen = neue Reihenfolge sofort mit Rückgängig; ohne Bewegung losgelassen passiert nichts (`ZeileHaltenZiehen`, Kern `TagesleisteZiehen`). Vorher (14.12.–19.12.) blockierten die Gesten das Scrollen und eine Zeile blieb blau |
| Halten + **herausziehen** | Zeile aus der Insel ziehen | Schwebende Karte zeigt „Loslassen: zurück in Gemerkt“ (blau); Loslassen nimmt den Ort **ohne Menü** aus dem Tag, Meldung mit Rückgängig. Platzhalter können nicht nach Gemerkt: „Loslassen zum Löschen“ (rot), wird gelöscht (Ferdinand 20.12.2026: kein Menü mehr) | `24` · outCard/kvRowOut · T | ✅ 20.12.: herausgezogen → Karte blau „Loslassen: zurück in Gemerkt“, Loslassen nimmt den Ort ohne Menü aus dem Tag (Meldung mit Rückgängig); Platzhalter rot „Loslassen zum Löschen“, gelöscht mit Rückgängig |
| Wischen **rechts → links** | Stopp-Zeile | Zeile folgt dem Finger, dahinter „Löschen“ (grau, über der Schwelle gedämpft rot); über halber Weg oder Schwung gleitet sie hinaus und der Ort ist **sofort gelöscht**, Meldung „Ort gelöscht“ mit Rückgängig; sonst gleitet sie zurück. Kein Menü (Ferdinand 20.12.2026, wie im Tagesplan). | `24` · swMove/swEnd/wischGo → deletePlace · T („Wischrichtung einheitlich“) | ✅ 20.12.: dahinter rot „Löschen“, über 150 pt oder Schwung **sofort gelöscht, ohne Nachfrage**, Meldung „gelöscht“ mit Rückgängig (`KompakterPlan.sofortLoeschen`, Kern `GemerktAenderung.zurueckholen`); `EntfernenBlatt` entfernt |
| Wischen **links → rechts** (Ferdinand 20.12.2026, ersetzt die Rückfrage von unten) | Stopp-Zeile | Zeile folgt dem Finger, dahinter „Gemerkt“ (grau, über der Schwelle blau; weiterer Besuch: „Besuch entfernen“); über halber Weg oder Schwung = **zurück in Gemerkt**, Meldung mit Rückgängig. **Nicht** bei erledigten Stopps und Platzhaltern (wie im Tagesplan). | `24` · swMove/swEnd → unplan · T („Wischrichtung einheitlich“) | ✅ 20.12.: dahinter blau „Gemerkt“, über 150 pt oder Schwung zurück in Gemerkt, Meldung mit Rückgängig; nicht bei erledigten Stopps und Platzhaltern (`ZeileLinksWischen(rechts:)`, `KompakterPlan.kannMerken`) |
| + Ort hinzufügen | unten (Planen) | wie + in der Linie | `24` · dayadd · G | ✅ |

**Zustände:** Beobachter: keine Etappen, kein „Erledigte ausblenden“ (sehen ohnehin nur Erlebtes, 16.12.2026). Unterwegs: keine Umsortier-/Entfernen-Gesten (nur `kvBase()` + `kvCanPlan`).
**Speichern:** `trips/{id}` bzw. `priv/data`: `order[tag]`, Verkehrsmittel der Etappe (`legMode`); siehe `docs/DATENMODELL.md`.
**Zurück:** × oder Tipp daneben → Karte wie vorher.
**Halten in der Leiste (Ferdinand 19.12.2026, IMG_3530/3531, Web und iPhone):** Ein gehaltener Stopp hebt genau an seiner Zeile ab (Mitte auf Mitte, nicht 52 px höher), sein Platz samt Etappe davor bleibt leer, die Einträge zwischen alter Stelle und Lücke rücken um genau diese Höhe; beim Anheben rückt nichts. Hineinziehen von der Karte schwebt weiter über dem Finger (KVLIFT). Web `kvLiftY`/`kvRowShift`/`.kv-hole` in `24`.

## 3.3 Plan-Bereich von unten (`#sheet`, Reiter Plan)

**Herkunft:** Tag-Kapsel „Ganzer Plan“ im kompakten Plan · Knopf **Tagebuch/Plan** in der unteren Kapsel (`#sheetOpen`) · Auswahl-Kapsel „Plan“ (`kvsel`) · „Tag auf der Karte planen ›“ im Planer.
**Höhen:** nur zwei: **halbhoch** beim Öffnen und **hoch** (bis direkt unter die schwebende Auswahl Suche · Gemerkt · Plan). Ziehen am Griff/Kopf stufenlos, Loslassen rastet mit Schwung ein (Apple-Feder); nach unten wegwischen schließt (WEG). Karte wird nur in der hohen Stufe abgedunkelt.
**Aufbau (Planen, von oben):** Griff · erste Zeile neben dem ×: „3 Stopps · 2,1 km“ und „1 von 3 erledigt“ · Umschalter **Plan | Gemerkt · n** · ggf. Zeile „n erledigt · zeigen“ · Liste (Flug oben, Start-Hotel, Stopps mit Etappen dazwischen, Platzhalter, Gruppenköpfe, End-Hotel, Flug unten) · „+ Ort hinzufügen“.
**Aufbau (Ansicht/Unterwegs):** ein **Tagesablauf** statt Plan/Tagebuch (3.9).

| Element / Geste | Ort · Symbol | Wirkung | Web | iPhone |
| --- | --- | --- | --- | --- |
| Griff ziehen | oben | stufenlos, rastet halbhoch/hoch ein | `15-blatt-navigation.js` · setSheet/applySheet · G·T | ✅ Sheet-Höhen |
| Nach unten wegwischen | Bereich | schließt, Karte wie vorher | `15c-wegwischen.js` · WEG · T | ✅ |
| × | oben rechts | schließt | `17` · C | ✅ |
| Plan \| Gemerkt | Umschalter oben | wechselt den Inhalt in gleicher Höhe (kein Zu-/Auffahren) | `16` · dview / data-tab=wish · T | ✅ |
| Zeile „n erledigt · zeigen“ / „Erledigte einklappen“ | oben in der Liste | Erledigte sind im Planen von selbst eingeklappt; Tipp zeigt/versteckt sie | `16` · hidedone (doneShow) · T | ✅ `Planer/TagesplanSeite.swift` (plan, erledigteZeigen) 13.12. |
| Tageskopf (Tag + ⌄) | nur Laptop/quer | Tag wechseln (3.6) | `16` · daypop · C | ✅ (Tag-Menü im Kopf) |
| ⋯ des Tages | Laptop/quer neben dem Tag; Telefon: Einträge in „Tag wählen“ | Menü 3.7 | `08-chat.js` · dayMoreItems · C | ⚠️ iPhone-Menü „Tag bearbeiten“ (3.7): Reihenfolge, Tagebuch, Im Hotel starten, Route/Wege, seit 16.12. **Tag im Chat schicken** (Kern `ChatTeilen.tagNachricht` wie chDayFrom, `AnChatSenden`); 16.12. Reihenfolge wie Web: Rückblick des Tages · Route · Wege · Im Hotel starten · Platzhalter hinzufügen · Tag im Chat schicken, danach Reihenfolge ändern · Tagebuch; eigener ▷-Knopf entfällt (Web 2E), Menü auch für Beobachter (nur Rückblick) |
| + Ort hinzufügen | unter der Liste | öffnet Suche „neu“ für diesen Tag | `16` · dayadd · G | ⚠️ iPhone als Menü: Ort suchen · Aus Gemerkt (n) · Platzhalter |
| Leer | Liste | „Noch keine Stopps an diesem Tag.“ mit Nadel-Symbol | `16` · renderDay · G | ✅ |
| Reise ohne Ziele | ganz oben | Hinweis „Reiseziele eintragen – Städte mit Nächten, danach Flüge und Unterkünfte“ → öffnet Reise bearbeiten mit Zielfeld | `16` · zieladd · C | ✅ `TagesplanSeite.swift` (öffnet den Planer) 14.12. |
| Option ohne Termin | – | „Option ohne Termin: Sammle Orte unter Gemerkt …“ | `16` · C | ✅ `TagesplanSeite.swift` (gleicher Text, „im Planer unter Zeitraum“ statt „Reise bearbeiten“; 16.12.) |
| Beobachter | Hinweis oben | „Du beobachtest diese Reise – ansehen und kommentieren, aber nichts ändern.“  Telefon: „Nur ansehen und kommentieren“ in der ersten Zeile neben dem × (31.12.2026) | `16` · T | ✅ `TagesplanSeite.swift` (16.12.) |

### 3.3.1 Stopp-Zeile im Plan

**Aufbau:** links Kreis in Tagesfarbe mit Nummer (erledigt ✓, Hotel „H“), Name mit Kategorie-Symbol (Marken „privat“/„öffentlich“), darunter Uhrzeit/Notiz; rechts **Abhaken** (Kreis), **Route** (nur mit Lage, nur Planen), Kalender „Auf anderen Tag verschieben“ (Auswahlliste der Tage). Kein sichtbarer Griff mehr.

| Element / Geste | Ort · Symbol | Wirkung | Web | iPhone |
| --- | --- | --- | --- | --- |
| Zeile / Kreis / Name antippen | Zeile | Bereich klappt ganz ein, Karte zeigt den Punkt (Zoom 16) über der **Ortskarte**; Laptop: Ort-Detail daneben. Schließen führt zurück in den Plan in gleicher Höhe (`shRetSave`). | `18` · stopopen · G | ✅ `OrtBlatt` |
| Abhaken | Kreis rechts | erledigt an/aus. Haken zeichnet sich, Zeile gleitet an ihre neue Stelle (`doneMove`: erledigte rücken vor die offenen), ohne Durchstreichen; letzter Stopp des Tages: Funken, Reise geschafft: Konfetti | `18` · done · T („Effekte: Abhaken“) | ✅ (ohne Gleiten/Funken prüfen) |
| Route | Pfeil rechts | **Navigations-Vorschau mit Los** (eigene Navigation in der App, Zu Fuß/ÖPNV/Rad/Auto) | `18` · go → openGo · T | ✅ `TagesplanSeite.swift` route → eigene Navigations-Vorschau (`NavigationModell.vorschau`); von der Reiseseite aus erst zur Karte am Tag (16.12.) |
| Auf anderen Tag verschieben | Kalender rechts (Auswahlliste) | Ort wandert in den gewählten Tag | `18` · move · C | ✅ Kontextmenü „Auf anderen Tag“ |
| **1 s halten, dann ziehen** | Zeile | Zeile wird beim Halten langsam dunkler und kleiner, nach 1 s kurze Vibration und Anheben; ziehen sortiert um (andere Zeilen weichen aus, am Rand scrollt die Liste mit); Loslassen speichert und meldet „Reihenfolge geändert“ (mit Rückgängig). Bewegt sich der Finger vorher > 8 px oder scrollt die Liste, startet nichts. Auch **Start-/End-Hotel** lassen sich ziehen: bleiben sie vorn/hinten, gilt die Vorlage, sonst wird der Tag „frei“ und das Hotel zu normalen Hotel-Stopps (`applyOrderH`). Etappen werden beim Ziehen ausgeblendet. | `17-wunschliste-reise.js` · LP_MS=1000/begin/applyOrderH · T („Orte ohne Griff, verschieben nur nach 1 s Halten“) | ✅ `Planer/TagesplanSeite.swift` (Verschiebbar): Halten zeigt das Kontextmenü, Finger bewegen hebt die Zeile an (iOS-Ziehen), Loslassen auf einem anderen Stopp/Platzhalter sortiert, Meldung „Reihenfolge geändert“ mit Rückgängig (13.12.); Start-/End-Hotel ziehbar über `tagesReihenfolge` (wie `applyOrderH`, ohne Rückgängig) |
| Pfeiltasten (Tastatur) | Fokus auf Zeile | eine Stelle hoch/runter | `17` · keydown · C | ➖ |
| Wischen **links → rechts** | Zeile | dahinter „← Gemerkt“ (bei weiterem Besuch: „Besuch entfernen“); > 55 % = sofort zurück zu Gemerkt, > 50 px = Knopf bleibt offen (88 px). **Nicht** bei erledigten Stopps und Platzhaltern. | `17` · unplan (swl) · T | ✅ `TagesplanSeite.swift` (StoppWischen): iOS-Wischaktion „Gemerkt“ (voll durchwischen = sofort), danach Meldung mit Rückgängig (wieder an derselben Stelle einplanen); weiterer Besuch „Besuch entfernen“ (13.12.) |
| Wischen **rechts → links** | Zeile | dahinter gedämpft rot „Löschen“; > 55 % = sofort löschen, > 50 px = Knopf bleibt offen. Löschen meldet „Ort gelöscht“ mit Rückgängig. Gilt auch für erledigte Stopps und Platzhalter. | `17` · swdel → deletePlace · T | ✅ `TagesplanSeite.swift` (StoppWischen): iOS-Wischaktion „Löschen“ rot, **sofort ohne Nachfrage**, danach Meldung „gelöscht“ mit Rückgängig (holt Ort samt Stelle im Tag, Notizen, Fotos-Verweisen, Bewertungen und Wegen zurück; Ferdinand 20.12.2026, vorher Rückfrage „Ort löschen?“); Platzhalter ebenso |
| Tipp nach einem Wisch | – | löst keinen Klick aus | `17` · C | – |

**Etappe zwischen zwei Stopps** (nur Planen, nicht Beobachter): Verkehrsmittel-Knopf links (Tipp = Menü **Zu Fuß · ÖPNV · Rad · Auto · Fähre**, `lmpick` → `openLegModes`), Zusammenfassung „12 Min. · 900 m“ (Tipp = Etappe auf der Karte hervorheben, `legsel`), bei ÖPNV Abfahrten + ⌄ (Tipp = Wegbeschreibung mit Umstiegen und „Verbindung“-Alternativen aufklappen, `legopen`/`legalt`), Rad: Leihrad-Stationen (Rad holen/abgeben), Stern „Vorschläge auf dem Weg“ (`sugopen`), **Wegpunkte** (`viaedit`), Auge = Etappe auf der Karte ein-/ausblenden (`legvis`). „Strecke unbekannt“ bei Orten ohne Lage. Startzeile „Mein Standort – Start zum nächsten Ziel“, wenn heute geortet.

| Element | Web | iPhone |
| --- | --- | --- |
| Verkehrsmittel wählen | `15` · openLegModes · T | ✅ `EtappenMenue` |
| Etappe auf der Karte hervorheben | `18` · legsel · C | ✅ 16.12. Karte › kompakter Plan: Etappe aufklappen zeigt Start, Ziel und Wegpunkte im Bild, zuklappen wieder den Tag (`KarteSeite.etappeZeigen`); die anderen Wege des Tages werden wie Web blass (0,28) |
| ÖPNV-Wegbeschreibung mit Umstiegen + Alternativen | `14`/`11` · legopen/legalt · T | ⚠️ siehe 02 (Haupt-Thread) |
| Rad mit Leihrad-Stationen | `16` · bikeRoute · T | ✅ 16.12. `LeihradEtappe` unter Rad-Etappen (Tagesplan und aufgeklappte Etappe im kompakten Plan): „System · ca. n min inkl. Wege zur Station“, **Rad holen** (nächste Station mit Rad bis 900 m, Weg zu Fuß, Live-Stand) und **Rad abgeben** (nächste mit Platz), sonst „Kein … in der Nähe“ (Kern `Leihrad.paar/dauer/verfuegbar` wie cbPair/cbAvail). Weg auf der Karte bleibt der Radweg von Stopp zu Stopp |
| Vorschläge auf dem Weg (Stern) | `07` · sugopen · C | ⚠️ Karte › kompakter Plan › Etappe aufklappen › Stern (nur zu Fuß, Zahl naher gemerkter Orte): Bereich mit Reitern Gemerkt/Öffentlich (Overpass), Kategorien, „+“ plant vor dem Ziel ein (`WegVorschlaegeBlatt`, 16.12.); Reiter **Ziele** (in Zielen gemerkte Orte) und **Freunde** (Empfehlungen von Freunden: „@name · Bewertung · ★ Highlight“), Kern `WegVorschlaege.inZielen`/`vonFreunden`, zählen am Stern mit ✅ 16.12.; **zusätzlich in den Etappen-Zeilen des Tagesplans** (Ferdinand 16.12.): Wegpunkte · Stern · Auge rechts in der Zeile (`TagesplanSeite.etappenKnoepfe`, nur bearbeitbar; Wegpunkte/Stern schließen den Bereich „Plan“ bzw. wechseln von der Reiseseite zur Karte) ✅ 16.12. |
| Wegpunkte setzen | `18` · viaedit · C | ✅ Karte › kompakter Plan › Etappe aufklappen › Wegpunkte-Knopf (Zahl), Wählmodus auf der Karte; Route läuft über die Punkte (16.12.); auch in der Etappen-Zeile des Tagesplans (16.12.) |
| Etappe ein-/ausblenden (Auge) | `18` · legvis · C | ✅ Karte › kompakter Plan › Etappe aufklappen › Auge (nur dieses Gerät, `karte.etappenAus`, 16.12.) |

**Hotel-Zeilen:** „H“ + Name + „Start“/„Ziel“ (bei Wechsel „Check-out“/„Check-in“ mit Uhrzeit); im Planen leise, ist kein offener Stopp da und Start = Ziel, nur einmal „Start und Ziel“. **Flug-Zeilen:** oben/unten am An-/Abreisetag, Knopf „Weg vom Flughafen zur Unterkunft“ (`flhotel`). iPhone: Hotel ✅, Flug ✅ 16.12. (`TagesplanSeite.flugZeile` wie `flRow`: Codes fett, „Landung …“/Zeiten (+1) · Nummer, Städte, Sitz/Buchung mit Schloss), `flhotel` ✅ 16.12. (Knopf an der Ankunft oben, eigene Navigation zur Unterkunft); Hinweis „passt nicht zur Reihenfolge“ (`flOff`) ✅ 16.12. (Kern `Reise.flugHinweis`, auch im Planer).

## 3.4 Gemerkt (Reiter im Plan-Bereich bzw. Auswahl „Gemerkt“)

**Herkunft:** Umschalter **Gemerkt · n** im Plan-Bereich · Knopf Gemerkt (Lesezeichen mit Zahl) in der unteren Kapsel (`kvWish`).
**Aufbau (von oben):** Kategorie-Kreise mit Zahl (**Alle** + je vorhandene Kategorie; Mehrfachauswahl) · **Umschalter „Offen n · Eingeplant n · Zurückgestellt n“** als weiße Kapsel über die volle Breite, gewähltes Feld in Akzentblau, Zahlen leise (Entwurf C „Weißer Umschalter“, Ferdinand 21.12.2026; seit 20.12. Umschalter statt leisem Status-Menü) und direkt darunter die leise Zeile **„Sortiert … nach Bezirk ⌄“** (links „Sortiert“, rechts das Ordnen-Menü) · **„Passt zu Mo 14.“** Kärtchen (bis 5 Vorschläge mit Entfernung und „+n Min. Umweg“, Knopf „+ Tag n“) · Liste nach Ordnung gruppiert · Suchfeld mit × · + (neuer Ort).

| Element / Geste | Ort · Symbol | Wirkung | Web | iPhone |
| --- | --- | --- | --- | --- |
| Kategorie-Kreis | oben | filtert, mehrere zugleich; „Alle“ hebt auf | `17` · gmcat · T („Gemerkt (Entwurf C2)“) | ✅ `Gemerkt/GemerktListe.swift` |
| Umschalter Stand | unter den Kategorie-Kreisen | **Offen · Eingeplant · Zurückgestellt** (je Zahl) als Umschalter über die volle Breite (Ferdinand 20.12.2026: das frühere Menü „Offen · n ⌄“ war zu unscheinbar); seit 21.12.2026 weiße Kapsel 44 px, gewähltes Feld Akzent-Glas mit weißer Schrift, Zahlen kleiner und leise, darunter Zeile „Sortiert / nach … ⌄“ ohne Leerraum (Entwurf C); „Aus deinen Zielen übernehmen“ steht im Ordnen-Menü › Aktionen | `17` · gmst (.gm-seg, .gm-line)/zoffer · T | ✅ 21.12.2026 wie Web (Entwurf C): eigene weiße Kapsel mit Akzent-Glas (`gemerktStand-…`, `AkzentWahl`), Zeile „Sortiert / nach … ⌄“ (`gemerktOrdnen`); Test `KarteAblaufTests.testGemerktUmschalterWeisseKapsel` |
| Ordnen ⌄ | „Nach …“ | Menü **Ordnen nach:** Bezirk · Gruppe (wenn Gruppen) · Kategorie · **Tag** (20.12.2026: eingeplante unter „Tag n“ in Tagesreihenfolge, nicht eingeplante unter „Nah an Tag n“ = Tag mit dem nächsten Stopp/Hotel/Ort, rechts das Datum, ohne Lage „Ohne Tag“; Web `gmByDay`, iPhone Kern `gemerktNachTag`) · Entfernung. **Filter:** Bezirke · Gruppe · Liste · Ziel (Roadtrip). **Aktionen:** Aus deinen Zielen übernehmen (n) · Angezeigte teilen · Gruppen bearbeiten. „Auf Tage verteilen“ entfernt (Ferdinand 20.12.2026) | `17` · gmsortpick/gmsort/wfilt/zoffer/lkshare/grpmanage · T | ⚠️ iPhone ordnet nach **Bezirk** (14.12., Standard wie Web; Grenzen aus der Bezirke-Ebene der Karte, „Ohne Bezirk“ zuletzt, ohne Bezirke → Kategorie) · Gruppe (Ort in mehreren Gruppen in jeder, „Ohne Gruppe“ zuletzt) · Kategorie · Tag (20.12.2026) · Entfernung · Ziel · Name; Filter Gruppe (inkl. „Ohne Gruppe“) und Liste (inkl. „Ohne Liste“) ✅ 14.12.; Filter **Bezirke** (Mehrfachauswahl mit Anzahl) ✅ 14.12.; Filter **Ziel** (Roadtrip, ab 2 Zielen mit Datum: „Alle Ziele“ + je Ziel mit Anzahl, Ort gehört zum nächsten Ziel bis 100 km) ✅ 16.12.; Teilen ✅; „Gruppen bearbeiten“ ✅ 14.12. (`GruppenBlatt`: Gruppen mit Art/Anzahl, Tipp = Gruppe bearbeiten (Name, Art Ort/Thema, Löschen rot mit Rückfrage), „Neue Gruppe“ + Art, Vorschläge) |
| „+ Tag n“ auf Kärtchen | Passt zu … | plant den Ort am Ende des Tages ein (`insertIdx`), Meldung „… ist jetzt Stopp n am …“ mit Rückgängig; Kärtchen zeigt Entfernung und „+n Min.“ Umweg (`bestInsert`) | `18` · plan · T | ✅ `GemerktListe` (Umweg, Meldung 16.12., Kern `GemerktVorschlaege`) |
| Zeile antippen | Liste | Ort auf der Karte zeigen (Bereich klappt ein, Ortskarte) | `18` · wopen/focus · C | ✅ |
| „+“ rechts an Zeile | Zeile (nicht eingeplant) | **Einplanen** (3.8) in den Kartentag | `18` · planpick · C | ✅ runder +-Knopf an der Zeile (14.12.), dazu Wischen/Kontextmenü „Einplanen“; Zeile wie Web: **Entfernung** fett (immer, 16.12.) · Bezirk · Adresse · Gruppen; Kategorie-Symbol im abgerundeten Quadrat (16.12.) |
| Tag-Kapseln rechts | Zeile (eingeplant) | „Tag 2“ springt zu dem Tag; „+ Tag“ = weiterer Besuch | `18` · gotoday · C | ✅ 14.12. Kapseln „Tag n“ (Tipp = Karte auf den Tag, Plan öffnet) und „+ Tag“ (Tag wählen → weiterer Besuch) in `GemerktListe.swift` |
| Unterkunft-Knopf | Zeile einer gemerkten Unterkunft | „Als Hotel der Reise übernehmen“ | `18` · stay2h · C | ✅ 14.12. Bett-Knopf an der Zeile + Kontextmenü (`GemerktListe.swift`, `UnterkunftEntwurf.alsHotel`) → Bereich Unterkunft |
| Zurückgestellte: „Zurück“ | Zeile | „Wieder zu Gemerkt“ | `17` · wunpark · C | ✅ „Zurück zu Gemerkt“ |
| Wischen rechts → links | Zeile | „Löschen“ (wie 3.3.1, > 55 % sofort, Rückgängig) | `17` · swdel · T | ⚠️ iPhone: Wischaktion mit **Rückfrage** „Ort löschen?“, ohne Rückgängig |
| Wischen links → rechts | Zeile | – (nur bei Stopps im Plan) | – | ⚠️ iPhone: „Einplanen“/„Zurück zu Gemerkt“ (Apple-Geste, Zusatz) |
| Halten | Zeile | – | – | ⚠️ iPhone Kontextmenü: Auf der Karte zeigen · Einplanen · Zurück zu Gemerkt · Löschen |
| Suche | Feld | filtert nach Name/Adresse; × leert | `17` · sclear · C | ✅ |
| + | rechts oben | neuer gemerkter Ort (Formular: Name, Kategorie, Adresse/„Auf der Karte wählen“, Notiz, Liste) | `17` · newwish/wishForm · C | ✅ 14.12. „+“ als Menü: **Ort suchen** (Apples Suche, Zusatz) · **Eigenen Ort eintragen** = Formular wie Web (`Gemerkt/OrtMerkenFormular.swift`: Name, Kategorie, Liste, Adresse, Lage per Link/Koordinaten, Notiz; ohne Lage wird die Adresse bei Apple gesucht; Kern `OrtEingabe`); **Auf der Karte wählen** ✅ 14.12. (`KarteWaehlenBlatt`: MapLibre-Karte, fester Punkt in der Mitte, Karte verschieben, „Diesen Ort übernehmen“ – Apple-Geste statt Tippen) |
| Leer/gefiltert leer | Liste | „Nichts gefunden“ + **Filter zurücksetzen** | `17` · wreset · C | ✅ |
| ~~Auf Tage verteilen~~ | – | entfernt (Ferdinand 20.12.2026, „soll raus“), auch der Knopf am Desktop | – (Test „Gemerkt: „Auf Tage verteilen“ ist entfernt“) | – entfernt 20.12.2026 (`VerteilenBlatt` gelöscht; Kern `gemerktVerteilen` ungenutzt) |
| Angezeigte teilen | Aktion | Link `#liste=…` (Orte stecken komprimiert im Link, kein Server; private Orte bleiben draußen, seit v1277) | `17` · lkShare · C | ✅ |
| Link öffnen (Empfänger) | nach Anmeldung | Bereich „Liste“ mit **Merken** / **Als Ziel merken** | `17` · renderLkIn/lkwish/lkziel · C | ⚠️ `Gemerkt/ListeEmpfangen.swift` (14.12., Kern `GemerktTeilen.lesen` j/z, `.listeUebernehmen`): Link in „In Gemerkt suchen“ oder „Link oder Name einfügen“ (Ziele) einfügen → Bereich mit Orten, **Merken** (neue Liste, ohne Doppelte, `rec`) / **Als Ziel merken** (Gebiet = Rahmen); Link direkt öffnen braucht Universal Links (Apple-Konto) |

**Zustände:** Beobachter sehen Gemerkt nicht. Ansicht: Planen-Aktionen fehlen.

## 3.5 Platzhalter (z. B. Mittagessen) im Tag

**Herkunft:** „+ Ort hinzufügen“ → Platzhalter · Tag-Menü „Platzhalter hinzufügen“ (`slotnew`).
**Anlegen (Bereich von unten):** Vorlagen als runde Knöpfe (Frühstück, Mittagessen, Abendessen, Café, Bar …), Uhrzeit, **Hinzufügen** (`slotcreate`).
**Zeile im Plan:** gestrichelter Kreis, Name, „n Alternativen“; Tipp = **Platzhalter-Karte** (eigene Karte statt Ortskarte).
**Platzhalter-Karte:** Alternativen als Liste (Tipp = Ortskarte der Alternative, `slotaltcard`; × entfernen `slotrm`), **Alternative hinzufügen** (aus Gemerkt `slotwish`, Suche `slotsearch`), **Im Reisechat abstimmen** (`slotvotestart`, Stimmen je Alternative `slotvote`, „Mehrere Antworten erlauben“ `slotmu`), **Ohne Abstimmung auswählen** (`slottake` → Seite „Alternative wählen“ mit „Meiste Stimmen“, `slottakedo`), Karte (`slotmap`, Ringe/Schilder auf der Karte), Chat (`slotchat`), ⋯: Bearbeiten · Platzhalter löschen · Zurück zum Platzhalter (nach Wahl). Gewählte Alternative zeigt im Plan „Statt Mittagessen“ mit Tausch-Knopf (`slotswapopen`).

| Element / Geste | Web | iPhone |
| --- | --- | --- |
| Anlegen mit Vorlage | `17b-platzhalter.js` · slotnew/slottpl/slotcreate · T | ✅ `PlatzhalterNeuBlatt` |
| Alternativen hinzufügen/entfernen | `17b` · T | ✅ `PlatzhalterBlatt` (Gemerkt, Suche, seit 16.12. auch **Auf der Karte** `slotmap`: Bereich `AlternativeKarteBlatt` mit gemerkten Orten + Orten der Grundkarte, antippen, „Als Alternative für …“) |
| Abstimmen im Reisechat | `17b` · slotvotestart/slotvote · T | ✅ `PlatzhalterStimmen` |
| Ohne Abstimmung wählen, tauschen, zurück | `17b` · slottake/slotswapopen/slotback · T | ✅ `PlatzhalterBlatt` (Wählen, Tauschen, Zurück zum Platzhalter) |
| Ort auf Platzhalter **ziehen** (Linie) | `24` · kvDropAt · T | ✅ `Karte/KarteSeite.alsAlternative` (gemerkter Ort, Rückgängig; ohne Hervorheben des Platzhalters beim Ziehen) |
| Wischen rechts → links = Löschen | `17b` · slotdelsw · T | ✅ Wischaktion „Löschen“ sofort, Meldung mit Rückgängig (`TagesplanSeite.sofortLoeschen`, 20.12.) |
| Beobachter sehen keine Platzhalter | `17b` · slotHidden · T | ✅ prüfen |

## 3.6 Tag wählen (Bereich von unten „Zeitleiste“)

**Herkunft:** Tageskapsel in der Kopfleiste (`daypop`).
**Aufbau:** Griff, Titel „Tag wählen“ mittig, ×; oben runde Knöpfe **Alle Tage** (Linien-Symbol vier Tageskreise, Wahl B, Ferdinand 19.12.2026; iPhone `circle.grid.2x2`) · **Rückblick** (ausgegraut für spätere Tage, Hinweis) · **Teilen** (Tag im Chat schicken; Symbol = Teilen von Apple, Pfeil aus dem Kasten, Ferdinand 19.12.2026); darunter die Tage an einer senkrechten Linie, bei mehreren Zielen je Ziel eine **Insel** (Name, Anzahl Tage, Zeitraum), je Tag Balken „erledigt“ in Tagesfarbe, Heute markiert.
Gleicher Aufbau mit anderem Titel beim **Verschieben** („Auf welchen Tag verschieben?“) und **Hinzufügen** („Zu welchem Tag hinzufügen?“ / „An welchem Tag nochmal hin?“, mit Hinweis „Passend: Tage in …“).

| Element / Geste | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| Tag antippen | Tag wird gewählt, Karte passt sich an (`fitDay`) | `18` · gotoday/day · T | ✅ |
| Gewählter Tag bleibt | Wechsel über die Leiste (Profil, Chats, Entdecken …) oder Zurück aus einer Seite lässt den gewählten Tag stehen (Ferdinand 20.12.2026) | `cur` bleibt · Test „gewählter Tag bleibt nach Wechsel über die Leiste“ | ✅ 20.12. `KarteSeite.reiseStarten` läuft je Reise nur einmal (`gestartetFuer`), Test `testGewaehlterTagBleibtNachReiterwechsel` |
| Alle Tage | ganze Reise auf der Karte, Plan zeigt alle Tage mit Erledigtem (`renderAllDays`) | `18` · dayall · T („Alle Tage anzeigen“) | ✅ |
| Rückblick | Rückblick des Tages (Vollbild, seitlich wischen = Tag wechseln) | `18` · recap · T | ✅ `TagesRueckblickSeite` |
| Teilen | Freundeliste mit Suche → Tag als Karte in den Chat | `08-chat.js` · chDayMenu/chdayto · C | ✅ prüfen |
| Wegwischen / × | schließt | WEG · T | ✅ |

**iPhone (Ferdinand 14.12.2026, Vorschlag 1):** an der Tageskapsel der Karte als Apple-Menü statt Bereich von unten (`Karte/KartenTeile.swift` › `KartenKopf.tagMenue`); Rückblick öffnet den Reise-Rückblick, Teilen als Systemfreigabe.

## 3.7 Menü des Tages (⋯ bzw. Einträge im Telefon-Aufbau)

Einträge (`dayMoreItems`): **Rückblick des Tages** · **Route auf der Karte zeigen/ausblenden** · **Wege zwischen den Orten zeigen/ausblenden** · **Im Hotel starten / Nicht im Hotel starten** (nur Anreisetag) · **Platzhalter hinzufügen** · **Tag im Chat schicken**. „Im Hotel starten“ meldet mit Rückgängig.

| Eintrag | Web | iPhone |
| --- | --- | --- |
| Rückblick | `08`/`18` · recap · T | ✅ ⋯ › „Rückblick des Tages“ (16.12., nur ab dem Tag selbst und mit Stopps, wie `rcFut`) |
| Route auf der Karte zeigen/ausblenden | `18` · rtoggle · C | ✅ ⋯ im kompakten Plan an der Linie, je Tag (`Karte/KartenTeile` tagMenue) und ⋯ des Tagesplans (`TagesplanSeite.tagMenue`, gleiche Einstellung `karte.routeAus`) 14.12. |
| Wege zwischen den Orten zeigen/ausblenden | `18` · legslist · C | ✅ ⋯ im kompakten Plan und ⋯ des Tagesplans (gleiche Einstellung `karte.wegeAus`, blendet die Etappen in beiden aus) 14.12. |
| Im Hotel starten | `18` · hsin · C | ✅ Schalter im Tag-Menü |
| Platzhalter hinzufügen | `17b` · slotnew · T | ✅ über „Ort hinzufügen“ |
| Tag im Chat schicken | `08` · dayshare · C | ✅ prüfen |
| (iPhone) Reihenfolge ändern | – (Web: Halten + Ziehen) | ⚠️ Zusatz `ReihenfolgeBlatt` |
| (iPhone) Tagebuch schreiben/ändern | Web: Tagebuch am Stopp/Ort-Detail und „Notizen zum Tag“ | ⚠️ |

## 3.8 Einplanen (Bereich von unten „„Name“ einplanen“)

**Herkunft:** „Zur Planung“/„+“ an Ortskarte, Ort der Karte, gemerktem Ort, markiertem Punkt (`planpick`) · „+ Tag“ (weiterer Besuch).
**Aufbau:** Frage „Zu welchem Tag – und wohin?“, Tag-Kapseln waagerecht (Kartentag „Karte“, „Heute“, passende Tage des Ziels hervorgehoben), **Ans Ende** · **Dazwischen** (ausgegraut bei leerem Tag) · darunter „Als Alternative für einen Platzhalter“ (Platzhalter des gewählten Tags).

| Element | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| Tag-Kapsel | Tag wählen (Roadtrip: erster passender Tag vorgewählt) | `18` · plankday · C | ✅ `Planer/EinplanenBlatt` 16.12. (Kapseln mit Kreis, Datum, „Heute“ bzw. Ziel; Tage im Ziel des Orts hervorgehoben und vorgewählt); Einstieg Gemerkt › Einplanen. Ortskarte der Karte („Zur Planung“) = Haupt |
| Ans Ende | plant am Ende ein, Meldung mit Rückgängig; Einplanen ploppt auf der Karte | `18` · planend/planDo · T | ✅ |
| Dazwischen | Karte/Plan zeigt Einfügestellen, Tipp auf die Stelle | `18` · planins/openPlanIns · C | ⚠️ `TagesplanBlaetter.swift` GemerktBlatt: Halten am Ort › „Dazwischen“ › „Am Anfang“/„Nach …“, Meldung mit Rückgängig (13.12.); in GemerktListe ✅ 14.12. (Halten › „Dazwischen“ › Tag › Stelle, ohne Rückgängig) |
| Als Alternative für Platzhalter | fügt als Alternative hinzu | `18` · planslot · T | ✅ `EinplanenBlatt` (Platzhalter des gewählten Tags, „schon Alternative“ ausgegraut) 16.12.; Ortskarte › Mehr › „Als Alternative für …“ ✅ |
| Schon eingeplant am Tag | Meldung „… ist am … schon eingeplant“ | `18` · revisitAsk · C | ✅ Meldung (TagesplanSeite, GemerktListe); im `EinplanenBlatt` Hinweis „Schon an diesem Tag eingeplant“ 16.12. |

## 3.9 Tagesablauf (Ansicht/Unterwegs) und Tagebuch

**Herkunft:** Plan-Bereich in der Ansicht, Unterwegs, bei abgeschlossener Reise oder als Beobachter.
**Aufbau:** erste Zeile „n Stopps · k von n erledigt“ · Flüge · „★ Highlight: …“ · Schalter **Erledigte ausblenden** (auch in der Ansicht) · Liste in Tagesreihenfolge: Start-Hotel, Stopps mit ihren Tagebuch-Inhalten (Uhrzeit, Bewertung, Notiz, Fotos, Kommentarzahl), Hotel, Ziel; Spots einer **Gruppe** ab zwei besuchten als ein aufklappbarer Eintrag (`jgtoggle`) · „n erledigte Stopps ausgeblendet · Einblenden“ · „Notizen zum Tag“. Leer: „Für diesen Tag ist nichts eingetragen.“ Platzhalter fallen weg.

| Element | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| Eintrag antippen | Ort-Detail mit Fotos/Notiz/Kommentaren | `18` · jopen · T | ✅ |
| Gruppe aufklappen | zeigt die Spots der Gruppe | `18` · jgtoggle · C | ✅ `TagesplanSeite.swift` (Ansicht: Gruppe am Tag ab zwei erledigten Spots zugeklappt, Kopf mit ⌄ antippen) 14.12. |
| Erledigte ausblenden | Schalter | `18` · hidedone · T („Ansicht: Tagesablauf …“) | ✅ `TagesplanSeite.swift` (erledigteAusblenden, in der Ansicht oben im Plan) 13.12. |
| Alle Tage | je Tag Kopf (Tipp = Tag öffnen), Highlight, Erledigtes, Notizen | `16` · renderAllDays · T | ⚠️ `Planer/AlleTageSeite` gebaut 16.12. (Kopf „Alle Tage · n Tage · n Stopps · n besucht“, je Tag Kreis, Datum, Heute, „n besucht · n offen“, Highlight, besuchte Orte → Ortskarte, Tagebuch); Einhängen im Karten-Bereich „Plan“ bei „Alle Tage“ = Haupt |

## 3.10 Gruppen am Tag (Spots zusammenfassen)

Gruppenkopf im Plan (Symbol, Name, „n Spots“, Stift = **Gruppe bearbeiten**: Spots an/aus, Speichern/Gruppieren, Gruppe auflösen; `dgedit/dgtog/dgsave/dgdel`). Vorschlag „Als Gruppe übernehmen“ für nahe Orte (`gsRender`, „Nein, nicht mehr vorschlagen“), Gruppe auf einen Tag legen (`grpplan` → Tage wählen `gtday/gttog/gtsave`), Gruppe im Chat schicken (`grpshare`), Gruppe aus dem Chat übernehmen (`chgrptake`), Gruppe zuordnen am Ort (`grpset`, umbenennen/löschen).

| Funktion | Web | iPhone |
| --- | --- | --- |
| Gruppenkopf im Plan + bearbeiten | `17c-gruppen.js` · C | ✅ Kopf (Symbol, Name, „n Spots“) `TagesplanSeite.swift` planEintraege 13.12.; Stift → `GruppeAmTagBlatt` (Name, Spots an/aus, „Speichern · n Spots“, „Gruppe auflösen“ rot mit Rückfrage; Kern `.tagesGruppe`/`.tagesGruppeAufloesen` wie dgSave/dgDel) 14.12.; Ortskarte › Mehr › „Am Tag gruppieren“ (dgpick) 14.12. |
| Gruppen-Vorschlag, auf Tag legen, im Chat schicken/übernehmen | `17c` · C | ✅ Auf Tag legen ✅ (`GruppeEinplanenBlatt.swift`, „Ort hinzufügen“ › Gruppe einplanen; Kern `gruppeAufTag` wie gtSave) 13.12.; Übernehmen aus dem Chat ✅ (`Chat/ChatGesten.swift` GruppeUebernehmenBlatt, Kern `ReiseAenderung.gruppeZuordnen`) 14.12.; Schicken in den Chat: Baustein ✅ (`ChatTeilen.gruppeNachricht` + `AnChatSenden`), Knopf (Papierflieger) am Gruppenkopf im Tagesplan ✅ 14.12. (`TagesplanSeite` gruppeSenden); Vorschlag ✅ 14.12. (Gemerkt › Ordnen › „Gruppen bearbeiten“ → `GruppenBlatt`/`GruppenVorschlagBlatt`, Kern `gruppenVorschlaege` wie grpSugs; Name ohne Viertel-Ebene immer „Bei „…““) |

---

## Fehlliste iPhone (Tagesplan) → Thread „Planer und Tagesplan“, Linie/kompakter Plan → Haupt-Thread (Karte)

1. ~~**Kompakter Plan: Stopp halten und ziehen = Reihenfolge ändern**~~ ✅ 13.12. (iOS-Ziehen mit Rückgängig, `Karte/KartenTeile`)
2. ~~Kompakter Plan: **Menü an der Zeile** „Aus Tag n entfernen“: Nach Gemerkt / Löschen~~ ✅ 13.12.; Herausziehen/Wischen ✅ 14.12. –
3. ~~**Kartenpunkt halten und in die Tageslinie ziehen** = einplanen/verschieben~~ ✅ 13.12. (`KarteSeite.inLinie`); auf Platzhalter = Alternative ✅ 14.12. (`KarteSeite.alsAlternative`, mittlere Hälfte des Platzhalters wie kvSlotHit, Rückgängig); Orte der Grundkarte (Cafés …) ziehen ✅ 14.12. (`KarteSeite.poiInLinie`, neuer Ort der Reise, Rückgängig löscht ihn) – ✅
4. ~~Plan-Bereich: Halten, dann ziehen = umsortieren~~ – ✅ 13.12. (iOS-Ziehen, inkl. Start-/End-Hotel)
5. ~~Plan-Bereich: Wischen links→rechts Gemerkt, rechts→links Löschen~~ – ✅ 13.12. (iOS-Wischaktionen, Löschen mit Rückfrage)
6. **Rückgängig** nach Löschen/Umsortieren/Einplanen (Meldung) – ⚠️ Umsortieren, Zurück zu Gemerkt und Einplanen aus Gemerkt ✅ (13.12.); Löschen am iPhone mit Rückfrage statt Rückgängig
7. ~~Erledigte im Planen eingeklappt („n erledigt · zeigen“) und Schalter „Erledigte ausblenden“ in der Ansicht~~ ✅ 13.12.
8. ~~Route am Stopp öffnet **eigene Navigations-Vorschau** statt Apple Karten~~ ✅ 16.12.
9. Etappe: Wegpunkte ✅, Auge ✅, Vorschläge auf dem Weg ✅ (Gemerkt/Ziele/Freunde/Öffentlich, 16.12., Karte); Leihrad-Stationen ✅ 16.12.
10. ~~Tag-Menü: Route auf der Karte ein/aus, Wege zwischen den Orten ein/aus~~ ✅ 14.12. im ⋯ des kompakten Plans (Karte) und im ⋯ des Tagesplans (`TagesplanSeite.tagMenue`, gleiche Einstellung; „Wege ausblenden“ blendet auch die Etappen im Plan aus)
11. Einplanen „Dazwischen“ – ⚠️ im Tagesplan (Gemerkt einplanen, Halten) ✅ 13.12.; in der Gemerkt-Liste ✅ 14.12. (Halten › „Dazwischen“ › Tag › „Am Anfang“/„Nach …“)
12. Gemerkt: Ordnen/Filter nach Gruppe ✅ 14.12., Tag-Kapseln ✅ 14.12.; Filter Liste ✅ 14.12.; ~~Bezirk~~ ✅ 14.12.; Link-Liste empfangen ✅ 14.12. per Einfügen (direktes Öffnen braucht Universal Links/Apple-Konto) – ⚠️; „Als Hotel übernehmen“ ✅ 14.12. (Ortskarte › Mehr)
13. Gruppen am Tag – ⚠️ Kopf + auf Tag legen ✅ 13.12.; Bearbeiten/Auflösen + „Am Tag gruppieren“ ✅ 14.12.; Übernehmen aus dem Chat ✅ 14.12. (Chat-Thread); Vorschlag ✅ 14.12. (`GruppenBlatt`, Kern `GruppenVorschlaege`), Gruppe in den Chat schicken ✅ 14.12. (Papierflieger am Gruppenkopf), ganzer Tag ✅ 16.12. (⋯ › „Tag im Chat schicken“)
14. ~~Tagesablauf: Gruppen aufklappbar~~ ✅ 14.12.
15. ~~Tageslinie „+n“ blättern, Tipp neben den kompakten Plan schließt~~ ✅ 14.12. (Blättern + Wischen; Plan ist ein iOS-Popover, Tipp daneben schließt)
16. ~~Hinweis „Reiseziele eintragen“ bei Reise ohne Ziele~~ ✅ 14.12.
