# Teil 2 – iPhone-App (`apple/`)

Stand 31.12.2026. Teil der Gesamtanalyse (sechs Teile, je Thread ein Bericht).

**Umfang:** rund 74.000 Zeilen App-Code in 250 Dateien, dazu Kern, Widget und Live-Anzeige. Alle Bereiche gelesen, meist in einer gekürzten Ansicht ohne reine Gestaltungszeilen; verdächtige Stellen im Original nachgesehen. Einzelne kleine Blätter (z. B. Reihenfolge, neuer Platzhalter) nur überflogen.
**Geprüft mit:** Durchsicht in vier Durchgängen, Kern-Tests, Übersetzung, App-Tests und Simulator auf dem GitHub-Mac, Vergleich mit `docs/funktionen/` und den Web-Fehlern vom selben Tag.
**Grenze:** Nichts davon lief auf einem echten iPhone. Fehler ohne den Zusatz „nachgestellt“ sind im Code gefunden, nicht am Gerät gesehen.

**Bilder:** 39 Seiten im Simulator auf dem iPhone SE (kleinster Bildschirm) angesehen, alle hell und dunkel; Apples Prüfung der Bedienungshilfen lief mit. Mit sehr großer Schrift 47 Aufnahmen. Nicht einzeln fotografiert: Story-Ablauf, Reisechat, Fotoansicht, große iPhones.

## 1. Behobene Fehler

**55 Fehler gefunden, alle behoben und im Hauptstand**, alle mit grüner Prüfung (Übersetzen, App-Tests, Release-Bau, Start im Simulator). Auf deinem iPhone sind sie erst nach dem nächsten Überspielen oder TestFlight-Build.
**Punkt 2 (behoben, in zwei Anläufen):** Meine erste Korrektur zur Chat-Tastatur schob bei hochgeschobenem Verlauf zu weit und stand am 31.12. einige Stunden im Hauptstand. Die neue Fassung misst an der sichtbaren Nachricht. Alle 18 Tastaturtests sind grün, das Ergebnis ist auch im Bild geprüft.
**Oberflächentests** (Stand Punkte 1 bis 52): alle grün bis auf zwei zur Chat-Tastatur (Punkt 2), die mit der neuen Fassung ebenfalls grün sind. Punkte 53 bis 55 haben die schnelle Prüfung bestanden, die Oberflächentests dazu laufen nachts.
Ursache, Lösung und Test je Punkt: `docs/FEHLERPROTOKOLL.md`, Eintrag „iPhone: Gesamtanalyse“ (gleiche Nummern).

**Datenverlust und falsche Daten**
| Nr. | Was war falsch |
|---|---|
| 5 | Scheiterte das Speichern, verschwand auch eine gerade angekommene Änderung von Mitreisenden wieder aus der Ansicht. |
| 13 | Neue Reise ohne Netz: „Wird angelegt …“ ohne Ende, danach Reise ohne Ziele und Orte. |
| 21 | Ausgabe mit ungleicher Aufteilung geöffnet und gespeichert: Aufteilung weg. |
| 25 | Highlight bearbeiten bei schlechtem Netz nahm Fotos heraus. |
| 26 | Reisen nachtragen: zweiter Versuch legte Reisen doppelt an. |
| 29 | Freundesgruppe konnte doppelt oder leer gespeichert werden. |
| 32 | Zwei Personen bearbeiten gleichzeitig denselben Ort oder Tag: eine Änderung ging verloren, ebenso Fotos am selben Ort. |
| 42 | Abrechnung: gleichzeitig geänderte Einstellungen überschrieben sich, Kurse galten nach einem Währungswechsel falsch, getippte Gäste gingen verloren. |
| 33 | „Als bezahlt markieren“ konnte die falsche Zahlung treffen. |

**Privatsphäre**
| Nr. | Was war falsch |
|---|---|
| 1, 3 | Nach Abmelden blieben Daten des alten Kontos stehen, die Ortung für Mitreisende lief weiter, das Widget konnte alte Reisen wieder bekommen. |
| 20 | „Gesichter unscharf“ und sofort „Fertig“: Foto kam mit erkennbaren Gesichtern heraus. |
| 28 | Name eines privaten Orts stand als „Highlight“ in der PDF, obwohl Privates ausgeschlossen war. |
| 40 | Nach dem Abmelden blieben Suchverlauf, Tavi-Chats, Chat-Entwürfe und eine E-Mail-Adresse auf dem Gerät. |
| 45 | Liste oder Ziel per Link teilen nahm auch private Orte mit. |
| 46 | Zurückgenommene Veröffentlichung konnte öffentlich bleiben, wenn das Netz in dem Moment weg war. |
| 31 | Reise-Einstellungen zeigten E-Mail-Adressen statt Benutzernamen. |

**Abstürze**
| Nr. | Was war falsch |
|---|---|
| 6 | Eine unsinnige Zahl, Lage oder Kennung in fremden Daten beendete die App, bei einer Chat-Nachricht bei jedem Öffnen des Chats. |

**Bleibt stehen oder tut nichts**
| Nr. | Was war falsch |
|---|---|
| 4, 36 | Nach einem einzigen Lesefehler blieben Reisen, Freunde, Kommentare, Chat, Abrechnung und Profile bis zum Neustart stehen. |
| 10 | Karte: Tippen oder Halten bei offenem Bereich ohne Wirkung, das Blatt kam erst nach dem Schließen. |
| 11 | Wege auf der Karte fehlten bis zum Neustart, wenn sie einmal ohne Netz geladen wurden. |
| 12 | Offline-Karte „Aktualisieren“ ohne Netz löschte die vorhandene Karte. |
| 14, 29 | „Einladung hat nicht geklappt“ und „Danke!“ beim Feedback waren nie zu sehen. |
| 27, 30 | „Tag ansehen“ auf der Beobachter-Karte und gemeinsame Reisen im fremden Profil reagierten nicht. |
| 34 | Leihrad blieb nach Ortswechsel bei „sucht …“. |
| 41 | Abrechnung ohne Netz: „Speichert …“ ohne Ende. |
| 43 | Neues Foto anderer blieb eine leere Fläche, wenn man zu früh hinsah. |
| 35 | Gelöschte Mitteilungen kamen beim nächsten Start als ungelesen zurück. |

**Unterwegs und Zeiten**
| Nr. | Was war falsch |
|---|---|
| 7 | Nach der ersten Ansage blieb Musik leise und ein Podcast angehalten, bis die Navigation endete. |
| 8 | Neu berechneter Autoweg führte über Maut oder Autobahn trotz „meiden“. |
| 9 | Nach 8 Stunden konnte eine alte Live-Anzeige neben der neuen stehen. |
| 16 | Bahn- und Buszeiten in der Zeit des iPhones statt am Ort. |
| 22 | „Bis“ konnte vor „Von“ liegen. |
| 38, 39 | Reisepass zählte bei Rundreisen nur ein Land; Zeiträume wie „31.–31. Dez.“. |

**Darstellung und Bedienung:** 2 (Chat-Tastatur verdeckte Nachricht, im Nachtlauf seit 26.12. rot), 15 und 23 (weiße Schrift auf hellem Grund, 20 Stellen im Dunkelmodus), 17 (Meilen galten nicht überall), 18 (Tavi-Antwort doppelt), 19 und 31 (überholte Hinweistexte), 24 (Galerie als Blatt statt Vollbild), 28 (langes Tagebuch in der PDF abgeschnitten), 37 (Fotos ohne Namen für VoiceOver), 44 (Meldungen unten nicht vorgelesen), 47 (blauer Knopf „Merken“ bei Tipps war leer, im Simulator gesehen), 48 (Text lag auf Text unter „Ankündigen“ und „Konto erstellen“, im Simulator gesehen), 49 (Kacheln bei den Zielen schief), 50 (VoiceOver las Symbolnamen vor), 51 (Meldungen wie „Eingeplant“ kamen auch, wenn es nicht geklappt hatte; vorher V15), 52 (geteilte Ankunft mit der Bahn stand als „zu Fuß“ da; vorher V27), 53 (Dunkelmodus: weißes Netz aus Hausumrissen über der Karte, auch im Web, dort v1284; im Simulator gesehen), 54 (Dunkelmodus: Kopf der Chat-Info unlesbar hell; im Simulator gesehen), 55 (VoiceOver las „Schlafenszeit“ vor der Unterkunft).

## 2. Die zehn lohnendsten Verbesserungen

| Nr. | Was | Nutzen | Aufwand |
|---|---|---|---|
| V1 | „Veröffentlichte Orte teilen“ ausschalten nimmt schon Veröffentlichtes auch zurück | hoch, Privatsphäre | klein |
| V2 | Tagebuchtext bleibt erhalten, wenn das Speichern scheitert | hoch | klein |
| V3 | Änderungen an der Reise auch ohne Netz | sehr hoch auf Reisen | groß |
| V4 | Ohne Netz ehrlich melden statt endlos warten | hoch | mittel |
| V5 | Links öffnen die App (Einladung, Liste, Reise) | hoch für neue Nutzer | mittel |
| V6 | Tipp auf eine Mitteilung führt direkt zum Inhalt | hoch | klein bis mittel |
| V7 | Schrift wächst mit der iPhone-Einstellung | hoch für einen Teil der Nutzer | groß, in Schritten |
| V8 | Knöpfe besser treffen | mittel bis hoch | klein bis mittel |
| V33 | Rückfrage, bevor Eingaben beim Wegwischen verloren gehen | mittel | klein |
| V10 | Push je Art an- und ausschalten | mittel | klein |

Meine Empfehlung für den Anfang: V1, V2, V6 und V33 zusammen, danach V4 und V3 als ein Thema „Ohne Netz“.

## 3. Alle Verbesserungen im Einzelnen

Nichts davon ist gebaut. „Beleg“ nennt die Stelle unter `apple/Yovamo/`.

### Privatsphäre und Daten

**V1 · „Veröffentlichte Orte teilen“ ausschalten.** Der Schalter verhindert nur neue Veröffentlichungen. Was Freunde schon sehen, bleibt sichtbar, und die App sagt das nicht. Die Web-App löscht dabei die Empfehlungen (`recWipe`).
Beleg: `Profil/Einstellungen.swift:810`. Nutzen hoch, Aufwand klein. **Empfehlung: bauen**, mit Rückfrage „Auch schon Veröffentlichtes zurückziehen?“. Nicht als Fehler behoben, weil der Schalter je Gerät gilt und das Löschen dann für alle Geräte wirkt.

**V9 · Zwischenspeicher nach dem Abmelden.** Persönliches räumt die App jetzt weg (40). Zwischengespeicherte Fotos, Chats und Reisedaten liegen weiter auf dem Gerät, sichtbar nur mit technischem Zugriff. Die Web-App leert auch das. Nutzen klein bis mittel, Aufwand mittel (erst prüfen, dass nichts Ungesendetes verloren geht). **Empfehlung: bauen, aber nicht eilig.**

**V11 · Endgültig gelöschte Reise.** Ausgaben, Belegfotos und das eigene Titelbild bleiben auf dem Server liegen, in Web und iPhone gleich. Niemand kann sie in der App noch öffnen.
Beleg: `Reisen/GeloeschteReisen.swift:90`, Web `tripPurgeSubs`. Nutzen mittel (Datenschutz, Speicher), Aufwand klein. **Empfehlung: bauen**, am besten einmal auf dem Server für beide Apps.

**V12 · Gleichzeitig hinzugefügte Fotos im Web.** Am iPhone behoben (32), in der Web-App gewinnt noch eine Seite. Aufwand klein. **Empfehlung: im Web nachziehen.**

**V13 · Freundesgruppen und „Enger Freund“** werden als Ganzes überschrieben. Ändert man sie auf zwei Geräten kurz nacheinander, gilt nur eine Änderung. Selten. Aufwand klein. **Empfehlung: bei Gelegenheit.**

### Ohne Netz

**V2 · Tagebuch.** Das Blatt schließt sofort. Scheitert das Speichern, ist der Text weg.
Beleg: `Planer/TagesplanSeite.swift:181`. Nutzen hoch, Aufwand klein. **Empfehlung: bauen**: Text als Entwurf behalten und beim nächsten Öffnen anbieten.

**V3 · Reise ändern ohne Netz.** Ansehen geht, Umsortieren, Abhaken, Notiz und Bewertung nicht. Die Web-App kann das. Gerade im Ausland oder in der U-Bahn fehlt es.
Beleg: `Reisen/ReiseModell.swift` (Schreiben nur mit Serverantwort). Nutzen sehr hoch, Aufwand groß (Warteschlange auf dem Gerät, Zusammenführen beim nächsten Netz; der Abgleich aus Punkt 32 ist die Grundlage). **Empfehlung: bauen**, als eigenes Thema.

**V4 · Warten ohne Ende.** Highlights, Freundesanfragen, Tipps, Feedback, Gruppen und Personen warten im Funkloch auf den Server. Der Kreis dreht sich, bis das Netz zurück ist. Etwa 70 Schreibstellen; die Abrechnung ist behoben (41) und taugt als Muster.
Nutzen hoch, Aufwand mittel. **Empfehlung: bauen** mit einem gemeinsamen Baustein: nach 10 Sekunden „Wird gesendet, sobald du Netz hast“.

**V14 · Fehler sieht aus wie „leer“.** Kartensuche („Nichts gefunden“), Story-Archiv, „Wer hat gesehen“, „Gemeinsam“ und Entdecken zeigen bei Ladefehlern leere Seiten. Lädt ein Foto nicht, bleiben Galerie und Story schwarz.
Nutzen mittel, Aufwand mittel. **Empfehlung: bauen** mit „Konnte nicht laden · Erneut“.

**V16 · Offline-Karte.** Ein Fehler beim Laden wird nirgends gezeigt, der Fortschritt bleibt einfach stehen. Nutzen mittel, Aufwand klein. **Empfehlung: bauen.**

**V17 · Fotos hochladen im Hintergrund.** Beim Zuordnen und beim Import bricht das Hochladen ab, wenn man die App verlässt. Der normale Weg kann das schon. Nutzen mittel, Aufwand mittel. **Empfehlung: bauen.**

**V18 · Seltene Listen melden sich nach einem Fehler nicht neu an** (Entdecken, Highlights, Chat-Aktivitäten, Reisepass, Markierungen, Mitverfolgen). Die wichtigen sind behoben (36). Aufwand klein. **Empfehlung: mitnehmen, wenn dort gebaut wird.**

### Mitteilungen, Links, Widget

**V5 · Links öffnen die App.** Ein Link zu Freund, Liste oder Reise öffnet heute immer Safari. Einladungen zeigen auf `ferdinand-cloud.github.io` statt `yovamo.com`.
Beleg: `Profil/ProfilSeite.swift:165`, `Profil/FreundeSeite.swift:461`, `Konto/KontoErstellen.swift:15`. Nutzen hoch, Aufwand mittel. Braucht eine kleine Datei auf der Webseite und eine Berechtigung in der App-Kennung. **Empfehlung: zusammen mit dem Umzug auf yovamo.com.**

**V6 · Tipp auf eine Mitteilung.** Nur Chat-Mitteilungen öffnen ihr Ziel, alle anderen die Liste im Profil. Ein zweiter Tipp ist nötig.
Nutzen hoch, Aufwand klein bis mittel. **Empfehlung: bauen.**

**V10 · Push je Art.** Die Auswahl gibt es nur in der Web-App, die iPhone-App verweist dorthin. Beleg: `Profil/Einstellungen.swift:181`. Aufwand klein. **Empfehlung: bauen.**

**V19 · Antwort aus der Mitteilung heraus** geht ohne Netz verloren, ohne Hinweis. Aufwand klein. **Empfehlung: in den Postausgang des Chats legen.**

**V20 · Live-Anzeige.** Sie zeigt nicht, wenn ihre Daten alt sind; Apple bietet dafür ein Kennzeichen. Auf Geräten mit schmaler Dynamic Island wird der Text gekürzt.
Quelle: [Apple, Live Activities](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities). Nutzen mittel, Aufwand klein. **Empfehlung: bauen.**

**V45 · Welche Mitteilungen kommen,** lässt sich nur in der Web-App einstellen; die iPhone-App verweist dorthin. Wer nur die iPhone-App hat, kommt nicht an die Einstellung. Nutzen mittel, Aufwand klein bis mittel. **Empfehlung: bauen**, spätestens vor dem App Store.

**V21 · Fotos in Mitteilungen** (Bild direkt in der Push-Nachricht). Braucht einen eigenen kleinen App-Teil und eine weitere Apple-Kennung. Nutzen klein. **Empfehlung: später.**

### Bedienungshilfen

**V7 · Große Schrift.** Rund 1.280 Stellen haben eine feste Schriftgröße, etwa 500 wachsen mit. Wer am iPhone größere Schrift einstellt, bekommt gemischte Größen. Apple nennt 200 % als Maß, um „Larger Text“ im App Store angeben zu dürfen.
Quelle: [Apple, Larger Text](https://developer.apple.com/help/app-store-connect/manage-app-accessibility/larger-text-evaluation-criteria/). Nutzen hoch für diese Nutzer, Aufwand groß. **Empfehlung: in Schritten**: zuerst Chat, Tagesplan und Ortskarte. Dabei auch die 257 Stellen „nur eine Zeile“ prüfen. Im Simulator bestätigt (sehr große Schrift, iPhone SE): In Listen ist die Nebenzeile oft größer als der Name, im Chat die Uhrzeit größer als die Nachricht, in „Gemerkt“ fällt der Zeitzuschlag weg, in der Chat-Info steht die Anzahl unter dem Namen.

**V8 · Kleine Tippflächen.** Apple empfiehlt 44 × 44 Punkte. Darunter liegen: Schloss am 3D-Knopf (22), × am Beleg (20), Tage im Countdown (etwa 20), Knöpfe an der Etappe (24 bis 28), „Antworten abbrechen“ (28), Herz am Kommentar (30), Wegoptionen (32). Dazu reagieren rund 40 Knöpfe außerhalb des Chats nur genau auf dem Symbol (Liste vom 25.12., Projektdatei `messenger-nachtpruefung/knoepfe-ausserhalb-chat.md`).
Quelle: [Apple, Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility). Nutzen mittel bis hoch, Aufwand klein bis mittel. Aussehen bleibt gleich, nur die Fläche wächst. **Empfehlung: bauen.** Apples eigene Prüfung im Simulator nennt dazu: „Vergessen?“ und „Konto erstellen“ auf der Anmeldeseite, Häkchen und Auge bei „Konto erstellen“, „Alle Kategorien“ bei den Zielen, „Ort nachtragen“. Sie bemängelt auch den Kontrast der grauen Nebenzeilen und der Zahlen auf den Pastell-Tagen; das ist die gewählte Farbwelt, deshalb hier nur genannt.

**V22 · VoiceOver auf der Karte.** Die Punkte auf der Karte sind nicht erreichbar, nur die Liste. ÖPNV-Verbindungen werden nicht als wählbar angesagt (`Karte/Verbindungen.swift:93`, `Navigation/NavigationVorschau.swift:98`). Nutzen mittel, Aufwand mittel. **Empfehlung: erst die Verbindungen, dann die Karte.**

**V23 · Stories laufen auch mit VoiceOver weiter**, man hört das Bild nicht zu Ende. „Bewegung reduzieren“ wird nur in 13 Dateien beachtet, „Transparenz reduzieren“ nirgends. Aufwand klein. **Empfehlung: bauen.**

**V24 · Nur Deutsch.** Texte stehen fest im Code. Für Freunde im Ausland oder den App Store außerhalb des deutschen Sprachraums wäre eine Übersetzung nötig. Aufwand groß. **Empfehlung: entscheiden, bevor die App öffentlich wird.**

### Karte und Navigation

**V25 · Navigation bei gesperrtem iPhone.** Ansagen und Standort laufen nur, solange die App offen ist. Der Bildschirm bleibt deshalb an, das kostet Akku. Nutzen hoch beim Laufen und Radfahren, Aufwand mittel; braucht den Hintergrund-Modus für Standort und Ton und eine Begründung für Apple. **Empfehlung: bauen, wenn die eigene Navigation Hauptweg bleibt.**

**V26 · Ortsnamen auf Deutsch.** Die Karte zeigt lateinische oder englische Namen, etwa „Prague“. Die Kartendaten enthalten oft den deutschen Namen. Aufwand klein. **Empfehlung: bauen**, Web gleich mit.

**V28 · Leere Karte.** Ohne Reise fehlt ein Knopf „Neue Reise“. „Öffentlich: bald“ an der Ortskarte wäre als „Noch keine“ ehrlicher. Aufwand klein. **Empfehlung: bauen.**

**V29 · Import vieler Orte** (bis 300) kann von Apples Suche gebremst werden, dann fehlen Treffer. Aufwand mittel. **Empfehlung: langsamer abfragen und den Rest zeigen.**

**V30 · Leihrad bei Ausfall des Anbieters:** jede Kartenbewegung fragt neu. Aufwand klein. **Empfehlung: Pause einbauen.**

**V31 · Fahrplandienst Transitous** ist nur für nicht kommerzielle Nutzung frei. Vor einem Verkauf oder Abo klären. **Empfehlung: merken.**

### Reise, Rückblick, Abrechnung

**V32 · Meilen** fehlen noch in Reise-Story, Jahres-Story, Rückblicken und PDF. Die festen Texte „km“ stehen dort mitten in gestalteten Folien. Aufwand klein. **Empfehlung: bauen.**

**V33 · Eingaben gehen beim Wegwischen verloren.** Tagebuch, neue Reise und Nachtragen sind geschützt. Ausgabe, Flug, Unterkunft, Zeitraum und Story-Bearbeitung nicht. Nutzen mittel, Aufwand klein. **Empfehlung: bauen**, einheitlich „Änderungen verwerfen?“.

**V35 · Highlights und Jahres-Story** lassen Fotos und Reisen, die gerade nicht laden, still weg. Aufwand klein. **Empfehlung: Hinweis zeigen.**

**V36 · Story-Ankündigung, die nicht alle erreicht,** und „Story löschen“, das scheitert, melden nichts. Aufwand klein. **Empfehlung: bauen.**

**V37 · „Zu einer Reise einladen“ im fremden Profil** und „Fotoqualität“ stehen als „noch nicht verfügbar“ da. **Empfehlung: das Einladen bauen (die Funktion gibt es an anderer Stelle schon), Fotoqualität ausblenden.**

**V38 · Tag teilen** aus dem Tage-Menü schickt nur den Namen der Reise. Aufwand klein. **Empfehlung: Tagesplan als Text teilen.**

### Technik, Tempo, Akku

**V39 · Kartenmarken** (schon am 19.12. als I1 genannt, unverändert): `Karte/KarteSeite.swift:686`. Aufwand klein. **Empfehlung: zusammen mit einer Messung am Mac.**

**V40 · Sehr große Dateien** sind seit 19.12. gewachsen: Karte 2.130 Zeilen, Chat 2.006, Kartenteile 1.643. Aufwand mittel. **Empfehlung: nur aufteilen, wo eine Messung am Mac Ruckler zeigt.**

**V41 · Unbenutzter Code:** `BaldSeite`, `FotoStreifen`, `FreundeKnopf`, `GeloeschteReisenSeite`, `KartenWegeAufKarte`, `ReiseKuerzel`, `ReisenListe`, `TagesLeiste`, `VerbindungAufKarte`, `KompaktZiehen`. Aufwand klein. **Empfehlung: löschen.**

**V42 · Speicher.** Der Datenexport hält alle Fotos gleichzeitig im Speicher und kann bei vielen Fotos abbrechen. Gehörte Sprachnachrichten bleiben bis zum Beenden im Speicher. Aufwand mittel. **Empfehlung: Export stückweise schreiben.**

**V43 · Datenverkehr.** Vier Abfragen der Mitteilungen haben keine Obergrenze, das Push-Kennzeichen wird je Start zwei- bis dreimal geschrieben. Aufwand klein. **Empfehlung: bauen**, senkt die Firebase-Kosten.

**V44 · Doppelte Logik in Web und iPhone** (I4 vom 19.12.). Heute wieder belegt: Zwölf Fehler, die an diesem Tag im Web gefunden wurden, steckten genauso in der iPhone-App (32, 33, 35, 36, 38 bis 43, 45, 46). Aufwand mittel. **Empfehlung: gemeinsame Prüffälle als Datei, die beide Tests lesen**, statt den Code zusammenzulegen.

## 4. Stand der Punkte vom 19.12.2026

| Punkt | Stand |
|---|---|
| I1 Kartenmarken | offen, siehe V39 |
| I2 große Ansichten | offen, gewachsen, siehe V40 |
| I3 lange Listen | teilweise, der Chat ist umgebaut; Rest erst messen |
| I4 doppelte Logik | offen, siehe V44 |
| I5 Kostenmuster | teilweise, siehe V43 |

## 5. Nur am echten iPhone prüfbar

1. Live-Anzeige nach mehr als 8 Stunden: nur eine bleibt, mit richtigem Stand (9).
2. Musik und Podcast während der Navigation: nach jeder Ansage wieder normal (7).
3. Mitteilung antippen, auch bei ganz beendeter App. Die Korrektur steckt erst im nächsten TestFlight-Build.
4. Flugmodus: Reise anlegen, danach Netz an (13).
5. Abmelden, mit anderem Konto anmelden, Widget und Freunde ansehen (1, 3).
6. Chat hochscrollen, Tastatur öffnen (2).
7. Einmal-Foto und Bildschirmaufnahme.
8. Akku bei einer Stunde Navigation.
9. In `apple/LUECKEN.md` stehen noch rund 30 Zeilen „gebaut“, die niemand am Gerät abgehakt hat.

## 6. Gut gelöst

Keine erzwungenen Zugriffe (`try!`, `as!`), kein Warten auf dem Hauptthread, Bilder werden vor dem Anzeigen verkleinert, Standort läuft nur bei offener App, Rückgängig nimmt nur die eigene Änderung zurück (im Web war das heute ein Fehler), VoiceOver-Texte sind an den allermeisten Symbolknöpfen vorhanden.
