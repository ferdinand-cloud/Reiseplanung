# App Store: Pflichten und Angaben (Yovamo, iPhone)

Stand 13.12.2026, Thread „Store-Pflichten für den App Store vorbereiten“. Quellen: [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) (1.2, 1.5, 2.1, 4.8, 5.1.1, 5.1.2), [Altersfreigabe](https://developer.apple.com/help/app-store-connect/reference/app-information/age-ratings-values-and-definitions/), [Social-Media-Fragen](https://developer.apple.com/news/?id=tlur8uvi), [Required Reason API](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api), [DSA-Händlerstatus](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements/), [Firebase-Angaben](https://firebase.google.com/docs/ios/app-store-data-collection).
Pflege: Wer etwas an Melden/Blockieren/Konto löschen/Datenerhebung ändert, passt diese Datei an (Web- **und** iPhone-App).

**Neu geprüft 21.12.2026** (Thread „App-Store-Start vorbereiten“): Checkliste mit Lücken, Entwürfe Datenschutzerklärung, Impressum, App-Datenschutz-Angaben, Store-Texte DE/EN liegen in den Projektdateien `app-store/` (1-checkliste.md … 6-store-texte.md). Wichtigste neue Lücken: Entfernen/Sperren nach Meldung nur in der Konsole und ohne Begründung an die betroffene Person (App Store 1.2 seit Juni/Okt. 2026 strenger, DSA Art. 17); Datenschutzerklärung veraltet; Händlerstatus (DSA) und Startländer (US-Altersgesetze) offen.

## 1. Stand je Pflicht

| Pflicht (Guideline) | Web-App | iPhone-App | Offen |
|---|---|---|---|
| Inhalte filtern (1.2) | Wortfilter `ugcBad` für Kommentare und Story-Texte (v1124) | Kopie der Liste in `Kern/…/Sicherheit.swift` (mit Tests), im Chat beim Senden (aae771d) | Story/Kommentar in der iPhone-App (Fotos/Profil-Thread) |
| Melden + Reaktion binnen 24 Std. (1.2; seit Juni 2026: Entwickler verantwortlich fürs Entfernen) | Person, Nachricht, Kommentar, Story, Entdecken-Beitrag (`reports`, Regeln (22)); Eingang unter Hilfe und Info › Meldungen (nur Verwalter) | Chat: Nachricht und Person melden, danach „Auch blockieren?“ (`apple/Yovamo/Sicherheit/`, aae771d); fremdes Profil (⋯), Story (⋯ oben), Kommentar (gedrückt halten), Entdecken-Beitrag (⋯ oben rechts) | Regeln (22) veröffentlicht 13.12.; offen: Push an Verwalter bei neuer Meldung; Entfernen/Sperren per Function statt Konsole, mit Begründung an die betroffene Person (DSA Art. 17) |
| Blockieren (1.2) | seit 07.12. (`blocks`, Server prüft Chat/Anfragen/Abos/Profil); Kommentare und Entdecken Blockierter ausgeblendet (v1124) | Chat: blockieren über ⋯, Nachrichten Blockierter in Gruppen ausgeblendet (aae771d); fremdes Profil (⋯, Aufheben auf dem Profil), Entdecken, Story; Blockierte in Entdecken, Stories-Leiste, Kommentaren und Profil ausgeblendet | — |
| Nutzungsbedingungen mit „keine Toleranz“ (1.2, aus Ablehnungen bekannt) | Häkchen bei der Registrierung, ältere Konten bestätigen einmal (`profiles.tos`) | Häkchen bei der Registrierung + Nachfrage für Altkonten (`Konto/Nutzungsbedingungen.swift`) | Text final (recht/nutzungsbedingungen.html) |
| Kontakt veröffentlicht (1.2, 1.5) | recht/impressum.html | Profil › Zahnrad › Rechtliches (2d94ec8) | Name/Anschrift/E-Mail eintragen |
| Datenschutzerklärung in der App + in App Store Connect (5.1.1 i) | Einstellungen › Hilfe und Info › Datenschutz › Rechtliches | Profil › Zahnrad › Rechtliches (2d94ec8) | Platzhalter füllen, prüfen lassen |
| Konto löschen in der App (5.1.1 v) | seit v397 (im Browser) | über Server-Function `kontoLoeschen` (13.12.2026, Hochladen mit Freigabe) | Web-App später auch auf die Function umstellen |
| Anmeldung mit Apple (4.8) | nicht nötig: nur eigene E-Mail-Anmeldung | dto. | Pflicht, sobald Google-/Facebook-Login dazukommt |
| Demo-Zugang für die Prüfung (2.1) | — | Prüf-Konto `yovamo.review` (Ferdinand 21.12.: eigenes Konto mit Beispielreise) | Action „Firebase Functions“ › `pruefkonto-anlegen` (nach `demo-anlegen`), Freigabe nötig; Zugang aus Firestore `srv/pruefkonto` in App Store Connect eintragen. Nach jedem Löschtest der Prüfer erneut anlegen |
| Privacy Manifest | — | `apple/Yovamo/App/PrivacyInfo.xcprivacy` (21.12.: + ungefährer Standort, Produktinteraktion; Zweig `iphone/store-angaben`) | + Andere Finanzinfos (Abrechnung, Ferdinand 21.12.) |
| Exportkontrolle | — | `ITSAppUsesNonExemptEncryption = NO` steht in project.yml | — |
| DSA-Händlerstatus (EU) | — | — | „kein Händler“, solange kostenlos und ohne Einnahmen |
| Kommerzielle Nutzbarkeit der Dienste | — | — | siehe Memory „kommerzielle-nutzung-dienste“ (Transitous, GitHub Pages, Google Fonts) |

## 2. Gleiches Verhalten in der iPhone-App (Vertrag)

- **Melden:** `reports/{ich}_{ziel}` genau wie in `docs/DATENMODELL.md` (k, target, ref …). Gründe: Belästigung oder Beleidigung · Anstößige oder unangemessene Inhalte · Hass, Gewalt oder Gefahr · Spam oder Betrug · Persönliche Daten anderer · Sonstiges. Danach „Auch blockieren?“ anbieten.
- **Wo „Melden“ stehen muss:** fremdes Profil (…), Chat-Nachricht (gedrückt halten), Kommentar, Story (oben), Entdecken-Beitrag (…).
- **Blockieren:** `blocks/{ich}_{person}` + beide `follows` löschen (wie `blkSet` in `src/teile/09f-kontakt.js`); Inhalte Blockierter ausblenden.
- **Wortfilter:** Liste und Regeln aus `src/teile/09n-melden.js` (`UGC_BAD`, `UGC_SUB`, `ugcNorm`) übernehmen.
- **Nutzungsbedingungen:** vor dem ersten Schreiben `profiles/{uid}.tos >= 1` sicherstellen, sonst Zustimmung abfragen.
- **Links:** https://ferdinand-cloud.github.io/Reiseplanung/recht/nutzungsbedingungen.html, …/datenschutz.html, …/impressum.html

## 3. Altersfreigabe (App Store Connect › App-Informationen › Altersfreigabe)

Vorschlag (Antworten auf den Fragebogen, Stand 2026):
- **In-App-Steuerung:** Jugendschutz-Einstellungen nein · Altersprüfung nein.
- **Fähigkeiten:** Uneingeschränkter Webzugang **nein** (Links öffnen Safari) · Nutzergenerierte Inhalte **ja** · Social Media **ja** (Entdecken mit Gefällt mir/Kommentaren) · Social Media für unter 13 abgeschaltet nein · Nachrichten und Chat **ja** · Geteilter Standort **ja** · Werbung nein.
- **Inhalte** (Gewalt, Sexualität, Glücksspiel, Medizin …): alle „keine“ (eigene Inhalte der App).
- Danach Altersgrenze manuell auf **16+** setzen (passt zum Mindestalter 16 in den Nutzungsbedingungen, DSGVO-Einwilligungsalter in Deutschland).

## 4. App-Datenschutz („Datenschutz-Etikett“ in App Store Connect)

Keine Daten zum Tracking. Alle folgenden: **mit Identität verknüpft**, Zweck **App-Funktionalität**:

| Kategorie (Apple) | Was |
|---|---|
| Kontaktdaten › E-Mail-Adresse | Anmeldung |
| Kennungen › Benutzer-ID | Konto-ID, Benutzername |
| Kennungen › Geräte-ID | Push-Token (FCM/APNs), App Check |
| Standort › Ungefährer Standort | Freunde-Standort „nur Stadt“ (seit 21.12. ergänzt) |
| Nutzungsdaten › Produktinteraktion | Online-Status, Lesezeiten, Story-Aufrufe, Gefällt mir/Merken (seit 21.12. ergänzt) |
| Finanzinformationen › Andere Finanzinfos | Abrechnung (Ferdinand 21.12.: angeben) |
| Standort › Genauer Standort | Standort mit Freunden/Mitreisenden teilen (auf dem Server) |
| Nutzerinhalte › Fotos oder Videos | Reise-, Chat- und Story-Fotos |
| Nutzerinhalte › Audiodaten | Sprachnachrichten |
| Nutzerinhalte › E-Mails oder Textnachrichten | Chat |
| Nutzerinhalte › Andere Nutzerinhalte | Reisen, Orte, Notizen, Kommentare, Bewertungen |
| Nutzerinhalte › Kundensupport | Hilfe und Feedback, Meldungen |
| Diagnose › Absturzdaten / andere Diagnosedaten | **nur falls** die iPhone-App Fehlerberichte sendet (Web-App: abschaltbar) |

Dieselben Angaben stehen in `docs/store/PrivacyInfo.xcprivacy`.

## 5. Store-Texte (Entwurf)

- **Name:** Yovamo
- **Untertitel (≤ 30):** Reisen planen, teilen, erleben
- **Werbetext (≤ 170):** Plane Reisen mit Freunden, entdecke Orte, die deine Freunde wirklich empfehlen, und halte jede Reise mit Fotos fest – privat, bis du etwas teilst.
- **Beschreibung:**
  Yovamo ist dein Reise-Netzwerk: planen, unterwegs sein, erinnern – zusammen mit den Menschen, denen du vertraust.
  PLANEN – Tage, Orte und Wege auf der Karte, mit Fuß-, Rad-, Auto- und ÖPNV-Routen. Mitreisende planen mit, Abstimmungen im Reisechat.
  ENTDECKEN – Empfehlungen von Freunden statt anonymer Bewertungen. Orte merken und mit einem Tipp in den Tagesplan übernehmen.
  UNTERWEGS – Tagesplan, Navigation, Standort mit Freunden teilen (wenn du willst), Stories und Fotos direkt am Ort.
  ERINNERN – Rückblick, Weltkarte deiner Reisen, Highlights.
  CHAT – Einzel-, Gruppen- und Reisechats mit Fotos, Sprachnachrichten und Lesebestätigungen.
  PRIVAT IST PRIVAT – Du bestimmst für jeden Inhalt, wer ihn sieht: privat, Reise, Freunde oder alle. Kein Tracking, keine Werbung.
- **Schlüsselwörter (≤ 100):** reise,reiseplaner,urlaub,städtereise,karte,freunde,empfehlungen,tagesplan,roadtrip,reisetagebuch
- **Kategorie:** Reisen · zweite: Soziale Netze
- **Support-URL:** …/recht/impressum.html · **Datenschutz-URL:** …/recht/datenschutz.html
- **Copyright:** 2026 [Name]

## 6. Bildschirmfotos (Pflicht: 6,9"-iPhone, 1320 × 2868 hochkant, 3–10 Stück)

1. Karte mit Tagesplan (Pastell-Tage, Route) – „Deine Reise auf einen Blick“
2. Planer: Ziele und Nächte – „Gemeinsam planen“
3. Entdecken mit Stories – „Tipps von Freunden statt Sternen“
4. Ort-Detail mit Fotos und Bewertung – „Orte, die sich lohnen“
5. ÖPNV-Verbindung mit Umstiegen – „Unterwegs wie ein Local“
6. Reisechat mit Abstimmung – „Abstimmen, wohin es geht“
7. Rückblick/Weltkarte – „Jede Reise bleibt“
8. Sichtbarkeit „Privat · Reise · Freunde · Alle“ – „Privat ist privat“

Nur mit Beispieldaten (keine echten Personen/Konten), aufgenommen im Simulator (Action „iPhone-App“ liefert Bildschirmfotos).

## 7. Hinweise für die Prüfung (Review-Notizen, Entwurf)

„Yovamo ist ein soziales Reise-Netzwerk. Anmeldung: Prüf-Konto [E-Mail/Passwort]. Nutzergenerierte Inhalte: Melden über „…“/gedrückt halten an Profil, Nachricht, Kommentar, Story und Beitrag; Blockieren im Profil; Wortfilter beim Schreiben; Meldungen prüfen wir binnen 24 Std. Konto löschen: Profil › Einstellungen › Konto › Konto löschen.“
