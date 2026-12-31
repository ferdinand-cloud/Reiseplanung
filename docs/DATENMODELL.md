# Datenmodell (Vertrag zwischen Web-App und iPhone-App)

Stand: 16.12.2026 · Firestore-Regeln Stand 24 (veröffentlicht 16.12. ~21:55) · Storage-Regeln Stand 4 · App v1140

Diese Datei beschreibt, **was wo in Firebase liegt, wer es lesen und schreiben darf und in welcher Form**.
Beide Apps (Web-Prototyp und native SwiftUI-App) halten sich daran. Maßgeblich für die Rechte sind die
Regeln in `regeln/` – diese Datei erklärt sie. Wer ein Feld, eine Sammlung oder ein Format ändert,
passt diese Datei **im selben Commit** an (zusammen mit Regeln und Regeltests).

## Grundsätze

- **Konto-ID (uid)** = Firebase-Auth-ID. Zeitpunkte sind, wo nicht anders genannt, **Millisekunden seit 1970** (`Date.now()`), keine Firestore-Timestamps. Ausnahmen: `stories.exp`, `fl.at/ex`, `flcfg.bis/pause` (Timestamp).
- **Freunde** = gegenseitiges Folgen (`follows/{a}_{b}` und `follows/{b}_{a}`, beide `st` fehlt oder `'ok'`).
- **Blockiert** = `blocks/{ich}_{person}` existiert. Blockierte sehen kein Profil, keinen Chat, keine Anfrage.
- **Privat ist privat:** Was Beobachter nicht sehen dürfen, steht nie im Reise-Dokument selbst, sondern nur in `trips/{id}/priv/data` (siehe Reise). Die Web-App trennt selbst (`pubOf` in `src/teile/04-konto-freunde.js`). **Seit 13.12.2026 kann das der Server** (Function `pubSchreiben`, Schritt 4 Phase 2): Eine App, die nur `priv/data` schreibt (iPhone-App), muss den Filter nicht nachbauen – siehe „Reise schreiben ohne eigenen Filter“.
- **Bilder** liegen in Cloud Storage (Reisefotos seit 09.12.2026; Chat-Fotos, Sprachnachrichten, Stories, Profilbilder, Empfehlungen seit 13.12.2026, alte Base64-Daten bleiben bis zum Aufräumen lesbar). Ein Bild-Feld mit Text `st:<pfad>` statt `data:…` zeigt auf die Datei `<pfad>` in Storage. Nie `getDownloadURL` verwenden (das wäre ein dauerhaft öffentlicher Link), sondern laden über die Regeln (`getBlob` im Web, `getData`/`Reference.data` in Swift).
- **App Check** (ab 10.12.2026 im Aufbau): Jede App weist sich bei Firestore, Storage und eigenen Functions-Aufrufen aus – Web mit reCAPTCHA Enterprise (Kopfzeile `X-Firebase-AppCheck` auch bei REST/fetch), iPhone-App mit App Attest. Nach dem Erzwingen lehnt Firebase Anfragen ohne gültiges Token ab.
- **Konto löschen** (seit 13.12.2026 auf dem Server): Callable-Function `kontoLoeschen` (`functions/lib/konto-loeschen.js`), Aufruf `{bestaetigt: true}` nur mit frischer Anmeldung (≤ 5 min, App fragt vorher das Passwort ab). Ergebnis wie `acctWipe` der Web-App: Reisen übergeben/verlassen/als gelöscht markiert, Einladungen, `follows`, `friendReqs`, `fl`, `flcfg`, `push`, `abos` (+ `subs` −1), `users/{uid}/plans` samt `planIn`-Kopien, `planIn`/`planTips` weg, `pub.name` = „Gelöschter Nutzer“, `usernames` frei (nur eigener), `profiles` = Platzhalter `{name, nameLower, deleted, at}`, dann Anmeldung gelöscht. Web-App macht es noch selbst im Browser.
- Kennungen mit festem Aufbau (z. B. `{a}_{b}`) prüfen die Regeln. Wer sie anders bildet, bekommt „permission-denied“.

## Reisen

### `trips/{tripId}` – Reise (öffentlicher Teil)

| Feld | Art | Bedeutung |
|---|---|---|
| `json` | Text | **Die ganze Reise als JSON-Text** (Inhalt siehe unten), ohne private Teile (`pubOf`). Leer bei gelöschter Reise. Größe (31.12.2026, D1): Firestore nimmt höchstens 1 MiB je Dokument; beide Apps schreiben ab 950.000 Byte nicht mehr und melden das, die Web-App weist ab 700.000 Byte hin. Gilt auch für `priv/data`. |
| `name` | Text | Reisename (Kopie aus `json`, für Listen) |
| `updatedAt` | Zahl | letzte Änderung (ms) |
| `deleted` | bool | gelöscht (Inhalt geleert) |
| `owner` | uid | Besitzer (legt an, löscht) |
| `members` | uid[] | alle Mitglieder (Mitreisende **und** Beobachter) |
| `viewers` | uid[] | davon Beobachter (nur lesen und kommentieren) |
| `admins` | uid[] | Mitreisende mit Admin-Rechten (Personen verwalten) |
| `invites` | E-Mail[] | offene Einladungen (klein geschrieben); lesen, annehmen und ablehnen nur mit **bestätigter** E-Mail (`token.email_verified`, Regeln 24) – nach dem Bestätigen das Anmelde-Token erneuern |
| `viewInvites` | E-Mail[] | davon Einladungen als Beobachter |
| `memberEmails` | Map uid→E-Mail | Anzeige der Mitglieder |
| `vlink` | Text | Schlüssel des Mitverfolgen-Links (`vlinks/{key}`) |

Rechte: lesen Mitglieder und Eingeladene. Mitreisende ändern alles außer den Personenfeldern; Besitzer und Admins verwalten Personen; Mitreisende laden nur Beobachter ein; jeder darf sich selbst entfernen und eine Einladung annehmen/ablehnen. Löschen nur der Besitzer.

**Inhalt von `json`** (ein Objekt, wichtigste Schlüssel):

| Schlüssel | Inhalt |
|---|---|
| `id`, `name`, `start`, `end` | Kennung, Name, Zeitraum (`JJJJ-MM-TT`) |
| `arr`, `dep`, `flights` | Anreise, Abreise (Uhrzeiten), Flüge |
| `hinv`, `abv` | Verkehrsmittel der Hinreise (vor dem ersten Ziel) und der Abreise (nach dem letzten Ziel): `car`/`train`/`bus`/`plane`/`ferry` wie `orte[i].v`; fehlt = noch nicht gewählt (Planer „Reisefaden“, 20.12.2026). Ein eingetragener Flug am ersten/letzten Tag wird statt dessen gezeigt |
| `hotels`, `stayB` | Unterkünfte; `stayB` = Buchungsdaten (**privat**). Eine Unterkunft kann mehrere Abschnitte haben: mehrere Einträge in `hotels` mit gleichem `src` (je Abschnitt eigene `id`, `from`, `to`), seit „Nacht für Nacht“ 20.12.2026 |
| `stayU` | Nacht (Datum des Abends, `JJJJ-MM-TT`) → 1: Nacht unterwegs, keine Unterkunft nötig (Nachtzug, Nachtfahrt; von Hand im Bereich „Unterkunft in <Ziel>“). Zusätzlich gilt ohne Eintrag jede Nacht als unterwegs, in der ein Flug aus `flights` in der Luft ist (`dd` ≤ Nacht < `ad`). Eine gebuchte Unterkunft geht vor. Wird je Nacht zusammengeführt (20.12.2026) |
| `orte`, `ziel` | Ziele der Reise; `ziel` = Eintrag ist ein Ziel statt einer Reise |
| `places` | Map Ort-ID → Ort `{n, la, lo, c, addr, …, of}` (`of` = Unterort von; `zo` = bei Unterkünften `c:'hotel'` das Ziel aus `orte` (ID), zu dem der Kandidat gehört, Roadtrip 11.12.2026); `k:'photo'` = Fotospot, dazu `rnc` = Ziel-ID aus `orte` bzw. `'*'` (Sammel-Fotospot „Fotos aus …“ beim Fotos zuordnen einer nachgetragenen Reise, ohne Aufnahmeort, Lage = Stadtmitte oder keine, 11.12.2026); `k:'slot'` = Platzhalter im Tagesplan `{n, st, c, alt:[Ort-IDs], pick, vote}` ohne Lage, `vote {m, c, at, end?}` = seine Abstimmung (Nachricht `m` im Reisechat `c`, 11.12.2026; `end` = ohne Übernahme beendet), gewählter Stopp trägt `phx`; Beobachter bekommen Platzhalter nie (`obsHid`) |
| `order` | Map Tag → Ort-ID[] (Tagesplan) |
| `done`, `times`, `notes`, `rating`, `overrated` | je Ort: erledigt, Uhrzeit, Notiz, Bewertung |
| `rateU`, `overU` | Bewertung je Person (uid → Ort-ID → Wert) |
| `journal` | Map Tag → `{text, hl}` (Tagebuch, Highlight) |
| `photos`, `capt` | Map Ort-ID → Foto-ID[]; Bildunterschriften je Foto-ID |
| `cover` | Titelbild `{ph}` (Foto der Reise), `{mo}` (gezeichnetes Motiv, Schlüssel = Datei `bilder/titel/<mo>.svg`: paris, newyork, rom, london, barcelona, lissabon, strand, stadt, berge, roadtrip, insel, winter; seit 20.12.2026), `{st:"st:trips/<id>/titel/<hash>"}` (Foto aus der Mediathek, nur Titelbild, kein Foto der Reise; seit 20.12.2026) oder `{txt:1, col}` (Buchstaben); fehlt = automatisch neuestes Foto, ohne Foto das passende Motiv aus Name und Zielen (`tmoAuto`, wird nicht gespeichert; Ziele der Wunschliste: Buchstaben; seit 21.12.2026). Beobachter speichern ihre eigene Wahl nur auf dem Gerät (`localStorage` `rp-cover-<id>`, Mediathek-Foto dort als `{img:"data:…"}`) |
| `lists`, `groups` | Listen (Gemerkt) und Gruppen von Orten |
| `legMode`, `legAlt`, `legOpt`, `legLine`, `via` | Wege zwischen zwei Orten (Schlüssel enthält beide Ort-IDs) |
| `akt` | letzte Aktivitäten |
| `obsV` | was Beobachter sehen (Reisender stellt ein): `{plan:'done'|'today'|'all', akt:bool, ort:bool, sum:bool, erin:bool}`, fehlend = Standard „Nur Erlebtes“, alles andere an (10.12.2026; `erin` = Abend-Erinnerung an die Reisenden, 16.12.2026). Nicht Erlebtes (kein `done`, kein Foto, keine Bewertung) fehlt bei `plan` ≠ `all` im Reise-Dokument wie ein privater Ort (privSet/pubOf, Mitreisende lesen es in `priv/data`); `today` lässt die Stopps von heute ohne `times` stehen. Gerät merkt sich je beobachteter Reise „zuletzt angesehen“ in `localStorage` `rp-obsseen` |
| `tzo` | Ortszeit der Reisenden in Minuten zur Weltzeit; schreibt das Gerät eines Mitreisenden beim Speichern während der Reise (Tageszusammenfassung abends für Beobachter, 10.12.2026) |
| `opt`, `fin`, `reo`, `arch` | Option, abgeschlossen, wieder geöffnet, archiviert |
| `nach`, `pz` | Nachgetragene Reise (1, Paket B, 09.12.2026) mit ungefährer Zeit `pz {y, y2?, s? fr/so/he/wi, m?[1–12], a?, b?}` (nur Jahr Pflicht); je Ziel `orte[i].pz` |
| `frei`, `freiS` | Freigabe einer nachgetragenen Reise: `'f'` Freunde / `'a'` alle (fehlt = privat); `freiS` = Ort-IDs, die die Freigabe schon gesehen hat |
| `pubP`, `pubA` | Ort veröffentlicht für Freunde / zusätzlich für alle (Ort-ID → 1) |
| `pubItem` | einzeln veröffentlichte Notizen und Fotos (`n:{ortId}`, `ph:{fotoId}` → 1) |
| `pubCm` | freigegebene Kommentare als Kopie je Ort (für Freunde ohne Zugriff auf die Reise) |
| `dg` | Tag → Gruppen-ID → 1 (Gruppe am Tag als Block) |
| `hfree` | Tag → 1: Unterkunft im Tagesplan frei verschoben |
| `hsIn` | Tag → 1: Anreisetag (keine Unterkunft in der Vornacht) startet trotzdem im Hotel; ohne Eintrag Start am Ankunftsflughafen bzw. beim ersten Ziel |
| `doneOrd` | 1 = Reihenfolge „Erledigtes zuerst“ einmalig bereinigt |
| `updatedAt` | letzte Änderung (ms) |
| `privP`, `privN`, `privPh`, `privTo` | **privat** markierte Orte, Notizen, Fotos; Freigaben je Beobachter |
| `tickets`, `flB` | Tickets, Flugbuchungen (**privat**) |

Die Liste ist nicht abschließend (die Web-App ergänzt Schlüssel). Unbekannte Schlüssel **unverändert mitschreiben**, nie weglassen – sonst gehen Daten anderer Geräte verloren. Mehrere Geräte führen Stände per Dreiwege-Abgleich zusammen (`merge3`, Grundlage = zuletzt gelesener Stand). Schlüssel, die je Eintrag zusammengeführt werden (statt als Ganzes): `MAPK` in `src/teile/04-konto-freunde.js`. Seit 31.12.2026 führt die Web-App `places`, `journal`, `dg`, `rateU`, `overU`, `stayB`, `flB` je Eintrag **Feld für Feld** zusammen, `hotels`, `flights`, `lists` je Kennung und `pubP`, `pubA`, `pubCm`, `pubItem`, `overrated`, `obsV` je Schlüssel (vorher gewann der spätere Eintrag ganz). Die iPhone-App (`ReiseSchreiben.swift`) macht es seit 31.12.2026 genauso. Beide führen auch je Ort die Liste `photos` zusammen (neue Fotos beider Personen bleiben, Gelöschtes bleibt weg; Web seit v1283). Ändern zwei denselben Text gleichzeitig, gewinnt weiter der jüngere.

#### Reise schreiben ohne eigenen Filter (iPhone-App, seit 13.12.2026)

Die iPhone-App schreibt **nur `trips/{id}/priv/data`** (`json` = vollständige Reise, `updatedAt`), nie `json` im Reise-Dokument und nie `share/…`. Die Function `pubSchreiben` (Auslöser `priv/data`) liest in einer Transaktion den aktuellen Stand beider Dokumente und, wenn `priv/data.updatedAt` **größer** als `trips/{id}.updatedAt` ist, schreibt sie:
- `trips/{id}`: `json` = `pubOf(voll)`, `updatedAt` = der von `priv/data`, `name`;
- `trips/{id}/share/{beobachter}` = `shareFor(voll, beobachter)` für jeden in `viewers` (höchstens 50), nur bei Änderung.
„Heute“ (Beobachter-Stufe „Erlebtes und heute“) = Kalendertag in Ortszeit `tzo` der Reise, sonst UTC.

Pflichten der schreibenden App:
1. **Transaktion** wie die Web-App: `trips/{id}` und `priv/data` lesen, zusammenführen (Dreiwege, `MAPK`), dann `priv/data` schreiben mit `updatedAt = max(jetzt, trips.updatedAt + 1, priv.updatedAt + 1)`. Sonst (Uhr des Geräts nach) ist der Stand nicht neuer und der Server übernimmt ihn nicht.
2. **Neue Reise:** erst `trips/{id}` anlegen (`owner`, `members`, `memberEmails`, `invites`, `name`, `updatedAt`, `deleted:false`, `json` = nur `{id, name, start, end}` – nie leer, leer heißt „gelöscht“), dann `priv/data` mit größerem `updatedAt` (die Regeln lassen `priv/data` erst zu, wenn die Reise existiert).
3. `tzo` setzen wie die Web-App (während der Reise Minuten östlich von UTC).
4. Löschen wie bisher direkt am Reise-Dokument (`json:""`, `deleted:true`), `priv/data` löschen.

Bis der Server übernommen hat (meist unter 1–2 s), sehen Beobachter den vorigen Stand; Mitreisende lesen `priv/data`, wenn es mindestens so neu ist (`pvCombine` bzw. `ReiseQuelle`). Die Web-App schreibt weiter Reise und `priv/data` gemeinsam mit gleichem `updatedAt` – dann tut der Server nichts. Die Regeln erlauben `json` derzeit noch allen Mitreisenden; sperren erst, wenn auch die Web-App nur noch `priv/data` schreibt (eigene Freigabe).

Größe (Prüfung 10.12.2026): größte Reise 47 KB öffentlich, 51 KB vollständig – weit unter der Grenze von 1 MB je Dokument.

### Unter `trips/{tripId}/…`

| Pfad | Felder | lesen | schreiben |
|---|---|---|---|
| `priv/data` | `json` (vollständige Reise **mit** privaten Teilen), `updatedAt` | Mitreisende | Mitreisende |
| `photos/{fotoId}` | `st: 1` (Bild liegt in Storage) **oder** alt `data` (Base64, nur noch Rückfall), `place`, `trip`, `by`, `at`, `priv` (bool), `shareTo` (uid[]), `tg` (uid[], ≤ 20, markierte Personen, seit Regeln (19) 10.12.2026) | Mitglieder; private nur Mitreisende und `shareTo`; **Markierte** (`tg`) lesen genau dieses Foto (auch das Bild in Storage) | Mitreisende; eine markierte Person darf nur sich selbst aus `tg` entfernen |
| `comments/{id}` | `pid` (Ort; `lk:{fotoId}` = Gefällt mir am Foto, `lc:{kommentarId}` = Herz am Kommentar mit `cby`, `on`), `text`, `by`, `email`, `at`, `mentions`, `replyTo`, `replyToUid`, `share` | Mitglieder | Mitglieder |
| `pcomments/{id}` | wie `comments`, zu privaten Inhalten | Mitreisende | Mitreisende |
| `share/{beobachterUid}` | `json` (für diesen Beobachter freigegebene private Teile), `updatedAt` | nur dieser Beobachter | Mitreisende (Web-App); Server `pubSchreiben`, wenn nur `priv/data` geschrieben wurde |
| `loc/{uid}` | Live-Standort der Person in dieser Reise (nur der letzte Punkt; weg beim Ausschalten in allen Reisen, beim Verlassen und Entfernen, seit 31.12.2026) | Mitglieder | nur die Person; Besitzer darf löschen |
| `kosten/{id}` (seit Regeln (26), 19.12.2026) | **Ausgabe** `art:'a'`: `t` Titel, `b` Betrag in Cent (int), `w` Währung (ISO, z. B. `USD`), `p` wer zahlte (uid oder Gast `g_…`), `s` Anteile `{person: Cent in w}` (Summe = `b`, Cent-Rest siehe unten), `m` Art `g` gleich / `b` Beträge / `p` Prozent / `a` Anteile, `v` Eingaben je Person (nur fixierte: Cent, Prozent ×100 oder Anteile), `d` Datum (ms), `tag` (Reisetag 1…, optional), `pid` (Ort, optional), `cat` (Kategorie, optional), `bel` (Belegfotos: Dateinamen in Storage, ≤ 5), `cr` wer angelegt hat, `at`, `ed`/`edBy` (zuletzt geändert). **Zahlung** `art:'z'`: `p` zahlt an `an`, `b` Cent in `w` (Reisewährung), `d`, `t` (optional), `cr`, `at` | Mitreisende (keine Beobachter) | anlegen Mitreisende (`cr` = eigene uid); ändern/löschen `cr`, Admins, Besitzer; gesperrt solange `_cfg.zu`; Besitzer darf immer löschen (Reise endgültig löschen) |
| `kosten/_cfg` | `kw` Reisewährung (Standard `EUR`), `ku` feste Kurse je Reise `{Währung: Faktor}` (1 Einheit Fremdwährung = Faktor × Reisewährung), `g` Gäste ohne Konto `{g_…: {n Name, u verknüpfte uid}}`, `pp` PayPal.me-Namen `{uid: name}`, `zu` abgeschlossen (bool), `zuBy`, `zuAt` | Mitreisende | Mitreisende; `zu`/`zuBy`/`zuAt` nur Admins und Besitzer; `pp` jeder nur den eigenen Eintrag; solange `zu`: nur noch der eigene `pp` (Admins dürfen `zu` aufheben) |

### Storage: `trips/{tripId}/fotos/{fotoId}`

JPEG, größer 0 und kleiner 2 MB, `contentType image/jpeg`, Foto-ID nur Buchstaben, Ziffern, `_` und `-`.
Lesen wie das Foto-Dokument (Mitreisende; Beobachter nur, wenn das Foto nicht privat oder ihnen freigegeben ist). Schreiben und löschen nur Mitreisende. Auflisten ist verboten. Alles andere im Bucket ist gesperrt.
Reihenfolge beim Hochladen: **erst Datei, dann** Dokument `photos/{fotoId}` mit `st: 1`. Beim Löschen: erst Datei, dann Dokument.

### Storage: `trips/{tripId}/titel/{datei}` (seit Storage-Regeln Stand 6, 20.12.2026)
Titelbild aus der Mediathek (`cover.st`), Name = SHA-256 des Inhalts (32 Zeichen). JPEG < 2 MB, `customMetadata.by` = eigene uid. Lesen alle der Reise (auch Beobachter), hochladen und löschen nur Mitreisende, Überschreiben verboten. Zählt nicht als Foto der Reise.

### Storage: `trips/{tripId}/belege/{datei}` (seit Storage-Regeln Stand 5, 19.12.2026)
Belegfotos der Abrechnung, Name `{kostenId}_{n}`. JPEG < 2 MB, `customMetadata.by` = eigene uid. Lesen, hochladen, löschen nur Mitreisende (keine Beobachter), Überschreiben verboten. Wird die Ausgabe gelöscht, löscht die App die Belege mit.

### Abrechnung rechnen (Web und iPhone gleich)
- **Anteile `s`** werden beim Speichern in der Währung `w` der Ausgabe festgeschrieben: fixierte Personen (`v`) bekommen ihren Wert (Prozent: `round(b × v / 10000)`, Anteile: anteilig), der Rest wird gleich auf die nicht fixierten Teilnehmer verteilt. **Cent-Rest:** in Teilnehmer-Reihenfolge (zuerst Zahler, dann nach Name) je 1 Cent, bis die Summe genau `b` ist.
- **Salden** in Reisewährung `kw`: Kurs = `ku[w]` (bei `w == kw` 1). Je Ausgabe: Zahler `+round(b × Kurs)`, jede Person `−round(s[x] × Kurs)`; Rundungsdifferenz geht an den Zahler. Zahlung: `p` `+b`, `an` `−b`.
- **Wer zahlt wem:** größter Schuldner an größten Gläubiger, bis alles 0 ist (höchstens n−1 Zahlungen). Gäste zählen wie Personen.
- Fehlt ein Kurs für eine Währung, fragt die App beim ersten Eintrag danach und speichert ihn in `ku`.

### Storage: `chats/{chatId}/docs/{docId}` (seit Storage-Regeln Stand 2, 10.12.2026)

Dokumente im Chat: nur PDF (`contentType application/pdf`), größer 0 und kleiner 10 MB, `customMetadata.by` = eigene uid, Doc-ID nur Buchstaben, Ziffern, `_` und `-`.
Lesen und hochladen: Mitglieder des Chats (Zweierchat = beide uids in der Kennung, Gruppe/Reisechat `g…` = `members` im Chat-Dokument). Überschreiben verboten, löschen nur die eigene Datei, auflisten verboten.
Reihenfolge: **erst Datei, dann** Nachricht mit `doc {id, n, sz}` (id = Dateiname im Ordner).

### Storage: restliche Bilder (seit Storage-Regeln Stand 4, 13.12.2026)

Immer: Name nur Buchstaben, Ziffern, `_`, `-`; auflisten verboten; nie `getDownloadURL`. **Erst Datei, dann** Firestore-Eintrag. Beide Apps lesen alt (Base64) und neu.

| Pfad | Inhalt | lesen | schreiben |
|---|---|---|---|
| `chats/{chatId}/img/{fotoId}` | Chat-Foto (JPEG < 2 MB, max. 1600 px), `customMetadata.by` = uid. Album-Nachricht `al[i].st = 1`; ohne `st` alt Dokument `msgs/{fotoId}` = `{from, img}` | Mitglieder des Chats | Mitglied, nicht bei Blockade (Zweierchat), kein Überschreiben; löschen nur eigene |
| `chats/{chatId}/vo/{voId}` | Sprachnachricht, eine Datei (`audio/mp4|aac|x-m4a|mpeg|webm|ogg|wav` ohne `;codecs`, < 6 MB), `by`. Nachricht `vo = {id, st:1, n:0, d, mt, wv}`; ohne `st` alt Teile `{aud}` | wie oben | wie oben |
| `chats/{chatId}/eo/{nachricht}` | **Foto zur Einmalansicht** (seit 25.12.2026, Storage-Regeln 7): JPEG < 2 MB, `by`; Datei-ID = Nachrichten-ID | nur **andere** Mitglieder (nie der Absender) und nur, solange ihre uid noch nicht in `msgs/{id}.ev` steht | hochladen wie Chat-Fotos; löschen der Absender oder wer es geöffnet hat (Gruppe: erst wenn alle anderen Mitglieder es geöffnet haben) |
| `stories/{uid}/{sid}` | Story-Bild (JPEG < 2 MB). Story-Dokument `st = 1` (kein `img/0`). Sichtbarkeit in `customMetadata`: `by`, `lv` (f/a/g), `exp` (ms), `to`, `tg` (Komma-Listen) – Storage-Regeln dürfen nur 2 Dokumente lesen. Ändern sich Markierte, lädt der Besitzer die Datei mit neuen Metadaten neu | Besitzer; bis `exp`: Markierte, `g` = in `to`, `f` = Freunde (beide Richtungen), `a` = Abonnent (`subs/{uid}/by/{ich}`) oder `follows/{uid}_{ich}` angenommen | Besitzer (anlegen, ändern, löschen) |
| `profiles/{uid}/av_{sha}` | Profilbild (JPEG). Feld `profiles/{uid}.photoSt = "st:profiles/{uid}/av_{sha}"` hat Vorrang vor `photo` (alt Base64) | alle Angemeldeten außer von der Person Blockierte | nur die Person |
| `recs/{uid}/{key}_{sha}` | Bild einer Empfehlung, in `recs/{uid}/items/{key}.photos[]` als `st:recs/…` | Freunde (beide Richtungen) | nur die Person |
| `pub/{uid}/{key}_{sha}` | Bild eines öffentlichen Orts (`photos[]` in `pub` **und** `recs` als `st:pub/…`) | alle Angemeldeten | nur die Person |

Umzug der alten Base64-Daten: `tools/fotos-umzug/bilder.mjs` (Action „Firebase Functions“ › `bilder-zaehlen`/`-kopieren`/`-aufraeumen`/`-zurueckholen`, Freigabe produktion; Aufräumen nur nach Extra-Freigabe, nur bei md5-Gleichheit; Probelauf im Emulator `test-bilder.mjs`).

### Mitverfolgen per Link

- Link-Adresse: `…/?folgen=<key>&von=<Name>&n=<Reise>` (seit v1141, Name/Reise seit v1142 nur zur Anzeige auf der Anmeldeseite, nicht geprüft; alte Links `?reise=<key>` gelten weiter, wenn der Wert ein 16-Zeichen-Schlüssel ist). `?reise=<Reise-ID>` ist das Ziel von Reise-Mitteilungen, nie ein Link-Schlüssel.
- `vlinks/{key}` = `{trip, owner, name, at}` – nur Einzelabruf (wer den Schlüssel kennt), anlegen/löschen nur der Besitzer der Reise.
- `vreqs/{tripId}_{uid}` = `{trip, owner, from, key, name, email, tname, at}` – Anfrage, Beobachter zu werden.

## Personen

| Pfad | Felder | Rechte |
|---|---|---|
| `profiles/{uid}` | `name`, `nameLower` (= `name` klein, für die Suche), `photoSt` (Profilbild in Storage, `st:profiles/{uid}/av_{sha}`, seit 13.12.2026) bzw. alt `photo` (Base64), `creator` (bool), `hide` (bool), `pv` `{msg: 'f'\|'a', inv: 'f'\|'a', rd: bool, on: bool}`, `nFr`, `deleted`, `at`, `demo` (true = Beispielkonto ohne Anmeldung, nur vom Skript `tools/demo-konten` angelegt; Apps zeigen „Beispielkonto“), `off` (true = offizielles Konto der App ohne Anmeldung, nur uid `yovamo`, angelegt von `tools/yovamo`; Apps zeigen „Offiziell“, seit 24.12.2026), `bio`, `tos` (Version der akzeptierten Nutzungsbedingungen, Zahl), `tosAt` | alle Angemeldeten (außer Blockierte); schreiben nur die Person |
| `usernames/{name}` | `uid` (Name klein, eindeutig) | alle Angemeldeten lesen; nur eigener Eintrag; `profiles.name` muss dazu passen, reservierte Namen gesperrt (seit Regeln (32), 31.12.2026) |
| `follows/{von}_{an}` | `from`, `to`, `at`, `st` (`'req'` Anfrage, `'ok'`/fehlt = angenommen), `fromEmail` | nur die beiden |
| `blocks/{ich}_{person}` | `by`, `to`, `at`, `name` | nur `by` |
| `abos/{uid}` | `c` (abonnierte Creator), `off`, `cnt`, `at` | nur die Person (privat) |
| `subs/{creator}` | `n` (Abonnenten ohne Freundschaft), `f` (Freunde) | alle lesen; Änderung nur ±1 zusammen mit `subs/{creator}/by/{uid}` = `{at}` |
| `pres/{uid}` | `t` (Lebenszeichen ms, Ganzzahl), `v` (App sichtbar) | siehe Regeln (nur bei Zweier-Chat, beide Online-Status an) |
| `friendReqs/{id}` | **Altlast**: nur noch lesen und löschen | |

## Chat

| Pfad | Felder |
|---|---|
| `chats/{chatId}` | `members` (uid[]), `names` (uid → Name), `at`, `last {t, from, at, place, ph}`, `typ`; `mnt` (Gruppen, seit 25.12.2026: uid → Zeitpunkt der letzten Nachricht, in der diese Person mit @ erwähnt wurde; schreibt der Absender im selben Schreibvorgang); `gel` (Nachrichten-ID → Zeitpunkt „für alle gelöscht“, höchstens die 200 neuesten, seit 25.12.2026; Geräte bereinigen damit Zitate, Suche und Ablage); `pic` (Gruppen, seit 25.12.2026: Kennung des Gruppenbilds = Dokument `chats/{chatId}/msgs/{pic}` mit `{from, img}` ohne `at`, 480 px JPEG als data-URL, ändert sich nie; Systemzeile `sys {k:"pic"}`, mit `n:"weg"` = entfernt); `jn` (Gruppen: uid → Beitritt, seit 25.12.2026, für den Lesestatus älterer Nachrichten); `dl` (uid → zugestellt bis) und `dlh` (uid → Liste der Zeitpunkte der letzten 20 Zustellungen, seit 19.12.2026, schreibt jede Person für sich im selben Update wie `dl`; **Zustellzeit einer Nachricht** = kleinster Eintrag ≥ Sendezeit); Gruppen zusätzlich `grp: true`, `name`, `admin` (anlegen nur mit genau ich + 2 eigenen Freunden, die weder mich blockiert haben noch von mir blockiert sind; weitere Freunde fügt der Admin danach **einzeln** hinzu, je Schreibvorgang ein Mitglied mehr, gleiche Prüfung – Regeln 24, Grund: höchstens 10 Nachschlagungen je Schreibvorgang); Reisechat zusätzlich `trip`; `pin`, `ev` (letztes Ereignis „Reaktion/Stimme auf Nachricht“ `{k:"rx"\|"pv", from, to, at, mid, e, t, o}`, schreibt die reagierende Person – Web und iPhone; nur für den Hinweis in der App, Push rechnet der Server `reaktionPush` selbst aus `msgs/{mid}.rx`); Zweierchat als Anfrage zu einer Ankündigung `rq {by, p, z, via, vian}` (anlegen auch ohne Freundschaft, wenn einer die Ankündigung des anderen hat; entfernen nur der Empfänger, Regeln 23) **Regel (31), 25.12.2026:** blockiert im Zweier-Chat einer den anderen, ändert niemand mehr `last`, `at`, `pin`, `names` (frei: `typ`, `rq`, Löschen eigener Altlasten) |
| `chats/{chatId}/msgs/{id}` | `from`, `at`, `t` (Text) und je nach Art: `al` (Fotoalbum `[{id, th, w, h, st, bh, la, lo}]`; `bh` = Blurhash ~28 Zeichen, seit 17.12.2026 von der iPhone-App, bleibt nach dem 30-Tage-Löschen des Fotos, siehe docs/SPEICHERKONZEPT.md; `la`/`lo` = Aufnahmeort aus den GPS-Metadaten, auf 5 Stellen gerundet, nur wenn der Absender beim Senden „Ort“ an hatte (seit 18.12.2026, iPhone- und Web-App); beim Weiterleiten nur bei eigenen Fotos; alt: Bilder als eigene Nachrichten `{from, img}` unter der Foto-ID), `img`, `photo`, `place`, `day`, `poll`, `vo {id, n, d, mt, wv}` (Sprachnachricht; Ton in Teilen `{from, aud, i, n, mt}` unter `{id}`, `{id}_1` …), `eta {n, at, mode, st}` (geteilte Ankunft aus der Navigation: Zielname, Ankunftszeit in ms, Verkehrsmittel walk/bike/oepnv/ferry/car, Zustand go/arr/end; der Absender ändert `eta` an derselben Nachricht, solange er unterwegs ist; nie Standort oder Weg), `trip` (geteilte Reise: `id`, `n`, `role` view/viewer/member, `rg`, `ot`, `nd`, `np`, `th`, bei view `dy` [{l, p:[{n, c}]}] ohne Privates; Einladung selbst über `trips.invites`), `ct {u, n}` (geteilter Kontakt = Yovamo-Profil), `doc {id, n, sz}` (PDF in Storage `chats/{chatId}/docs/{id}`), `sys {k, n}`, `re` (Antwort auf), `fwd`, `mn` (Gruppen, seit 25.12.2026: @-Erwähnungen uid → Name, wie er nach dem „@“ im Text steht; der Server meldet sie auch bei stummer Gruppe, nicht bei archivierter), `rx` (Reaktionen je uid), `del: true` (**für alle gelöscht**, seit 19.12.2026, Web und iPhone: der Absender ersetzt die Nachricht durch `{from, at, del:true}` – Inhalt weg, Fotos/Ton/PDF in Storage löscht er mit; beide Apps zeigen „Du hast diese Nachricht gelöscht.“ bzw. „Diese Nachricht wurde gelöscht.“; war es die letzte, steht in `chats.last.t` „Nachricht gelöscht“; keine Regeländerung, der Absender darf seine Nachricht ändern), `eo {id, w, h, st:1}` (**Foto zur Einmalansicht**, seit 25.12.2026, nur iPhone-App sendet/öffnet: Datei `chats/{chatId}/eo/{id}` mit id = Nachrichten-ID; bewusst ohne `th`, `bh`, `t`, nicht im Postausgang, nicht in der Fotoablage des Geräts, Push nur „Foto · Einmalansicht“, nicht weiterleitbar; `last.place` = „Foto · Einmalansicht“), `ev` (uid → Zeitpunkt in ms: hat das Einmal-Foto geöffnet; jedes Mitglied außer dem Absender setzt genau einmal den eigenen Eintrag, nie ändern/entfernen – Regeln 30), `pv` (Stimmen je uid: Liste der Antwort-Nummern; bei Platzhalter-Abstimmungen `poll.v:2` mit `trip`, `ph` Liste der Ort-IDs, Antworten = aktuelle Alternativen des Platzhalters, auch später hinzugefügte) |
| `chats/{chatId}/rd/{uid}` | `r` (gelesen bis, ms, Ganzzahl) – Lesebestätigung, nur gegenseitig sichtbar; `h` (seit 19.12.2026, Regeln 25: Liste der Zeitpunkte in ms, zu denen die Person neue Nachrichten gelesen hat, aufsteigend, App hält die letzten 50, Regeln erlauben höchstens 60). **Lesezeit einer Nachricht** = kleinster Eintrag in `h` ≥ Sendezeit `at`; fehlt er (ältere Nachrichten, alte App-Version schreibt nur `r`), zeigen die Apps die späteste mögliche Zeit: die nächste Nachricht dieser Person nach `at` bzw. `r`, jeweils der früheste Zeitpunkt ≥ `at` (auch gegen einen viel späteren Eintrag in `h`). Wer `h` schreibt, liest zuvor das eigene Dokument und hängt an; verweigert der Server `h` (Regeln 25 noch nicht veröffentlicht), schreibt die App nur `r` |
| `chread/{uid}` | `m` (chatId → gelesen bis) – privat |
| `chcfg/{uid}/c/{chatId}` | `mute`, `clr`, `del`, `hide`, `hl` (seit 25.12.2026: `{at, v}` – nach „Für mich löschen“ der letzten Nachricht: `at` = deren Zeit, `v` = Vorschau der Nachricht davor wie `last` oder null; gilt nur, solange `chats.last.at` gleich `at` ist), `look`, `star` (Nachrichten-ID → true, mit Stern markiert, seit 18.12.2026), `fav` (true = Chat ist Favorit, Chat-Filter, seit 19.12.2026), `ton` (eigener Mitteilungston für diesen Chat, `'esel'`|`'wal'`|`'drache'`|`'biber'`|`'std'`, fehlt = Ton des Geräts; nur iPhone-App, seit 25.12.2026) – persönliche Einstellungen, privat |

Kennungen: Zweier-Chat = beide uid sortiert mit `_` (`{a}_{b}`), Gruppe = `g` + Kleinbuchstaben/Ziffern, Reisechat = `gt` + Reise-ID (klein, nur a–z0–9).
Im Chat-Dokument sind `read`, `mute`, `clr`, `del`, `hide`, `look` **Altlasten** (nur noch löschbar).
Chat-Bilder und Sprachnachrichten: neu als Datei in Storage (`al[i].st`, `vo.st`, siehe Storage oben), alte noch als Base64 in den Nachrichten.

## Teilen und Entdecken

| Pfad | Felder | Rechte |
|---|---|---|
| `recs/{uid}/items/{id}` | Empfehlungen der Person; `photos[]` je Eintrag `data:…` (alt) oder `st:recs/…`/`st:pub/…` | Freunde lesen, nur die Person schreibt |
| `pub/{uid}_{…}` | `by`, `name`, `n`, `c`, `la`, `lo`, `gh` (Geohash ≤ 12), `addr`, `rating`, `hl`, `note` (≤ 3000), `photos` (≤ 4, `data:…` oder `st:pub/…`), `at`; nur Demo-Konten zusätzlich `demo: 1`, `trip` (Reisename) und `cr` (Urheber · Lizenz je Foto, gleiche Reihenfolge wie `photos`, Apps zeigen sie klein am Beitrag); offizielle Yovamo-Empfehlungen (`pub/yovamo_{stadt}_{ort}`, tools/yovamo) zusätzlich `off: 1` (Apps zeigen „Offiziell“ statt „öffentlich“), `trip` (Stadt), `cr`, `src` (Commons-Datei des Fotos) | alle Angemeldeten lesen; nur Verfasser |
| `spots/s{hash}` | `likes`, `adds` (Zähler) + `likes/{uid}`, `adds/{uid}` = `{at}` | Zähler nur ±1 zusammen mit dem Merker |
| `reports/{uid}_{ziel}` | `by`, `target` (≤ 300), `owner` (gemeldete Person), `reason` (≤ 80), `n` (Vorschau ≤ 200), `at`, `k` (`pub` Entdecken-Beitrag – fehlt bei alten –, `user` Person, `msg` Nachricht, `cmt` Kommentar, `story` Story), `ref` (Firestore-Pfad des Inhalts ≤ 300), `st` (`neu`\|`ok`, nur Verwalter). Ziel: pub = Beitrags-ID, `u~{uid}`, `m~{chat}~{nachricht}`, `c~{reise}~{kommentar}`, `s~{besitzer}~{story}` | anlegen alle Angemeldeten (je Ziel einmal); lesen, `st` ändern, löschen nur der Verwalter (`usernames/ferdinand`), Regeln (22) |
| `hls/{uid}/items/{id}_f\|_a` | `by`, `lv` (`'f'` Freunde, `'a'` alle), `n`, `ph`, `at`, `upd`, `name` | Kopie zum Zeigen; Original privat unter `users/{uid}/hls` |
| `stidx/{uid}` | `l: [{s, exp, lv}]` (laufende Stories) | Freunde und Abonnenten |
| `stories/{uid}/items/{sid}` | `by`, `lv` (`'f'`, `'a'`, `'g'` + `to`), `exp` (Timestamp, ≤ 49 h), `fw` (false = nicht teilbar), `rp {o, s, n}` (geteilte Story eines anderen: nur wenn dessen `fw` nicht false und sichtbar, Regeln 23), `an {…, by, byn}` (Ankündigung; `by` = Reisender bei geteilter), `tg` (uid[], ≤ 20, Markierte sehen die Story bis Ablauf und dürfen nur sich entfernen), `cf` (true = Story für „Enge Freunde“, nur Anzeige; gelesen wird über `lv 'g'` + `to`, seit 19.12.2026) + `st: 1` (Bild in Storage `stories/{uid}/{sid}`) bzw. alt `img/{n}` (Bild, Base64) + `v/{uid}` `{at, name, lk}` (Betrachter liest sein eigenes `v` für den Herz-Zustand; Besitzer beobachtet `v` mit `lk == true` laufender Stories für die Mitteilung „gefällt deine Story“, seit 16.12.2026) | bis Ablauf in der Stufe, danach nur Besitzer |
| `tagIn/{markierter}/items/{id}` | „Fotos mit mir“ (seit Regeln (19), 10.12.2026): `k` (`'p'` Foto, `'s'` Story), `t` (Reise bzw. Story-Besitzer), `p` (Foto-/Story-ID), `by`, `byn` (≤ 60), `pl` (Ort, ≤ 120), `at` (ms), `sh` (bool, im Profil zeigen; neu immer `false`). ID: Foto `{reise}_{foto}`, Story `s_{besitzer}_{story}` | lesen: die Person selbst; Freunde nur mit `sh == true`. Anlegen: wer markiert (Foto: Mitreisende; Story: Besitzer). Ändern: nur die Person, nur `sh`. Löschen: Person, Markierender, Mitreisende der Reise |
| `planIn/{empfänger}/items/{uid}_{pid}` | `by`, `byn`, `pid`, `z`, `o` (≤ 5), `from`, `to`, `msg` (≤ 300), `until`, `at`, `nt`, `fw` (false = Teilen verboten); weitergeleitet zusätzlich `via` (uid des Weiterleitenden), `vian`, `fw:false` – Inhalt gleich der Kopie des Weiterleitenden, nur neu anlegen, nur an dessen Freunde, eine Stufe (Regeln 23) | Reise ankündigen (Kopie je Empfänger) |
| `planFw/{uid}/items/{pid}_{empfänger}` | `via`, `vian`, `rcp`, `pid`, `at` | Verzeichnis der Weiterleitungen (Reisender aktualisiert/entfernt die Kopien, „Geteilt von“); lesen Reisender + Weiterleitender |
| `planTips/{uid}/items/{id}` | `from`, `fromN`, `pid`, `kind` (`'p'`/`'t'`), `n`, `c`, `la`, `lo`, `addr`, `rate`, `note` (≤ 600), `at`, `st` (`''`, `'m'`, `'h'`), `via` (Pflicht bei weitergeleiteter Ankündigung, muss zur eigenen Kopie passen) | Tipps an den Reisenden |

## Standort mit Freunden

- `flcfg/{uid}` = `{on, dur, bis, pause, nf, je {uid: 'e'|'c'|'off'}, show, hid, at}` – privat. `hid {uid: true | Zahl}` = auf der eigenen Karte ausgeblendet: `true` = bis man es ändert, Zahl = bis zu diesem Zeitpunkt (ms, seit 20.12.2026, Web und iPhone); abgelaufene Zahl oder `false` = sichtbar. Die Regeln prüfen nur „Karte, höchstens 2000 Einträge“.
- `fl/{empfänger}/von/{absender}` = `{la, lo, g: 'e'|'c', city, at (Serverzeit), ex (≤ 25 h, TTL)}` – bei `'c'` auf 0,05° gerundet. Lesen nur der Empfänger, solange er selbst teilt.

## Mitteilungen

- `push/{uid}` = `{off {chat, reise, tag, friend, cmt, like, trip, plan}, pv: 'text'|'name', at, akt}` (`akt` = App gerade offen, dann kein Push; `off.reise` = Mitteilungen für Reisen, denen man folgt, aus, Regeln (18), 10.12.2026; seit Regeln (21), 11.12.2026: `off.cmt` = Kommentare, Erwähnungen, Antworten (`antwortPush`/`antwortPushPriv`), `off.like` = Gefällt mir an eigenem Foto/Kommentar und Herz an eigener Story (`storyHerzPush`, 16.12.2026), `off.trip` = Einladungen, Beitritte, Beobachter-Anfragen (`reisePush`, `beobAnfragePush`), `off.plan` = Ankündigungen und Tipps (`ankuendigungPush`, `tippPush`); Ziel in der App `?reise=…&ort=…` (bei Fotos `ort=ph:ID`), seit 18.12.2026 je Art `?story=`, `?markiert=` (tagIn-Kennung), `?ankuendigung=`, `?tipp=`, `?anfrage=` (Reise), `?einladungen=1`, sonst `?mitteilungen=1`; `off.tag` = Push „… hat dich markiert“ aus, Regeln (19)). Server-Funktion `markiertPush` (bei neuem `tagIn`-Eintrag). `off.friend` = Push bei Freundschaftsanfrage/angenommen aus, Regeln (20), Funktion `freundPush` (follows geschrieben). Die App speichert Push je Art lokal in `rp-ntpush` (getrennt vom App-Hinweis `rp-ntoff`, Entwurf B 10.12.2026).
- `push/{uid}/subs/{gerät}` = Web-Push-Abo `{ep, k {p256dh, auth}, at, ua}`.
- `push/{uid}/ios/{kennung}` = iPhone-App, Gerätekennung von Apple (APNs, Hex, Dokument-ID) `{env: 'dev'|'prod', at, v?, ton?}` (Regeln (27), 24.12.2026; `ton` seit Regeln (28), 25.12.2026: gewählter Mitteilungston `'esel'` | `'wal'` | `'drache'` | `'biber'` (seit Regeln (29)) | `'std'` (iPhone-Standardton), fehlt = Esel „I-A“ als Standard; die App schreibt ihn getrennt nach der Kennung, der Server setzt daraus `aps.sound` = `<ton>.caf` bzw. `default`; der Ton des Chats (`chcfg.ton`) geht vor, `lib/apns-logik.js` › `TOENE`). `env` = Sandbox (Xcode-Bau) oder Production (TestFlight/App Store), `v` = App-Version. Schreibt die App nach erteilter Erlaubnis bei jedem Start (`PushGeraet`), löscht sie vor dem Abmelden; der Server löscht sie bei Apple-Antwort 410/BadDeviceToken. Jede Mitteilung, die als Web-Push geht, geht mit denselben Texten und Schaltern (`off.*`, `pv`, stumm, blockiert, `akt`) auch hierhin (`functions/index.js` › `anIphones`, Nutzlast `lib/apns-logik.js`: `aps.alert`, `thread-id` je Chat/Reise/„sozial“, Herzen `passive` ohne Ton, eigene Felder `go` = Ziel wie `?chat=…`, `cid`, `art`, `wer`, `grp`/`gname`, `np`).
- `srv/apns` = `{team, kid, p8, kidDev?, p8Dev?, bundle?, at}` – Apple-Push-Schlüssel, nur der Server (schreibt die Action „Firebase Functions“ aus den GitHub-Secrets `APNS_KEY_ID`, `APNS_KEY_P8`, `APPLE_TEAM_ID`, `functions/scripts/apns-sicher.mjs`).

## Privat je Konto: `users/{uid}/…`

Nur die Person selbst. Das Dokument `users/{uid}` selbst gibt es nicht, nur die Unterordner. Inhalt: `trips` (**alt**, früherer Speicherort der Reisen, nur noch Übernahme), `photos` (**alt**, von keiner App mehr benutzt), `fgroups/{id}` `{n, m, at}` (Freundesgruppen; feste ID `enge` = „Enge Freunde“, seit 19.12.2026, gilt für Chat-Filter und Stories), `hls/{id}` (eigene Highlights), `plans/{id}` (eigene Ankündigungen), `cfg/story` `{dur}`.

## Nur Server oder Konsole

- `config/{id}` – App-Einstellungen (z. B. `config/transit`, `config/push`, `config/esri`), lesen alle Angemeldeten, ändern nur in der Konsole.
- `srv/*` – privater VAPID-Schlüssel, Ratenbremse, Notbremse, E-Mail-Versand: kein Zugriff aus Apps.
  - `srv/obs_{reise}` = `{beg, tag, ret, erin, at}` schon geschickte Beobachter-Mitteilungen (losgereist / Tagesrückblick je Tag / zurück) und Abend-Erinnerung an die Reisenden je Tag, schreibt nur `beobachterAbend`.
  - `srv/brevo` = `{key, ping?, pingOk?, pingStatus?}` Brevo-Schlüssel für E-Mails (key legt Ferdinand in der Firestore-Konsole an, nie im Repo; ping = Lebenszeichen der Notbremse höchstens alle 7 Tage, weil Brevo Schlüssel nach 90 Tagen ohne Nutzung sperrt); `srv/ml_{sha}` = `{t:[Zeitstempel]}` Ratenbremse je Konto/Adresse (3/Stunde, Adresse nur als Prüfsumme); `srv/mail_tag` = `{tag, n}` Tagesdeckel (250).
- `srv/pruefkonto` = `{email, pw, uid, at, hinweis}` Zugang des Prüf-Kontos für Apples App-Prüfung (uid `pruefkonto_apple`, Benutzername `yovamo.review`, seit 21.12.2026), schreibt nur `tools/demo-konten/pruefkonto.mjs` (Action „Firebase Functions“ › pruefkonto-anlegen), lesen nur in der Konsole. Dazu Reise `trips/t_pruef_lissabon`, Freundschaft und Chat mit `demo_jonas`.
- `errors/{id}` `{by, at, v, msg, stack, ctx, ua}` und `feedback/{id}` `{by, name, kind, text, at, v, ua, st}` – nur anlegen; Feedback liest nur der Besitzer von `usernames/ferdinand`.

## Altlasten (alt, nur lesen)

Geprüft am 10.12.2026 mit `tools/altlasten/pruefen.mjs` (Action „Firebase Functions“ › `altlasten-pruefen`, nur lesend). Neue Apps **lesen und schreiben diese Daten nicht**; die Web-App nutzt sie nur noch wie unten genannt.

| Was | Bestand | Wer nutzt es noch |
|---|---|---|
| `friendReqs` | 9 | Web-App löscht sie beim Löschen des Kontos |
| `fmig` | 9 | niemand (Regeln: kein Zugriff) |
| `follows.mig` | 14 von 20 | niemand; bleibt im Dokument stehen, neu anlegen verboten |
| `users/{uid}/trips` | 1 | Web-App übernimmt einmalig beim Anmelden (`acctMigrate`) |
| `users/{uid}/photos` | 1 Konto | niemand |
| `chats.read` / `mute` / `hide` / `look` | 8 / 1 / 1 / 1 von 9 Chats | Web-App übernimmt nach `chread`/`chcfg` und löscht den eigenen Eintrag |
| `trips` mit `deleted: true` | 10 von 26 | leere Hüllen gelöschter Reisen (andere Geräte bekommen so das Löschen mit) |

Noch als Base64 in Firestore (Stand 10.12.; Umzug nach Storage seit 13.12.2026 vorbereitet, siehe oben): Chat-Bilder 16 (5,5 MB), Sprachnachrichten-Teile 35 (3,3 MB), Empfehlungen in `recs` 6 (1,6 MB), Profilbilder 2 (0,2 MB), Stories 1. Reisefotos: keine mehr.

Offen, nach Schritt 4 zu entscheiden: die ganze Reise als ein JSON-Text (`json`). Gleichzeitiges Bearbeiten hängt am Abgleich in der App.
