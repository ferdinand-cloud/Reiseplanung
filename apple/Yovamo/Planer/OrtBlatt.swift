import SwiftUI
import MapKit
import FirebaseFirestore
import YovamoKern

/// Ort aus dem Tagesplan als Bereich von unten (Vorbild Ortskarte/Ort-Detail):
/// kleine Karte, Name, Tag und Uhrzeit, Notiz, Adresse, Fotos. × rechts. Mitreisende bewerten, setzen Uhrzeit und Notiz,
/// fügen Fotos hinzu (`OrtBearbeiten`) und haken unten ab.
struct OrtBlatt: View {
    let reise: Reise
    let ort: Ort
    let tag: String
    @Environment(\.dismiss) private var schliessen
    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @Environment(\.ansichtStift) private var ansichtStift
    /// liegt die Ortskarte schon in einem `.bereich()` (Karte: `OrtSeiten`), gelten dessen Höhen
    @Environment(\.imBereich) private var imBereich
    @State private var meldung: String?
    @State private var teilen = false

    private var aktuell: Reise { modell?.reise ?? reise }

    /// Im Chat teilen wie `chPlaceFrom`: nur Mitreisende, nur Orte mit Lage, nie private Orte oder private Fotos
    private var teilbar: Bool {
        guard let m = modell, m.darfSchreiben, ort.hatLage, !ort.istPlatzhalter else { return false }
        let wurzel = ort.unterortVon ?? ort.id
        return !(aktuell.roh["privP"]?[wurzel]?.istWahr ?? false) && !(aktuell.roh["privP"]?[ort.id]?.istWahr ?? false)
    }

    private var chatOrt: [String: Any] {
        let r = aktuell, ich = modell?.ich ?? ""
        let b = r.bewertung(ort.id, von: ich, besitzer: modell?.personen.besitzer ?? "")
        let fotos = r.fotos(ort.id).filter { !(r.roh["privPh"]?[$0]?.istWahr ?? false) }
        return ChatTeilen.ort(name: ort.name, kategorie: ort.kategorie, breite: ort.breite ?? 0, laenge: ort.laenge ?? 0,
                              adresse: ort.adresse ?? "", reise: r.name, ortId: ort.id, reiseId: r.id,
                              bewertung: b == 0 ? nil : b, vorschau: nil, fotos: fotos)
    }

    /// Rechts in der Titelzeile wie Web (`card` Kopf): Tavi · Stift (nur Ansicht) · ×
    private var kopfKnoepfe: some View {
        HStack(spacing: 8) {
            TaviKnopf(kontext: .ort(ort.name), groesse: 32, mitBlase: false)   // Ortskarte hat keinen Anlass
            // Web edPen: in der Ansicht (Karte „Unterwegs“) Stift links neben dem ×, schaltet aufs Planen, die Ortskarte bleibt offen
            if let stift = ansichtStift {
                Button { stift() } label: {
                    Image(systemName: "pencil").font(.system(size: 15, weight: .semibold)).foregroundStyle(Farbe.text)
                }
                .buttonStyle(.glass).buttonBorderShape(.circle).tint(Farbe.text)
                .accessibilityLabel("Bearbeiten")
            }
            SchliessenKnopf { schliessen() }
        }
    }

    var body: some View {
        NavigationStack {
            // Web: „Im Chat schicken“ steht in Mehr › Teilen (`chshare`), nicht oben links
            OrtInhalt(reise: aktuell, ort: ort, tag: tag, imChat: teilbar ? { teilen = true } : nil, kopfKnoepfe: AnyView(kopfKnoepfe))
                // Web: Tavi und × stehen in der Zeile des Titels (keine eigene Leiste darüber, spart ~50 pt)
                .toolbar(.hidden, for: .navigationBar)
                .sheet(isPresented: $teilen) { Group {
                    AnChatSenden(uid: modell?.ich ?? "", nachricht: ["place": chatOrt], vorschau: ort.name)
                }.blattGrund() }
        }
        .speicherMeldung($meldung)
        .modifier(EigeneHoehen(aktiv: !imBereich))
    }
}

/// Allein geöffnet (Tagesplan, Rückblick, Mitteilungen …) ist die Ortskarte selbst ein Bereich mit zwei Höhen
private struct EigeneHoehen: ViewModifier {
    let aktiv: Bool
    func body(content: Content) -> some View {
        if aktiv { content.bereich(stufeMelden: true) } else { content }
    }
}

/// Ortskarte wie die Web-App (`card`, Stufe Mittel): Kopf mit Kategorie, Name, Art; Kapseln Tag ⌄ und Sichtbarkeit;
/// Leiste Abhaken · Bewerten · Route · Mehr; darunter Foto-Kachel und Angaben (Adresse, Öffnungszeiten, Kontakt)
/// und direkt die Details (Bewertung, Uhrzeit, Notiz, Merken, Kommentare) – Vorschlag 4 statt eigener Seite.
struct OrtInhalt: View {
    let reise: Reise
    let ort: Ort
    let tag: String
    @State private var galerie: GalerieAuswahl?
    @State private var meldung: String?
    /// „Am Tag gruppieren“ / „Gruppe am Tag“ (Web `dgpick`): Tag des Orts
    @State private var gruppierenTag: GruppierenTag?
    @State private var neueGruppeFragen = false
    @State private var neueGruppe = ""
    @State private var loeschenFragen = false
    /// „Als Hotel übernehmen“ (Web `stay2h` → Unterkunft mit Quell-Ort)
    @State private var alsHotel: UnterkunftWahl?
    @State private var frage: Rueckfrage?
    /// Kommentare: Liste im Inhalt, Feld fest unten (einheitlicher Aufbau A wie Web, Ferdinand 21.12.2026)
    @State private var kommentare = OrtKommentarZustand()
    /// Mehr › „Im Chat schicken“ (Web `chshare`); nil = nicht teilbar
    var imChat: (() -> Void)? = nil
    /// Knöpfe rechts in der Titelzeile (Ortskarte als Bereich: Tavi · ×); nil = Seite mit Leiste (z. B. aus Alternativen)
    var kopfKnoepfe: AnyView? = nil
    @Environment(\.dismiss) private var schliessen
    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @Environment(\.stationBei) private var stationBei

    struct GruppierenTag: Identifiable { let id: String }

    private var aktuell: Reise { modell?.reise ?? reise }
    /// Gruppe am Tag, zu der dieser Ort gehört (`dgFor`)
    private func tagesGruppe(_ k: String) -> String? {
        aktuell.tagesGruppen(k).first { aktuell.tagesGruppeMitglieder(k, $0).contains(ort.id) }
    }
    /// Karte „Unterwegs“ (Web finRO): nur lesen
    @Environment(\.ansichtStift) private var ansichtStift
    private var bearbeiter: ReiseModell? { modell.flatMap { $0.kannAendern && ansichtStift == nil ? $0 : nil } }
    private var echterOrt: Bool { ort.art != "hotel" && !ort.istPlatzhalter }

    private var koordinate: CLLocationCoordinate2D? {
        guard let la = ort.breite, let lo = ort.laenge else { return nil }
        return CLLocationCoordinate2D(latitude: la, longitude: lo)
    }

    private var ortTag: Tag? {
        guard let k = aktuell.tag(von: ort.id) else { return nil }
        return aktuell.tage.first { $0.schluessel == k }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                kopf
                kapseln
                aktionen
                HStack(alignment: .top, spacing: 10) {
                    fotoKachel
                    angaben
                }
                // ÖPNV in der Nähe (Web stationLine): nur in Ortskarten der Karte, nächste gezeichnete Station
                if echterOrt, let la = ort.breite, let lo = ort.laenge, let s = stationBei?(la, lo) {
                    StationZeile(h: s.0, meter: s.1)
                }
                // Einheitlicher Aufbau A (Ferdinand 21.12.2026, wie Web): Groß = Klein plus mehr darunter – Fotos nebeneinander, dann Notiz
                fotos
                if bearbeiter == nil, let n = aktuell.notiz(ort.id) {
                    VStack(alignment: .leading, spacing: 6) {
                        InselTitel(text: "Notiz")
                        Insel {
                            Text(n).font(.system(size: 15)).foregroundStyle(Farbe.text).padding(16)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                // Vorschlag 4 (Ferdinand): Details direkt darunter statt eigener Seite – in der hohen Stufe sichtbar
                OrtDetailsInhalt(reise: aktuell, ort: ort, mitNotiz: false, kommentare: kommentare)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
        .scrollGrundAus()
        .safeAreaInset(edge: .bottom, spacing: 0) { KommentarFeldUnten(ort: ort, zustand: kommentare) }
        // Ferdinand 18.12.2026: klein/halbhoch scrollt nichts, Wischen nach oben öffnet die große Ansicht (wie Apple Karten)
        .scrolltErstHoch()
        .navigationTitle(ort.name)
        .navigationBarTitleDisplayMode(.inline)
        .speicherMeldung($meldung)
        .fullScreenCover(item: $galerie) { g in FotoGalerie(reise: aktuell.id, fotos: g.fotos, aktuell: g.start, texte: aktuell.fotoTexte) }
        .confirmationDialog("Ort löschen?", isPresented: $loeschenFragen, titleVisibility: .visible) {
            Button("Löschen", role: .destructive) {
                guard let m = bearbeiter else { return }
                Task {
                    if let f = await m.aendern(.gemerkt(.loeschen(ort: ort.id))) { meldung = f } else { schliessen() }
                }
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("„\(ort.name.isEmpty ? "Ort" : ort.name)“ wird aus der Reise entfernt.")
        }
        .sheet(item: $alsHotel) { w in
            UnterkunftBlatt(reise: aktuell, entwurf: w.entwurf, entfernen: nil) { e in
                reiseAendern(.unterkunftSpeichern(e), bearbeiter, frage: $frage, meldung: $meldung)
            }
        }
        .rueckfrage($frage, meldung: $meldung, modell: bearbeiter)
        .alert("Neue Gruppe", isPresented: $neueGruppeFragen) {
            TextField("z. B. Central Park", text: $neueGruppe)
            Button("Abbrechen", role: .cancel) {}
            Button("Anlegen & zuordnen", action: gruppeAnlegen)
        } message: { Text("Der Ort kommt gleich in die neue Gruppe. Mehrere Gruppen sind möglich.") }
        .sheet(item: $gruppierenTag) { t in
            GruppeAmTagBlatt(reise: aktuell, tag: t.id, gruppe: tagesGruppe(t.id), ausgehend: ort.id) { a in speichern(a) }
        }
    }

    /// Menü „Mehr“ › Planen (Web `openCardMore`): Danach ins Hotel · Nochmal besuchen · Zurückstellen / Wieder zu Gemerkt
    @ViewBuilder private var planenMenue: some View {
        let k = ortTag?.schluessel
        if let k, aktuell.hotelDesTages(k)?.lage != nil, !aktuell.erledigt(ort.id) {
            Button { speichern(.hotelDanach(tag: k, nach: ort.id, neueId: ReiseBearbeiten.neueId("v"))) } label: {
                Label("Danach ins Hotel", systemImage: "bed.double")
            }
        }
        if k != nil {
            Menu {
                ForEach(aktuell.tage) { t in
                    Button("Tag \(t.nummer) · \(Datum.kurz(t.schluessel))") {
                        speichern(.nochmalBesuchen(ort: ort.id, tag: t.schluessel, neueId: ReiseBearbeiten.neueId("v")))
                    }
                    .disabled(t.schluessel == k)
                }
            } label: { Label("Nochmal besuchen", systemImage: "arrow.clockwise") }
        }
        // Web tovia (stopToVia): aus dem Tagesplan nehmen, die Gehroute führt hier vorbei (Wegpunkt der passenden Etappe)
        if let k, !aktuell.erledigt(ort.id), echterOrt, let la = ort.breite, let lo = ort.laenge {
            Button { nurAlsWegpunkt(tag: k, lage: Lage(breite: la, laenge: lo)) } label: {
                Label("Nur als Wegpunkt", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
            }
        }
        if k == nil, ort.unterortVon == nil {
            let park = aktuell.zurueckgestellt(ort.id)
            Button { speichern(.gemerkt(.zurueckstellen(ort: ort.id, an: !park))) } label: {
                Label(park ? "Wieder zu Gemerkt" : "Zurückstellen", systemImage: park ? "arrow.uturn.backward" : "archivebox")
            }
        }
    }

    /// Menü „Mehr“ › Zuordnen: Als Alternative für … (Platzhalter)
    @ViewBuilder private var zuordnenMenue: some View {
        let ph = aktuell.offenePlatzhalter
        if ort.art != "hotel" { gruppenMenue }
        if !ph.isEmpty, ort.breite != nil {
            Menu {
                ForEach(ph, id: \.id) { p in
                    let an = aktuell.istAlternative(ort.id, fuer: p.id)
                    Button { speichern(.platzhalterAlternative(platzhalter: p.id, ort: ort.unterortVon ?? ort.id)) } label: {
                        if an { Label("\(p.name) · \(Datum.kurz(p.tag))", systemImage: "checkmark") }
                        else { Text("\(p.name) · \(Datum.kurz(p.tag))") }
                    }
                }
            } label: { Label("Als Alternative für …", systemImage: "rectangle.dashed") }
        }
        if let e = UnterkunftEntwurf.alsHotel(ort, in: aktuell) {
            Button { alsHotel = UnterkunftWahl(entwurf: e, neuerOrt: nil) } label: { Label("Als Hotel übernehmen", systemImage: "bed.double") }
        }
        if aktuell.kannUnterkunft(ort) {
            Button { speichern(.unterkunftVormerken(ort: ort.id)) } label: {
                Label(ort.kategorie == "hotel" ? "Keine Unterkunft" : "Als Unterkunft vormerken",
                      systemImage: ort.kategorie == "hotel" ? "bed.double.fill" : "bed.double")
            }
        }
    }

    /// „Gruppe(n)“ / „Zu Gruppe hinzufügen“ (Web `grppick` › `openGrpPop(ort)`): Gruppen an-/abwählen, „Keine Gruppe“,
    /// neue Gruppe anlegen und zuordnen. Besuche (`of`) gehören zur Gruppe ihres Orts.
    @ViewBuilder private var gruppenMenue: some View {
        let wurzel = ort.unterortVon.flatMap { aktuell.orte[$0] } ?? ort
        let drin = aktuell.gruppenIds(wurzel)
        Menu {
            Button { speichern(.ortGruppe(ort: ort.id, gruppe: "", an: false)) } label: {
                if drin.isEmpty { Label("Keine Gruppe", systemImage: "checkmark") } else { Text("Keine Gruppe") }
            }
            ForEach(aktuell.gruppen) { g in
                let an = drin.contains(g.id)
                Button { speichern(.ortGruppe(ort: ort.id, gruppe: g.id, an: !an)) } label: {
                    let unter = aktuell.gruppeIstOrt(g.id) ? "Ort" : "Thema"
                    if an { Label("\(g.name) · \(unter)", systemImage: "checkmark") } else { Text("\(g.name) · \(unter)") }
                }
            }
            Divider()
            Button { neueGruppe = "" ; neueGruppeFragen = true } label: { Label("Neue Gruppe …", systemImage: "plus") }
        } label: {
            Label(gruppenTitel(drin), systemImage: "square.stack")
        }
    }

    private func gruppenTitel(_ drin: [String]) -> String {
        if drin.count > 1 { return "Gruppen · \(drin.count)" }
        if let g = drin.first, let n = aktuell.gruppenName(g) { return "Gruppe · \(n)" }
        return "Zu Gruppe hinzufügen"
    }

    /// „Anlegen & zuordnen“ (Web `grpNew` mit Ort): gleichnamige Gruppe wird genutzt, Art wie Web-Standard „Ort“
    private func gruppeAnlegen() {
        let n = String(neueGruppe.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        guard !n.isEmpty, let m = bearbeiter else { return }
        let id = ReiseBearbeiten.neueId("g"), o = ort.unterortVon ?? ort.id
        Task {
            if let f = await m.aendern(.gruppeNeu(id: id, name: n, art: "o")) { meldung = f; return }
            meldung = await m.aendern(.gruppeZuordnen(orte: [o], name: n, neueGruppe: id))
        }
    }

    /// Stopp entfernen, dann Wegpunkt in die Etappe mit dem kleinsten Umweg. Wie Web `stopToVia` (Ferdinand 16.12.2026):
    /// ein Unterort oder ein leerer Ort (keine Notiz, keine Fotos, keine eigene Bewertung, keine Kommentare;
    /// Suchtreffer oder ohne Beschreibung) wird danach gelöscht, sonst bleibt er als gemerkter Ort.
    private func nurAlsWegpunkt(tag k: String, lage q: Lage) {
        guard let m = bearbeiter else { return }
        let id = ort.id
        Task {
            let leer = await ortLeer(m)
            if let f = await m.aendern(.stoppEntfernen(ort: id)) { meldung = f; return }
            guard let r = m.reise, let w = r.besteEtappe(fuer: q, tag: k),
                  let a = WegVorschlaege.pfad(w).first, let b = WegVorschlaege.pfad(w).last else { return }
            meldung = await m.aendern(.wegpunkte(tag: k, nach: w.nach.id, punkte: Reise.wegpunktEinfuegen(q, in: w.wegpunkte, von: a, nach: b)))
            if meldung == nil, leer { meldung = await m.aendern(.gemerkt(.loeschen(ort: id))) }
            if meldung == nil { schliessen() }
        }
    }

    /// Web: `p.of || (bare && (p.k === "spot" || !p.note))`
    private func ortLeer(_ m: ReiseModell) async -> Bool {
        if ort.unterortVon != nil { return true }
        guard let r = m.reise else { return false }
        let beschreibung = ort.roh["note"]?.text ?? ""
        guard ort.art == "spot" || beschreibung.isEmpty else { return false }
        guard r.notiz(ort.id) == nil, r.fotos(ort.id).isEmpty,
              r.bewertung(ort.id, von: m.ich, besitzer: m.personen.besitzer) == 0 else { return false }
        return await OrtKommentarModell.keine(reise: r.id, ort: ort.id)
    }

    private func speichern(_ a: ReiseAenderung) {
        guard let m = bearbeiter else { return }
        Task { meldung = await m.aendern(a) }
    }

    // MARK: Kopf

    private var kopf: some View {
        HStack(alignment: .top, spacing: 12) {
            SymbolKreis(symbol: Kategorie.symbol(ort), groesse: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text(ort.name.isEmpty ? "Ohne Namen" : ort.name)
                    .font(.system(size: 23, weight: .bold))
                    .foregroundStyle(Farbe.text)
                let unter = [KategorieName.text(ort), aktuell.erledigt(ort.id) ? "Erledigt" : nil].compactMap { $0 }
                if !unter.isEmpty {
                    Text(unter.joined(separator: " · ")).font(.system(size: 15)).foregroundStyle(Farbe.leise)
                }
            }
            Spacer(minLength: 0)
            if let k = kopfKnoepfe { k }
        }
        .padding(.top, kopfKnoepfe == nil ? 4 : 18)
    }

    /// „3 So 13.12. ⌄“ (Tag wechseln, zurück zu Gemerkt) und Sichtbarkeit (Web: Kapseln unter dem Namen)
    private var kapseln: some View {
        HStack(spacing: 14) {
            let inhalt = HStack(spacing: 8) {
                if let t = ortTag {
                    TagKreis(nummer: t.nummer, groesse: 24)
                    Text(Datum.kurz(t.schluessel) + (aktuell.uhrzeit(ort.id).map { " · \($0)" } ?? "")).font(.system(size: 15.5, weight: .semibold)).foregroundStyle(Farbe.text)
                } else {
                    Image(systemName: "bookmark").font(.system(size: 14)).foregroundStyle(Farbe.leise)
                    Text("Gemerkt").font(.system(size: 15.5, weight: .semibold)).foregroundStyle(Farbe.text)
                }
                if bearbeiter != nil && echterOrt {
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(Farbe.leise)
                }
            }
            if bearbeiter != nil && echterOrt && !aktuell.tage.isEmpty {
                Menu {
                    ForEach(aktuell.tage) { t in
                        Button("Tag \(t.nummer) · \(Datum.kurz(t.schluessel))") { speichern(.stoppAufTag(ort: ort.id, tag: t.schluessel)) }
                            .disabled(t.schluessel == ortTag?.schluessel)
                    }
                    if ortTag != nil {
                        Divider()
                        Button { speichern(.stoppEntfernen(ort: ort.id)) } label: { Label("Zurück zu Gemerkt", systemImage: "bookmark") }
                    }
                } label: { inhalt }
                .buttonStyle(.plain)
                .accessibilityLabel("Tag wählen")
            } else {
                inhalt
            }
            if let m = bearbeiter, echterOrt {
                // Web: Sichtbarkeit leise grau neben der Tag-Kapsel, nicht in App-Farbe
                SichtbarkeitKnopf(modell: m, ort: ort.unterortVon ?? ort.id)
                    .font(.system(size: 15))
                    .tint(Farbe.leise)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: Aktionen

    /// Ferdinand 18.12.2026: steht nur „Route“ in der Leiste (Ansicht, Beobachter, Hotel), war sie eine fast leere graue
    /// Fläche mit kleinem Symbol in der Mitte, kaum vom Grund zu unterscheiden → dann blaue Hauptaktion volle Breite
    /// Ferdinand 21.12.2026 (einheitlicher Aufbau A wie Web): im Gehmodus dieselbe weiße Leiste wie beim Bearbeiten –
    /// Bewertung · Route · Mehr; die blaue Hauptaktion bleibt nur, wenn Route wirklich der einzige Knopf ist
    @ViewBuilder private var aktionen: some View {
        if bearbeiter != nil && echterOrt {
            aktionsLeiste
        } else if echterOrt && gehFelder >= 2 {
            gehLeiste
        } else if let k = koordinate {
            Button { routeZeigen(k) } label: {
                Label("Route", systemImage: "location.fill")
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 30)
            }
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .tint(Farbe.akzent)
            .accessibilityLabel("Route")
        }
    }

    /// eigene Bewertung (0 = keine), auch in der Ansicht sichtbar
    private var meineStufe: Int {
        aktuell.bewertung(ort.id, von: modell?.ich ?? "", besitzer: modell?.personen.besitzer ?? "")
    }

    /// Felder der Leiste im Gehmodus: Bewertung (wenn gesetzt), Route (mit Lage), Mehr (wenn teilbar)
    private var gehFelder: Int {
        (meineStufe != 0 ? 1 : 0) + (koordinate != nil ? 1 : 0) + (imChat != nil ? 1 : 0)
    }

    /// Leiste im Gehmodus (Web `ctiles` in der Ansicht): Bewertung nur lesend · Route · Mehr
    private var gehLeiste: some View {
        let stufe = meineStufe
        return HStack(spacing: 0) {
            if stufe != 0 {
                aktionInhalt(Bewertung.name(stufe) ?? "Bewertet", "star.fill", an: true)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Bewertung: \(Bewertung.name(stufe) ?? "Bewertet")")
                if koordinate != nil || imChat != nil { trenner }
            }
            if let k = koordinate {
                aktion("Route", "location") { routeZeigen(k) }
                if imChat != nil { trenner }
            }
            if let imChat {
                Menu {
                    Button(action: imChat) { Label("Im Chat schicken", systemImage: "paperplane") }
                } label: { aktionInhalt("Mehr", "ellipsis") }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 10)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func routeZeigen(_ k: CLLocationCoordinate2D) {
        // eigene Navigation (Ferdinand 14.12.2026): Vorschau auf der Karte, Apple Karten dort unter „In Apple Karten öffnen“
        NavigationModell.shared.vorschau(.init(id: ort.id, name: ort.name, lage: Lage(breite: k.latitude, laenge: k.longitude), ortId: ort.id))
    }

    private var aktionsLeiste: some View {
        let ich = modell?.ich ?? ""
        let stufe = aktuell.bewertung(ort.id, von: ich, besitzer: modell?.personen.besitzer ?? "")
        let eingeplant = ortTag != nil
        let fertig = aktuell.erledigt(ort.id)
        return HStack(spacing: 0) {
            if bearbeiter != nil && eingeplant && echterOrt {
                aktion(fertig ? "Erledigt" : "Abhaken", fertig ? "checkmark.circle.fill" : "circle", an: fertig) {
                    speichern(.erledigt(ort: ort.id, an: !fertig))
                }
                .sensoryFeedback(.success, trigger: fertig) { alt, neu in !alt && neu }
                trenner
            }
            if bearbeiter != nil && echterOrt {
                Menu {
                    Picker("Bewertung", selection: Binding(get: { stufe }, set: { speichern(.bewertung(ort: ort.id, uid: ich, stufe: $0)) })) {
                        ForEach(Bewertung.stufen, id: \.code) { s in Text(s.name).tag(s.code) }
                        Text("Keine Bewertung").tag(0)
                    }
                } label: {
                    aktionInhalt(stufe == 0 ? "Bewerten" : (Bewertung.name(stufe) ?? "Bewertet"), stufe == 0 ? "star" : "star.fill", an: stufe != 0)
                }
                .buttonStyle(.plain)
                trenner
            }
            if let k = koordinate {
                aktion("Route", "location") { routeZeigen(k) }
                if bearbeiter != nil && echterOrt { trenner }
            }
            if bearbeiter != nil && echterOrt {
                Menu {
                    if let k = ortTag?.schluessel {
                        Button { speichern(.tagesHighlight(tag: k, name: ort.name)) } label: {
                            Label(aktuell.tagesHighlight(k) == ort.name ? "Kein Highlight mehr" : "Highlight des Tages", systemImage: "sparkles")
                        }
                        Button { gruppierenTag = GruppierenTag(id: k) } label: {
                            Label(tagesGruppe(k).flatMap { aktuell.gruppenName($0) }.map { "Gruppe am Tag · \($0)" } ?? "Am Tag gruppieren",
                                  systemImage: "square.stack.3d.up")
                        }
                    }
                    if ortTag != nil {
                        Button(role: .destructive) { speichern(.stoppEntfernen(ort: ort.id)) } label: {
                            Label(ort.unterortVon != nil ? "Weiteren Besuch entfernen" : "Aus dem Tag nehmen", systemImage: ort.unterortVon != nil ? "minus.circle" : "bookmark")
                        }
                    }
                    planenMenue
                    zuordnenMenue
                    if let imChat {
                        Section("Teilen") {
                            Button(action: imChat) { Label("Im Chat schicken", systemImage: "paperplane") }
                        }
                    }
                    Divider()
                    Button(role: .destructive) { loeschenFragen = true } label: { Label("Löschen", systemImage: "trash") }
                } label: { aktionInhalt("Mehr", "ellipsis") }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 10)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var trenner: some View {
        Rectangle().fill(Farbe.leise.opacity(0.2)).frame(width: 0.5, height: 34)
    }

    private func aktion(_ t: String, _ s: String, an: Bool = false, _ tun: @escaping () -> Void) -> some View {
        Button(action: tun) { aktionInhalt(t, s, an: an) }.buttonStyle(.plain)
    }

    private func aktionInhalt(_ t: String, _ s: String, an: Bool = false) -> some View {
        VStack(spacing: 5) {
            Image(systemName: s)
                .font(.system(size: 20, weight: .light))
                .foregroundStyle(an ? Farbe.akzent : Farbe.text)
                .contentTransition(.symbolEffect(.replace))
            Text(t).font(.system(size: 13)).foregroundStyle(Farbe.text).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, minHeight: 50)
        .contentShape(Rectangle())
    }

    // MARK: Foto-Kachel und Angaben

    @ViewBuilder private var fotoKachel: some View {
        let f = aktuell.fotos(ort.id)
        if let erstes = f.first {
            Button { galerie = GalerieAuswahl(fotos: f, start: erstes) } label: {
                // wie Web `.cphb`: mehrere Fotos als Stapel mit Zahl, Antippen öffnet alle zum Wischen
                FotoFlaeche(quelle: .reise(reise: aktuell.id, foto: erstes), kante: 240)
                    .frame(width: 120, height: 150)
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(alignment: .bottomLeading) {
                        if f.count > 1 {
                            Label("\(f.count)", systemImage: "square.on.square")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white)
                                .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
                                .padding(9)
                        }
                    }
                    .background {
                        if f.count > 1 {
                            FotoFlaeche(quelle: .reise(reise: aktuell.id, foto: f[1]), kante: 240)
                                .frame(width: 120, height: 150)
                                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                                .opacity(0.9)
                                .rotationEffect(.degrees(4))
                                .offset(x: 5, y: -2)
                        }
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(f.count > 1 ? "\(f.count) Fotos ansehen" : "Foto ansehen")
        } else if let m = bearbeiter, echterOrt {
            OrtFotosKnopf(modell: m, ort: ort.id) {
                VStack(spacing: 8) {
                    Image(systemName: "photo.badge.plus").font(.system(size: 22, weight: .light)).foregroundStyle(Farbe.text)
                    Text("Foto hinzufügen").font(.system(size: 14)).foregroundStyle(Farbe.text).multilineTextAlignment(.center)
                }
                .frame(width: 120, height: 150)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder private var angaben: some View {
        VStack(spacing: 10) {
            if let a = ort.adresse {
                Insel {
                    Text(a).font(.system(size: 15)).foregroundStyle(Farbe.text)
                        .padding(.horizontal, 16).padding(.vertical, 12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            // Freunde/Öffentlich wie `rvChips` der Web-App: Empfehlungen anderer zum selben Ort
            if let la = ort.breite, let lo = ort.laenge, echterOrt, !ort.istPlatzhalter {
                OrtEmpfehlungenInsel(reise: aktuell, name: ort.name, breite: la, laenge: lo, ich: modell?.ich ?? "")
            }
            // Öffnungszeiten (OpenStreetMap), Webseite und Telefon (Overture) wie die Ortskarte der Web-App
            if let la = ort.breite, let lo = ort.laenge, echterOrt, ort.art != "photo" {
                OrtInfosInsel(name: ort.name, lage: Lage(breite: la, laenge: lo), tag: ortTag?.schluessel,
                              uhrzeit: aktuell.uhrzeit(ort.id))
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// Fotos in Groß (Web `.jp-grid`, BEWEGUNG Block 7 Nr. 11): NUR nebeneinander, höchstens drei, ab dem vierten „+N“ auf dem dritten
    @ViewBuilder private var fotos: some View {
        let f = aktuell.fotos(ort.id)
        if f.count > 1 {
            let reihe = Array(f.prefix(3))
            VStack(alignment: .leading, spacing: 6) {
                InselTitel(text: "Fotos · \(f.count)")
                HStack(spacing: 6) {
                    ForEach(reihe, id: \.self) { x in
                        Button { galerie = GalerieAuswahl(fotos: f, start: x) } label: {
                            Color.clear
                                .frame(maxWidth: .infinity)
                                .frame(height: 170)
                                .overlay { FotoFlaeche(quelle: .reise(reise: aktuell.id, foto: x), kante: 240) }
                                .overlay {
                                    if x == reihe.last && f.count > 3 {
                                        ZStack {
                                            Color.black.opacity(0.36)
                                            Text("+\(f.count - 3)").font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                                        }
                                    }
                                }
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Foto ansehen")
                    }
                }
            }
        }
    }
}

/// Details eines Orts (Web `jpedit`): Bewertung, Uhrzeit, Notiz, Merken, Kommentare – in der Ortskarte unter den Angaben
struct OrtDetailsInhalt: View {
    let reise: Reise
    let ort: Ort
    var mitNotiz = true
    /// gesetzt: nur die Liste zeigen, das Feld steht fest unten am Bereich (`KommentarFeldUnten`)
    var kommentare: OrtKommentarZustand? = nil
    static func merkEintrag(_ o: Ort) -> JSONWert {
        .objekt(["n": .text(o.name), "c": o.roh["c"] ?? .text("sight"), "addr": o.roh["addr"] ?? .text(""),
                 "la": .zahl(o.breite ?? 0), "lo": .zahl(o.laenge ?? 0)])
    }
    @Environment(\.ansichtStift) private var ansichtStift
    @Environment(ReiseModell.self) private var modell: ReiseModell?

    var body: some View {
        VStack(spacing: 12) {
            if let m = modell, m.kannAendern, ansichtStift == nil {
                OrtBearbeiten(basis: reise, ort: ort, modell: m)
                if ort.hatLage && ort.art != "hotel" && !ort.istPlatzhalter && ort.kategorie != "hotel" {
                    // Gemerkt/Rückblick-Thread: merkt im passenden Ziel und verknüpft den Ort (zl)
                    MerkenKnopf(ort: ort.roh, herkunft: .init(modell: m, ort: ort.unterortVon ?? ort.id)) {
                        Label("Fürs nächste Mal merken", systemImage: "bookmark")
                            .font(.system(size: 15.5, weight: .medium))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                }
            } else if mitNotiz, let n = reise.notiz(ort.id) {
                Insel { Text(n).font(.system(size: 15)).foregroundStyle(Farbe.text).padding(16) }
            }
            // Beobachter merken sich Orte der fremden Reise in den eigenen Zielen (Rundgang-Karte B6, Skript 24.12.2026);
            // nur Name, Art und Lage, keine Verknüpfung zur fremden Reise
            if let m = modell, m.personen.beobachter.contains(m.ich), ort.hatLage, ort.art != "hotel", !ort.istPlatzhalter {
                MerkenKnopf(ort: Self.merkEintrag(ort)) {
                    Label("Für meine Reisen merken", systemImage: "bookmark")
                        .font(.system(size: 15.5, weight: .medium))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glass)
            }
            if FirebaseStart.an, let m = modell, !m.ich.isEmpty, !ort.istPlatzhalter {
                let wurzel = ort.unterortVon ?? ort.id
                VStack(spacing: 6) {
                    InselTitel(text: "Kommentare")
                    OrtKommentare(reise: reise.id, ort: wurzel,
                                  privat: reise.roh["privP"]?[wurzel]?.istWahr ?? false,
                                  mitreisende: m.personen.mitglieder.filter { !m.personen.beobachter.contains($0) },
                                  mitPrivatLesen: m.darfSchreiben, uid: m.ich, reiseModell: m,
                                  zustand: kommentare, teil: kommentare == nil ? .alles : .liste)
                }
            }
        }
    }
}

/// Kommentarfeld fest unten an der großen Ortskarte (Web: Feld unten an `#jPop`; einheitlicher Aufbau A, Ferdinand
/// 21.12.2026). Nur in der hohen Stufe: klein und halbhoch bleibt die Karte frei. Liest die Stufe hier und nicht in
/// `OrtInhalt`, damit ein Stufenwechsel nicht die ganze Ortskarte neu rechnet.
private struct KommentarFeldUnten: View {
    let ort: Ort
    let zustand: OrtKommentarZustand
    @Environment(\.bereichStufe) private var stufe
    @Environment(ReiseModell.self) private var modell: ReiseModell?

    var body: some View {
        let hoch = stufe.map { $0.wert == .large } ?? true
        if hoch, FirebaseStart.an, let m = modell, let r = m.reise, !m.ich.isEmpty, !ort.istPlatzhalter {
            let wurzel = ort.unterortVon ?? ort.id
            OrtKommentare(reise: r.id, ort: wurzel,
                          privat: r.roh["privP"]?[wurzel]?.istWahr ?? false,
                          mitreisende: m.personen.mitglieder.filter { !m.personen.beobachter.contains($0) },
                          mitPrivatLesen: m.darfSchreiben, uid: m.ich, reiseModell: m,
                          zustand: zustand, teil: .eingabe)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Farbe.grund)
        }
    }
}

extension UnterkunftEntwurf {
    /// Gemerkte Unterkunft als Hotel der Reise übernehmen (`stay2h`): nur Hotels mit Lage, noch nicht übernommen, Reise mit Zeitraum
    static func alsHotel(_ o: Ort, in r: Reise) -> UnterkunftEntwurf? {
        guard o.unterortVon == nil, o.kategorie == "hotel", r.unterkunftAusOrt(o.id) == nil, o.breite != nil,
              !r.start.isEmpty, !r.ende.isEmpty else { return nil }
        var e = UnterkunftEntwurf(neueId: ReiseBearbeiten.neueId("h"), ort: o.id, name: o.name, breite: o.breite, laenge: o.laenge,
                                  adresse: o.adresse ?? "", von: r.start, bis: r.ende)
        e.preis = r.unterkunftBuchung(o.id)?["pr"]?.text ?? ""
        return e
    }
}

/// Zwei Zeilen „Freunde“ und „Öffentlich“ (Web `rvChips`): Anzahl und beste Bewertung; Tipp = Bewertungen im Bereich von unten
struct OrtEmpfehlungenInsel: View {
    let reise: Reise
    let name: String
    let breite: Double
    let laenge: Double
    let ich: String
    @State private var zeigen: Vorschlag?
    private var e: EntdeckenModell { .shared }

    var body: some View {
        let fr = OrtEmpfehlungen.passend(name: name, breite: breite, laenge: laenge,
                                         in: e.freunde.values.flatMap { $0 }.filter { $0.von != ich && !Sicherheit.shared.istBlockiert($0.von) })
        let pu = OrtEmpfehlungen.passend(name: name, breite: breite, laenge: laenge,
                                         in: e.oeffentlich.filter { !Sicherheit.shared.istBlockiert($0.von) })
        Insel {
            VStack(spacing: 0) {
                zeile(symbol: "person.2", text: OrtEmpfehlungen.freundeText(fr), farbe: OrtEmpfehlungen.beste(fr), liste: fr, oeffentlich: false)
                Divider().padding(.leading, 48)
                zeile(symbol: "globe", text: OrtEmpfehlungen.oeffentlichText(pu), farbe: nil, liste: pu, oeffentlich: true)
            }
        }
        .task(id: ich) {
            guard !ich.isEmpty else { return }
            e.starten(ich: ich)
            e.freundeSetzen(FreundeModell.shared.kreis.freunde)
            if let m = EntdeckenListe.reiseMitte(reise.roh) { e.gebiet(m) }
        }
        .sheet(item: $zeigen) { v in BewertungenBlatt(v: v).bereich() }
    }

    private func zeile(symbol: String, text: String, farbe: Int?, liste: [Beitrag], oeffentlich: Bool) -> some View {
        Button {
            if let erst = liste.first { zeigen = Vorschlag(beitrag: erst, oeffentlich: oeffentlich, mit: Array(liste.dropFirst())) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol).fein(15).foregroundStyle(Farbe.leise).frame(width: 22)
                Text(text).font(.system(size: 14.5))
                    .foregroundStyle(farbe.flatMap { Bewertung.farbe($0) }.map { Color(hex: $0) } ?? Farbe.text)   // Web rvChips: auch „keine“/„bald“ in normaler Textfarbe
                Spacer(minLength: 0)
                if !liste.isEmpty { Image(systemName: "chevron.right").fein(12).foregroundStyle(Farbe.leise) }
            }
            .padding(.horizontal, 14).padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .allowsHitTesting(!liste.isEmpty)   // nicht .disabled: das blasst die Zeile aus (Web zeigt sie normal)
    }
}

extension OrtKommentarModell {
    /// Ob es an einem Ort keine Kommentare gibt (`comments` und `pcomments`, je höchstens einer gelesen).
    /// Ohne Firebase oder bei Fehler `false`, damit nichts gelöscht wird, was Kommentare haben könnte.
    static func keine(reise: String, ort: String) async -> Bool {
        guard FirebaseStart.an else { return false }
        let db = Firestore.firestore()
        for col in ["comments", "pcomments"] {
            guard let q = try? await db.collection("trips").document(reise).collection(col)
                .whereField("pid", isEqualTo: ort).limit(to: 1).getDocuments() else { return false }
            if !q.documents.isEmpty { return false }
        }
        return true
    }
}
