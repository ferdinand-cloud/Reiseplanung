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
    @State private var loeschenFrage = false

    private var eigene: [ReiseKopf] {
        reisen.filter { !$0.istBeobachter(ich) && !$0.geloescht && !$0.archiviert }.sorted { $0.start > $1.start }
    }
    private var creator: Bool { ProfilLader.shared.profil(ich)?.creator == true }

    @State private var reiseFilter = ""
    @State private var kategorieFilter = ""

    var body: some View {
        // Aufbau wie Web (hlRender): Schritt 1 „Fotos wählen“ (Filter Reise ⌄ · Top · Kategorien, nummerierte Auswahl, Schloss = privat),
        // Schritt 2 „Neues Highlight“ (großes Titelbild, Name, Titelbild-Leiste, Wer sieht es, Zeile „n Fotos · ändern“, Fertig)
        VStack(spacing: 0) {
            if stufe == 1 {
                BereichKopf(titel: "Fotos wählen",
                            untertitel: gewaehlt.isEmpty ? "aus allen deinen Reisen" : "\(gewaehlt.count) \(gewaehlt.count == 1 ? "Foto" : "Fotos") gewählt")
                auswahlSeite
            } else {
                BereichKopf(titel: bearbeiten == nil ? "Neues Highlight" : "Highlight bearbeiten") {
                    if bearbeiten == nil && vorauswahl.isEmpty {
                        Button { withAnimation(Bewegung.bereich) { stufe = 1 } } label: { Image(systemName: "chevron.left") }
                            .buttonStyle(.glass).buttonBorderShape(.circle)
                            .accessibilityLabel("Zurück")
                    }
                }
                detailSeite
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HauptAktion(titel: stufe == 1 ? "Weiter" : (arbeitet ? "Speichert …" : "Fertig")) {
                if stufe == 1 { withAnimation(Bewegung.bereich) { stufe = 2 } } else { Task { await speichern() } }
            }
            .disabled(gewaehlt.isEmpty || arbeitet)
        }
        .bereich(nurHoch: true)
        .task { await laden() }
    }

    // MARK: Schritt 1: Fotos

    private var alleFotos: [(reise: ReiseKopf, foto: Sichtbarkeit.ReiseFoto)] {
        eigene.flatMap { r in fotosAlle(r).map { (reise: r, foto: $0) } }
    }

    private var auswahlSeite: some View {
        let alle = alleFotos
        let kategorien = alle.reduce(into: [String]()) { l, x in
            if !x.foto.kategorie.isEmpty, x.foto.kategorie != "hotel", !l.contains(x.foto.kategorie) { l.append(x.foto.kategorie) }
        }
        let reiseIds = alle.reduce(into: [String]()) { l, x in if !l.contains(x.reise.id) { l.append(x.reise.id) } }
        let privat = alle.contains { x in passt(x.reise, x.foto) && lv(HighlightEintrag(reise: x.reise.id, ort: x.foto.ort, foto: x.foto.foto)) == 0 }
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        Menu {
                            Picker("Reise", selection: $reiseFilter) {
                                Text("Alle Reisen").tag("")
                                ForEach(reiseIds, id: \.self) { id in Text(eigene.first { $0.id == id }?.name ?? "Reise").tag(id) }
                            }
                        } label: {
                            chip(reiseFilter.isEmpty ? "Alle Reisen" : (eigene.first { $0.id == reiseFilter }?.name ?? "Reise"),
                                 symbol: "suitcase", an: !reiseFilter.isEmpty, pfeil: true)
                        }
                        Button { nurTop.toggle() } label: { chip("Top", symbol: nurTop ? "star.fill" : "star", an: nurTop) }
                            .buttonStyle(.plain)
                        ForEach(kategorien, id: \.self) { k in
                            Button { kategorieFilter = kategorieFilter == k ? "" : k } label: { chip(Kategorie.name(k), an: kategorieFilter == k) }
                                .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                }
                .scrollGrundAus()
                .scrollIndicators(.hidden)
                if laedt { ProgressView().frame(maxWidth: .infinity).padding(.top, 40) }
                else if alle.isEmpty {
                    ContentUnavailableView("Noch keine Fotos in deinen Reisen", systemImage: "camera",
                                           description: Text("Füge Orten Fotos hinzu, dann kannst du sie hier zu Highlights sammeln."))
                } else if !alle.contains(where: { passt($0.reise, $0.foto) }) {
                    Text("Keine Fotos für diesen Filter.").font(.subheadline).foregroundStyle(Farbe.leise).padding(.horizontal, 16)
                }
                ForEach(eigene) { r in
                    let l = fotosAlle(r).filter { passt(r, $0) }
                    if !l.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text(r.name).font(.subheadline.weight(.semibold)).foregroundStyle(Farbe.leise)
                                if !r.start.isEmpty { Text(Ankuendigen.wann(r.start, r.ende)).font(.subheadline).foregroundStyle(Farbe.leise) }
                            }
                            .padding(.horizontal, 4)
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 4) {
                                ForEach(l) { f in kachel(r.id, f) }
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
                if privat {
                    Label("Privates Foto: bleibt im Highlight nur für dich sichtbar.", systemImage: "lock")
                        .font(.footnote).foregroundStyle(Farbe.leise).padding(.horizontal, 20)
                }
            }
            .padding(.vertical, 8)
        }
        .scrollGrundAus()
    }

    private func passt(_ r: ReiseKopf, _ f: Sichtbarkeit.ReiseFoto) -> Bool {
        (reiseFilter.isEmpty || r.id == reiseFilter) && (kategorieFilter.isEmpty || f.kategorie == kategorieFilter) && (!nurTop || f.top)
    }

    private func chip(_ t: String, symbol: String? = nil, an: Bool, pfeil: Bool = false) -> some View {
        HStack(spacing: 6) {
            if let symbol { Image(systemName: symbol).fein(14) }
            Text(t).lineLimit(1)
            if pfeil { Image(systemName: "chevron.down").font(.caption2.weight(.semibold)) }
        }
        .font(.subheadline)
        .padding(.horizontal, 14).frame(height: 34)
        .foregroundStyle(an ? Farbe.aufAkzent : Farbe.text)
        .background(Capsule().fill(an ? AnyShapeStyle(Farbe.akzent) : AnyShapeStyle(Farbe.feld)))
        .accessibilityAddTraits(an ? .isSelected : [])
    }

    private func fotosAlle(_ r: ReiseKopf) -> [Sichtbarkeit.ReiseFoto] {
        guard let d = daten[r.id] else { return [] }
        return Sichtbarkeit.reiseFotos(d, ich: ich, besitzer: r.besitzer)
    }

    private func kachel(_ reise: String, _ f: Sichtbarkeit.ReiseFoto) -> some View {
        let e = HighlightEintrag(reise: reise, ort: f.ort, foto: f.foto)
        let nr = gewaehlt.firstIndex(of: e)
        let privat = lv(e) == 0
        return Button {
            if let nr { gewaehlt.remove(at: nr) } else { gewaehlt.append(e) }
        } label: {
            Color.clear.aspectRatio(1, contentMode: .fit)
                .overlay { FotoFlaeche(quelle: .reise(reise: reise, foto: f.foto), kante: 130) }
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .padding(nr != nil ? 6 : 0)
                .background(nr != nil ? Farbe.feld : .clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(alignment: .topTrailing) {
                    ZStack {
                        Circle().fill(nr != nil ? AnyShapeStyle(Farbe.akzent) : AnyShapeStyle(.black.opacity(0.2)))
                        Circle().stroke(.white, lineWidth: 1.5)
                        if let nr { Text("\(nr + 1)").font(.caption2.bold()).foregroundStyle(Farbe.aufAkzent) }
                    }
                    .frame(width: 22, height: 22).padding(8)
                }
                .overlay(alignment: .bottom) {
                    HStack {
                        Text(f.name).font(.caption2).foregroundStyle(.white).shadow(radius: 2).lineLimit(1)
                        Spacer(minLength: 2)
                        if privat {
                            Image(systemName: "lock").font(.system(size: 10, weight: .semibold)).foregroundStyle(.white)
                                .frame(width: 20, height: 20).background(.black.opacity(0.35), in: Circle())
                        }
                    }
                    .padding(nr != nil ? 10 : 5)
                }
                .animation(Bewegung.ploppen, value: nr)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(f.name + (privat ? ", privat" : ""))
        .accessibilityAddTraits(nr != nil ? .isSelected : [])
    }

    // MARK: Schritt 2: Name, Titelbild, Sichtbarkeit

    private var detailSeite: some View {
        let reisenAnzahl = Set(gewaehlt.map(\.reise)).count
        return List {
            Section {
                VStack(spacing: 16) {
                    // großes Titelbild im Kreis mit Akzent-Ring (Web .hl-big)
                    Group {
                        if let e = gewaehlt.first(where: { $0.foto == titel }) {
                            FotoFlaeche(quelle: e.quelle(ich: ich), kante: 260)
                        } else {
                            Farbe.feld.overlay { Image(systemName: "star").fein(34).foregroundStyle(Farbe.leise) }
                        }
                    }
                    .frame(width: 120, height: 120)
                    .clipShape(Circle())
                    .padding(4)
                    .overlay(Circle().stroke(Farbe.akzent, lineWidth: 1.5))
                    TextField("Name, z. B. Food", text: $name)
                        .padding(.horizontal, 18).frame(height: 46)
                        .background(Farbe.feld, in: Capsule())
                        .onChange(of: name) { _, n in if n.count > 40 { name = String(n.prefix(40)) } }
                        .accessibilityLabel("Name des Highlights")
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }
            if gewaehlt.count > 1 {
                Section("Titelbild") {
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(gewaehlt, id: \.self) { e in
                                Button { titelbild = e.foto } label: {
                                    FotoFlaeche(quelle: e.quelle(ich: ich), kante: 64)
                                        .frame(width: 54, height: 54)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(titel == e.foto ? Farbe.akzent : .clear, lineWidth: 3))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Als Titelbild")
                                .accessibilityAddTraits(titel == e.foto ? .isSelected : [])
                            }
                        }
                        .padding(.vertical, 3).padding(.horizontal, 2)
                    }
                    .scrollGrundAus()
                    .scrollIndicators(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                }
            }
            Section {
                Picker("Wer sieht es", selection: $sicht) {
                    Label("Nur ich", systemImage: "lock").tag("me")
                    Label("Freunde", systemImage: "person.2").tag("fr")
                    Label("Alle", systemImage: "globe").tag("all")
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
            } header: {
                Text("Wer sieht es")
            } footer: {
                Text(sichtText)
            }
            Section {
                Button { withAnimation(Bewegung.bereich) { stufe = 1 } } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "camera").fein(16).foregroundStyle(Farbe.text)
                            .frame(width: 32, height: 32).background(Farbe.feld, in: Circle())
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(gewaehlt.count) \(gewaehlt.count == 1 ? "Foto" : "Fotos")").foregroundStyle(Farbe.text)
                            Text("aus \(reisenAnzahl) \(reisenAnzahl == 1 ? "Reise" : "Reisen") · ändern").font(.subheadline).foregroundStyle(Farbe.leise)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Farbe.leise.opacity(0.7))
                    }
                }
            }
            if bearbeiten != nil {
                Section {
                    Button("Highlight löschen", role: .destructive) { loeschenFrage = true }
                        .frame(maxWidth: .infinity)
                }
            }
            if let fehler { Section { Text(fehler).foregroundStyle(Farbe.loeschen) } }
        }
        .confirmationDialog("Highlight löschen?", isPresented: $loeschenFrage, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) { Task { await loeschen() } }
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
        if let b = bearbeiten {
            stufe = 2
            // Ohne vollständigen Stand nichts zum Speichern anbieten: Fotos nicht ladbarer Reisen fielen still weg und waren
            // nach „Fertig“ aus dem Highlight verschwunden (Analyse 31.12.2026).
            guard let alt = await Self.originalLesen(ich: ich, id: b),
                  !alt.it.contains(where: { e in
                      !e.istStory && daten[e.reise] == nil && (reisen.isEmpty || ids.contains(e.reise))
                  }) else {
                fehler = "Das Highlight ist gerade nicht vollständig ladbar. Schließe es und versuche es mit Verbindung noch einmal."
                laedt = false
                return
            }
            name = alt.n; titelbild = alt.cov; sicht = alt.vis; erstellt = alt.at
            gewaehlt = alt.it.filter { e in e.istStory || (daten[e.reise].map { Sichtbarkeit.fotosAlle($0, ort: e.ort).contains(e.foto) } ?? false) }
        } else if !vorauswahl.isEmpty {
            gewaehlt = vorauswahl
            titelbild = vorauswahl[0].foto
            stufe = 2
        }
        for e in gewaehlt where e.istStory { storyStufen[e.ort] = await Self.storyStufe(ich: ich, sid: e.ort) }
        laedt = false
    }

    nonisolated static func reiseLesen(_ id: String) async -> JSONWert? {
        if let v = await TeilenVorschau.reisen { return v[id] }   // Bildvergleich ohne Firebase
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
        guard !Beispielschutz.gesperrt() else { return }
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
        if Beispielschutz.an { return Beispielschutz.text }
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
        guard !Beispielschutz.an else { return }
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
        guard !Beispielschutz.an else { return }
        let ref = Firestore.firestore().collection("hls").document(ich).collection("items").document("\(id)_\(lv)")
        if let d = daten?.firestore as? [String: Any] { try? await ref.setData(d) } else { try? await ref.delete() }
    }

    private func loeschen() async {
        guard let id = bearbeiten else { return }
        await Self.highlightLoeschen(ich: ich, id: id)
        schliessen()
    }

    nonisolated static func highlightLoeschen(ich: String, id: String) async {
        guard !Beispielschutz.an else { return }
        let db = Firestore.firestore()
        try? await db.collection("users").document(ich).collection("hls").document(id).delete()
        try? await db.collection("hls").document(ich).collection("items").document("\(id)_f").delete()
        try? await db.collection("hls").document(ich).collection("items").document("\(id)_a").delete()
    }
}
