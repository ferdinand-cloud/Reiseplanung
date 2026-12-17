import SwiftUI
import YovamoKern

/// Reiseseite (wie `rspHTML` der Web-App, 09g-reiseseite.js): Titelbild, Status, runde Knöpfe, Tage, Heute,
/// Reise und Erinnerungen. Von hier öffnen Planer, Tagesplan, Unterkünfte und Reise-Einstellungen als Seiten von rechts.
/// Nur lesen, bis der Privatsphäre-Filter auf dem Server läuft.
struct ReiseAnsicht: View {
    let kopf: ReiseKopf
    let uid: String
    /// nur DEBUG-Vorschau (Bildvergleich): feste Reise ohne Firebase
    var vorschau: Reise? = nil
    @State private var modell = ReiseModell()

    private var beobachter: Bool { kopf.istBeobachter(uid) }

    var body: some View {
        Group {
            if modell.verlassen {
                ContentUnavailableView("Reise verlassen", systemImage: "rectangle.portrait.and.arrow.right",
                                       description: Text("Du bist nicht mehr in dieser Reise."))
            } else if modell.reise?.geloescht == true {
                ContentUnavailableView("Reise gelöscht", systemImage: "trash",
                                       description: Text("Sie liegt in der Web-App unter „Gelöschte Reisen“ und kann dort wiederhergestellt werden."))
            } else if let r = modell.reise {
                ReiseSeite(kopf: kopf, reise: r, beobachter: beobachter)
            } else if let f = modell.fehler {
                ContentUnavailableView("Fehler", systemImage: "exclamationmark.triangle", description: Text(f))
            } else {
                ProgressView()
            }
        }
        .environment(modell)
        .background(Farbe.grund)
        // Tavi-Hinweis unter dem Kopf statt Popover am Toolbar-Knopf (iOS 26 setzte ihn oben links über Zurück und
        // sperrte die Seite, Mac-Prüfer 16.12.)
        .overlay(alignment: .topTrailing) {
            if let r = modell.reise { TaviHinweisBlase(kontext: .reise(r, beobachter: beobachter)) }
        }
        .navigationTitle(kopf.name.isEmpty ? "Reise" : kopf.name)
        .navigationBarTitleDisplayMode(.inline)
        // Web: Zurück links, Zahnrad rechts über dem Titelbild; Name steht im Bild (kein Titel in der Leiste).
        // Reisechat ist ein runder Knopf auf der Seite (nur mit Mitreisenden).
        .toolbar {
            ToolbarItem(placement: .principal) { Color.clear.frame(width: 1, height: 1) }
            // Web 28-tavi-bereiche: Tavi-Knopf links neben dem Zahnrad (Hinweis z. B. „Tag 4 ist noch leer“)
            if let r = modell.reise {
                ToolbarItem(placement: .topBarTrailing) {
                    TaviKnopf(kontext: .reise(r, beobachter: beobachter), groesse: 32, mitBlase: false)
                }
                // eigener Glas-Kreis: ohne das legt iOS 26 noch die Leisten-Kapsel dahinter (doppelt, Ferdinand 16.12., FALLEN 11)
                .sharedBackgroundVisibility(.hidden)
            }
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: ReiseWeg.einstellungen) {
                    Image(systemName: "gearshape")
                }
                .tint(Farbe.text) // Web: Zahnrad dunkel wie ×
                .accessibilityLabel("Reise-Einstellungen")
            }
        }
        .navigationDestination(for: ReiseWeg.self) { weg in
            ReiseWegZiel(weg: weg, kopf: kopf, modell: modell, beobachter: beobachter)
        }
        // Kein Stoppen beim Verdecken (Planer/Tagesplan lesen dieselbe Reise live); die Horcher enden mit der Seite
        .task(id: kopf.id) {
            #if DEBUG
            if let vorschau { modell.vorschauStarten(vorschau, ich: uid); return }
            #endif
            modell.starten(id: kopf.id, uid: uid, beobachter: beobachter)
        }
    }
}

/// Seiten, die von der Reiseseite aus aufgehen
enum ReiseWeg: Hashable {
    case planer
    case tag(String)
    case unterkuenfte
    case einstellungen
    /// Mitreisende (Web `setm`, Tipp auf „Nur du“/Personen)
    case personen
    /// Einladen (Web `seti`): Verwalter laden Mitreisende ein, sonst Beobachter
    case einladen
}

struct ReiseWegZiel: View {
    let weg: ReiseWeg
    let kopf: ReiseKopf
    let modell: ReiseModell
    let beobachter: Bool

    var body: some View {
        Group {
            if modell.verlassen {
                ContentUnavailableView("Reise verlassen", systemImage: "rectangle.portrait.and.arrow.right",
                                       description: Text("Du bist nicht mehr in dieser Reise."))
            } else if modell.reise?.geloescht == true {
                ContentUnavailableView("Reise gelöscht", systemImage: "trash",
                                       description: Text("Sie liegt in der Web-App unter „Gelöschte Reisen“ und kann dort wiederhergestellt werden."))
            } else if let r = modell.reise {
                switch weg {
                case .planer: PlanerSeite(reise: r, beobachter: beobachter)
                case .tag(let k): TagesplanSeite(reise: r, start: k, beobachter: beobachter)
                case .unterkuenfte: UnterkuenfteSeite(reise: r, beobachter: beobachter)
                case .einstellungen: ReiseEinstellungen(kopf: kopf, reise: r, personen: modell.personen, beobachter: beobachter)
                case .personen: personen(beobachterListe: false)
                case .einladen: personen(beobachterListe: !modell.darfVerwalten)
                }
            } else {
                ProgressView()
            }
        }
        .environment(modell)
    }

    private func personen(beobachterListe b: Bool) -> some View {
        PersonenListe(titel: b ? "Beobachter" : "Mitreisende", uids: [], einladungen: [], personen: modell.personen,
                      hinweis: b ? "Beobachter sehen die Reise und können kommentieren, aber nichts ändern."
                                 : "Mitreisende planen mit. Admins verwalten zusätzlich Personen, Name und Status. Löschen kann nur der Besitzer.",
                      reise: nil)
    }
}

struct TagKopf: View {
    let tag: Tag
    // Tage sind Kalendertage ohne Uhrzeit → in UTC formatieren, sonst verrutscht der Wochentag
    private static let stil = Date.FormatStyle(date: .complete, time: .omitted,
                                               locale: Locale(identifier: "de_DE"),
                                               timeZone: TimeZone(identifier: "UTC")!)

    var body: some View {
        HStack(spacing: 10) {
            Text("\(tag.nummer)")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 26, height: 26)
                .background(Farbe.tag(tag.nummer), in: Circle())
            Text(tag.datum.map { $0.formatted(Self.stil) } ?? tag.schluessel)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundStyle(Farbe.leise)
                .textCase(nil)
        }
        .padding(.leading, -4)
    }
}

struct StoppZeile: View {
    let ort: Ort
    let reise: Reise

    var body: some View {
        let fertig = reise.erledigt(ort.id)
        HStack(spacing: 12) {
            Image(systemName: Kategorie.symbol(ort))
                .font(.system(size: 14))
                .foregroundStyle(Farbe.leise)
                .frame(width: 32, height: 32)
                .background(Farbe.feld, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(ort.name.isEmpty ? "Ohne Namen" : ort.name)
                    .font(.system(size: 15.5, weight: .medium))
                    .foregroundStyle(Farbe.text)
                if let zweite = zweiteZeile {
                    Text(zweite)
                        .font(.system(size: 13.5))
                        .foregroundStyle(Farbe.leise)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 6)
            if fertig {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Farbe.akzent)
                    .accessibilityLabel("Erledigt")
            }
        }
        .opacity(fertig ? 0.55 : 1)
    }

    private var zweiteZeile: String? {
        var t: [String] = []
        if let u = reise.uhrzeit(ort.id) { t.append(u) }
        if ort.istPlatzhalter { t.append("Platzhalter") }
        if let n = reise.notiz(ort.id) { t.append(n) }
        else if let a = ort.adresse { t.append(a) }
        let f = reise.fotos(ort.id).count
        if f > 0 { t.append(f == 1 ? "1 Foto" : "\(f) Fotos") }
        return t.isEmpty ? nil : t.joined(separator: " · ")
    }
}

/// Kategorie eines Ortes → SF Symbol (immer grau). Die Tabelle steht in `Kategorie` (Profil/ProfilTeile.swift);
/// hier nur Platzhalter, Fotospots und Sehenswertes.
extension Kategorie {
    static func symbol(_ ort: Ort) -> String {
        if ort.istPlatzhalter { return "circle.dashed" }
        if ort.art == "photo" { return "camera" }
        if ort.kategorie == "sight" { return "building.columns" }
        return symbol(ort.kategorie)
    }
}
