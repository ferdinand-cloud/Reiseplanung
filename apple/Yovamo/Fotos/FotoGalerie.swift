import SwiftUI
import UIKit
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
    @State var aktuell: FotoQuelle
    @Environment(\.dismiss) private var schliessen

    @State private var zug: CGSize = .zero
    @State private var zieht = false
    @State private var gezoomt = false
    @State private var knoepfe = true
    @State private var kommentare: FotoQuelle?

    /// Bisherige Schnittstelle (Reisefotos einer Reise)
    init(reise: String, fotos: [String], aktuell: String, texte: [String: FotoText] = [:], modell: ReiseModell? = nil) {
        self.modell = modell
        self.fotos = fotos.map { .reise(reise: reise, foto: $0) }
        var t: [FotoQuelle: FotoText] = [:]
        for (k, v) in texte { t[.reise(reise: reise, foto: k)] = v }
        self.texte = t
        _aktuell = State(initialValue: .reise(reise: reise, foto: aktuell))
    }

    init(fotos: [FotoQuelle], aktuell: FotoQuelle, texte: [FotoQuelle: FotoText] = [:], sozial: Bool = false, modell: ReiseModell? = nil) {
        self.fotos = fotos
        self.modell = modell
        self.texte = texte
        self.sozial = sozial
        _aktuell = State(initialValue: aktuell)
    }

    /// 0 … 1: wie weit nach unten gezogen (für Ausblenden und Verkleinern)
    private var fortschritt: CGFloat { min(1, max(0, zug.height) / 420) }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.opacity(1 - fortschritt * 0.9).ignoresSafeArea()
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

                if knoepfe && !zieht {
                    Bedienung(quelle: aktuell, text: texte[aktuell], sozial: sozial, modell: modell,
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
                FotoKommentareBereich(reise: r, foto: f)
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
            }
        }
        .onChange(of: aktuell) { gezoomt = false }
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
            var t = Transaction(animation: .easeOut(duration: 0.22))
            t.disablesAnimations = false
            withTransaction(t) { zug = CGSize(width: z.width, height: hoehe) }
            schliessen()
        } else {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) {
                zug = .zero
                zieht = false
            }
        }
    }
}

/// Knöpfe und Text über dem Foto wie `phMetaHTML`: oben Fortschritt je Foto und × rechts, unten links Ort, Text zum Foto,
/// Tag und Sichtbarkeit, rechts wie Reels Gefällt mir/Kommentare (geteilte Reisen) und ⋯ (Zuordnen, Sichern, Löschen)
private struct Bedienung: View {
    let quelle: FotoQuelle
    let text: FotoText?
    let sozial: Bool
    let modell: ReiseModell?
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

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                if anzahl > 1 && anzahl <= 40 {
                    HStack(spacing: 4) {
                        ForEach(0..<anzahl, id: \.self) { i in
                            Capsule().fill(.white.opacity(i == nummer - 1 ? 0.95 : 0.35)).frame(height: 3)
                        }
                    }
                    .animation(Bewegung.ruhig, value: nummer)
                    .accessibilityLabel("Foto \(nummer) von \(anzahl)")
                }
                HStack {
                    if anzahl > 40 {
                        Text("\(nummer) von \(anzahl)")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .glassEffect(.regular.tint(.black.opacity(0.25)), in: .capsule)
                    }
                    Spacer()
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }
                        .buttonStyle(.glass)
                        .buttonBorderShape(.circle)
                        .accessibilityLabel("Schließen")
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 6)
            Spacer()
            HStack(alignment: .bottom, spacing: 12) {
                info
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.55), radius: 6, y: 1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                seite
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .task(id: quelle) {
            if sozial, case let .reise(r, f) = quelle { zaehler.beobachten(reise: r, foto: f) }
        }
        .onDisappear { zaehler.stoppen() }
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

    @ViewBuilder private var info: some View {
        VStack(alignment: .leading, spacing: 5) {
            if let p = text?.person {
                HStack(spacing: 8) {
                    ProfilBild(uid: p, groesse: 26)
                    ProfilName(uid: p).font(.system(size: 14, weight: .semibold))
                }
            }
            let b = bearbeitbar
            let ortId = b.flatMap { FotoBearbeiten.ort($0.reise.roh, foto: $0.foto) }
            let ortName = ortId.flatMap { b?.reise.orte[$0]?.name } ?? text?.ort
            if let o = ortName, !o.isEmpty {
                Text(o).font(.system(size: 17, weight: .semibold))
            }
            let cap = b.flatMap { $0.reise.roh["capt"]?.objekt?[$0.foto]?.text } ?? text?.text
            if let t = cap, !t.isEmpty {
                Text(t).font(.system(size: 14)).lineLimit(4)
                    .onTapGesture { if b != nil { textEntwurf = t; textFrage = true } }
            } else if b != nil {
                Button { textEntwurf = ""; textFrage = true } label: {
                    Label("Text zum Foto", systemImage: "plus").font(.system(size: 14))
                }
                .buttonStyle(.plain)
            }
            if case let .reise(r, f) = quelle {
                FotoMarkiertZeile(reise: r, foto: f, ort: ortName ?? "") // Teilen-Thread: Personen markieren (09k)
            }
            if let b {
                HStack(spacing: 6) {
                    if let o = ortId, let k = b.reise.tag(von: o), let t = b.reise.tage.first(where: { $0.schluessel == k }) {
                        Text("\(t.nummer)").font(.system(size: 11, weight: .semibold)).foregroundStyle(.white)
                            .frame(width: 18, height: 18).background(Farbe.tag(t.nummer), in: .circle)
                        Text(Self.tagText(k)).font(.system(size: 13, weight: .medium))
                        Text("·").font(.system(size: 13))
                    }
                    let privat = FotoBearbeiten.istPrivat(b.reise.roh, foto: b.foto)
                    Menu {
                        Picker("Sichtbarkeit", selection: Binding(get: { privat }, set: { neu in aendern { FotoBearbeiten.privat($0, foto: $1, an: neu) } })) {
                            Label("Reise", systemImage: "suitcase").tag(false)
                            Label("Privat", systemImage: "lock").tag(true)
                        }
                    } label: {
                        Label(privat ? "Privat" : "Reise", systemImage: privat ? "lock" : "suitcase")
                            .font(.system(size: 13, weight: .medium))
                    }
                    .accessibilityLabel("Sichtbarkeit des Fotos: \(privat ? "Privat" : "Reise")")
                }
            }
        }
    }

    @ViewBuilder private var seite: some View {
        VStack(spacing: 18) {
            if sozial, case .reise = quelle {
                Seitenknopf(symbol: zaehler.meins ? "heart.fill" : "heart", zahl: zaehler.herzen,
                            aktion: zaehler.darfSchreiben ? { zaehler.herzUmschalten() } : nil, name: "Gefällt mir")
                    .sensoryFeedback(.impact(weight: .light), trigger: zaehler.meins)
                Seitenknopf(symbol: "bubble.right", zahl: zaehler.kommentare, aktion: kommentare, name: "Kommentare")
            }
            if let b = bearbeitbar {
                Menu {
                    let jetzt = FotoBearbeiten.ort(b.reise.roh, foto: b.foto)
                    let orte = b.reise.orte.values.filter { !$0.name.isEmpty }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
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
                .accessibilityLabel("Mehr: Zuordnen, Sichern, Löschen")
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

/// Weißer Knopf mit weichem Schatten am Foto (Symbole auf Fotos 1,8 – hier SF Symbols in mittlerer Stärke)
private struct Seitenknopf: View {
    let symbol: String
    let zahl: Int
    let aktion: (() -> Void)?
    let name: String

    var body: some View {
        Button { aktion?() } label: {
            VStack(spacing: 3) {
                Image(systemName: symbol).font(.system(size: 25, weight: .regular))
                Text(zahl > 0 ? "\(zahl)" : " ").font(.system(size: 12, weight: .semibold))
            }
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.5), radius: 6, y: 1)
            .frame(minWidth: 44, minHeight: 44)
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
