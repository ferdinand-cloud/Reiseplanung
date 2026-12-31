import SwiftUI
import MapKit
import FirebaseFirestore
import YovamoKern

// Zuständig: Thread „Stories und Ankündigen in der iPhone-App bauen“.
// Tipps-Eingang der eigenen Ankündigung (anTipsHTML: nach Absender gruppiert, je Tipp Merken/Behalten oder Ausblenden, kein „Alle merken“),
// Ankündigung anderer ansehen (anShow) und Tipp schicken (anSendHTML: Reiter Ort/Text, eigene besuchte Orte im Gebiet zuerst, sonst Suche).

/// Bereiche, die aus Story/Profil/Entdecken geöffnet werden
nonisolated enum StoryBereich: Identifiable, Hashable {
    /// `ansehen`: fremde Ankündigung zuerst ansehen (anShow); `tippSchicken`: gleich das Formular (Knopf „Tipp schicken“)
    case gesehen(String), highlight(String), tipps(String), tippSchicken(String), ansehen(String)
    var id: String {
        switch self {
        case .ansehen(let s): "a:" + s
        case .gesehen(let s): "g:" + s
        case .highlight(let s): "h:" + s
        case .tipps(let s): "t:" + s
        case .tippSchicken(let s): "s:" + s
        }
    }
}

// MARK: - Tipps-Eingang

struct TippsSeite: View {
    let pid: String
    @State private var ausgeblendetZeigen = false
    @State private var bearbeiten: ReiseKopf?
    @State private var beendenFrage = false
    @State private var meldung: String?
    @State private var chat: String?
    /// Filter Alle/Freunde/Extern (Ferdinand 16.12.2026, Web antipf), nur wenn es externe Tipps gibt
    @State private var filter = "a"
    private var m: AnkuendigenModell { .shared }

    /// Tavi im Kopf der Tipps (Web 28-tavi-bereiche.js, docs/funktionen/08 Nr. 1)
    private var tavi: TaviKontext {
        let t = m.tipps(fuer: pid).filter { $0.stand != "h" }
        return .tipps(ziel: m.ankuendigung(pid)?.ziel ?? "", id: pid, anzahl: t.count, personen: Set(t.map(\.von)).count)
    }

    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: "Tipps · " + (m.ankuendigung(pid)?.ziel ?? "")) {
                TaviKnopf(kontext: tavi, mitBlase: false)
            }
            if let x = m.ankuendigung(pid) { inhalt(x) } else {
                ContentUnavailableView("Diese Ankündigung gibt es nicht mehr.", systemImage: "airplane")
            }
        }
        // Tavi-Hinweis als Blase statt Popover (FALLEN 4, wie Planer-Thread)
        .overlay(alignment: .topTrailing) { TaviHinweisBlase(kontext: tavi).padding(.top, 56) }
        .bereich()
        .sheet(item: $bearbeiten) { r in AnkuendigenBlatt(reise: r, bearbeiten: pid) }
        .reisechatSeite($chat)
        .confirmationDialog("Ankündigung beenden?", isPresented: $beendenFrage, titleVisibility: .visible) {
            Button("Beenden", role: .destructive) { Task { await m.beenden(pid) } }
        } message: {
            Text("Freunde sehen sie danach nicht mehr und können keine Tipps mehr schicken. Erhaltene Tipps bleiben.")
        }
    }

    private func inhalt(_ x: Ankuendigung) -> some View {
        let aktiv = x.aktiv(heute: m.heute)
        let roh = m.tipps(fuer: x.id)
        let nExt = roh.filter { m.extern($0) }.count
        let alle = filter == "a" || nExt == 0 ? roh : roh.filter { m.extern($0) == (filter == "e") }
        let sichtbar = alle.filter { $0.stand != "h" }, versteckt = alle.filter { $0.stand == "h" }
        let geteilt = m.weitergeleitet(x.id)
        let von = sichtbar.reduce(into: [String]()) { l, t in if !l.contains(t.von) { l.append(t.von) } }
        return List {
            Section {
                if aktiv {
                    Button { Task { bearbeiten = await Self.reiseKopf(x.quelle) } } label: {
                        kopf(x, aktiv: true)
                    }
                } else {
                    kopf(x, aktiv: false)
                }
            }
            // „Geteilt von … · N weitere Personen erreicht“ (Web anFwSumRow)
            if !geteilt.isEmpty {
                Section {
                    let wer = geteilt.reduce(into: [String]()) { l, f in if !l.contains(f.via) { l.append(f.via) } }
                    HStack(spacing: 12) {
                        Image(systemName: "square.and.arrow.up").foregroundStyle(Farbe.leise).frame(width: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Geteilt von " + wer.prefix(3).map { u in name(u, geteilt.first { $0.via == u }?.name ?? "") }.joined(separator: ", ")
                                 + (wer.count > 3 ? " und \(wer.count - 3) weiteren" : "")).foregroundStyle(Farbe.text)
                            Text("\(geteilt.count) weitere \(geteilt.count == 1 ? "Person" : "Personen") erreicht").font(.caption).foregroundStyle(Farbe.leise)
                        }
                    }
                }
            }
            if nExt > 0 {
                Section {
                    Picker("Tipps von", selection: $filter) {
                        Text("Alle \(roh.count)").tag("a")
                        Text("Freunde \(roh.count - nExt)").tag("f")
                        Text("Extern \(nExt)").tag("e")
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
            }
            if sichtbar.isEmpty {
                Section {
                    Label(alle.isEmpty ? "Noch keine Tipps. Sobald dir jemand etwas schickt, steht es hier." : "Alle Tipps ausgeblendet.",
                          systemImage: "lightbulb")
                        .foregroundStyle(Farbe.leise)
                }
            }
            ForEach(von, id: \.self) { u in
                let l = sichtbar.filter { $0.von == u }
                Section {
                    ForEach(l) { t in zeile(t) }
                } header: {
                    HStack(spacing: 8) {
                        ProfilBild(uid: u, groesse: 22)
                        Text(name(u, l.first?.name ?? "")).font(.subheadline.weight(.semibold)).foregroundStyle(Farbe.text)
                        Text("· " + MitteilungText.vor(l.first?.um ?? 0, jetzt: Date().timeIntervalSince1970 * 1000)).font(.caption)
                        // extern: „über @Anna“ bzw. „Extern“ (Ferdinand 16.12.2026)
                        if let t0 = l.first, m.extern(t0) {
                            Text(t0.ueber.isEmpty ? "Extern" : "über " + name(t0.ueber, geteilt.first { $0.via == t0.ueber }?.name ?? ""))
                                .font(.caption2.weight(.medium)).foregroundStyle(Farbe.leise)
                                .padding(.horizontal, 6).padding(.vertical, 2).background(Farbe.feld, in: Capsule())
                        }
                        Spacer()
                        let n = l.filter { $0.stand.isEmpty }.count
                        if n > 0 { Text("\(n)").font(.caption2.bold()).foregroundStyle(Farbe.aufAkzent).padding(.horizontal, 6).padding(.vertical, 2).akzentFlaeche(Capsule()) }
                    }
                    .textCase(nil)
                }
            }
            if !versteckt.isEmpty {
                Section {
                    Button(ausgeblendetZeigen ? "Ausgeblendete verbergen" : "\(versteckt.count) ausgeblendet · zeigen") { ausgeblendetZeigen.toggle() }
                    if ausgeblendetZeigen { ForEach(versteckt) { t in zeile(t) } }
                }
            }
            if let meldung { Section { Text(meldung).font(.footnote).foregroundStyle(Farbe.leise) } }
            // Web: „Ankündigung beenden“ blassrot in voller Breite am Ende
            Section {
                if aktiv {
                    HauptAktion(titel: "Ankündigung beenden", rolle: .destructive) { beendenFrage = true }
                } else {
                    HauptAktion(titel: "Erneut ankündigen", symbol: "paperplane") { Task { bearbeiten = await Self.reiseKopf(x.quelle) } }
                }
            }
            .listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
        }
    }

    private func kopf(_ x: Ankuendigung, aktiv: Bool) -> some View {
        let wer = x.wer == "fr" ? "Alle Freunde" : "\(x.empfaenger.count) \(x.empfaenger.count == 1 ? "Person" : "Personen")"
        let ende = x.endetAm.isEmpty ? "bis du sie beendest" : "endet am \(Ankuendigen.kurz(x.endetAm))"
        return HStack(spacing: 12) {
            Image(systemName: "eye").foregroundStyle(Farbe.leise).frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(aktiv ? "Angekündigt" + (x.von.isEmpty ? "" : " · " + Ankuendigen.wann(x.von, x.bis)) : "Ankündigung beendet")
                    .foregroundStyle(Farbe.text)
                Text(aktiv ? wer + (x.abonnenten ? " · Abonnenten" : "") + " · " + ende : "Erhaltene Tipps bleiben hier")
                    .font(.caption).foregroundStyle(Farbe.leise)
            }
            Spacer()
            if aktiv { Image(systemName: "chevron.right").font(.caption).foregroundStyle(Farbe.leise) }
        }
    }

    private func name(_ u: String, _ ersatz: String) -> String {
        let n = ProfilLader.shared.name(u)
        return n.isEmpty ? (ersatz.isEmpty ? "Jemand" : "@" + ersatz) : "@" + n
    }

    private func zeile(_ t: Tipp) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if t.istText {
                Label { Text(t.notiz).foregroundStyle(Farbe.text) } icon: { Image(systemName: "text.alignleft").fein(15).foregroundStyle(Farbe.text).frame(width: 32, height: 32).background(Farbe.feld, in: Circle()) }
            } else {
                HStack(spacing: 10) {
                    Image(systemName: Kategorie.symbol(t.kategorie)).fein(15).foregroundStyle(Farbe.text).frame(width: 32, height: 32).background(Farbe.feld, in: Circle())
                    VStack(alignment: .leading, spacing: 1) {
                        Text(t.ortName.isEmpty ? "Ort" : t.ortName).foregroundStyle(Farbe.text)
                        let sub = [Kategorie.name(t.kategorie), t.adresse].filter { !$0.isEmpty }.joined(separator: " · ")
                        if !sub.isEmpty { Text(sub).font(.caption).foregroundStyle(Farbe.leise).lineLimit(1) }
                    }
                    Spacer()
                    if !t.bewertung.isEmpty {
                        Text(t.bewertung).font(.caption.weight(.semibold)).foregroundStyle(Farbe.text)
                            .padding(.horizontal, 8).padding(.vertical, 3).background(Farbe.feld, in: Capsule())
                    }
                }
                if !t.notiz.isEmpty { Text("„\(t.notiz)“").font(.subheadline).foregroundStyle(Farbe.text).padding(.leading, 42) }
            }
            HStack(spacing: 8) {
                switch t.stand {
                case "m":
                    Label(t.istText ? "Behalten" : "Gemerkt", systemImage: "checkmark").font(.caption.weight(.medium)).foregroundStyle(Farbe.akzent)
                case "h":
                    Button("Wieder zeigen") { setzen(t, "") }.buttonStyle(.bordered).controlSize(.small)
                default:
                    Button { setzen(t, "m") } label: {
                        // Kein Label: in der Liste blieb davon nur das Symbol, blau auf blau, der Knopf war leer (31.12.2026)
                        HStack(spacing: 5) { Image(systemName: "bookmark"); Text(t.istText ? "Behalten" : "Merken") }.foregroundStyle(Farbe.aufAkzent)
                    }
                        .buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
                        .lineLimit(1).fixedSize()   // brach als „Mer ken“ ohne Symbol um (Abgleich 16.12.)
                    Button("Ausblenden") { setzen(t, "h") }.buttonStyle(.bordered).buttonBorderShape(.capsule).tint(Farbe.text)
                        .lineLimit(1).fixedSize()
                }
                // Freunde: normaler Chat; Externe: Chat als Anfrage (Ferdinand 16.12.2026, Regeln 23)
                if !Sicherheit.shared.istBlockiert(t.von) {
                    Button {
                        ChatModell.shared.starten(uid: m.ich)
                        Task {
                            if let cid = await m.chatAnfrage(mit: t.von, pid: t.pid, ziel: m.ankuendigung(t.pid)?.ziel ?? "") { chat = cid }
                            else { meldung = "Schreiben geht hier gerade nicht." }
                        }
                    } label: { Image(systemName: "bubble.left") }
                        .buttonStyle(.bordered).buttonBorderShape(.circle).tint(Farbe.text)
                        .accessibilityLabel("Im Chat antworten")
                }
            }
            .padding(.leading, 42)
        }
        .padding(.vertical, 4)
    }

    private func setzen(_ t: Tipp, _ st: String) {
        Task { if let f = await m.tippStand(t, st) { meldung = f } }
    }

    /// Kopf einer Reise oder eines Ziels (auch Ziele, die die Reisen-Liste nicht zeigt)
    static func reiseKopf(_ id: String) async -> ReiseKopf? {
        guard !id.isEmpty, let d = try? await Firestore.firestore().collection("trips").document(id).getDocument(), d.exists, let v = d.data() else { return nil }
        return ReiseKopf(id: id, felder: v)
    }
}

// MARK: - Ankündigung anderer: ansehen und Tipp schicken

struct TippSchicken: View {
    /// planIn-Kennung `{by}_{pid}`
    let schluessel: String
    @Environment(\.dismiss) private var schliessen
    @State private var reiter = "p"
    @State private var text = ""
    @State private var eigene: [TippOrt] = []
    @State private var gewaehlt: [TippOrt] = []
    @State private var notizen: [String: String] = [:]
    @State private var suche = OrtSucheModell()
    @State private var arbeitet = false
    @State private var fehler: String?
    @State private var schreiben = false
    @State private var weiterleitenOffen = false
    @State private var chat: String?
    @State private var hinweis: String?
    private var m: AnkuendigenModell { .shared }

    init(schluessel: String, direkt: Bool = false) {
        self.schluessel = schluessel
        _schreiben = State(initialValue: direkt)
    }

    var body: some View {
        VStack(spacing: 0) {
            if let x = m.fremde(schluessel), x.aktiv(heute: m.heute) {
                if schreiben {
                    BereichKopf(titel: "Tipp für \(name(x))", untertitel: x.orte.first?["n"]?.text.flatMap { $0.isEmpty ? nil : $0 } ?? x.ziel)
                    formular(x)
                } else {
                    BereichKopf(titel: "Reise-Ankündigung")
                    ansicht(x)
                }
            } else {
                BereichKopf(titel: "Reise-Ankündigung")
                ContentUnavailableView("Diese Ankündigung ist beendet.", systemImage: "airplane")
            }
        }
        .bereich(nurHoch: schreiben)
        .sheet(isPresented: $weiterleitenOffen) {
            if let x = m.fremde(schluessel) { WeiterleitenBlatt(ankuendigung: x) { hinweis = $0 } }
        }
        .fullScreenCover(item: Binding(get: { chat.map(ChatZielId.init) }, set: { chat = $0?.id })) { z in ReisechatVollbild(cid: z.id) }
        .task {
            if let v = TeilenVorschau.tippOrte { eigene = v; return }   // Bildvergleich ohne Firebase
            guard let x = m.fremde(schluessel) else { return }
            await m.gesendetLaden(x)
            eigene = await Self.eigeneOrte(ich: m.ich, gebiete: x.orte)
        }
    }

    private func name(_ x: FremdeAnkuendigung) -> String {
        let n = ProfilLader.shared.name(x.von)
        return n.isEmpty ? (x.name.isEmpty ? "Jemand" : "@" + x.name) : "@" + n
    }

    /// Ankündigung ansehen (`anShow`)
    private func ansicht(_ x: FremdeAnkuendigung) -> some View {
        let n = m.gesendet[x.schluessel] ?? 0
        return ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    ProfilBild(uid: x.von, groesse: 52)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Fährt nach \(x.ziel)").font(.title3.weight(.semibold)).foregroundStyle(Farbe.text)
                        Text(name(x) + " · " + Ankuendigen.wann(x.start, x.ende)).font(.subheadline).foregroundStyle(Farbe.leise)
                    }
                }
                if !x.nachricht.isEmpty {
                    Text("„\(x.nachricht)“").font(.body).foregroundStyle(Farbe.text)
                }
                // weitergeleitet: „Geteilt von @…“ (Web .an-via)
                if !x.ueber.isEmpty {
                    Label("Geteilt von " + (ProfilLader.shared.name(x.ueber).isEmpty ? (x.ueberName.isEmpty ? "einem Freund" : "@" + x.ueberName) : "@" + ProfilLader.shared.name(x.ueber)),
                          systemImage: "square.and.arrow.up")
                        .font(.footnote).foregroundStyle(Farbe.leise)
                }
                if n > 0 {
                    Label("Du hast schon \(n) \(n == 1 ? "Tipp" : "Tipps") geschickt", systemImage: "checkmark")
                        .font(.footnote).foregroundStyle(Farbe.leise)
                }
                // Schreiben · Weiterleiten · In meiner Story teilen (Web .an-shr, Ferdinand 16.12.2026)
                HStack(spacing: 18) {
                    rund("Schreiben", "bubble.left") {
                        ChatModell.shared.starten(uid: m.ich)
                        Task {
                            if let cid = await m.chatAnfrage(mit: x.von, pid: x.pid, ziel: x.ziel, ueber: x.ueber, ueberName: x.ueberName) { chat = cid }
                            else { hinweis = "Schreiben geht hier nicht. Schick einen Tipp über die Ankündigung." }
                        }
                    }
                    if x.teilbar {
                        rund("Weiterleiten", "paperplane") { weiterleitenOffen = true }
                        rund("In meiner Story", "plus.circle") {
                            Task { hinweis = await m.inStoryTeilen(x) ? "In deiner Story geteilt" : "Teilen hat nicht geklappt." }
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                if let hinweis { Text(hinweis).font(.footnote).foregroundStyle(Farbe.leise).frame(maxWidth: .infinity) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
        }
        .scrollGrundAus()
        .hauptAktionUnten {
            HauptAktion(titel: "Tipp schicken", symbol: "lightbulb") { withAnimation(Bewegung.bereich) { schreiben = true } }
        }
    }

    /// runder Knopf mit Beschriftung darunter (wie Web .an-rb)
    private func rund(_ titel: String, _ symbol: String, _ tun: @escaping () -> Void) -> some View {
        Button(action: tun) {
            VStack(spacing: 6) {
                Image(systemName: symbol).fein(17).foregroundStyle(Farbe.text).frame(width: 48, height: 48).background(Farbe.feld, in: Circle())
                Text(titel).font(.caption).foregroundStyle(Farbe.text)
            }
        }
        .buttonStyle(.plain)
    }

    private var anzahl: Int { reiter == "t" ? (text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0 : 1) : gewaehlt.count }

    /// Tipp schicken (`anSendHTML`)
    private func formular(_ x: FremdeAnkuendigung) -> some View {
        let gebiet = x.orte.first?["n"]?.text.flatMap { $0.isEmpty ? nil : $0 } ?? x.ziel
        return List {
            Section {
                Picker("Art", selection: $reiter) {
                    Label("Ort", systemImage: "mappin").tag("p")
                    Label("Text", systemImage: "text.alignleft").tag("t")
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            }
            if reiter == "t" {
                Section {
                    TextField("z. B. Anreise, Tickets, Wetter, was man wissen sollte …", text: $text, axis: .vertical)
                        .lineLimit(5...10)
                        .onChange(of: text) { _, t in if t.count > 600 { text = String(t.prefix(600)) } }
                } footer: {
                    Text("Allgemeine Hinweise ohne Ort. Nur \(name(x)) sieht deinen Tipp.")
                }
            } else {
                Section {
                    Suchfeld(prompt: "Ort in \(gebiet) suchen", text: $suche.text)
                        .onChange(of: suche.text) { suche.suchen(umgebung: Self.region(x.orte)) }
                    if suche.text.trimmingCharacters(in: .whitespaces).count >= 2 {
                        if suche.laedt && suche.treffer.isEmpty { Text("Sucht …").foregroundStyle(Farbe.leise) }
                        else if let f = suche.fehler { Text(f).foregroundStyle(Farbe.leise) }
                        ForEach(suche.treffer) { r in
                            Button {
                                let o = TippOrt(id: "s:\(r.name.lowercased())@\(String(format: "%.4f,%.4f", r.breite, r.laenge))", name: r.name,
                                                kategorie: r.kategorie, breite: r.breite, laenge: r.laenge, adresse: r.adresse)
                                if !gewaehlt.contains(where: { $0.id == o.id }) { gewaehlt.append(o) }
                                suche.text = ""
                            } label: {
                                HStack {
                                    Image(systemName: Kategorie.symbol(r.kategorie)).foregroundStyle(Farbe.leise).frame(width: 24)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(r.name).foregroundStyle(Farbe.text)
                                        if !r.adresse.isEmpty { Text(r.adresse).font(.caption).foregroundStyle(Farbe.leise).lineLimit(1) }
                                    }
                                    Spacer()
                                    Image(systemName: "plus").foregroundStyle(Farbe.akzent)
                                }
                            }
                        }
                    }
                }
                let extra = gewaehlt.filter { o in !eigene.contains(where: { $0.id == o.id }) }
                if !extra.isEmpty {
                    Section("Ausgewählt") { ForEach(extra) { o in ortZeile(o) } }
                }
                Section {
                    if eigene.isEmpty {
                        Text("Du warst hier noch nicht. Suche oben nach Orten, die du empfehlen willst.").foregroundStyle(Farbe.leise)
                    }
                    ForEach(eigene) { o in ortZeile(o) }
                } header: {
                    Text("Deine Orte in \(gebiet)")
                } footer: {
                    Label("Nur \(name(x)) sieht deine Tipps.", systemImage: "lock")
                }
            }
            if let fehler { Section { Text(fehler).foregroundStyle(Farbe.loeschen) } }
        }
        .hauptAktionUnten {
            HauptAktion(titel: arbeitet ? "Sendet …" : (anzahl > 1 ? "\(anzahl) Tipps schicken" : "Tipp schicken"), symbol: "paperplane") {
                Task { await senden(x) }
            }
            .disabled(anzahl == 0 || arbeitet)
        }
    }

    @ViewBuilder private func ortZeile(_ o: TippOrt) -> some View {
        let an = gewaehlt.contains { $0.id == o.id }
        Button {
            if an { gewaehlt.removeAll { $0.id == o.id } } else { gewaehlt.append(o) }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: Kategorie.symbol(o.kategorie)).fein(15).foregroundStyle(Farbe.text).frame(width: 32, height: 32).background(Farbe.feld, in: Circle())
                VStack(alignment: .leading, spacing: 1) {
                    Text(o.name).foregroundStyle(Farbe.text)
                    let sub = [Kategorie.name(o.kategorie), o.adresse].filter { !$0.isEmpty }.joined(separator: " · ")
                    if !sub.isEmpty { Text(sub).font(.caption).foregroundStyle(Farbe.leise).lineLimit(1) }
                }
                Spacer()
                if !o.bewertung.isEmpty {
                    Text(o.bewertung).font(.caption.weight(.semibold)).foregroundStyle(Farbe.text)
                        .padding(.horizontal, 8).padding(.vertical, 3).background(Farbe.feld, in: Capsule())
                }
                Image(systemName: an ? "checkmark.circle.fill" : "circle").foregroundStyle(an ? Farbe.akzent : Farbe.leise)
            }
        }
        .accessibilityAddTraits(an ? .isSelected : [])
        if an {
            TextField("Notiz (optional)", text: Binding(get: { notizen[o.id] ?? "" }, set: { notizen[o.id] = String($0.prefix(400)) }), axis: .vertical)
                .lineLimit(2...4)
                .padding(12)
                .background(Farbe.feld, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.leading, 42)
        }
    }

    private func senden(_ x: FremdeAnkuendigung) async {
        let ich = m.ich, meinName = m.meinName, jetzt = Date().timeIntervalSince1970 * 1000
        let texte = reiter == "t" ? [text] : gewaehlt.map { notizen[$0.id] ?? "" }
        if texte.contains(where: { Wortfilter.anstoessig($0) }) { fehler = Wortfilter.hinweis; return }
        let docs: [[String: JSONWert]] = reiter == "t"
            ? [Ankuendigen.tippText(text, ich: ich, name: meinName, pid: x.pid, jetzt: jetzt)]
            : gewaehlt.map { Ankuendigen.tippOrt($0, notiz: notizen[$0.id] ?? "", ich: ich, name: meinName, pid: x.pid, jetzt: jetzt) }
        arbeitet = true
        defer { arbeitet = false }
        if let f = await m.tippsSenden(an: x, dokumente: docs) { fehler = f } else { schliessen() }
    }

    /// Kartenausschnitt für die Suche: erstes Gebiet der Ankündigung
    static func region(_ orte: [JSONWert]) -> MKCoordinateRegion? {
        guard let o = orte.first else { return nil }
        if let bb = o["bb"]?.liste?.compactMap(\.zahl), bb.count == 4 {
            return MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: (bb[1] + bb[3]) / 2, longitude: (bb[0] + bb[2]) / 2),
                                      span: MKCoordinateSpan(latitudeDelta: max(0.05, bb[3] - bb[1]), longitudeDelta: max(0.05, bb[2] - bb[0])))
        }
        guard let la = o["la"]?.alsBreite, let lo = o["lo"]?.alsLaenge else { return nil }
        let r = (o["r"]?.zahl ?? Ankuendigen.umkreis) / 111_000 * 2
        return MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: la, longitude: lo), span: MKCoordinateSpan(latitudeDelta: r, longitudeDelta: r))
    }

    /// eigene besuchte, bewertete Orte im Gebiet (nur eigene Reisen, keine Ziele, nicht als Beobachter)
    static func eigeneOrte(ich: String, gebiete: [JSONWert]) async -> [TippOrt] {
        guard !gebiete.isEmpty else { return [] }
        let koepfe = await StoryVerwalten.eigeneReisen(ich).filter { !$0.istBeobachter(ich) }
        var reisen: [(id: String, reise: Reise, besitzer: String)] = []
        for k in koepfe {
            if let w = await HighlightErstellen.reiseLesen(k.id) { reisen.append((k.id, Reise(id: k.id, roh: w), k.besitzer)) }
        }
        return Ankuendigen.eigeneOrte(reisen, gebiete: gebiete, ich: ich)
    }
}

// MARK: - Ankündigung in der Story (anStoryHTML)

// MARK: - Weiterleiten an eigene Freunde (Web anFwOpen/anFwHTML)

struct WeiterleitenBlatt: View {
    let ankuendigung: FremdeAnkuendigung
    var fertig: (String) -> Void
    @Environment(\.dismiss) private var schliessen
    @State private var gewaehlt: Set<String> = []
    @State private var suche = ""
    @State private var arbeitet = false
    private var m: AnkuendigenModell { .shared }

    var body: some View {
        let schon = m.weitergeleitetAn[ankuendigung.schluessel] ?? []
        let alle = m.weiterleitKandidaten(ankuendigung)
        let q = suche.trimmingCharacters(in: .whitespaces).lowercased()
        let liste = q.isEmpty ? alle : alle.filter { ProfilLader.shared.name($0).lowercased().contains(q) }
        VStack(spacing: 0) {
            BereichKopf(titel: "Weiterleiten", untertitel: "Fährt nach " + ankuendigung.ziel)
            List {
                Section {
                    Suchfeld(prompt: "Freunde suchen", text: $suche)
                } footer: {
                    Text("Deine Freunde sehen die Ankündigung mit „Geteilt von dir“ und können Tipps schicken. Weiterleiten können sie sie nicht.")
                }
                if alle.isEmpty {
                    Text("Du hast noch keine Freunde, an die du weiterleiten kannst.").foregroundStyle(Farbe.leise)
                }
                ForEach(liste, id: \.self) { u in
                    let an = gewaehlt.contains(u), fertigDa = schon.contains(u)
                    Button {
                        if an { gewaehlt.remove(u) } else { gewaehlt.insert(u) }
                    } label: {
                        HStack(spacing: 10) {
                            ProfilBild(uid: u, groesse: 34)
                            Text("@" + ProfilLader.shared.name(u)).foregroundStyle(Farbe.text)
                            Spacer()
                            if fertigDa { Text("Gesendet").font(.caption).foregroundStyle(Farbe.leise) }
                            else { Image(systemName: an ? "checkmark.circle.fill" : "circle").foregroundStyle(an ? Farbe.akzent : Farbe.leise) }
                        }
                    }
                    .disabled(fertigDa)
                    .accessibilityAddTraits(an ? .isSelected : [])
                }
            }
            .hauptAktionUnten {
                HauptAktion(titel: arbeitet ? "Sendet …" : (gewaehlt.isEmpty ? "Weiterleiten" : "An \(gewaehlt.count) weiterleiten"), symbol: "paperplane") {
                    arbeitet = true
                    Task {
                        let r = await m.weiterleiten(ankuendigung, an: Array(gewaehlt))
                        arbeitet = false
                        fertig(r.ok > 0 ? "An \(r.ok) \(r.ok == 1 ? "Freund" : "Freunde") weitergeleitet" + (r.ok < r.n ? " · \(r.n - r.ok) hatten sie schon" : "")
                                        : "Die gewählten Freunde haben sie schon")
                        schliessen()
                    }
                }
                .disabled(gewaehlt.isEmpty || arbeitet)
            }
        }
        .bereich()
    }
}

struct AnkuendigungStoryKarte: View {
    let an: StoryAnkuendigung
    let besitzer: String
    let ich: String
    let oeffnen: (StoryBereich) -> Void
    private var m: AnkuendigenModell { .shared }

    var body: some View {
        // geteilte Ankündigung (Story-Repost): Reisender steht in an.by, die Story gehört dem Teilenden
        let reisender = an.reisender.isEmpty ? besitzer : an.reisender
        let mein = reisender == ich
        let key = "\(reisender)_\(an.pid)"
        let darf = !mein && (m.fremde(key)?.aktiv(heute: m.heute) ?? false)
        let rname = ProfilLader.shared.name(reisender).isEmpty ? an.reisenderName : ProfilLader.shared.name(reisender)
        let wann = !an.von.isEmpty && !an.bis.isEmpty ? Ankuendigen.wann(an.von, an.bis) : (an.von.isEmpty ? "" : "ab " + Ankuendigen.kurz(an.von))
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: "airplane").font(.title3)
            Text(mein ? "Deine Ankündigung" : "\(rname) plant eine Reise").font(.footnote).opacity(0.9)
            if reisender != besitzer { Text("geteilt von \(ProfilLader.shared.name(besitzer))").font(.caption).opacity(0.8) }
            Text(an.ziel).font(.system(size: 28, weight: .bold))
            if !wann.isEmpty { Text(wann).font(.headline).opacity(0.9) }
            if !an.nachricht.isEmpty { Text(an.nachricht).font(.body) }
            if mein {
                Button { oeffnen(.tipps(an.pid)) } label: { Label("Tipps ansehen", systemImage: "lightbulb").frame(maxWidth: .infinity) }
                    .buttonStyle(.glass).padding(.top, 6)
            } else if darf {
                Button { oeffnen(.tippSchicken(key)) } label: { Label("Tipp schicken", systemImage: "lightbulb").frame(maxWidth: .infinity) }
                    .buttonStyle(.glass).padding(.top, 6)
            }
        }
        .foregroundStyle(.white)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular.tint(.black.opacity(0.25)), in: .rect(cornerRadius: 24))
        .padding(.horizontal, 4)
    }
}
