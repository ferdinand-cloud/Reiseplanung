import Foundation

// Senden im Chat wie die Web-App (08-chat.js `chSend`/`chCommit`/`chDocSet`, `chReText`, `vrWave`, `vrFmt`).
// Baut nur die Felder; geschrieben wird in der App. Vertrag: docs/DATENMODELL.md › Chat.
// Freigabe Ferdinand 13.12.2026 (Entscheidungskarte „Ja, alles inkl. Fotos/Sprache“).
public enum ChatSenden {
    /// höchstens so viele Zeichen je Nachricht (wie die Web-App)
    public static let textMax = 4000
    /// Vorschau `last.t` und Zitate höchstens 140 Zeichen
    public static let vorschauMax = 140
    /// Tippt-Anzeige: höchstens alle 4 s schreiben
    public static let tippenAbstand: Int64 = 4000
    /// höchstens so viele Fotos auf einmal (CHALMAX)
    public static let albumMax = 10

    /// Gesamtfortschritt eines Albums beim Hochladen: Anteile je Datei (0…1), gewichtet nach Größe (WhatsApp-Ladekreis)
    public static func fortschritt(_ anteile: [Double], gewichte: [Int]) -> Double {
        guard !anteile.isEmpty, anteile.count == gewichte.count else { return 0 }
        let summe = gewichte.reduce(0) { $0 + max(0, $1) }
        guard summe > 0 else { return anteile.reduce(0, +) / Double(anteile.count) }
        var gesamt = 0.0
        for (a, g) in zip(anteile, gewichte) { gesamt += min(1, max(0, a)) * Double(max(0, g)) }
        return gesamt / Double(summe)
    }

    /// Kurztext einer Nachricht für Zitat und Vorschau (`chReText`)
    public static func zitatText(_ m: ChatNachricht) -> String {
        let t = m.text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        let s: String
        if !t.isEmpty { s = t }
        else if m.einmal != nil { s = EinmalFoto.kurztext }
        else if let v = m.sprache { s = "Sprachnachricht · " + dauerText(v.dauer) }
        else if let f = m.foto { s = "Foto · " + f.name }
        else if let o = m.ort { s = "Ort · " + o.name }
        else if let r = m.reise { s = "Reise · " + r.name }
        else if let k = m.kontakt { s = "Kontakt · " + k.name }
        else if let a = m.ankunft { s = a.ziel.isEmpty ? "Ankunft" : "Ankunft · " + a.ziel }
        else if let d = m.dokument { s = "PDF · " + d.name }
        else if let d = m.tag { s = "Tag · " + d.titel }
        else if !m.album.isEmpty { s = m.album.count == 1 ? "Foto" : "\(m.album.count) Fotos" }
        else if m.bild != nil { s = "Foto" }
        else if let u = m.umfrage { s = "Abstimmung · " + u.frage }
        else { s = "Nachricht" }
        return String(s.prefix(vorschauMax))
    }

    /// `re` an einer Antwort
    public static func zitat(_ m: ChatNachricht) -> [String: Any] {
        ["id": m.id, "from": m.von, "t": zitatText(m)]
    }

    /// Text auf das Erlaubte kürzen (vorn/hinten Leerraum weg, höchstens 4000 Zeichen)
    public static func bereinigt(_ text: String) -> String {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(textMax))
    }

    /// Textnachricht `{from, t, at, re?}`
    public static func textNachricht(von: String, text: String, at: Int64, antwortAuf: ChatNachricht? = nil,
                                     erwaehnt: [String: String] = [:]) -> [String: Any] {
        var m: [String: Any] = ["from": von, "t": text, "at": at]
        if !erwaehnt.isEmpty { m["mn"] = erwaehnt }
        if let a = antwortAuf { m["re"] = zitat(a) }
        return m
    }

    /// Felder des Chat-Dokuments beim Senden (mit merge): `at`, `last`, eigenes `typ` = 0;
    /// Zweier-Chat zusätzlich `members` (sortiert) und `names` – Gruppen nie (`chDocSet`). Nie `read` (Regeln 10).
    public static func chatFelder(cid: String, ich: String, meinName: String, partner: String, partnerName: String,
                                  at: Int64, letzteText: String, ort: String = "", foto: Bool = false,
                                  sprache: Bool = false, erwaehnt: [String: String] = [:]) -> [String: Any] {
        var last: [String: Any] = ["t": String(letzteText.prefix(vorschauMax)), "from": ich, "at": at, "place": ort, "ph": foto]
        if sprache { last["vo"] = true }
        var o: [String: Any] = ["at": at, "last": last, "typ": [ich: 0]]
        // mit @ Erwähnte: Mitteilung auch bei stummer Gruppe, „@“ in der Übersicht (25.12.2026)
        if !erwaehnt.isEmpty { o["mnt"] = erwaehnt.mapValues { _ in at } }
        if !ChatKennung.istGruppe(cid) && !partner.isEmpty {
            o["members"] = [ich, partner].sorted()
            o["names"] = [ich: meinName, partner: partnerName]
        }
        return o
    }

    /// Sprachnachricht-Dauer „0:12“ (`vrFmt`)
    public static func dauerText(_ s: Double) -> String {
        let t = max(0, Int(sicher: s.rounded()))
        return "\(t / 60):" + (t % 60 < 10 ? "0" : "") + "\(t % 60)"
    }

    /// Wellenform: n Balken (0–9) relativ zur lautesten Stelle; kurze Nachrichten weniger Balken (`vrWave`)
    public static func welle(_ pegel: [Double], dauer: Double) -> String {
        let n = max(18, min(40, Int(sicher: (12 + dauer * 1.5).rounded())))
        let mx = max(0.02, pegel.max() ?? 0)
        var out = ""
        for i in 0..<n {
            let a = i * pegel.count / n
            let z = max(a + 1, (i + 1) * pegel.count / n)
            var m = 0.0
            var j = a
            while j < z && j < pegel.count { m = max(m, pegel[j]); j += 1 }
            out += String(min(9, Int(sicher: (m / mx * 9).rounded())))
        }
        return out
    }

    /// Text in gleich große Teile (Sprachnachrichten als data-URL, VRPART = 700 000 Zeichen)
    public static func teile(_ s: String, groesse: Int = 700_000) -> [String] {
        guard !s.isEmpty, groesse > 0 else { return [] }
        var out: [String] = []
        var i = s.startIndex
        while i < s.endIndex {
            let e = s.index(i, offsetBy: groesse, limitedBy: s.endIndex) ?? s.endIndex
            out.append(String(s[i..<e]))
            i = e
        }
        return out
    }

    /// Reaktion umschalten: gleiche erneut = entfernen (leerer Text, wie `chReact`)
    public static func reaktion(alt: String?, neu: String) -> String { alt == neu ? "" : neu }
}
