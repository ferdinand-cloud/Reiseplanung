import Foundation
import FirebaseFirestore
import YovamoKern

/// Die eine Stelle, an der die App Reisen schreibt (docs/DATENMODELL.md › „Reise schreiben ohne eigenen Filter“):
/// Transaktion liest `trips/{id}` und `priv/data`, führt die eigene Änderung per Dreiwege-Abgleich mit dem Server-Stand
/// zusammen und schreibt NUR `priv/data` (`json` = volle Reise, `updatedAt` größer als beide). Den öffentlichen Teil und
/// die Freigaben für Beobachter schreibt der Server (`pubSchreiben`). Nie `trips/json`, nie `share/…`.
enum ReiseSpeicher {
    /// Schalter für alle Schreibfunktionen (erst nach Abstimmung mit dem Haupt-Thread an)
    static let freigegeben = true

    /// `basis` = Stand, den die Seite gezeigt hat; `lokal` = Stand mit der Änderung. Liefert den gespeicherten Stand.
    nonisolated static func speichern(id: String, basis: JSONWert, lokal: JSONWert, heute: String, minutenOst: Int) async throws -> JSONWert {
        try Beispielschutz.pruefen()
        let text: String = try await withCheckedThrowingContinuation { (fort: CheckedContinuation<String, Error>) in
            let db = Firestore.firestore()   // im Rumpf dieselbe Datenbank, auch wenn inzwischen der Rundgang offen ist
            db.runTransaction({ (tx, fehler) -> Any? in
                let ref = db.collection("trips").document(id)
                let privRef = ref.collection("priv").document("data")
                do {
                    let reise = try tx.getDocument(ref)
                    let priv = try tx.getDocument(privRef)
                    guard reise.exists, let d = reise.data(), (d["deleted"] as? Bool) != true else {
                        fehler?.pointee = ReiseSchreibFehler.nichtGefunden as NSError
                        return nil
                    }
                    let p = priv.data()
                    let reiseZeit = (d["updatedAt"] as? NSNumber)?.doubleValue ?? 0
                    let privZeit = (p?["updatedAt"] as? NSNumber)?.doubleValue ?? 0
                    guard let fern = ReiseAbgleich.fernStand(
                        oeffentlich: (d["json"] as? String).flatMap { try? JSONWert(jsonText: $0) }, oeffentlichZeit: reiseZeit,
                        privat: (p?["json"] as? String).flatMap { try? JSONWert(jsonText: $0) }, privatZeit: privZeit,
                        privatDa: priv.exists)
                    else {
                        fehler?.pointee = ReiseSchreibFehler.standUnklar as NSError
                        return nil
                    }
                    let jetzt = Date().timeIntervalSince1970 * 1000
                    var l = lokal
                    if case .objekt(var o) = l { o["updatedAt"] = .zahl(jetzt); l = .objekt(o) }
                    var m = ReiseAbgleich.dreiwege(basis: basis, lokal: l, fern: fern)
                    m = try ReiseGroesse.geprueft(ReiseAbgleich.mitOrtszeit(m, heute: heute, minutenOst: minutenOst))   // D1: zu groß → klare Meldung
                    let zeit = ReiseAbgleich.zeitstempel(jetzt: jetzt, reise: reiseZeit, privat: privZeit)
                    if case .objekt(var o) = m { o["updatedAt"] = .zahl(zeit); m = .objekt(o) }
                    let json = try m.jsonText()
                    tx.setData(["json": json, "updatedAt": Int64(sicher: zeit)], forDocument: privRef)
                    return json
                } catch {
                    fehler?.pointee = error as NSError
                    return nil
                }
            }, completion: { ergebnis, f in
                if let f { fort.resume(throwing: f) }
                else if let s = ergebnis as? String { fort.resume(returning: s) }
                else { fort.resume(throwing: ReiseSchreibFehler.unbekannt) }
            })
        }
        return try JSONWert(jsonText: text)
    }

    /// Neue Reise (Vertrag Punkt 2): erst `trips/{id}` mit Kurzfassung und Personen, dann `priv/data` mit größerem `updatedAt`.
    /// Den öffentlichen Teil schreibt danach der Server.
    nonisolated static func anlegen(_ roh: JSONWert, uid: String, mail: String, heute: String, minutenOst: Int) async throws -> String {
        try Beispielschutz.pruefen()
        guard let id = roh["id"]?.text, !id.isEmpty, !uid.isEmpty else { throw ReiseSchreibFehler.unbekannt }
        let ref = Firestore.firestore().collection("trips").document(id)
        let jetzt = Int64(Date().timeIntervalSince1970 * 1000)
        let kurz: [String: Any] = [
            "json": try ReiseAnlegen.kurzJSON(roh).jsonText(),
            "deleted": false, "updatedAt": jetzt, "name": roh["name"]?.text ?? "",
            "owner": uid, "members": [uid], "memberEmails": [uid: mail.lowercased()], "invites": [String]()
        ]
        var voll = ReiseAbgleich.mitOrtszeit(roh, heute: heute, minutenOst: minutenOst)
        if case .objekt(var o) = voll { o["updatedAt"] = .zahl(Double(jetzt + 1)); voll = .objekt(o) }
        let privat: [String: Any] = ["json": try voll.jsonText(), "updatedAt": jetzt + 1]
        // Beide Teile gleich nacheinander vormerken (Firestore sendet sie in dieser Reihenfolge) und erst dann warten: Wer nach dem
        // ersten Teil wartet, verliert ohne Netz oder beim Beenden den zweiten – die Reise stünde dann ohne Ziele und Orte da.
        let ohneNetz = await !Netz.shared.online
        try await withCheckedThrowingContinuation { (fort: CheckedContinuation<Void, Error>) in
            ref.setData(kurz, completion: nil)
            if ohneNetz {   // liegt auf dem Gerät und wird später gesendet; auf die Antwort zu warten hieße „Wird angelegt …“ ohne Ende
                ref.collection("priv").document("data").setData(privat, completion: nil)
                fort.resume()
            } else {
                ref.collection("priv").document("data").setData(privat) { f in
                    if let f { fort.resume(throwing: f) } else { fort.resume() }
                }
            }
        }
        return id
    }
}

extension ReiseModell {
    /// Änderung sofort zeigen und speichern; bei Fehler zurück zum vorigen Stand. Liefert eine Fehlermeldung oder nil.
    @discardableResult
    func aendern(_ a: ReiseAenderung) async -> String? {
        let ende = speicherReihe()
        await ende.vorher?.value
        defer { ende.fertig() }
        return await aendernJetzt(a)
    }

    /// In die Reihe der Speichervorgänge stellen: `vorher` abwarten, danach `fertig()` aufrufen
    func speicherReihe() -> (vorher: Task<Void, Never>?, fertig: () -> Void) {
        let vorher = speicherKette
        let (strom, fortsetzung) = AsyncStream<Void>.makeStream()
        speicherKette = Task { for await _ in strom {} }
        return (vorher, { fortsetzung.finish() })
    }

    private func aendernJetzt(_ a: ReiseAenderung) async -> String? {
        if vorschau, let r = reise {
            if let f = ReiseBearbeiten.fehler(a, in: r.roh) { return f }
            zeigen(a.anwenden(auf: r.roh))
            return nil
        }
        guard ReiseSpeicher.freigegeben, darfSchreiben, let r = reise else { return "Ändern geht nur für Mitreisende." }
        let basis = r.roh
        if let f = ReiseBearbeiten.fehler(a, in: basis) { return f }
        let lokal = Nachtragen.freigabeBehalten(Aktivitaeten.erfassen(basis: basis, neu: a.anwenden(auf: basis), ich: ich, jetzt: Date().timeIntervalSince1970 * 1000), uid: ich)
        guard lokal != basis else { return nil }
        zeigen(lokal)
        do {
            let m = try await ReiseSpeicher.speichern(id: r.id, basis: basis, lokal: lokal, heute: heuteSchluessel(),
                                                      minutenOst: TimeZone.current.secondsFromGMT() / 60)
            zeigen(m)
            return nil
        } catch {
            zuruecknehmen(basis)
            return (error as? LocalizedError)?.errorDescription ?? "Speichern hat nicht geklappt (\((error as NSError).code))."
        }
    }
}
