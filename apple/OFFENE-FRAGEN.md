# Offene Fragen an Ferdinand (iPhone-App)

Ab 16.12.2026 (Auftrag „iPhone-App an Web-App angleichen“). Regel von Ferdinand: bei Unklarem nicht aufhören,
selbst entscheiden, hier notieren, danach einzeln per Entscheidungskarte fragen. Keine Entscheidung darf Geld kosten.

Format je Zeile: `- [ ] Bereich · Frage · Vorläufig entschieden: … · Thread/Commit`
Nach Ferdinands Antwort: `[x]` und `Antwort: Datum – Wahl` anhängen.

- [ ] Grundgerüst · Wischen ←/→ zwischen den Hauptseiten (Web 21b-seitenwischen) – Apples TabView kann das nicht, ein Nachbau ersetzt Apples Leiste · Vorläufig entschieden: nicht bauen, Apple-Leiste bleibt (Ferdinand 13.12.: Leiste wie Apple) · Thread iPhone-Karte und Grundgerüst
- [ ] Karte · Reise-Menü kommt im Web von oben unter der Kopfzeile, im iPhone als Bereich von unten (Apple-Blatt mit Wegwischen) · Vorläufig entschieden: von unten lassen, Inhalt und Reihenfolge jetzt wie Web (0533c2da) · Thread iPhone-Karte und Grundgerüst
- [ ] Gestaltung · × in Bereichen: Web grauer Kreis, iPhone Glasknopf; vorher blau eingefärbt · Vorläufig entschieden: Apple-Glasknopf mit dunklem × (`SchliessenKnopf`), andere Threads stellen um · Thread iPhone-Karte und Grundgerüst
- [ ] Karte · Etappen-Knöpfe (Wegpunkte, Stern, Auge) liegen im iPhone in der aufgeklappten Etappe des kompakten Plans auf der Karte, im Web in den Etappen-Zeilen des Tagesplans; Stern nur mit Reitern Gemerkt/Öffentlich (ohne „Gemerkt in Zielen“, „Freunde“) · Vorläufig entschieden: so lassen, Planer-Thread kann dieselben Bausteine im Tagesplan einhängen · Thread iPhone-Karte und Grundgerüst
- [ ] Ortskarte · „Nur als Wegpunkt“: Web löscht den Ort, wenn er leer ist (ohne Notiz/Fotos/Bewertung/Kommentare); iPhone lässt ihn als gemerkten Ort stehen, weil Kommentare in der App nicht sicher geprüft werden können · Vorläufig entschieden: nichts löschen · Thread iPhone-Karte und Grundgerüst
- [ ] Profil/Einstellungen · Seitentitel der Einstellungen-Unterseiten groß (Apple-Einstellungen-Stil) statt klein wie im Web-Kopf? · Vorläufig entschieden: groß (.large), Aufbau/Reihenfolge wie Web · Thread Profil/Fotos, f4b1ef1a
- [ ] Entdecken · Auswahl „Wo“: Ziele, vergangene und beobachtete Reisen als Untermenüs im selben Menü statt eigener Pop-ups mit Suche (Web scopePop)? · Vorläufig entschieden: Untermenüs (Apple-Menü), ohne Suche · Thread Profil/Fotos, f4b1ef1a
- [x] Story · Ort in der Story antippen öffnet ihn auf der Karte (Web stPlace) – braucht einen Karten-Einstieg „Punkt zeigen“ vom Haupt-Thread · Vorläufig entschieden: Ort-Kapsel bleibt vorerst ohne Aktion · Thread Profil/Fotos · Erledigt 16.12.: Karten-Einstieg ortAufKarte gebaut, Kapsel öffnet den Ort
- [ ] Entdecken · „Beispiele in Entdecken“ (Web dcDemo: 12 Beispielorte mit erfundenen Personen, Standard an, Schalter in App und Karte) auch in der iPhone-App? · Vorläufig entschieden: nein – die App zeigt nur echte Beiträge, Schalter fehlt bewusst (Likes/Kommentare an Beispielen würden sonst in spots/ geschrieben) · Thread Profil/Fotos 16.12.
- [ ] Ablauf · Änderungen an Teilen/ und Standort/ mit auf dem Zweig iphone/fotos-profil statt eigener Zweige iphone/teilen und iphone/standort (weniger parallele Läufe) · Vorläufig entschieden: ein Zweig · Thread Profil/Fotos
- [ ] Reiseseite · „Orte & Gemerkt“ öffnet am iPhone die Gemerkt-Liste, im Web die Liste der Orte (Besucht/Geplant). Welche soll es sein? · Vorläufig entschieden: iPhone bleibt bei Gemerkt (Orte der Reise stehen im Planer/Tagesplan) · Planer-Thread 16.12.
- [ ] Reiseseite · „Fotos“ öffnet am iPhone die Galerie der Reise, im Web den Fotos-Reiter der Liste · Vorläufig entschieden: Galerie (nativer, gleiche Fotos) · Planer-Thread 16.12.
- [ ] Gemerkt · „Passt zu Tag n“ zeigt am iPhone nur Orte im Umkreis von 5 km, das Web alle nach Wert · Vorläufig entschieden: 5 km bleibt (kurze Liste auf kleinem Bildschirm), Reihenfolge jetzt wie Web nach Umweg · Planer-Thread 16.12., 26305b2
- [ ] Tagesrückblick · iPhone öffnet ihn dunkel wie Web, × oben rechts statt links (iPhone-Regel) · Vorläufig entschieden: × rechts · Planer-Thread 16.12., 0844066
- [ ] Chat · Menüwörter wie Web („Lösen“, „Stumm aus“) statt iOS-üblich („Nicht mehr fixieren“, „Ton an“)? · Vorläufig entschieden: wie Web (Aufbau = Web), Reihenfolge wie Web · Chat 16.12., 476e0c4c
- [ ] Chat · Wischen nach rechts mitten auf einer Nachricht = Antworten (wie WhatsApp), Zurück nur vom Rand oder neben den Blasen · Vorläufig entschieden: so lassen · Chat 16.12.
- [ ] Chat · Chat aus dem Hinweis-Banner öffnet als Seite von rechts über der aktuellen Seite (nicht im Chats-Reiter); Zurück schließt nur diese Seite · Vorläufig entschieden: so (man bleibt, wo man war) · Chat 16.12.
- [ ] Etappen-Menü · „Linie festlegen“ und gemerkte Alternative (`legLine`/`legAlt`) beruhen im Web auf dem eigenen Liniennetz der Web-App; die iPhone-App holt Verbindungen von Transitous, deren Nummern und Haltestellen nicht dazu passen · Vorläufig entschieden: im iPhone nicht festschreiben, gewählte Verbindung gilt nur, solange der Bereich offen ist (sonst würde das Web eine falsche Verbindung zeigen) · Thread iPhone-Karte und Grundgerüst 16.12.
