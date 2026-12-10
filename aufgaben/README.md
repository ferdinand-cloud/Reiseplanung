# Aufgaben-Eingang

Das einzige Aufgabensystem des Projekts (seit 10.12.2026; das frühere Aufgaben-Board ist nur noch Archiv).
Ferdinand legt Aufträge hier ab, meist über Claude im Sprachchat. Der Projektkoordinator verteilt sie an Threads.

**Überblick:** `STAND.md` – wird nach jedem Push automatisch aus den Ordnern erzeugt (Action „Aufgaben-Stand“, Skript `tools/stand.mjs`). Nie von Hand bearbeiten. Den kurzen Absatz „Wo die App steht“ oben pflegt der Koordinator in `ueberblick.md`.

## Ordner = Status

| Ordner | Bedeutung |
| --- | --- |
| `offen/` | Dran, noch nicht begonnen. Reihenfolge = Dateiname |
| `in-arbeit/` | Ein Thread baut daran oder wartet auf Ferdinands Antwort/Auswahl |
| `zu-testen/` | Fertig gebaut und live, wartet auf Ferdinands Test am iPhone |
| `erledigt/` | Von Ferdinand getestet (oder ohne Test abgeschlossen, siehe unten) |
| `spaeter/` | Bewusst zurückgestellt, nicht dran |

Weg: `offen → in-arbeit → zu-testen → erledigt`; `spaeter` ↔ `offen` jederzeit.
Verschoben wird immer mit `git mv` (Geschichte bleibt erhalten). Aufgaben werden nie gelöscht.

## Dateiname und Reihenfolge

`JJJJ-MM-TT-NN-kurztitel.md`, z. B. `2026-12-10-01-navigation-fahrtrichtung.md` (`NN` = laufende Nummer am Tag). Nach Name sortiert ergibt sich die Eingangsreihenfolge, und die gilt.

Sagt Ferdinand, etwas ist dringender: Datei mit `git mv` um `0-` vorn ergänzen (`0-2026-12-10-03-….md`). Damit steht sie vor allen anderen. Mehrere dringende sortieren untereinander wieder nach Datum.

## Aufbau einer Aufgabe

Siehe `vorlage.md`. Oben stehen die Kopfzeilen (`Stand:`, `Thread:`, `Version:`), die `STAND.md` liest. Danach folgt der Auftrag, unten das Protokoll.
`Stand:` ist **ein** Satz zum aktuellen Zustand und wird bei jeder Änderung überschrieben, z. B. „Wartet auf Auswahl Entwurf A/B“ oder „Gebaut, live geprüft“.

## Ablauf

**Koordinator (Projektchat)**
1. Auf „Schau in die Aufgaben“, zu Beginn seiner Sitzung und **nach jeder Fertigmeldung eines Threads** `offen/` lesen (Reihenfolge nach Name). Steht nichts an, wartet er auf den nächsten Anstoß.
2. Nur der Koordinator vergibt Aufgaben, damit keine doppelt bearbeitet wird. Er startet einen Thread (oder gibt sie einem passenden laufenden) und nennt ihm die Datei.
3. Zurückgegebene Aufgaben (Test nicht ok) gehen bevorzugt an den Thread, der sie gebaut hat (`Thread:`).
4. Neue Aufträge, die im Projektchat entstehen, bekommen ebenfalls eine Datei in `offen/` (bzw. gleich `in-arbeit/`). Sonst fehlt die Arbeit im Stand.
5. Testet Ferdinand im Projektchat, trägt der Koordinator (oder der Thread) das Ergebnis wie der Sprachchat ein (siehe unten).

**Thread (baut)**
1. Erster Commit: Datei `offen/ → in-arbeit/`, `Thread:` (Link) und `Übernommen:` eintragen.
2. Während der Arbeit `Stand:` aktuell halten und Wichtiges ins Protokoll (Rückfragen, Entscheidungen Ferdinands mit Datum).
3. Fertig gebaut und live geprüft: im **selben Commit wie der Code** `Version:`, `Fertig gebaut:` (Datum · App-Version · Commit) und eine Zeile, was umgesetzt wurde bzw. bewusst nicht. Datei `in-arbeit/ → zu-testen/`.
4. Gibt es am iPhone nichts zu prüfen (Dokumente, Analysen, Regeln, Werkzeuge): direkt nach `erledigt/` mit Vermerk „ohne iPhone-Test“.
5. Teile, die nicht umgesetzt oder verschoben werden: im Protokoll vermerken und Ferdinand fragen, ob daraus eine neue Datei in `offen/` oder `spaeter/` wird.

**Sprachchat (Ferdinand testet)**
- Neue Aufgabe: Datei nach `vorlage.md` in `offen/`, Zurückgestelltes direkt in `spaeter/`.
- Test ok: Datei `zu-testen/ → erledigt/`, Protokoll `Getestet ok: Datum`.
- Test nicht ok: dieselbe Datei `zu-testen/ → offen/` (Name bleibt, steht damit weit vorn), `Stand:` „Test nicht ok: …“ und im Protokoll `Test nicht ok: Datum – was nicht passt`. Thread und ursprünglicher Auftrag stehen bereits in der Datei.
- Überblick: `STAND.md` lesen, Details in der jeweiligen Aufgabendatei.

## Parallele Arbeit

- Jeder Thread ändert nur seine eigene Aufgabendatei. `STAND.md` schreibt nur die Action. Dadurch entstehen keine Konflikte zwischen Threads.
- Vor dem Push wie immer mit dem Serverstand mergen. Konflikt in `STAND.md`: egal welche Seite, `node tools/stand.mjs` erzeugt sie neu.
- Commits, die nur `aufgaben/` ändern, starten keine Klicktests.
