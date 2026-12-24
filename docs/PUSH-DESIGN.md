# Push-Mitteilungen der iPhone-App – Gestaltung

Stand 13.12.2026 · Thread „Push-Mitteilungen der iPhone-App gestalten“. Grundversand gebaut 24.12.2026 (Texte, Stapel 5B, Herzen leise, Tipp öffnet Chat/Mitteilungen): `docs/PUSH-IPHONE.md`. Profilbild, Bild rechts, Knöpfe und aufgeklappte Ansichten folgen.
Entwurfsbilder: Projektdateien `push-design-iphone/` (je Thema eine Übersicht und je Variante ein Bild, Quelle in `quelle/`).
Gilt für die native App in `apple/`. Die Web-App bleibt bei ihrem Web-Push (dort sind Profilbild, Bilder und Knöpfe nicht möglich, siehe Projektdatei `push-mitteilungen/ios-regeln.md`).

## Entscheidungen
Alle fünf Themen sind entschieden (Ferdinand 13.12.2026). Chat und Reise bekommen eine eigene aufgeklappte Ansicht (Notification Content Extension), die Anzeige „Nächster Stopp“ wird die Zeitleiste.

| Thema | Varianten | Empfehlung | Entschieden |
| --- | --- | --- | --- |
| 1 Chat | A Schlicht · B Wie iMessage · C Mit Verlauf | B | **C Mit Verlauf** (Ferdinand 13.12.2026 22:11) |
| 2 Kommentare, Gefällt mir, Freundschaft | A Schlicht · B Mit Bild · C Mit Bild, Herzen gesammelt und leise | C | **C** (Ferdinand 13.12.2026 22:12) |
| 3 Reise (Einladung, Tipp, Ankündigung) | A Schlicht · B Mit Titelbild · C Mit Reisekarte | B | **C Mit Reisekarte** (Ferdinand 13.12.2026 22:14) |
| 4 Unterwegs („Nächster Stopp“) | A Eine Zeile · B Mit Fortschritt · C Zeitleiste | B | **C Zeitleiste** (Ferdinand 13.12.2026 22:17) |
| 5 Stapel | A Ein Stapel · B Je Chat und je Reise · C Je Thema | B | **B Je Chat und je Reise** (Ferdinand 13.12.2026 22:18) |

## Was Apple vorgibt (Recherche 13.12.2026)
Quellen: Apple HIG „Notifications“ und „Managing notifications“, Apple-Doku „Implementing communication notifications“, „UNNotificationAttachment“, „Starting and updating Live Activities with ActivityKit push notifications“, Polarsteps-Hilfe „Notifications“.

- **Aussehen gehört iOS.** Form, Glas, Schrift und Farben der Mitteilung legt das System fest. Gestaltbar sind: Bild links (App-Symbol oder Profilbild), Titel, Untertitel, Text, kleines Bild rechts, Inhalt der aufgeklappten Ansicht, bis zu vier Knöpfe, Ton, Stapel, Dringlichkeit.
- **Text:** Titel kurz und ohne Punkt am Ende, Text in ganzen Sätzen, nichts selbst kürzen. App-Name und App-Symbol nicht in den Text schreiben, das System zeigt sie selbst. Kein Auftrag im Text („Öffne die App und …“), dafür Knöpfe.
- **Vorschau aus:** Hat jemand die Vorschau abgeschaltet, zeigt iOS nur „Mitteilung“. Je Art einen neutralen Ersatztext hinterlegen („Neue Nachricht“, „Neuer Kommentar“, „Freundschaftsanfrage“, „Einladung“, „Tipp“).
- **Profilbild wie iMessage (Communication Notification):** nur für direkte Kommunikation (Nachrichten, Anrufe). Braucht die Fähigkeit „Communication Notifications“, `INSendMessageIntent` in `NSUserActivityTypes` und eine Notification Service Extension, die das Profilbild lädt, den Absender als `INPerson` setzt und die Mitteilung umschreibt. Gruppen: `speakableGroupName` und Gruppenbild, gleiche `conversationIdentifier` je Chat. Solche Mitteilungen kommen auch durch die geplante Zusammenfassung und können je Kontakt durch einen Fokus.
- **Bild in der Mitteilung:** Die Service Extension lädt das Bild und hängt es an (JPEG, PNG, GIF bis 10 MB). Zugeklappt erscheint es klein rechts, aufgeklappt groß. Die Extension hat wenig Zeit, deshalb kleine Vorschaubilder vom Server schicken und ohne Bild zustellen, wenn das Laden nicht klappt.
- **Eigene aufgeklappte Ansicht:** Notification Content Extension (z. B. Chatverlauf, Reisekarte). Mehr Aufwand, je Art eine eigene Ansicht.
- **Knöpfe:** höchstens vier, kurze Wörter, kein Knopf, der nur die App öffnet. Löschende Knöpfe sparsam, sie erscheinen rot. Jeder Knopf bekommt ein Symbol rechts. Die erste nicht löschende Aktion ist die, die die Uhr beim Doppeltipp ausführt, deshalb die häufigste nach oben.
- **Dringlichkeit:** passiv (ohne Ton, wartet), aktiv (Standard), zeitkritisch (kommt durch Fokus und Zusammenfassung, nur für Dinge, die jetzt oder binnen einer Stunde zählen), kritisch (nicht für uns). Werbung nur mit ausdrücklicher Zustimmung und nie zeitkritisch.
- **Zahl am Symbol:** nur ungelesene Mitteilungen zählen und sofort aktuell halten.
- **Live Activity:** Start und Aktualisierung aus der App oder per Push (eigener Push-Schlüssel je Aktivität, Start per Push ab iOS 17.2). Normale Aktualisierungen mit niedriger Priorität schicken, nur Wichtiges mit hoher, sonst drosselt iOS. Nach dem Ende bleibt sie bis zu vier Stunden stehen, wenn man kein früheres Ende setzt. Die 8-Stunden-Grenze steht in `docs/WATCH-APP.md`.
- **Vorbilder:** WhatsApp zeigt Chat-Mitteilungen mit Profilbild und kleinem App-Zeichen und bietet Antworten aus der Mitteilung. Instagram zeigt bei Kommentaren und Herzen das betroffene Bild klein rechts und sammelt Herzen. Beides aus eigener Kenntnis, heute nicht an einer Quelle nachgeprüft. Polarsteps schickt laut Hilfe: Herzen und Kommentare, neue Schritte von Leuten, denen man folgt, Freundschaftsanfragen, Erinnerung an kommende Reisen, dazu Werbung für das Reisebuch, alles je Art abschaltbar.

## Die Arten und ihre Texte
Die Texte stammen aus `functions/lib/mitteilung-logik.js` und bleiben gleich, damit Web und iPhone dasselbe sagen.

| Art (Schalter) | Titel | Text | Bild rechts | Knöpfe | Dringlichkeit | Stapel |
| --- | --- | --- | --- | --- | --- | --- |
| Chat, einzeln (chat) | Name | Nachricht, „Foto · Ort“, „Sprachnachricht · 0:14“ | Foto oder Ort | Antworten, Gefällt mir, 1 Stunde stumm | Kommunikation | je Chat |
| Chat, Gruppe und Reisechat | Absender, darunter Gruppenname | wie oben | wie oben | wie oben | Kommunikation | je Chat |
| Erwähnung, Antwort, Kommentar (cmt) | „Lena hat dein Foto kommentiert“ | Kommentar oder „In „Reise““ | betroffenes Foto | Antworten, Gefällt mir | aktiv | Soziales |
| Gefällt mir (like) | „Max gefällt dein Foto“ | „In „Reise““ | betroffenes Foto | keine | passiv | Soziales |
| Freundschaftsanfrage (friend) | „Neue Freundschaftsanfrage“ | Name | Profilbild | Annehmen, Ablehnen | aktiv | Soziales |
| Einladung (reise) | „Max lädt dich ein“ | „Zur Reise „Tokio 2027““ | Titelbild | Annehmen, Ablehnen | aktiv | je Reise |
| Beitritt, Anfrage zum Mitverfolgen (reise) | „Anna ist „Tokio 2027“ beigetreten“ | „Als Mitreisende(r)“ | Profilbild | bei Anfrage: Annehmen, Ablehnen | passiv, Anfrage aktiv | je Reise |
| Tipp (plan) | „Anna hat dir einen Tipp geschickt“ | Ortsname | Foto des Orts | Merken, Danke sagen | aktiv | je Reise |
| Ankündigung (trip) | „Lena fährt nach Lissabon“ | „Hast du Tipps?“ | Profilbild | Tipp schicken (öffnet die Auswahl) | passiv | Soziales |
| Zeit zu gehen | „Zeit zu gehen“ | „12 Min. zu Fuß zum Meiji-Schrein“ | Kartenausschnitt | Route starten, In 10 Minuten erinnern | zeitkritisch | Unterwegs |
| Angekommen | „Angekommen: Meiji-Schrein“ | „Stopp 2 von 6 · Tag 2“ | keins | Abhaken, Bewerten, Ankunft teilen | aktiv | Unterwegs |

„Sprachnachricht“ und Fotos zeigen in der Mitteilung nie den Inhalt, wenn in der App „Nur Name“ gewählt ist. Privates bleibt privat: Das Bild rechts kommt nur mit, wenn die empfangende Person es in der App auch sehen darf (gleiche Prüfung wie `pubOf`).

## Die Varianten
**1 Chat.** A: App-Symbol, Name, Text, Antworten aus der Mitteilung. B: Profilbild mit kleinem Yovamo-Zeichen, in Gruppen das Gruppenbild mit Absender fett und Gruppenname darunter, Foto oder Ort klein rechts und aufgeklappt groß. C: wie B, aufgeklappt zusätzlich die letzten Nachrichten und das Antwortfeld sofort. Empfehlung B, weil es der Standard ist, den man von iMessage und WhatsApp kennt, und Chat-Mitteilungen damit richtig durch Fokus und Zusammenfassung kommen. C kann später dazukommen.

**2 Soziales.** A: jede Mitteilung einzeln, nur Text. B: mit dem betroffenen Foto rechts. C: wie B, aber Herzen zum selben Foto werden eine Mitteilung („Max, Anna und 2 weiteren gefällt dein Foto“) und kommen ohne Ton. Empfehlung C, weil viele Herzen sonst den Sperrbildschirm füllen und Apple vor Wiederholungen warnt.

**3 Reise.** A: nur Text. B: Titelbild der Reise oder Ortsfoto rechts, aufgeklappt groß, Knöpfe Annehmen und Ablehnen. C: aufgeklappt eine eigene Reisekarte (Titelbild, Zeitraum, Mitreisende), beim Tipp der Ort auf der Karte. Empfehlung B, C später für die Einladung.

**4 Unterwegs.** Live Activity „Nächster Stopp“: A eine Zeile, B mit Reise, Abgehzeit und Fortschritt als Punkte in der Tagesfarbe, C Zeitleiste aus drei Stopps. Dynamic Island klein: Tageskreis und Uhrzeit, gedrückt: Ort, Weg, Knöpfe Route und Abhaken. Empfehlung B, es zeigt alles Nötige und bleibt niedrig.

**5 Stapel** (`threadIdentifier`). A: alles in einem Stapel. B: je Chat, je Reise, Soziales zusammen, Unterwegs für sich. C: je Thema. Empfehlung B.

## Was der Bau später braucht
- Bezahltes Apple-Konto (Push, Communication Notifications, App Group).
- Zwei Erweiterungen in `apple/`: Notification Service Extension (Profilbild, Bild rechts), bei Variante C zusätzlich eine Notification Content Extension.
- Server: APNs-Versand neben dem Web-Push in `functions/` (gleiche Texte und Schalter, zusätzlich Art, Stapel, Dringlichkeit, Adresse des Vorschaubilds, Chat- und Absender-ID). Knöpfe wie Annehmen, Gefällt mir oder Abhaken schreiben direkt in Firestore, ohne die App zu öffnen.
- Neue Felder gehören in `docs/DATENMODELL.md`, sobald gebaut wird.
