import SwiftUI
import MapKit
import PhotosUI
import YovamoKern

// Unterseiten der Chat-Info wie die Web-App (08b-chat-info.js): Geteilt (Reiter Fotos/Orte/Links/Tage, Orte mit Karte),
// Chat-Design, Gemeinsame Reisen, Abstimmungen, Suche im Chat. Seiten schieben sich von rechts herein (NavigationStack).

/// Was im Chat geteilt wurde (chiPhotos, chPlsList, chiLinks, chiDays, chiPolls), neueste zuerst, ohne verborgene/geleerte
///
/// Klasse mit `lazy` statt fertig berechneter Werte (Ferdinand 20.12.2026, Watchdog-Abstürze 0x8BADF00D beim Öffnen des Chats
/// mit einer Person): Die Link-Suche (`NSDataDetector` über jeden Text) und der Orte-Abgleich liefen im `body` der
/// `GespraechAnsicht` bei JEDEM Neuaufbau, auch wenn „Alle Medien“ gar nicht offen war – bei langem Verlauf / langen Texten
/// Sekunden je Neuaufbau, iOS beendete die App. Jetzt rechnet jeder Teil erst, wenn ihn eine Seite wirklich liest, und nur einmal.
final class ChatGeteilt {
    struct Foto: Identifiable { let id: String; let nachricht: ChatNachricht; let vorschau: String }
    struct Ort: Identifiable { let id: String; let nachricht: ChatNachricht; let ort: GeteilterOrt }
    struct Verweis: Identifiable { let id: String; let nachricht: ChatNachricht; let url: URL }

    /// Link-Suche je Text höchstens über so viele Zeichen (eingefügte Riesentexte bremsen sonst jede Seite)
    static let linkZeichen = 20_000

    let nachrichten: [ChatNachricht]
    private let einstellung: ChatEinstellung
    private lazy var neu: [ChatNachricht] = Array(nachrichten.reversed())

    init(_ alle: [ChatNachricht], einstellung e: ChatEinstellung) {
        nachrichten = Self.sichtbar(alle, einstellung: e)
        einstellung = e
    }

    /// Chat-Info baut ihren `body` bei jeder Änderung am Modell neu: gleicher Verlauf + gleiche Einstellung → dieselbe Instanz
    /// (schon berechnete Teile bleiben). Je Chat nur die letzte.
    private static var zuletzt: [String: (alle: [ChatNachricht], e: ChatEinstellung, g: ChatGeteilt)] = [:]
    static func fuer(_ cid: String, _ alle: [ChatNachricht], einstellung e: ChatEinstellung) -> ChatGeteilt {
        if let z = zuletzt[cid], z.e == e, z.alle == alle { return z.g }
        let g = ChatGeteilt(alle, einstellung: e)
        zuletzt = [cid: (alle, e, g)]
        return g
    }

    /// nur der einfache Filter (Suche im Chat, Sprung zum Tag): ohne Link-Suche und Orte-Abgleich
    static func sichtbar(_ alle: [ChatNachricht], einstellung e: ChatEinstellung) -> [ChatNachricht] {
        alle.filter { !e.verborgen.contains($0.id) && !(e.geleert > 0 && $0.at <= e.geleert) && $0.system == nil }
    }

    lazy var fotos: [Foto] = {
        var f: [Foto] = []
        for m in neu {
            for (i, a) in m.album.enumerated() { f.append(Foto(id: "\(m.id)#\(i)", nachricht: m, vorschau: a.vorschau)) }
            if let p = m.foto { f.append(Foto(id: m.id, nachricht: m, vorschau: p.vorschau)) }
            if let b = m.bild { f.append(Foto(id: m.id + "#b", nachricht: m, vorschau: b)) }
        }
        return f
    }()

    lazy var orte: [Ort] = {
        var o: [Ort] = []
        for m in neu {
            guard let p = m.ort, let la = p.breite, let lo = p.laenge else { continue }
            // doppelte Orte (unter 60 m, gleicher Namensanfang) nur einmal
            let doppelt = o.contains { x in
                guard let a = x.ort.breite, let b = x.ort.laenge else { return false }
                return x.ort.name.lowercased().prefix(6) == p.name.lowercased().prefix(6)
                    && CLLocation(latitude: a, longitude: b).distance(from: CLLocation(latitude: la, longitude: lo)) < 60
            }
            if !doppelt { o.append(Ort(id: m.id, nachricht: m, ort: p)) }
        }
        return o
    }()

    lazy var links: [Verweis] = {
        var k: [Verweis] = []
        guard let d = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return k }
        for m in neu where !m.text.isEmpty {
            let t = m.text.count > Self.linkZeichen ? String(m.text.prefix(Self.linkZeichen)) : m.text
            for (i, r) in d.matches(in: t, range: NSRange(t.startIndex..., in: t)).enumerated() {
                if let u = r.url, ["http", "https"].contains(u.scheme ?? "") { k.append(Verweis(id: "\(m.id)#\(i)", nachricht: m, url: u)) }
            }
        }
        return k
    }()

    lazy var tage: [ChatNachricht] = neu.filter { $0.tag != nil }
    lazy var umfragen: [ChatNachricht] = neu.filter { $0.umfrage != nil }
    /// mit Stern markiert (`star`), neueste zuerst
    lazy var markiert: [ChatNachricht] = { let e = einstellung; return neu.filter { e.markiert.contains($0.id) } }()
}

extension EnvironmentValues {
    /// Chat-Design des offenen Chats (Blasenfarbe, Schriftgröße, dunkler Hintergrund)
    @Entry var chatAussehen = ChatAussehen()
    /// Reisen des Nutzers im offenen Chat (Ortskarte „In deiner Reise“)
    @Entry var chatReisen: [ReiseKopf] = []
    /// Seite im Chat-Stapel öffnen (ChatSeite hängt an ihren Pfad an); nil = kein Stapel (Vorschau)
    @Entry var chatOeffnen: ((ChatZiel) -> Void)? = nil
}

/// App-Farbe außerhalb von ChatAussehen holen (dort verdeckt ChatAussehen.Farbe das App-enum Farbe)
private var yovamoAkzent: Color { Farbe.akzent }

extension ChatAussehen {
    var blasenFarbe: Color { Color(chatHex: blase.hex) ?? yovamoAkzent }
}

extension Color {
    /// `#RRGGBB` aus dem Chat-Design, nil wenn leer
    init?(chatHex s: String) {
        let h = s.hasPrefix("#") ? String(s.dropFirst()) : s
        guard h.count == 6, let v = UInt32(h, radix: 16) else { return nil }
        self.init(hex: v)
    }
}

private func wer(_ m: ChatNachricht, _ modell: ChatModell) -> String { m.von == modell.ich ? "Du" : modell.name(m.von) }
private func leer(_ t: String) -> some View {
    Text(t).font(.subheadline).foregroundStyle(Farbe.leise).frame(maxWidth: .infinity).padding(.vertical, 40).listRowBackground(Color.clear)
}

/// Ziel „Alle Medien“ aus der Fotoansicht: ChatGeteilt entsteht erst hier (einmal je Öffnen), nicht im `body` des Chats
struct AlleMedienZiel: View {
    let titel: String
    let g: GespraechModell
    let einstellung: ChatEinstellung
    let modell: ChatModell
    let springen: (String) -> Void
    @State private var geteilt: ChatGeteilt?

    var body: some View {
        Group {
            if let geteilt {
                ChatGeteiltSeite(titel: titel, geteilt: geteilt, modell: modell, start: .fotos, springen: springen)
            } else {
                Color.clear
            }
        }
        .onAppear { if geteilt == nil { geteilt = ChatGeteilt.fuer(g.cid, g.nachrichten, einstellung: einstellung) } }
    }
}

/// „Geteilt mit …“: Reiter Fotos/Orte/Links/Tage; Kopf, Reiter und Karte stehen fest, die Liste scrollt
struct ChatGeteiltSeite: View {
    nonisolated enum Reiter: String, CaseIterable { case fotos, orte, links, tage }
    let titel: String
    let geteilt: ChatGeteilt
    let modell: ChatModell
    @State var start: Reiter
    let springen: (String) -> Void
    @State private var markiert: String?

    init(titel: String, geteilt: ChatGeteilt, modell: ChatModell, start: Reiter, springen: @escaping (String) -> Void) {
        self.titel = titel; self.geteilt = geteilt; self.modell = modell; _start = State(initialValue: start); self.springen = springen
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("Reiter", selection: $start) {
                Text("Fotos \(geteilt.fotos.count)").tag(Reiter.fotos)
                Text("Orte \(geteilt.orte.count)").tag(Reiter.orte)
                Text("Links \(geteilt.links.count)").tag(Reiter.links)
                Text("Tage \(geteilt.tage.count)").tag(Reiter.tage)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            if start == .orte && !geteilt.orte.isEmpty { karte }
            inhalt
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("Geteilt mit \(titel)")
        .navigationBarTitleDisplayMode(.inline)
        .ohneLeiste()
    }

    private var karte: some View {
        Map(initialPosition: .automatic) {
            ForEach(Array(geteilt.orte.enumerated()), id: \.element.id) { i, o in
                if let la = o.ort.breite, let lo = o.ort.laenge {
                    Annotation(o.ort.name, coordinate: CLLocationCoordinate2D(latitude: la, longitude: lo)) {
                        Button { markiert = o.id } label: {
                            Text("\(i + 1)").font(.caption.weight(.semibold)).foregroundStyle(Farbe.aufAkzent)
                                .frame(width: 26, height: 26).akzentFlaeche(Circle())
                                .overlay(Circle().stroke(.white, lineWidth: 2))
                        }
                    }
                    .annotationTitles(.hidden)
                }
            }
        }
        .frame(height: 220)
        .clipShape(.rect(cornerRadius: 16))
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    @ViewBuilder private var inhalt: some View {
        switch start {
        case .fotos:
            if geteilt.fotos.isEmpty { List { leer("Noch keine Fotos geteilt.") }.scrollContentBackground(.hidden) } else {
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 3), spacing: 2) {
                        ForEach(geteilt.fotos) { f in
                            Button { springen(f.nachricht.id) } label: {
                                Color.clear.aspectRatio(1, contentMode: .fit).overlay { DatenBild(datenURL: f.vorschau) }.clipped()
                            }
                            .accessibilityLabel("Foto ansehen")
                        }
                    }
                }
                .scrollGrundAus()
            }
        case .orte:
            ScrollViewReader { leser in
                List {
                    if geteilt.orte.isEmpty { leer("Noch keine Orte geteilt.") }
                    ForEach(Array(geteilt.orte.enumerated()), id: \.element.id) { i, o in
                        Button { springen(o.nachricht.id) } label: {
                            HStack(spacing: 12) {
                                Text("\(i + 1)").font(.footnote.weight(.semibold)).foregroundStyle(Farbe.leise)
                                    .frame(width: 28, height: 28).background(Color(uiColor: .tertiarySystemFill), in: Circle())
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(o.ort.name.isEmpty ? "Ort" : o.ort.name).foregroundStyle(Farbe.text)
                                    Text("\(wer(o.nachricht, modell)) · \(ChatLogik.zeit(o.nachricht.at))").font(.caption).foregroundStyle(Farbe.leise)
                                }
                            }
                        }
                        .listRowBackground(markiert == o.id ? Farbe.akzent.opacity(0.12) : nil)
                        .id(o.id)
                    }
                }
                .onChange(of: markiert) { if let m = markiert { withAnimation(Bewegung.bereich) { leser.scrollTo(m, anchor: .center) } } }
            }
        case .links:
            List {
                if geteilt.links.isEmpty { leer("Noch keine Links geteilt.") }
                ForEach(geteilt.links) { l in
                    Link(destination: l.url) {
                        LabeledContent {
                            Image(systemName: "arrow.up.right").fein(13)
                        } label: {
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text((l.url.host() ?? l.url.absoluteString).replacingOccurrences(of: "www.", with: "")).foregroundStyle(Farbe.text)
                                    Text("\(wer(l.nachricht, modell)) · \(ChatLogik.zeit(l.nachricht.at))").font(.caption).foregroundStyle(Farbe.leise)
                                }
                            } icon: { Image(systemName: "link") }
                        }
                    }
                }
            }
        case .tage:
            List {
                if geteilt.tage.isEmpty { leer("Noch keine Tage geteilt.") }
                ForEach(geteilt.tage) { m in
                    if let t = m.tag {
                        Button { springen(m.id) } label: {
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Tag \(t.nummer)" + (t.titel.isEmpty ? "" : " · \(t.titel)")).foregroundStyle(Farbe.text)
                                    Text([t.reiseName, "\(t.stopps.count) Stopps", wer(m, modell), ChatLogik.zeit(m.at)].filter { !$0.isEmpty }.joined(separator: " · "))
                                        .font(.caption).foregroundStyle(Farbe.leise)
                                }
                            } icon: { Image(systemName: "calendar") }
                        }
                    }
                }
            }
        }
    }
}

/// Gemeinsame Reisen (chiTripsHTML)
struct ChatReisenSeite: View {
    let reisen: [ReiseKopf]
    var body: some View {
        List {
            if reisen.isEmpty { leer("Ihr seid noch auf keiner gemeinsamen Reise.") }
            ForEach(reisen) { r in
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r.name.isEmpty ? "Reise" : r.name).foregroundStyle(Farbe.text)
                        let z = ChatTeilen.zeitraum(r.start, r.ende)
                        if !z.isEmpty { Text(z).font(.caption).foregroundStyle(Farbe.leise) }
                    }
                } icon: { Image(systemName: "suitcase") }
            }
        }
        .navigationTitle("Gemeinsame Reisen")
        .navigationBarTitleDisplayMode(.inline)
        .ohneLeiste()
    }
}

/// Abstimmungen (chiPollsHTML): antippen springt zur Abstimmung im Verlauf
struct ChatUmfragenSeite: View {
    let umfragen: [ChatNachricht]
    let springen: (String) -> Void
    var body: some View {
        List {
            if umfragen.isEmpty { leer("In diesem Chat gab es noch keine Abstimmung.") }
            ForEach(umfragen) { m in
                if let u = m.umfrage {
                    Button { springen(m.id) } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(u.frage.isEmpty ? "Abstimmung" : u.frage).foregroundStyle(Farbe.text)
                                Text([u.beendet ? "beendet" : "offen", u.stimmen.count == 1 ? "1 Stimme" : "\(u.stimmen.count) Stimmen", ChatLogik.zeit(m.at)]
                                    .joined(separator: " · ")).font(.caption).foregroundStyle(Farbe.leise)
                            }
                        } icon: { Image(systemName: "chart.bar") }
                    }
                }
            }
        }
        .navigationTitle("Abstimmungen")
        .navigationBarTitleDisplayMode(.inline)
        .ohneLeiste()
    }
}

/// Markierte Nachrichten (Stern in der Fotoansicht, wie WhatsApp): antippen springt zur Nachricht, nach links wischen nimmt den Stern weg
struct ChatMarkiertSeite: View {
    let nachrichten: [ChatNachricht]
    let cid: String
    let modell: ChatModell
    let springen: (String) -> Void
    var body: some View {
        List {
            if nachrichten.isEmpty { leer("Noch keine markierten Nachrichten. Tippe in einem Foto auf den Stern, um es hier wiederzufinden.") }
            ForEach(nachrichten) { m in
                Button { springen(m.id) } label: {
                    HStack(spacing: 12) {
                        if let a = m.album.first {
                            DatenBild(datenURL: a.vorschau).frame(width: 48, height: 48).clipShape(.rect(cornerRadius: 8))
                        } else {
                            Image(systemName: "star.fill").foregroundStyle(Farbe.akzent).frame(width: 48, height: 48)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(wer(m, modell)).font(.subheadline.weight(.semibold)).foregroundStyle(Farbe.text)
                            Text(m.text.isEmpty ? ChatSenden.zitatText(m) : m.text).font(.subheadline).foregroundStyle(Farbe.leise).lineLimit(2)
                        }
                        Spacer(minLength: 0)
                        Text(ChatFotoAnsicht.zeit(m.at)).font(.caption).foregroundStyle(Farbe.leise)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .swipeActions {
                    Button("Stern entfernen", systemImage: "star.slash") { modell.markieren(cid, m.id, false) }.tint(Farbe.leise)
                }
            }
        }
        .navigationTitle("Markierte Nachrichten")
        .navigationBarTitleDisplayMode(.inline)
        .ohneLeiste()
    }
}

/// Suche im Chat (chsStart): Wörter, Orte, Abstimmungen; Treffer antippen springt zur Nachricht
struct ChatInfoSuche: View {
    let modell: ChatModell
    let g: GespraechModell
    let cid: String
    let springen: (String) -> Void
    @State private var suche = ""

    private func text(_ m: ChatNachricht) -> String {
        var t = [m.text]
        if let u = m.umfrage { t.append(u.frage); t.append(u.antworten.map(\.text).joined(separator: " ")) }
        if let o = m.ort { t.append(o.name) }
        if let f = m.foto { t.append(f.name) }
        if let d = m.tag { t.append(d.stopps.map(\.name).joined(separator: " ")) }
        return t.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var body: some View {
        let e = modell.chat(cid).map { modell.einstellung($0) } ?? ChatEinstellung()
        let q = suche.trimmingCharacters(in: .whitespaces).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        let treffer = q.isEmpty ? [] : ChatGeteilt.sichtbar(g.nachrichten, einstellung: e).reversed().filter {
            text($0).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current).contains(q)
        }
        List {
            if q.isEmpty {
                leer("Suche nach Wörtern, Orten oder Abstimmungen in diesem Chat.")
            } else if treffer.isEmpty {
                leer("Keine Treffer für „\(suche.trimmingCharacters(in: .whitespaces))“.")
            } else {
                Section("\(treffer.count) Treffer") {
                    ForEach(treffer) { m in
                        Button { springen(m.id) } label: {
                            HStack(alignment: .top, spacing: 12) {
                                PersonBild(uid: m.von, personen: modell.personen, name: modell.name(m.von), groesse: 34)
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack {
                                        Text(wer(m, modell)).font(.subheadline.weight(.semibold)).foregroundStyle(Farbe.text)
                                        Spacer()
                                        Text(ChatLogik.zeit(m.at)).font(.caption).foregroundStyle(Farbe.leise)
                                    }
                                    Text(text(m)).font(.subheadline).foregroundStyle(Farbe.leise).lineLimit(2)
                                }
                            }
                        }
                    }
                }
            }
        }
        .searchable(text: $suche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Im Chat suchen")
        .navigationTitle("Im Chat suchen")
        .navigationBarTitleDisplayMode(.inline)
        .ohneLeiste()
    }
}

/// Chat-Design (chiLookHTML): Vorschau, Hintergrund, Meine Sprechblasen, Muster, Größere Schrift; gilt nur für mich und diesen Chat
struct ChatDesignSeite: View {
    let modell: ChatModell
    let cid: String
    @State private var fotoWahl = false
    @State private var foto: PhotosPickerItem?
    /// hier gemeldet, nicht über `modell.hinweis` (der erscheint erst zurück in der Übersicht)
    @State private var fehler: String?

    private var aussehen: ChatAussehen {
        modell.chat(cid).flatMap { modell.einstellung($0).aussehen } ?? ChatAussehen()
    }
    private var hintergrundFoto: String { modell.chat(cid).map { modell.einstellung($0).hintergrundFoto } ?? "" }

    var body: some View {
        let a = aussehen
        List {
            Section {
                ChatDesignVorschau(aussehen: a, foto: hintergrundFoto)
                    .listRowInsets(EdgeInsets())
            }
            Section("Hintergrund") {
                farbFelder(ChatAussehen.hintergruende, gewaehlt: a.bg) { k in
                    if k == "foto" { Task { await MediathekZugriff.beiBedarfFragen(); fotoWahl = true } } else { setzen { $0.bg = k } }
                }
            }
            Section("Meine Sprechblasen") {
                farbFelder(ChatAussehen.blasen, gewaehlt: a.me, blase: true) { k in setzen { $0.me = k } }
            }
            Section {
                Toggle("Muster (leise)", isOn: Binding(get: { a.muster }, set: { v in setzen { $0.muster = v } }))
                Toggle("Größere Schrift", isOn: Binding(get: { a.gross }, set: { v in setzen { $0.gross = v } }))
            } footer: {
                Text("Gilt nur für dich und nur für diesen Chat.")
            }
            if !a.istStandard {
                Section {
                    Button("Auf Standard zurücksetzen", role: .destructive) { setzen { $0 = ChatAussehen() } }
                }
            }
        }
        .navigationTitle("Chat-Design")
        .navigationBarTitleDisplayMode(.inline)
        .ohneLeiste()
        .photosPicker(isPresented: $fotoWahl, selection: $foto, matching: .images)
        .onChange(of: foto) { if foto != nil { Task { await fotoUebernehmen() } } }
        .alert(fehler ?? "", isPresented: Binding(get: { fehler != nil }, set: { if !$0 { fehler = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    private func setzen(_ f: (inout ChatAussehen) -> Void) {
        var a = aussehen
        f(&a)
        modell.einstellen(cid, ["look": a.felder.map { $0 as Any }], fehlerText: "Chat-Design nicht gespeichert")
    }

    private func fotoUebernehmen() async {
        guard let foto else { return }
        // immer zurücksetzen, sonst lässt sich dasselbe Foto nach einem Fehler nicht noch einmal wählen
        defer { self.foto = nil }
        guard let d = try? await foto.loadTransferable(type: Data.self), let b = EntwurfFoto.verkleinert(d, max: 1080) else {
            fehler = "Foto ließ sich nicht laden"
            return
        }
        // Größe in echten Bildpunkten: ohne `scale = 1` zeichnet iOS dreifach (3240 statt 1080 px)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        // wie die Web-App: verkleinern, bis es ins Chat-Dokument passt (höchstens ~420 KB als data-URL)
        var seite: CGFloat = 1080, q: CGFloat = 0.72, url = ""
        repeat {
            let s = min(1, seite / max(b.size.width, b.size.height))
            let r = UIGraphicsImageRenderer(size: CGSize(width: b.size.width * s, height: b.size.height * s), format: format)
            let k = r.image { _ in b.draw(in: CGRect(origin: .zero, size: CGSize(width: b.size.width * s, height: b.size.height * s))) }
            url = "data:image/jpeg;base64," + (k.jpegData(compressionQuality: q)?.base64EncodedString() ?? "")
            seite *= 0.8; q = max(0.5, q - 0.05)
        } while url.count > ChatAussehen.fotoMax && seite > 300
        guard url.count <= ChatAussehen.fotoMax else { fehler = "Foto ist zu groß"; return }
        var a = aussehen
        a.bg = "foto"
        modell.einstellen(cid, ["look": a.felder.map { $0 as Any }, "bgph": url], fehlerText: "Chat-Design nicht gespeichert")
    }

    private func farbFelder(_ L: [ChatAussehen.Farbe], gewaehlt: String, blase: Bool = false, waehlen: @escaping (String) -> Void) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 6), spacing: 12) {
            ForEach(L) { f in
                Button { waehlen(f.k) } label: {
                    ZStack {
                        Circle().fill(Color(chatHex: f.hex) ?? (blase ? Farbe.akzent : Color(uiColor: .systemBackground)))
                        if f.k == "foto" {
                            if let b = ChatBilder.shared.vorschau(hintergrundFoto) {
                                Image(uiImage: b).resizable().scaledToFill().clipShape(Circle())
                            } else {
                                Image(systemName: "camera").fein(16).foregroundStyle(Farbe.leise)
                            }
                        }
                        Circle().stroke(gewaehlt == f.k ? Farbe.akzent : Color.primary.opacity(0.12), lineWidth: gewaehlt == f.k ? 2.5 : 1)
                    }
                    .frame(width: 40, height: 40)
                }
                .buttonStyle(FlaechenStil())
                .accessibilityLabel(f.n)
                .accessibilityAddTraits(gewaehlt == f.k ? .isSelected : [])
            }
        }
        .padding(.vertical, 6)
    }
}

extension View {
    /// Farben im Gespräch passend zum gewählten Hintergrund (Web `.chlk-bg`/`.chlk-dk`, v1242): heller Grund = helle Farben,
    /// auch wenn das iPhone im Dunkelmodus ist. Standard-Hintergrund: unverändert.
    func chatFarben(_ a: ChatAussehen) -> some View {
        transformEnvironment(\.colorScheme) { s in if let d = a.schemaDunkel { s = d ? .dark : .light } }
    }
}

/// Vorschau mit drei Blasen (chl-pv)
struct ChatDesignVorschau: View {
    let aussehen: ChatAussehen
    let foto: String
    var body: some View {
        let dunkel = aussehen.hintergrund.dunkel
        VStack(spacing: 6) {
            blase("Treffen wir uns am Hafen?", ich: false, dunkel: dunkel)
            blase("Ja, um 18 Uhr", ich: true, dunkel: dunkel)
            blase("Perfekt, ich bring Pastéis mit", ich: false, dunkel: dunkel)
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background { ChatHintergrund(aussehen: aussehen, foto: foto) }
        .chatFarben(aussehen)
    }
    private func blase(_ t: String, ich: Bool, dunkel: Bool) -> some View {
        HStack {
            if ich { Spacer(minLength: 40) }
            Text(t)
                .font(aussehen.gross ? .title3 : .body)
                .foregroundStyle(ich ? .white : (dunkel ? .white : Farbe.text))
                .padding(.horizontal, 12).padding(.vertical, 8)
                .background(ich ? (Color(chatHex: aussehen.blase.hex) ?? Farbe.akzent) : (dunkel ? Color.white.opacity(0.14) : Color(uiColor: .secondarySystemBackground)),
                            in: .rect(cornerRadius: 18))
            if !ich { Spacer(minLength: 40) }
        }
    }
}

/// Hintergrund des Verlaufs nach Chat-Design (Farbe, eigenes Foto, leises Muster)
struct ChatHintergrund: View {
    let aussehen: ChatAussehen
    let foto: String
    /// Hintergrundfoto im Hintergrund entpacken (vorher im body auf dem Haupt-Thread – beim ersten Öffnen eines Chats
    /// mit Fotohintergrund hing der Chat, Fehlerprotokoll 16.12.2026 Apple-Leistungsregeln)
    @State private var geladen: UIImage?
    /// zu welchem Foto `geladen` gehört: sonst blieb nach dem Wechsel das alte Hintergrundfoto stehen
    @State private var geladenFuer = ""
    var body: some View {
        ZStack {
            if aussehen.bg == "foto", let b = (geladenFuer == foto ? geladen : nil) ?? ChatBilder.shared.bereit(foto) {
                Image(uiImage: b).resizable().scaledToFill()
            } else if aussehen.bg == "foto" {
                Color(uiColor: .systemBackground)
            } else if let f = Color(chatHex: aussehen.hintergrund.hex) {
                f
            } else {
                Color(uiColor: .systemBackground)
            }
            if aussehen.muster {
                Canvas { ctx, size in
                            let s: CGFloat = 46
                            var y: CGFloat = 0, z = 0
                            while y < size.height {
                                var x: CGFloat = z % 2 == 0 ? 0 : s / 2
                                while x < size.width {
                                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 3, height: 3)), with: .color(.primary.opacity(0.07)))
                                    x += s
                                }
                                y += s / 2; z += 1
                            }
                        }
                        .allowsHitTesting(false)
            }
        }
        .clipped()
        .task(id: aussehen.bg == "foto" ? foto : "") {
            guard aussehen.bg == "foto", !foto.isEmpty, geladenFuer != foto else { return }
            // schon im Zwischenspeicher: trotzdem festhalten, der Speicher darf es jederzeit verwerfen
            if let b = ChatBilder.shared.bereit(foto) { geladen = b; geladenFuer = foto; return }
            await ChatBilder.shared.vorbereiten([foto])
            withAnimation(.easeOut(duration: 0.2)) { geladen = ChatBilder.shared.bereit(foto); geladenFuer = foto }
        }
    }
}

/// Reiseseite oder eine ihrer Seiten (Planer, Tagesplan) aus der Reisechat-Info: eigenes ReiseModell, damit die Seite
/// auch im Chat-Stapel (ohne Reiseseite darunter) live liest. `weg == nil` = Reiseseite.
struct ReiseVomChat: View {
    let kopf: ReiseKopf
    let uid: String
    let weg: ReiseWeg?
    @State private var modell = ReiseModell()

    var body: some View {
        if let weg {
            ReiseWegZiel(weg: weg, kopf: kopf, modell: modell, beobachter: kopf.istBeobachter(uid))
                // Planer/Tagesplan schieben Unterkünfte, Tage, Einstellungen als ReiseWeg (sonst übernimmt das die Reiseseite)
                .navigationDestination(for: ReiseWeg.self) { w in
                    ReiseWegZiel(weg: w, kopf: kopf, modell: modell, beobachter: kopf.istBeobachter(uid))
                }
                .task(id: kopf.id) {
                    guard FirebaseStart.an else { return }
                    modell.starten(id: kopf.id, uid: uid, beobachter: kopf.istBeobachter(uid))
                }
        } else {
            ReiseAnsicht(kopf: kopf, uid: uid)
        }
    }
}
