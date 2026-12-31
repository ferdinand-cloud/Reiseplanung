# 01 Grundgerüst: Start, Anmeldung, Leiste, Zurück, Wischen, Meldungen, Rückfragen

Gilt für alle Seiten. Maßstab ist das **Telefon hoch** (Web: `body.k2e`). Laptop/Querformat weichen ab (Seiten neben der Karte, Leiste oben) und sind hier nur am Rand erwähnt.
Legende und Pflicht zum Nachpflegen: [../FUNKTIONEN.md](../FUNKTIONEN.md). Stand Code: main 13.12.2026 (sw.js-Version siehe Repo).

---

## 1.1 Logo-Start und Laden

**Herkunft:** App öffnen.
**Aufbau:** Vollbild-Logo (`#splash`, steht schon im HTML vor jedem Skript), danach Karte oder Anmeldung.

| Element / Geste | Ort · Symbol | Wirkung | Web | iPhone |
| --- | --- | --- | --- | --- |
| Logo-Start | Vollbild, Logo auf Grün-Blau | Verdeckt das halbfertige Gerüst; verschwindet, sobald das erste echte Bild steht (`splashOff`, 0,42 s Ausblenden). Die Ladeanzeige (`GATELOAD`) sieht gleich aus, damit nichts springt. | `19b-willkommen.js` · splashOff · C | ✅ Startbildschirm (Info.plist `UILaunchScreen`: Grund `StartGrund`, Bild `logo-start`) und danach `LogoStart` mit gleichem Logo + „Yovamo“, bis die Anmeldung geprüft ist (`App/YovamoApp.swift`) |
| Laden nach Anmeldung | Anmeldefenster mit Ladeanzeige | Solange `acct.boot` (Reisen kommen noch): Anmeldefenster bleibt mit Ladeanzeige stehen; spätestens nach `BOOTMAX` still beendet. | `09-profil.js` · renderGate/bootDone · C | ✅ 16.12.: Logo-Start bleibt über den Hauptseiten stehen, bis die Reisen da sind (höchstens 8 s statt 45 s, `Hauptseiten` + `LogoStart(mitName:)`), dann blendet er aus |
| Start ohne oder mit schlechtem Netz | – (unsichtbar) | Service Worker: App-Seite zuerst aus dem Netz; meldet der Server einen Fehler oder antwortet er 4 s lang nicht, erscheint die gespeicherte App (31.12.2026). Offline zusätzlich da: Schriften, Symbole, Flughäfen, Länder, besuchte Kartenkacheln, einmal benutzte Zeitzonen-Datei und PDF-Anzeige. | `sw.js` · seite · T („Offline 31.12.“) | ➖ entfällt (App liegt auf dem Gerät) |
| Ohne Firebase-Datei | – | – (gibt es im Web nicht) | – | ✅ `OhneKonfiguration` (nur Testbau) |
| Vorladen nach dem Start | – (unsichtbar) | Web lädt Chats, Freunde und Entdecken beim Start mit (ein Skript, alle Seiten zugleich). | `08`/`22` · chWatch beim Start · C | ✅ 16.12.: 1,2 s nach dem Start leise Chat-Übersicht (auch Zahl am Reiter Chats), Sperrliste, Freunde, 1,5 s später Entdecken; Verläufe der 8 neuesten Chats in den Zwischenspeicher (liegt der Verlauf schon auf dem Gerät, nur neuere Nachrichten), Vorschaubilder im Hintergrund entpackt. Erstes Öffnen von Chats/Chat/Entdecken ohne Wartezeit (`Leistung/Vorladen.swift`, `.vorladen(uid:)` in `Hauptseiten`) |

## 1.2 Anmeldung (Anmeldefenster `#gate`)

**Herkunft:** App öffnen ohne angemeldetes Konto; nach „Abmelden“.
**Aufbau (von oben):** Hintergrund-Kartenbild, großes Bild (`gi-art`), Zeile Logo + „Yovamo“ + Untertitel „Planen, empfehlen, bewerten – mit Freunden.“, eine Glasinsel mit zwei Feldern (Symbol Brief + „E-Mail“, Symbol Schloss + „Passwort“ mit Text-Knopf „Vergessen?“ rechts im Feld), blauer Knopf „Anmelden“ volle Breite, darunter „Noch kein Konto? **Konto erstellen**“, Hinweiszeile (Fehler).

| Element / Geste | Ort · Symbol | Wirkung | Web | iPhone |
| --- | --- | --- | --- | --- |
| Feld E-Mail / Passwort antippen | Insel Mitte | Tastatur kommt; Bild schrumpft gleichzeitig (0,5 s, Tastaturkurve), bis Kopf, Felder und Knopf über der Tastatur liegen; bei wenig Platz weicht erst die Zeile Logo+Name, dann klappt das Bild ganz zu (`giFit`, `giFlip`). Echte Tastatur höher als vorhergesagt → sofort weiter verkleinern, nie wieder vergrößern solange Feld aktiv. | `09-profil.js` · giKb/giFit · C | ✅ Aufbau wie #gate (`Konto/AnmeldenAnsicht.swift`: Bild aus der Web-App gerendert, hell/dunkel, Logo, Untertitel, Felder als eine Insel); mit Tastatur bleibt das Bild stehen und wird kleiner (120 pt, Mitte), Logo + Name rücken als Zeile nach links wie gi-kb, Untertitel weicht; Bild läuft unten weich aus, seine Farbe setzt sich unter der Statusleiste fort (16.12.) |
| Anmelden | blauer Knopf unten im Formular | Firebase Auth E-Mail/Passwort. Fehlertexte deutsch (`acctErr`): „E-Mail oder Passwort stimmt nicht.“, „Keine Verbindung …“, „Zu viele Versuche …“ | `09-profil.js` · acForm · C | ✅ `AnmeldenAnsicht` (Knopf immer blau wie Web; leere Felder: „Bitte E-Mail und Passwort eingeben.“ und Sprung ins leere Feld, 16.12.) |
| Vergessen? | rechts im Passwortfeld | Öffnet Bereich von unten **„Passwort vergessen“** (`fgOpen`, 1.3) mit der eingetippten E-Mail | `18-aktionen.js` · acforgot · C | ✅ `Konto/KontoErstellen.swift` PasswortVergessenBereich (Textknopf im Passwortfeld) |
| Konto erstellen | Textknopf unter „Anmelden“ | Öffnet Bereich von unten **„Konto erstellen“** (1.4) | `18-aktionen.js` · acsignup · C | ✅ `Konto/KontoErstellen.swift` KontoErstellenBereich |
| Einladung per Mitverfolgen-Link | Untertitel unter „Yovamo“ | Wer einen Link `?folgen=<Schlüssel>&von=<Name>&n=<Reise>` öffnet, sieht statt der Werbezeile „**lena** lädt dich ein, „New York“ mitzuverfolgen. Melde dich an oder erstelle ein Konto.“ (Name/Reise nur Anzeige aus dem Link; nach der Anmeldung fragt die App mit dem echten Besitzer, der Besitzer bestätigt jede Anfrage). Mit Tastatur ausgeblendet wie der Untertitel (16.12.2026) | `09-profil.js` renderGate · `04` vlGateHint · T („Beobachter-Ausbau“) | ❌ (Universal Links) |
| Links aus Yovamo-Mails | Mail-Link `?mode=resetPassword|verifyEmail&oobCode=…` | App öffnet sich selbst mit eigener Seite (statt Firebase-Seite): neues Passwort setzen bzw. E-Mail bestätigen; abgelaufener Link → „Link ungültig“ + Hinweis; Adresse wird aus der URL entfernt (`AKT`, `akRender`). | `09-profil.js` · AKT/akSubmit · C | ❌ (Universal Links fehlen) |

### 1.3 Bereich von unten „Passwort vergessen“ (`#fgPop`)
Kopf mit × rechts (`fgx`). Schritt **Formular**: E-Mail-Feld (vorausgefüllt), Hauptaktion unten „Link senden“. Schritt **Gesendet**: Haken-Symbol, „Mail ist unterwegs an …“ (bei mehreren: „· n. Mail“), Insel mit „Nichts da? – Spam-Ordner, Absender Yovamo“ und „Nur der neueste Link gilt“; ist das Limit erreicht: „Erst einmal genug Mails – neue Mail wieder ab HH:MM“. Wurde in der letzten Minute schon an dieselbe Adresse gesendet, öffnet direkt der Schritt „Gesendet“ (kein Doppelversand). Wegwischen nach unten = schließen. · Web `09-profil.js` fgOpen/fgRender · C · iPhone ✅ `Konto/KontoErstellen.swift` (Sendungen je Adresse in `rp-fgsent`, Regeln Kern `MailSendungen`; Mail über mailPasswort, sonst Firebase-Mail)

### 1.4 Bereich von unten „Konto erstellen“ (`#suPop`)
Kopf „Konto erstellen“, × rechts (`suclose`). Eine Insel mit vier Feldern: E-Mail (aus Anmeldung übernommen), Benutzername (@-Symbol, Haken rechts = Format stimmt: 3–20 Zeichen a–z 0–9 . _ -), Passwort (Auge-Knopf `sueye` zeigt/verbirgt **beide** Passwortfelder), Passwort bestätigen. Darunter die Regeln (Fehlertext ersetzt sie: „Die Passwörter stimmen nicht überein.“ sobald das zweite Feld so lang ist wie das erste). Häkchen Nutzungsbedingungen + Datenschutz (Pflicht, Links öffnen `recht/`). Hauptaktion unten „Konto erstellen“, darunter „Danach bestätigst du deine E-Mail über einen Link.“ Kein Fokus von selbst (Tastatur erst beim Antippen).
**Speichern:** erst Auth-Konto, sofort danach Benutzername belegen (`nameClaim` → `usernames/{name}`); ist der Name vergeben, wird das neue Konto wieder gelöscht und „Der Benutzername @x ist schon vergeben“ gezeigt. Zustimmung `profiles/{uid}.tos/tosAt`. Danach Bestätigungs-Mail. · Web `09-profil.js` openSignup/suCreate · C · iPhone ✅ `Konto/KontoErstellen.swift` (Prüfregeln Kern `KontoRegeln`, Benutzername über `BenutzernameSeite.belegen`, Häkchen mit Links auf recht/; Knopf wie Web immer aktiv, Prüfung beim Absenden; Regel- und Zustimmungstext wie Web, 16.12.)

### 1.5 „E-Mail bestätigen“ (Anmeldefenster, Konto unbestätigt)
Titel, Text „Wir haben dir einen Bestätigungslink an **mail** geschickt …“, Hinweis Spam. Knöpfe: „Ich habe bestätigt“ (`vcheck`, prüft neu), „E-Mail erneut senden“ (`vresend`, bei zu vielen: „Gerade erst gesendet – bitte ein paar Minuten warten.“), „Abmelden“ (`vout`, meldet erst Push ab). · Web `09-profil.js` renderGate · C · iPhone ✅ `EmailBestaetigenAnsicht` (prüft alle 5 s, solange die App vorne ist; Abmelden löscht zuerst die Push-Kennung des Geräts, `PushGeraet.abmelden`, 24.12.2026)

### 1.6 Rundgang „Was kann Yovamo?“ (nur iPhone, Ferdinand 24.12.2026)
Skript freigegeben 24.12.2026 („ja, aber nur iphone App“); die Web-App behält ihre App-Demo. Texte, Reihenfolge, Wege: `Kern/…/Rundgang.swift`, Oberfläche `Yovamo/Rundgang/`.

**Herkunft:** Anmeldefenster › „Was ist Yovamo?“ (unter „Konto erstellen“) · einmal von selbst nach der ersten Anmeldung (Konto höchstens 7 Tage alt, je Konto einmal, nicht wenn der Rundgang schon lief) · Profil › Einstellungen › Hilfe und Info › „Was kann Yovamo?“.
**Aufbau:** Balken je Kapitel, Kapitelname und „Überspringen“ oben; darunter Bild, Titel, Text, „Mehr dazu“/„Weiter“, unten „Selbst ausprobieren“.

| Element / Geste | Ort · Symbol | Wirkung | Web | iPhone |
| --- | --- | --- | --- | --- |
| Willkommen | erste Karte | gezeichneter Globus dreht langsam; „Zeig mir, wie es geht“ weiter, „Später“ schließt | ➖ | ✅ `RundgangKarten`, `RundgangGlobus` |
| „Was hast du als Nächstes vor?“ | zweite Karte | „Eine Reise planen“, „Ich bin gerade unterwegs“, „Ich verfolge eine Reise“, „Alles zeigen“: bestimmt die Reihenfolge; ohne Antwort geht es nicht weiter. Wer nur eingeladen ist (beobachtet, keine eigene Reise), bekommt direkt den Weg „Mitverfolgen“ mit Name und Ziel | ➖ | ✅ `Rundgang.Weg` |
| Tipp rechts / links (30 %), Wischen ← → | Karte | nächste / vorige Karte; nichts läuft von selbst weiter | ➖ | ✅ |
| Wischen ↓ | Karte | folgt dem Finger und schließt, sonst Zurückfedern | ➖ | ✅ |
| Mehr dazu | erste Karte eines Kapitels | zeigt auch die übrigen Karten des Kapitels (Kurzfassung: je Kapitel eine) | ➖ | ✅ |
| Selbst ausprobieren | Hauptaktion unten | öffnet die echte Seite mit der Beispielreise „New York und Boston“; oben Band „Beispielreise · nichts wird gespeichert“ mit „Zum Rundgang“. Schließen eines Bereichs von unten führt ebenfalls auf dieselbe Karte zurück. Bei echter Einladung öffnet sich die echte Reise | ➖ | ✅ `RundgangProbe` |
| Schlusskarte | letzte Karte | „Erste Reise anlegen“ (abgemeldet: „Konto erstellen“), „Beispielreise weiter ansehen“ (nur ohne eigene Reise; Karte, Reise, Entdecken, Chats, Band „Beenden“), „Fertig“ | ➖ | ✅ `RundgangFrei` |

**Speichern:** Nur auf dem Gerät: Stand (`rp-rundgang`), gesehen (`rp-rundgang-gesehen`), gefragt (`rp-rundgang-gefragt-{uid}`). Die Beispielreise schreibt nichts (`Rundgang/Beispielschutz.swift`, Test `BeispielschutzTests`).
**Zurück:** Überspringen, Wischen ↓ und „Fertig“ führen dorthin, wo man herkam (Anmeldefenster, Karte, Hilfe und Info). Erneut geöffnet geht es an derselben Karte weiter, nach dem Ende von vorn.

### 1.6 Nutzungsbedingungen nachträglich
Web: Zustimmung beim Konto erstellen. iPhone: ✅ zusätzlich `NutzungsbedingungenAnsicht` als Vollbild, wenn `tos` fehlt/alt (`Konto/Nutzungsbedingungen.swift`) – Web hat dafür keine eigene Seite (⚠️ Abweichung zugunsten Store-Pflicht).

---

## 1.7 Startseite je nach Lage und „dort weiter, wo ich aufgehört habe“

**Herkunft:** App öffnen (nach dem Anmeldefenster).

| Fall | Bedingung | Wirkung | Web | iPhone |
| --- | --- | --- | --- | --- |
| Kurze Pause | weniger als 5 Std. seit Verlassen (`rp-last` im Gerät) | Exakt die alte Lage: Reise, Seite der Leiste (Karte, Profil samt offener Reiseseite, Mitteilungen, Besucht, Entdecken, Suche, Chats samt offenem Gespräch), Scrollstand; auf der Karte Tagesplan-Bereich (Höhe, Reiter, Tag, Scrollstand), Reise-Menü, Ortskarte, Kartenausschnitt (`lstSave`/`lstRestore`, `mapSnap`). Gespeichert bei `visibilitychange: hidden` und `pagehide`. | `19b-willkommen.js` · C | ⚠️ Reiter, Reise, Tag, Welt und Kartenausschnitt auch nach Beenden (`Karte/LetzteLage` `rp-last`, gemerkt beim Wechsel in den Hintergrund); seit 16.12. auch offener Kartenbereich (Plan/Suche/Gemerkt mit Höhe) und offene Ortskarte; ebenso offene Reiseseite (Profil), ohne Einfahren; offenes Gespräch im Reiter Chats ebenso (`LetzteLage.chat`, einmal als Startzustand, iphone/chat 16.12.); offen: Scrollstand |
| „Der Tag“ | eigene Reise läuft heute | Reise + heutiger Tag gewählt, Karte auf den Tag (`fitDay`), oben Kapsel „Tag n · Als Nächstes: Ort HH:MM“; Tipp auf Stopp → Ortskarte, sonst Tagesplan halbhoch; × schließt Kapsel | `19b` · stsTagHTML/stsWire · C | ✅ `Start/Startseite.swift` (Kapsel so breit wie der Inhalt, mittig wie `.sts-cap`, 16.12.) |
| „Die Reise“ | eigene Reise beginnt in ≤ 14 Tagen | ganze Reise auf der Karte, unten Karte mit Countdown-Ring „Noch n Tage bis Ziel“ und Planungsstand je Tag (farbig = geplant, grau = leer); Tipp auf Tag → Karte auf den Tag; „Öffnen“ → Tagesplan halbhoch | `19b` · stsReiseHTML · C | ✅ `Startseite.swift` |
| „Die Welt“ | sonst (mindestens eine Reise) | Globus ganz sichtbar, unten eigene Reisen als Bildkarten zum waagerechten Wischen (laufende, kommende, vergangene, ohne Datum; eigene vor beobachteten). Wischen → Globus dreht zur vorderen Karte; Tipp → Reise wählen, ganze Reise zeigen | `19b` · stsWeltHTML · C | ✅ `Startseite.swift` |
| Beobachter-Start | beobachtete Reise läuft / beginnt in ≤ 3 Tagen / endete vor ≤ 2 Tagen | „Lebenszeichen“-Karte (siehe [08](08-standort-tavi-sonstiges.md) Beobachter-Start), Wetter, Frage „Neues ansehen?“ | `19c-beobachter-start.js` · C | ✅ `Start/BeobachterKarte.swift`, `Wetter.swift` |
| Weichen | – | Kapsel/Karte verschwindet von selbst, sobald Tagesplan geöffnet oder Reise von Hand gewechselt wird | `19b` · setSheet/tripSwitch-Hülle · C | ✅ |
| Noch keine Reise | – | nichts | `19b` · stsPick · C | ✅ |

---

## 1.8 Leiste unten (Navigationsleiste)

**Aufbau Web:** helle Glaskapsel unten über dem Home-Balken (Abstand Safe Area + 2 px). **7 Plätze** in dieser Reihenfolge (live geprüft):

**iPhone:** Apple-Leiste mit 5 Reitern **nur mit Symbolen, ohne Beschriftung** (Ferdinand 16.12.2026; Name bleibt für VoiceOver, `Hauptseiten.reiter`). Symbole **als Umriss, der gewählte Reiter gefüllt** und in Textfarbe (hell: schwarz, dunkel: hell) statt Akzentblau (Ferdinand 19.12.2026, wie Web): `symbolVariants .none` + `.fill` nur beim gewählten Reiter, Lupe bleibt Linie; `.tint(Farbe.text)` an der Leiste, die Seiten setzen `Farbe.akzent` selbst wieder.

| # | Knopf | Symbol | Aktion | Wirkung | Web | iPhone |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | Karte | gefaltete Karte | `navmap` | Kartenseite (schließt Chat, Profil, Mitteilungen, Besucht, Entdecken, Suche, Planer, Menüs) | G | ✅ Reiter „Karte“ |
| 2 | Besucht | Liste mit Punkten | `navlist` | Besucht-Liste (Orte/Highlights/Fotos) | G | ⚠️ Knopf in der Karte statt Reiter (Entscheidung 13.12. 16:31) – `Karte/BesuchtListe.swift` |
| 3 | Entdecken | Kompass | `navdisc` | Entdecken-Seite | G | ✅ Reiter |
| 4 | Suche | Lupe (nie gefüllt) | `navsrch` | Suche-Seite | G | ✅ Reiter „Suchen“ in der Mitte (Karte · Entdecken · Suchen · Chats · Profil, Ferdinand 14.12.; ohne `role: .search`, weil iOS 26 die Suche sonst fest als Kreis ganz rechts setzt); Tastatur erst beim Tipp ins Suchfeld oben, nicht beim Öffnen (Ferdinand 14.12.) |
| 5 | Chats | Sprechblase + Zahl ungelesen (`#chBadge`) | `navchat` | Chat-Übersicht | G | ✅ `.badge(ChatModell.shared.ungelesenAnzahl)` (`Haupt/Hauptseiten.swift`); stimmt seit 16.12. schon vor dem ersten Öffnen der Chats (Vorladen) |
| 6 | Mitteilungen | Glocke + Zahl (`#bellN`) | `bell` | Mitteilungen-Seite; blendet laufende Meldung aus | G | ⚠️ Glocke im Profil, Zahl als Badge am Profil-Reiter (Entscheidung 13.12.) |
| 7 | Profil | eigenes Profilbild (`#tbAv`) | `navprof` | eigenes Profil | G | ✅ Profilbild bzw. Anfangsbuchstabe im Reiter (`Profil/ProfilReiterBild.swift`), Personensymbol bis zum Laden |

| Geste / Zustand | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| Antippen | Glaslinse (`#tbPill`) bläht sich beim Drücken auf, gleitet unter den Finger, schrumpft beim Loslassen (0,6 s); gewählter Punkt gefülltes Symbol (Lupe nie gefüllt) | `22-leiste-unten.js` · C | ✅ Apple-TabView (Liquid Glass); Umriss, gewählt gefüllt in Textfarbe (19.12.) |
| **Erneut antippen** (Punkt ist schon offen) | Startansicht + nach oben (`tbHome`): **Karte:** Ortskarte, Tagesplan-Bereich, Suche, Menüs schließen, Kartenausschnitt bleibt. **Seiten:** offene Menüs und Filterbereich schließen, Profil zurück auf ersten Reiter („Meine“) und Reiseseite zu, dann nach oben scrollen. Chats: nur wenn Übersicht offen (nicht im Gespräch). Mitteilungen: nach oben. | `22-leiste-unten.js` tbHome, `18-aktionen.js` nav* · C | ⚠️ TabView scrollt nach oben/poppt den Stapel (Apple-Standard); Karte: Ortskarte, Bereiche, Suche, Menüs schließen ✅ `KarteSeite.allesSchliessen`; Profil zurück auf Reiter „Reisen“ (= „Meine“) und nach oben ✅ `ProfilSeite` (`\.reiterNochmal`); Entdecken: Reel zurück zum ersten Vorschlag ✅ `EntdeckenSeite` |
| Antippen, während ein Bereich von unten offen ist | erst den Bereich schließen (`WEG`-Liste), dann wechseln; fremdes Profil + Chat-Info schließen | `22` · C | ✅ (Sheets gehören zur Seite) |
| Bereich von unten offen | Kapsel wird klein (`body.nbo`), Bereich endet als Karte darüber (Abstand Safe Area + 58 px, 8 px Rand, Ecken 26 px) | `22` nbSync · G | ➖ Apple-Sheets |
| Vollbild (Formulare, Foto/Story, Chat-Gespräch, Planer, Tastatur offen) | Leiste ausgeblendet; Bereiche docken ganz unten an | `22` NB_FULL/NB_GONE · C | ✅ `.ohneLeiste()`; Chat-Gespräch zusätzlich `leisteBeimZurueck()`: Leiste fährt beim Öffnen und beim Zurück gleich mit (19.12.2026) |
| Scrollen nach unten | Kapsel wird klein; nach oben bzw. oben angekommen wieder groß. Nicht in Fenstern innerhalb einer Seite (Tagesplan der Kartenansicht, Konto-Bereich) | `22` · C | ✅ wie Web (Ferdinand 14.12.: nicht als Kreis wie Apples `.onScrollDown`): `.tabBarMinimizeBehavior(.never)` + `LeisteGroesse` (`Haupt/Leiste.swift`): Scrollen nach unten in einer Liste → ganze Leiste auf 0,8 um die Unterkante, alle Symbole sichtbar; nach oben/oben angekommen/Reiterwechsel groß; nicht in Blättern/Bereichen von unten, nicht auf der Karte (auch nicht beim Rollen der Tagesleiste oder des kompakten Plans: nur Scrollbereiche ab 85 % Fensterbreite zählen, `LeisteGroesse.ganzeSeite`, Ferdinand 20.12.2026) und nicht auf Seiten ohne Leiste (Chat-Gespräch u. a.; beim Zurück aus dem Chat immer volle Größe, 20.12.2026) |
| Tippen hinter/unter der Kapsel | wird abgefangen (Inhalte dort nicht antippbar) | `22` nbBlocks · C | ✅ (System) |
| **Waagerecht wischen zwischen den Seiten** | Auf Besucht, Entdecken, Suche, Chats, Mitteilungen, Profil: Wischen ←/→ wechselt zur Nachbarseite in Leisten-Reihenfolge, beide Seiten folgen dem Finger 1:1, Linse und Färbung wandern mit (Wechsel ab halbem Weg); am Rand Gummiband. **Auf der Karte nur vom rechten Rand (22 px).** Nicht bei offenem Bereich von unten, im offenen Chat-Gespräch, in Eingaben/Karten/Schiebern/waagerecht scrollbaren Leisten; Reiter innerhalb einer Seite haben Vorrang. Schwelle halber Weg oder Schwung. | `21b-seitenwischen.js` · C | ❌ TabView kann nicht wischen (Ferdinand entscheidet ggf. per Vorschlag) |

## 1.9 Zurück und Verlauf (gilt überall)

| Regel | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| **Zurück führt dorthin, wo man herkam** | Pfeil und Wischen führen zur tatsächlichen Vorgängerseite, nicht zur logischen Elternseite (Profil › Profil bearbeiten → zurück aufs Profil). Seiten, die die vorige Seite schließen (Chat, Planer), merken sie mit `pgFrom()` und öffnen sie beim Zurück still wieder (`pgBack`), inkl. Scrollstand und offener Reiseseite. | `21-zurueckwischen.js` · C | ✅ NavigationStack-Push (Prüfliste Punkt 7) |
| Ausgangslage der Karte | Öffnet ein Tipp auf der Karte etwas Großes (Seite, Bereich, Pop-up) und schließt dabei das Reise-Menü oder klappt den Tagesplan ein, kommt nach dem Schließen die Lage zurück: Bereich mit Höhe, Reiter, Tag, Scrollstand, Reise-Menü (Filter, Scroll; steht sofort da, fährt nicht neu ein: `RETNOW`, `fxStill`, 20.12.), Ortskarte, Ausschnitt (`RETW`, `mapSnap`/`mapRestore`). Ausnahme: laufende Navigation („Los“ ist abgeschlossen). | `21` · C | ⚠️ nur, was SwiftUI selbst hält; dazu (20.12.): Seite aus dem Reise-Menü (Planer, Einstellungen, Reise-Details) fährt von rechts über das offene Menü, Zurück (‹, Wischen vom linken Rand) zeigt es sofort wieder, ohne neues Hochfahren (`ReiseMenueSeitenBild` in `ReiseMenue.swift`); „Auf der Karte zeigen“ aus der Seite schließt Seite und Menü. Punkt auf der Karte antippen, während Plan/Suche/Gemerkt offen ist (16.12.): Bereich macht Platz, Ortskarte öffnet; nach dem Schließen kommt der Bereich in derselben Höhe zurück (`KarteSeite.ortBlattOeffnen`/`ortBlattZu`, `.bereich(hoehe:)`); ein neu geöffneter Bereich startet halbhoch |
| **Zurückwischen** (Vollbildseiten ohne Leiste) | Wischen von links nach rechts bringt eine Ebene zurück, die obere Seite folgt dem Finger, die untere steht 30 % links und kommt mit; Schwelle halber Weg oder Schwung; sonst zurückfedern und Zustand wie vorher. Gilt für: Story-Editor, fremdes Profil, Reiseseite, Zielseite, Chat-Info, Konto-Seite (+Unterseiten), Planer; Chat-Gespräch hat eigenes Wischen. Nicht auf Eingaben, Karten, Schiebern, Griffen, Zeilen mit eigenem Wischen; vom linken Rand (24 px) auch über waagerecht gescrollten Leisten. | `21-zurueckwischen.js` swbAdd · C | ✅ Apple-Rand-Zurückwischen |

## 1.10 Bereiche von unten: Wegwischen, Höhen, Hauptaktion

| Regel | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| **Wegwischen nach unten** | Jeder Bereich von unten folgt dem Finger; halber Weg oder Schwung → fährt mit Fingertempo weg (0,12–0,3 s) und schließt, sonst zurückfedern. Innen scrollbarer Inhalt nur, wenn oben am Anfang. Nicht an Reglern, aktiven Textfeldern, Sortier-Griffen (`.grip`), im untersten 24-px-Streifen. Tastatur geht beim Ziehen mit weg. Maus: nur am Kopf (44 px). Liste `WEG`: Reise-Menü, Ebenen, Filter, Menüs `#jpMenu`, Suche, Ort-Detail, Reise-Formular, Platzhalter, Story-Archiv, Highlight, Teilen, Konto-Bereiche, Rückfragen (= Abbrechen), Ankündigen, Umbenennen, Unterkunft, Tag wählen, Tavi, alle `.pop` mit Kopf, Ortskarte. | `15c-wegwischen.js` · C | ✅ Apple-Sheet-Wischen |
| Zweistufige Bereiche | Suche (Kartenansicht): halbhoch ⇄ hoch per Ziehen, von halbhoch nach unten schließt. Ortskarte: öffnet groß; Ziehen nach unten rastet erst **klein** ein (nur Kopf, Tag/Reise, Knopfleiste), weiter ziehen schließt; nach oben wischen oder Kopf/Griff antippen → wieder groß. Kartenknöpfe folgen der Ortskarte. | `15c` cardMini, `15d` · C | ⚠️ `presentationDetents` – je Bereich prüfen (siehe 02/03); Ortskarte der Karte hat seit 16.12. die kleine Stufe (`.bereich(klein: 190)`); Kartenknöpfe folgen seit 16.12. jedem Bereich mit freier Karte (`BlattOben`, `.bereich(karteFrei:)`), über halber Höhe blenden sie aus |
| Hauptaktion | Fertig, Sichern, Weiter, Hinzufügen … als blauer Knopf **unten volle Breite** (`.sh-foot`) | `15c` footPlace · C | ✅ `HauptAktion` (seit 19.12. Apple-Glas getönt `.glassProminent` im Akzent #467B95, Schrift `Farbe.aufAkzent`, leichter Schatten) |
| **Akzent „Logo dunkel“ im Apple-Glas-Stil** (Ferdinand 19.12.2026) | Akzent #467B95 (dunkel #86B4CB, Schrift darauf #10151F) für gewählte Knöpfe, Haken, Zähler, Punkte, Hauptaktion. Gefüllte Flächen: senkrechter Verlauf (oben +13 % Weiß, unten +13 % Schwarz), sanfter heller Schein unten, kein weißer Rand, leichter Schatten an runden gewählten Knöpfen; Linien/Schrift/Symbole flach im Ton | Akzent-Schicht `app.css` · G | ✅ 19.12. `Farbe.akzent`/`aufAkzent`/`akzentVerlauf`, Bausteine `AkzentGlas` (`.akzentFlaeche(form)`) und `AkzentWahl` (`.akzentWahl(an, sonst:, in:)`), AccentColor; Test `AkzentTests` |
| × immer rechts, Titel mittig, Griff oben | REGEL 08.12. | CSS · G | ✅ `BereichKopf` |
| Kopf nahtlos | Kopf eines Bereichs bekommt erst beim Scrollen weiches Glas | `15c` · C | ✅ (Toolbar-Standard) |

## 1.11 Meldungen (Glasinsel unten)

**Aufbau:** Insel unten über dem untersten Bedienstreifen (Planungsleiste, Bereich, Leiste, Chat-Eingabe; bei offener Tastatur darüber), nie über der Kopfzeile. Links Symbol im grauen Kreis (Fehler gedämpft rot), Text bis zwei Zeilen + leise zweite Zeile, rechts eine Aktion in Blau, feiner Strich unten = Restzeit. Kartenknöpfe rechts weichen nach oben aus.

| Element / Geste | Wirkung | Web | iPhone |
| --- | --- | --- | --- |
| Erscheinen | fährt von unten ein; Symbol nach Inhalt: Fehler, gelöscht (Papierkorb), gemerkt (Lesezeichen), Erfolg (Haken), Person, Frage, Info | `18-aktionen.js` tShow/tKind · C | ✅ 16.12. `Gestaltung/UntenMeldung` (`.untenMeldung($m)`): Glasinsel, Symbol im grauen Kreis (Fehler rot), Text 2 Zeilen + leise Zeile (`unter:`), Restzeit-Strich; Bereiche stellen nach und nach um |
| Dauer | Standard 5 s, mit Aktion länger (Freundschafts-Meldung 7 s) | `18` · C | ✅ 5 s, mit Aktion 7 s |
| **Rückgängig** | nach Löschen/Verschieben im Plan: Knopf „Rückgängig“ nimmt die eigene Aktion zurück (`undo`/`undoRun`; was andere inzwischen geändert haben, bleibt, 31.12.2026), sonst wird nach 5 s endgültig gespeichert | `18` toast/undo · C | ⚠️ `UntenMeldung(…) { zurück }` auf der Karte (Verschieben, Einplanen, Alternative) und in Mitteilungen; iPhone speichert sofort und stellt beim Rückgängig zurück |
| Tipp auf Text | je nach Meldung (z. B. „Ansehen“ öffnet Freunde/Profil) | `18` frToast · C | ⚠️ Hinweis neuer Mitteilungen oben (`MitteilungHinweis`): Tipp öffnet die Mitteilungen im Profil und seit 18.12. darüber gleich den Inhalt des Eintrags (wie Web); `UntenMeldung(text, symbol:, aktion:)` kann eine eigene Aktion rechts tragen |
| Nach unten wischen | schließt die Meldung | `18` · C | ✅ 16.12. |

## 1.12 Rückfragen (Entscheidungen)

**Aufbau (Entwurf C „Schwebende Glasinseln“, 11.12.2026):** zwei Inseln unten mit 8 px Rand – oben Symbol (rot bei Löschen/Verlassen), Titel, Text und die Aktion(en) volle Breite (Löschen gedämpft rot), darunter eigene Insel „Abbrechen“ (optional mit Hinweis). Fährt von unten ein. **Wegwischen nach unten oder Tipp daneben = Abbrechen**, Esc am Laptop.

| Rückfrage | Text | Aktion | Web | iPhone |
| --- | --- | --- | --- | --- |
| Foto löschen | „Das Foto wird aus der Reise entfernt, auch für alle Mitreisenden.“ | Löschen | `14-wege-orte.js` CONFIRM.phdel · C | ✅ confirmationDialog (prüfen je Stelle) |
| Kommentar löschen | – | Löschen | CONFIRM.cmdel · C | ✅ |
| Reise löschen | „… kommt unter ‚Gelöschte Reisen‘ (unten im Profil) und kann dort wiederhergestellt werden. Bei gemeinsamen Reisen verschwindet sie auch für alle Mitreisenden und Beobachter.“ | Löschen | CONFIRM.deltrip/pfdel · C | ✅ gleicher Text (`ReiseEinstellungen.swift`, 16.12. „unten im Profil“ statt „… der Web-App“, Gelöschte Reisen gibt es jetzt auch im iPhone-Profil) |
| Endgültig löschen | „… dauerhaft entfernt – auch für alle Mitreisenden. Das kann nicht rückgängig gemacht werden.“ | Endgültig löschen | CONFIRM.trippurge · C | ✅ `Reisen/GeloeschteReisen.swift` (gleicher Text, rot, Rückfrage) |
| Einladung zurückziehen | – | Zurückziehen | CONFIRM.minvdel · C | prüfen |
| Gruppe löschen | „Die Gruppe wird entfernt. Deine Freunde bleiben, wie sie sind.“ | Gruppe löschen | CONFIRM.fgdel · C | prüfen |
| Ort löschen | „„Name“ wird aus der Reise entfernt.“ | Löschen | `18` moredel · C | ✅ |
| Weitere | `askConfirm(Titel, Text, Knopf, …)` und `askChoice` an vielen Stellen; jeweils in den Bereichsdateien genannt | – | `14` askConfirm · C | – |

## 1.13 Tastatur (gilt für alle Eingabefelder)

| Regel | Web | iPhone |
| --- | --- | --- |
| Tastatur verdeckt nie ein aktives Feld oder dessen Vorschläge; Bereiche heben sich gleichzeitig mit der Tastatur (Vorhersage der Höhe, gleiche Kurve) | `docs/BEWEGUNG.md` Block Tastatur, `regel-tastatur-fluessig` · C | ✅ System |
| Beim Wegwischen eines Bereichs geht die Tastatur mit | `15c` kbAway · C | ✅ `.scrollDismissesKeyboard`/Sheet |
| Kein Fokus von selbst in Formularen, wo das die Seite springen ließe (Konto erstellen) | `09-profil.js` · C | ✅ |

---

## Fehlliste iPhone (Grundgerüst)

1. ~~Konto erstellen (Bereich 1.4, inkl. Benutzername belegen, Zustimmung)~~ – ✅ 13.12.
2. ~~Passwort vergessen (1.3) und E-Mail bestätigen (1.5)~~ – ✅ 13.12.
3. Links aus Yovamo-Mails (Passwort setzen, E-Mail bestätigen) als Universal Link – ❌
4. Gemeinsame **Meldungen** unten mit Symbol, Aktion und **Rückgängig** nach Löschen/Verschieben – ⚠️ Baustein `Gestaltung/UntenMeldung` (`.untenMeldung($m)`, Rückgängig 5 s) da, genutzt (Stand 16.12.) auf der Karte (Verschieben, kompakter Plan, Etappen), in Gemerkt, Besucht, Mitteilungen, Markieren, Standort der Mitreisenden; Tagesplan nutzt die eigene Rückgängig-Kapsel des Planers
5. ~~Erneut antippen des Reiters Karte: Ortskarte, Tagesplan, Suche, Menüs schließen~~ gebaut (`Haupt/Hauptseiten` Zähler → `KarteSeite.allesSchliessen`, auch geschobene Seiten zurück); andere Reiter: Apple scrollt/geht selbst zurück; dazu Umgebungswert `reiterNochmal` je Reiter (16.12.), an dem Profil (Reiter „Reisen“ + nach oben) und Chats (Suche/Filter/Auswahl zu) eigenen Zustand zurücksetzen ✅ 16.12.
6. Lage nach dem Beenden der App wiederherstellen wie `rp-last` – ⚠️ 14.12. Reiter, Reise, Tag, Welt, Ausschnitt gebaut (`Karte/LetzteLage`); 16.12. Kartenbereich, Ortskarte, Reiseseite im Profil; offenes Gespräch (Chat-Thread), Scrollstand offen
7. Zwischen den Hauptseiten wischen – ➖ entschieden 16.12. (Ferdinand): nicht bauen, Apple-Leiste bleibt
8. ~~Logo-Start statt leerer Ladeanzeige~~ ✅ 14.12. (Startbildschirm + `LogoStart`)
9. ~~Profil-Reiter mit eigenem Profilbild~~ – ✅ 14.12.
10. ~~Zahl ungelesener Chats am Reiter Chats~~ ✅ 14.12. (`Haupt/Hauptseiten` `.badge(ChatModell.shared.ungelesenAnzahl)`)
