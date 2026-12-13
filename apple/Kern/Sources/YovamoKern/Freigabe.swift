import Foundation

/// „Trotzdem freigeben für“ einzelne Beobachter (04-konto-freunde.js `privToKey`/`privToOf`/`setPrivTo`):
/// private Orte (`p:` Hauptort), Notizen (`n:`) und Fotos (`ph:`) für ausgewählte Beobachter.
/// Gespeichert in `privTo` der Reise; die Ausschnitte `share/{beob}` schreibt der Server (pubSchreiben → shareFor).
public enum Freigabe {
    public enum Art: String, Sendable { case ort = "p", notiz = "n", foto = "ph" }

    public static func schluessel(_ roh: JSONWert, art: Art, id: String) -> String {
        switch art {
        case .ort: "p:" + Sichtbarkeit.wurzel(roh, id)
        case .notiz: "n:" + id
        case .foto: "ph:" + id
        }
    }

    /// freigegeben für (uids)
    public static func fuer(_ roh: JSONWert, art: Art, id: String) -> [String] {
        roh["privTo"]?[schluessel(roh, art: art, id: id)]?.textListe ?? []
    }

    /// eine Person an- oder abwählen; leere Liste wird entfernt
    public static func setzen(_ roh: JSONWert, art: Art, id: String, uid: String, an: Bool) -> JSONWert {
        guard var o = roh.objekt else { return roh }
        let k = schluessel(roh, art: art, id: id)
        var pt = o["privTo"]?.objekt ?? [:]
        var a = (pt[k]?.textListe ?? []).filter { $0 != uid }
        if an { a.append(uid) }
        pt[k] = a.isEmpty ? nil : .liste(a.map { .text($0) })
        o["privTo"] = pt.isEmpty ? nil : .objekt(pt)
        return .objekt(o)
    }
}
