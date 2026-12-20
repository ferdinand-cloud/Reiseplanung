import SwiftUI
import UIKit
import Photos
import PhotosUI
import YovamoKern

// Zuständig: Thread „Neue Story mit Fotoraster in der iPhone-App bauen“ (19.12.2026, Zweig iphone/story-neu).
// Fotoauswahl der „Neuen Story“ nach Entwurf story-neu/runde3 (Ferdinand 19.12.2026):
// - Reiter „Kamera · Mediathek“: eigenes Raster aus PhotoKit (wie Chat › Mediathek, FALLEN 7: Apples eingebettete
//   Auswahl läuft in eigenem Prozess), Kamera-Kachel oben links, Kapsel „Zuletzt ⌄“ mit Zuletzt · Nach Tagen ·
//   Nach Tagen und Orten (Logik `StoryFotoAuswahl` im Kern). Keine Mehrfachauswahl: ein Tipp öffnet das Foto groß.
// - Fotozugriff (Apple, „Delivering an Enhanced Privacy Experience“): gefragt wird erst beim Öffnen dieses Reiters;
//   „Eingeschränkt“ zeigt nur die freigegebenen Fotos und die Zeile „Mehr Fotos freigeben“ (presentLimitedLibraryPicker,
//   automatische iOS-Rückfrage ist in der Info.plist aus); abgelehnt: Kamera + Apples Auswahl + Weg in die Einstellungen.
// - Reiter „Aus meinen Reisen“: Reise wählen („Lissabon ⌄“), Tageskapseln seitlich wischen, Kapsel filtert auf den Tag.

/// Mediathek lesen und Änderungen (Freigabe erweitert, neues Foto) live übernehmen
@Observable
final class StoryMediathekModell: NSObject, PHPhotoLibraryChangeObserver {
    var stand: PHAuthorizationStatus = MediathekZugriff.stand
    var fotos: [StoryMediathekFoto] = []
    var geladen = false
    private var beobachtet = false

    /// ohne Rückfrage gestartet: leeres Raster mit Kamera-Kachel statt „Kein Zugriff“
    var leerOhneFrage = false
    var lesbar: Bool { stand == .authorized || stand == .limited || leerOhneFrage }

    /// `fragen` = false (Bildvergleich, Oberflächentests): nie die Rückfrage von iOS auslösen
    func starten(fragen: Bool = true) async {
        if stand == .notDetermined && !fragen { geladen = true; leerOhneFrage = true; return }
        if stand == .notDetermined {
            await MediathekZugriff.beiBedarfFragen()
            stand = MediathekZugriff.stand
        }
        guard lesbar else { geladen = true; return }
        if !beobachtet { PHPhotoLibrary.shared().register(self); beobachtet = true }
        await laden()
    }

    func stoppen() {
        if beobachtet { PHPhotoLibrary.shared().unregisterChangeObserver(self); beobachtet = false }
    }

    func laden() async {
        fotos = await Task.detached(priority: .userInitiated) { Self.lesen() }.value
        geladen = true
    }

    /// Neueste Aufnahme zuerst (wie die Fotos-App „Aufnahmedatum“), mit Aufnahmezeit und -ort für die Gruppierung
    nonisolated static func lesen(_ hoechstens: Int = 2000) -> [StoryMediathekFoto] {
        let o = PHFetchOptions()
        o.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        o.fetchLimit = hoechstens
        let r = PHAsset.fetchAssets(with: .image, options: o)
        var aus: [StoryMediathekFoto] = []
        aus.reserveCapacity(r.count)
        r.enumerateObjects { a, _, _ in
            let c = a.location?.coordinate
            aus.append(StoryMediathekFoto(kennung: a.localIdentifier, datum: a.creationDate, breite: c?.latitude, laenge: c?.longitude))
        }
        return aus
    }

    nonisolated func photoLibraryDidChange(_ aenderung: PHChange) {
        Task { @MainActor in
            self.stand = MediathekZugriff.stand
            await self.laden()
        }
    }

    /// „Mehr Fotos freigeben“ bei eingeschränktem Zugriff (Apples Auswahl der freigegebenen Fotos)
    func freigabeAendern() {
        guard let v = Self.obersterController() else { return }
        PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: v) { _ in }
    }

    static func obersterController() -> UIViewController? {
        let szene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive } ?? UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        var v = szene?.keyWindow?.rootViewController
        while let p = v?.presentedViewController { v = p }
        return v
    }
}

/// Reiter „Kamera · Mediathek“: Kopfzeile „Mediathek · 1.248 Fotos“ mit Sortier-Kapsel, darunter das Raster
struct StoryMediathekReiter: View {
    let modell: StoryMediathekModell
    /// Rahmen fürs Gruppieren (laufende bzw. zuletzt begonnene eigene Reise), nil = nach Kalendertagen
    let reise: StoryReiseRahmen?
    let kameraDa: Bool
    let kamera: () -> Void
    /// Ausweg ohne Fotozugriff: Apples Auswahl
    let auswahlOeffnen: () -> Void
    let gewaehlt: (StoryMediathekFoto) -> Void
    @AppStorage("rp-story-sort") private var sortierungRoh = StorySortierung.zuletzt.rawValue

    private var sortierung: StorySortierung { StorySortierung(rawValue: sortierungRoh) ?? .zuletzt }
    private var abschnitte: [StoryFotoAbschnitt] {
        StoryFotoAuswahl.abschnitte(modell.fotos, sortierung: sortierung, reise: reise)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if modell.lesbar {
                kopf
                if modell.stand == .limited { eingeschraenkt }
                raster
            } else if modell.geladen {
                ohneZugriff
            } else {
                ProgressView().frame(maxWidth: .infinity).padding(.vertical, 60)
            }
        }
    }

    private var kopf: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("Mediathek").font(.subheadline.weight(.semibold)).foregroundStyle(Farbe.text)
            if modell.geladen {
                Text("\(modell.fotos.count.formatted(.number.locale(Locale(identifier: "de_DE")))) Fotos")
                    .font(.subheadline).foregroundStyle(Farbe.leise)
            }
            Spacer(minLength: 8)
            Menu {
                ForEach(StorySortierung.allCases) { s in
                    // Toggle im Menü: Haken am gewählten Eintrag, Erklärung als Unterzeile (Entwurf 1b)
                    Toggle(isOn: Binding(get: { sortierung == s }, set: { _ in sortierungRoh = s.rawValue })) {
                        Text(s.titel)
                        Text(s.erklaerung)
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.up.arrow.down").fein(12)
                    Text(sortierung.kurz).font(.subheadline.weight(.medium))
                    Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold))
                }
                .foregroundStyle(Farbe.text)
                .padding(.horizontal, 12).frame(height: 32)
                .background(Farbe.feld, in: Capsule())
                .contentShape(Capsule())
            }
            .accessibilityLabel("Sortierung: \(sortierung.titel)")
            .accessibilityIdentifier("story-sortierung")
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
    }

    /// Hinweis bei „Eingeschränkt“: nur freigegebene Fotos sichtbar
    private var eingeschraenkt: some View {
        Button { modell.freigabeAendern() } label: {
            HStack(spacing: 10) {
                Image(systemName: "photo.badge.plus").fein(16).foregroundStyle(Farbe.akzent)
                Text("Du siehst nur freigegebene Fotos").font(.footnote).foregroundStyle(Farbe.leise)
                Spacer(minLength: 4)
                Text("Mehr freigeben").font(.footnote.weight(.semibold)).foregroundStyle(Farbe.akzent)
            }
            .padding(.horizontal, 16).padding(.bottom, 8)
        }
        .buttonStyle(.plain)
    }

    private static let spalten = Array(repeating: GridItem(.flexible(), spacing: 2), count: 3)

    @ViewBuilder private var raster: some View {
        let a = abschnitte
        LazyVGrid(columns: Self.spalten, spacing: 2) {
            if a.isEmpty {
                kameraKachel
            }
            ForEach(Array(a.enumerated()), id: \.element.id) { i, ab in
                Section {
                    if i == 0 { kameraKachel }
                    ForEach(ab.fotos) { f in
                        StoryRasterZelle(quelle: .mediathek(f.foto.kennung), ortName: f.ortName) { gewaehlt(f.foto) }
                    }
                } header: {
                    if !ab.titel.isEmpty { StoryAbschnittKopf(nummer: ab.tagNummer, titel: ab.titel, unter: ab.unter, rechts: "") }
                }
            }
        }
        if modell.geladen && modell.fotos.isEmpty {
            Text(modell.stand == .limited ? "Noch keine Fotos freigegeben." : "Keine Fotos in der Mediathek.")
                .font(.footnote).foregroundStyle(Farbe.leise)
                .frame(maxWidth: .infinity).padding(24)
        }
    }

    /// Kamera-Kachel oben links (wie Instagram): Foto aufnehmen
    private var kameraKachel: some View {
        Button(action: kamera) {
            Farbe.feld
                .aspectRatio(StoryRasterZelle.verhaeltnis, contentMode: .fit)
                .overlay {
                    VStack(spacing: 6) {
                        Image(systemName: "camera").fein(22)
                        Text("Kamera").font(.footnote)
                    }
                    .foregroundStyle(Farbe.text)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!kameraDa)
        .opacity(kameraDa ? 1 : 0.5)
        .accessibilityLabel("Foto aufnehmen")
        .accessibilityIdentifier("story-kamera")
    }

    /// Ohne Fotozugriff: Kamera und Apples Auswahl bleiben, Weg in die Einstellungen
    private var ohneZugriff: some View {
        VStack(spacing: 14) {
            Image(systemName: "photo.on.rectangle").fein(28).foregroundStyle(Farbe.leise)
                .frame(width: 60, height: 60).background(Farbe.feld, in: Circle())
            Text("Kein Zugriff auf deine Mediathek").font(.headline).foregroundStyle(Farbe.text)
            Text("Du kannst trotzdem ein Foto aufnehmen oder einzeln auswählen. Für das Raster erlaubst du den Zugriff in den Einstellungen.")
                .font(.footnote).foregroundStyle(Farbe.leise).multilineTextAlignment(.center)
            HStack(spacing: 10) {
                if kameraDa {
                    Button("Kamera", systemImage: "camera", action: kamera).buttonStyle(.bordered)
                }
                Button("Foto wählen", systemImage: "photo", action: auswahlOeffnen).buttonStyle(.bordered)
            }
            .tint(Farbe.text)
            Button("Einstellungen öffnen") {
                if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) }
            }
            .font(.footnote.weight(.semibold)).tint(Farbe.akzent)
        }
        .padding(.horizontal, 28).padding(.vertical, 36)
        .frame(maxWidth: .infinity)
    }
}

/// Überschrift eines Abschnitts: Tageskreis (Pastellfarbe des Tags), Titel, Unterzeile, rechts z. B. „6 Fotos“
struct StoryAbschnittKopf: View {
    let nummer: Int?
    let titel: String
    let unter: String
    let rechts: String

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            if let nummer { StoryTagKreis(nummer: nummer, groesse: 22) }
            Text(titel).font(.subheadline.weight(.semibold)).foregroundStyle(Farbe.text)
            if !unter.isEmpty { Text(unter).font(.subheadline).foregroundStyle(Farbe.leise).lineLimit(1) }
            Spacer(minLength: 4)
            if !rechts.isEmpty { Text(rechts).font(.footnote).foregroundStyle(Farbe.leise) }
        }
        .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Farbe.grund)
        .accessibilityElement(children: .combine)
    }
}

/// Tageskreis mit Nummer in der Pastellfarbe des Tags (Designsprache „Pastell-Tage“)
struct StoryTagKreis: View {
    let nummer: Int
    var groesse: CGFloat = 22
    var body: some View {
        Text("\(nummer)")
            .font(.system(size: groesse * 0.55, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: groesse, height: groesse)
            .background(Farbe.tag(nummer), in: Circle())
    }
}

/// Eine Kachel im Raster (Hochformat), optional Ortsname unten links
struct StoryRasterZelle: View {
    enum Quelle: Hashable {
        case mediathek(String)
        case reise(reise: String, foto: String)
    }

    static let verhaeltnis: CGFloat = 0.86
    let quelle: Quelle
    let ortName: String?
    let tippen: () -> Void
    @State private var bild: UIImage?

    var body: some View {
        Button(action: tippen) {
            Farbe.feld
                .aspectRatio(Self.verhaeltnis, contentMode: .fit)
                .overlay {
                    switch quelle {
                    case .mediathek:
                        if let bild { Image(uiImage: bild).resizable().scaledToFill() }
                    case let .reise(r, f):
                        FotoFlaeche(quelle: .reise(reise: r, foto: f), kante: 200)
                    }
                }
                .clipped()
                .overlay(alignment: .bottomLeading) {
                    if let ortName {
                        Text(ortName)
                            .font(.system(size: 11, weight: .medium)).foregroundStyle(.white).lineLimit(1)
                            .shadow(color: .black.opacity(0.55), radius: 3, y: 1)
                            .padding(.horizontal, 6).padding(.bottom, 5)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(LinearGradient(colors: [.clear, .black.opacity(0.35)], startPoint: .top, endPoint: .bottom))
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(ortName.map { "Foto, \($0)" } ?? "Foto")
        .accessibilityIdentifier("story-foto")
        .task(id: quelle) {
            if case let .mediathek(k) = quelle { bild = await MediathekDaten.vorschau(k, kante: 360) }
        }
    }
}

/// Reiter „Aus meinen Reisen“ (Entwurf 2): Reise wählen, Tageskapseln, Fotos je Tag
struct StoryReisenReiter: View {
    let ich: String
    let reisen: [ReiseKopf]
    let daten: [String: JSONWert]
    let laedt: Bool
    @Binding var reiseId: String
    let gewaehlt: (ReiseKopf, Sichtbarkeit.ReiseFoto) -> Void
    @State private var tag: String?

    private var reise: ReiseKopf? { reisen.first { $0.id == reiseId } }
    private var heute: String { StoryFotoAuswahl.tagSchluessel(Date()) }

    private var tage: [StoryFotoAuswahl.ReiseTag] {
        guard let r = reise, let d = daten[r.id] else { return [] }
        return StoryFotoAuswahl.reiseTage(Reise(id: r.id, roh: d), fotos: Sichtbarkeit.reiseFotos(d, ich: ich, besitzer: r.besitzer))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let r = reise {
                kopf(r)
                let t = tage
                if laedt && daten[r.id] == nil {
                    ProgressView().frame(maxWidth: .infinity).padding(.vertical, 40)
                } else if t.isEmpty {
                    ContentUnavailableView("Noch keine Fotos in dieser Reise", systemImage: "camera")
                        .padding(.vertical, 20)
                } else {
                    kapseln(t)
                    abschnitte(t)
                }
            } else if laedt {
                ProgressView().frame(maxWidth: .infinity).padding(.vertical, 60)
            } else {
                ContentUnavailableView("Noch keine Reisen", systemImage: "suitcase").padding(.vertical, 20)
            }
        }
        .onChange(of: reiseId) { _, _ in tag = nil }
    }

    private func kopf(_ r: ReiseKopf) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Menu {
                Picker("Reise", selection: $reiseId) {
                    ForEach(reisen) { x in Text(x.name.isEmpty ? "Reise" : x.name).tag(x.id) }
                }
            } label: {
                HStack(spacing: 5) {
                    Text(r.name.isEmpty ? "Reise" : r.name).font(.title3.weight(.semibold)).lineLimit(1)
                    Image(systemName: "chevron.down").font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(Farbe.text)
            }
            .accessibilityIdentifier("story-reise-wahl")
            Spacer(minLength: 8)
            let laeuft = StoryFotoAuswahl.laeuft(r, heute: heute)
            Text([laeuft ? "Laufende Reise" : "", r.start.isEmpty ? "" : Ankuendigen.wann(r.start, r.ende)].filter { !$0.isEmpty }.joined(separator: " · "))
                .font(.footnote).foregroundStyle(Farbe.leise).lineLimit(1)
        }
        .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 6)
    }

    /// Tageskapseln „Alle Tage“ · „3 Sa 19.“ … (seitlich wischen, nativ, BEWEGUNG 6 Nr. 8)
    private func kapseln(_ t: [StoryFotoAuswahl.ReiseTag]) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                kapsel(nil, "Alle Tage", an: tag == nil) { tag = nil }
                ForEach(t) { x in
                    kapsel(x.tag?.nummer, x.tag.map { StoryFotoAuswahl.kapselDatum($0.schluessel) } ?? "Ohne Tag", an: tag == x.id) { tag = x.id }
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 6)
        }
        .scrollGrundAus()
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: tag)
    }

    private func kapsel(_ nummer: Int?, _ text: String, an: Bool, tun: @escaping () -> Void) -> some View {
        Button(action: tun) {
            HStack(spacing: 6) {
                if let nummer { StoryTagKreis(nummer: nummer, groesse: 20) }
                Text(text).font(.subheadline.weight(an ? .semibold : .regular))
            }
            .foregroundStyle(Farbe.text)
            .padding(.leading, nummer == nil ? 14 : 6).padding(.trailing, 14).frame(height: 36)
            .background(Farbe.feld, in: Capsule())
            .overlay(Capsule().stroke(an ? Farbe.akzent : .clear, lineWidth: 1.5))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(an ? .isSelected : [])
        .accessibilityIdentifier("story-tag-kapsel")
    }

    @ViewBuilder private func abschnitte(_ t: [StoryFotoAuswahl.ReiseTag]) -> some View {
        let sichtbar = tag == nil ? t : t.filter { $0.id == tag }
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 3), spacing: 2) {
            ForEach(sichtbar) { x in
                Section {
                    ForEach(x.fotos) { f in
                        StoryRasterZelle(quelle: .reise(reise: reiseId, foto: f.foto), ortName: f.name) {
                            if let r = reise { gewaehlt(r, f) }
                        }
                    }
                } header: {
                    StoryAbschnittKopf(nummer: x.tag?.nummer, titel: x.titel, unter: x.datum,
                                       rechts: x.fotos.count == 1 ? "1 Foto" : "\(x.fotos.count) Fotos")
                }
            }
        }
        if let x = sichtbar.first, tag != nil {
            Text(x.tag.map { "Alle \(x.fotos.count) Fotos von Tag \($0.nummer)" } ?? "Alle Fotos ohne Tag")
                .font(.footnote).foregroundStyle(Farbe.leise)
                .frame(maxWidth: .infinity).padding(.vertical, 18)
        }
    }
}
