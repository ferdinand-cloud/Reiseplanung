import Foundation
import Observation
import SwiftUI
import FirebaseFirestore
import YovamoKern

/// Eine Reise live lesen: `trips/{id}` plus `priv/data` (Mitreisende) bzw. `share/{uid}` (Beobachter).
/// Welche Fassung gilt, entscheidet `ReiseQuelle` im Kern (wie die Web-App). Nur lesen.
@Observable
final class ReiseModell {
    private(set) var reise: Reise?
    private(set) var laedt = true
    private(set) var fehler: String?
    /// Personen aus dem Reise-Dokument (für Reise-Einstellungen)
    private(set) var personen = Personen()

    struct Personen: Equatable {
        var besitzer = ""
        var mitglieder: [String] = []
        var beobachter: [String] = []
        var admins: [String] = []
        var einladungen: [String] = []
        var beobachterEinladungen: [String] = []
        var emails: [String: String] = [:]
        /// Schlüssel des Links zum Mitverfolgen (`trips/{id}.vlink`, leer = aus)
        var vlink = ""
    }

    // nonisolated(unsafe): nur auf dem Haupt-Thread geändert; deinit entfernt die Horcher, wenn die Seite den Stapel verlässt
    @ObservationIgnored nonisolated(unsafe) private var horcher: [ListenerRegistration] = []
    @ObservationIgnored private var oeffentlich: JSONWert?
    @ObservationIgnored private var oeffentlichZeit: Double = 0
    @ObservationIgnored private var zusatz: JSONWert?
    @ObservationIgnored private var zusatzZeit: Double = 0
    @ObservationIgnored private var zusatzDa = false
    @ObservationIgnored private var beobachter = false
    @ObservationIgnored private var id = ""
    /// Speichervorgänge nacheinander (jede Änderung baut auf der vorigen auf)
    @ObservationIgnored var speicherKette: Task<Void, Never>?
    /// angemeldete Person (für Bewertung je Person)
    private(set) var ich = ""
    /// gerade verlassen: Seite zeigt nur noch den Hinweis
    var verlassen = false

    deinit { horcher.forEach { $0.remove() } }

    func starten(id: String, uid: String, beobachter: Bool) {
        // läuft schon für diese Reise (z. B. Rückkehr aus Planer/Tagesplan): nicht neu verbinden
        if id == self.id && beobachter == self.beobachter && !horcher.isEmpty { return }
        stoppen()
        self.id = id
        // beobachtete Werte nur bei echter Änderung setzen: jedes Setzen meldet eine Änderung und zeichnet Beobachter neu
        if self.ich != uid { self.ich = uid }
        self.beobachter = beobachter
        // Ohne Firebase (Vorschau/Oberflächentest) stürzt Firestore.firestore() ab: nichts laden (Fehler 20.12.2026)
        guard FirebaseStart.an, Kennung.gueltig(id) else { if laedt { laedt = false }; return }
        laedt = true
        let ref = Firestore.firestore().collection("trips").document(id)
        horcher.append(ref.dauerhaft { [weak self] s, f in
            MainActor.assumeIsolated {
                guard let self else { return }
                if let f { self.fehlerSetzen(f); return }
                let d = s?.data() ?? [:]
                self.personen = Personen(
                    besitzer: d["owner"] as? String ?? "",
                    mitglieder: d["members"] as? [String] ?? [],
                    beobachter: d["viewers"] as? [String] ?? [],
                    admins: d["admins"] as? [String] ?? [],
                    einladungen: d["invites"] as? [String] ?? [],
                    beobachterEinladungen: d["viewInvites"] as? [String] ?? [],
                    emails: d["memberEmails"] as? [String: String] ?? [:],
                    vlink: d["vlink"] as? String ?? "")
                self.oeffentlich = (d["json"] as? String).flatMap { try? JSONWert(jsonText: $0) }
                self.oeffentlichZeit = (d["updatedAt"] as? NSNumber)?.doubleValue ?? 0
                self.zusammensetzen()
            }
        })
        let zusatzRef = beobachter ? ref.collection("share").document(uid) : ref.collection("priv").document("data")
        horcher.append(zusatzRef.dauerhaft { [weak self] s, f in
            MainActor.assumeIsolated {
                guard let self else { return }
                // Als Mitreisende: ein Lesefehler nimmt den schon geladenen privaten Teil nicht weg, der Horcher meldet sich neu an
                if f != nil, self.zusatzDa, !self.beobachter { return }
                // Fehlt die Freigabe oder ist sie nicht lesbar, gilt der öffentliche Stand
                let d = f == nil ? (s?.data() ?? [:]) : [:]
                self.zusatz = (d["json"] as? String).flatMap { try? JSONWert(jsonText: $0) }
                self.zusatzZeit = (d["updatedAt"] as? NSNumber)?.doubleValue ?? 0
                self.zusatzDa = true
                self.zusammensetzen()
            }
        })
    }

    /// Mitreisende dürfen schreiben, Beobachter nie
    var darfSchreiben: Bool { !beobachter && !id.isEmpty }
    /// Name ändern dürfen Besitzer und Admins (`canManage`)
    var darfVerwalten: Bool { darfSchreiben && (personen.besitzer == ich || personen.admins.contains(ich)) }

    /// Stand sofort zeigen (eigene Änderung bzw. Rücksprung); der Horcher bringt danach den Server-Stand
    func zeigen(_ roh: JSONWert) {
        guard !id.isEmpty else { return }
        setzen(roh)
    }

    /// Speichern gescheitert: zurück auf den letzten Server-Stand. Nicht auf den Stand vor der eigenen Änderung – kam währenddessen eine
    /// Änderung von Mitreisenden an, verschwände sie sonst wieder, bis die nächste kommt
    func zuruecknehmen(_ basis: JSONWert) {
        guard !id.isEmpty else { return }
        let neuer = max(oeffentlichZeit, zusatzZeit) > basis["updatedAt"]?.zahl ?? 0
        if neuer, zusatzDa, oeffentlich != nil { zusammensetzen() } else { setzen(basis) }
    }

    /// Neuen Stand übernehmen. Gleicher Stand: nichts tun (kein neues Zeichnen). Geänderter Stand derselben Reise: mit Animation,
    /// damit Listen Zeilen einblenden, verschieben und entfernen statt zu springen. Die Änderungen kommen aus `Task`s
    /// (Speichern) bzw. Firestore-Horchern – ein `withAnimation` beim Antippen erreicht sie nicht (Fehler 16.12.2026).
    private func setzen(_ roh: JSONWert) {
        if let alt = reise, alt.id == id {
            guard alt.roh != roh else { return }
            withAnimation(.smooth(duration: 0.32)) { reise = Reise(id: id, roh: roh) }
        } else {
            reise = Reise(id: id, roh: roh)
        }
    }

    /// Vorschau ohne Firebase (Startargument „-vorschau“, Bildvergleich mit der Web-App): Reise fest, Änderungen nur lokal
    @ObservationIgnored private(set) var vorschau = false
    /// und Beispielreise im Rundgang (`kopf`: Personen und Rolle wie im Reise-Dokument)
    func vorschauStarten(_ r: Reise, ich uid: String, kopf: ReiseKopf? = nil) {
        stoppen()
        id = r.id; ich = uid; beobachter = kopf?.istBeobachter(uid) ?? false; vorschau = true
        personen = Personen(besitzer: kopf?.besitzer ?? uid, mitglieder: kopf?.mitglieder ?? [uid], beobachter: kopf?.beobachter ?? [])
        reise = r; laedt = false; fehler = nil
    }

    func stoppen() {
        horcher.forEach { $0.remove() }
        horcher = []
        oeffentlich = nil
        zusatz = nil
        zusatzDa = false
    }

    private func zusammensetzen() {
        // erst zeigen, wenn beide Teile da sind (sonst blitzt der Stand ohne Privates kurz auf)
        guard zusatzDa, let pub = oeffentlich else { return }
        let roh = beobachter
            ? ReiseQuelle.fuerBeobachter(oeffentlich: pub, freigabe: zusatz)
            : ReiseQuelle.fuerMitreisende(oeffentlich: pub, oeffentlichGeaendert: oeffentlichZeit,
                                          privat: zusatz, privatGeaendert: zusatzZeit)
        setzen(roh)
        fehler = nil
        laedt = false
    }

    private func fehlerSetzen(_ f: Error) {
        fehler = "Reise konnte nicht geladen werden (\((f as NSError).code))."
        laedt = false
    }
}
