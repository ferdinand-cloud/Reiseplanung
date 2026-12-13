import SwiftUI
import YovamoKern

/// Ein Chat (Einzel, Gruppe, Reisechat) wie die Web-App: Vollbild ohne Leiste, Kopf mit Bild und Name,
/// fixierte Nachricht oben, Verlauf unten verankert, „Neue Nachrichten“ beim Öffnen, ältere beim Hochscrollen.
/// Senden: Text, Antworten (Zitat), Reaktionen, „Tippt …“ (Freigabe Ferdinand 13.12.2026). Fotos/Sprache folgen über Storage.
/// Tastatur: Die Eingabe sitzt in `safeAreaBar` und fährt mit der iOS-Tastatur (gleiche Kurve und Dauer, BEWEGUNG.md Block 5 Nr. 2/3).
struct GespraechAnsicht: View {
    let cid: String
    let modell: ChatModell
    let reisen: [ReiseKopf]

    @State private var g: GespraechModell
    @State private var neuAb: Int64?
    @State private var neuGesetzt = false
    @State private var position = ScrollPosition(idType: String.self)
    @State private var galerie: GalerieWahl?
    @State private var pdf: ChatDokument?
    @State private var info: ChatNachricht?
    @State private var ort: GeteilterOrt?
    @State private var text = ""
    @State private var antwort: ChatNachricht?
    @FocusState private var fokus: Bool
    @Environment(\.scenePhase) private var phase

    init(cid: String, modell: ChatModell, reisen: [ReiseKopf]) {
        self.cid = cid
        self.modell = modell
        self.reisen = reisen
        _g = State(initialValue: GespraechModell(cid: cid))
    }

    private var chat: Chat? { modell.chat(cid) }

    var body: some View {
        let c = chat
        let e = c.map { modell.einstellung($0) } ?? ChatEinstellung()
        let zeilen = ChatLogik.zeilen(g.nachrichten, ich: modell.ich, gruppe: c?.gruppe ?? ChatKennung.istGruppe(cid),
                                      einstellung: e, neuAb: neuAb, name: modell.name)
        ScrollView {
            LazyVStack(spacing: 3) {
                if g.aeltereMoeglich && !g.nachrichten.isEmpty {
                    ProgressView()
                        .padding(12)
                        .task { await g.aeltereLaden() }
                }
                if !g.laedt && zeilen.isEmpty {
                    leer
                }
                ForEach(zeilen) { z in
                    zeile(z, chat: c)
                        .id(z.id)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .scrollTargetLayout()
        }
        .defaultScrollAnchor(.bottom)
        .scrollPosition($position)
        .overlay {
            if g.laedt && g.nachrichten.isEmpty { ProgressView() }
        }
        .safeAreaBar(edge: .top) {
            if let p = c?.fixiert, !e.verborgen.contains(p.id) {
                Button {
                    withAnimation(.smooth(duration: 0.35)) { position.scrollTo(id: p.id, anchor: .center) }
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
                .buttonStyle(.plain)
                .glassEffect(.regular, in: .capsule)
                .padding(.horizontal, 12)
            }
        }
        .safeAreaBar(edge: .bottom) { eingabe(c) }
        .scrollDismissesKeyboard(.interactively)
        .toolbar(.hidden, for: .tabBar)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) { kopf(c) }
        }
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
        .sheet(item: $pdf) { d in ChatPDF(cid: cid, dokument: d) }
        .sheet(item: $info) { m in
            if let c { NachrichtInfo(nachricht: m, chat: c, modell: modell, gelesenVon: g.gelesenVon) }
        }
        .sheet(item: $ort) { o in OrtKarte(ort: o) }
        .onAppear {
            g.starten()
            if let c, modell.ungelesen(c) { neuAb = modell.gelesenBis(c) }
            lesen()
        }
        .onDisappear {
            g.tippenStopp(ich: modell.ich)
            g.stoppen()
            SprachSpieler.shared.stopp()
        }
        .onChange(of: c?.letzte?.at) { lesen() }
        .onChange(of: phase) { if phase == .active { lesen() } else { g.tippenStopp(ich: modell.ich) } }
        .onChange(of: text) { if kannSchreiben(c) { g.tippen(text, ich: modell.ich) } }
        .onChange(of: g.laedt) {
            // beim Öffnen zur ersten ungelesenen Nachricht springen (Trennlinie direkt unter dem Kopf)
            guard !g.laedt, !neuGesetzt else { return }
            neuGesetzt = true
            if neuAb != nil { position.scrollTo(id: "neu", anchor: .top) }
        }
        .task(id: "\(c?.mitglieder.joined() ?? "")|\(modell.lesebestaetigungAn)") {
            g.lesestellen(mitglieder: c?.mitglieder ?? cid.split(separator: "_").map(String.init),
                          ich: modell.ich, an: modell.lesebestaetigungAn)
        }
    }

    private func lesen() {
        guard phase == .active else { return }
        modell.alsGelesen(cid)
    }

    private var leer: some View {
        ContentUnavailableView("Noch keine Nachrichten", systemImage: "bubble.left")
            .padding(.top, 80)
    }

    /// Schreiben nur in einem bestehenden Chat, nicht mit gelöschten Konten (`chGone`)
    private func kannSchreiben(_ c: Chat?) -> Bool {
        guard let c else { return false }
        if !c.gruppe, modell.personen.personen[c.partner(ich: modell.ich)]?.geloescht == true { return false }
        return c.mitglieder.contains(modell.ich)
    }

    @ViewBuilder
    private func eingabe(_ c: Chat?) -> some View {
        if !kannSchreiben(c) {
            Label(c == nil ? "Chat wird geladen …" : "Dieses Konto wurde gelöscht", systemImage: "bubble.left")
                .font(.footnote)
                .foregroundStyle(Farbe.leise)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .glassEffect(.regular, in: .capsule)
                .padding(.bottom, 6)
        } else {
            VStack(spacing: 6) {
                if let f = g.sendeFehler {
                    Text(f).font(.caption).foregroundStyle(Farbe.loeschen)
                }
                if let a = antwort {
                    HStack(spacing: 10) {
                        Image(systemName: "arrowshape.turn.up.left").foregroundStyle(Farbe.akzent)
                        VStack(alignment: .leading, spacing: 1) {
                            Text("Antwort an " + (a.von == modell.ich ? "dich selbst" : modell.name(a.von)))
                                .font(.caption.weight(.semibold)).foregroundStyle(Farbe.text)
                            Text(ChatSenden.zitatText(a)).font(.caption).foregroundStyle(Farbe.leise).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        Button { antwort = nil } label: {
                            Image(systemName: "xmark").font(.footnote.weight(.semibold)).foregroundStyle(Farbe.leise)
                        }
                        .accessibilityLabel("Antworten abbrechen")
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .glassEffect(.regular, in: .rect(cornerRadius: 18))
                }
                HStack(alignment: .bottom, spacing: 8) {
                    TextField("Nachricht", text: $text, axis: .vertical)
                        .lineLimit(1...6)
                        .focused($fokus)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 22))
                    if !ChatSenden.bereinigt(text).isEmpty {
                        Button { senden(c) } label: {
                            Image(systemName: "paperplane.fill")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 42, height: 42)
                                .background(Farbe.akzent, in: .circle)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Senden")
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                    }
                }
                .animation(.spring(duration: 0.3, bounce: 0.25), value: ChatSenden.bereinigt(text).isEmpty)
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 6)
        }
    }

    private func senden(_ c: Chat?) {
        guard let c else { return }
        let t = text
        let a = antwort
        text = ""
        antwort = nil
        let partner = c.partner(ich: modell.ich)
        withAnimation(.smooth(duration: 0.3)) { position.scrollTo(edge: .bottom) }
        Task {
            let ok = await g.senden(text: t, antwortAuf: a, ich: modell.ich, meinName: modell.personen.personen[modell.ich]?.name ?? "",
                                    partner: partner, partnerName: partner.isEmpty ? "" : modell.name(partner))
            if !ok && text.isEmpty { text = t; antwort = a }
        }
    }

    @ViewBuilder
    private func kopf(_ c: Chat?) -> some View {
        if let c {
            HStack(spacing: 8) {
                ChatBild(chat: c, ich: modell.ich, personen: modell.personen, groesse: 32)
                VStack(alignment: .leading, spacing: 0) {
                    Text(modell.titel(c, reisen: reisen))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Farbe.text)
                        .lineLimit(1)
                    TimelineView(.periodic(from: .now, by: 2)) { t in
                        let tippen = ChatLogik.tippen(c, ich: modell.ich, jetzt: ChatLogik.jetztMs(t.date))
                        if !tippen.isEmpty {
                            Text(c.gruppe ? "\(tippen.map(modell.name).joined(separator: ", ")) schreibt …" : "schreibt …")
                                .font(.caption2)
                                .foregroundStyle(Farbe.akzent)
                                .lineLimit(1)
                        } else if c.gruppe {
                            Text((c.istReisechat ? "Reisechat · " : "") + "\(c.mitglieder.count) Mitglieder")
                                .font(.caption2)
                                .foregroundStyle(Farbe.leise)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func zeile(_ z: ChatLogik.Zeile, chat c: Chat?) -> some View {
        switch z {
        case .tag(_, let titel):
            Text(titel)
                .font(.caption.weight(.semibold))
                .foregroundStyle(Farbe.leise)
                .padding(.top, 12)
                .padding(.bottom, 4)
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
        case .nachricht(let m, let eigen, let ende, let absender):
            NachrichtZeile(
                nachricht: m, eigen: eigen, ende: ende, absender: absender, cid: cid,
                kannSchreiben: kannSchreiben(c),
                haken: c.map { ChatLogik.haken(m, chat: $0, ich: modell.ich, gelesenVon: g.gelesenVon,
                                                lesebestaetigungAn: modell.lesebestaetigungAn) } ?? .keiner,
                modell: modell,
                aktion: { a in handeln(a, m) }
            )
        }
    }

    private func handeln(_ a: NachrichtAktion, _ m: ChatNachricht) {
        switch a {
        case .album(let start):
            let wer = m.von == modell.ich ? "Von dir" : "Von \(modell.name(m.von))"
            galerie = GalerieWahl(bilder: m.album, start: start, unterschrift: wer)
        case .bild:
            if let s = m.bild {
                galerie = GalerieWahl(bilder: [], start: "", unterschrift: "", einzel: s)
            }
        case .dokument(let d): pdf = d
        case .info: info = m
        case .ort(let o): ort = o
        case .antworten:
            antwort = m
            fokus = true
        case .reagieren(let e):
            g.reagieren(m, emoji: e, ich: modell.ich)
        case .zitat(let id):
            withAnimation(.smooth(duration: 0.35)) { position.scrollTo(id: id, anchor: .center) }
        }
    }
}

struct GalerieWahl: Identifiable {
    let bilder: [AlbumBild]
    let start: String
    let unterschrift: String
    var einzel: String?
    var id: String { start + (einzel.map { String($0.count) } ?? "") }
}

enum NachrichtAktion {
    case album(String)
    case bild
    case dokument(ChatDokument)
    case info
    case ort(GeteilterOrt)
    case zitat(String)
    case antworten
    case reagieren(String)
}
