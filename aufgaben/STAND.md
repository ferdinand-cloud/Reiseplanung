# Projektstand

_Automatisch erzeugt aus den Ordnern in `aufgaben/` (tools/stand.mjs) – nicht von Hand bearbeiten. App-Version beim Erzeugen: **v1129** · „Wo die App steht“ zuletzt geändert: **10.12.2026**_

## Wartet auf deine Entscheidung (1)

- [App Check für Web- und iPhone-App vorbereiten](wartet-auf-dich/2026-12-13-app-check.md) – Debug-Token eintragen und App-Check-Metriken (Firestore/Storage) als Screenshot schicken, danach Freigabe zum Erzwingen · Anleitung in docs/APP-CHECK.md · [Thread](https://claude.ai/code/project/chan_01GME3cZcV3f7wrHLAnvkHqF?thread=cmsg_01GME3cZcV3f7wrHLAnvkHqF2jZfa23fvbFrVSDS5vC6m3)

## Zu testen am iPhone (57)

- [Mit echten Konten testen](zu-testen/2026-12-06-mit-echten-konten-testen.md) – Chat, Standort, Beobachter, Entdecken, 3D-Navi, Offline, Sprachnachrichten mit echten Konten
- [ÖPNV-Navigation ignoriert Wegpunkte](zu-testen/2026-12-06-oepnv-navigation-ignoriert-wegpunkte.md) – ÖPNV-Etappe mit Wegpunkt → Navigation (Vorschau + Los) fährt über den Wegpunkt, Schritt „Über Wegpunkt 1“ in der Liste · v1062
- [Profilseite anderer Personen](zu-testen/2026-12-06-profilseite-anderer-personen.md) – Chat › Name › Profil (und Suche › Person): unten ist die Leiste zu sehen, Antippen eines Leisten-Symbols schließt das Profil und öffnet die Seite · v1103
- [Roadtrip mit 2 Unterkünften](zu-testen/2026-12-06-roadtrip-mit-2-unterkuenften.md) – Roadtrip mit 2–3 Zielen › Hotel merken (Ziel vorgewählt, änderbar) › Planer › Unterkünfte nach Ziel gruppiert, km zum eigenen Ziel · v1105
- [Abstimmung im Reisechat](zu-testen/2026-12-07-abstimmung-im-reisechat.md) – Ort antippen › „Zur Planung“ › unten „Als Alternative für einen Platzhalter“ wählen; außerdem Ort von der Karte oder aus Gemerkt in die Tagesleiste links ziehen und auf dem Platzhalter loslassen (Zeile färbt sich) – danach Abstimmung im Reisechat testen · v1065
- [Etappen-Menü mit Routenart-Umschalter](zu-testen/2026-12-07-etappen-menue-mit-routenart-umschalter.md) – Etappe antippen → ÖPNV → Routenoptionen und zurück: „Optionen“ und „Unterwegs“ stehen mittig · v1063
- [Suche in der Chat-Übersicht](zu-testen/2026-12-07-suche-in-der-chat-uebersicht.md) – Chats → Suchfeld antippen: × sitzt rechts IM Feld, Feld bleibt gleich breit · v1063
- [Eigenes Profil wie fremdes Profil](zu-testen/2026-12-08-eigenes-profil-wie-fremdes-profil.md) – Profil › Reisen: Kapsel „Ziele“ antippen – Kapseln Alle/Beobachtet/Ziele bleiben stehen · v1064
- [Standort mit Freunden teilen](zu-testen/2026-12-08-standort-mit-freunden-teilen.md) – Ferdinand und Freund öffnen beide die App (v1068, ggf. einmal neu laden), Teilen an, je „Genau“ – nach spätestens 1 Min. erscheint das Profilbild des anderen auf der Karte · v1068
- [Globus auch im fremden Profil](zu-testen/2026-12-09-globus-auch-im-fremden-profil.md) – Fremdes Profil › Reiter Karte (Globus-Symbol): Globus mit getönten Ländern und Fotokreisen je Reise, Kreis antippen → Glas-Karte → „Reise ansehen“; nur freigegebene Orte · v1061
- [Paket A: KI-Assistent (Vorschau)](zu-testen/2026-12-09-paket-a-ki-assistent-vorschau.md) – Tavi-Knopf im Kopf (Reiseseite, Ziel, Ortskarte, Gruppenchat, fremdes Profil, Tipps) öffnet Chat mit Kontext; Sprechblase bei leerem Tag/Rückblick/≥10 Gemerkt/≥5 Tipps (einmal am Tag), Vorschlagsblatt zum Abhaken · v1083
- [Paket B Rest: alte Reisen nachtragen](zu-testen/2026-12-09-paket-b-rest-alte-reisen-nachtragen.md) – Profil › nachgetragene Reise antippen › Reiseseite (Ergänzen nur Städte/Orte/Fotos, Freiwillig: Zeit, Bewerten, Mitreisende „Wer war dabei?“), Fotos zuordnen (mehrere Fotos wählen, Prüfansicht, übernehmen), Ort bewerten mit Tipp, Ort nachtragen (Suche, Google-/Apple-Link einfügen, Takeout-Datei) · v1076
- [Reise nachtragen (Paket B, Teil 1)](zu-testen/2026-12-09-reise-nachtragen-paket-b-teil-1.md) – Reise nachtragen → Wann? → Genauer: Monat oder Jahreszeit ohne Jahr → Übernehmen zeigt Meldung „Bitte wähle noch ein Jahr“, mit Jahr wird übernommen · v1062
- [Umschalter als Schiebeschalter (Modus, Zeitleiste/Kacheln)](zu-testen/2026-12-10-modus-umschalter-als-schiebeschalter.md) – Planen/Unterwegs oben rechts und Zeitleiste/Kacheln im Profil – jeder Tipp wechselt, der Knopf gleitet · v1064
- [Reise wählen in der Weltansicht und Reise-Menü „Ein Blatt“](zu-testen/2026-12-10-reise-waehlen-in-der-weltansicht-und-reise-menue-e.md) – Reise-Menü → „Alle Reisen“: Zurück-Pfeil mittig im runden Knopf · v1063
- [Adress-Vorschläge beim Tippen zeigen](zu-testen/2026-12-11-adress-vorschlaege.md) – Umkreis 5 km einstellen, eine Adresse in einer anderen Stadt tippen – sie erscheint unter „Adressen“ unterhalb der nahen Treffer · v1115
- [Anreisetag nicht im Hotel starten](zu-testen/2026-12-11-anreisetag-start.md) – Erster Reisetag – Tagesplan startet am Ankunftsflughafen (mit Flug) bzw. beim ersten Ziel, nicht im Hotel; ⋯ › „Im Hotel starten“ schaltet um · v1107
- [Bewertungen von Freunden: zwei neue Darstellungen](zu-testen/2026-12-11-bewertungen-von-freunden-zwei-darstellungen.md) – Ort mit Bewertungen von Freunden antippen – Ortskarte zeigt „Ø …“ mit Säulen je Stufe; Antippen springt im Ort-Detail zu den Balken; „Alle … Bewertungen“ öffnet die Liste mit Filter je Stufe · v1077
- [Freundschaftsanfrage öffnet richtige Seite](zu-testen/2026-12-11-freundschaftsanfrage-ziel.md) – Push und Mitteilung „möchte mit dir befreundet sein“ antippen → Freunde-Seite, Reiter „Anfragen“ mit Haken/X · v1106
- [Zwei-Finger-Geste verkleinert die ganze App (überall)](zu-testen/2026-12-11-ganze-app-zoombar.md) – Zwei Finger zusammen-/auseinanderziehen und Doppeltippen auf mehreren Seiten (Profil, Chat, Tagesplan, Einstellungen) – App bleibt gleich groß; in der Karte zoomt nur die Karte; Foto-Vollbild zoomt weiter · v1104
- [Griffleiste beim Scrollen mit einfärben](zu-testen/2026-12-11-griffleiste-einfaerben.md) – Gemerkt/Plan/Suche öffnen und scrollen – Griffzone färbt sich mit der Suchzeile gleichmäßig ein, kein Balken · v1099
- [Gruppe bearbeiten neu gestalten](zu-testen/2026-12-11-gruppe-bearbeiten.md) – Profil › Freunde › Gruppen › Gruppe antippen: neues Design B (Mitglieder mit −, Personen hinzufügen, Löschen mit Rückfrage), Bereich ganz unten ohne Streifen, Freundesliste ohne Gruppen unter dem Namen · v1089
- [Karte beim Multitasking-Wischen nicht verschieben](zu-testen/2026-12-11-karte-multitasking.md) – In der Kartenansicht vom Home-Balken nach oben wischen (Multitasking) – Karte bleibt stehen; normales Verschieben geht weiter · v1096
- [Navigationsleiste: Symbol färbt sich beim Wischen zu spät](zu-testen/2026-12-11-leiste-symbol-faerbt-beim-wischen-zu-spaet.md) – Zwischen den Seiten der Leiste wischen – das Symbol füllt sich, sobald die Glaskugel über die Hälfte ist bzw. beim Loslassen, nicht erst nach dem Wechsel · v1101
- [Leistung messen und Karte entlasten](zu-testen/2026-12-11-leistung-messen.md) – Messmodus an (5× auf „Version“ in den Einstellungen), Abläufe A–G je 3-mal messen, Ergebnisse per „Alle teilen“ in den Thread schicken · v1112
- [Beispielname Hannah durch Hannah ersetzen](zu-testen/2026-12-11-lena-zu-hanna.md) – Beispielnamen in Entdecken-Beispielen, Mitteilungs-Vorschau und KI-Beispielen zeigen „Hannah“ · v1096
- [Lösch-Bestätigung neu gestalten](zu-testen/2026-12-11-loesch-bestaetigung.md) – Kommentar löschen (Foto-Kommentare) und eine andere Rückfrage – zwei Glasinseln unten, Tipp daneben/Wegwischen = Abbrechen · v1088
- [Menüs immer ganz im Bildschirm zeigen](zu-testen/2026-12-11-menues-im-bildschirm.md) – Gemerkt groß, „Nach …“ öffnen – Menü ganz sichtbar unter der Statusleiste; andere Menüs (⋯, Plus, Sortieren) nahe am Rand · v1098
- [Mitteilungen: Haken nicht beim Scrollen umschalten](zu-testen/2026-12-11-mitteilungen-tippschutz.md) – Einstellungen › Mitteilungen – Liste schaltet beim Scrollen nichts um, Tipp öffnet Bereich mit Schaltern und wischbarer Vorschau · v1092
- [Formular „Ort merken“ erscheint unruhig](zu-testen/2026-12-11-ort-merken-formular-springt.md) – Karte › Gemerkt › + – „Ort merken“ fährt ruhig ein, Tastatur erst beim Antippen eines Felds, dann eine Bewegung nach oben · v1117
- [Planer: neues Design, drei Vorschläge](zu-testen/2026-12-11-planer-design-drei-vorschlaege.md) – Planer (Reise-Menü › Planer) im neuen Aufbau „Route und Tage“ – Route oben als eine Insel (Ziele am Griff ziehen, Nächte −/+, Etappe antippen), runde Knöpfe Reiseziel/Flug/Unterkünfte/Zeitraum, darunter Tage je Ziel (Überschrift klappt ein); auch im Dunkelmodus · v1080
- [Platzhalter-Karte mit Alternativen und Abstimmung](zu-testen/2026-12-11-platzhalter-karte.md) – Platzhalter im Plan antippen → eigene Platzhalter-Karte (Schilder auf der Karte), abstimmen, „Übernehmen“-Seite nach Stimmen · v1090
- [Push für alle Mitteilungsarten klären](zu-testen/2026-12-11-push-alle-arten.md) – Push bei Kommentar/Erwähnung, Herz an deinem Foto, Einladung/Beitritt, Ankündigung/Tipp kommt bei geschlossener App; Haken „Push“ je Art schaltet ab · v1084
- [Reise teilen im Chat neu gestalten](zu-testen/2026-12-11-reise-teilen-chat.md) – Chat › + › Reise teilen › Reise antippen: Bereich von unten mit Vorschau, drei Zeilen mit Kreis rechts, „Senden“ unten; i-Knopf zeigt, was die Person sieht und kann; Tipp daneben schließt nur die Info · v1087
- [Reisepass im Profil: zwei alternative Darstellungen](zu-testen/2026-12-11-reisepass-zwei-alternative-darstellungen.md) – Profil › Reisen: Reisepass zeigt Stempel je Land (Stadt, Monat, Jahr) zum Durchwischen, blauer Zähler bei mehreren Reisen, Tipp öffnet die Karte; auch im Profil anderer · v1070
- [Suche: Tipp auf Profilbild öffnet das Profil](zu-testen/2026-12-11-suche-profilbild-oeffnet-profil.md) – Suche › Person suchen › Profilbild in der Trefferliste antippen → Profil öffnet sich; dort Profilbild antippen → groß · ab v1102
- [Unterkunft einplanen neu gestalten](zu-testen/2026-12-11-unterkunft-einplanen.md) – Hotel antippen › Unterkunft: Nächte-Leiste (Tag antippen, Enden ziehen), Uhrzeit, Buchungsdaten, „Nur zur Auswahl merken“ → Liste; Hotel auf der Karte merken → zählt unter Unterkünfte · v1091
- [Tipp auf Push-Mitteilung: App öffnet abgemeldet statt im Chat](zu-testen/2026-12-12-push-tipp-meldet-ab.md) – App länger im Hintergrund lassen, Push antippen → Chat mit Nachrichten, Profil mit Namen (ggf. nach kurzem Neuladen). Falls nicht: Einstellungen › Daten › Fehlerprotokoll öffnen und Screenshot schicken · v1122
- [Bereiche von unten oben wegziehen](zu-testen/2026-12-12-wegziehen-scrollbar.md) – Gemerkt (und Suche/Plan) öffnen, Liste oben lassen, im Inhalt nach unten ziehen → Bereich wandert mit und schließt · v1120
- [Ziele im Planer per Gedrückthalten verschieben](zu-testen/2026-12-12-ziele-gedrueckthalten.md) – Planer › Ziel gedrückt halten (Menü), dann Finger bewegen (verschieben), Scrollen über die Ziele verschiebt nichts · v1114
- [Restliche Bilder in den Speicher umziehen](zu-testen/2026-12-13-bilder-storage.md) – Chat-Foto, Sprachnachricht, Story, Profilbild neu senden/setzen und beim anderen Konto ansehen; alte Bilder laden weiter · v1129
- [Ersatz für Dienste mit Lizenzproblemen finden](zu-testen/2026-12-13-dienste-ersatz.md) – Startbild einer beobachteten laufenden Reise zeigt Ortszeit + Wetter mit „Wetter: MET Norway“; Ort in einer Stadt mit Stadtpaket (z. B. Bremen) › Mehr zeigt Webseite/Anrufen, Ort-Detail › Infos ebenso; keine Google-Bewertungen mehr · v1127
- [Chat in der iPhone-App: Lücken zur Web-App schließen](zu-testen/2026-12-13-iphone-chat-luecken.md) – iPhone-App › Chats: oben rechts Neuer Chat/Neue Gruppe, Kopf antippen = Chat-Info (Name, Mitglieder, Stumm, Archiv, Fixieren, Leeren, Löschen, Verlassen), Zeile wischen/gedrückt halten, + › Abstimmung und Reise teilen, abstimmen, online-Punkt und „zuletzt online“ · 5ff097a
- [iPhone-Chat: Vorschläge zum Aufbau](zu-testen/2026-12-13-iphone-chat-vorschlaege.md) – Chat in der iPhone-App – Plus › Mediathek (mehrere Fotos wählen, Senden), Ortskarte mit Kartenbild und „In deiner Reise“, Halten-Menü ohne Sticker · main d1cf1601
- [Chat in der iPhone-App bauen](zu-testen/2026-12-13-iphone-chat.md) – iPhone-App (Xcode) › Reiter Chats: Text senden, Antworten (gedrückt halten), Reaktion, Fotos über + senden, Sprachnachricht (Mikrofon) senden, Nachricht/Person melden, Person blockieren und wieder freigeben, Beleidigung wird vor dem Senden abgewiesen. Speicher-Regeln Stand 4 sind live (13.12. 14:55) · f1e7b16
- [Fotos und Profil in der iPhone-App bauen](zu-testen/2026-12-13-iphone-fotos-profil.md) – iPhone-App (Xcode/Simulator, Stand f1e7b16) – Fotos im Vollbild (Zoom, nach unten wischen, Kommentare), eigenes und fremdes Profil, Reisepass, Entdecken, Stories; Melden/Blockieren, Rechtliches, Konto löschen erst nach Freigabe der Function · iPhone-App
- [iPhone-Karte genau wie die Web-App (MapLibre)](zu-testen/2026-12-13-iphone-karte-wie-web.md) – iPhone-Karte nach `git pull && xcodegen` · Navigation (Route an Stopp/Ortskarte → Vorschau mit Zu Fuß/ÖPNV/Rad/Auto, Los, Ansagen, Ankunft teilen), Standort mit Mitreisenden (Hinweis, Privatsphäre im Kartenmenü), Tag-Menü an der Kapsel, Plus-Menü, Suchkategorien, Bezirke, Haltestellen, Leihrad · main 61413034
- [Planer und Tagesplan in der iPhone-App bauen](zu-testen/2026-12-13-iphone-planer.md) – iPhone-App (Xcode) › Profil › + (Neue Reise / Reise nachtragen), Reise antippen: Reiseseite, Planer (Nächte −/+, Ziel gedrückt halten), Tag öffnen (Stopp gedrückt halten, Gemerkt/Ort suchen/Tagebuch, ▶ Rückblick), Ort antippen (Bewertung, Uhrzeit, Notiz, Teilen), Platzhalter wählen, Zahnrad (Name, Zeitraum, Status, Einladen, Rollen, Verlassen) · Stand 66d34b2d
- [Stories und Ankündigen in der iPhone-App](zu-testen/2026-12-13-iphone-stories-ankuendigen.md) – iPhone-App (Xcode-Bau, nicht Web) · Story posten (Mediathek/Aus meinen Reisen, Ort, Personen markieren, Gruppe), Gesehen/Herz/Antworten/Löschen, Zu Highlight, Story-Archiv, Reise ankündigen auf der Reiseseite + Tipps schicken/merken, Reiter „Mit mir“ · Stand 5ff097ad
- [Wunschliste (Gemerkt) und Rückblick in der iPhone-App bauen](zu-testen/2026-12-13-iphone-wunschliste-rueckblick.md) – iPhone-App (Xcode) – Reiseseite › Gemerkt (merken, einplanen, auf Tage verteilen, Ziele), Rückblick einer vergangenen Reise (Story, PDF), nachgetragene Reise (Ergänzen, Orte bewerten, Orte nachtragen) · App-Stand d3bcd94f
- [Chat: Fixiert-Fehler beheben und flüssiger machen](zu-testen/2026-12-14-chat-fixiert-fluessig.md)
- [Chat in der iPhone-App: Abläufe und Gesten wie die Web-App](zu-testen/2026-12-14-iphone-chat-ablaeufe.md) – iPhone-App › Chats: Nachricht zur Seite wischen = Antworten, Entwurf bleibt je Chat („Entwurf:“ in der Liste), Nach-unten-Knopf mit Zahl, fixierte Chats halten und ziehen, Zeile wischen › Mehr, Halten = Vorschau; Hinweis-Banner bei neuer Nachricht (nach unten ziehen = Schnellantwort); Tag-/Gruppen-Karte übernehmen, Reise-Einladung annehmen, im Reisechat Platzhalter abstimmen und übernehmen; Ortskommentare: Herz, „N Antworten ansehen“, „Auch für Freunde“ · iphone/chat bis 9e98c576
- [iPhone-App: Gemerkt und Rückblick an die Web-App angleichen](zu-testen/2026-12-14-iphone-gemerkt-angleichen.md) – Gemerkt (Ordnen nach Bezirk, Filter Bezirke, +-Knopf je Zeile, + › Eigenen Ort eintragen, Halten › Dazwischen, Listen-Link in die Suche einfügen), Zielseite (Karte, Reise planen vorgefüllt, Besucht auf Reisen, Mehr › Liste importieren, Zahnrad › Ziel-Einstellungen inkl. endgültig löschen, Feld „Link oder Name“ mit Treffern), Profil › Ziele › Liste importieren (ohne Ziel), Suche (Ziele, Gemerkte Orte), Formular › Auf der Karte wählen, Reise-Story · e75863bd
- [Standort und Startseite in der iPhone-App an die Web-App angleichen](zu-testen/2026-12-14-iphone-standort-angleichen.md) – iPhone-App – Karten-Menü › Freunde ⌄ (Bereich wie Web, zweite Seite ‹ und ×); App nach ≥ 5 Std. öffnen: Countdown mit Tages-Kapseln, „Deine Reisen“ als Bildkarten unten, Beobachter-Karte „Ansehen“ zeigt das Neue als Story · 2cb31016, d486f614
- [iPhone-App: Stories und Ankündigen an die Web-App angleichen](zu-testen/2026-12-14-iphone-stories-angleichen.md) – iPhone-App (Xcode-Bau) · Neue Story als Seite mit Zurückwischen, Reise ankündigen/Wer sieht es, Tipps, Tipp schicken, Highlight erstellen (Filter), Markierung „Mich entfernen“ mit Rückgängig · Stand bd84661a
- [iPhone-Planer, Tagesplan und Gemerkt angleichen](zu-testen/2026-12-16-iphone-planer-gemerkt.md) – iPhone-App (main): Reiseseite (Titelbild in Reisefarbe, Reise-Zeilen), Planer, Tagesplan (Flug-Zeile, ⋯ › Tag im Chat schicken, Etappen-Menü mit „Mein Standort“), Gemerkt › Einplanen, Neue Reise mit gemerkten Orten, Tagesrückblick dunkel mit Wischen, Platzhalter › Auf der Karte · iPhone-App main 16.12.
- [iPhone-Profil, Fotos, Entdecken und Stories angleichen](zu-testen/2026-12-16-iphone-profil-fotos.md) – iPhone-App (Xcode-Bau) · Einstellungen › Unterseiten und Zurück (kein doppeltes Zurück), Mitteilungen (Abschnitte, Alle gelesen/entfernen, Kommentar öffnet Ort/Foto, je Art an/aus, Hinweis oben), Erscheinungsbild Hell/Dunkel, Entdecken „Wo“ mit Ziele/Vergangen/Beobachtet, Foto-Ansicht Hintergrund, Anmeldung/Konto erstellen, fremdes Profil › Nachricht, eigene Story unten · Stand dd7b31df

## In Arbeit (5)

- [Kommentare liken und beantworten](in-arbeit/2026-12-07-kommentare-liken-und-beantworten.md) – entschieden: 2026-12-11 – Antworten zugeklappt wie Instagram, ausblenden ab der ersten Antwort · [Thread](https://claude.ai/code/project/chan_01GME3cZcV3f7wrHLAnvkHqF?thread=cmsg_01GME3cZcV3f7wrHLAnvkHqFCXxVRHVaWjQcM9bnVQt69S)
- [iPhone-App auf dem Mac bauen und prüfen](in-arbeit/2026-12-13-mac-bauen-pruefen.md) · [Thread](https://claude.ai/code/project/chan_01GME3cZcV3f7wrHLAnvkHqF?thread=cmsg_01GME3cZcV3f7wrHLAnvkHqFVW2DNBzX3sB3UjQH5BpQPa))
- [Native iPhone-App aufbauen](in-arbeit/2026-12-13-native-iphone-app.md) · [Thread](https://claude.ai/code/project/chan_01GME3cZcV3f7wrHLAnvkHqF?thread=cmsg_01GME3cZcV3f7wrHLAnvkHqF989DzAEc1ZsqAXmiKKZXvd))
- [iPhone-App an Web-App angleichen und fertig bauen](in-arbeit/2026-12-16-iphone-app-angleichen.md) · [Thread](https://claude.ai/code/project/chan_01GME3cZcV3f7wrHLAnvkHqF?thread=cmsg_01GME3cZcV3f7wrHLAnvkHqFWLY7GizpXpjdJxgebB8XPc))
- [iPhone-Karte und Grundgerüst angleichen](in-arbeit/2026-12-16-iphone-karte-geruest.md) · [Thread](https://claude.ai/code/project/chan_01GME3cZcV3f7wrHLAnvkHqF?thread=cmsg_01GME3cZcV3f7wrHLAnvkHqF16FbnjQ64wQTCauvrSBJ3Y))

## Als Nächstes (0, in dieser Reihenfolge)

_nichts_

## Später (14)

- [Echte KI, KI-Kartenfilter, Sprachchat](spaeter/2026-12-06-echte-ki-ki-kartenfilter-sprachchat.md)
- [Eingaben schützen und prüfen](spaeter/2026-12-06-eingaben-schuetzen-und-pruefen.md)
- [Entdecken nach Freundesgruppe filtern](spaeter/2026-12-06-entdecken-nach-freundesgruppe-filtern.md)
- [Etappen und Karte lesbar](spaeter/2026-12-06-etappen-und-karte-lesbar.md)
- [Offene Fragen klären](spaeter/2026-12-06-offene-fragen-klaeren.md)
- [PDF-Export am iPhone](spaeter/2026-12-06-pdf-export-am-iphone.md)
- [Tagebuch leichter](spaeter/2026-12-06-tagebuch-leichter.md)
- [Tipps aus dem Netzwerk am Ort](spaeter/2026-12-06-tipps-aus-dem-netzwerk-am-ort.md)
- [Ziel-Steckbrief](spaeter/2026-12-06-ziel-steckbrief.md)
- [Audio- und Videoanrufe im Chat](spaeter/2026-12-07-audio-und-videoanrufe-im-chat.md)
- [Alten Datenmüll löschen](spaeter/2026-12-08-alten-datenmuell-loeschen.md)
- [PDF-Export als Erinnerungsbuch überdenken](spaeter/2026-12-09-pdf-export-als-erinnerungsbuch-ueberdenken.md)
- [Wie weit darf die KI selbst handeln](spaeter/2026-12-09-wie-weit-darf-die-ki-selbst-handeln.md)
- [Store-Pflichten für den App Store vorbereiten](spaeter/2026-12-13-store-pflichten.md)

## Wo die App steht (Stand 10.12.2026)

**Yovamo**: Reiseplanung + soziales Netzwerk + guter Chat, alle drei gleich wichtig. Ziel ist eine große Plattform. Die Web-App (Home-Bildschirm-App am iPhone, Firebase) ist der Prototyp, eine native SwiftUI-App wird später das Produkt (gleiches Firebase).

- **Gebaut und live:** Kartenansicht mit Tagesplan, Gemerkt und Suche · neue Routenführung · Planer · Tagebuch, Fotos (in Storage), Rückblick · Chat mit Gruppen, Reisechat, Push · Profil mit Globus · Entdecken mit Stories · Freunde, Abos, Standort teilen · Personen markieren.
- **Fundament (Backend-Plan, Stand 10.12.):** Schritte 1–3 fertig (Regeln im Repo mit Tests, Altlasten, App Check beobachtet). Schritt 4 läuft: Privatsphäre-Filter auf dem Server (Vergleich live). Um den 17.12. auswerten und App Check erzwingen, beides mit Ferdinands Freigabe.
- **Regeln für jede Arbeit:** `docs/BEWEGUNG.md`, `docs/FALLEN.md`, `docs/DATENMODELL.md`, `CLAUDE.md`.
- **Größere offene Themen:** echte KI (bisher nur Vorschau), native iPhone-App/TestFlight (Apple-Konto), vieles wartet auf Ferdinands iPhone-Test.
