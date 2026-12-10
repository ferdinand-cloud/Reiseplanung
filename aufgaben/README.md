# Aufgaben-Eingang

Hier legt Ferdinand (bzw. Claude aus den Sprachgesprächen mit Ferdinand) Aufgaben für dieses Projekt ab. Der Projektkoordinator holt sie sich hier ab, statt dass Prompts in den Chat kopiert werden.

## Ordner = Status

| Ordner | Bedeutung |
| --- | --- |
| `offen/` | Neu, noch nicht begonnen |
| `in-arbeit/` | Vom Koordinator übernommen, in Umsetzung oder wartet auf Ferdinands Antwort/Freigabe |
| `erledigt/` | Fertig umgesetzt und gepusht |

Der Status einer Aufgabe ist allein der Ordner, in dem die Datei liegt. Verschoben wird immer mit `git mv`, damit die Geschichte erhalten bleibt.

## Dateiname

`JJJJ-MM-TT-NN-kurztitel.md`, z. B. `2026-12-10-01-navigation-fahrtrichtung.md` (`NN` = laufende Nummer am Tag). Sortiert nach Name ergibt sich die Eingangsreihenfolge.

## Aufbau einer Aufgabe

Siehe `vorlage.md`. Oben steht der Auftrag (wie bisher der Prompt), unten führt der Koordinator das Protokoll.

## Ablauf für den Koordinator

1. Auf „Schau in die Aufgaben“ (oder zu Beginn einer Sitzung): `aufgaben/offen/` lesen, älteste zuerst.
2. Beim Übernehmen: Datei nach `in-arbeit/` verschieben, im Protokoll „Übernommen: Datum“ eintragen, committen und pushen.
3. Rückfragen und Designvorschläge wie im Auftrag beschrieben mit Ferdinand klären; Stand im Protokoll festhalten (z. B. „Wartet auf Auswahl Entwurf A/B“).
4. Nach Umsetzung und Push: im Protokoll „Erledigt: Datum · App-Version (sw.js) · Commit“ und eine Zeile, was umgesetzt wurde bzw. bewusst nicht; Datei nach `erledigt/` verschieben, committen und pushen.
5. Wird ein Teil nicht umgesetzt oder verschoben: im Protokoll vermerken und Ferdinand fragen, ob daraus eine neue Aufgabe in `offen/` werden soll.

Aufgaben werden nie gelöscht.
