import SwiftUI
import UIKit
import FirebaseFirestore
import YovamoKern

// Zuständig: Thread „Stories und Ankündigen in der iPhone-App bauen“ (übernommen vom Fotos/Profil-Thread, 1f3e2f8e).
// Wie die Web-App (09c-highlights.js hlNew/hlEdit/hlSave/hlDel/hlPub):
// Original `users/{ich}/hls/{id}` = {n, it:[{t, p, ph}], cov, vis, at, upd}; vis „me“ Nur ich · „fr“ Freunde · „all“ Alle.
// Veröffentlicht als Kopie `hls/{ich}/items/{id}_f` (Freunde) bzw. `{id}_a` (alle) mit verkleinerten Bildern (560 px, JPEG 0,72,
// als data-URL wie die Web-App, zusammen < 850 KB) – nur Fotos, die im Original mindestens so sichtbar sind (`highlightStufe`).

/// Eintrag eines Highlights: Reisefoto (reise, ort, foto) oder eigene Story (reise „st“, ort = foto = Story-Kennung, wie die Web-App)
nonisolated struct HighlightEintrag: Hashable, Sendable {
    let reise: String, ort: String, foto: String
    var schluessel: String { "\(reise)|\(ort)|\(foto)" }
    var istStory: Bool { reise == "st" }
    static func story(_ sid: String) -> HighlightEintrag { HighlightEintrag(reise: "st", ort: sid, foto: sid) }
    func quelle(ich: String) -> FotoQuelle { istStory ? .story(von: ich, story: ort) : .reise(reise: reise, foto: foto) }
}

struct HighlightErstellen: View {
    let ich: String
    let reisen: [ReiseKopf]
    /// bestehendes Highlight bearbeiten (Kennung), sonst neu
    var bearbeiten: String?
    /// neu aus einer Story („Zu Highlight“ › Neues Highlight): vorausgewählt, startet bei Name/Titelbild
    var vorauswahl: [HighlightEintrag] = []
    @Environment(\.dismiss) private var schliessen

    @State private var stufe = 1
    @State private var daten: [String: JSONWert] = [:]
    @State private var laedt = true
    @State private var gewaehlt: [HighlightEintrag] = []
    @State private var nurTop = false
    @State private var name = ""
    @State private var titelbild = ""
    @State private var sicht = "fr"
    @State private var arbeitet = false
    @State private var fehler: String?
    @State private var erstellt: Double?
    @State private var storyStufen: [String: Int] = [:]

    private var eigene: [ReiseKopf] {
        reisen.filter { !$0.istBeobachter(ich) && !$0.geloescht && !$0.archiviert }.sorted { $0.start > $1.start }
    }
    private var creator: Bool { ProfilLader.shared.profil(ich)?.creator == true }

    var body: some View {
        NavigationStack {
            Group {
                if stufe == 1 { auswahlSeite } else { detailSeite }
            }
            .background(Farbe.grund)
            .navigationTitle(bearbeiten == nil ? "Neues Highlight" : "Highlight bearbeiten")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if stufe == 2 && bearbeiten == nil {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { stufe = 1 } label: { Image(systemName: "chevron.left") }.accessibilityLabel("Zurück")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    if stufe == 1 { stufe = 2 } else { Task { await speichern() } }
                } label: {
                    Group {
                        if arbeitet { ProgressView() }
                        else { Text(stufe == 1 ? (gewaehlt.isEmpty ? "Fotos wählen" : "Weiter (\(gewaehlt.count))") : "Speichern") }
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 6)
                }
                .buttonStyle(.glassProminent)
                .disabled(gewaehlt.isEmpty || arbeitet)
                .padding(.horizontal, 16).padding(.bottom, 8)
            }
        }
        .task { await laden() }
    }

    // MARK: Schritt 1: Fotos

    private var auswahlSeite: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                Picker("Fotos", selection: $nurTop) {
                    Text("Alle Fotos").tag(false)
                    Text("Top").tag(true)
                }
                .pickerStyle(.segmented)
                if laedt { ProgressView().frame(maxWidth: .infinity).padding(.top, 40) }
                else if eigene.allSatisfy({ fotos($0).isEmpty }) {
                    ContentUnavailableView("Noch keine Fotos", systemImage: "photo", description: Text("Füge zuerst Fotos zu deinen Reisen hinzu."))
                }
                ForEach(eigene) { r in
                    let l = fotos(r)
                    if !l.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(r.name).font(.headline)
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 4)], spacing: 4) {
                                ForEach(l) { f in kachel(r.id, f) }
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
    }

    private func fotos(_ r: ReiseKopf) -> [Sichtbarkeit.ReiseFoto] {
        guard let d = daten[r.id] else { return [] }
        let l = Sichtbarkeit.reiseFotos(d, ich: ich, besitzer: r.besitzer)
        return nurTop ? l.filter(\.top) : l
    }

    private func kachel(_ reise: String, _ f: Sichtbarkeit.ReiseFoto) -> some View {
        let e = HighlightEintrag(reise: reise, ort: f.ort, foto: f.foto)
        let nr = gewaehlt.firstIndex(of: e)
        return Button {
            if let nr { gewaehlt.remove(at: nr) } else { gewaehlt.append(e) }
        } label: {
            FotoFlaeche(quelle: .reise(reise: reise, foto: f.foto), kante: 110)
                .aspectRatio(1, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(alignment: .topTrailing) {
                    ZStack {
                        Circle().fill(nr != nil ? AnyShapeStyle(Farbe.akzent) : AnyShapeStyle(.black.opacity(0.25)))
                        Circle().stroke(.white, lineWidth: 1.5)
                        if let nr { Text("\(nr + 1)").font(.caption2.bold()).foregroundStyle(.white) }
                    }
                    .frame(width: 22, height: 22).padding(6)
                }
                .overlay(alignment: .bottomLeading) {
                    Text(f.name).font(.caption2).foregroundStyle(.white).shadow(radius: 2).lineLimit(1).padding(5)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(f.name)
        .accessibilityAddTraits(nr != nil ? .isSelected : [])
    }

    // MARK: Schritt 2: Name, Titelbild, Sichtbarkeit

    private var detailSeite: some View {
        List {
            Section("Name") {
                TextField("Highlight", text: $name)
                    .onChange(of: name) { _, n in if n.count > 40 { name = String(n.prefix(40)) } }
            }
            Section {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(gewaehlt, id: \.self) { e in
                            Button { titelbild = e.foto } label: {
                                FotoFlaeche(quelle: e.quelle(ich: ich), kante: 64)
                                    .frame(width: 64, height: 64)
                                    .clipShape(Circle())
                                    .overlay(Circle().stroke(titel == e.foto ? Farbe.akzent : .clear, lineWidth: 3))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .scrollIndicators(.hidden)
            } header: {
                Text("Titelbild")
            }
            Section {
                Picker("Wer sieht es", selection: $sicht) {
                    Text("Nur ich").tag("me")
                    Text("Freunde").tag("fr")
                    Text("Alle").tag("all")
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Sichtbarkeit")
            } footer: {
                Text(sichtText)
            }
            if bearbeiten != nil {
                Section {
                    Button("Fotos ändern") { stufe = 1 }
                    Button("Highlight löschen", role: .destructive) { Task { await loeschen() } }
                }
            }
            if let fehler { Section { Text(fehler).foregroundStyle(Farbe.loeschen) } }
        }
    }

    private var titel: String { gewaehlt.contains { $0.foto == titelbild } ? titelbild : (gewaehlt.first?.foto ?? "") }

    private func lv(_ e: HighlightEintrag) -> Int {
        if e.istStory { return storyStufen[e.ort] ?? 0 }
        guard let d = daten[e.reise], let r = reisen.first(where: { $0.id == e.reise }) else { return 0 }
        return Sichtbarkeit.highlightStufe(d, ort: e.ort, foto: e.foto, ich: ich, besitzer: r.besitzer)
    }

    private var sichtText: String {
        let n = gewaehlt.count, f = gewaehlt.filter { lv($0) >= 1 }.count, a = gewaehlt.filter { lv($0) == 2 }.count
        let foto = n == 1 ? " Foto" : " Fotos"
        switch sicht {
        case "me": return "Nur du siehst dieses Highlight."
        case "fr": return "Freunde sehen \(f) von \(n)\(foto)." + (f < n ? " Kein Foto wird sichtbarer als im Original: private oder nicht veröffentlichte Fotos siehst nur du." : "")
        default: return "Freunde sehen \(f), alle anderen \(a) von \(n)\(foto)." + (f < n ? " Kein Foto wird sichtbarer als im Original: private oder nicht veröffentlichte Fotos siehst nur du." : "")
        }
    }

    // MARK: Laden, Speichern

    private func laden() async {
        sicht = creator ? "all" : "fr"
        let ids = eigene.map(\.id)
        for id in ids {
            if let w = await Self.reiseLesen(id) { daten[id] = w }
        }
        if let b = bearbeiten, let alt = await Self.originalLesen(ich: ich, id: b) {
            name = alt.n; titelbild = alt.cov; sicht = alt.vis; erstellt = alt.at
            gewaehlt = alt.it.filter { e in e.istStory || (daten[e.reise].map { Sichtbarkeit.fotosAlle($0, ort: e.ort).contains(e.foto) } ?? false) }
            stufe = 2
        } else if !vorauswahl.isEmpty {
            gewaehlt = vorauswahl
            titelbild = vorauswahl[0].foto
            stufe = 2
        }
        for e in gewaehlt where e.istStory { storyStufen[e.ort] = await Self.storyStufe(ich: ich, sid: e.ort) }
        laedt = false
    }

    nonisolated static func reiseLesen(_ id: String) async -> JSONWert? {
        guard let d = try? await Firestore.firestore().collection("trips").document(id).collection("priv").document("data").getDocument(),
              let j = d.data()?["json"] as? String else { return nil }
        return try? JSONWert(jsonText: j)
    }

    nonisolated static func originalLesen(ich: String, id: String) async -> (n: String, it: [HighlightEintrag], cov: String, vis: String, at: Double)? {
        guard let d = try? await Firestore.firestore().collection("users").document(ich).collection("hls").document(id).getDocument(),
              let v = d.data() else { return nil }
        let it = (v["it"] as? [[String: Any]] ?? []).compactMap { x -> HighlightEintrag? in
            guard let t = x["t"] as? String, let p = x["p"] as? String, let ph = x["ph"] as? String, !t.isEmpty else { return nil }
            return HighlightEintrag(reise: t, ort: p, foto: ph)
        }
        return (v["n"] as? String ?? "", it, v["cov"] as? String ?? "", v["vis"] as? String ?? "fr", (v["at"] as? NSNumber)?.doubleValue ?? 0)
    }

    private func speichern() async {
        guard !gewaehlt.isEmpty else { fehler = "Wähle mindestens ein Foto"; return }
        let n = String((name.trimmingCharacters(in: .whitespaces).isEmpty ? "Highlight" : name.trimmingCharacters(in: .whitespaces)).prefix(40))
        if Wortfilter.anstoessig(n) { fehler = Wortfilter.hinweis; return }
        arbeitet = true
        defer { arbeitet = false }
        let id = bearbeiten ?? FotoEinordnen.kennung("hl")
        let jetzt = Date().timeIntervalSince1970 * 1000
        let cov = titel
        let it: [[String: String]] = gewaehlt.map { ["t": $0.reise, "p": $0.ort, "ph": $0.foto] }
        do {
            try await Firestore.firestore().collection("users").document(ich).collection("hls").document(id)
                .setData(["n": n, "it": it, "cov": cov, "vis": sicht, "at": Int64(erstellt ?? jetzt), "upd": Int64(jetzt)])
        } catch {
            fehler = "Highlight nicht gespeichert."
            return
        }
        await Self.veroeffentlichen(ich: ich, id: id, n: n, it: gewaehlt, cov: cov, vis: sicht, at: erstellt ?? jetzt, jetzt: jetzt,
                                    reisen: reisen, daten: daten, storyStufen: storyStufen)
        schliessen()
    }

    /// Sichtbarkeit einer eigenen Story für Highlights (Web `hlLv`): a → 2, f → 1, g (Auswahl) → 0
    nonisolated static func storyStufe(ich: String, sid: String) async -> Int {
        guard let d = try? await Firestore.firestore().collection("stories").document(ich).collection("items").document(sid).getDocument(),
              let lv = d.data()?["lv"] as? String else { return 0 }
        return lv == "a" ? 2 : lv == "f" ? 1 : 0
    }

    /// Veröffentlichte Kopien je Stufe neu schreiben (`hlPub`): nur Fotos, die im Original mindestens so sichtbar sind
    static func veroeffentlichen(ich: String, id: String, n: String, it: [HighlightEintrag], cov: String, vis: String, at: Double, jetzt: Double,
                                 reisen: [ReiseKopf], daten: [String: JSONWert], storyStufen: [String: Int]) async {
        func lv(_ e: HighlightEintrag) -> Int {
            if e.istStory { return storyStufen[e.ort] ?? 0 }
            guard let d = daten[e.reise], let r = reisen.first(where: { $0.id == e.reise }) else { return 0 }
            return Sichtbarkeit.highlightStufe(d, ort: e.ort, foto: e.foto, ich: ich, besitzer: r.besitzer)
        }
        let f = vis == "me" ? [] : it.filter { lv($0) >= 1 }
        let a = vis == "all" ? it.filter { lv($0) == 2 } : []
        let profilName = ProfilLader.shared.profil(ich)?.name ?? ""
        for (stufe, l) in [("f", f), ("a", a)] {
            var bilder: [JSONWert] = []
            var summe = 0
            for e in l {
                guard let b = await FotoLader.shared.bild(e.quelle(ich: ich)),
                      let j = StoryErstellen.jpeg(b, kante: 560, guete: 0.72, hoechstens: nil) else { continue }
                let u = "data:image/jpeg;base64," + j.base64EncodedString()
                if summe + u.count > 850_000 && !bilder.isEmpty { break }
                summe += u.count
                let ort = e.istStory ? nil : daten[e.reise]?["places"]?[Sichtbarkeit.wurzel(daten[e.reise] ?? .null, e.ort)]
                bilder.append(.objekt(["u": .text(u), "n": .text(ort?["n"]?.text ?? ""), "c": .text(ort?["c"]?.text ?? ""),
                                       "tr": .text(e.istStory ? "" : (reisen.first { $0.id == e.reise }?.name ?? "")),
                                       "cov": .wahr(e.foto == cov)]))
            }
            // Sendable (JSONWert) über die Actor-Grenze, erst dort in Firestore-Werte umwandeln
            await kopieSetzen(ich: ich, id: id, lv: stufe, daten: bilder.isEmpty ? nil : .objekt([
                "by": .text(ich), "lv": .text(stufe), "n": .text(n), "ph": .liste(bilder),
                "at": .zahl(Double(Int64(at))), "upd": .zahl(Double(Int64(jetzt))), "name": .text(profilName)]))
        }
    }

    /// Story zu einem bestehenden Highlight hinzufügen (`stHlAdd`): Original ergänzen, Kopien neu veröffentlichen
    static func storyHinzu(ich: String, hid: String, sid: String, reisen: [ReiseKopf]) async -> String? {
        guard let alt = await originalLesen(ich: ich, id: hid) else { return "Highlight nicht gefunden." }
        guard !alt.it.contains(.story(sid)) else { return nil }
        let it = alt.it + [.story(sid)]
        let jetzt = Date().timeIntervalSince1970 * 1000
        do {
            try await Firestore.firestore().collection("users").document(ich).collection("hls").document(hid)
                .setData(["n": alt.n, "it": it.map { ["t": $0.reise, "p": $0.ort, "ph": $0.foto] }, "cov": alt.cov.isEmpty ? sid : alt.cov,
                          "vis": alt.vis, "at": Int64(alt.at), "upd": Int64(jetzt)])
        } catch { return "Nicht hinzugefügt." }
        var daten: [String: JSONWert] = [:], stufen: [String: Int] = [:]
        for r in Set(it.filter { !$0.istStory }.map(\.reise)) { if let w = await reiseLesen(r) { daten[r] = w } }
        for e in it where e.istStory { stufen[e.ort] = await storyStufe(ich: ich, sid: e.ort) }
        await veroeffentlichen(ich: ich, id: hid, n: alt.n, it: it, cov: alt.cov.isEmpty ? sid : alt.cov, vis: alt.vis, at: alt.at, jetzt: jetzt,
                               reisen: reisen, daten: daten, storyStufen: stufen)
        return nil
    }

    /// Story aus allen Highlights entfernen (Story gelöscht, `stDel`)
    static func storyEntfernen(ich: String, sid: String, reisen: [ReiseKopf]) async {
        guard let q = try? await Firestore.firestore().collection("users").document(ich).collection("hls").getDocuments() else { return }
        for d in q.documents {
            guard let alt = await originalLesen(ich: ich, id: d.documentID), alt.it.contains(.story(sid)) else { continue }
            let it = alt.it.filter { $0 != .story(sid) }
            let jetzt = Date().timeIntervalSince1970 * 1000
            let cov = alt.cov == sid ? (it.first?.foto ?? "") : alt.cov
            try? await d.reference.setData(["n": alt.n, "it": it.map { ["t": $0.reise, "p": $0.ort, "ph": $0.foto] }, "cov": cov,
                                            "vis": alt.vis, "at": Int64(alt.at), "upd": Int64(jetzt)])
            var daten: [String: JSONWert] = [:], stufen: [String: Int] = [:]
            for r in Set(it.filter { !$0.istStory }.map(\.reise)) { if let w = await reiseLesen(r) { daten[r] = w } }
            for e in it where e.istStory { stufen[e.ort] = await storyStufe(ich: ich, sid: e.ort) }
            await veroeffentlichen(ich: ich, id: d.documentID, n: alt.n, it: it, cov: cov, vis: alt.vis, at: alt.at, jetzt: jetzt,
                                   reisen: reisen, daten: daten, storyStufen: stufen)
        }
    }

    nonisolated static func kopieSetzen(ich: String, id: String, lv: String, daten: JSONWert?) async {
        let ref = Firestore.firestore().collection("hls").document(ich).collection("items").document("\(id)_\(lv)")
        if let d = daten?.firestore as? [String: Any] { try? await ref.setData(d) } else { try? await ref.delete() }
    }

    private func loeschen() async {
        guard let id = bearbeiten else { return }
        await Self.highlightLoeschen(ich: ich, id: id)
        schliessen()
    }

    nonisolated static func highlightLoeschen(ich: String, id: String) async {
        let db = Firestore.firestore()
        try? await db.collection("users").document(ich).collection("hls").document(id).delete()
        try? await db.collection("hls").document(ich).collection("items").document("\(id)_f").delete()
        try? await db.collection("hls").document(ich).collection("items").document("\(id)_a").delete()
    }
}
