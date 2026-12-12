# Tipp auf Push-Mitteilung: App öffnet abgemeldet statt im Chat

Eingang: 2026-12-12 · Quelle: Sprachchat · Thread: Push-Tipp öffnet Chat angemeldet (https://claude.ai/code/project/chan_01GME3cZcV3f7wrHLAnvkHqF?thread=cmsg_01GME3cZcV3f7wrHLAnvkHqFMkG7Fm8M6Z2Gi1q51sfNQM)

## Auftrag

Ferdinand bekommt eine Push-Mitteilung, tippt darauf, die App öffnet sich – aber er ist abgemeldet.

- Gewünscht: Tipp auf die Mitteilung öffnet direkt den passenden Chat, angemeldet wie vorher.
- Ursache finden und beheben, Fehler in `docs/FALLEN.md` bzw. Fehlerprotokoll eintragen, Test ergänzen.

Erste Spur (nur Verdacht, ungeprüft): Die Mitteilung öffnet per `navigate` die Adresse `ABSENDER + "?chat=…"` (`functions/lib/push-logik.js`, fest `https://ferdinand-cloud.github.io/Reiseplanung/`). Weicht das von der Adresse ab, unter der Ferdinands Home-Bildschirm-App installiert ist (andere Domain, z. B. yovamo.com, oder andere Schreibweise des Pfads), öffnet iOS die Seite womöglich außerhalb der App bzw. mit eigenem Speicher → wirkt abgemeldet. Ebenso prüfen: Anmeldung beim Kaltstart über `?chat=` (wartet die App auf Firebase-Auth, bevor sie „abgemeldet“ zeigt?). Ggf. Ferdinand fragen, ob die App vorher im Hintergrund lief oder ganz geschlossen war.

Antwort Ferdinand 2026-12-12: Die App lief vorher im Hintergrund (nicht ganz geschlossen). Hinweis: Für diesen Fall gibt es in sw.js die Tipp-Erkennung über getNotifications()/__pushoffen (iOS holt die laufende App nur nach vorn) – dort ansetzen.


Runde 2 (12.12. 12:22, v1116 nicht ok): angemeldet, aber Profil/Chat/Freunde leer → Datenbank (Firestore) nach dem Hintergrund tot. Fix v1118.

Runde 3 (12:36, v1118 wieder leer; Symbol-Tipp ok): Mitteilung startet zweite Seite, Firestore-Tab-Abgleich ließ alte, eingefrorene Seite führend → v1119 ohne Tab-Abgleich.

Prüfen: App länger im Hintergrund lassen, Push antippen → Chat mit Nachrichten, Profil mit Namen (ggf. nach kurzem Neuladen). Falls nicht: Einstellungen › Daten › Fehlerprotokoll öffnen und Screenshot schicken · v1122

Runde 4 (16:58, v1121): Abfrage hing ~27 s, nach Neuladen ok → Safari-26.4+-Fehler (firebase-js-sdk 9789) → v1122 Long-Polling in Safari.
