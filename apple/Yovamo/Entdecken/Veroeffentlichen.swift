import SwiftUI
import UIKit
import CryptoKit
import FirebaseFirestore
import FirebaseStorage
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (apple/LUECKEN.md B „Veröffentlichen“).
// Sichtbarkeit eines Orts wie die Web-App (04-konto-freunde.js openPlaceVis/setVis/pubPrompt): Privat · Reise · Freunde · Alle.
// Die Logik steht im Kern (`Sichtbarkeit`), hier Knopf, Rückfragen, Auswahl und das Nachziehen in Firestore/Storage:
// Foto-Dokumente (priv/shareTo), Kommentare in die richtige Sammlung, Freigabe eigener Kommentare, Kopien (pubCm)
// und die Empfehlung (recs/{ich}/items, öffentlich zusätzlich pub/{ich}_{schlüssel}, Bilder in Storage, nie downloadURL).

/// Knopf „Sichtbarkeit“ im Ort-Blatt (eingebunden vom Planer). `ort` = Ort-ID (auch ein Besuch, `of`).
struct SichtbarkeitKnopf: View {
    let modell: ReiseModell
    let ort: String

    @State private var frage: Frage?
    @State private var auswahlOffen: AuswahlZiel?
    @State private var hinweis: String?
    @State private var arbeitet = false

    struct Frage: Identifiable {
        let id = UUID()
        let titel: String, text: String, knopf: String
        let neu: Sichtbarkeit.Stufe
    }

    struct AuswahlZiel: Identifiable {
        let id = UUID()
        let alle: Bool
    }

    var body: some View {
        if let r = modell.reise, r.orte[ort]?.art != "hotel" {
            let s = Sichtbarkeit.stufe(r.roh, ort: ort)
            Group {
                if modell.darfSchreiben {
                    Menu {
                        menue(r.roh, aktuell: s)
                    } label: {
                        Label(s.name, systemImage: s.symbol)
                    }
                    .disabled(arbeitet)
                } else {
                    Label(s.name, systemImage: s.symbol)
                        .foregroundStyle(Farbe.leise)
                }
            }
            .accessibilityLabel("Sichtbarkeit: \(s.name)")
            .alert(frage?.titel ?? "", isPresented: Binding(get: { frage != nil }, set: { if !$0 { frage = nil } }), presenting: frage) { f in
                Button("Abbrechen", role: .cancel) {}
                Button(f.knopf) { anwenden(f.neu, auswahl: nil) }
            } message: { f in
                Text(f.text)
            }
            .alert("Sichtbarkeit", isPresented: Binding(get: { hinweis != nil }, set: { if !$0 { hinweis = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(hinweis ?? "")
            }
            .sheet(item: $auswahlOffen) { z in
                VeroeffentlichenBereich(modell: modell, ort: Sichtbarkeit.wurzel(r.roh, ort), alle: z.alle, start: Sichtbarkeit.stufe(r.roh, ort: ort)) { a, teilen in
                    anwenden(z.alle ? .alle : .freunde, auswahl: a, teilen: teilen)
                }
            }
        }
    }

    @ViewBuilder
    private func menue(_ roh: JSONWert, aktuell: Sichtbarkeit.Stufe) -> some View {
        let besucht = Sichtbarkeit.besucht(roh, ort: ort)
        Section("Ort sichtbar für") {
            ForEach(Sichtbarkeit.Stufe.allCases) { v in
                let gesperrt = (v == .freunde || v == .alle) && !besucht
                Button {
                    waehlen(v)
                } label: {
                    Label {
                        Text(v.name)
                        Text(gesperrt ? "erst nach dem Besuch" : v.unterzeile)
                    } icon: {
                        Image(systemName: v == aktuell ? "checkmark" : v.symbol)
                    }
                }
                .disabled(gesperrt)
            }
        }
        let beob = modell.personen.beobachter.filter { $0 != modell.ich }
        if aktuell == .privat && !beob.isEmpty {
            // Web: privToHTML „Trotzdem freigeben für“ – nur die Ausgewählten sehen den Ort mit Notiz und Fotos
            let an = Freigabe.fuer(roh, art: .ort, id: ort)
            Section("Trotzdem freigeben für") {
                ForEach(beob, id: \.self) { u in
                    let dabei = an.contains(u)
                    Button {
                        freigeben(u, !dabei)
                    } label: {
                        Label(ProfilLader.shared.name(u).isEmpty ? "Beobachter" : ProfilLader.shared.name(u),
                              systemImage: dabei ? "checkmark.circle.fill" : "circle")
                    }
                    .menuActionDismissBehavior(.disabled)
                }
            }
        }
        if aktuell == .freunde || aktuell == .alle, let wer = Sichtbarkeit.veroeffentlicher(roh, ort: ort) {
            Section {
                Text(wer == modell.ich ? "Von dir veröffentlicht" : "Veröffentlicht von \(ProfilLader.shared.profil(wer)?.name ?? "Mitreisende/r")")
            }
        }
    }

    private func waehlen(_ v: Sichtbarkeit.Stufe) {
        guard let r = modell.reise else { return }
        switch Sichtbarkeit.nachfrage(r.roh, ort: ort, neu: v) {
        case .keine: anwenden(v, auswahl: nil)
        case .nichtBesucht: hinweis = "Veröffentlichen geht, sobald du den Ort besucht hast."
        case let .bestaetigen(t, x, k): frage = Frage(titel: t, text: x, knopf: k, neu: v)
        case let .auswaehlen(alle): auswahlOffen = AuswahlZiel(alle: alle)
        }
    }

    private func freigeben(_ u: String, _ an: Bool) {
        Task {
            if let f = await modell.aendernMit({ Freigabe.setzen($0, art: .ort, id: ort, uid: u, an: an) }) { hinweis = f }
        }
    }

    private func anwenden(_ v: Sichtbarkeit.Stufe, auswahl: Sichtbarkeit.Auswahl?, teilen: [String: Bool] = [:]) {
        let ich = modell.ich
        arbeitet = true
        Task {
            defer { arbeitet = false }
            if let f = await modell.aendernMit({ Sichtbarkeit.setzen($0, ort: ort, neu: v, von: ich, auswahl: auswahl) }) {
                hinweis = f
                return
            }
            await SichtbarkeitAbgleich.nachziehen(modell, ort: ort, kommentareTeilen: teilen)
        }
    }
}

/// Auswahl beim Veröffentlichen (`pubPrompt`): welche Fotos, die Notiz und welche eigenen Kommentare Freunde sehen.
/// Bereich von unten: Titel mittig, × rechts, Hauptaktion unten volle Breite.
struct VeroeffentlichenBereich: View {
    let modell: ReiseModell
    let ort: String
    let alle: Bool
    let start: Sichtbarkeit.Stufe
    let fertig: (Sichtbarkeit.Auswahl, [String: Bool]) -> Void

    @Environment(\.dismiss) private var schliessen
    @State private var auswahl: Sichtbarkeit.Auswahl?
    @State private var kommentare: [Sichtbarkeit.Kommentar] = []
    @State private var teilen: Set<String> = []

    private let spalten = [GridItem(.adaptive(minimum: 92), spacing: 6)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text((alle ? "Alle Nutzer der App sehen den Ort mit deiner Bewertung in „Entdecken“ – nicht nur deine Freunde."
                              : "Deine Freunde sehen den Ort mit deiner Bewertung und bekommen ihn vorgeschlagen, wenn sie in der Nähe planen.")
                         + (start == .privat ? " Der Ort ist dann nicht mehr privat." : ""))
                        .font(.subheadline)
                        .foregroundStyle(Farbe.leise)
                    if let a = auswahl {
                        if !a.fotos.isEmpty { fotos(a) }
                        if let n = a.notiz { notiz(n, an: a.notizAn) }
                    }
                    if !kommentare.isEmpty { eigeneKommentare }
                }
                .padding(16)
            }
            .scrollGrundAus()
            .background(Farbe.grund)
            .navigationTitle(alle ? "Öffentlich teilen" : "Für Freunde veröffentlichen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text)
                }
            }
            .safeAreaInset(edge: .bottom) {
                HauptAktion(titel: "Veröffentlichen") {
                    guard let a = auswahl else { return }
                    var t: [String: Bool] = [:]
                    for k in kommentare where (k.teilen == true) != teilen.contains(k.id) { t[k.id] = teilen.contains(k.id) }
                    fertig(a, t)
                    schliessen()
                }
                .disabled(auswahl == nil)
            }
        }
        .presentationDetents([.large])
        .blattGrund()
        .presentationDragIndicator(.visible)
        .task {
            guard let r = modell.reise else { return }
            auswahl = Sichtbarkeit.auswahl(r.roh, ort: ort)
            kommentare = await SichtbarkeitAbgleich.eigeneKommentare(reise: r.id, orte: Sichtbarkeit.besuche(r.roh, ort), ich: modell.ich)
            teilen = Set(kommentare.filter { $0.teilen == true }.map(\.id))
        }
    }

    private func fotos(_ a: Sichtbarkeit.Auswahl) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Welche Fotos sollen \(alle ? "alle" : "Freunde") sehen?").font(.subheadline.weight(.semibold))
                Spacer()
                Button(a.gewaehlt.count == a.fotos.count ? "Keine" : "Alle") {
                    auswahl?.gewaehlt = a.gewaehlt.count == a.fotos.count ? [] : Set(a.fotos)
                }
                .font(.subheadline)
            }
            LazyVGrid(columns: spalten, spacing: 6) {
                ForEach(a.fotos, id: \.self) { f in
                    let an = a.gewaehlt.contains(f)
                    Button {
                        if an { auswahl?.gewaehlt.remove(f) } else { auswahl?.gewaehlt.insert(f) }
                    } label: {
                        FotoFlaeche(quelle: .reise(reise: modell.reise?.id ?? "", foto: f), kante: 120)
                            .aspectRatio(1, contentMode: .fit)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .overlay(alignment: .topTrailing) {
                                Image(systemName: an ? "checkmark.circle.fill" : "circle")
                                    .font(.title3)
                                    .foregroundStyle(an ? Farbe.akzent : .white)
                                    .shadow(radius: 2)
                                    .padding(6)
                            }
                            .opacity(an ? 1 : 0.7)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Foto \((a.fotos.firstIndex(of: f) ?? 0) + 1) von \(a.fotos.count)")
                    .accessibilityAddTraits(an ? .isSelected : [])
                }
            }
            Text((a.gewaehlt.isEmpty ? "Keine Fotos ausgewählt – \(alle ? "alle sehen" : "Freunde sehen") nur Ort und Bewertung"
                                     : "\(a.gewaehlt.count) von \(a.fotos.count) Fotos ausgewählt")
                 + (a.privateAusgeblendet ? " · private Fotos sind ausgeblendet" : ""))
                .font(.footnote)
                .foregroundStyle(Farbe.leise)
        }
    }

    private func notiz(_ n: String, an: Bool) -> some View {
        Toggle(isOn: Binding(get: { auswahl?.notizAn ?? false }, set: { auswahl?.notizAn = $0 })) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Notiz auch zeigen")
                Text(n).font(.footnote).foregroundStyle(Farbe.leise).lineLimit(2)
            }
        }
        .padding(12)
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
    }

    private var eigeneKommentare: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Welche Kommentare sollen Freunde sehen?").font(.subheadline.weight(.semibold))
            ForEach(kommentare, id: \.id) { k in
                Toggle(isOn: Binding(get: { teilen.contains(k.id) }, set: { if $0 { teilen.insert(k.id) } else { teilen.remove(k.id) } })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(k.text).lineLimit(3)
                        if k.at > 0 {
                            Text(Date(timeIntervalSince1970: k.at / 1000).formatted(.dateTime.day().month(.abbreviated).locale(Locale(identifier: "de_DE"))))
                                .font(.footnote).foregroundStyle(Farbe.leise)
                        }
                    }
                }
                .padding(12)
                .glassEffect(.regular, in: .rect(cornerRadius: 16))
            }
            Text("Deine eigenen Kommentare. Wer sonst schon kommentiert hat, entscheidet selbst.")
                .font(.footnote)
                .foregroundStyle(Farbe.leise)
        }
    }
}

/// Nachziehen nach einer Änderung der Sichtbarkeit (Web: phPrivSync, cmResync, cmSetShare, pubCmSync, recSync).
/// Fehler hier ändern nichts an der Reise; beim nächsten Umstellen bzw. in der Web-App wird erneut abgeglichen.
enum SichtbarkeitAbgleich {
    static func nachziehen(_ modell: ReiseModell, ort: String, kommentareTeilen: [String: Bool]) async {
        guard let r = modell.reise else { return }
        let roh = r.roh, reise = r.id, ich = modell.ich
        let fotos = Sichtbarkeit.fotosAlle(roh, ort: ort).map { ($0, Sichtbarkeit.fotoPrivat(roh, foto: $0), Sichtbarkeit.fotoTeilenMit(roh, foto: $0)) }
        await fotoDokumente(reise: reise, fotos: fotos)
        let pids = Sichtbarkeit.kommentarPids(roh, ort: ort)
        let ziel = Dictionary(pids.map { ($0, Sichtbarkeit.kommentarSammlung(roh, pid: $0)) }, uniquingKeysWith: { a, _ in a })
        await kommentareVerschieben(reise: reise, ziel: ziel)
        await kommentareFreigeben(reise: reise, teilen: kommentareTeilen)
        // Kopien freigegebener Kommentare am Ort (Freunde lesen die Kommentare der Reise nicht)
        let alle = await geteilteKommentare(reise: reise)
        let cm = Sichtbarkeit.pubCm(roh, kommentare: alle) { ProfilLader.shared.profil($0)?.name ?? "" }
        if let neu = modell.reise?.roh, Sichtbarkeit.mitPubCm(neu, cm) != neu {
            _ = await modell.aendernMit { Sichtbarkeit.mitPubCm($0, cm) }
        }
        // „Veröffentlichte Orte teilen“ aus: keine Empfehlungen schreiben (Web: recShare)
        guard GeraeteEinstellung.empfehlungenTeilen, let stand = modell.reise?.roh else { return }
        let e = Sichtbarkeit.empfehlung(stand, reise: reise, ort: ort, ich: ich, besitzer: modell.personen.besitzer)
        await empfehlungAbgleichen(reise: reise, schluessel: Sichtbarkeit.schluessel(reise: reise, ort: Sichtbarkeit.wurzel(stand, ort)),
                                   e: e, ich: ich, name: ProfilLader.shared.profil(ich)?.name ?? "")
    }

    nonisolated static func fotoDokumente(reise: String, fotos: [(String, Bool, [String])]) async {
        guard !Beispielschutz.an else { return }
        let col = Firestore.firestore().collection("trips").document(reise).collection("photos")
        for (f, priv, an) in fotos {
            try? await col.document(f).setData(["priv": priv, "shareTo": an], merge: true)
        }
    }

    /// Kommentare (und Herzen `lk:`/`lc:`) in die Sammlung schieben, in die sie jetzt gehören (`cmResync`): erst kopieren, dann löschen
    nonisolated static func kommentareVerschieben(reise: String, ziel: [String: String]) async {
        let t = Firestore.firestore().collection("trips").document(reise)
        let pids = Array(ziel.keys)
        for sammlung in ["comments", "pcomments"] {
            var stapel = pids
            while !stapel.isEmpty {
                let teil = Array(stapel.prefix(30)); stapel.removeFirst(teil.count)
                guard let qs = try? await t.collection(sammlung).whereField("pid", in: teil).getDocuments() else { continue }
                for d in qs.documents {
                    guard let pid = d.data()["pid"] as? String, let z = ziel[pid], z != sammlung else { continue }
                    await verschieben(t, d.documentID, daten: d.data(), von: sammlung, nach: z)
                    // Herzen an diesem Kommentar folgen ihm
                    if let h = try? await t.collection(sammlung).whereField("pid", isEqualTo: "lc:" + d.documentID).getDocuments() {
                        for x in h.documents { await verschieben(t, x.documentID, daten: x.data(), von: sammlung, nach: z) }
                    }
                }
            }
        }
    }

    nonisolated private static func verschieben(_ t: DocumentReference, _ id: String, daten: [String: Any], von: String, nach: String) async {
        guard !Beispielschutz.an else { return }
        do {
            try await t.collection(nach).document(id).setData(daten)
            try await t.collection(von).document(id).delete()
        } catch {}
    }

    nonisolated static func kommentareFreigeben(reise: String, teilen: [String: Bool]) async {
        guard !Beispielschutz.an else { return }
        let col = Firestore.firestore().collection("trips").document(reise).collection("comments")
        for (id, an) in teilen { try? await col.document(id).updateData(["share": an]) }
    }

    /// eigene Kommentare zu einem Ort (alle Besuche), die man beim Veröffentlichen mit freigeben kann
    nonisolated static func eigeneKommentare(reise: String, orte: [String], ich: String) async -> [Sichtbarkeit.Kommentar] {
        let col = Firestore.firestore().collection("trips").document(reise).collection("comments")
        guard !orte.isEmpty, let qs = try? await col.whereField("pid", in: Array(orte.prefix(30))).getDocuments() else { return [] }
        return qs.documents.compactMap { kommentar($0, sammlung: "comments") }
            .filter { $0.by == ich && !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .sorted { $0.at < $1.at }
    }

    nonisolated static func geteilteKommentare(reise: String) async -> [Sichtbarkeit.Kommentar] {
        let col = Firestore.firestore().collection("trips").document(reise).collection("comments")
        guard let qs = try? await col.whereField("share", isEqualTo: true).getDocuments() else { return [] }
        return qs.documents.compactMap { kommentar($0, sammlung: "comments") }
    }

    nonisolated private static func kommentar(_ d: QueryDocumentSnapshot, sammlung: String) -> Sichtbarkeit.Kommentar? {
        let x = d.data()
        guard let pid = x["pid"] as? String else { return nil }
        return Sichtbarkeit.Kommentar(id: d.documentID, pid: pid, text: x["text"] as? String ?? "",
                                      at: (x["at"] as? NSNumber)?.doubleValue ?? 0, by: x["by"] as? String ?? "",
                                      sammlung: sammlung, teilen: x["share"] as? Bool)
    }

    /// Empfehlung dieses Orts schreiben oder entfernen (`recSync` für einen Ort)
    static func empfehlungAbgleichen(reise: String, schluessel: String, e: Sichtbarkeit.Empfehlung?, ich: String, name: String) async {
        guard !ich.isEmpty else { return }
        guard let e else {
            await empfehlungWeg(ich: ich, schluessel: schluessel)
            return
        }
        // verkleinerte Bilder (560 px, JPEG 0,72) nach Storage, Name = Schlüssel + Prüfsumme (gleiches Bild = gleiche Datei)
        let ordner = Sichtbarkeit.bildOrdner(ich: ich, schluessel: schluessel, alle: e.alle)
        var bilder: [String] = []
        for f in e.fotos {
            guard let b = await FotoLader.shared.bild(reise: reise, foto: f), let j = verkleinert(b) else { continue }
            if let p = await hochladen(ordner: ordner, jpeg: j) { bilder.append(p) }
        }
        let jetzt = Date().timeIntervalSince1970 * 1000
        await empfehlungSchreiben(ich: ich, schluessel: schluessel, alle: e.alle, bilder: bilder,
                                  rec: Sichtbarkeit.empfehlungDok(e, ich: ich, name: name, bilder: bilder, jetzt: jetzt),
                                  pub: Sichtbarkeit.oeffentlichDok(e, ich: ich, name: name, bilder: bilder, jetzt: jetzt))
    }

    nonisolated private static func empfehlungWeg(ich: String, schluessel: String) async {
        guard !Beispielschutz.an else { return }
        let db = Firestore.firestore()
        let rec = db.collection("recs").document(ich).collection("items").document(schluessel)
        // Zurücknehmen darf nie am Netz scheitern: beide Löschungen sofort vormerken (Firestore holt sie nach), nicht darauf warten.
        // Vorher blieb die Empfehlung öffentlich, wenn schon das Lesen scheiterte (Web v1278)
        let alt = ((try? await rec.getDocument())?.data()?["photos"] as? [String]) ?? []
        db.collection("pub").document(ich + "_" + schluessel).delete(completion: nil)
        rec.delete(completion: nil)
        if !alt.isEmpty { await dateienWeg(alt, behalten: []) }
    }

    nonisolated private static func empfehlungSchreiben(ich: String, schluessel: String, alle: Bool, bilder: [String],
                                                        rec recDok: [String: JSONWert], pub pubDok: [String: JSONWert]) async {
        guard !Beispielschutz.an else { return }
        let db = Firestore.firestore()
        let rec = db.collection("recs").document(ich).collection("items").document(schluessel)
        let pub = db.collection("pub").document(ich + "_" + schluessel)
        let alt = ((try? await rec.getDocument())?.data()?["photos"] as? [String]) ?? []
        do {
            try await rec.setData(recDok.mapValues(\.firestore))
            await dateienWeg(alt, behalten: bilder)
            if alle { try await pub.setData(pubDok.mapValues(\.firestore)) } else { try? await pub.delete() }
        } catch {}
    }

    private static func verkleinert(_ b: UIImage) -> Data? {
        let k = min(1, 560 / max(b.size.width, b.size.height))
        let g = CGSize(width: (b.size.width * k).rounded(), height: (b.size.height * k).rounded())
        let f = UIGraphicsImageRendererFormat.default(); f.scale = 1
        return UIGraphicsImageRenderer(size: g, format: f).image { _ in b.draw(in: CGRect(origin: .zero, size: g)) }
            .jpegData(compressionQuality: 0.72)
    }

    nonisolated private static func hochladen(ordner: String, jpeg: Data) async -> String? {
        guard !Beispielschutz.an else { return nil }
        let h = SHA256.hash(data: jpeg).prefix(16).map { String(format: "%02x", $0) }.joined()
        let pfad = ordner + h
        let m = StorageMetadata(); m.contentType = "image/jpeg"
        do {
            _ = try await Storage.storage().reference(withPath: pfad).putDataAsync(jpeg, metadata: m)
            return "st:" + pfad
        } catch { return nil }
    }

    /// eigene Empfehlungsbilder, auf die nichts mehr zeigt, löschen (`recStGone`)
    nonisolated private static func dateienWeg(_ alt: [String], behalten: [String]) async {
        guard !Beispielschutz.an else { return }
        for u in alt where u.hasPrefix("st:recs/") || u.hasPrefix("st:pub/") {
            guard !behalten.contains(u) else { continue }
            try? await Storage.storage().reference(withPath: String(u.dropFirst(3))).delete()
        }
    }
}

extension JSONWert {
    /// Wert für Firestore (Zahlen als Double, ganze Zahlen als Int64 wie die Web-App)
    nonisolated var firestore: Any {
        switch self {
        case .objekt(let o): return o.mapValues(\.firestore)
        case .liste(let l): return l.map(\.firestore)
        case .text(let s): return s
        case .zahl(let d): return d == d.rounded() && abs(d) < 9e15 ? Int64(d) as Any : d
        case .wahr(let b): return b
        case .null: return NSNull()
        }
    }
}
