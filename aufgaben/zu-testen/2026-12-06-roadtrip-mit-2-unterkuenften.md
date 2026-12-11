# Roadtrip mit 2 Unterkünften

Eingang: 2026-12-06 · Quelle: Aufgaben-Board · Thread: https://claude.ai/code/project/chan_01GME3cZcV3f7wrHLAnvkHqF?thread=cmsg_01GME3cZcV3f7wrHLAnvkHqFFFxBLrcMA1BavKrDgfdgKb

Nicht ok: 2026-12-11 – Funktion fehlerhaft: Ferdinand kann der Reise keine Unterkünfte hinzufügen. Weder in der Ortskarte eines Hotels gibt es die Option dazu, noch im Reiseplan dort, wo man die Unterkünfte plant. (Im Code vorgesehen: „Nacht …: noch keine Unterkunft“ im Planer (plstay), Kachel „Unterkunft“ in der Ortskarte (poistay), „+“ unter „Unterkünfte“ (stayadd).) Thread: VOR Beginn der Bearbeitung Ferdinand konkrete Fragen stellen, was genau das Problem ist.

In Arbeit: 2026-12-11 – Thread „Flüge und mehrere Ziele pro Reise planen“ stellt zuerst Rückfragen (Entscheidungskarten), danach Ursache und Behebung.
Antwort Ferdinand 2026-12-11 (Sprachchat): Problem ist inzwischen gelöst. Ein Hotel, das er auf der Karte sucht und findet, kann er direkt einplanen oder zur Auswahl hinzufügen und später aus der Auswahl eins aussuchen (vgl. zu-testen/2026-12-11-unterkunft-einplanen.md, v1091). Rückfragen 2–4 damit hinfällig; Roadtrip mit 2 Unterkünften kann jetzt erneut getestet werden.
Neuer Befund 2026-12-11 (Sprachchat): Planer › Unterkünfte: oben Zeitleiste der Nächte ohne Hotel, unten die Kandidaten aus „Zur Auswahl“ mit „… km zu den Zielen“. Bei einem Roadtrip mit drei Städten als Ziele stimmt die Angabe nicht (wirkt wie ein Mittelwert): zwei Hotels zeigen je 256 km, liegen aber mitten in einer der Zielstädte. Gewünscht: Entfernung zum passenden Ziel (das Ziel, in/bei dem das Hotel liegt bzw. dessen Nächte es abdeckt), nicht über alle Ziele gemittelt. Genaue Darstellung ggf. mit Ferdinand klären.

Idee Ferdinand 2026-12-11 (Sprachchat), vor dem Bauen mit ihm abstimmen:
- Nur bei Reisen mit mehreren Zielen: Beim Merken einer Unterkunft wird sie gleich einem Ziel der Reise zugeordnet. Die km-Angabe bezieht sich dann auf dieses Ziel, beim Einplanen erscheinen die Kandidaten beim passenden Ziel.
- Reise mit nur einem Ziel: keine Zuordnung nötig, nichts abfragen.
- Kommt nachträglich ein weiteres Ziel hinzu, sind alle bis dahin gemerkten Hotels dem bisherigen Ziel (vorherigen Ort) zugeordnet.

Prüfen: Roadtrip mit 2–3 Zielen › Hotel merken (Ziel vorgewählt, änderbar) › Planer › Unterkünfte nach Ziel gruppiert, km zum eigenen Ziel · v1105
Wunsch Ferdinand 2026-12-11: Auch eine Adresse kann eine Unterkunft sein (gewählt: überall – Suche und Ortskarte).
Prüfen: „+“ bei Unterkünfte › Adresse eintippen (z. B. Ferienwohnung) erscheint als „Adresse · …“; Adresse auf der Karte › Mehr › „Als Unterkunft“ (nur Adressen, nicht Parks/Lokale) · v1110
