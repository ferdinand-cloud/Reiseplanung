# Aufgaben

Das einzige Aufgabensystem des Projekts (seit 10.12.2026; das frühere Aufgaben-Board ist nur noch Archiv).
Der Zweck ist **Sichtbarkeit für Ferdinand**: Was wartet auf seine Entscheidung, was auf seinen Test, was läuft, was kommt.
Aufträge kommen weiter hauptsächlich direkt im Projektchat. Größere Aufträge aus dem Sprachchat liegen in `offen/`.

**Überblick:** `STAND.md` wird nach jedem Push automatisch aus den Ordnern erzeugt (Action „Aufgaben-Stand“, Skript `tools/stand.mjs`; „Wo die App steht“ steht unten). Nie von Hand bearbeiten. Den kurzen Absatz „Wo die App steht“ (`ueberblick.md`, höchstens ~10 Zeilen) pflegt der Koordinator. Das Schreiben und Committen übernimmt in seinem Auftrag ein Thread. Sein Änderungsdatum steht oben in `STAND.md`. Aktualisiert wird er nur zu festen Anlässen:
- eine neue große Baustelle beginnt oder ist abgeschlossen,
- eine neue feste Arbeitsregel kommt dazu,
- Freigaben von Ferdinand sind offen oder erledigt (z. B. Regeln veröffentlichen, App Check erzwingen).

## Ordner = Status

| Ordner | Bedeutung |
| --- | --- |
| `wartet-auf-dich/` | Ferdinand muss etwas entscheiden oder auswählen |
| `zu-testen/` | Fertig gebaut und live, wartet auf Ferdinands Test am iPhone |
| `in-arbeit/` | Ein Thread arbeitet daran |
| `offen/` | Aus dem Sprachchat abgelegt, noch nicht vergeben. Reihenfolge = Dateiname, `0-` vorn = vorgezogen |
| `spaeter/` | Bewusst zurückgestellt |
| `erledigt/` | Getestet oder ohne iPhone-Bezug abgeschlossen |

Verschoben wird immer mit `git mv`. Aufgaben werden nie gelöscht.

## Datei

Name: `JJJJ-MM-TT-kurztitel.md`. Inhalt nach `vorlage.md`: Titel, eine Zeile Eingang/Thread und **nur die Zeile, die zum Ordner gehört**. Kein Protokoll. Die Geschichte steht im Thread und in Git.

## Pflichten

**Koordinator**
- Nennt jedem neuen Thread im Auftrag dessen Titel und Link.
- Schaut auf „Schau in die Aufgaben“ in `offen/` und vergibt (nur er vergibt). Größere Sprachchat-Aufträge gibt er dem Thread als Datei mit.
- Aufgaben, die über den Sprachchat aus `wartet-auf-dich/` oder `zu-testen/` zurück nach `in-arbeit/` bzw. `offen/` kamen, gibt er an denselben Thread.

**Thread** (zwei Handgriffe)
1. **Beim Start:** Datei in `in-arbeit/` anlegen (oder die mitgegebene aus `offen/` dorthin schieben), mit Titel und Zeile `Eingang: … · Thread: …`.
2. **Am Ende** im selben Commit wie der Code, je nach Lage:
   - fertig, am iPhone zu prüfen → `zu-testen/`, Zeile `Prüfen: was genau · v1234`
   - braucht Ferdinands Wahl → `wartet-auf-dich/`, Zeile `Entscheiden: was · Vorschläge in …` (im Thread fragt er wie bisher per Entscheidungskarte)
   - nichts am iPhone zu prüfen (Dokumente, Regeln, Werkzeuge) → `erledigt/`

   Antwortet Ferdinand im Thread, schiebt der Thread die Datei zurück nach `in-arbeit/` (die Entscheiden-Zeile darf stehen bleiben).

**Sprachchat**
- Größere Aufträge: Datei nach `vorlage.md` in `offen/`, Zurückgestelltes in `spaeter/`.
- Test ok: `zu-testen/ → erledigt/`, Zeile `Getestet ok: Datum`.
- Test nicht ok: `zu-testen/ → offen/` mit Zeile `Nicht ok: Datum – was nicht passt`. Der Thread steht schon in der Datei.
- Entscheidung: Zeile `Entschieden: Datum – Wahl` eintragen, `wartet-auf-dich/ → in-arbeit/`.
- Danach soll Ferdinand im Projektchat „Schau in die Aufgaben“ sagen. Eine Datei allein weckt niemanden.

## Parallele Arbeit

- Jeder Thread ändert nur seine eigene Datei. `STAND.md` schreibt nur die Action. Dadurch gibt es keine Konflikte zwischen Threads.
- Konflikt in `STAND.md` beim Mergen: egal welche Seite nehmen, die Action erzeugt sie neu (lokal: `node tools/stand.mjs`).
- Commits, die nur `aufgaben/` ändern, starten keine Klicktests.
