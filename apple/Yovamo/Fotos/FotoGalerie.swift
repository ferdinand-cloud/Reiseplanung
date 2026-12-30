import SwiftUI
import UIKit
import FirebaseAuth
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“.
// Regeln: docs/BEWEGUNG.md Block 7 (Fotos und Stories), docs/FALLEN.md Abschnitt 7.

/// Text unter einem Foto im Vollbild (unten links, weiß mit weichem Schatten wie die Web-App)
nonisolated struct FotoText: Hashable, Sendable {
    var ort: String?
    var text: String?
    var person: String?   // uid der Person, die das Foto veröffentlicht hat (Profilbild + Name)
}

extension Reise {
    /// Ortsname und Fototext je Foto (`photos` = Ort → Fotos, `capt` = Foto → Text), wie `phPlace`/`captOf`
    var fotoTexte: [String: FotoText] {
        var r: [String: FotoText] = [:]
        let alle = orte
        for (ortId, liste) in roh["photos"]?.objekt ?? [:] {
            for f in liste.textListe { r[f, default: FotoText()].ort = alle[ortId]?.name }
        }
        for (f, t) in roh["capt"]?.objekt ?? [:] {
            if let s = t.text, !s.isEmpty { r[f, default: FotoText()].text = s }
        }
        return r
    }
}

/// Vollbild-Galerie (BEWEGUNG.md 7): Wischen links/rechts 1:1 mit dem Finger, Zoomen mit zwei Fingern oder Doppeltipp
/// (federt an der Grenze, Kleinziehen schließt nicht), Wischen nach unten schließt: Bild folgt dem Finger (auch seitlich)
/// und wird kleiner, Hintergrund blendet aus, Knöpfe verschwinden; ab Schwelle oder mit Schwung zu, sonst federt es zurück.
/// Leiste unten ist weg (Vollbild über allem). Kommentare und Gefällt mir bei Reisefotos (nur lesen).
struct FotoGalerie: View {
    let fotos: [FotoQuelle]
    var texte: [FotoQuelle: FotoText] = [:]
    /// Kommentare/Herzen zeigen (Reisefotos; Web: nur bei geteilten Reisen sinnvoll)
    var sozial = true
    /// Reise zum Bearbeiten (Text zum Foto, Privat, Zuordnen, Löschen wie die Web-App); nil = nur ansehen
    var modell: ReiseModell?
    /// Beitrag je Foto (Profil-Raster, Entdecken): rechts Herz, Kommentare, Senden, Merken, Karte wie Web dcvMeta (Ferdinand 16.12. Variante B)
    var beitraege: [FotoQuelle: Beitrag] = [:]
    @State var aktuell: FotoQuelle
    @Environment(\.dismiss) private var schliessen

    @State private var zug: CGSize = .zero
    @State private var zieht = false
    @State private var gezoomt = false
    @State private var knoepfe = true
    @State private var kommentare: FotoQuelle?
    /// Höhe des offenen Kommentar-Bereichs (folgt beim Ziehen am Griff); 0 = zu
    @State private var kommentarHoehe: CGFloat = 0

    /// Bisherige Schnittstelle (Reisefotos einer Reise)
    init(reise: String, fotos: [String], aktuell: String, texte: [String: FotoText] = [:], modell: ReiseModell? = nil) {
        self.modell = modell
        self.fotos = fotos.map { .reise(reise: reise, foto: $0) }
        var t: [FotoQuelle: FotoText] = [:]
        for (k, v) in texte { t[.reise(reise: reise, foto: k)] = v }
        self.texte = t
        _aktuell = State(initialValue: .reise(reise: reise, foto: aktuell))
    }

    init(fotos: [FotoQuelle], aktuell: FotoQuelle, texte: [FotoQuelle: FotoText] = [:], sozial: Bool = false, modell: ReiseModell? = nil,
         beitraege: [FotoQuelle: Beitrag] = [:]) {
        self.fotos = fotos
        self.beitraege = beitraege
        self.modell = modell
        self.texte = texte
        self.sozial = sozial
        _aktuell = State(initialValue: aktuell)
    }

    /// Schließen nach unten läuft: Hintergrund blendet mit dem Bild aus (FALLEN §11)
    @State private var zu = false
    /// 0 … 1: wie weit nach unten gezogen (für Ausblenden und Verkleinern)
    private var fortschritt: CGFloat { min(1, max(0, zug.height) / 420) }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.opacity(zu ? 0 : 1 - fortschritt * 0.9).ignoresSafeArea()
                // Umgebungslicht wie .pv-amb der Web-App: das aktuelle Foto stark vergrößert, weich, gesättigt und abgedunkelt
                UmgebungsFoto(quelle: aktuell)
                    .opacity(zu ? 0 : 1 - fortschritt)
                    .ignoresSafeArea()
                TabView(selection: $aktuell) {
                    ForEach(sichtbar) { f in
                        VollFoto(quelle: f, gezoomt: $gezoomt,
                                 ziehen: { z in
                                     if !zieht { zieht = true }
                                     zug = z
                                 },
                                 losgelassen: { z, tempo in loslassen(z, tempo, hoehe: geo.size.height) },
                                 tippen: { withAnimation(.easeOut(duration: 0.2)) { knoepfe.toggle() } })
                            .tag(f)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .ignoresSafeArea()
                .scaleEffect(1 - fortschritt * 0.35)
                .offset(zug)
                // Kommentare offen: Foto verkleinert sich flüssig in den Platz über dem Bereich (wie Instagram, Ferdinand 21.12.2026)
                .scaleEffect(kommentarMass(geo).s, anchor: .top)
                .offset(y: kommentarMass(geo).y)
                .animation(Bewegung.bereich, value: kommentarMass(geo).s)

                if knoepfe && !zieht && kommentare == nil {
                    Bedienung(quelle: aktuell, text: texte[aktuell], sozial: sozial, modell: modell, beitrag: beitraege[aktuell],
                              anzahl: sichtbar.count, nummer: (sichtbar.firstIndex(of: aktuell) ?? 0) + 1,
                              schliessen: { schliessen() },
                              kommentare: { kommentare = aktuell },
                              geloescht: { geloescht($0) })
                        .transition(.opacity)
                }
            }
        }
        .presentationBackground(.clear)
        .statusBarHidden(!knoepfe || zieht)
        .sheet(item: $kommentare) { q in
            if case let .reise(r, f) = q {
                FotoKommentareBereich(reise: r, foto: f)   // Höhen und Grund über `.bereich()` im Bereich selbst
                    .onGeometryChange(for: CGFloat.self) { $0.size.height + $0.safeAreaInsets.bottom } action: { kommentarHoehe = $0 }
            }
        }
        .onChange(of: aktuell) { gezoomt = false }
        .onChange(of: kommentare) { _, k in if k == nil { kommentarHoehe = 0 } }
    }

    /// Verkleinerung und Lage des Fotos bei offenen Kommentaren: es passt genau zwischen Statusleiste und Oberkante des Bereichs
    private func kommentarMass(_ geo: GeometryProxy) -> (s: CGFloat, y: CGFloat) {
        guard kommentare != nil, kommentarHoehe > 0 else { return (1, 0) }
        let oben = geo.safeAreaInsets.top
        let ganz = geo.size.height + oben + geo.safeAreaInsets.bottom
        let frei = ganz - kommentarHoehe - oben - 16
        guard frei > 80 else { return (max(80, frei) / ganz, oben + 8) }
        return (min(1, frei / ganz), oben + 8)
    }

    /// ohne gelöschte Fotos (Löschen in der Ansicht)
    private var sichtbar: [FotoQuelle] { fotos.filter { !weg.contains($0) } }
    @State private var weg: Set<FotoQuelle> = []

    /// nach dem Löschen das nächste Foto zeigen, beim letzten schließen (wie `phdel`)
    private func geloescht(_ q: FotoQuelle) {
        let l = sichtbar
        let i = l.firstIndex(of: q) ?? 0
        weg.insert(q)
        let rest = sichtbar
        if rest.isEmpty { schliessen(); return }
        aktuell = rest[min(i, rest.count - 1)]
    }

    private func loslassen(_ z: CGSize, _ tempo: CGSize, hoehe: CGFloat) {
        // Schwelle ~ ein Viertel der Höhe oder Schwung nach unten
        if z.height > hoehe * 0.22 || tempo.height > 900 {
            // Bild und Abdunklung gemeinsam weg, dann ohne zweite Animation schließen (kein Schleier danach, FALLEN §11)
            withAnimation(.easeOut(duration: 0.22)) {
                zug = CGSize(width: z.width, height: hoehe)
                zu = true
            } completion: {
                var t = Transaction()
                t.disablesAnimations = true
                withTransaction(t) { schliessen() }
            }
        } else {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) {
                zug = .zero
                zieht = false
            }
        }
    }
}

/// Knöpfe und Text über dem Foto (Inhalte wie `phMetaHTML`, Aufbau F wie Instagram): oben Fortschritt, Person · Tag, × rechts;
/// unten links Ort, Text zum Foto, Kapseln Tag und Sichtbarkeit; rechts Gefällt mir, Kommentare, Senden, Karte, ⋯
private struct Bedienung: View {
    let quelle: FotoQuelle
    let text: FotoText?
    let sozial: Bool
    let modell: ReiseModell?
    let beitrag: Beitrag?
    let anzahl: Int
    let nummer: Int
    let schliessen: () -> Void
    let kommentare: () -> Void
    let geloescht: (FotoQuelle) -> Void
    @State private var zaehler = FotoZaehler()
    @State private var textFrage = false
    @State private var textEntwurf = ""
    @State private var loeschenFrage = false
    @State private var hinweis: String?

    /// Reisefoto einer Reise, die ich bearbeiten darf
    private var bearbeitbar: (reise: Reise, foto: String)? {
        guard case let .reise(_, f) = quelle, let m = modell, m.darfSchreiben, let r = m.reise else { return nil }
        return (r, f)
    }

    @Environment(\.reiseAufKarte) private var aufKarte
    @State private var textAuf = false
    @State private var chatOffen = false

    /// Ort und Tag des Fotos (nur mit Reise-Modell bekannt)
    private var ortId: String? { bearbeitbar.flatMap { FotoBearbeiten.ort($0.reise.roh, foto: $0.foto) } }
    private var tagSchluessel: String? { ortId.flatMap { modell?.reise?.tag(von: $0) } }

    // Aufbau F „Wie Instagram“ (Ferdinand 13.12. 21:04, Bild vorschlaege/3F-foto-ansicht.png):
    // oben Fortschritt und Kopfzeile Person · Tag mit × rechts, rechts Knopfspalte, unten Ort, Text und Kapseln
    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                if anzahl > 1 && anzahl <= 40 {
                    HStack(spacing: 4) {
                        ForEach(0..<anzahl, id: \.self) { i in
                            Capsule().fill(.white.opacity(i == nummer - 1 ? 0.95 : 0.35)).frame(height: 2.5)
                        }
                    }
                    .animation(Bewegung.ruhig, value: nummer)
                    .accessibilityLabel("Foto \(nummer) von \(anzahl)")
                }
                HStack(spacing: 8) {
                    if let p = text?.person {
                        ProfilBild(uid: p, groesse: 30)
                        ProfilName(uid: p).font(.system(size: 14.5, weight: .semibold)).foregroundStyle(.white).lineLimit(1)
                    }
                    if let k = tagSchluessel {
                        Text(Self.tagText(k)).font(.system(size: 14)).foregroundStyle(.white.opacity(0.7))
                    }
                    if anzahl > 40 {
                        Text("\(nummer) von \(anzahl)").font(.system(size: 13, weight: .medium)).foregroundStyle(.white.opacity(0.7))
                    }
                    Spacer(minLength: 8)
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(.white) }
                        .tint(.white)   // weißes × auf dem Foto wie Web (nicht Akzentblau)
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                        .accessibilityLabel("Schließen")
                }
                .shadow(color: .black.opacity(0.4), radius: 6, y: 1)
            }
            .padding(.horizontal, 12)
            .padding(.top, 6)
            .background(alignment: .top) {
                LinearGradient(colors: [.black.opacity(0.35), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: 140).ignoresSafeArea().allowsHitTesting(false)
            }
            Spacer()
            HStack(alignment: .bottom, spacing: 12) {
                info
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                seite
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
            .background(alignment: .bottom) {
                // reicht sicher bis zum unteren Rand (ignoresSafeArea griff hier nicht: heller Streifen unter dem Home-Balken, Abgleich 16.12.)
                LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 320).padding(.bottom, -60).allowsHitTesting(false)
            }
        }
        .task(id: quelle) {
            textAuf = false
            if sozial, case let .reise(r, f) = quelle { zaehler.beobachten(reise: r, foto: f) }
        }
        .onDisappear { zaehler.stoppen() }
        .sheet(isPresented: $chatOffen) { Group {
            if case let .reise(r, f) = quelle {
                FotoAnChatSenden(uid: AngemeldetesKonto.uid ?? "", reise: r, foto: f)
            }
        }.blattGrund() }
        .alert("Text zum Foto", isPresented: $textFrage) {
            TextField("Text", text: $textEntwurf, axis: .vertical)
            Button("Abbrechen", role: .cancel) {}
            Button("Sichern") { aendern { FotoBearbeiten.text($0, foto: $1, text: textEntwurf) } }
        }
        .confirmationDialog("Foto löschen?", isPresented: $loeschenFrage, titleVisibility: .visible) {
            Button("Foto löschen", role: .destructive) { loeschen() }
        } message: {
            Text("Das Foto wird aus der Reise entfernt – für alle Mitreisenden.")
        }
        .alert("Foto", isPresented: Binding(get: { hinweis != nil }, set: { if !$0 { hinweis = nil } })) {
            Button("OK", role: .cancel) { hinweis = nil }
        } message: { Text(hinweis ?? "") }
    }

    private var bildText: String? {
        bearbeitbar.flatMap { $0.reise.roh["capt"]?.objekt?[$0.foto]?.text } ?? text?.text
    }

    @ViewBuilder private var info: some View {
        VStack(alignment: .leading, spacing: 6) {
            let b = bearbeitbar
            let ortName = ortId.flatMap { b?.reise.orte[$0]?.name } ?? text?.ort
            if let o = ortName, !o.isEmpty {
                Text(o).font(.system(size: 17, weight: .bold)).shadow(color: .black.opacity(0.4), radius: 4, y: 1)
            }
            if let t = bildText, !t.isEmpty {
                // wie Instagram: zwei Zeilen, Antippen klappt auf
                Text(t).font(.system(size: 14.5)).lineLimit(textAuf ? 12 : 2)
                    .shadow(color: .black.opacity(0.4), radius: 4, y: 1)
                    .onTapGesture { withAnimation(.snappy) { textAuf.toggle() } }
                    .accessibilityHint(textAuf ? "Antippen zum Kürzen" : "Antippen für den ganzen Text")
            } else if b != nil {
                Button { textEntwurf = ""; textFrage = true } label: {
                    Label("Text zum Foto", systemImage: "plus").font(.system(size: 14.5))
                }
                .buttonStyle(.plain)
            }
            if FirebaseStart.an, case let .reise(r, f) = quelle {   // ohne Firebase (Vorschau) stürzt Auth.auth() ab
                FotoMarkiertZeile(reise: r, foto: f, ort: ortName ?? "") // Teilen-Thread: Personen markieren (09k)
            }
            if let b {
                HStack(spacing: 8) {
                    if let k = tagSchluessel, let t = b.reise.tage.first(where: { $0.schluessel == k }) {
                        HStack(spacing: 6) {
                            Text("\(t.nummer)").font(.system(size: 11, weight: .semibold)).foregroundStyle(.white)
                                .frame(width: 18, height: 18).background(Farbe.tag(t.nummer), in: .circle)
                            Text(Self.tagText(k)).font(.system(size: 13, weight: .medium))
                        }
                        .padding(.leading, 5).padding(.trailing, 10).padding(.vertical, 5)
                        .glassEffect(.regular.tint(.black.opacity(0.2)), in: .capsule)
                    }
                    let privat = FotoBearbeiten.istPrivat(b.reise.roh, foto: b.foto)
                    Menu {
                        Picker("Sichtbarkeit", selection: Binding(get: { privat }, set: { neu in aendern { FotoBearbeiten.privat($0, foto: $1, an: neu) } })) {
                            Label("Reise", systemImage: "person.2").tag(false)
                            Label("Privat", systemImage: "lock").tag(true)
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: privat ? "lock" : "person.2").font(.system(size: 12, weight: .medium))
                            Text(privat ? "Privat" : "Reise").font(.system(size: 13, weight: .medium))
                            Image(systemName: "chevron.down").font(.system(size: 9, weight: .semibold))
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .glassEffect(.regular.tint(.black.opacity(0.2)), in: .capsule)
                    }
                    .buttonStyle(.plain)   // ohne Standard-Knopfstil (FALLEN 11)
                    .accessibilityLabel("Sichtbarkeit des Fotos: \(privat ? "Privat" : "Reise")")
                }
            }
        }
    }

    @ViewBuilder private var seite: some View {
        if let b = beitrag {
            BeitragKnoepfe(b: b, schliessen: schliessen)
        } else {
            reiseSeite
        }
    }

    @ViewBuilder private var reiseSeite: some View {
        VStack(spacing: 16) {
            if sozial, case .reise = quelle {
                Seitenknopf(symbol: zaehler.meins ? "heart.fill" : "heart", zahl: zaehler.herzen,
                            aktion: zaehler.darfSchreiben ? { zaehler.herzUmschalten() } : nil, name: "Gefällt mir")
                    .sensoryFeedback(.impact(weight: .light), trigger: zaehler.meins)
                Seitenknopf(symbol: "bubble.right", zahl: zaehler.kommentare, aktion: kommentare, name: "Kommentare")
            }
            if case .reise = quelle {
                // Web: phsend (Foto im Chat schicken) – Blatt aus dem Chat-Thread (FotoAnChatSenden)
                Seitenknopf(symbol: "paperplane", zahl: 0, aktion: { chatOffen = true }, name: "Im Chat schicken", ohneZahl: true)
            }
            if case let .reise(rid, _) = quelle, let k = tagSchluessel, let a = aufKarte {
                // Web: phmap – Karte an Reise und Tag des Fotos
                Seitenknopf(symbol: "mappin.and.ellipse", zahl: 0, aktion: { schliessen(); a(rid, k) },
                            name: "Auf der Karte zeigen", ohneZahl: true)
            }
            if let b = bearbeitbar {
                Menu {
                    let jetzt = FotoBearbeiten.ort(b.reise.roh, foto: b.foto)
                    let orte = b.reise.orte.values.filter { !$0.name.isEmpty }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
                    if let t = bildText, !t.isEmpty {
                        Button("Text bearbeiten", systemImage: "pencil") { textEntwurf = t; textFrage = true }
                    }
                    Menu {
                        ForEach(orte) { o in
                            Button { aendern { FotoBearbeiten.verschieben($0, foto: $1, nach: o.id) } } label: {
                                if o.id == jetzt { Label(o.name, systemImage: "checkmark") } else { Text(o.name) }
                            }
                        }
                    } label: {
                        Label("Foto zuordnen", systemImage: "mappin.and.ellipse")
                        if let j = jetzt, let n = b.reise.orte[j]?.name { Text("Jetzt: \(n)") }
                    }
                    if FotoSichern.moeglich {
                        Button("In Fotos sichern", systemImage: "square.and.arrow.down") { sichern() }
                    }
                    Button("Foto löschen", systemImage: "trash", role: .destructive) { loeschenFrage = true }
                } label: {
                    Image(systemName: "ellipsis").font(.system(size: 22, weight: .regular))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.5), radius: 6, y: 1)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .accessibilityLabel("Mehr: Text, Zuordnen, Sichern, Löschen")
            }
        }
    }

    /// „Sa 12.12.“ wie `D.lbl`
    static func tagText(_ k: String) -> String {
        let t = k.split(separator: "-").compactMap { Int($0) }
        guard t.count == 3, let d = Calendar(identifier: .gregorian).date(from: DateComponents(year: t[0], month: t[1], day: t[2])) else { return k }
        let w = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"][Calendar(identifier: .gregorian).component(.weekday, from: d) - 1]
        return "\(w) \(t[2]).\(t[1])."
    }

    private func aendern(_ f: @escaping (JSONWert, String) -> JSONWert) {
        guard let m = modell, case let .reise(_, foto) = quelle else { return }
        Task { if let fehler = await m.aendernMit({ f($0, foto) }) { hinweis = fehler } }
    }

    private func loeschen() {
        guard let m = modell, case let .reise(r, foto) = quelle else { return }
        Task {
            if let fehler = await m.aendernMit({ FotoBearbeiten.entfernen($0, foto: foto) }) { hinweis = fehler; return }
            geloescht(quelle)
            await FotoSichern.dokumentEntfernen(reise: r, foto: foto)
        }
    }

    private func sichern() {
        Task {
            guard let bild = await FotoLader.shared.bild(quelle) else { hinweis = "Foto konnte nicht geladen werden."; return }
            hinweis = await FotoSichern.inMediathek(bild) ? "In Fotos gesichert." : "Sichern nicht erlaubt – bitte in den iPhone-Einstellungen erlauben."
        }
    }
}

/// Rechte Knöpfe für ein veröffentlichtes Foto (Profil-Raster) wie Web dcvMeta, Reihenfolge Herz · Kommentare · Senden · Merken · Karte
/// (Ferdinand 16.12. Variante B „Wie A plus Herz und Merken“). Herz/Merken zählen in `spots` wie im Entdecken-Feed.
private struct BeitragKnoepfe: View {
    let b: Beitrag
    let schliessen: () -> Void
    @Environment(\.ortAufKarte) private var ortAufKarte
    @State private var bewertungen = false
    @State private var chatSenden = false
    private var spots: SpotModell { .shared }
    private var ich: String { FirebaseStart.an ? (Auth.auth().currentUser?.uid ?? "") : "" }

    var body: some View {
        let s = spots.stand(b)
        let v = Vorschlag(beitrag: b, oeffentlich: false, auch: [])
        let kom = VorschlagKarte.kommentarZahl(v)
        VStack(spacing: 16) {
            Seitenknopf(symbol: s.ich ? "heart.fill" : "heart", zahl: s.likes ?? 0,
                        aktion: ich.isEmpty ? nil : { spots.liken(b) }, name: s.ich ? "Gefällt mir nicht mehr" : "Gefällt mir")
                .sensoryFeedback(.impact(weight: .light), trigger: s.ich)
            Seitenknopf(symbol: "bubble.right", zahl: kom, aktion: { bewertungen = true }, name: "Bewertungen und Kommentare")
            if b.hatLage && !ich.isEmpty {
                Seitenknopf(symbol: "paperplane", zahl: 0, aktion: { chatSenden = true }, name: "Im Chat schicken", ohneZahl: true)
                MerkenKnopf(ort: VorschlagKarte.merkEintrag(b)) {
                    VStack(spacing: 3) {
                        Image(systemName: s.ichGemerkt ? "bookmark.fill" : "bookmark").font(.system(size: 25, weight: .regular))
                        Text((s.adds ?? 0) > 0 ? "\(s.adds ?? 0)" : " ").font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.5), radius: 6, y: 1)
                    .frame(minWidth: 44, minHeight: 44)
                }
                .simultaneousGesture(TapGesture().onEnded { spots.gemerkt(b) })
                .accessibilityLabel("Merken")
            }
            if b.hatLage, let f = ortAufKarte, let la = b.breite, let lo = b.laenge {
                // Web dcvmap: Vollbild schließen, Karte fliegt zum Ort und zeigt die Ortskarte
                Seitenknopf(symbol: "mappin.and.ellipse", zahl: 0, aktion: {
                    schliessen()
                    f(OrtTreffer(id: "beitrag|\(b.von)|\(b.id)", name: b.name, adresse: b.adresse ?? "", breite: la, laenge: lo, kategorie: b.kategorie))
                }, name: "Auf der Karte zeigen", ohneZahl: true)
            }
        }
        .task(id: b.id) { spots.laden(b) }
        .sheet(isPresented: $bewertungen) { BewertungenBlatt(v: v).bereich() }
        .sheet(isPresented: $chatSenden) { Group {
            AnChatSenden(uid: ich, nachricht: ["place": ChatTeilen.ort(name: b.name, kategorie: b.kategorie, breite: b.breite ?? 0, laenge: b.laenge ?? 0,
                                                                      adresse: b.adresse ?? "", reise: b.reise, bewertung: b.bewertung)],
                         vorschau: b.name)
        }.blattGrund() }
    }
}

/// Weißer Knopf mit weichem Schatten am Foto (Symbole auf Fotos 1,8 – hier SF Symbols in mittlerer Stärke)
private struct Seitenknopf: View {
    let symbol: String
    let zahl: Int
    let aktion: (() -> Void)?
    let name: String
    var ohneZahl = false

    var body: some View {
        Button { aktion?() } label: {
            VStack(spacing: 3) {
                Image(systemName: symbol).font(.system(size: 25, weight: .regular))
                if !ohneZahl { Text(zahl > 0 ? "\(zahl)" : " ").font(.system(size: 12, weight: .semibold)) }
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.5), radius: 6, y: 1)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(aktion == nil)
        .accessibilityLabel(zahl > 0 ? "\(name), \(zahl)" : name)
    }
}

/// Eine Seite der Galerie: lädt das volle Bild, zoombar
struct VollFoto: View {
    let quelle: FotoQuelle
    @Binding var gezoomt: Bool
    var ziehen: ((CGSize) -> Void)?
    var losgelassen: ((CGSize, CGSize) -> Void)?
    var tippen: (() -> Void)?
    @State private var bild: UIImage?

    /// Bisherige Schnittstelle
    init(reise: String, foto: String) {
        self.quelle = .reise(reise: reise, foto: foto)
        self._gezoomt = .constant(false)
    }

    init(quelle: FotoQuelle, gezoomt: Binding<Bool>, ziehen: ((CGSize) -> Void)? = nil,
         losgelassen: ((CGSize, CGSize) -> Void)? = nil, tippen: (() -> Void)? = nil) {
        self.quelle = quelle
        self._gezoomt = gezoomt
        self.ziehen = ziehen
        self.losgelassen = losgelassen
        self.tippen = tippen
    }

    var body: some View {
        ZStack {
            if let bild {
                ZoomBild(bild: bild, gezoomt: $gezoomt, ziehen: ziehen, losgelassen: losgelassen, tippen: tippen)
                    .transition(.opacity)
            } else {
                // Vorschaubild als Platzhalter, solange das volle Bild lädt (kein Kreisel, BEWEGUNG.md 8.1)
                if let klein = FotoLader.shared.sofort(quelle, kante: 64) ?? FotoLader.shared.sofort(quelle, kante: 120) {
                    Image(uiImage: klein).resizable().scaledToFit().blur(radius: 6)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: quelle) {
            let b = await FotoLader.shared.bild(quelle)
            withAnimation(.easeOut(duration: 0.2)) { bild = b }
        }
    }
}

/// UIScrollView mit Zoom wie die Fotos-App: Doppeltipp zoomt an die Stelle, an der Grenze federt es,
/// Kleinziehen schließt nicht. Eigener Zug nach unten (nur ungezoomt, nur senkrecht) zum Schließen.
struct ZoomBild: UIViewRepresentable {
    let bild: UIImage
    @Binding var gezoomt: Bool
    var ziehen: ((CGSize) -> Void)?
    var losgelassen: ((CGSize, CGSize) -> Void)?
    var tippen: (() -> Void)?

    func makeCoordinator() -> Koordinator { Koordinator(self) }

    func makeUIView(context: Context) -> ZoomFlaeche {
        let s = ZoomFlaeche()
        s.delegate = context.coordinator
        s.minimumZoomScale = 1
        s.maximumZoomScale = 4
        s.bouncesZoom = true
        s.showsVerticalScrollIndicator = false
        s.showsHorizontalScrollIndicator = false
        s.contentInsetAdjustmentBehavior = .never
        s.decelerationRate = .fast
        s.backgroundColor = .clear
        s.bildView.image = bild

        let doppel = UITapGestureRecognizer(target: context.coordinator, action: #selector(Koordinator.doppeltipp(_:)))
        doppel.numberOfTapsRequired = 2
        s.addGestureRecognizer(doppel)
        let einfach = UITapGestureRecognizer(target: context.coordinator, action: #selector(Koordinator.tipp(_:)))
        einfach.require(toFail: doppel)
        s.addGestureRecognizer(einfach)

        let zug = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Koordinator.zug(_:)))
        zug.delegate = context.coordinator
        s.addGestureRecognizer(zug)
        s.panGestureRecognizer.require(toFail: zug)
        context.coordinator.zugErkenner = zug
        return s
    }

    func updateUIView(_ s: ZoomFlaeche, context: Context) {
        context.coordinator.teil = self
        if s.bildView.image !== bild {
            s.bildView.image = bild
            s.einpassen()
        }
    }

    final class Koordinator: NSObject, UIScrollViewDelegate, UIGestureRecognizerDelegate {
        var teil: ZoomBild
        weak var zugErkenner: UIPanGestureRecognizer?

        init(_ teil: ZoomBild) { self.teil = teil }

        func viewForZooming(in scrollView: UIScrollView) -> UIView? { (scrollView as? ZoomFlaeche)?.bildView }

        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            (scrollView as? ZoomFlaeche)?.zentrieren()
            let z = scrollView.zoomScale > 1.01
            if z != teil.gezoomt { teil.gezoomt = z }
        }

        @objc func doppeltipp(_ g: UITapGestureRecognizer) {
            guard let s = g.view as? ZoomFlaeche else { return }
            if s.zoomScale > 1.01 {
                s.setZoomScale(1, animated: true)
            } else {
                let p = g.location(in: s.bildView)
                let f: CGFloat = 2.5
                let w = s.bounds.width / f, h = s.bounds.height / f
                s.zoom(to: CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h), animated: true)
            }
        }

        @objc func tipp(_ g: UITapGestureRecognizer) { teil.tippen?() }

        @objc func zug(_ g: UIPanGestureRecognizer) {
            guard let v = g.view else { return }
            let t = g.translation(in: v)
            switch g.state {
            case .changed:
                teil.ziehen?(CGSize(width: t.x, height: t.y))
            case .ended, .cancelled, .failed:
                let tempo = g.velocity(in: v)
                teil.losgelassen?(CGSize(width: t.x, height: t.y), CGSize(width: tempo.x, height: tempo.y))
            default: break
            }
        }

        /// Zug nach unten nur ungezoomt, nur wenn eigenes Schließen gewünscht und klar senkrecht nach unten
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard g === zugErkenner, let pan = g as? UIPanGestureRecognizer, let s = pan.view as? UIScrollView else { return true }
            guard teil.ziehen != nil, s.zoomScale <= 1.01 else { return false }
            let v = pan.velocity(in: s)
            return v.y > 0 && abs(v.y) > abs(v.x) * 1.2
        }
    }
}

/// Scrollfläche, die das Bild eingepasst und mittig hält
final class ZoomFlaeche: UIScrollView {
    let bildView: UIImageView = {
        let v = UIImageView()
        v.contentMode = .scaleAspectFit
        v.clipsToBounds = true
        return v
    }()
    private var letzteGroesse: CGSize = .zero

    override init(frame: CGRect) {
        super.init(frame: frame)
        addSubview(bildView)
    }

    required init?(coder: NSCoder) { fatalError("nicht benutzt") }

    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.size != letzteGroesse {
            letzteGroesse = bounds.size
            einpassen()
        }
    }

    func einpassen() {
        guard let b = bildView.image, bounds.width > 0, bounds.height > 0, b.size.width > 0, b.size.height > 0 else { return }
        zoomScale = 1
        let f = min(bounds.width / b.size.width, bounds.height / b.size.height)
        let g = CGSize(width: (b.size.width * f).rounded(), height: (b.size.height * f).rounded())
        bildView.frame = CGRect(origin: .zero, size: g)
        contentSize = g
        zentrieren()
    }

    func zentrieren() {
        let dx = max(0, (bounds.width - contentSize.width) / 2)
        let dy = max(0, (bounds.height - contentSize.height) / 2)
        contentInset = UIEdgeInsets(top: dy, left: dx, bottom: dy, right: dx)
    }
}


/// Hintergrund hinter dem Foto wie `.pv-amb` (Web: kleines Bild × 4,4, blur 7 px, saturate 1.4, brightness .55, Deckkraft .9).
/// Lädt eine kleine Fassung (Kante 160) und blendet beim Wechsel weich über.
private struct UmgebungsFoto: View {
    let quelle: FotoQuelle
    @State private var bild: UIImage?

    var body: some View {
        // Color.clear bestimmt die Größe (= angebotene Fläche); das füllende Bild liegt nur als Überlagerung darauf.
        // Vorher ZStack mit scaledToFill: das Bild machte die ganze Foto-Ansicht breiter als den Bildschirm
        // (× und Knopfspalte rechts außerhalb, Foto nicht mittig) – FALLEN §11.
        Color.clear
            .overlay {
                if let bild {
                    Image(uiImage: bild)
                        .resizable()
                        .scaledToFill()
                        .blur(radius: 28)
                        .saturation(1.4)
                        .brightness(-0.28)
                        .opacity(0.9)
                        .transition(.opacity)
                        .id(quelle)
                }
            }
            .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: quelle) {
            let b = await FotoLader.shared.bild(quelle, kante: 160)
            withAnimation(.easeOut(duration: 0.25)) { bild = b }
        }
    }
}
