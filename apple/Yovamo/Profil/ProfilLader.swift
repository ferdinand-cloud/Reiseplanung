import SwiftUI
import Observation
import FirebaseFirestore
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“. Gemeinsam benutzt (auch Chat):
// ProfilLader.shared.profil(uid) / .name(uid), ProfilBild(uid:groesse:), ProfilName(uid:).
// Wie die Web-App (`pfWatch`, 08e-profil-live.js): `profiles/{uid}` live, solange es gebraucht wird (höchstens 80 zugleich),
// damit neue Profilbilder und Namen ohne Neuladen überall erscheinen (Regel live-aktualisierung).

/// Öffentliches Profil `profiles/{uid}` (docs/DATENMODELL.md › Personen)
nonisolated struct Profil: Equatable, Sendable {
    var name: String = ""
    var nameKlein: String = ""
    /// Profilbild: neu `st:profiles/{uid}/av_…` (Storage, Feld `photoSt`, hat Vorrang), alt Base64 (`data:image/…`, Feld `photo`)
    var bild: String?
    var creator = false
    /// Beispielkonto ohne Anmeldung (`demo`, tools/demo-konten, 20.12.2026): Kopf zeigt „Beispielkonto“ statt „Creator“
    var demo = false
    var versteckt = false
    var geloescht = false
    var bio: String?
    /// Zahl der Freunde, die die Person selbst einträgt (`nFr`), die Liste bleibt privat
    var freunde: Int?
    /// Kontakt-Einstellungen `pv.msg`/`pv.inv`: „f“ Freunde, „a“ Alle
    var kontakt: [String: String] = [:]

    init() {}

    init(felder v: [String: Any]) {
        name = v["name"] as? String ?? ""
        nameKlein = v["nameLower"] as? String ?? ""
        let st = v["photoSt"] as? String ?? ""
        let p = st.hasPrefix("st:") ? st : (v["photo"] as? String ?? "")
        bild = p.isEmpty ? nil : p
        creator = v["creator"] as? Bool == true
        demo = v["demo"] as? Bool == true
        versteckt = v["hide"] as? Bool == true
        geloescht = v["deleted"] as? Bool == true
        let b = (v["bio"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        bio = b.isEmpty ? nil : b
        freunde = (v["nFr"] as? NSNumber)?.intValue
        if let pv = v["pv"] as? [String: Any] {
            for k in ["msg", "inv"] { if let x = pv[k] as? String { kontakt[k] = x } }
        }
    }
}

@MainActor
@Observable
final class ProfilLader {
    static let shared = ProfilLader()

    private(set) var profile: [String: Profil] = [:]
    @ObservationIgnored private var horcher: [String: ListenerRegistration] = [:]
    @ObservationIgnored private var zuletzt: [String: Int] = [:]
    @ObservationIgnored private var zaehler = 0
    @ObservationIgnored private var gesperrtBis: [String: Date] = [:]
    private let hoechstens = 80

    private init() {}

    /// Profil (startet das Beobachten beim ersten Aufruf). nil = noch nicht geladen oder es gibt keins.
    /// Vorschau ohne Firebase (Bildvergleich): Profil fest setzen
    func vorschau(_ uid: String, _ p: Profil) { profile[uid] = p }

    func profil(_ uid: String) -> Profil? {
        beobachten(uid)
        return profile[uid]
    }

    /// Anzeigename; gelöschte Konten heißen „Gelöschter Nutzer“ (Konto löschen, 28.10.2026)
    func name(_ uid: String) -> String {
        guard let p = profil(uid) else { return "" }
        if p.geloescht { return "Gelöschter Nutzer" }
        return p.name
    }

    func beobachten(_ uid: String) {
        guard Kennung.gueltig(uid), uid != "_", FirebaseStart.an else { return }
        zaehler += 1
        zuletzt[uid] = zaehler
        guard horcher[uid] == nil, Date() >= gesperrtBis[uid] ?? .distantPast else { return }
        horcher[uid] = Firestore.firestore().collection("profiles").document(uid)
            .addSnapshotListener { [weak self] d, _ in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    // Ein Horcher ist nach einem Fehler tot (z. B. blockiert): Platz freigeben, frühestens nach 1 Minute neu versuchen
                    guard let d else {
                        self.horcher[uid]?.remove()
                        self.horcher[uid] = nil
                        self.gesperrtBis[uid] = Date().addingTimeInterval(60)
                        return
                    }
                    let neu = d.exists ? Profil(felder: d.data() ?? [:]) : Profil()
                    if self.profile[uid] != neu { self.profile[uid] = neu }
                }
            }
        kuerzen()
    }

    /// Älteste Zuhörer beenden, wenn zu viele offen sind (wie `pfTrim`)
    private func kuerzen() {
        guard horcher.count > hoechstens else { return }
        let alt = horcher.keys.sorted { (zuletzt[$0] ?? 0) < (zuletzt[$1] ?? 0) }.prefix(horcher.count - hoechstens)
        for u in alt {
            horcher[u]?.remove()
            horcher[u] = nil
        }
    }

    /// Beim Abmelden alles beenden
    func allesStoppen() {
        horcher.values.forEach { $0.remove() }
        horcher = [:]
        gesperrtBis = [:]
        profile = [:]
    }
}

/// Runder Profilkreis: Bild oder Anfangsbuchstabe auf festem, gedämpftem Farbton je Person (`chAv`/`chHue`)
struct ProfilBild: View {
    let uid: String
    var groesse: CGFloat = 32

    var body: some View {
        let p = ProfilLader.shared.profil(uid)
        ZStack {
            Circle().fill(LinearGradient(colors: [Self.ton(uid, s: 0.28, l: 0.66), Self.ton(uid, s: 0.25, l: 0.50)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            Text(String((p?.name.first ?? "?")).uppercased())
                .font(.system(size: groesse * 0.42, weight: .semibold))
                .foregroundStyle(.white)
            if let b = p?.bild, p?.geloescht != true {
                FotoFlaeche(quelle: .daten(b), kante: groesse)
            }
        }
        .frame(width: groesse, height: groesse)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }

    /// FNV-1a über die uid → Farbton wie `chHue` in der Web-App (gleiche Person = gleiche Farbe auf beiden Apps)
    static func farbton(_ uid: String) -> Double {
        var h: UInt32 = 2166136261
        for c in uid.utf16 { h = (h ^ UInt32(c)) &* 16777619 }
        let x = (Double(h % 997) * 137.508).rounded()
        return x.truncatingRemainder(dividingBy: 360)
    }

    /// HSL → Farbe
    static func ton(_ uid: String, s: Double, l: Double) -> Color {
        let h = farbton(uid) / 360
        let c = (1 - abs(2 * l - 1)) * s
        let v = l + c / 2
        let sv = v == 0 ? 0 : 2 * (1 - l / v)
        return Color(hue: h, saturation: sv, brightness: v)
    }
}

/// Name der Person, aktualisiert sich selbst
struct ProfilName: View {
    let uid: String
    var body: some View { Text(ProfilLader.shared.name(uid)) }
}
