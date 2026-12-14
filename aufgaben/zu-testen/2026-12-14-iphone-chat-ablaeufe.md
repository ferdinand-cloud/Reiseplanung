# Chat in der iPhone-App: Abläufe und Gesten wie die Web-App

Eingang: 2026-12-13 · Quelle: Koordinator (docs/funktionen/05-chat.md, Nachtauftrag) · Thread: [Chat in der iPhone-App bauen](https://claude.ai/code/project/chan_01GME3cZcV3f7wrHLAnvkHqF?thread=cmsg_01GME3cZcV3f7wrHLAnvkHqFHWibmJZpMrzsHftUhUidUT)
Prüfen: iPhone-App › Chats: Nachricht zur Seite wischen = Antworten, Entwurf bleibt je Chat („Entwurf:“ in der Liste), Nach-unten-Knopf mit Zahl, fixierte Chats halten und ziehen, Zeile wischen › Mehr, Halten = Vorschau; Hinweis-Banner bei neuer Nachricht (nach unten ziehen = Schnellantwort); Tag-/Gruppen-Karte übernehmen, Reise-Einladung annehmen, im Reisechat Platzhalter abstimmen und übernehmen; Ortskommentare: Herz, „N Antworten ansehen“, „Auch für Freunde“ · iphone/chat bis 9e98c576

## Auftrag

Alle ❌/⚠️ in docs/funktionen/05-chat.md abarbeiten, iOS-typisch (Aufbau wie Web, Gesten/Optik wie Apple).

## Offen

- Zahl ungelesen am Reiter Chats: Wert liefert ChatModell.shared.ungelesenAnzahl, Einhängen macht der Haupt-Thread.
- Geteilte Ankunft senden: braucht die eigene Navigation (02).
- Gruppe in den Chat schicken: braucht Gruppen im Plan (Planer).
