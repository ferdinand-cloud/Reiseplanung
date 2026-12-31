import Foundation
import Observation
import SwiftUI
import FirebaseFirestore
import FirebaseStorage
import YovamoKern

// Zuständig: Thread „Kosten mit Mitreisenden abrechnen“ (19.12.2026, Zweig iphone/abrechnung).
// Abrechnung je Reise wie die Web-App (09p-abrechnung.js, Entwurf A „Ruhige Inseln“): `trips/{reise}/kosten` live lesen,
// Ausgaben/Zahlungen/Einstellungen schreiben (Regeln (26)). Rechnen im Kern (`Abrechnung`). Beobachter sehen nichts.

@MainActor
@Observable
final class AbrechnungModell {
    private(set) var eintraege: [Abrechnung.Eintrag] = []
    private(set) var konfig = Abrechnung.Konfig()
    private(set) var geladen = false
    private(set) var fehler: String?
    var meldung: String?

    @ObservationIgnored private var horcher: ListenerRegistration?
    @ObservationIgnored private(set) var reise = ""
    @ObservationIgnored private(set) var ich = ""
    /// Personen der Reise (aus `ReiseModell.personen`)
    var personenDaten = ReiseModell.Personen()

    func starten(reise: String, ich: String) {
        guard reise != self.reise || horcher == nil else { return }
        stoppen()
        self.reise = reise
        self.ich = ich
        if Beispielschutz.an {   // Rundgang: Beispielausgaben, Änderungen nur im Speicher (`lokal`)
            eintraege = BeispielNewYork.ausgaben(jetzt: Date().timeIntervalSince1970 * 1000)
            konfig = BeispielNewYork.abrechnung
            geladen = true
            return
        }
        guard FirebaseStart.an, !reise.isEmpty else { geladen = true; return }
        horcher = Firestore.firestore().collection("trips").document(reise).collection("kosten")
            .dauerhaft { [weak self] q, f in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if f != nil { self.fehler = "Abrechnung konnte nicht geladen werden."; self.geladen = true; return }
                    var es: [Abrechnung.Eintrag] = []
                    var k = Abrechnung.Konfig()
                    for d in q?.documents ?? [] {
                        if d.documentID == "_cfg" { k = Abrechnung.Konfig(felder: d.data()) }
                        else if let e = Abrechnung.Eintrag(id: d.documentID, felder: d.data()) { es.append(e) }
                    }
                    withAnimation(.smooth(duration: 0.3)) {
                        self.eintraege = es
                        if self.konfig != k { self.konfig = k }
                    }
                    self.fehler = nil
                    self.geladen = true
                }
            }
    }

    func stoppen() {
        horcher?.remove()
        horcher = nil
    }

    // MARK: Personen

    /// Mitreisende ohne Beobachter (ich immer dabei), dann Gäste nach id – wie `kstPeople`
    var personen: [String] {
        let p = personenDaten
        var us = p.mitglieder.isEmpty ? [ich] : p.mitglieder.filter { !p.beobachter.contains($0) }
        if !us.contains(ich) { us.insert(ich, at: 0) }
        return us + konfig.gaeste.keys.sorted()
    }

    func name(_ p: String) -> String {
        if p == ich { return "Du" }
        if let g = konfig.gaeste[p] { return g.isEmpty ? "Gast" : g }
        let n = ProfilLader.shared.name(p)
        return n.isEmpty ? "Mitreisende/r" : n
    }

    func istGast(_ p: String) -> Bool { konfig.gaeste[p] != nil }

    /// Admins und Besitzer (abschließen, alles ändern)
    var admin: Bool { personenDaten.besitzer == ich || personenDaten.admins.contains(ich) || personenDaten.besitzer.isEmpty }

    func darfAendern(_ e: Abrechnung.Eintrag?) -> Bool {
        !konfig.zu && (e == nil || e?.von == ich || admin)
    }

    // MARK: Rechnen

    var ausgaben: [Abrechnung.Eintrag] { eintraege.filter { !$0.zahlung } }
    var zahlungen: [Abrechnung.Eintrag] { eintraege.filter(\.zahlung).sorted { $0.datum > $1.datum } }
    var stand: Abrechnung.Stand { Abrechnung.stand(eintraege, personen: personen, konfig: konfig, ich: ich) }
    var fehlendeKurse: [String] { Abrechnung.fehlendeKurse(eintraege, konfig: konfig) }

    func aufteilen(betrag: Int, teilnehmer: [String], art: Abrechnung.Art, werte: [String: Double], zahler: String) -> Abrechnung.Ergebnis {
        // Namen vorher auflösen: der Kern ruft die Funktion außerhalb des MainActor-Kontexts auf
        let namen = Dictionary(teilnehmer.map { ($0, name($0)) }, uniquingKeysWith: { a, _ in a })
        return Abrechnung.aufteilen(betrag: betrag, teilnehmer: teilnehmer, art: art, werte: werte, zahler: zahler,
                                    name: { namen[$0] ?? $0 })
    }

    // MARK: Schreiben

    private var sammlung: CollectionReference? {
        guard FirebaseStart.an, !reise.isEmpty else { return nil }
        return Firestore.firestore().collection("trips").document(reise).collection("kosten")
    }

    /// Ausgabe speichern, neue Belege vorher hochladen (Storage `trips/{reise}/belege/{id}_{n}`, `customMetadata.by`)
    func speichern(_ e: Abrechnung.Eintrag, neu: Bool, neueBelege: [Data], entfernteBelege: [String]) async -> Bool {
        guard let s = sammlung else { lokal(e); return true }
        var e = e
        if !neueBelege.isEmpty, !Netz.shared.online {
            meldung = "Belegfotos brauchen Internet. Speichere die Ausgabe ohne Foto oder versuch es später."
            return false
        }
        do {
            for (i, jpeg) in neueBelege.enumerated() where e.belege.count < 5 {
                let n = "\(e.id)_\(String(Abrechnung.jetztMs(), radix: 36))\(i)"
                let m = StorageMetadata()
                m.contentType = "image/jpeg"
                m.customMetadata = ["by": ich]
                _ = try await Storage.storage().reference(withPath: "trips/\(reise)/belege/\(n)").putDataAsync(jpeg, metadata: m)
                e.belege.append(n)
            }
            let felder = e.felder(ich: ich, geaendert: neu ? nil : Abrechnung.jetztMs()), ref = s.document(e.id)
            guard await weiter("Nicht gespeichert", { ref.setData(felder, completion: $0) }) else { return false }
            belegeLoeschen(entfernteBelege)
            return true
        } catch {
            meldung = "Nicht gespeichert: \(error.localizedDescription)"
            return false
        }
    }

    func loeschen(_ e: Abrechnung.Eintrag) async {
        guard let s = sammlung else { eintraege.removeAll { $0.id == e.id }; return }
        let ref = s.document(e.id)
        if await weiter("Nicht gelöscht", { ref.delete(completion: $0) }) { belegeLoeschen(e.belege) }
    }

    /// Firestore bestätigt erst, wenn der Server antwortet: Ohne Netz drehte „Speichert …“ ohne Ende (Web `kstWeiter`, 31.12.2026).
    /// Der Eintrag steht sofort in Anzeige und Warteschlange, darum höchstens 2,5 s warten, ohne Netz gar nicht.
    /// Kommt später doch eine Ablehnung, erscheint sie als Meldung.
    private func weiter(_ fehlertext: String, _ schreiben: (@escaping @Sendable (Error?) -> Void) -> Void) async -> Bool {
        let b = Antwort()
        schreiben { f in
            let text = f?.localizedDescription
            Task { @MainActor [weak self] in
                b.da = true
                b.fehler = text
                if let text { self?.meldung = "\(fehlertext): \(text)" }
            }
        }
        let bis = Date().addingTimeInterval(Netz.shared.online ? 2.5 : 0)
        while !b.da, Date() < bis { try? await Task.sleep(for: .milliseconds(40)) }
        return b.fehler == nil
    }

    private final class Antwort {
        var da = false
        var fehler: String?
    }

    private func belegeLoeschen(_ l: [String]) {
        let r = reise
        guard !Beispielschutz.an, !l.isEmpty else { return }
        Task { for f in l { try? await Storage.storage().reference(withPath: "trips/\(r)/belege/\(f)").delete() } }
    }

    /// Zahlungen abhaken (`art:'z'` in Reisewährung) – wie `kstPaid`
    func bezahlt(_ liste: [Abrechnung.Ueberweisung]) async -> Bool {
        let jetzt = Abrechnung.jetztMs()
        let heute = Abrechnung.mittagMs(Date())
        let es = liste.enumerated().map { i, u in
            Abrechnung.Eintrag(id: Abrechnung.neueId() + "\(i)", zahlung: true, betrag: u.cent, waehrung: konfig.waehrung,
                               zahler: u.von, an: u.an, datum: heute, von: ich, angelegt: jetzt)
        }
        guard let s = sammlung else { es.forEach(lokal); return true }
        for e in es {
            let felder = e.felder(ich: ich, geaendert: nil), ref = s.document(e.id)
            guard await weiter("Nicht gespeichert", { ref.setData(felder, completion: $0) }) else { return false }
        }
        return true
    }

    /// Einstellungen schreiben: nur das Geänderte gegenüber `basis` (Stand beim Öffnen, sonst der jetzige), wie `kstCfgPatch`
    func konfigSpeichern(_ k: Abrechnung.Konfig, basis: Abrechnung.Konfig? = nil) async -> Bool {
        guard let s = sammlung else { konfig = k; return true }
        var felder = k.aenderungen(gegen: basis ?? konfig, weg: FieldValue.delete())
        guard !felder.isEmpty else { return true }
        if felder["kw"] == nil, konfig == Abrechnung.Konfig() { felder["kw"] = k.waehrung }   // noch keine Einstellungen gespeichert
        let ref = s.document("_cfg"), neu = felder
        return await weiter("Nicht gespeichert", { ref.setData(neu, merge: true, completion: $0) })
    }

    func abschliessen(_ an: Bool) async {
        var k = konfig
        k.zu = an
        k.zuVon = an ? ich : ""
        k.zuAm = an ? Abrechnung.jetztMs() : 0
        _ = await konfigSpeichern(k)
    }

    /// ohne Firebase (Vorschau): nur im Speicher
    private func lokal(_ e: Abrechnung.Eintrag) {
        eintraege.removeAll { $0.id == e.id }
        eintraege.append(e)
    }
}
