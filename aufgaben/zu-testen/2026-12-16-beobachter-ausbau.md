# Beobachter-Ausbau nach Polarsteps-Vergleich bauen

Eingang: Entscheidungen Ferdinand 16.12.2026 im Thread [Reise teilen und Rückblick mit Polarsteps vergleichen](https://claude.ai/code/project/chan_01GME3cZcV3f7wrHLAnvkHqF?thread=cmsg_01GME3cZcV3f7wrHLAnvkHqFCHfv63qLjBtGxZZgE2wukR) · Bericht https://claude.ai/artifact/BxMn7CYyMgLiSxdks25vAx

Zu bauen (Web zuerst, iPhone-Teil auf Zweig iphone/<bereich>):
1. Anmeldeseite bei Mitverfolgen-Link (`?folgen=`): Hinweis „<Name> lädt dich ein, „<Reise>“ mitzuverfolgen“ (+ Titelbild), Konto erstellen als Hauptknopf. Bestätigen jeder Anfrage bleibt.
2. Abend-Erinnerung an den Reisenden (~19 Uhr Ortszeit), nur wenn Beobachter dabei und der Tag leer ist: Fotos des Tages hinzufügen + ein Satz Tagebuch, abschaltbar. Nur Push (keine E-Mail).
3. Beobachter-Karte: bisheriger Weg zwischen erlebten Orten entlang der Strecke (keine Luftlinie, keine Zeiten/Verkehrsmittel); Regel „Beobachter: keine Routen“ für Erlebtes gelockert (DATENMODELL/Privatsphäre nachziehen, ggf. pubOf + Regeln).
4. Texte für Beobachter: Story „Eure Reise/Route“ → „Lenas …“, Tagesrückblick „geplante Orte“ → „besuchte Orte“, „Erledigte ausblenden“ ausblenden.
5. iPhone-App: Link zum Mitverfolgen (an/aus, teilen, neuer Link) + Anfragen annehmen/ablehnen in ReiseEinstellungen; Mitteilung „vreq“ öffnet die Anfrage.
Später: Story als Video teilen.

Thread: Reise mitverfolgen für Beobachter ausbauen
Prüfen: Mitverfolgen-Link als Gast öffnen (Anmeldeseite nennt dich und die Reise), als Beobachter Story „<Name>s Reise“ und Weg auf der Karte, Reise-Einstellungen › Beobachter › „Abends erinnern“ · v1143 (Erinnerung kommt erst nach Freigabe des Functions-Uploads); iPhone-App: Reise-Einstellungen › Teilen › Link zum Mitverfolgen, sobald iphone/beobachter in main ist
