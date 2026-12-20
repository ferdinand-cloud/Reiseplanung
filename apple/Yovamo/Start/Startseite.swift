import SwiftUI
import MapKit
import YovamoKern

// Startseite je nach Lage auf der Karte (ENTSCHIEDEN Ferdinand 08.12.2026, Beobachter 10.12.2026):
// - „tag“: eigene Reise läuft → Karte auf heute, oben eine Kapsel „Tag n · Als Nächstes …“
// - „reise“: eigene Reise in ≤ 14 Tagen → ganze Reise, unten Countdown + Planungsstand je Tag
// - „welt“: sonst → Globus, unten „Deine Reisen“ als Bildkarten zum Wischen (Globus dreht mit)
// - „folge“/„bald“/„zurueck“: beobachtete Reise → Lebenszeichen der Person mit Ortszeit und Wetter (MET Norway)
// Das Element weicht bei × oder sobald man woanders hintippt (andere Reise, Welt aus).

extension View {
    /// An die Karte hängen; setzt Reise, Tag und Welt passend zur Lage.
    func startseite(uid: String, reisen: ReisenModell, gewaehlteId: Binding<String?>, tag: Binding<String?>,
                    welt: Binding<Bool>, auswahl: Binding<String?>,
                    drehen: @escaping (CLLocationCoordinate2D) -> Void,
                    zentrum: @escaping (String) -> CLLocationCoordinate2D? = { _ in nil }) -> some View {
        modifier(StartseiteModifier(uid: uid, reisen: reisen, gewaehlteId: gewaehlteId, tag: tag, welt: welt,
                                    auswahl: auswahl, globus: drehen, zentrum: zentrum))
    }
}

struct StartseiteModifier: ViewModifier {
    let uid: String
    let reisen: ReisenModell
    @Binding var gewaehlteId: String?
    @Binding var tag: String?
    @Binding var welt: Bool
    @Binding var auswahl: String?
    /// Karte/Globus zu einem Punkt drehen (Kamera gehört der Karte)
    var globus: (CLLocationCoordinate2D) -> Void
    var zentrum: (String) -> CLLocationCoordinate2D?
    @State private var m = StartModell()
    @Environment(\.scenePhase) private var phase

    private var modus: StartModus? { m.wahl?.modus }

    func body(content: Content) -> some View {
        content
            .safeAreaInset(edge: .top) {
                if modus == .tag, let r = m.reise.reise {
                    // Web .sts-cap: so breit wie der Inhalt, mittig unter dem Kopf
                    TagKapsel(reise: r) { ortId in
                        m.schliessen()
                        if let ortId { auswahl = ortId }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 14)
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .safeAreaInset(edge: .bottom) {
                if let md = modus, md != .tag {
                Group {
                    switch md {
                    case .reise:
                        if let r = m.reise.reise {
                            ReiseCountdown(reise: r, schliessen: { m.schliessen() }) { t in
                                m.schliessen()
                                tag = t
                            }
                        }
                    case .welt:
                        WeltKarten(reisen: StartLage.weltReisen(reisen.reisen, ich: uid, heute: heuteSchluessel()), uid: uid,
                                   karten: m.karten, start: m.wahl?.id ?? "", schliessen: { m.schliessen() },
                                   vorn: drehen) { id in
                            m.schliessen()
                            welt = false
                            gewaehlteId = id
                        }
                    case .folge, .bald, .zurueck:
                        if let w = m.wahl, let k = reisen.reisen.first(where: { $0.id == w.id }) {
                            BeobachterKarte(wahl: w, kopf: k, uid: uid, modell: m,
                                            eigene: w.eigene.flatMap { e in reisen.reisen.first { $0.id == e } }) { aktion in
                                handeln(aktion)
                            }
                        }
                    default:
                        EmptyView()
                    }
                }
                .padding(.horizontal, md == .welt ? 0 : 14)
                .padding(.bottom, 6)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.smooth(duration: 0.35), value: modus)
            .onChange(of: reisen.laedt, initial: true) { _, l in if !l { pruefen() } }
            .onChange(of: phase) { _, p in
                if p == .background { StartModell.verlassen() }
                if p == .active && !reisen.laedt { pruefen() }
            }
            .onChange(of: gewaehlteId) { _, id in
                // von Hand andere Reise gewählt → Element weicht
                if let w = m.wahl, w.modus != .welt, id != w.id { m.schliessen() }
            }
            .onChange(of: welt) { _, an in if !an && modus == .welt { m.schliessen() } }
            .task(id: m.reise.reise?.id) { if let r = m.reise.reise { await m.wetterLaden(r) } }
    }

    private func pruefen() {
        guard let w = m.pruefen(reisen: reisen.reisen, uid: uid, gewaehlt: gewaehlteId) else { return }
        auswahl = nil
        switch w.modus {
        case .welt:
            welt = true
            if !w.id.isEmpty { Task { try? await Task.sleep(for: .seconds(1)); drehen(w.id) } }
        default:
            welt = false
            gewaehlteId = w.id
            if w.modus == .reise || w.modus == .bald || w.modus == .zurueck { tag = nil }
        }
    }

    /// Globus zur Reise drehen, deren Karte vorn steht
    private func drehen(_ id: String) {
        guard welt, let c = m.karten[id].flatMap({ k -> CLLocationCoordinate2D? in
            guard let la = k.breite, let lo = k.laenge else { return nil }
            return CLLocationCoordinate2D(latitude: la, longitude: lo)
        }) ?? zentrum(id) else { return }
        withAnimation(.smooth(duration: 0.9)) {
            globus(CLLocationCoordinate2D(latitude: max(-35, min(42, c.latitude)), longitude: c.longitude))
        }
    }

    private func handeln(_ a: BeobachterKarte.Aktion) {
        switch a {
        case .schliessen: m.schliessen()
        case .reiseZeigen: m.schliessen(); tag = nil
        case .eigeneReise(let id):
            m.schliessen()
            gewaehlteId = id
            m.zeigen(StartWahl(modus: .reise, id: id), reisen: reisen.reisen, uid: uid)
        }
    }
}

// MARK: - Der Tag

/// Kapsel oben: „Tag 3 · Als Nächstes: Louvre 10:30“, Tipp öffnet den Stopp
struct TagKapsel: View {
    let reise: Reise
    var tippen: (String?) -> Void

    var body: some View {
        let heute = heuteSchluessel()
        let t = reise.tage.first { $0.schluessel == heute }
        let n = StartLage.alsNaechstes(reise, tag: heute)
        let leer = reise.stopps(heute).allSatisfy { $0.art == "hotel" }
        let text = leer ? "Heute ist noch nichts geplant"
            : n == nil ? "Für heute ist alles erledigt"
            : (n!.erster ? "Zuerst: " : "Als Nächstes: ") + n!.ort.name
        if let t {
            Button { tippen(n?.ort.id) } label: {
                HStack(spacing: 10) {
                    Text("Tag \(t.nummer)")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9)
                        .frame(height: 24)
                        .background(Farbe.tag(t.nummer), in: Capsule())
                    Text(text)
                        .font(.system(size: 14.5, weight: .medium))
                        .foregroundStyle(Farbe.text)
                        .lineLimit(1)
                    if let o = n?.ort, let u = reise.uhrzeit(o.id) {
                        Text(u).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).monospacedDigit()
                    }
                }
                .padding(.horizontal, 8)
                .padding(.trailing, 6)
                .frame(height: 42)
                .glassEffect(.regular.interactive(), in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }
}

// MARK: - Die Reise

/// Countdown-Ring, „Noch 9 Tage bis Lissabon“, Planungsstand je Tag (farbig = geplant)
struct ReiseCountdown: View {
    let reise: Reise
    var schliessen: () -> Void
    var tagWaehlen: (String?) -> Void

    var body: some View {
        let heute = heuteSchluessel()
        let warten = max(1, StartLage.tage(heute, reise.start))
        let tage = reise.tage
        let geplant = StartLage.geplanteTage(reise)
        let ziel = reise.ziele.first { !$0.name.isEmpty }?.name ?? (reise.name.isEmpty ? "zur Reise" : reise.name)
        let titel = warten == 1 ? "Morgen geht’s los" : "Noch \(warten) Tage bis \(ziel)"
        let unter = "\(StartLage.wochentag(reise.start)), \(StartLage.zeitraum(reise.start, reise.start, heute: heute)) · \(geplant.count) von \(tage.count) Tagen geplant"
        let anteil = max(0.04, min(1, Double(StartLage.nah - warten + 1) / Double(StartLage.nah)))
        VStack(alignment: .leading, spacing: 11) {
            HStack(alignment: .top, spacing: 12) {
                Button { tagWaehlen(tage.first?.schluessel) } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle().stroke(Farbe.feld, lineWidth: 4)
                            Circle().trim(from: 0, to: anteil).stroke(Farbe.akzent, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                            Text("\(warten)").font(.system(size: 21, weight: .semibold)).foregroundStyle(Farbe.text)
                        }
                        .frame(width: 52, height: 52)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(titel).font(.system(size: 16, weight: .semibold)).foregroundStyle(Farbe.text).lineLimit(2)
                            Text(unter).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(1)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(titel) – Tagesplan öffnen")
                Spacer(minLength: 0)
                StartSchliessen { schliessen() }
            }
            if tage.count > 1 && tage.count <= 14 {
                // Web .sts-d: gleich breite Kapseln, geplante Tage in ihrer Tagesfarbe
                HStack(spacing: 5) {
                    ForEach(tage) { t in
                        let an = geplant.contains(t.schluessel)
                        Button { tagWaehlen(t.schluessel) } label: {
                            Text("\(t.nummer)")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(an ? .white : Farbe.leise)
                                .frame(maxWidth: .infinity)
                                .frame(height: 24)
                                .background(an ? AnyShapeStyle(Farbe.tag(t.nummer)) : AnyShapeStyle(Farbe.feld), in: Capsule())
                                .contentShape(Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Tag \(t.nummer)\(an ? "" : ", noch leer")")
                    }
                }
            } else if tage.count > 14 {
                GeometryReader { g in
                    Capsule().fill(Farbe.feld)
                        .overlay(alignment: .leading) {
                            Capsule().fill(Farbe.akzent).frame(width: g.size.width * CGFloat(geplant.count) / CGFloat(max(1, tage.count)))
                        }
                }
                .frame(height: 6)
            }
        }
        .padding(.vertical, 12)
        .padding(.leading, 14)
        .padding(.trailing, 12)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

// MARK: - Die Welt

/// „Deine Reisen“: Bildkarten zum Wischen; die Karte vorn dreht den Globus
struct WeltKarten: View {
    let reisen: [ReiseKopf]
    let uid: String
    let karten: [String: StartModell.ReiseKarte]
    let start: String
    var schliessen: () -> Void
    var vorn: (String) -> Void
    var oeffnen: (String) -> Void
    @State private var position: String?

    var body: some View {
        let eigene = reisen.contains { !$0.istBeobachter(uid) }, fremde = reisen.contains { $0.istBeobachter(uid) }
        // Web .sts-wh/.sts-wl: Überschrift frei über der Karte, darunter Bildkarten ohne gemeinsamen Rahmen
        VStack(alignment: .leading, spacing: 10) {
            Text(eigene && !fremde ? "Deine Reisen" : !eigene ? "Reisen, denen du folgst" : "Reisen")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(Farbe.text)
                .padding(.horizontal, 18)
            ScrollView(.horizontal) {
                LazyHStack(spacing: 10) {
                    ForEach(reisen) { k in
                        Button { oeffnen(k.id) } label: { WeltKarte(kopf: k, uid: uid, karte: karten[k.id]) }
                            .buttonStyle(.plain)
                            .id(k.id)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollGrundAus()
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $position, anchor: .leading)
            .contentMargins(.horizontal, 16, for: .scrollContent)
            .scrollClipDisabled()
            .frame(height: 150)
        }
        .onAppear { if !start.isEmpty { position = start } }
        .onChange(of: position) { _, p in if let p { vorn(p) } }
        .onChange(of: karten[position ?? start]) { _, _ in if let p = position ?? (start.isEmpty ? nil : start) { vorn(p) } }
    }
}

struct WeltKarte: View {
    let kopf: ReiseKopf
    let uid: String
    let karte: StartModell.ReiseKarte?

    var body: some View {
        let heute = heuteSchluessel()
        let beob = kopf.istBeobachter(uid)
        let kapsel = beob ? "Von \(ProfilLader.shared.name(kopf.besitzer))" : StartLage.kapsel(kopf, heute: heute)
        let n = karte?.ziele ?? kopf.ziele.count
        let unter = [StartLage.zeitraum(kopf.start, kopf.ende, heute: heute), n > 1 ? "\(n) Ziele" : ""].filter { !$0.isEmpty }.joined(separator: " · ")
        ZStack(alignment: .bottomLeading) {
            // Web: linear-gradient(160deg, Reisefarbe 78 % mit Weiß → 86 % mit Nachtblau)
            LinearGradient(colors: [grund.mix(with: .white, by: 0.22), grund.mix(with: Color(hex: 0x1C2440), by: 0.14)],
                           startPoint: UnitPoint(x: 0.33, y: 0), endPoint: UnitPoint(x: 0.67, y: 1))
            if let f = karte?.titelbild {
                FotoFlaeche(quelle: .reise(reise: kopf.id, foto: f), kante: 300)
            }
            LinearGradient(stops: [.init(color: .clear, location: 0.36), .init(color: Color(red: 30/255, green: 20/255, blue: 50/255).opacity(0.62), location: 1)],
                           startPoint: .top, endPoint: .bottom)
            VStack(alignment: .leading, spacing: 3) {
                // Web .sts-pl: helle Kapsel, dunkle Schrift, Punkt in Akzentfarbe
                HStack(spacing: 6) {
                    if beob { Image(systemName: "eye").fein(11) }
                    else if kapsel == "Läuft gerade" || kapsel == "Morgen" || kapsel.hasPrefix("In ") { AkzentGlas(form: Circle()).frame(width: 7, height: 7) }
                    Text(kapsel).font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(Color(hex: 0x1C1C1E))
                .padding(.horizontal, 11)
                .frame(height: 26)
                .background(.white.opacity(0.88), in: Capsule())
                Spacer()
                Text(kopf.name.isEmpty ? "Reise" : kopf.name)
                    .font(.system(size: 18, weight: .semibold)).foregroundStyle(.white).lineLimit(2)
                if !unter.isEmpty {
                    Text(unter).font(.system(size: 12.5, weight: .medium)).foregroundStyle(.white.opacity(0.92)).lineLimit(1)
                }
            }
            .padding(.top, 10).padding(.leading, 10).padding(.bottom, 12).padding(.trailing, 13)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(width: 214, height: 150)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: Color(red: 30/255, green: 40/255, blue: 60/255).opacity(0.16), radius: 11, y: 8)
        .accessibilityElement(children: .combine)
    }

    /// feste Farbe je Reise (wie tripColor: aus der Kennung)
    private var grund: Color { ZielFarbe.von(kopf.id) }
}

/// × oben rechts in Startseite-Karten (Web .sts-x: 30 pt, grauer Kreis; Tippfläche 44 pt)
struct StartSchliessen: View {
    let aktion: () -> Void
    var body: some View {
        Button(action: aktion) {
            Image(systemName: "xmark").font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Farbe.leise)
                .frame(width: 30, height: 30)
                .background(Farbe.feld, in: Circle())
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .padding(.top, -8).padding(.trailing, -8)
        .accessibilityLabel("Schließen")
    }
}
