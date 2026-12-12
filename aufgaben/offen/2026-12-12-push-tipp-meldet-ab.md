# Tipp auf Push-Mitteilung: App öffnet abgemeldet statt im Chat

Eingang: 2026-12-12 · Quelle: Sprachchat · Thread: –

## Auftrag

Ferdinand bekommt eine Push-Mitteilung, tippt darauf, die App öffnet sich – aber er ist abgemeldet.

- Gewünscht: Tipp auf die Mitteilung öffnet direkt den passenden Chat, angemeldet wie vorher.
- Ursache finden und beheben, Fehler in `docs/FALLEN.md` bzw. Fehlerprotokoll eintragen, Test ergänzen.

Erste Spur (nur Verdacht, ungeprüft): Die Mitteilung öffnet per `navigate` die Adresse `ABSENDER + "?chat=…"` (`functions/lib/push-logik.js`, fest `https://ferdinand-cloud.github.io/Reiseplanung/`). Weicht das von der Adresse ab, unter der Ferdinands Home-Bildschirm-App installiert ist (andere Domain, z. B. yovamo.com, oder andere Schreibweise des Pfads), öffnet iOS die Seite womöglich außerhalb der App bzw. mit eigenem Speicher → wirkt abgemeldet. Ebenso prüfen: Anmeldung beim Kaltstart über `?chat=` (wartet die App auf Firebase-Auth, bevor sie „abgemeldet“ zeigt?). Ggf. Ferdinand fragen, ob die App vorher im Hintergrund lief oder ganz geschlossen war.

Antwort Ferdinand 2026-12-12: Die App lief vorher im Hintergrund (nicht ganz geschlossen). Hinweis: Für diesen Fall gibt es in sw.js die Tipp-Erkennung über getNotifications()/__pushoffen (iOS holt die laufende App nur nach vorn) – dort ansetzen.
