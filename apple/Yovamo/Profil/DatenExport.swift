import SwiftUI
import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (docs/funktionen/06 Nr. 3).
// „Alle Daten herunterladen“ wie dlAllData der Web-App (09-profil.js): eine JSON-Datei mit Konto, Profil, Reisen,
// eigenen Fotos (Storage-Bilder als Base64), Chats, Freunden, Mitteilungen und Einstellungen. Was nicht erreichbar ist,
// steht unter „fehlt“. Die Datei geht über das Teilen-Blatt (Sichern in Dateien, AirDrop …).

enum DatenExport {
    /// Firestore-Werte in JSON-taugliche Werte (Zeitstempel → ms, Daten → Base64, Verweise → Pfad)
    nonisolated static func jsonSicher(_ v: Any) -> Any {
        switch v {
        case let d as [String: Any]: return d.mapValues { jsonSicher($0) }
        case let l as [Any]: return l.map { jsonSicher($0) }
        case let t as Timestamp: return Int64(t.dateValue().timeIntervalSince1970 * 1000)
        case let d as Data: return d.base64EncodedString()
        case let g as GeoPoint: return ["la": g.latitude, "lo": g.longitude]
        case let r as DocumentReference: return r.path
        case is NSNull: return NSNull()
        case let s as String: return s
        case let n as NSNumber: return n
        default: return String(describing: v)
        }
    }

    /// Sammelt alles und schreibt die Datei in den Zwischenordner. Liefert Datei, Größe und Zahl der fehlenden Teile.
    static func sammeln(ich: String) async -> (url: URL, bytes: Int, fehlt: Int)? {
        guard FirebaseStart.an else { return nil }
        let db = Firestore.firestore()
        var fehlt: [String] = []
        var out: [String: Any] = [
            "app": "reiseplan", "art": "alle-daten", "v": 1, "quelle": "iphone",
            "at": ISO8601DateFormatter().string(from: Date()),
            "konto": ["uid": ich, "email": Auth.auth().currentUser?.email ?? ""],
        ]
        if let p = try? await db.collection("profiles").document(ich).getDocument(source: .server), let d = p.data() {
            out["profil"] = jsonSicher(d)
        } else { fehlt.append("Profil") }

        // Reisen: privater Stand (Mitreisende) bzw. öffentlicher (Beobachter), wie S.trips der Web-App
        var rs: [String: Any] = [:], fotos: [String: Any] = [:]
        // wie ReisenModell: Reisen, in denen ich Mitglied bin
        guard let rq = try? await db.collection("trips").whereField("members", arrayContains: ich).getDocuments() else { return nil }
        let reisen = rq.documents.map { ReiseKopf(id: $0.documentID, felder: $0.data()) }
        for k in reisen where !k.geloescht {
            let mitreisend = k.besitzer == ich || k.mitglieder.contains(ich)
            let ref = db.collection("trips").document(k.id)
            if mitreisend, let d = try? await ref.collection("priv").document("data").getDocument(), let j = d.data()?["json"] as? String {
                rs[k.id] = (try? JSONSerialization.jsonObject(with: Data(j.utf8))) ?? j
            } else if let d = try? await ref.getDocument(), let j = d.data()?["json"] as? String {
                rs[k.id] = (try? JSONSerialization.jsonObject(with: Data(j.utf8))) ?? j
            } else { fehlt.append("Reise „\(k.name)“") }
            guard mitreisend else { continue }
            // eigene Fotos (wie where("by","==",me)); Storage-Bild mit laden
            guard let qs = try? await ref.collection("photos").whereField("by", isEqualTo: ich).getDocuments() else {
                fehlt.append("Fotos „\(k.name)“"); continue
            }
            var l: [[String: Any]] = []
            for d in qs.documents {
                var v = (jsonSicher(d.data()) as? [String: Any]) ?? [:]
                v["id"] = d.documentID
                if v["data"] == nil, v["st"] != nil {
                    if let b = try? await Storage.storage().reference(withPath: "trips/\(k.id)/fotos/\(d.documentID)").data(maxSize: 8 * 1024 * 1024) {
                        v["data"] = "data:image/jpeg;base64," + b.base64EncodedString()
                    } else { fehlt.append("Foto \(d.documentID)") }
                }
                l.append(v)
            }
            if !l.isEmpty { fotos[k.id] = l }
        }
        out["reisen"] = ["trips": rs]
        out["fotos"] = fotos

        // Chats mit allen Nachrichten
        var chats: [[String: Any]] = []
        if let qs = try? await db.collection("chats").whereField("members", arrayContains: ich).getDocuments() {
            for c in qs.documents {
                let v = c.data()
                guard let ms = try? await c.reference.collection("msgs").order(by: "at").getDocuments() else { fehlt.append("Chat"); continue }
                chats.append([
                    "id": c.documentID,
                    "name": (v["name"] as? String) ?? "",
                    "gruppe": (v["grp"] as? Bool) ?? false,
                    "mitglieder": (v["members"] as? [String] ?? []).map { ProfilLader.shared.name($0) },
                    "nachrichten": ms.documents.map { m -> Any in
                        var x = (jsonSicher(m.data()) as? [String: Any]) ?? [:]
                        x["id"] = m.documentID
                        return x
                    },
                ])
            }
        } else { fehlt.append("Chats") }
        out["chats"] = chats

        // Rest, der zu dir gehört (31.12.2026, Auskunft und Mitnahme nach DSGVO Art. 15/20): gleiche Schlüssel wie dlAllData der Web-App
        func liste(_ q: Query) async -> [[String: Any]]? {
            guard let qs = try? await q.getDocuments() else { return nil }
            return qs.documents.map { d in
                var v = (jsonSicher(d.data()) as? [String: Any]) ?? [:]
                v["id"] = d.documentID
                return v
            }
        }
        var kommentare: [String: Any] = [:], ausgaben: [String: Any] = [:], weitere: [String: Any] = [:]
        for k in reisen where !k.geloescht {
            let ref = db.collection("trips").document(k.id), beobachter = k.beobachter.contains(ich)
            var l: [[String: Any]] = []
            for c in beobachter ? ["comments"] : ["comments", "pcomments"] {
                if let x = await liste(ref.collection(c).whereField("by", isEqualTo: ich)) { l += x } else { fehlt.append("Kommentare „\(k.name)“") }
            }
            if !l.isEmpty { kommentare[k.id] = l }
            guard !beobachter else { continue }
            if let x = await liste(ref.collection("kosten").whereField("cr", isEqualTo: ich)) { if !x.isEmpty { ausgaben[k.id] = x } } else { fehlt.append("Ausgaben „\(k.name)“") }
        }
        out["kommentare"] = kommentare
        out["ausgaben"] = ausgaben
        let abfragen: [(String, String, Query)] = [
            ("empfehlungen", "Empfehlungen", db.collection("recs").document(ich).collection("items")),
            ("stories", "Stories", db.collection("stories").document(ich).collection("items")),
            ("highlights", "Highlights", db.collection("users").document(ich).collection("hls")),
            ("freundesgruppen", "Freundesgruppen", db.collection("users").document(ich).collection("fgroups")),
            ("ankuendigungen", "Ankündigungen", db.collection("users").document(ich).collection("plans")),
            ("tipps", "Tipps", db.collection("planTips").document(ich).collection("items")),
            ("fotosMitMir", "Fotos mit mir", db.collection("tagIn").document(ich).collection("items")),
            ("chatEinstellungen", "Chat-Einstellungen", db.collection("chcfg").document(ich).collection("c")),
            ("oeffentlich", "Öffentliche Orte", db.collection("pub").whereField("by", isEqualTo: ich)),
            ("blockiert", "Blockierte", db.collection("blocks").whereField("by", isEqualTo: ich)),
            ("folgeIch", "Freundschaften", db.collection("follows").whereField("from", isEqualTo: ich)),
            ("folgenMir", "Freundschaften", db.collection("follows").whereField("to", isEqualTo: ich)),
        ]
        for (schluessel, was, q) in abfragen {
            if let x = await liste(q) { if !x.isEmpty { weitere[schluessel] = x } } else { fehlt.append(was) }
        }
        for (sammlung, schluessel, was) in [("abos", "abos", "Abos"), ("flcfg", "standortFreunde", "Standort-Einstellungen"), ("push", "mitteilungsEinstellungen", "Mitteilungs-Einstellungen")] {
            if let d = try? await db.collection(sammlung).document(ich).getDocument() { if let v = d.data() { weitere[schluessel] = jsonSicher(v) } } else { fehlt.append(was) }
        }
        out["weitere"] = weitere

        out["freunde"] = FreundeModell.shared.kreis.freunde.map { ["uid": $0, "name": ProfilLader.shared.name($0)] }
        if let m = try? JSONEncoder().encode(MitteilungenModell.shared.liste), let j = try? JSONSerialization.jsonObject(with: m) {
            out["mitteilungen"] = j
        }
        // Einstellungen dieses Geräts (rp-…, ohne Schlüssel)
        var e: [String: Any] = [:]
        for (k, v) in UserDefaults.standard.dictionaryRepresentation() where k.hasPrefix("rp-") && k.range(of: "key|token", options: [.regularExpression, .caseInsensitive]) == nil {
            e[k] = jsonSicher(v)
        }
        out["einstellungen"] = e
        if !fehlt.isEmpty { out["fehlt"] = fehlt }

        guard JSONSerialization.isValidJSONObject(out),   // sonst wirft JSONSerialization eine nicht abfangbare Ausnahme
              let daten = try? JSONSerialization.data(withJSONObject: out, options: [.prettyPrinted, .sortedKeys]) else { return nil }
        let tag = Date().formatted(.iso8601.year().month().day())
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("yovamo-alle-daten-\(tag).json")
        do { try daten.write(to: url, options: .atomic) } catch { return nil }
        return (url, daten.count, fehlt.count)
    }
}

/// Zeile „Alle Daten herunterladen“ in Einstellungen › Daten (accDataHTML): sammelt, zeigt die Größe, dann Teilen-Blatt
struct AlleDatenZeile: View {
    let uid: String
    @State private var arbeitet = false
    @State private var stand: String?
    @State private var datei: ExportDatei?

    var body: some View {
        Button {
            guard !arbeitet else { return }
            arbeitet = true
            stand = nil
            Task {
                if let r = await DatenExport.sammeln(ich: uid) {
                    stand = "Fertig: \(ByteCountFormatter.string(fromByteCount: Int64(r.bytes), countStyle: .file))"
                        + (r.fehlt > 0 ? " · nicht alles erreichbar (\(r.fehlt))" : "")
                    datei = ExportDatei(url: r.url)
                } else {
                    stand = "Sammeln hat nicht geklappt. Bitte online erneut versuchen."
                }
                arbeitet = false
            }
        } label: {
            HStack {
                EinstellungsZeile(titel: "Alle Daten herunterladen", symbol: "arrow.down.to.line",
                                  unter: arbeitet ? "Wird gesammelt …" : (stand ?? "Reisen, eigene Fotos, Chats, Profil, Freunde, Mitteilungen als eine Datei"))
                Spacer(minLength: 0)
                if arbeitet { ProgressView() }
            }
        }
        .foregroundStyle(Farbe.text)
        .disabled(arbeitet)
        .sheet(item: $datei) { d in
            TeilenBlatt(dinge: [d.url])
                .presentationDetents([.medium, .large])
                .blattGrund()
        }
    }
}

struct ExportDatei: Identifiable {
    let url: URL
    var id: String { url.path }
}

/// Apples Teilen-Blatt (Sichern in Dateien, AirDrop, Mail …)
struct TeilenBlatt: UIViewControllerRepresentable {
    let dinge: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: dinge, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
