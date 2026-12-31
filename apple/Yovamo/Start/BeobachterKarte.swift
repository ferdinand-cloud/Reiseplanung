import SwiftUI
import FirebaseAuth
import FirebaseFirestore
import YovamoKern

/// Start für Beobachter einer Reise (Web 19c, Entwurf A „Lebenszeichen auf der Karte“):
/// „Hannah ist in New York“, Tag x von y, „vor 2 Std. aktiv“, Ortszeit + Wetter dort, „Neu seit deinem letzten Besuch“ mit Fotos,
/// Knöpfe Ansehen · Herz · Kommentar · Nachricht. Davor (≤ 3 Tage) „reist in 3 Tagen“, danach (≤ 2 Tage) „ist wieder zurück“.
/// Lebenszeichen und Ort von heute nur, wenn der Reisende es nicht abgeschaltet hat (obsV).
struct BeobachterKarte: View {
    enum Aktion { case schliessen, reiseZeigen, eigeneReise(String) }

    let wahl: StartWahl
    let kopf: ReiseKopf
    let uid: String
    let modell: StartModell
    let eigene: ReiseKopf?
    var aktion: (Aktion) -> Void

    @State private var galerie: GalerieWahl?
    /// „Ansehen“: das Neue als Story (Web obsSlides, „Neu von …“), sonst die ganze Reise als Story
    @State private var neuStory: StoryStapel?
    @State private var reiseStory = false
    @State private var chat: ChatZielId?
    @State private var herz: Bool?
    @State private var herzRechte: FotoRechte?

    nonisolated struct GalerieWahl: Identifiable {
        let fotos: [String]
        let start: String
        var id: String { start }
    }

    private var jetzt: Double { Date().timeIntervalSince1970 * 1000 }
    private var wer: String {
        let n = ProfilLader.shared.name(kopf.besitzer).trimmingCharacters(in: CharacterSet(charactersIn: "@"))
        return n.isEmpty ? "Jemand" : n
    }
    private var freund: Bool { FreundeModell.shared.kreis.freunde.contains(kopf.besitzer) }

    var body: some View {
        VStack(spacing: 8) {
            karte
            if let e = eigene, wahl.modus == .folge { eigeneZeile(e) }
        }
        .fullScreenCover(item: $galerie) { g in // Vollbild wie überall; im Blatt stritten sich zwei Wegwisch-Gesten
            FotoGalerie(reise: kopf.id, fotos: g.fotos, aktuell: g.start)
        }
        .reisechatSeite($chat)
        .fullScreenCover(item: $neuStory) { s in StoryAnsicht(stapel: [s], aktuell: s.id) }
        .fullScreenCover(isPresented: $reiseStory) {
            if let r = modell.reise.reise {
                ReiseStory(rb: ReiseRueckblick(reise: r, ich: uid, besitzer: kopf.besitzer), mitreisende: [], beobachter: true, pdf: {})
            }
        }
        .task(id: oberstesFoto) { await herzLaden() }
    }

    private var karte: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let r = modell.reise.reise, r.id == kopf.id {
                switch wahl.modus {
                case .folge: folge(r)
                case .bald: bald(r)
                default: zurueck(r)
                }
            } else {
                kopfzeile(titel: wer, unter: kopf.name)
                ProgressView().frame(maxWidth: .infinity)
            }
        }
        .padding(14)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    // MARK: Teile

    /// Profilbild mit Farbring (Web .obs-ring: conic Akzent → Grün → Orange)
    private var ringBild: some View {
        ProfilBild(uid: kopf.besitzer, groesse: 42)
            .padding(2)
            .background(Color(uiColor: .systemBackground), in: Circle())
            .padding(2)
            .background(AngularGradient(colors: [Farbe.akzent, Color(hex: 0x86B496), Color(hex: 0xD8A06C), Farbe.akzent],
                                        center: .center, angle: .degrees(110)), in: Circle())
    }

    private func kopfzeile(titel: String, unter: String) -> some View {
        HStack(alignment: .center, spacing: 12) {
            ringBild
            VStack(alignment: .leading, spacing: 2) {
                Text(titel).font(.system(size: 17, weight: .semibold)).foregroundStyle(Farbe.text).lineLimit(2)
                if !unter.isEmpty {
                    Text(unter).font(.system(size: 13)).foregroundStyle(Farbe.leise).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            StartSchliessen { aktion(.schliessen) }
        }
    }

    private func folge(_ r: Reise) -> some View {
        let s = Beobachten.sicht(r), heute = heuteSchluessel()
        let z = s.ort ? Beobachten.ziel(r, heute: heute, jetzt: jetzt) : nil
        let t = Beobachten.tag(r, heute: heute)
        let zuletzt = s.aktiv ? Beobachten.zuletztAktiv(r, ich: uid, jetzt: jetzt) : 0
        let neu = Beobachten.neu(r, gesehen: StartModell.gesehen(kopf.id), heute: heute, jetzt: jetzt)
        let live = zuletzt > 0 && jetzt - zuletzt < 3 * 3_600_000
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 12) {
                ringBild
                VStack(alignment: .leading, spacing: 2) {
                    Text(z.map { "\(wer) ist in \($0.name)" } ?? "\(wer) ist unterwegs")
                        .font(.system(size: 17, weight: .semibold)).foregroundStyle(Farbe.text).lineLimit(2)
                    // Web: „Tag 3 von 6 · ● gerade aktiv“ – Punkt direkt vor der Aktivität
                    HStack(spacing: 5) {
                        if t.nummer > 0 { Text("Tag \(t.nummer) von \(t.von)\(zuletzt > 0 ? " ·" : "")") }
                        if zuletzt > 0 {
                            Circle().fill(live ? Color(hex: 0x5BA272) : Farbe.leise.opacity(0.5)).frame(width: 7, height: 7)
                                .background(Circle().fill(live ? Color(hex: 0x5BA272).opacity(0.22) : .clear).padding(-3))
                            Text(Beobachten.aktivText(zuletzt, jetzt: jetzt))
                        }
                    }
                    .font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(1)
                }
                Spacer(minLength: 0)
                StartSchliessen { aktion(.schliessen) }
            }
            meta(r)
            if neu.fotos.count + neu.tagebuch.count > 0 {
                let teile = [neu.fotos.isEmpty ? "" : "\(neu.fotos.count) \(neu.fotos.count == 1 ? "Foto" : "Fotos")",
                             neu.tagebuch.isEmpty ? "" : "\(neu.tagebuch.count) \(neu.tagebuch.count == 1 ? "Tagebucheintrag" : "Tagebucheinträge")"]
                    .filter { !$0.isEmpty }.joined(separator: ", ")
                Text("\(neu.erstes ? "Neu seit gestern" : "Neu seit deinem letzten Besuch") · \(teile)")
                    .font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Farbe.leise)
                if !neu.fotos.isEmpty { vorschau(neu.fotos.map(\.foto)) }
            } else {
                Text("Nichts Neues seit deinem letzten Besuch").font(.system(size: 12.5)).foregroundStyle(Farbe.leise)
            }
            knoepfe(r, ansehen: neu.fotos.map(\.foto))
        }
    }

    private func bald(_ r: Reise) -> some View {
        let heute = heuteSchluessel(), w = StartLage.tage(heute, r.start)
        let ziel = r.ziele.first { !$0.name.isEmpty }?.name
        let n = r.tage.count
        let unter = [ziel.map { "nach \($0)" } ?? "", StartLage.zeitraum(r.start, r.ende, heute: heute), n > 0 ? "\(n) \(n == 1 ? "Tag" : "Tage")" : ""]
            .filter { !$0.isEmpty }.joined(separator: " · ")
        return VStack(alignment: .leading, spacing: 12) {
            kopfzeile(titel: w == 1 ? "\(wer) reist morgen los" : "\(wer) reist in \(w) Tagen", unter: unter)
            HStack(spacing: 0) {
                rundKnopf("Reise ansehen", "map", haupt: true) { aktion(.reiseZeigen) }
                if freund { rundKnopf("Nachricht", "paperplane") { nachricht() } }
            }
        }
    }

    private func zurueck(_ r: Reise) -> some View {
        let alle = Beobachten.fotos(r, jetzt: jetzt)
        let ziel = r.ziele.first { !$0.name.isEmpty }?.name
        let tage = r.tage.count, orte = r.orte.values.filter { $0.art != "hotel" && !$0.istPlatzhalter }.count
        let unter = [tage > 0 ? "\(tage) \(tage == 1 ? "Tag" : "Tage")\(ziel.map { " \($0)" } ?? "")" : "",
                     orte > 0 ? "\(orte) Orte" : "", alle.isEmpty ? "" : "\(alle.count) Fotos"].filter { !$0.isEmpty }.joined(separator: " · ")
        return VStack(alignment: .leading, spacing: 12) {
            kopfzeile(titel: "\(wer) ist wieder zurück", unter: unter)
            if let f = alle.first {
                Button { reiseStory = true } label: {
                    ZStack {
                        FotoFlaeche(quelle: .reise(reise: kopf.id, foto: f.foto), kante: 400)
                        Color.black.opacity(0.25)
                        Label("Rückblick ansehen", systemImage: "play.fill")
                            .font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                    }
                    .frame(height: 120)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            knoepfe(r, ansehen: [], ohneAnsehen: true)
        }
    }

    /// Ortszeit, Wetter (MET Norway, Hinweis sichtbar), Rückkehr
    private func meta(_ r: Reise) -> some View {
        let w = modell.wetter
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 12) {
                if let z = w?.zeitzone {
                    Label("dort \(Wetter.uhr(z))", systemImage: "clock")
                }
                if let j = w?.jetzt, let t = j.temperatur {
                    Label("\(t)°\(j.text.isEmpty ? "" : ", \(j.text)")", systemImage: MetWetter.sfSymbol(j.symbol))
                }
                if !StartLage.wochentag(r.ende).isEmpty {
                    Label("zurück \(StartLage.wochentag(r.ende)).", systemImage: "house")
                }
            }
            .font(.system(size: 13))
            .foregroundStyle(Farbe.leise)
            .labelStyle(MetaLabel())
            .lineLimit(1)
            if w?.jetzt?.temperatur != nil {
                Link("Wetter: MET Norway", destination: Wetter.quelleLink)
                    .font(.system(size: 11))
                    .foregroundStyle(Farbe.leise.opacity(0.8))
            }
        }
    }

    private func vorschau(_ fotos: [String]) -> some View {
        let zeigen = Array(fotos.prefix(5)), mehr = fotos.count - zeigen.count
        return HStack(spacing: 6) {
            ForEach(Array(zeigen.enumerated()), id: \.element) { i, f in
                Button { galerie = GalerieWahl(fotos: fotos, start: f) } label: {
                    ZStack {
                        FotoKachel(reise: kopf.id, foto: f, kante: 62)
                        if i == zeigen.count - 1 && mehr > 0 {
                            RoundedRectangle(cornerRadius: 12).fill(.black.opacity(0.36))
                            Text("+\(mehr)").font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                        }
                    }
                    .frame(width: 62, height: 62)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Foto ansehen")
            }
        }
    }

    private var oberstesFoto: String {
        guard let r = modell.reise.reise, r.id == kopf.id else { return "" }
        return Beobachten.fotos(r, jetzt: jetzt).first?.foto ?? ""
    }

    private func knoepfe(_ r: Reise, ansehen: [String], ohneAnsehen: Bool = false) -> some View {
        let alle = Beobachten.fotos(r, jetzt: jetzt)
        return HStack(spacing: 0) {
            if !ohneAnsehen {
                rundKnopf("Ansehen", "play.fill", haupt: true) {
                    // Web obsView: Neues als Story (älteste zuerst), sonst die Reise-Story
                    let neu = alle.filter { ansehen.contains($0.foto) }.reversed()
                    if neu.isEmpty { reiseStory = true } else {
                        neuStory = StoryStapel(id: kopf.id, person: kopf.besitzer, titel: "Neu von \(wer)",
                                               bilder: neu.map { f in StoryBild(quelle: .reise(reise: kopf.id, foto: f.foto),
                                                                                ort: r.orte[f.ort]?.name, um: f.zeit) })
                    }
                    StartModell.gesehenSetzen(kopf.id)
                }
            }
            if let top = alle.first {
                if herzRechte?.darfSchreiben(uid) == true {
                    rundKnopf("Herz", herz == true ? "heart.fill" : "heart", an: herz == true) { Task { await herzUmschalten(top.foto) } }
                }
                rundKnopf("Kommentar", "bubble.left") { galerie = GalerieWahl(fotos: [top.foto], start: top.foto) }
            }
            if freund { rundKnopf("Nachricht", "paperplane") { nachricht() } }
        }
        .padding(.top, 3)
    }

    /// Web .obs-rb: runder Knopf 52 pt, Beschriftung darunter; Hauptknopf in Akzentfarbe, Herz an = rot gefüllt
    private func rundKnopf(_ titel: String, _ symbol: String, haupt: Bool = false, an: Bool = false,
                           _ tun: @escaping () -> Void) -> some View {
        Button(action: tun) {
            VStack(spacing: 6) {
                Group {
                    if haupt {
                        Image(systemName: symbol).font(.system(size: 20, weight: .regular))
                            .foregroundStyle(Farbe.aufAkzent)
                            .frame(width: 52, height: 52)
                            .akzentFlaeche(Circle())
                    } else {
                        Image(systemName: symbol).fein(21)
                            .foregroundStyle(an ? Color(hex: 0xC4584F) : Farbe.text)
                            .frame(width: 52, height: 52)
                            .glassEffect(.regular.interactive(), in: Circle())
                    }
                }
                Text(titel).font(.system(size: 12.5, weight: .medium)).foregroundStyle(Farbe.text).lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func eigeneZeile(_ e: ReiseKopf) -> some View {
        let w = StartLage.tage(heuteSchluessel(), e.start)
        let ziel = e.ziele.first ?? (e.name.isEmpty ? "zu deiner Reise" : e.name)
        return Button { aktion(.eigeneReise(e.id)) } label: {
            HStack {
                Text(w == 1 ? "Morgen geht deine Reise los" : "Noch \(w) Tage bis \(ziel)")
                    .font(.system(size: 13.5, weight: .medium)).foregroundStyle(Farbe.text)
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise)
            }
            .padding(.leading, 14).padding(.trailing, 12)
            .frame(height: 38)
            .glassEffect(.regular.interactive(), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    // MARK: Handlungen

    private func nachricht() {
        ChatModell.shared.starten(uid: uid)
        chat = ChatZielId(id: ChatKennung.zweier(uid, kopf.besitzer))
    }

    private func herzLaden() async {
        // Vorschau/Canvas: kein Firebase, Herz-Knopf trotzdem zeigen (Bildvergleich)
        guard FirebaseStart.an else { herzRechte = FotoRechte(ersteller: kopf.besitzer, mitglieder: [kopf.besitzer, uid], geladen: true); herz = false; return }
        let f = oberstesFoto
        guard !f.isEmpty else { return }
        let rechte = await FotoRechte.laden(reise: kopf.id, foto: f)
        herzRechte = rechte
        guard rechte.darfSchreiben(uid) else { return }
        let d = try? await Firestore.firestore().collection("trips").document(kopf.id).collection(rechte.sammlung)
            .document("lk_\(f)_\(uid)").getDocument()
        herz = d?.exists == true
    }

    private func herzUmschalten(_ f: String) async {
        guard let rechte = herzRechte else { return }
        let an = !(herz ?? false)
        herz = an
        do { try await FotoSozial.fotoHerz(reise: kopf.id, foto: f, rechte: rechte, an: an) }
        catch { herz = !an }
    }
}

/// Meta-Zeile wie Web .obs-meta: Symbol 14 pt, Abstand 5
private struct MetaLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon.font(.system(size: 13, weight: .light))
            configuration.title
        }
    }
}
