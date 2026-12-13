import Foundation

/// Ein Foto einer Reise bearbeiten wie die Foto-Ansicht der Web-App (16-tagesplan-planer-fotos.js `delPhoto`, `capedit`,
/// 18-aktionen.js `phmove`, `itemvispick` für Fotos): Text zum Foto (`capt`), Privat (`privPh`), anderem Ort zuordnen,
/// löschen. Alles nur in `trips/{id}/priv/data` (Vertrag DATENMODELL „Reise schreiben ohne eigenen Filter“).
public enum FotoBearbeiten {
    /// Ort, an dem das Foto hängt (`phPlace`)
    public static func ort(_ roh: JSONWert, foto: String) -> String? {
        (roh["photos"]?.objekt ?? [:]).first { $0.value.textListe.contains(foto) }?.key
    }

    /// Text zum Foto setzen; leer entfernt ihn
    public static func text(_ roh: JSONWert, foto: String, text: String) -> JSONWert {
        guard case .objekt(var o) = roh else { return roh }
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        ReiseBearbeiten.eintragSetzen(&o, "capt", foto, t.isEmpty ? nil : .text(String(t.prefix(500))))
        return .objekt(o)
    }

    /// nur für mich (`privPh[foto] = 1`) oder wieder für die Reise sichtbar
    public static func privat(_ roh: JSONWert, foto: String, an: Bool) -> JSONWert {
        guard case .objekt(var o) = roh else { return roh }
        ReiseBearbeiten.eintragSetzen(&o, "privPh", foto, an ? .zahl(1) : nil)
        return .objekt(o)
    }

    public static func istPrivat(_ roh: JSONWert, foto: String) -> Bool {
        roh["privPh"]?.objekt?[foto]?.istWahr ?? false
    }

    /// Foto an einen anderen Ort hängen (aus allen bisherigen Listen heraus)
    public static func verschieben(_ roh: JSONWert, foto: String, nach ziel: String) -> JSONWert {
        guard case .objekt(var o) = roh else { return roh }
        var ph = ausListen(o["photos"]?.objekt ?? [:], foto)
        let alt = ph[ziel]?.textListe ?? []
        ph[ziel] = .liste((alt + [foto]).map(JSONWert.text))
        o["photos"] = .objekt(ph)
        return .objekt(o)
    }

    /// Foto aus der Reise entfernen samt Text und Privat-Merker (`delPhoto`); das Foto-Dokument räumt die App getrennt ab
    public static func entfernen(_ roh: JSONWert, foto: String) -> JSONWert {
        guard case .objekt(var o) = roh else { return roh }
        o["photos"] = .objekt(ausListen(o["photos"]?.objekt ?? [:], foto))
        for f in ["capt", "privPh"] where o[f]?.objekt?[foto] != nil { ReiseBearbeiten.eintragSetzen(&o, f, foto, nil) }
        return .objekt(o)
    }

    private static func ausListen(_ ph: [String: JSONWert], _ foto: String) -> [String: JSONWert] {
        var r: [String: JSONWert] = [:]
        for (k, v) in ph {
            let l = v.textListe.filter { $0 != foto }
            if !l.isEmpty { r[k] = .liste(l.map(JSONWert.text)) }
        }
        return r
    }
}
