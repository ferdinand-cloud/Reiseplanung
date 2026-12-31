import SwiftUI
import UIKit
import PhotosUI
import UniformTypeIdentifiers
import YovamoKern

/// Ein Chat (Einzel, Gruppe, Reisechat) wie die Web-App: Vollbild ohne Leiste, Kopf mit Bild und Name,
/// fixierte Nachricht oben, Verlauf unten verankert, „Neue Nachrichten“ beim Öffnen, ältere beim Hochscrollen.
/// Senden: Text, Antworten (Zitat), Reaktionen, „Tippt …“ (Freigabe Ferdinand 13.12.2026). Fotos/Sprache folgen über Storage.
/// Tastatur: Die Eingabe sitzt in `safeAreaBar` und fährt mit der iOS-Tastatur (gleiche Kurve und Dauer, BEWEGUNG.md Block 5 Nr. 2/3).
struct GespraechAnsicht: View {
    let cid: String
    let modell: ChatModell
    let reisen: [ReiseKopf]
    var zurListe: () -> Void = {}
    /// aus „Mehr“ der Übersicht (chInfoFor): Chat öffnen und gleich die Chat-Info zeigen
    var infoBeimStart = false
    /// aus der Nachrichtensuche: nach dem Laden zu dieser Nachricht springen
    var springeZu: String?

    @State private var g: GespraechModell
    @State private var infoOffen = false
    /// ⋯-Menü im Kopf (ChatKopfMenue): Suche, Profil, Tavi, „Zu Reise hinzufügen“ (Reise teilen mit vorgewählter Einladung)
    /// Suche im Chat wie WhatsApp (ChatSuche.swift): Feld oben statt Kopf, ↑/↓ + Kalender unten
    @State private var suche = ChatSuche()
    /// große Emojis bewegen sich einmal je Öffnen des Chats (GrossEmoji.swift)
    @State private var grossEmojiGespielt = GrossEmojiGespielt()
    @State private var profilUid: String?
    @State private var taviOffen = false
    /// ⋯-Tafel unter dem Kopf (ChatKopfMenue.swift)
    @State private var kopfMenue = false
    @State private var reiseEinladen = false
    @State private var neuAb: Int64?
    @State private var zeilenSpeicher = ZeilenSpeicher()
    /// gehaltene Nachricht: Halten-Ebene wie WhatsApp (NachrichtHalten.swift)
    @State private var gehalten: GehalteneNachricht?
    /// wann die Halten-Ebene zuletzt zuging (Tipps kurz danach gehören noch zum Halten)
    @State private var haltenEnde = Date.distantPast
    @State private var haltenWeiche = HaltenWeiche()
    @State private var entwurfAufgabe: Task<Void, Never>?
    @State private var neuGesetzt = false
    @State private var position = ScrollPosition(idType: String.self)
    @State private var galerie: GalerieWahl?
    /// Fotoansicht wie WhatsApp (alle Fotos des Chats, Leisten ein/aus, Teilen-Bereich; 18.12.2026)
    @State private var fotoAnsicht: FotoAnsichtWahl?
    /// „Alle Medien“ aus der Fotoansicht: Geteilt › Fotos
    @State private var alleMedien = false
    @Environment(\.ortAufKarte) private var ortAufKarte
    @State private var pdf: ChatDokument?
    @State private var info: ChatNachricht?
    @State private var ort: GeteilterOrt?
    /// Eingabetext als eigenes Objekt: nur die Eingabezeile liest ihn beim Zeichnen. So baut ein Tastendruck
    /// nicht den ganzen Chat mit allen Blasen neu auf (Apple „Understanding and improving SwiftUI performance“)
    @State private var eingabeText = EingabeText()
    private var text: String {
        get { eingabeText.wert }
        nonmutating set { eingabeText.wert = newValue }
    }
    @State private var antwort: ChatNachricht?
    @FocusState private var fokus: Bool
    @State private var auswahl: [PhotosPickerItem] = []
    @State private var fotos: [EntwurfFoto] = []
    /// HD-Schalter beim Senden (2048 statt 1600 px, Speicherkonzept 17.12.2026); gilt bis zum Senden
    @State private var hd = false
    /// Schalter „1“: das (einzige) Foto im Entwurf geht als Einmal-Foto (ChatEinmal.swift, 25.12.2026)
    @State private var einmal = false
    @State private var einmalAnsicht: ChatNachricht?
    /// Bearbeiten vor dem Senden (Stift im Plus-Bereich, 19.12.2026)
    @State private var fotoBearbeiten = false
    /// „Ort mitsenden“: Aufnahmeort aus den Metadaten als Info am Foto (`al[i].la/lo`), Ferdinand 18.12.2026.
    /// Startwert siehe `ortStandard`; gilt bis zum Senden
    @State private var ortMitsenden = GespraechAnsicht.ortStandard
    /// Startwert des Schalters (Entscheidung Ferdinand 18.12.2026 offen: bis dahin aus, „Privat ist privat“)
    static let ortStandard = false
    @State private var fotosLaden = false
    /// Text, der vor einer Bildunterschrift aus dem Plus-Bereich im Feld stand
    @State private var entwurfDanach: String?
    /// Chat war schon da: fehlt er jetzt, wurde ich aus der Gruppe entfernt
    @State private var warDabei = false
    @State private var neuGeprueft = false
    @State private var aufnahme = SprachAufnahme()
    @State private var meldung: Meldung?
    /// Uhr für „schreibt …“ (alle 2 s; statt TimelineView, siehe Absturz AsyncRenderer 13.12.)
    @State private var uhr = Date()
    @State private var blockZiel: BlockZiel?
    @State private var fotoWahl = false
    @State private var umfrageNeu = false
    /// Reisechat: „Neue Abstimmung“ oder „Platzhalter abstimmen“ (rcSlotPollAsk)
    @State private var abstimmungWahl = false
    @State private var platzhalterWahl = false
    @State private var reiseTeilen = false
    @State private var plusOffen = false
    /// Auswahl zum Löschen (ChatAuswahl.swift): nil = aus
    @State private var loeschAuswahl: Set<String>?
    /// angesprungene Nachricht (Zitat, fixierte Nachricht, Suche) leuchtet kurz auf (Ferdinand 25.12.2026)
    @State private var leuchtet: String?
    @State private var leuchtAufgabe: Task<Void, Never>?
    /// Zeile, die gerade mittig gezeigt werden soll: trägt `ZielMarke`, damit `einmitten` ihre wirkliche Stelle kennt
    @State private var zielZeile: String?
    /// Rückfrage „Nachricht löschen?“ als Bereich von unten
    @State private var loeschWahl: LoeschWahl?
    /// Wofür die Auswahl läuft: Löschen (IMG_3580), Weiterleiten (IMG_3579), ⋯ › Auswählen (beides), 20.12.2026
    @State private var auswahlArt: ChatLoeschen.Art = .loeschen
    @State private var weiterleitAuswahl: WeiterleitAuswahl?
    @State private var teilenInhalt: TeilenInhalt?
    @State private var kameraOffen = false
    @State private var dokumentWahl = false
    /// Nach-unten-Knopf (chDnUpd): sichtbar mit Abstand vom Ende, Zähler ab der zuletzt gesehenen Nachricht
    @State private var untenZeigen = false
    /// letzte Nachricht im Bild: dann nie „Nach unten“ (LazyVStack schätzt die Höhe, der Abstand allein kann täuschen)
    @State private var letzteSichtbar = true
    /// letzter Abstand nach unten, ohne Neuzeichnen je Scrollschritt (Klasse statt Zustandswert)
    @State private var untenRest = UntenRest()
    /// Scroll-Phase ohne Neuzeichnen (für „über das Ende hinaus“ nach abgebrochenem Zurückwischen)
    @State private var rollPhase = RollPhase()
    /// UIScrollView hinter dem Verlauf (für die Systembewegung bei „Nach unten“), ohne Neuzeichnen
    @State private var rollFlaeche = RollFlaeche()
    /// laufendes „Nach unten“ (Nachsehen nach der Bewegung)
    @State private var untenAufgabe: Task<Void, Never>?
    @State private var untenGleiter = NachUntenGleiter()
    /// Tastatur auf: Verlauf mitnehmen (ChatTastaturFolgen.swift)
    @State private var tastaturFolger = TastaturFolger()
    /// schon einmal erschienen: zweites onAppear = abgebrochenes Zurückwischen
    @State private var erschienen = false
    /// Nutzer hat den Verlauf selbst bewegt: erst dann lädt der Ladekreis oben ältere Nachrichten
    @State private var selbstGerollt = false
    @State private var gesehenBis: Int64 = 0
    /// Entwurf: Antwort-Bezug, bis der Verlauf geladen ist
    @State private var entwurfAntwort: String?
    private var sicherheit: Sicherheit { .shared }
    @Environment(\.scenePhase) private var phase

    init(cid: String, modell: ChatModell, reisen: [ReiseKopf], zurListe: @escaping () -> Void = {}, infoBeimStart: Bool = false, springeZu: String? = nil) {
        self.cid = cid
        self.modell = modell
        self.reisen = reisen
        self.zurListe = zurListe
        self.infoBeimStart = infoBeimStart
        self.springeZu = springeZu
        _g = State(initialValue: GespraechModell(cid: cid))
    }

    /// Neuer Zweier-Chat (aus „Neuer Chat“): gibt es noch nicht, entsteht mit der ersten Nachricht
    private var chat: Chat? {
        if let c = modell.chat(cid) { return c }
        let teile = cid.split(separator: "_").map(String.init)
        guard !modell.ich.isEmpty, teile.count == 2, teile.contains(modell.ich) else { return nil }
        return Chat(id: cid, felder: ["members": teile], ich: modell.ich)
    }

    var body: some View {
        let c = chat
        let e = c.map { modell.einstellung($0) } ?? ChatEinstellung()
        let gruppe = c?.gruppe ?? ChatKennung.istGruppe(cid)
        // Gruppen: Nachrichten blockierter Personen ausblenden (Apple 1.2); im Zweier-Chat bleibt der Verlauf sichtbar, Schreiben ist gesperrt
        let sichtbar = gruppe ? g.nachrichten.filter { !sicherheit.istBlockiert($0.von) } : g.nachrichten
        // Zeilen nur neu bauen, wenn sich Verlauf, Einstellung, Blockierte oder Namen ändern – nicht bei jedem Tastendruck
        // (vorher lief ChatLogik.zeilen samt Kalender für alle Nachrichten bei jeder Eingabe; Ferdinand 14.12.: „flüssiger“)
        let schluessel = ZeilenSchluessel(stand: g.stand, einstellung: e, neuAb: neuAb, blockiert: gruppe ? sicherheit.blockiert : [],
                                          namen: (c?.mitglieder ?? []).map { modell.name($0) }.joined(separator: "|"), ich: modell.ich)
        let zeilen = zeilenSpeicher.zeilen(schluessel) {
            ChatLogik.zeilen(sichtbar, ich: modell.ich, gruppe: gruppe, einstellung: e, neuAb: neuAb, name: modell.name)
        }
        // „Gelesen/Zugestellt“ nur unter der letzten eigenen Nachricht (Vorschlag 1, 14.12.2026)
        let letzteEigene = sichtbar.last { $0.von == modell.ich && $0.system == nil && !$0.geloescht }?.id
        let verlauf = ScrollView {
            LazyVStack(spacing: 3) {
                if g.aeltereMoeglich, let erste = g.nachrichten.first, ChatLogik.aeltereSichtbar(aelteste: erste.at, geleert: e.geleert) {
                    ProgressView()
                        .padding(12)
                        // erst nachladen, wenn der Nutzer selbst gerollt hat: beim Öffnen legt der LazyVStack den Ladekreis oben
                        // oft schon an, dann kamen sofort 100 weitere dazu (200 statt 100 beim Öffnen, Messung 20.12.2026)
                        .task(id: selbstGerollt) { if selbstGerollt { await g.aeltereLaden() } }
                }
                if let c, let a = c.anfrage {
                    // Chat-Anfrage zu einer Ankündigung (Web anRqBanner): Empfänger nimmt an/blockiert/meldet, Absender sieht den Hinweis
                    AnfrageBanner(chat: c, anfrage: a, offen: modell.offeneAnfrage(c), name: modell.name(c.partner(ich: modell.ich)),
                                  ueber: a.ueberName.isEmpty ? modell.name(a.ueber) : a.ueberName) { w in
                        let u = c.partner(ich: modell.ich), n = modell.name(u)
                        switch w {
                        case .annehmen: withAnimation(.smooth(duration: 0.3)) { modell.anfrageAnnehmen(c) }
                        case .blockieren: blockZiel = BlockZiel(uid: u, name: n)
                        case .melden: meldung = .person(u, name: n)
                        }
                    }
                    .padding(.bottom, 8)
                }
                if !g.laedt && zeilen.isEmpty {
                    leer
                }
                ForEach(zeilen) { z in
                    zeile(z, chat: c, letzteEigene: letzteEigene)
                        .id(z.id)
                }
                // Fotos, die gerade hochladen: sofort sichtbar mit Ladekreis (WhatsApp, 17.12.2026)
                ForEach(g.ausstehend) { a in ausstehendZeile(a) }
                ForEach(g.offeneFehlgeschlagene) { f in fehlZeile(f, c: c) }
                // „Tippt …“ wie WhatsApp (Ferdinand 25.12.2026): drei hüpfende Punkte als letzte Blase (TipptBlase.swift)
                if let c, !tipptGerade.isEmpty {
                    TipptBlase(namen: c.gruppe ? tipptGerade.map(modell.name).joined(separator: ", ") : "")
                        .padding(.top, 4)
                        .id("tippt")
                        .transition(.tipptBlase)
                }
            }
            .animation(.spring(duration: 0.32, bounce: 0.3), value: tipptGerade)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .scrollTargetLayout()
            // UIScrollView hinter diesem Verlauf merken: „Nach unten“ nutzt die Systembewegung von UIKit (siehe ganzNachUnten)
            .background(RollFinder(ablage: rollFlaeche))
        }
        .scrollGrundAus()
        .defaultScrollAnchor(.bottom)
        // Weiche Kante wie WhatsApp (Ferdinand 20.12.2026): Name und Status stehen jetzt IN der Glaskapsel, darum ist die harte
        // Kante vom 17.12. (Text frei über Fotos, FALLEN 11) nicht mehr nötig – Apple HIG: hart nur für Text außerhalb von Glas.
        // Apples Kante (.scrollEdgeEffectStyle(.soft)) hängt die Kopfleiste erst NACH dem Hereinschieben an (IMG_3566/3567:
        // erst scharf, dann weich) → eigene Kante `KopfSchleier`, Teil des Verlaufs, ab dem ersten Bild da; Apples ausgeblendet.
        .scrollEdgeEffectHidden(true, for: .top)
        // unten immer weich (Mac-Prüfung 20.12.2026): mit der Trefferzahl der Suche (Text außerhalb von Glas) wählte iOS sonst
        // von selbst die harte Kante – über Fotos eine harte waagerechte Linie
        .scrollEdgeEffectStyle(.soft, for: .bottom)
        .overlay(alignment: .top) { KopfSchleier() }
        // Wischen nach links: eigene Nachricht öffnet die Nachrichteninfo, im Zweier-Chat wie in Gruppen (InfoWischen an der Zeile;
        // Ferdinand 25.12.2026 – ersetzt die Spalte mit Haken und Uhrzeit vom 19.12.2026)
        // Tipp in den Verlauf schließt die Tastatur wie bei WhatsApp (Ferdinand 19.12.2026). Gleichzeitig mit den Gesten der
        // Blasen (Foto öffnen, Halten …), die weiter wirken. `fokus` wird hier nur gesetzt, nie im body gelesen: sonst baute
        // jeder Fokuswechsel den ganzen Chat neu auf – genau beim ersten Tippen (Fehlerprotokoll 19.12.2026)
        // Suche: Tipp in den Chat beendet sie (Ferdinand 20.12.2026), Tastatur geht dabei zuerst weich weg (ChatSuche.beenden)
        .simultaneousGesture(TapGesture().onEnded { fokus = false; eingabeText.offen = nil; if suche.an { suche.beenden() } })
        .scrollPosition($position)
        .onScrollGeometryChange(for: CGFloat.self) { geo in
            // kurzer Verlauf (passt ganz ins Bild): kein Abstand nach unten
            let sichtbar = geo.containerSize.height - geo.contentInsets.top - geo.contentInsets.bottom
            if geo.contentSize.height <= sichtbar { return 0 }
            return geo.contentSize.height + geo.contentInsets.bottom - geo.containerSize.height - geo.contentOffset.y
        } action: { _, rest in untenAbstand(rest) }
        // aktuelle Stelle merken (ohne Neuzeichnen): „Nach unten“ hält damit einen rollenden Verlauf an Ort und Stelle an
        // (echt = wirklicher Rest bis zum Ende, ganz unten 0; oben = oberer Rand, den scrollTo(y:) nicht mitrechnet)
        .onScrollGeometryChange(for: [CGFloat].self) {
            [$0.contentOffset.y, $0.contentSize.height - $0.containerSize.height - $0.contentInsets.top - $0.contentOffset.y, $0.contentInsets.top]
        } action: { _, w in untenRest.y = w[0]; untenRest.echt = w[1]; untenRest.oben = w[2] }
        // Tastatur auf: Verlauf fährt um ihre Höhe mit, stand er unten, bleibt die neueste Nachricht über der Eingabe
        // (Ferdinand 25.12.2026; die sichtbare Fläche wird kleiner, die Stelle blieb teils stehen – ChatTastaturFolgen.swift)
        .onScrollGeometryChange(for: VerlaufUnten.self) {
            VerlaufUnten(sichtbar: $0.containerSize.height - $0.contentInsets.top - $0.contentInsets.bottom,
                         rest: $0.contentSize.height + $0.contentInsets.bottom - $0.containerSize.height - $0.contentOffset.y)
        } action: { alt, neu in tastaturFolger.geaendert(alt, neu, sv: rollFlaeche.scroll, aktiv: !suche.an) }
        .onScrollPhaseChange { _, p in
            rollPhase.wert = p
            if !selbstGerollt && (p == .tracking || p == .interacting || p == .decelerating) { selbstGerollt = true }
            // Finger fasst den Verlauf an: laufendes „Nach unten“ sofort abbrechen – auch bei kurzem Wischen zwischen zwei
            // Schritten der Schleife, sonst zöge sie den Verlauf danach wieder ans Ende
            if p == .tracking || p == .interacting { untenAufgabe?.cancel(); untenGleiter.stopp() }
            if p == .idle { ueberEndeZurueck() }
        }
        .onScrollTargetVisibilityChange(idType: String.self, threshold: 0.3) { sichtbarMerken($0) }
        .overlay {
            if g.laedt && g.nachrichten.isEmpty { ProgressView() }
        }
        // Ablauf des Tastatur-Ankers für die Oberflächentests (nur Vorschau), eigene Ansicht: kein Neuzeichnen des Verlaufs
        .overlay(alignment: .topLeading) {
            if TastaturProtokoll.shared.sichtbar { TastaturProtokollText() }
        }
        // „Nach unten“ mittig über der Eingabe (Ferdinand 19.12.2026, IMG_3510). Am Verlauf statt an der Eingabeleiste:
        // dort lag der Knopf per offset außerhalb der safeAreaBar, und Tipps gingen an den Verlauf darunter (Knopf tat nichts).
        // Der Verlauf kennt die Höhe der Leiste als sicheren Bereich, unten ausgerichtet steht der Knopf direkt darüber.
        .overlay(alignment: .bottom) {
            ueberEingabe(c, sichtbar: sichtbar)
        }
        .safeAreaBar(edge: .top) {
            VStack(spacing: 8) {
            if suche.an {
                ChatSucheFeld(suche: suche, finden: { sucheFinden($0, c: c) }, springen: { sucheSpringen($0) },
                              ganzHolen: { await g.ganzHolen(letzte: max(c?.at ?? 0, c?.letzte?.at ?? 0)) })
                    .transition(.opacity)
            }
            if let p = c?.fixiert, !e.verborgen.contains(p.id), !(p.at > 0 && p.at <= e.geleert) {
                Button {
                    // wirkt auch, solange der Verlauf noch rollt (Ferdinand 19.12.2026, wie WhatsApp) – siehe zeigeNachricht
                    zeigeNachricht(p.id)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "pin").foregroundStyle(Farbe.akzent)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Fixiert").font(.caption.weight(.semibold)).foregroundStyle(Farbe.text)
                            Text(p.text).font(.caption).foregroundStyle(Farbe.leise).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                }
                .buttonStyle(FlaechenStil())
                .glassEffect(.regular, in: .capsule)
                .padding(.horizontal, 12)
            }
            }
        }
        .safeAreaBar(edge: .bottom) {
            if suche.an {
                ChatSucheLeiste(suche: suche, springen: { sucheSpringen($0) }, zumTag: { sucheTag($0, c: c) })
            } else {
                untenLeiste(c, sichtbar: sichtbar)
                    // Oberkante der Eingabe für den Tastatur-Folger (Klasse, kein Neuzeichnen)
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { tastaturFolger.feldGemeldet($0) }
            }
        }
        .background {
            if let a = e.aussehen, !a.istStandard {
                ZStack {
                    ChatHintergrund(aussehen: a, foto: e.hintergrundFoto)
                    // In der Auswahl unscharf wie WhatsApp (IMG_3579/3580): ruhende, unscharfe Kopie blendet nur ein/aus (0,25 s),
                    // die Blasen bleiben scharf; kein Material über dem scrollenden Verlauf (FALLEN: Glas auf bewegter Fläche)
                    if loeschAuswahl != nil {
                        ChatHintergrund(aussehen: a, foto: e.hintergrundFoto)
                            .blur(radius: 14, opaque: true)
                            .transition(.opacity)
                            .accessibilityIdentifier("chat-hintergrund-unscharf")
                    }
                }
                .ignoresSafeArea()
            }
        }
        .environment(\.chatAussehen, e.aussehen ?? ChatAussehen())
        .chatFarben(e.aussehen ?? ChatAussehen())
        .toolbarColorScheme((e.aussehen?.schemaDunkel).map { $0 ? .dark : .light }, for: .navigationBar)
        // immer dieselbe Schließung weitergeben (neue Schließung je Neuzeichnen = jede Blase gilt als geändert)
        .environment(\.nachrichtHalten, haltenWeiche.tun)
        .environment(\.grossEmojiGespielt, grossEmojiGespielt)
        .fullScreenCover(item: $gehalten) { h in
            haltenEbene(h, chat: c)
                .environment(\.chatAussehen, e.aussehen ?? ChatAussehen())
                .chatFarben(e.aussehen ?? ChatAussehen())
                .presentationBackground(.clear)
        }
        .onChange(of: gehalten == nil) { _, zu in if zu { haltenEnde = Date() } }
        .onChange(of: fotos.count) { _, n in if n != 1 { einmal = false } }
        .environment(\.chatReisen, reisen.filter { $0.mitglieder.contains(modell.ich) && !$0.beobachter.contains(modell.ich) })
        .scrollDismissesKeyboard(.interactively)
        .overlay(alignment: .topTrailing) {
            if let c, c.gruppe { TaviHinweisBlase(kontext: .chat(modell.titel(c, reisen: reisen))) }
        }
        // ⋯-Tafel UNTER Kapsel und ⋯ (Ferdinand 20.12.2026, IMG_3555)
        .overlay(alignment: .topTrailing) { kopfTafel(c) }
        .ohneLeiste()
        // Leiste fährt beim Zurück zur Übersicht gleich mit herein (19.12.2026, ChatLeisteZurueck.swift)
        .leisteBeimZurueck()
        .navigationBarTitleDisplayMode(.inline)
        // Auswahl zum Löschen: Zurück weg, × rechts beendet (IMG_3528)
        .navigationBarBackButtonHidden(loeschAuswahl != nil)
        // Suche: Kopf weg, das Suchfeld steht oben an seiner Stelle (IMG_3564)
        .toolbarVisibility(suche.an ? .hidden : .automatic, for: .navigationBar)
        .toolbar {
            if loeschAuswahl != nil {
                ToolbarItem(placement: .topBarTrailing) {
                    SchliessenKnopf { auswahlEnde() }
                        .accessibilityLabel("Auswahl beenden")
                        .accessibilityIdentifier("chat-auswahl-ende")
                }
                .sharedBackgroundVisibility(.hidden)
            }
            // Kopf wie WhatsApp (Ferdinand 20.12.2026, IMG_3549): Bild + Name (+ Status) in EINER Glaskapsel neben Zurück,
            // antippen = Chat-Info (Melden/Blockieren stehen dort). Aller Text im Glas → weiche Scroll-Kante (unten am Verlauf)
            if c != nil {
            ToolbarItem(placement: .topBarLeading) {
                // fixedSize: sonst kürzt die Leiste den Namen auf null Breite (nur das Bild blieb sichtbar, Vergleich 13.12.)
                // Glas am Button selbst, nicht am Etikett – sonst zählt nur der Inhalt als Tippfläche (FALLEN 11)
                Button { if modell.chat(cid) != nil { infoOffen = true } } label: {
                    // höchstens so breit, dass Zurück und ⋯ Platz behalten (langer Gruppenname lief unter ⋯)
                    HoechstBreite(224) { kopf(c) }
                        .padding(.leading, 4).padding(.trailing, 16)
                        .frame(height: 44)
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .capsule)
                .accessibilityHint("Chat-Info öffnen")
                .accessibilityIdentifier("chat-kopf-name")
            }
            .sharedBackgroundVisibility(.hidden)
            }
            // ⋯ statt Video/Anruf (ChatKopfMenue.swift); Tavi steht jetzt dort (vorher eigener Knopf im Gruppenkopf)
            if let c, loeschAuswahl == nil {
                ToolbarItem(placement: .topBarTrailing) {
                    ChatKopfMenueKnopf(offen: $kopfMenue)
                }
            }
        }
        // aufgeteilt, weil der Compiler die ganze Kette nicht in vertretbarer Zeit prüfen kann
        return ablauf(blaetter(verlauf, c: c), c: c)
    }

    /// Direkt über der Eingabe, über dem Verlauf (nichts rückt): „Nach unten“ und die Liste zum Erwähnen mit @
    private func ueberEingabe(_ c: Chat?, sichtbar: [ChatNachricht]) -> some View {
        ZStack(alignment: .bottom) {
            if untenZeigen {
                NachUntenKnopf(neue: neueUnten(sichtbar)) { ganzNachUnten() }
                    .padding(.bottom, 10)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
            if let c, c.gruppe {
                ErwaehnungsListe(eingabe: eingabeText, chat: c, modell: modell)
            }
        }
    }

    /// ⋯-Tafel UNTER Kapsel und ⋯ (Ferdinand 20.12.2026, IMG_3555); eigene Funktion, damit die Kette prüfbar bleibt
    private func sucheNachrichten(_ c: Chat?) -> [ChatNachricht] {
        // Gruppen: was der Verlauf nicht zeigt (Blockierte), ist auch kein Treffer
        ChatGeteilt.sichtbar(g.bekannt, einstellung: c.map { modell.einstellung($0) } ?? ChatEinstellung())
            .filter { (c?.gruppe != true || !sicherheit.istBlockiert($0.von)) && c?.geloeschte[$0.id] == nil }
    }
    private func sucheFinden(_ q: String, c: Chat?) -> [String] { ChatSuche.finden(q, in: sucheNachrichten(c)) }
    private func sucheSpringen(_ id: String) { zeigeNachricht(id) }
    private func sucheTag(_ d: Date, c: Chat?) {
        guard let z = ChatSuche.abTag(d, in: sucheNachrichten(c)) else { return }
        suche.aktuell = nil; suche.index = -1
        zeigeNachricht(z.id)
    }

    @ViewBuilder private func kopfTafel(_ c: Chat?) -> some View {
        if let c, loeschAuswahl == nil {
            ChatKopfTafel(offen: $kopfMenue, gruppe: c.gruppe, reisechat: c.istReisechat, stumm: modell.stumm(c), favorit: modell.favorit(c),
                          suchen: { suche.starten() },
                          stummSchalten: { modell.stummSchalten(c) },
                          profil: { if c.gruppe { infoOffen = true } else { profilUid = c.partner(ich: modell.ich) } },
                          zuReise: { reiseEinladen = true; reiseTeilen = true },
                          tavi: { taviOffen = true },
                          favorisieren: { modell.favorisieren(c, !modell.favorit(c), hinweisen: false) },
                          auswaehlen: { auswahlArt = .alle; withAnimation(.smooth(duration: 0.25)) { loeschAuswahl = [] } })
        }
    }

    private func blaetter<V: View>(_ v: V, c: Chat?) -> some View {
        v
        .meldenAblauf($meldung)
        .modifier(ChatMeldung(modell: modell, aktiv: fotoAnsicht == nil))
        .photosPicker(isPresented: $fotoWahl, selection: $auswahl, maxSelectionCount: max(1, ChatSenden.albumMax - fotos.count), matching: .images)
        .sheet(isPresented: $reiseTeilen, onDismiss: { reiseEinladen = false }) {
            ReiseTeilenWahl(reisen: reisen, ich: modell.ich, chatMitglieder: c?.mitglieder ?? cid.split(separator: "_").map(String.init),
                            name: { modell.name($0) }, einladen: reiseEinladen) { m, letzte in rohSenden(m, letzte: letzte, ort: letzte) }
        }
        .sheet(isPresented: $taviOffen) {
            TaviBlatt(lage: .welt, kontext: .chat(c.map { modell.titel($0, reisen: reisen) } ?? "Chat")).presentationDetents([.large]).blattGrund()
        }
        .navigationDestination(item: $profilUid) { u in FremdesProfil(uid: u, ich: modell.ich) }
        // Löschen wie IMG_3529 (19.12.2026): Bereich von unten statt confirmationDialog (iOS 26 zeigt den als Blase mitten im Bild)
        .sheet(item: $loeschWahl) { w in
            ChatLoeschenBlatt(anzahl: w.ids.count, fuerAlle: w.fuerAlle) { alle in
                loeschWahl = nil
                loeschenAusfuehren(w.ids, fuerAlle: alle, chat: c)
            }
        }
        // Weiterleiten mit Auswahl (IMG_3579, 20.12.2026): alle gewählten in Chat-Reihenfolge, Fotos werden kopiert
        .sheet(item: $weiterleitAuswahl) { w in
            WeiterleitenWahl(modell: modell, reisen: reisen,
                             titel: w.nachrichten.count == 1 ? "Weiterleiten an" : "\(w.nachrichten.count) Nachrichten weiterleiten an") { ziele in
                auswahlEnde()
                modell.weiterleiten(w.nachrichten, aus: cid, an: ziele, reisen: reisen)
            }
        }
        .sheet(item: $teilenInhalt) { t in Group { TeilenBlatt(dinge: t.dinge).presentationDetents([.medium, .large]) }.blattGrund() }
        .sheet(isPresented: $plusOffen) {
            ChatPlusBereich(modell: modell, reisen: reisen, chatMitglieder: c?.mitglieder ?? cid.split(separator: "_").map(String.init),
                            hd: hd, hdUmschalten: { hdUmschalten() }, einmal: $einmal) { w in
                switch w {
                case .fotos: Task { await MediathekZugriff.beiBedarfFragen(); fotoWahl = true }
                case .kamera: kameraOffen = true
                case .abstimmung:
                    if let c, c.istReisechat, !c.reise.isEmpty { abstimmungWahl = true } else { umfrageNeu = true }
                case .dokument: dokumentWahl = true
                }
            } senden: { m, letzte, ort in
                rohSenden(m, letzte: letzte, ort: ort)
            } mediathek: { quelle, unterschrift, bearbeiten in
                // Fotos aus der Mediathek im Plus-Bereich (wie WhatsApp, 19.12.2026): vorbereiten, dann senden oder
                // bearbeiten (Stift). Bildunterschrift aus dem Bereich, sonst wird der Text im Feld Bildunterschrift.
                Task {
                    switch quelle {
                    case .kennungen(let k): await fotosAusMediathek(k)
                    case .auswahl(let i): await fotosUebernehmen(i)
                    }
                    guard !fotos.isEmpty else { return }
                    // angefangener Text bleibt erhalten und steht nach dem Senden wieder im Feld
                    if !unterschrift.isEmpty {
                        if !text.isEmpty { entwurfDanach = text }
                        text = unterschrift
                    }
                    if bearbeiten {
                        // erst nach dem Schließen des Bereichs öffnen (zwei Bereiche gleichzeitig zeigt iOS nicht)
                        try? await Task.sleep(for: .milliseconds(150))
                        fotoBearbeiten = true
                    } else {
                        senden(c)
                    }
                }
            }
        }
        .fullScreenCover(isPresented: $fotoBearbeiten) {
            ChatFotoBearbeiten(fotos: $fotos, unterschrift: Binding(get: { text }, set: { text = $0 }), hd: hd) { senden(c) }
        }
        .fullScreenCover(isPresented: $kameraOffen) {
            KameraAufnahme { b in
                kameraOffen = false
                guard let b, fotos.count < ChatSenden.albumMax, let d = b.jpegData(compressionQuality: 0.9) else { return }
                fotosLaden = true
                Task {
                    if let f = await EntwurfFoto.vorbereiten(d, hd: hd) { fotos.append(f) }
                    fotosLaden = false
                }
            }
            .ignoresSafeArea()
        }
        .fileImporter(isPresented: $dokumentWahl, allowedContentTypes: [.pdf]) { r in
            guard case .success(let url) = r else { return }
            dokumentSenden(url)
        }
        .confirmationDialog("Abstimmung", isPresented: $abstimmungWahl) {
            Button("Neue Abstimmung") { umfrageNeu = true }
            Button("Platzhalter abstimmen") { platzhalterWahl = true }
            Button("Abbrechen", role: .cancel) {}
        }
        .sheet(isPresented: $platzhalterWahl) {
            if let c {
                PlatzhalterAbstimmenBlatt(reise: c.reise, chat: c.id, ich: modell.ich) { poll in
                    guard let q = poll["q"] as? String else { return nil }
                    let partner = c.partner(ich: modell.ich)
                    let ok = await g.sendenRoh(["t": "", "poll": poll], letzteText: "Abstimmung: " + String(q.prefix(120)), ich: modell.ich,
                                               meinName: modell.personen.personen[modell.ich]?.name ?? "", partner: partner,
                                               partnerName: partner.isEmpty ? "" : modell.name(partner))
                    withAnimation(.smooth(duration: 0.3)) { position.scrollTo(edge: .bottom) }
                    return ok ? g.zuletztGesendet : nil
                }
            }
        }
        .sheet(isPresented: $umfrageNeu) { Group {
            UmfrageNeu(entwurf: modell.umfrageEntwuerfe[cid], merken: { modell.umfrageEntwuerfe[cid] = $0 }) { frage, antworten, mehrere in
                umfrageSenden(frage, antworten, mehrere)
            }
        }.blattGrund() }
        .navigationDestination(isPresented: $infoOffen) {
            ChatInfo(cid: cid, modell: modell, g: g, reisen: reisen, zurListe: zurListe) { id in
                infoOffen = false
                Task {
                    try? await Task.sleep(for: .milliseconds(450))
                    zeigeNachricht(id)
                }
            }
            // Chat-Info › Suchen: zurück in den Chat und dort suchen (wie WhatsApp, 20.12.2026)
            .environment(\.chatSucheStarten, {
                infoOffen = false
                Task { try? await Task.sleep(for: .milliseconds(450)); suche.starten() }
            })
        }
        // beim ersten Öffnen eines Chats einmal nach Mitteilungen fragen (PushErlaubnis, Ferdinand 16.12.2026)
        .task { await PushErlaubnis.shared.imChatFragen() }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                // nur solange jemand tippt (bis 9 s danach, damit „schreibt …“ wieder verschwindet) – sonst baute der
                // ganze Chat alle 2 s neu auf, auch beim Scrollen (Ferdinand 16.12.: „Übergänge nicht flüssig“)
                let jetzt = ChatLogik.jetztMs()
                if let c = modell.chat(cid), c.tippt.contains(where: { $0.key != modell.ich && $0.value > 0 && jetzt - $0.value < 9000 }) {
                    uhr = Date()
                }
            }
        }
        .blockierenFrage($blockZiel)
        .fullScreenCover(item: $galerie) { w in
            Group {
                if let e = w.einzel {
                    EinzelBild(datenURL: e)
                } else {
                    ChatGalerie(cid: cid, bilder: w.bilder, unterschrift: w.unterschrift, aktuell: w.start)
                }
            }
            .presentationBackground(.clear)
        }
        .fullScreenCover(item: $einmalAnsicht) { m in
            EinmalFotoAnsicht(nachricht: m, g: g, ich: modell.ich,
                              mitglieder: c?.mitglieder ?? cid.split(separator: "_").map(String.init),
                              absender: modell.name(m.von))
        }
        .fullScreenCover(item: $fotoAnsicht) { w in
            ChatFotoVollbild(cid: cid, eintraege: w.eintraege, modell: modell, g: g, reisen: reisen,
                             karteMoeglich: ortAufKarte != nil, aktion: fotoAktion, aktuell: w.start)
                .presentationBackground(.clear)
        }
        .navigationDestination(isPresented: $alleMedien) {
            // ChatGeteilt erst in der Seite selbst (AlleMedienZiel): SwiftUI wertet diesen Abschnitt bei jedem Neuaufbau des
            // Chats aus, auch wenn „Alle Medien“ zu ist – die Link-Suche über den ganzen Verlauf fror die App ein (20.12.2026)
            AlleMedienZiel(titel: c.map { modell.titel($0, reisen: reisen) } ?? "", g: g,
                           einstellung: c.map { modell.einstellung($0) } ?? ChatEinstellung(), modell: modell) { id in
                alleMedien = false
                Task {
                    try? await Task.sleep(for: .milliseconds(450))
                    zeigeNachricht(id)
                }
            }
        }
        .sheet(item: $pdf) { d in Group { ChatPDF(cid: cid, dokument: d) }.blattGrund() }
        // Nachrichteninfo als Seite von rechts (Entwurf A, Ferdinand 19.12.2026; vorher Bereich von unten)
        .fullScreenCover(item: $info) { m in
            SeiteVonRechts { zu in
                if let c {
                    NachrichtInfoSeite(nachricht: m, chat: c, modell: modell, gespraech: g, zurueck: zu)
                } else {
                    Color.clear.onAppear { zu() }
                }
            } fertig: {
                ohneAnimation { info = nil }
            }
            .presentationBackground(.clear)
        }
        .sheet(item: $ort) { o in OrtKarte(ort: o) }
    }

    private func ablauf<V: View>(_ v: V, c: Chat?) -> some View {
        folgen(v, c: c)
        .onAppear {
            haltenWeiche.ziel = { m, r in ohneAnimation { gehalten = GehalteneNachricht(nachricht: m, rahmen: r) } }
            tastaturFolger.flaeche = rollFlaeche
            tastaturFolger.cid = cid
            tastaturFolger.ansEnde = { withAnimation(.smooth(duration: 0.25)) { position.scrollTo(edge: .bottom) } }
            // zweites Erscheinen ohne Verlassen = abgebrochenes Zurückwischen: stand der Verlauf unten, unten lassen
            if erschienen {
                if letzteSichtbar {
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(50))
                        var t = Transaction()
                        t.disablesAnimations = true
                        withTransaction(t) { position.scrollTo(edge: .bottom) }
                    }
                }
            }
            erschienen = true
            if modell.offenerChat != cid { modell.offenerChat = cid }
            // offenes Gespräch für „Dort weiter nach kurzer Pause“ merken (LetzteLage, Web rp-last)
            let id = cid
            LetzteLage.merken { $0.chat = id }
            sicherheit.starten(uid: modell.ich)
            g.starten()
            g.geloeschtesHolen(c?.geloeschte ?? [:])
            neuGeprueft = false
            neuMarkieren(spaet: false)
            if infoBeimStart && !neuGesetzt && modell.chat(cid) != nil { infoOffen = true }
            // Entwurf je Chat zurückholen (chDrLoad)
            if let d = modell.entwuerfe[cid] {
                if text.isEmpty { text = d.t }
                if antwort == nil { entwurfAntwort = d.re }
                entwurfAntwortSetzen()
            }
            lesen()
            if let c, !c.gruppe, !sicherheit.istBlockiert(c.partner(ich: modell.ich)) { Online.shared.offenerChat(c.partner(ich: modell.ich)) }
        }
        .onChange(of: c?.geloeschte) { _, gel in g.geloeschtesHolen(gel ?? [:]) }
        .onDisappear {
            Online.shared.offenerChat(nil)
            entwurfAufgabe?.cancel()
            modell.entwurf(cid, text: text, antwort: antwort?.id ?? entwurfAntwort)
            if modell.offenerChat == cid { modell.offenerChat = nil }
            let id = cid
            LetzteLage.merken { if $0.chat == id { $0.chat = nil } }
            g.tippenStopp(ich: modell.ich)
            aufnahme.pausieren()   // Chat-Info, Profil: Aufnahme bleibt erhalten (vorher verworfen, 25.12.2026)
            g.stoppen()
            // Sprachnachricht läuft weiter; oben erscheint die Leiste (SprachLeiste in ChatHinweis.swift, Ferdinand 14.12.2026)
        }
        .onChange(of: c?.letzte?.at) { neuMarkieren(); lesen() }
        .onChange(of: modell.gelesenDa) { neuMarkieren(); lesen() }
        // Chat ist da (Kaltstart, neuer Chat): Verlauf laden, falls der erste Versuch scheiterte
        .onChange(of: modell.chat(cid) != nil, initial: true) { _, da in if da { warDabei = true; g.starten() } }
        .onChange(of: aufnahme.vonSelbstBeendet) {
            spracheSenden(chat)
            modell.hinweis = "Höchstens 2 Minuten – Sprachnachricht gesendet"
        }
        .onChange(of: phase) { if phase == .active { g.starten(); lesen() } else { g.tippenStopp(ich: modell.ich) } }
        .onChange(of: auswahl) { Task { await fotosUebernehmen(auswahl) } }
        .task(id: "\(c?.mitglieder.joined() ?? "")|\(modell.lesebestaetigungAn)") {
            g.lesestellen(mitglieder: c?.mitglieder ?? cid.split(separator: "_").map(String.init),
                          ich: modell.ich, an: modell.lesebestaetigungAn)
        }
    }

    /// Linie „Neue Nachrichten“ einmal je Öffnen setzen – erst wenn Chat und eigene Lesestelle geladen sind (Kaltstart über eine
    /// Mitteilung: vorher keine Linie bzw. ganz oben)
    private func neuMarkieren(spaet: Bool = true) {
        guard !neuGeprueft, modell.gelesenDa || !FirebaseStart.an, let c = modell.chat(cid) else { return }
        neuGeprueft = true
        guard modell.ungelesen(c) else { return }
        neuAb = modell.gelesenBis(c)
        // Verlauf stand schon: jetzt noch zur Linie, solange niemand selbst gerollt hat
        guard spaet, neuGesetzt, springeZu == nil, !selbstGerollt else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(60))
            position.scrollTo(id: "neu", anchor: .top)
        }
    }

    /// Ältere Seiten nachladen, bis die Nachricht im Verlauf steht (höchstens 10). false = nicht (mehr) da, dann mit Hinweis
    private func zielLaden(_ id: String) async -> Bool {
        let e = modell.chat(cid).map { modell.einstellung($0) } ?? ChatEinstellung()
        var n = 0, warten = 0
        while g.nachricht(id) == nil && n < 40 && !Task.isCancelled {
            // lädt schon (Ladekreis oben): darauf warten, nicht als Versuch zählen
            if g.laedtAeltere, warten < 100 {
                warten += 1
                try? await Task.sleep(for: .milliseconds(100))
                continue
            }
            guard g.aeltereMoeglich, let erste = g.nachrichten.first,
                  ChatLogik.aeltereSichtbar(aelteste: erste.at, geleert: e.geleert) else { break }
            await g.aeltereLaden(bisZu: id)
            n += 1
            try? await Task.sleep(for: .milliseconds(100))
        }
        if Task.isCancelled { return false }
        if let m = g.nachricht(id), !e.verborgen.contains(id), !(e.geleert > 0 && m.at <= e.geleert) { return true }
        modell.hinweis = "Die Nachricht ist nicht mehr im Verlauf"
        return false
    }

    /// Treffer der Suche: nachladen, bis die Nachricht da ist, dann mittig zeigen
    private func zuNachricht(_ mid: String) async {
        guard await zielLaden(mid) else { return }
        try? await Task.sleep(for: .milliseconds(150))
        zielZeile = mid
        withAnimation(.smooth(duration: 0.35)) { position.scrollTo(id: mid, anchor: .center) }
        leuchten(mid)
        // als `untenAufgabe`, damit der Finger am Verlauf das Nachsetzen abbricht
        untenAufgabe?.cancel()
        let t = Task { @MainActor in await einmitten(mid) }
        untenAufgabe = t
        await t.value
    }

    /// Nach `scrollTo` die Zeile wirklich in die Mitte des sichtbaren Bereichs holen. Aus dem Rollen heraus landet
    /// `scrollTo(id:anchor: .center)` unter iOS 26 weit daneben (LazyVStack schätzt die Höhen), die Zielzeile gibt es dann noch gar
    /// nicht; das zweite `scrollTo` holt sie nur an den unteren Rand (Video GitHub-Lauf 25.12.2026, FALLEN 3). Darum wiederholen:
    /// Zeile fehlt → noch einmal `scrollTo`; Zeile da → mit ihrer gemessenen Stelle über die UIScrollView, bis sie mittig steht
    /// (oder so weit, wie der Verlauf reicht). Höchstens fünf Schritte; der Finger bricht ab.
    private func einmitten(_ id: String) async {
        for _ in 0..<5 {
            try? await Task.sleep(for: .milliseconds(420))
            guard !Task.isCancelled, await verlaufRuht(), zielZeile == id else { return }
            guard let sv = rollFlaeche.scroll, let z = rollFlaeche.ziel, z.window != nil else {
                withAnimation(.smooth(duration: 0.2)) { position.scrollTo(id: id, anchor: .center) }
                continue
            }
            if sv.isTracking { return }
            let oben = sv.adjustedContentInset.top
            let sichtbar = sv.bounds.height - oben - sv.adjustedContentInset.bottom
            let mitte = z.convert(z.bounds, to: sv).midY - oben - sichtbar / 2
            let y = min(max(mitte, -oben), NachUntenGleiter.ende(sv))
            if abs(y - sv.contentOffset.y) <= 2 { return }
            sv.setContentOffset(CGPoint(x: sv.contentOffset.x, y: y), animated: true)
        }
    }

    /// Zeile kurz einfärben, damit man die angesprungene Nachricht findet (wie Web); der gewählte Suchtreffer hat schon seinen Rahmen
    private func leuchten(_ id: String) {
        leuchtAufgabe?.cancel()
        guard suche.aktuell != id else { leuchtet = nil; return }
        withAnimation(.easeOut(duration: 0.2)) { leuchtet = id }
        leuchtAufgabe = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1300))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.6)) { leuchtet = nil }
        }
    }

    /// Eingabeleiste unten (der Knopf „Nach unten“ hängt seit 19.12.2026 am Verlauf, siehe dort).
    /// In der Auswahl zum Löschen liegt die Glasleiste genau auf der Eingabe (gleiche Höhe, der Verlauf springt nicht)
    private func untenLeiste(_ c: Chat?, sichtbar: [ChatNachricht]) -> some View {
        let aus = loeschAuswahl
        return eingabe(c)
            .opacity(aus == nil ? 1 : 0)
            .allowsHitTesting(aus == nil)
            .accessibilityHidden(aus != nil)
            .overlay {
                if let aus {
                    AuswahlLeiste(art: auswahlArt, anzahl: gewaehlt(aus).count,
                                  loeschen: { loeschenFragen(aus) },
                                  weiterleiten: { weiterleitenAuswahl(aus) },
                                  teilen: { teilenAuswahl(aus) })
                        .transition(.opacity)
                }
            }
    }

    // MARK: Löschen mit Auswahl (ChatAuswahl.swift)

    /// Gewählte in Chat-Reihenfolge, nur was in dieser Art wählbar ist
    private func gewaehlt(_ ids: Set<String>) -> [ChatNachricht] {
        ChatLoeschen.inReihenfolge(g.nachrichten, ids, art: auswahlArt)
    }

    private func weiterleitenAuswahl(_ ids: Set<String>) {
        let ms = ChatLoeschen.inReihenfolge(g.nachrichten, ids, art: .weiterleiten)
        guard !ms.isEmpty else { return }
        weiterleitAuswahl = WeiterleitAuswahl(nachrichten: ms)
    }

    private func teilenAuswahl(_ ids: Set<String>) {
        let ms = ChatLoeschen.inReihenfolge(g.nachrichten, ids, art: .weiterleiten)
        guard !ms.isEmpty else { return }
        Task {
            let dinge = await modell.teilenInhalt(ms, aus: cid)
            if !dinge.isEmpty { teilenInhalt = TeilenInhalt(dinge: dinge) }
        }
    }

    private func loeschenFragen(_ ids: Set<String>) {
        let ms = g.nachrichten.filter { ids.contains($0.id) }
        guard !ms.isEmpty else { return }
        loeschWahl = LoeschWahl(ids: ms.map(\.id),
                                fuerAlle: ChatLoeschen.fuerAlleMoeglich(ms, ich: modell.ich, kannSchreiben: kannSchreiben(chat)))
    }

    private func loeschenAusfuehren(_ ids: [String], fuerAlle: Bool, chat c: Chat?) {
        if fuerAlle {
            g.fuerAlleLoeschen(g.nachrichten.filter { ids.contains($0.id) }, chat: c, ich: modell.ich)
        } else {
            modell.nachrichtenVerbergen(cid, ids)
        }
        if let a = antwort, ids.contains(a.id) { antwort = nil }
        auswahlEnde()
    }

    private func auswahlEnde() {
        withAnimation(.smooth(duration: 0.25)) { loeschAuswahl = nil }
    }

    private func auswahlUmschalten(_ id: String) {
        guard var a = loeschAuswahl else { return }
        if a.contains(id) { a.remove(id) } else { a.insert(id) }
        loeschAuswahl = a
    }

    /// Ans Ende wie in der Claude-App (Ferdinand 20.12.2026: „noch nicht flüssig genug“): EINE weiche Bewegung im Bildtakt
    /// über die UIScrollView hinter dem SwiftUI-Verlauf (`RollFinder`), siehe `NachUntenGleiter` und Kern `ChatNachUntenKurve`.
    /// Kein Sprung vorab, kein Neuansatz am Ende (vorher `setContentOffset(animated:)` mit bis zu drei Neuansätzen, FALLEN 3).
    /// SwiftUI-`scrollTo` taugt dafür nicht: wirkt nicht, solange der Verlauf rollt (Apple DTS, Forum 838588), und sprang im
    /// LazyVStack in einem Bild ans Ende. Fasst der Finger an, endet die Bewegung (isTracking bzw. onScrollPhaseChange).
    private func ganzNachUnten() {
        untenAufgabe?.cancel()
        guard let sv = rollFlaeche.scroll else { ganzNachUntenErsatz(); return }
        // nur isTracking (Finger liegt an): beim Ausrollen meldet UIKit isDragging weiter als wahr (am Mac gemessen, 9 von 9) –
        // mit isDragging blieb der Tipp aus dem Rollen wirkungslos
        if sv.isTracking { return }
        untenGleiter.los(sv)
    }

    /// Zu einer Nachricht springen (fixierte Nachricht oben), auch während der Verlauf noch ausrollt (Ferdinand 19.12.2026:
    /// „erst wenn der Chat nicht mehr scrollt“). SwiftUI bevorzugt die Fingerbewegung vor `scrollTo` und verwirft es still,
    /// solange der Verlauf rollt (Apple DTS im Entwicklerforum, Thread 838588: erst bei `.idle` ausführen). Darum wie
    /// „Nach unten“: Schwung über die UIScrollView anhalten (`stopScrollingAndZooming`, nur bei `isTracking` nicht – dann
    /// hält der Finger den Verlauf), auf `.idle` warten (höchstens 1 s), dann mittig zeigen.
    private func zeigeNachricht(_ id: String) {
        untenAufgabe?.cancel()
        untenGleiter.stopp()
        if let sv = rollFlaeche.scroll {
            if sv.isTracking { return }
            sv.stopScrollingAndZooming()
        }
        untenAufgabe = Task { @MainActor in
            // Ziel noch nicht im Verlauf (ältere Nachricht aus der Reserve/vom Server, z. B. Suche, fixierte Nachricht): erst nachladen
            guard await zielLaden(id) else { return }
            guard await verlaufRuht() else { return }
            zielZeile = id
            withAnimation(.smooth(duration: 0.35)) { position.scrollTo(id: id, anchor: .center) }
            leuchten(id)
            await einmitten(id)
        }
    }

    /// Wartet, bis der Verlauf steht (höchstens 1 s; meist sofort). false = abgebrochen oder der Finger hält den Verlauf
    private func verlaufRuht() async -> Bool {
        let start = ContinuousClock.now
        while rollPhase.wert != .idle && ContinuousClock.now - start < .seconds(1) {
            try? await Task.sleep(for: .milliseconds(16))
            if Task.isCancelled || rollFlaeche.scroll?.isTracking == true { return false }
        }
        return !Task.isCancelled
    }

    /// Ersatz, falls die UIScrollView nicht gefunden wurde: Bewegung Bild für Bild (Stand 19.12.2026 nachmittags,
    /// im Simulator weich, am Gerät weniger flüssig als die Systembewegung)
    private func ganzNachUntenErsatz() {
        untenAufgabe = Task { @MainActor in
            if rollPhase.wert == .tracking || rollPhase.wert == .interacting { return }
            var ohne = Transaction()
            ohne.disablesAnimations = true
            let start = ContinuousClock.now, dauer = 0.4, weg = untenRest.echt
            while true {
                let p = min(1, (ContinuousClock.now - start) / .seconds(1) / dauer)
                let offen = weg * pow(1 - p, 3)
                withTransaction(ohne) { position.scrollTo(y: untenRest.y + untenRest.oben + untenRest.echt - offen) }
                if p >= 1 { break }
                try? await Task.sleep(for: .milliseconds(8))
                if Task.isCancelled { return }
            }
            withTransaction(ohne) { position.scrollTo(edge: .bottom) }
        }
    }

    private func neueUnten(_ sichtbar: [ChatNachricht]) -> Int {
        sichtbar.filter { $0.von != modell.ich && $0.system == nil && $0.at > gesehenBis }.count
    }

    /// Abgebrochenes Zurückwischen (Finger zurück, im Chat geblieben) ließ den Verlauf über sein Ende hinaus stehen:
    /// die letzte Nachricht rutschte nach oben hinter den Kopf (Ferdinand 16.12.2026). Steht der Verlauf in Ruhe
    /// deutlich hinter dem Ende, ohne Bewegung zurück ans Ende.
    private func ueberEndeZurueck() {
        guard untenRest.wert < -60 else { return }
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) { position.scrollTo(edge: .bottom) }
    }

    private func sichtbarMerken(_ ids: [String]) {
        let s = Set(ids)
        // Verlauf ist nach Zeit sortiert: von hinten die erste sichtbare ist die neueste (statt alle Nachrichten je Scrollschritt zu filtern)
        let at = s.isEmpty ? 0 : (g.nachrichten.last { s.contains($0.id) }?.at ?? 0)
        if at > gesehenBis { gesehenBis = at }
        let l = g.nachrichten.last.map { s.contains($0.id) } ?? true
        if l != letzteSichtbar { letzteSichtbar = l }
        untenAbstand(untenRest.wert)
    }

    private func untenAbstand(_ rest: CGFloat) {
        untenRest.wert = rest
        if rest < -60 && rollPhase.wert == .idle { ueberEndeZurueck() }
        let an = !letzteSichtbar && (untenZeigen ? rest > 120 : rest > 320)
        if an != untenZeigen { withAnimation(.spring(duration: 0.3)) { untenZeigen = an } }
    }

    /// Tastendruck (aus der Eingabezeile, nicht über body): „schreibt …“ melden, Entwurf nach kurzer Pause sichern
    private func textGeaendert(_ c: Chat?) {
        if kannSchreiben(c) { g.tippen(text, ich: modell.ich) }
        // Entwurf erst nach kurzer Tipp-Pause sichern (vorher: UserDefaults + Liste neu bei jedem Buchstaben), und nur auf dem
        // Gerät: die Übersicht hinter dem Chat bekommt ihn erst beim Verlassen (sonst baute sie sich mitten im Tippen neu auf)
        entwurfAufgabe?.cancel()
        let t = text, re = antwort?.id ?? entwurfAntwort
        entwurfAufgabe = Task {
            try? await Task.sleep(for: .milliseconds(600))
            if !Task.isCancelled { modell.entwurfSichern(cid, text: t, antwort: re) }
        }
    }

    /// Entwurf speichern, Sprung beim Öffnen (eigene Kette, sonst prüft der Compiler zu lange)
    private func folgen<V: View>(_ v: V, c: Chat?) -> some View {
        v
        .onChange(of: antwort?.id) {
            entwurfAntwort = nil
            modell.entwurf(cid, text: text, antwort: antwort?.id)
        }
        .onChange(of: g.nachrichten.count) { entwurfAntwortSetzen() }
        // „Tippt …“-Blase erscheint: stand man unten, bleibt sie im Bild (wie Web chTypUpd atEnd)
        .onChange(of: tipptGerade.isEmpty) { _, leer in
            if !leer && letzteSichtbar { withAnimation(.smooth(duration: 0.3)) { position.scrollTo(edge: .bottom) } }
        }
        .onChange(of: g.laedt) {
            // beim Öffnen zur ersten ungelesenen Nachricht springen (Trennlinie direkt unter dem Kopf)
            guard !g.laedt, !neuGesetzt else { return }
            neuGesetzt = true
            if let mid = springeZu {
                Task { await zuNachricht(mid) }
                return
            }
            if neuAb != nil { position.scrollTo(id: "neu", anchor: .top) }
        }
    }

    /// rcSlotTake: Alternative über den Schreibweg des Planers wählen (vorhandene Wahl wird getauscht),
    /// danach Systemzeile „„X“ für „Platzhalter“ übernommen“ und eigene Abstimmung beenden
    private func platzhalterUebernehmen(_ m: ChatNachricht, ort: String, name: String) async {
        guard let u = m.umfrage, FirebaseStart.an else { return }
        let r = ReiseModell()
        r.starten(id: u.reise, uid: modell.ich, beobachter: false)
        defer { r.stoppen() }
        var n = 0
        while (r.laedt || r.reise == nil) && r.fehler == nil && n < 100 {
            try? await Task.sleep(for: .milliseconds(100))
            n += 1
        }
        guard let reise = r.reise, let slot = reise.orte[u.platzhalterId] else {
            g.setzeText("Nicht übernommen – Platzhalter oder Ort gibt es nicht mehr")
            return
        }
        if let f = await r.aendern(.platzhalterWaehlen(platzhalter: u.platzhalterId, ort: ort, neueId: ReiseBearbeiten.neueId("v"))) {
            g.setzeText("Nicht übernommen: \(f)")
            return
        }
        await PlatzhalterStimmen.uebernommen(chat: cid, nachricht: m.id, ich: modell.ich, vonMir: m.von == modell.ich,
                                             platzhalter: slot.name, auswahl: name)
        g.setzeText(nil)
    }

    /// Antwort-Bezug des Entwurfs setzen, sobald die Nachricht im geladenen Verlauf steht
    private func entwurfAntwortSetzen() {
        guard let id = entwurfAntwort, antwort == nil, kannSchreiben(chat) else { return }
        if let m = g.nachrichten.first(where: { $0.id == id }) {
            entwurfAntwort = nil
            antwort = m
        }
    }

    private func rohSenden(_ m: [String: Any], letzte: String, ort: String) {
        guard let c = chat else { return }
        let partner = c.partner(ich: modell.ich)
        Task {
            _ = await g.sendenRoh(m, letzteText: "", ort: ort, ich: modell.ich, meinName: modell.personen.personen[modell.ich]?.name ?? "",
                                  partner: partner, partnerName: partner.isEmpty ? "" : modell.name(partner), merken: true)
        }
        withAnimation(.smooth(duration: 0.3)) { position.scrollTo(edge: .bottom) }
    }

    private func dokumentSenden(_ url: URL) {
        guard let c = chat else { return }
        let zugriff = url.startAccessingSecurityScopedResource()
        defer { if zugriff { url.stopAccessingSecurityScopedResource() } }
        guard let daten = try? Data(contentsOf: url) else { g.setzeText("PDF konnte nicht gelesen werden"); return }
        guard FirebaseStart.an, !Beispielschutz.an else { if Beispielschutz.an { g.setzeText(Beispielschutz.text) }; return }
        let name = url.lastPathComponent
        if let f = ChatTeilen.dokumentFehler(name: name, typ: "application/pdf", groesse: daten.count) { g.setzeText(f); return }
        // Kopie auf dem Gerät: die Blase steht sofort da und lässt sich auch nach einem Neustart erneut senden
        guard let datei = NichtGesendetOrt.ablegen(daten, endung: "pdf") else { g.setzeText("PDF konnte nicht gelesen werden"); return }
        pdfSenden(.init(datei: datei, name: name), c: c)
    }

    private func pdfSenden(_ pdf: NichtGesendet.Pdf, c: Chat) {
        guard FirebaseStart.an, !Beispielschutz.an else { return }
        let id = g.msgs.document().documentID
        withAnimation(.smooth(duration: 0.25)) { g.unterwegs(.init(id: id, text: "", antwortAuf: nil, at: ChatLogik.jetztMs(), pdf: pdf, laeuft: true)) }
        let partner = c.partner(ich: modell.ich)
        Task {
            let daten = (try? Data(contentsOf: NichtGesendetOrt.datei(pdf.datei))) ?? Data()
            let ok = await g.dokumentSenden(kennung: id, daten: daten, name: pdf.name, ich: modell.ich, meinName: modell.personen.personen[modell.ich]?.name ?? "",
                                            partner: partner, partnerName: partner.isEmpty ? "" : modell.name(partner))
            if ok {
                g.gesendet(id)
                NichtGesendetOrt.entfernen(pdf.datei)
            } else {
                g.nichtGesendet(id)
                g.setzeText(nil)
            }
        }
        withAnimation(.smooth(duration: 0.3)) { position.scrollTo(edge: .bottom) }
    }

    private func umfrageSenden(_ frage: String, _ antworten: [String], _ mehrere: Bool) -> Bool {
        guard let c = chat, let m = ChatTeilen.umfrageNachricht(von: modell.ich, frage: frage, antworten: antworten, mehrere: mehrere, at: ChatLogik.jetztMs()) else { return false }
        if Wortfilter.anstoessig(([frage] + antworten).joined(separator: " ")) { g.setzeText(Wortfilter.hinweis); return false }
        let partner = c.partner(ich: modell.ich)
        Task {
            _ = await g.sendenRoh(m, letzteText: ChatTeilen.umfrageLetzte(frage.trimmingCharacters(in: .whitespacesAndNewlines)), ich: modell.ich,
                                  meinName: modell.personen.personen[modell.ich]?.name ?? "", partner: partner,
                                  partnerName: partner.isEmpty ? "" : modell.name(partner), merken: true)
        }
        withAnimation(.smooth(duration: 0.3)) { position.scrollTo(edge: .bottom) }
        return true
    }

    private func sperrText(_ c: Chat?) -> String {
        guard let c else { return warDabei ? "Du bist nicht mehr in dieser Gruppe" : "Chat wird geladen …" }
        if c.gruppe { return "Du bist nicht mehr in dieser Gruppe" }
        if !c.gruppe, sicherheit.istBlockiert(c.partner(ich: modell.ich)) { return "Du hast diese Person blockiert" }
        return "Dieses Konto wurde gelöscht"
    }

    private func lesen() {
        // erst mit geladener Lesestelle, sonst fehlt danach die Linie „Neue Nachrichten“
        guard phase == .active, modell.gelesenDa || !FirebaseStart.an else { return }
        modell.alsGelesen(cid)
    }

    private var leer: some View {
        // Wortlaut wie Web (ch-empty): Hinweis auf Schreiben oder Ort teilen
        ContentUnavailableView("Noch keine Nachrichten", systemImage: "bubble.left",
                               description: Text("Schreib etwas oder teile einen Ort über Plus."))
            .padding(.top, 80)
    }

    /// Schreiben nur in einem bestehenden Chat, nicht mit gelöschten Konten (`chGone`)
    private func kannSchreiben(_ c: Chat?) -> Bool {
        guard let c else { return false }
        if !c.gruppe, modell.personen.personen[c.partner(ich: modell.ich)]?.geloescht == true { return false }
        if !c.gruppe, sicherheit.istBlockiert(c.partner(ich: modell.ich)) { return false }
        return c.mitglieder.contains(modell.ich)
    }

    @ViewBuilder
    private func eingabe(_ c: Chat?) -> some View {
        if !kannSchreiben(c) {
            Label(sperrText(c), systemImage: "bubble.left")
                .font(.footnote)
                .foregroundStyle(Farbe.leise)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .glassEffect(.regular, in: .capsule)
                .padding(.bottom, 6)
        } else {
            VStack(spacing: 6) {
                if let f = g.fehler, modell.chat(cid) != nil {
                    Button { g.starten() } label: { Text(f + " Erneut laden").font(.caption).foregroundStyle(Farbe.loeschen) }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("chat-erneut-laden")
                }
                if let f = g.sendeFehler {
                    Text(f).font(.caption).foregroundStyle(Farbe.loeschen)
                }
                if let a = antwort {
                    // Antwort-Leiste wie WhatsApp: Strich, Name, Text, rechts Vorschaubild bei Fotos, ×
                    HStack(spacing: 8) {
                        ZitatKasten(titel: a.von == modell.ich ? "Du" : modell.name(a.von), text: ChatSenden.zitatText(a),
                                    eigen: false, vorschau: a.album.first?.vorschau)
                        Button { antwort = nil } label: {
                            Image(systemName: "xmark").font(.footnote.weight(.semibold)).foregroundStyle(Farbe.leise)
                                .frame(width: 28, height: 28)
                        }
                        .accessibilityLabel("Antworten abbrechen")
                    }
                    .padding(6)
                    .glassEffect(.regular, in: .rect(cornerRadius: 16))
                }
                if let f = aufnahme.fehler {
                    Text(f).font(.caption).foregroundStyle(Farbe.leise)
                }
                if !fotos.isEmpty || fotosLaden {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            // HD wie WhatsApp: Standard verkleinert (1600 px), HD 2048 px
                            Button { hdUmschalten() } label: {
                                Text("HD").font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(hd ? Farbe.aufAkzent : Farbe.text)
                                    .frame(width: 44, height: 64)
                                    .akzentWahl(hd, sonst: Farbe.feld, in: .rect(cornerRadius: 12))
                            }
                            .buttonStyle(FlaechenStil())
                            .disabled(fotosLaden)
                            .accessibilityLabel(hd ? "HD an" : "HD aus")
                            // Einmalansicht wie WhatsApp (25.12.2026): nur bei genau einem Foto
                            if fotos.count == 1 {
                                EinmalSchalter(an: $einmal, groesse: 30)
                                    .frame(width: 44, height: 64)
                                    .background(Farbe.feld, in: .rect(cornerRadius: 12))
                            }
                            // Ort mitsenden (nur wenn ein gewähltes Foto einen Aufnahmeort hat): Nadel, blau = an
                            if fotos.contains(where: \.hatOrt) {
                                Button { ortMitsenden.toggle() } label: {
                                    VStack(spacing: 2) {
                                        Image(systemName: ortMitsenden ? "mappin.circle.fill" : "mappin.slash")
                                            .font(.system(size: 17))
                                        Text("Ort").font(.system(size: 11, weight: .semibold))
                                    }
                                    .foregroundStyle(ortMitsenden ? Farbe.aufAkzent : Farbe.text)
                                    .frame(width: 44, height: 64)
                                    .akzentWahl(ortMitsenden, sonst: Farbe.feld, in: .rect(cornerRadius: 12))
                                }
                                .buttonStyle(FlaechenStil())
                                .sensoryFeedback(.selection, trigger: ortMitsenden)
                                .accessibilityLabel(ortMitsenden ? "Ort wird mitgesendet" : "Ort wird nicht mitgesendet")
                                .accessibilityHint("Aufnahmeort des Fotos mitschicken, damit es auf der Karte gezeigt werden kann")
                                .accessibilityIdentifier("chat-ort-mitsenden")
                            }
                            ForEach(fotos) { f in
                                Image(uiImage: f.anzeige).resizable().scaledToFill()
                                    .frame(width: 64, height: 64)
                                    .clipShape(.rect(cornerRadius: 12))
                                    .overlay(alignment: .topTrailing) {
                                        Button { fotos.removeAll { $0.id == f.id } } label: {
                                            Image(systemName: "xmark.circle.fill").symbolRenderingMode(.palette)
                                                .foregroundStyle(.white, .black.opacity(0.55))
                                        }
                                        .padding(3)
                                        .accessibilityLabel("Foto entfernen")
                                    }
                            }
                            if fotosLaden { ProgressView().frame(width: 64, height: 64) }
                        }
                        .padding(.horizontal, 4)
                    }
                    .scrollGrundAus()
                    .frame(height: 64)
                }
                if aufnahme.laeuft {
                    aufnahmeLeiste(c)
                } else {
                EingabeZeile(eingabe: eingabeText, fokus: $fokus, hatFotos: !fotos.isEmpty, einmal: einmal && fotos.count == 1, sendet: fotosLaden,
                             plus: { fokus = false; plusOffen = true },
                             aufnehmen: { Task { await aufnahme.starten() } },
                             senden: { senden(c) },
                             geaendert: { textGeaendert(c) })
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 6)
        }
    }

    /// HD an/aus: gewählte Fotos aus der Ausgangsdatei neu verkleinern
    private func hdUmschalten() {
        hd.toggle()
        let alt = fotos
        guard alt.contains(where: { $0.original != nil }) else { return }
        fotosLaden = true
        Task {
            var neu: [EntwurfFoto] = []
            for f in alt {
                var n: EntwurfFoto?
                if let d = f.original { n = await EntwurfFoto.vorbereiten(d, hd: hd) }
                // währenddessen entfernte Fotos nicht zurückholen
                if fotos.contains(where: { $0.id == f.id }) { neu.append(n ?? f) }
            }
            fotos = neu
            fotosLaden = false
        }
    }

    private func senden(_ c: Chat?) {
        // Fotos werden noch vorbereitet (HD umgeschaltet): sonst gingen sie danach ein zweites Mal in den Entwurf
        guard let c, !fotosLaden else { return }
        let t = text
        // „/kbdiag“ schaltet das Tastatur-Protokoll an/aus (wie Web-App), wird NIE verschickt (Koordinator 25.12.2026)
        if t.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "/kbdiag" {
            TastaturProtokoll.umschalten()
            text = ""
            return
        }
        if Wortfilter.anstoessig(t) { g.setzeText(Wortfilter.hinweis); return }
        // Antworten nimmt eine Anfrage an (Web chSend → anRqAccept quiet)
        modell.anfrageAnnehmen(c)
        let a = antwort
        // Ort nur mit Schalter „Ort“ (sonst ohne la/lo, das JPEG selbst hat nie Metadaten)
        let fs = ortMitsenden ? fotos : fotos.map(\.ohneOrt)
        // Einmal-Foto: ohne Ort, ohne Bildunterschrift (der Text bleibt im Feld stehen), eigener Weg ohne Postausgang
        if einmal && fs.count == 1, let f = fs.first?.ohneOrt {
            let a = antwort
            antwort = nil
            fotos = []
            hd = false
            einmal = false
            ortMitsenden = Self.ortStandard
            let partner = c.partner(ich: modell.ich)
            let mein = modell.personen.personen[modell.ich]?.name ?? ""
            let pn = partner.isEmpty ? "" : modell.name(partner)
            Task {
                let ok = await g.einmalSenden(f, antwortAuf: a, ich: modell.ich, meinName: mein, partner: partner, partnerName: pn)
                if !ok && fotos.isEmpty {
                    // nicht gesendet: Foto wieder in den Entwurf (sonst wäre es verloren), Schalter „1“ bleibt an
                    fotos = [f]
                    einmal = true
                    if antwort == nil { antwort = a }
                    return
                }
                withAnimation(.smooth(duration: 0.3)) { position.scrollTo(edge: .bottom) }
            }
            return
        }
        text = entwurfDanach ?? ""
        entwurfDanach = nil
        antwort = nil
        fotos = []
        hd = false
        ortMitsenden = Self.ortStandard
        let partner = c.partner(ich: modell.ich)
        let mein = modell.personen.personen[modell.ich]?.name ?? ""
        let pn = partner.isEmpty ? "" : modell.name(partner)
        withAnimation(.smooth(duration: 0.3)) { position.scrollTo(edge: .bottom) }
        if !fs.isEmpty {
            // Fotos: Blase sofort im Verlauf, Hochladen läuft im Hintergrund weiter (WhatsApp, Ferdinand 17.12.2026)
            g.fotosAbschicken(fs, text: t, antwortAuf: a, ich: modell.ich, meinName: mein, partner: partner, partnerName: pn)
            Task {
                try? await Task.sleep(for: .milliseconds(60))
                withAnimation(.smooth(duration: 0.3)) { position.scrollTo(edge: .bottom) }
            }
            return
        }
        Task {
            // wie die Web-App: scheitert es, bleibt die Blase blass mit „!“ stehen (`merken`), Antippen sendet erneut
            if await !g.senden(text: t, antwortAuf: a, ich: modell.ich, meinName: mein, partner: partner, partnerName: pn, merken: true) { g.setzeText(nil) }
        }
    }

    /// Nicht gesendete Nachricht erneut senden (chRetry)
    private func erneutSenden(_ f: GespraechModell.Fehlgeschlagen, c: Chat?) {
        guard let c, !f.laeuft else { return }
        if let ton = f.ton { g.gesendet(f.id); tonSenden(ton, antwortAuf: f.antwortAuf, c: c); return }
        if let pdf = f.pdf { g.gesendet(f.id); pdfSenden(pdf, c: c); return }
        let partner = c.partner(ich: modell.ich)
        let mein = modell.personen.personen[modell.ich]?.name ?? ""
        let pn = partner.isEmpty ? "" : modell.name(partner)
        Task {
            let ok: Bool
            if let roh = f.roh {
                guard var m = (try? JSONSerialization.jsonObject(with: roh.felder)) as? [String: Any] else { return }
                m["at"] = nil   // Zeit des neuen Versuchs
                ok = await g.sendenRoh(m, letzteText: roh.letzte, ort: roh.ort, ich: modell.ich, meinName: mein, partner: partner, partnerName: pn,
                                       merken: true, kennung: f.id)
            } else {
                ok = await g.senden(text: f.text, antwortAuf: f.antwortAuf, ich: modell.ich, meinName: mein, partner: partner, partnerName: pn,
                                    merken: true, kennung: f.id)
            }
            if !ok { g.setzeText(nil) }
        }
    }

    private func fehlZeile(_ f: GespraechModell.Fehlgeschlagen, c: Chat?) -> some View {
        HStack(alignment: .bottom, spacing: 6) {
            Spacer(minLength: 60)
            VStack(alignment: .trailing, spacing: 3) {
                Group {
                    if let ton = f.ton {
                        Label("Sprachnachricht · " + ChatSenden.dauerText(ton.dauer), systemImage: "mic.fill")
                    } else if let pdf = f.pdf {
                        Label(pdf.name, systemImage: "doc.text").lineLimit(2)
                    } else if let roh = f.roh {
                        Text(roh.letzte.isEmpty ? roh.ort : roh.letzte)
                    } else {
                        Text(f.text)
                    }
                }
                    .font(.system(size: 16))
                    .foregroundStyle(Farbe.text)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                    .background(Farbe.akzent.opacity(0.45), in: .rect(cornerRadius: 18))
                Text(f.laeuft ? "Wird gesendet …" : "Nicht gesendet").font(.caption2).foregroundStyle(f.laeuft ? Farbe.leise : Farbe.loeschen)
            }
            if f.laeuft {
                ProgressView().controlSize(.small).padding(.bottom, 20)
            } else { Menu {
                Button("Erneut senden", systemImage: "arrow.clockwise") { erneutSenden(f, c: c) }
                Button("Löschen", systemImage: "trash", role: .destructive) {
                    g.fehlgeschlagen.removeAll { $0.id == f.id }
                    if let ton = f.ton { try? FileManager.default.removeItem(at: ton.datei) }
                    if let pdf = f.pdf { NichtGesendetOrt.entfernen(pdf.datei) }
                }
            } label: {
                Image(systemName: "exclamationmark.circle.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(Farbe.loeschen)
            } primaryAction: {
                erneutSenden(f, c: c)
            }
            .accessibilityLabel("Nicht gesendet – antippen sendet erneut")
            .padding(.bottom, 20)
            }
        }
        .padding(.top, 4)
    }

    /// Fotos beim Hochladen: dieselbe Blase wie die fertige Nachricht (eigene Bilder aus dem Speicher), darüber
    /// abgedunkelt der Ladekreis mit × zum Abbrechen; scheitert es, Pfeil zum erneut Senden und „Nicht gesendet“ (WhatsApp)
    private func ausstehendZeile(_ a: GespraechModell.Ausstehend) -> some View {
        VStack(alignment: .trailing, spacing: 3) {
            InhaltsBlase(
                eigen: true,
                zitatTitel: a.antwortAuf.map { $0.von == modell.ich ? "Du" : modell.name($0.von) },
                zitatText: a.antwortAuf.map { ChatSenden.zitatText($0) } ?? "",
                zitatVorschau: a.antwortAuf?.album.first?.vorschau,
                album: a.album, text: a.text, zeit: ChatLogik.uhrzeit(ChatLogik.jetztMs()),
                ueberAlbum: AnyView(LadeKreis(fortschritt: a.fortschritt, fehler: a.fehler) {
                    if a.fehler { g.starte(a.id) } else { g.verwerfen(a.id) }
                }))
            if a.fehler {
                Menu {
                    Button("Erneut senden", systemImage: "arrow.clockwise") { g.starte(a.id) }
                    Button("Löschen", systemImage: "trash", role: .destructive) { g.verwerfen(a.id) }
                } label: {
                    Label("Nicht gesendet", systemImage: "exclamationmark.circle.fill")
                        .font(.caption2)
                        .foregroundStyle(Farbe.loeschen)
                }
            }
        }
        .frame(maxWidth: 300, alignment: .trailing)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.top, 4)
        .id("warte-" + a.id)
    }

    /// Fotos aus dem Mediathek-Raster vorbereiten; Aufnahmeort aus der Datei, sonst aus der Mediathek
    private func fotosAusMediathek(_ kennungen: [String]) async {
        guard !kennungen.isEmpty else { return }
        fotosLaden = true
        for k in kennungen {
            if fotos.count >= ChatSenden.albumMax { break }
            guard let d = await MediathekDaten.daten(k), var f = await EntwurfFoto.vorbereiten(d, hd: hd) else { continue }
            if !f.hatOrt {
                let (la, lo, _) = MediathekZugriff.ortUndZeit(k)
                if let l = ChatFotoAnsicht.lage(la, lo) { f.ortBreite = l.0; f.ortLaenge = l.1 }
            }
            fotos.append(f)
        }
        fotosLaden = false
    }

    /// Ausgewählte Fotos vorbereiten (JPEG ≤ 1600 px + Vorschau)
    private func fotosUebernehmen(_ items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        fotosLaden = true
        for i in items {
            if fotos.count >= ChatSenden.albumMax { break }
            if let d = try? await i.loadTransferable(type: Data.self), let f = await EntwurfFoto.vorbereiten(d, hd: hd) { fotos.append(f) }
        }
        fotosLaden = false
        auswahl = []
    }

    /// Aufnahme läuft: roter Punkt (angehalten: Mikrofon = weiter aufnehmen), Zeit, Pegel; Verwerfen links, Senden rechts (wie „festgestellt“ in der Web-App)
    private func aufnahmeLeiste(_ c: Chat?) -> some View {
        HStack(spacing: 10) {
            Button {
                _ = aufnahme.beenden(behalten: false)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 17))
                    .foregroundStyle(Farbe.loeschen)
                    .frame(width: 42, height: 42)
                    .glassEffect(.regular.interactive(), in: .circle)
            }
            .buttonStyle(FlaechenStil())
            .accessibilityLabel("Sprachnachricht verwerfen")
            HStack(spacing: 8) {
                if aufnahme.pausiert {
                    Button { Task { await aufnahme.weiter() } } label: {
                        Image(systemName: "mic.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(Farbe.loeschen)
                            .frame(width: 34, height: 42)
                    }
                    .buttonStyle(FlaechenStil())
                    .accessibilityLabel("Weiter aufnehmen")
                    .padding(.leading, -10)
                } else {
                    Circle().fill(Farbe.loeschen).frame(width: 9, height: 9)
                }
                Text(ChatSenden.dauerText(aufnahme.dauer)).font(.subheadline.monospacedDigit())
                HStack(spacing: 2) {
                    ForEach(Array(aufnahme.pegel.suffix(28).enumerated()), id: \.offset) { _, p in
                        Capsule().fill(Farbe.akzent.opacity(0.8)).frame(width: 2.5, height: 4 + CGFloat(min(1, p * 3)) * 20)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .trailing)
                .frame(height: 26)
            }
            .padding(.horizontal, 14)
            .frame(height: 42)
            .glassEffect(.regular, in: .capsule)
            Button {
                spracheSenden(c)
            } label: {
                Image(systemName: "paperplane.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Farbe.aufAkzent)
                    .frame(width: 42, height: 42)
                    .akzentFlaeche(.circle)
            }
            .buttonStyle(FlaechenStil())
            .accessibilityLabel("Sprachnachricht senden")
        }
    }

    private func spracheSenden(_ c: Chat?) {
        guard let c, let r = aufnahme.beenden(behalten: true) else { return }
        let a = antwort
        antwort = nil
        // aus dem Zwischenordner (iOS leert ihn) in die Ablage: übersteht einen Neustart
        tonSenden(.init(datei: NichtGesendetOrt.uebernehmen(r.datei), dauer: r.dauer, welle: r.welle), antwortAuf: a, c: c)
    }

    /// Sprachnachricht hochladen: steht sofort als Blase da, Schreiben bleibt frei; scheitert es, bleibt sie mit „!“ zum erneuten Senden
    private func tonSenden(_ ton: GespraechModell.Fehlgeschlagen.Ton, antwortAuf a: ChatNachricht?, c: Chat) {
        guard FirebaseStart.an else { return }
        let id = g.msgs.document().documentID
        withAnimation(.smooth(duration: 0.25)) {
            g.fehlgeschlagen.append(.init(id: id, text: "", antwortAuf: a, at: ChatLogik.jetztMs(), ton: ton, laeuft: true))
        }
        let partner = c.partner(ich: modell.ich)
        let mein = modell.personen.personen[modell.ich]?.name ?? ""
        let pn = partner.isEmpty ? "" : modell.name(partner)
        withAnimation(.smooth(duration: 0.3)) { position.scrollTo(edge: .bottom) }
        Task {
            let ok = await g.spracheSenden(kennung: id, datei: ton.datei, dauer: ton.dauer, welle: ton.welle, antwortAuf: a, ich: modell.ich,
                                           meinName: mein, partner: partner, partnerName: pn)
            if ok {
                g.gesendet(id)
            } else {
                g.nichtGesendet(id)
            }
        }
    }

    /// wer gerade schreibt (ohne mich), neu berechnet mit der Uhr `uhr` (Blase im Verlauf und Zeile im Kopf)
    private var tipptGerade: [String] {
        guard let c = modell.chat(cid) else { return [] }
        return ChatLogik.tippen(c, ich: modell.ich, jetzt: ChatLogik.jetztMs(uhr))
    }

    @ViewBuilder
    private func kopf(_ c: Chat?) -> some View {
        if let c {
            HStack(spacing: 8) {
                ChatBild(chat: c, ich: modell.ich, personen: modell.personen, groesse: 36)
                VStack(alignment: .leading, spacing: 0) {
                    Text(modell.titel(c, reisen: reisen))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Farbe.text)
                        .lineLimit(1)
                    Group {
                        let tippen = ChatLogik.tippen(c, ich: modell.ich, jetzt: ChatLogik.jetztMs(uhr))
                        if !tippen.isEmpty {
                            Text(c.gruppe ? "\(tippen.map(modell.name).joined(separator: ", ")) schreibt …" : "schreibt …")
                                .font(.caption2)
                                .foregroundStyle(Farbe.akzent)
                                .lineLimit(1)
                        } else if c.gruppe {
                            Text((c.istReisechat ? "Reisechat · " : "") + "\(c.mitglieder.count) Mitglieder")
                                .font(.caption2)
                                .foregroundStyle(Farbe.leise)
                        } else if modell.personen.personen[c.partner(ich: modell.ich)]?.geloescht != true,
                                  !Online.shared.text(c.partner(ich: modell.ich)).isEmpty {
                            let t = Online.shared.text(c.partner(ich: modell.ich))
                            Text(t)
                                .font(.caption2)
                                .foregroundStyle(t == "online" ? Farbe.akzent : Farbe.leise)
                                .lineLimit(1)
                        }
                    }
                }
            }
        }
    }

    private func ohneAnimation(_ tun: () -> Void) {
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t, tun)
    }

    private func haltenEbene(_ h: GehalteneNachricht, chat c: Chat?) -> some View {
        let m = h.nachricht
        let eigen = m.von == modell.ich
        let fix = c?.fixiert?.id == m.id
        let haken = c.map { ChatLogik.haken(m, chat: $0, ich: modell.ich, gelesenVon: g.gelesenVon,
                                            lesebestaetigungAn: modell.lesebestaetigungAn, beitritte: g.beitritte) } ?? .keiner
        return HaltenEbene(
            gehalten: h, eigen: eigen, eigeneReaktion: m.reaktionen[modell.ich],
            punkte: HaltenPunkt.fuer(m, eigen: eigen, kannSchreiben: kannSchreiben(c), fixiert: fix) { a in handeln(a, m) },
            mitReaktionen: !m.geloescht,
            reagieren: { e in handeln(.reagieren(e), m) },
            schliessen: { ohneAnimation { gehalten = nil } }
        ) {
            NachrichtZeile(nachricht: m, eigen: eigen, ende: false, absender: false, cid: cid,
                           kannSchreiben: false, haken: haken, modell: modell, aktion: { _ in }, fixiert: fix, einzeln: true)
        }
    }

    @ViewBuilder
    private func zeile(_ z: ChatLogik.Zeile, chat c: Chat?, letzteEigene: String?) -> some View {
        switch z {
        case .tag(_, let titel):
            Text(titel)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Farbe.leise)
                .padding(.top, 12)
                .padding(.bottom, 4)
        case .zeit(_, let titel):
            Text(titel)
                .font(.caption.weight(.medium))
                .foregroundStyle(Farbe.leise)
                .padding(.top, 10)
                .padding(.bottom, 2)
        case .neu:
            HStack(spacing: 12) {
                Rectangle().fill(Farbe.leise.opacity(0.5)).frame(height: 1)
                Text("Neue Nachrichten").font(.footnote.weight(.medium)).foregroundStyle(Farbe.leise).fixedSize()
                Rectangle().fill(Farbe.leise.opacity(0.5)).frame(height: 1)
            }
            .padding(.horizontal, 8)
            .padding(.top, 14)
            .padding(.bottom, 4)
        case .system(_, let text):
            Text(text)
                .font(.caption.weight(.medium))
                .foregroundStyle(Farbe.leise)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 320)
                .padding(.vertical, 8)
        case .nachricht(let m, let eigen, let ende, let absender, let anfang):
            nachrichtZeile(m, eigen: eigen, ende: ende, absender: absender, anfang: anfang, chat: c, letzteEigene: letzteEigene)
        }
    }

    /// Nachricht, in der Auswahl mit Kreis links; Antippen wählt nur aus (Fotos, Karten, Halten und Wischen ruhen).
    /// Immer derselbe Aufbau (HStack), damit die Zeile beim Wechsel nicht neu entsteht – nur der Kreis kommt hinzu
    private func nachrichtZeile(_ m: ChatNachricht, eigen: Bool, ende: Bool, absender: Bool, anfang: Bool, chat c: Chat?, letzteEigene: String?) -> some View {
        let waehlen = loeschAuswahl != nil && ChatLoeschen.waehlbar(m, art: auswahlArt)
        let an = loeschAuswahl?.contains(m.id) ?? false
        return HStack(spacing: 10) {
            if waehlen {
                AuswahlKreis(an: an)
                    .transition(.move(edge: .leading).combined(with: .opacity))
            }
            nachrichtInhalt(m, eigen: eigen, ende: ende, absender: absender, anfang: anfang, chat: c, letzteEigene: letzteEigene)
                .allowsHitTesting(!waehlen)
        }
        .background {
            if leuchtet == m.id {
                RoundedRectangle(cornerRadius: 14).fill(Farbe.akzent.opacity(0.16)).padding(.horizontal, -8).padding(.vertical, -3)
                    .transition(.opacity)
            }
        }
        .background { if zielZeile == m.id { ZielMarke(ablage: rollFlaeche) } }
        .contentShape(.rect)
        .gesture(TapGesture().onEnded { auswahlUmschalten(m.id) }, including: waehlen ? .all : .subviews)
        .accessibilityAddTraits(waehlen ? (an ? [.isButton, .isSelected] : .isButton) : [])
        .accessibilityHint(waehlen ? (auswahlArt == .weiterleiten ? "Zum Weiterleiten auswählen" : "Auswählen") : "")
    }

    @ViewBuilder
    private func nachrichtInhalt(_ m: ChatNachricht, eigen: Bool, ende: Bool, absender: Bool, anfang: Bool, chat c: Chat?, letzteEigene: String?) -> some View {
            NachrichtZeile(
                nachricht: m, eigen: eigen, ende: ende, absender: absender, cid: cid,
                kannSchreiben: kannSchreiben(c),
                haken: g.wartend.contains(m.id) ? .wartet
                    : c.map { ChatLogik.haken(m, chat: $0, ich: modell.ich, gelesenVon: g.gelesenVon,
                                              lesebestaetigungAn: modell.lesebestaetigungAn, beitritte: g.beitritte) } ?? .keiner,
                modell: modell,
                aktion: { a in handeln(a, m) },
                fixiert: c?.fixiert?.id == m.id,
                status: m.id == letzteEigene,
                anfang: anfang,
                zitatVorschau: m.antwortAuf.flatMap { g.nachricht($0.id)?.album.first?.vorschau },
                zitatWeg: m.antwortAuf.map { c?.geloeschte[$0.id] != nil || g.nachricht($0.id)?.geloescht == true } ?? false,
                gesucht: suche.aktuell == m.id
            )
            .equatable()
            // Antworten = jede Nachricht nach rechts ziehen (Apple)
            .modifier(AntwortWischen(eigen: false, aktiv: kannSchreiben(c) && m.system == nil) { handeln(.antworten, m) })
            // eigene Nachricht nach links ziehen öffnet die Nachrichteninfo – in Gruppen und im Zweier-Chat (Ferdinand 25.12.2026)
            .modifier(InfoWischen(aktiv: eigen && m.system == nil && loeschAuswahl == nil) { handeln(.info, m) })
            .opacity(gehalten?.id == m.id ? 0 : 1)
    }

    /// Was die Fotoansicht dem Chat überlässt; sie ist dann schon zu (kurz warten, bis das Vollbild weg ist)
    private func fotoAktion(_ a: ChatFotoAktion) {
        // Geschlossen (‹ / nach unten): sofort, noch während das Vollbild ausblendet, zur Nachricht des zuletzt gezeigten Fotos –
        // nur wenn man zu einer anderen Nachricht geblättert hat, sonst bleibt der Verlauf stehen (wie WhatsApp, Ferdinand 19.12.2026)
        if case .geschlossen(let id) = a {
            let start = fotoAnsicht.flatMap { w in w.eintraege.first { $0.id == w.start }?.nachricht.id }
            if id != start { position.scrollTo(id: id, anchor: .center) }
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            switch a {
            case .antworten(let m):
                antwort = m
                fokus = true
            case .zurNachricht(let id):
                zeigeNachricht(id)
            case .alleMedien:
                alleMedien = true
            case .karte(let t):
                ortAufKarte?(t)
            case .geschlossen:
                break
            }
        }
    }

    private func handeln(_ a: NachrichtAktion, _ m: ChatNachricht) {
        switch a {
        case .album(let start):
            // Halten öffnet die Halten-Ebene mitten in der Berührung; das Loslassen löste danach noch den Foto-Knopf aus,
            // und die Galerie ging nach dem Schließen des Menüs auf (Ferdinand 17.12.2026, FALLEN 9)
            guard gehalten == nil, Date().timeIntervalSince(haltenEnde) > 0.6 else { return }
            // Fotoansicht wie WhatsApp über alle Fotos des Chats (Ferdinand 18.12.2026)
            let e = modell.chat(cid).map { modell.einstellung($0) } ?? ChatEinstellung()
            let liste = ChatFotoAnsicht.eintraege(g.nachrichten, einstellung: e)
            if let k = ChatFotoAnsicht.kennung(nachricht: m.id, bild: start, in: liste) {
                fotoAnsicht = FotoAnsichtWahl(eintraege: liste, start: k)
            } else {
                // wartende/eben gesendete Blase (noch nicht im Verlauf): nur ihre Fotos
                let eigen = m.album.indices.map { ChatFotoEintrag(nachricht: m, index: $0) }
                fotoAnsicht = FotoAnsichtWahl(eintraege: eigen, start: eigen.first { $0.bild.id == start }?.id ?? eigen.first?.id ?? "")
            }
        case .bild:
            if let s = m.bild {
                galerie = GalerieWahl(bilder: [], start: "", unterschrift: "", einzel: s)
            }
        case .dokument(let d): pdf = d
        case .info: ohneAnimation { info = m }   // die Seite fährt selbst von rechts herein
        case .ort(let o): ort = o
        case .antworten:
            antwort = m
            fokus = true
        case .reagieren(let e):
            g.reagieren(m, emoji: e, ich: modell.ich)
        case .abstimmen(let k):
            g.abstimmen(m, schluessel: k, ich: modell.ich)
        case .umfrageBeenden:
            g.umfrageBeenden(m)   // Rückfrage kam schon am Knopf der Karte (UmfrageKarte)
        case .verbergen:
            // Löschen (19.12.2026): Auswahl mit dieser Nachricht, Kreise gleiten herein (0,25 s, BEWEGUNG 9.19)
            fokus = false
            antwort = nil
            auswahlArt = .loeschen
            withAnimation(.smooth(duration: 0.25)) { loeschAuswahl = [m.id] }
        case .fotoWeiterleiten:
            weiterleitAuswahl = WeiterleitAuswahl(nachrichten: [m])
        case .weiterleiten:
            // Weiterleiten wie WhatsApp (Ferdinand 20.12.2026, IMG_3579): dieselbe Auswahl, die gehaltene Nachricht ist gewählt;
            // Fotos werden beim Weiterleiten in den Ziel-Chat kopiert (fotosWeiterleiten)
            if ChatLoeschen.weiterleitbar(m) {
                fokus = false
                antwort = nil
                auswahlArt = .weiterleiten
                withAnimation(.smooth(duration: 0.25)) { loeschAuswahl = [m.id] }
            } else {
                g.setzeText((m.umfrage != nil ? "Abstimmungen" : m.sprache != nil ? "Sprachnachrichten" : "Diese Nachricht")
                            + " weiterleiten ist noch nicht verfügbar")
            }
        case .fixieren:
            modell.fixieren(m, in: cid)
        case .platzhalterUebernehmen(let ort, let name):
            Task { await platzhalterUebernehmen(m, ort: ort, name: name) }
        case .melden:
            meldung = .nachricht(chat: cid, id: m.id, von: m.von, name: modell.name(m.von), text: m.kurztext)
        case .zitat(let id):
            zeigeNachricht(id)   // lädt ältere nach, wenn die zitierte Nachricht noch nicht im Verlauf steht
        case .einmal:
            guard gehalten == nil, Date().timeIntervalSince(haltenEnde) > 0.6, let e = m.einmal else { return }
            if m.von == modell.ich { modell.hinweis = "Dein Foto zur Einmalansicht kannst du selbst nicht öffnen"; return }
            if e.geoeffnet(von: modell.ich) { modell.hinweis = "Dieses Foto wurde schon geöffnet"; return }
            fokus = false
            einmalAnsicht = m
        }
    }
}

/// Inhalt in seiner natürlichen Breite, höchstens `max` (dann kürzt der Text). `.fixedSize().frame(maxWidth:)` kürzt nicht,
/// und ohne feste Breite drückt die Kopfleiste den Namen auf null (Vergleich 13.12.)
struct HoechstBreite: Layout {
    let max: CGFloat
    init(_ max: CGFloat) { self.max = max }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let s = subviews.first else { return .zero }
        let ideal = s.sizeThatFits(.unspecified)
        return ideal.width <= max ? ideal : s.sizeThatFits(ProposedViewSize(width: max, height: nil))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

struct FotoAnsichtWahl: Identifiable {
    let eintraege: [ChatFotoEintrag]
    let start: String
    var id: String { start }
}

nonisolated struct GalerieWahl: Identifiable {
    let bilder: [AlbumBild]
    let start: String
    let unterschrift: String
    var einzel: String?
    var id: String { start + (einzel.map { String($0.count) } ?? "") }
}

/// Ladekreis auf einem Foto beim Hochladen (WhatsApp): Ring füllt sich, × bricht ab; nach Fehler Pfeil = erneut senden
struct LadeKreis: View {
    let fortschritt: Double
    let fehler: Bool
    let tippen: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.28)
            Button(action: tippen) {
                ZStack {
                    Circle().fill(.black.opacity(0.45)).frame(width: 54, height: 54)
                    if fehler {
                        Image(systemName: "arrow.clockwise").font(.system(size: 20, weight: .semibold))
                    } else {
                        Circle().stroke(.white.opacity(0.3), lineWidth: 3).frame(width: 44, height: 44)
                        Circle()
                            .trim(from: 0, to: max(0.04, fortschritt))
                            .stroke(.white, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .frame(width: 44, height: 44)
                            .animation(.linear(duration: 0.2), value: fortschritt)
                        Image(systemName: "xmark").font(.system(size: 15, weight: .semibold))
                    }
                }
                .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(fehler ? "Foto erneut senden" : "Hochladen abbrechen")
            .accessibilityValue(fehler ? "Nicht gesendet" : "\(Int(fortschritt * 100)) Prozent")
        }
        .transition(.opacity)
    }
}

nonisolated enum NachrichtAktion {
    case album(String)
    case bild
    case dokument(ChatDokument)
    case info
    case ort(GeteilterOrt)
    case zitat(String)
    case antworten
    case reagieren(String)
    case verbergen
    case melden
    case abstimmen(String)
    case umfrageBeenden
    case weiterleiten
    /// Kreis neben dem Foto: direkt „Weiterleiten an“ (WhatsApp), ohne Auswahl
    case fotoWeiterleiten
    case fixieren
    /// Platzhalter-Abstimmung: Alternative (Ort-ID, Name) in den Tagesplan übernehmen
    case platzhalterUebernehmen(String, String)
    /// Foto zur Einmalansicht öffnen (ChatEinmal.swift)
    case einmal
}

// Xcode-Vorschau mit Beispieldaten ohne Firebase (ChatVorschau.swift)
#Preview("Chat") { ChatBeispiel.ansicht("chat-verlauf") }
#Preview("Gruppe") { ChatBeispiel.ansicht("chat-gruppe") }
#Preview("Abstimmung neu") { ChatBeispiel.ansicht("chat-abstimmung-neu") }
#Preview("Reise teilen") { ChatBeispiel.ansicht("chat-reise-teilen") }

/// Feste Schließung fürs Halten einer Blase (Umgebungswert bleibt gleich, Ziel wird beim Erscheinen gesetzt)
final class HaltenWeiche {
    var ziel: ((ChatNachricht, CGRect) -> Void)?
    lazy var tun: (ChatNachricht, CGRect) -> Void = { [weak self] m, r in self?.ziel?(m, r) }
}

/// Eingabetext des Chats (Referenz statt @State-String, damit nur `EingabeZeile` davon abhängt)
@Observable final class EingabeText {
    var wert = ""
    /// angefangenes „@…“ an der Schreibstelle (nur `ErwaehnungsListe` liest das)
    var offen: ChatErwaehnung.Offen?
}

/// Plus, Textfeld und Mikrofon/Senden. Eigene Ansicht mit eigener Abhängigkeit vom Text: Tippen (auch Emojis)
/// zeichnet nur diese Zeile neu, nicht den Verlauf (Fehlerprotokoll 16.12.2026 „Emojis kommen verzögert an“).
struct EingabeZeile: View {
    @Bindable var eingabe: EingabeText
    var fokus: FocusState<Bool>.Binding
    let hatFotos: Bool
    /// Einmal-Foto im Entwurf: keine Bildunterschrift
    var einmal = false
    let sendet: Bool
    let plus: () -> Void
    let aufnehmen: () -> Void
    let senden: () -> Void
    let geaendert: () -> Void

    var body: some View {
        let leer = ChatSenden.bereinigt(eingabe.wert).isEmpty && !hatFotos
        HStack(alignment: .bottom, spacing: 8) {
            Button(action: plus) {
                Image(systemName: "plus")
                    .font(.system(size: 19, weight: .regular))
                    .foregroundStyle(Farbe.text)
                    .frame(width: 42, height: 42)
                    .glassEffect(.regular.interactive(), in: .circle)
            }
            .buttonStyle(FlaechenStil())
            .disabled(sendet)
            .accessibilityLabel("Anhängen")
            TextField(einmal ? "Einmalansicht – ohne Bildunterschrift" : hatFotos ? "Bildunterschrift" : "Nachricht",
                      text: $eingabe.wert, axis: .vertical)
                .accessibilityIdentifier("chat-eingabe")
                .disabled(einmal)
                .lineLimit(1...6)
                .focused(fokus)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 22))
            if leer {
                Button(action: aufnehmen) {
                    Image(systemName: "mic")
                        .font(.system(size: 18, weight: .regular))
                        .foregroundStyle(Farbe.text)
                        .frame(width: 42, height: 42)
                        .glassEffect(.regular.interactive(), in: .circle)
                }
                .buttonStyle(FlaechenStil())
                .accessibilityLabel("Sprachnachricht aufnehmen")
            } else {
                Button(action: senden) {
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Farbe.aufAkzent)
                        .frame(width: 42, height: 42)
                        .akzentFlaeche(.circle)
                }
                .buttonStyle(FlaechenStil())
                .accessibilityLabel("Senden")
                .disabled(sendet)
                .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .animation(.spring(duration: 0.3, bounce: 0.25), value: leer)
        .onChange(of: eingabe.wert) { alt, neu in
            let o = ChatErwaehnung.offen(vorher: alt, jetzt: neu)
            if o != eingabe.offen { eingabe.offen = o }
            geaendert()
        }
    }
}

/// Schlüssel für den Zeilen-Speicher des Verlaufs
struct ZeilenSchluessel: Equatable {
    let stand: Int
    let einstellung: ChatEinstellung
    let neuAb: Int64?
    let blockiert: Set<String>
    let namen: String
    let ich: String
}

/// merkt sich die zuletzt gebauten Zeilen; kein @Observable – Lesen löst keine Neuberechnung aus
final class ZeilenSpeicher {
    private var schluessel: ZeilenSchluessel?
    private var wert: [ChatLogik.Zeile] = []

    func zeilen(_ k: ZeilenSchluessel, bauen: () -> [ChatLogik.Zeile]) -> [ChatLogik.Zeile] {
        if k == schluessel { return wert }
        wert = bauen()
        schluessel = k
        return wert
    }
}

/// Merker für den Abstand nach unten (ändert sich je Scrollschritt, soll die Ansicht nicht neu zeichnen)
/// Merker für die UIScrollView hinter dem SwiftUI-Verlauf
final class RollFlaeche {
    weak var scroll: UIScrollView?
    /// Marke in der angesprungenen Zeile (`ZielMarke`)
    weak var ziel: UIView?
}

/// Unsichtbare Marke hinter der angesprungenen Zeile: ihre wirkliche Stelle im Verlauf, ohne jede Zeile dauernd zu messen
struct ZielMarke: UIViewRepresentable {
    let ablage: RollFlaeche

    func makeUIView(context: Context) -> UIView {
        let v = UIView()
        v.isUserInteractionEnabled = false
        v.isAccessibilityElement = false
        ablage.ziel = v
        return v
    }

    func updateUIView(_ v: UIView, context: Context) { ablage.ziel = v }
}

/// Findet die UIScrollView, in der dieser (unsichtbare) Helfer liegt: SwiftUI-`ScrollView` ist auf dem iPhone eine UIScrollView,
/// bietet aber keinen Zugriff darauf. Der Helfer liegt im Inhalt des Verlaufs und geht die Elternansichten hoch
/// (dieselbe Annahme wie `LeisteGroesse` in Haupt/Leiste.swift). Fängt keine Tipps ab.
struct RollFinder: UIViewRepresentable {
    let ablage: RollFlaeche

    func makeUIView(context: Context) -> Sucher {
        let v = Sucher()
        v.ablage = ablage
        v.isUserInteractionEnabled = false
        v.isAccessibilityElement = false
        return v
    }

    func updateUIView(_ v: Sucher, context: Context) {
        v.ablage = ablage
        v.suchen()
    }

    final class Sucher: UIView {
        weak var ablage: RollFlaeche?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            suchen()
        }

        func suchen() {
            guard ablage?.scroll == nil else { return }
            var s = superview
            while let x = s {
                if let sv = x as? UIScrollView { ablage?.scroll = sv; return }
                s = x.superview
            }
        }
    }
}

final class UntenRest { var wert: CGFloat = 0; var y: CGFloat = 0; var echt: CGFloat = 0; var oben: CGFloat = 0 }
/// Merker für die Scroll-Phase (ohne Neuzeichnen)
final class RollPhase { var wert: ScrollPhase = .idle }
