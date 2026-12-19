# Teil 2 – Daten und Kosten (Firestore, Functions)

Zurück zum [Gesamtbericht](0-gesamtbericht.md).

**Wie Firestore abrechnet (vereinfacht, laut Firebase-Preisseite):** Jedes gelesene Dokument kostet einen Lesevorgang, jedes geschriebene einen Schreibvorgang. Bei Dauer-Abfragen (Live-Aktualisierung) zählt jedes neue oder geänderte Dokument als ein Lesevorgang. War eine Live-Abfrage länger als 30 Minuten getrennt (z. B. App im Hintergrund), wird sie beim Zurückkommen **wie eine ganz neue Abfrage** berechnet. Kostenlos sind je Tag 50.000 Lese-, 20.000 Schreib- und 20.000 Löschvorgänge.

---

### D1 – Eine Reise ist ein einziges Dokument, ohne Größenschutz · P1 (Warnung) / P3 (Umbau)
- **Fundstelle:** `trips/{id}.json` enthält die ganze Reise als Text (`docs/DATENMODELL.md`, Abschnitt Reisen), private Teile in `trips/{id}/priv/data`. Geschrieben in `src/teile/04-konto-freunde.js:415 ff.` (`acctPush`, je Reise eine Transaktion) und in der iPhone-App über `ReiseSpeicher.swift`. Eine Prüfung der Größe vor dem Schreiben gibt es nicht.
- **Was das heißt:** Firestore erlaubt höchstens **1 MiB je Dokument**. Wird eine Reise mit vielen Orten, Notizen, Tagebuch und Platzhaltern größer, schlägt das Speichern fehl – ohne vorherige Warnung. Außerdem lädt bei jeder kleinen Änderung jedes Mitglied die ganze Reise neu (bei Mitreisenden, die gleichzeitig planen, auch mehrfach pro Minute), und jede Speicherung ist Lesen + Schreiben (Transaktion).
- **Regelquelle:** Firebase „Quotas and limits“ (1 MiB je Dokument); Firebase Best Practices (Dokumente klein halten, häufig geänderte Teile trennen).
- **Nutzen:** Kein plötzliches „Speichern geht nicht“ bei der Lieblingsreise; weniger Datenvolumen für Mitreisende.
- **Vorschlag:** Kurzfristig: Größe vor dem Schreiben messen, ab ca. 700 KB Hinweis und Protokolleintrag, ab ca. 950 KB nicht mehr schreiben, sondern klar melden (Web und iPhone). Optional ein nur lesendes Skript, das die größten Reisen zählt (ohne Inhalte). Langfristig: Tage oder Tagebuch als eigene Dokumente.

### D2 – Jede Reise-Speicherung startet drei Server-Funktionen; eine schreibt immer in dasselbe Dokument · P1 · Aufwand klein
- **Fundstelle:** `functions/index.js:411` `reisePush` und `:533` `pubVergleich` hören beide auf **jede** Änderung von `trips/{tid}`, `:553` `pubSchreiben` auf jede Änderung von `priv/data`. `pubVergleich` liest bei jeder Speicherung `priv/data` und schreibt dann immer in **ein einziges** Dokument `srv/pubvergleich` (Zähler).
- **Was das heißt:** Pro Speichern (die App speichert nach 0,5 s Pause) laufen bis zu drei Funktionen an. `pubVergleich` war die „Phase 1“-Prüfung, ob Server und App gleich filtern. Seit Phase 2 (13.12.2026) rechnet der Server selbst. Bei vielen gleichzeitigen Nutzern stauen sich die Schreibvorgänge auf `srv/pubvergleich`: Firestore empfiehlt höchstens etwa **1 dauerhaften Schreibvorgang pro Sekunde je Dokument**. Mit `maxInstances: 2` und `retry: false` gehen Ereignisse bei Stau eher verloren.
- **Regelquelle:** Firebase Best Practices („hotspots“, Schreibrate je Dokument); Firebase Security Checklist („Batch non-real-time work“).
- **Nutzen:** Weniger Funktionsaufrufe, Lese- und Schreibvorgänge je Speicherung; kein Engpass bei Wachstum.
- **Vorschlag:** Entscheiden, ob `pubVergleich` noch gebraucht wird. Wenn ja: nur Stichproben (z. B. jede 20. Änderung) oder Zähler auf mehrere Dokumente verteilen. Deploy wie immer nur über die Action mit Freigabe.

### D3 – Kommentare einer Reise ohne Obergrenze · P2 · Aufwand klein
- **Fundstelle:** `src/teile/06-kommentare-entdecken.js:19` und `:21`: `comments` bzw. `pcomments` `.orderBy("at").onSnapshot(...)` ohne `limit`.
- **Was das heißt:** Beim Öffnen einer Reise werden **alle** Kommentare der Reise gelesen, bei einer lebhaften Reise mit Beobachtern schnell Hunderte – und nach mehr als 30 Minuten Hintergrund erneut. Die Liste „Letzte Aktivitäten“ (`09h-aktivitaeten.js:39`) macht es schon richtig mit `limit(20)`.
- **Regelquelle:** Firebase Pricing (jedes Ergebnis = 1 Lesevorgang); Firebase Best Practices (Abfragen begrenzen).
- **Nutzen:** Weniger Lesekosten, schnelleres Öffnen.
- **Vorschlag:** Nur Kommentare der sichtbaren Orte oder die neuesten N laden, Älteres auf Anfrage.

### D4 – Für Mitteilungen eine eigene Dauer-Abfrage je Reise · P2 · Aufwand mittel
- **Fundstelle:** Web `src/teile/06-kommentare-entdecken.js:209–210` (je Reise `comments` und `pcomments` mit `where("at", ">", since)`), iPhone `apple/Yovamo/Profil/Mitteilungen.swift:151–155` (gleich). Dazu iPhone `:74`/`:84` `planIn`/`planTips` ohne `limit`.
- **Was das heißt:** Wer 30 Reisen hat (auch beobachtete), hält 60 Dauer-Abfragen offen. Jede wird nach 30 Minuten Hintergrund neu berechnet. Die Kosten wachsen mit der Zahl der Reisen, nicht mit den tatsächlichen Mitteilungen.
- **Regelquelle:** Firebase „Understand real-time queries at scale“ (Zahl und Umfang der Listener begrenzen).
- **Nutzen:** Weniger Lesekosten und Verbindungen, besonders am iPhone (Akku).
- **Vorschlag:** Die Functions verschicken die Push-Mitteilungen ohnehin schon (`antwortPush`). Sie könnten zusätzlich einen Eintrag in ein persönliches Postfach (`mitteilungen/{uid}/items`) schreiben. Dann braucht jede App nur **eine** begrenzte Abfrage. Datenmodell und Regeln müssten dafür erweitert werden.

### D5 – Online-Status schreibt jede Minute · P2 · Aufwand mittel
- **Fundstelle:** `src/teile/08d-online.js:21` (`presWrite` alle 60 s, solange die App sichtbar ist), `:16` schreibt `pres/{uid}`.
- **Was das heißt:** Eine Stunde App-Nutzung = 60 Schreibvorgänge. Rechenbeispiel: 1.000 aktive Personen × 1 Stunde am Tag = 60.000 Schreibvorgänge täglich, das Dreifache der kostenlosen Menge, nur für den grünen Punkt.
- **Regelquelle:** Firebase „Build presence in Cloud Firestore“: Firebase empfiehlt dafür die Realtime Database mit `onDisconnect` (abgerechnet nach Datenmenge statt je Vorgang), gespiegelt nach Firestore per Function.
- **Nutzen:** Kosten wachsen nicht mehr mit der Nutzungsdauer.
- **Vorschlag:** Kurzfristig Takt auf 2–3 Minuten und nur schreiben, wenn ein Zweier-Chat offen ist oder jemand den Status sehen darf. Langfristig der Firebase-Weg (Realtime Database).

### D6 – Reisefotos noch als Text (Base64) in Firestore · P2 · Aufwand mittel (geplant)
- **Fundstelle:** `trips/{id}/photos` (`src/teile/16-tagesplan-planer-fotos.js:1170` `phCol`), Inhalt als Base64-Text. Chat-Bilder, Stories und Profilbilder sind schon in Storage (13.12.2026).
- **Was das heißt:** Base64 ist rund ein Drittel größer als die Bilddatei, jedes Foto-Dokument nähert sich der 1-MiB-Grenze, und Lesevorgänge übertragen große Datenmengen.
- **Regelquelle:** Firebase empfiehlt Storage für Dateien; `docs/SPEICHERKONZEPT.md` Schritt 4 (drei Größen per Function) sieht das schon vor.
- **Vorschlag:** Wie geplant umsetzen. Kein neuer Entscheid nötig, nur Reihenfolge.

### D7 – Kleinere Punkte
- `src/teile/06-kommentare-entdecken.js:396–397`: Beim Zurückziehen von Empfehlungen wird jedes Dokument einzeln gelöscht statt gebündelt (`batch`). Kosten gleich, aber langsamer und ohne „alles oder nichts“. P3, klein.
- `follows` wird zweimal live abgefragt (an mich/von mir, `04-konto-freunde.js:842–843`). Das ist richtig so, nur als Hinweis für die Kostenrechnung bei vielen Freunden.

## Gut gelöst
- Gerätespeicher von Firestore ist an (`enablePersistence`, iPhone `PersistentCacheSettings` 512 MB): Wiederholtes Öffnen kostet weniger.
- Chat lädt nur die letzten Nachrichten (`limitToLast`, Web und iPhone) und Älteres seitenweise.
- Entdecken (80 je Zelle / 100 / 150), Stories (120), Markierungen (300), Aktivitäten (20) sind begrenzt.
- Namenssuche mit `limit(8)`.
- Notbremse über das Budget, `maxInstances`, keine Wiederholungen bei Fehlern, Mail-Tagesgrenze.
