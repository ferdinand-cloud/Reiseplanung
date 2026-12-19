# Teil 3 – Sicherheit

Zurück zum [Gesamtbericht](0-gesamtbericht.md).

Maßstab: Firebase Security Checklist, Firebase „Avoid insecure rules“, OWASP (Cross-Site-Scripting), GitHub-Empfehlungen für Actions.
**Ergebnis vorab:** Ich habe kein offenes Loch gefunden, über das Fremde an private Reisen, Chats oder Fotos kommen. Die Regeln sind standardmäßig zu, gut kommentiert und mit Emulator-Tests abgesichert. Die Funde unten sind zusätzliche Schutzschichten und Missbrauchs-Bremsen.

Wichtig zum Verständnis: In dieser App kann sich **jeder** ein Konto anlegen. „Für alle Angemeldeten lesbar“ heißt daher praktisch „für jeden lesbar, der sich ein Konto macht“ – auch per Skript, ohne die App.

---

### S1 – App Check ist noch nicht erzwungen · P1 · Aufwand klein
- **Fundstelle:** `docs/APP-CHECK.md` (Web schickt seit v1039 Tokens, iPhone noch ohne, Erzwingen wartet auf dich: `aufgaben/wartet-auf-dich/2026-12-13-app-check.md`). In `functions/index.js` haben die aufrufbaren Funktionen (`mailBestaetigen` `:263`, `mailPasswort` `:278`, `kontoLoeschen` `:579`) kein `enforceAppCheck`.
- **Was das heißt:** Solange App Check nicht erzwungen ist, kann jeder mit dem (öffentlichen) Firebase-Schlüssel direkt mit Datenbank, Speicher und Funktionen sprechen – im Rahmen der Regeln, aber in beliebiger Menge. Konkret: `mailPasswort` braucht keine Anmeldung. Es gibt eine Grenze je Adresse und je Tag (gut), aber ein Fremder kann mit vielen Adressen die **Tagesgrenze ausschöpfen**. Dann bekommen echte Nutzer an diesem Tag keine Passwort-Mail.
- **Regelquelle:** Firebase Security Checklist „Enable App Check“, „Abusive traffic“.
- **Nutzen:** Nur die echte App kann Daten abfragen und Mails auslösen. Schutz vor Kostenfallen durch Skripte.
- **Vorschlag:** Deinen offenen Schritt aus `docs/APP-CHECK.md` erledigen (Metriken ansehen, dann Erzwingen freigeben), danach `enforceAppCheck: true` für die Mail-Funktionen (iPhone-App vorher mit App Attest bzw. Debug-Anbieter ausstatten).

### S2 – Keine Content-Security-Policy als zweite Schutzschicht · P2 · Aufwand mittel
- **Fundstelle:** `src/huelle.html` hat keine `Content-Security-Policy`. Das Programm setzt an **442 Stellen** HTML als Text ein (`innerHTML`).
- **Was das heißt:** Die Stichproben zeigen, dass Nutzertexte vorher mit `esc()` (`src/teile/03-kategorien-zustand.js:35`) maskiert werden. Bei so vielen Stellen reicht aber eine vergessene, damit ein Name wie `<img onerror=…>` im Browser eines anderen Programmcode ausführt (Cross-Site-Scripting, XSS). Eine CSP würde solchen eingeschleusten Code blockieren, selbst wenn eine Stelle vergessen wurde. Zusätzlich: `esc()` maskiert das einfache Anführungszeichen `'` nicht. Aktuell habe ich keine Stelle gefunden, an der das ausnutzbar ist (Attribute stehen in doppelten Anführungszeichen), es ist aber eine Falle für künftigen Code.
- **Regelquelle:** OWASP „DOM based XSS Prevention“ (Text statt HTML einsetzen, alle fünf Zeichen `& < > " '` maskieren), MDN „Content Security Policy“.
- **Nutzen:** Ein vergessenes `esc()` wird nicht mehr zur Sicherheitslücke.
- **Vorschlag:** (1) `esc()` um `'` ergänzen (kleine Änderung, Test). (2) CSP zuerst nur als „Bericht“ testen. GitHub Pages erlaubt nur das `<meta>`-Tag, Strato später auch echte Kopfzeilen. Inline-Stile und das eingebettete Skript müssen dafür erlaubt bzw. mit Prüfsumme versehen werden. (3) Bei neuem Code für Nutzertexte `textContent` bevorzugen.

### S3 – Testzugang mit `eval` ist im Live-Code · P3 · Aufwand klein
- **Fundstelle:** `src/teile/19-start-rueckblick.js:614`: Mit `?rptest` in der Adresse gibt es `window.__rp(code)`, das beliebigen Code ausführt.
- **Was das heißt:** Das kann nur im eigenen Browserfenster benutzt werden, also kein Fernzugriff. Das Risiko ist gering. Es ist aber unnötige Angriffsfläche („öffne diesen Link und tippe das in die Konsole“). Außerdem schaltet `?rptest` im Live-Code Effekte ab.
- **Regelquelle:** OWASP „Avoid eval“; allgemeines Prinzip „Testhilfen nicht ausliefern“.
- **Vorschlag:** Mit W1 (eigener Live-Bau) den Testzugang nur im Testbau einschalten.

### S4 – Schlüssel in `config/` für jeden Angemeldeten lesbar · P2 · Aufwand klein–mittel
- **Fundstelle:** `regeln/firestore.rules:505–507` `config/{docId}` lesbar für alle Angemeldeten; dort liegen u. a. `config/transit` (Transitland) und `config/esri` (Satellit). Schon in der Analyse vom 03.11. genannt.
- **Was das heißt:** Wer sich ein Konto macht, kann diese Schlüssel auslesen und für eigene Zwecke nutzen (auf deine Rechnung bzw. dein Kontingent).
- **Regelquelle:** Firebase Security Checklist „Use separate, restricted API keys“.
- **Vorschlag:** Beim Anbieter jeden Schlüssel auf die eigene Domain beschränken (falls möglich, das ist eine Einstellung in deren Konsole), sonst Anfragen über eine Function leiten.

### S5 – Alle Profile sind auflistbar · P2 · Aufwand klein
- **Fundstelle:** `regeln/firestore.rules:153–154`: `profiles` erlaubt `list` für alle Angemeldeten, ohne Begrenzung.
- **Was das heißt:** Ein Skript kann mit einem Testkonto die komplette Nutzerliste (Namen, Profilbild-Verweise, Einstellungen wie `hide`/`pv`) abrufen. Die App selbst sucht nur mit `limit(8)`.
- **Regelquelle:** Firebase „Securely query data“: Regeln können `request.query.limit` prüfen.
- **Vorschlag:** In der Regel `request.query.limit <= 20` verlangen (mit Emulator-Test). Veröffentlichen nur per Action mit deiner Freigabe.

### S6 – Mail-Schlüssel in Firestore statt Secret Manager · P3 · Aufwand klein
- **Fundstelle:** `functions/index.js` liest den Brevo-Schlüssel aus `srv/brevo` (Firestore, für Apps gesperrt: `firestore.rules:755`).
- **Was das heißt:** Durch die Regeln geschützt, nur der Server liest ihn. Firebase empfiehlt aber Secret Manager (Zugriff protokolliert, getrennt von Daten, keine Kopie in Datenbank-Sicherungen).
- **Regelquelle:** Firebase Security Checklist „Use Secret Manager for credentials“.

### S7 – Drei GitHub Actions ohne eingeschränkte Rechte · P3 · Aufwand klein
- **Fundstelle:** `.github/workflows/android-apk.yml`, `bauen.yml`, `klicktests.yml` haben keinen `permissions:`-Block.
- **Was das heißt:** Sie laufen mit den Standardrechten des Repos. Wird ein Werkzeug in diesen Abläufen kompromittiert, kann es mehr als nötig.
- **Regelquelle:** GitHub „Automatic token authentication – Modifying the permissions“ (geringstes Recht).
- **Vorschlag:** `permissions: contents: read` ergänzen (und nur dort mehr, wo nötig).

## Gut gelöst
- Firestore-Regeln standardmäßig verboten, 19 Emulator-Testdateien (`regeln/tests/`), Veröffentlichen nur per Action mit Freigabe.
- Storage-Regeln prüfen Dateityp, Größe (Bilder < 2 MB, PDF < 10 MB, Sprache < 6 MB), Dateinamen und Rechte; Auflisten ist verboten.
- Chats: Zweier-Chats nur unter Freunden oder mit Erlaubnis, Blockieren wird geprüft, Gruppen nur mit Freunden.
- Einladungen nur mit bestätigter E-Mail (Regeln 24).
- Konto löschen auf dem Server mit frischer Anmeldung.
- Passwort-Mail verrät nicht, ob eine Adresse existiert.
- Keine Geheimnisse im Repo gefunden; `npm audit` 0 Lücken (Hauptpaket, functions, regeln, tests).
- Service Worker prüft Chat-Kennungen und Push-Ziele (nur innerhalb der App).
