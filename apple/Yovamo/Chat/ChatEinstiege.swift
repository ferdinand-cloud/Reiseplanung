import SwiftUI
import FirebaseFirestore
import YovamoKern

// Einstiege in den Chat für andere Bereiche (Planer, Karte, Profil). Gehört dem Chat-Thread.

/// Knopf „Reisechat“ für die Reiseseite: legt den Reisechat bei Bedarf an (alle Mitreisenden) und öffnet ihn als Vollbild.
struct ReisechatKnopf: View {
    let reise: ReiseKopf
    let uid: String
    @State private var offen: String?
    @State private var fehler: String?
    @State private var laedt = false
    private var modell: ChatModell { .shared }

    var body: some View {
        Button {
            oeffnen()
        } label: {
            Label(laedt ? "Reisechat wird geöffnet …" : "Reisechat", systemImage: "bubble.left.and.bubble.right")
        }
        .disabled(laedt)
        .reisechatSeite($offen)
        .alert(fehler ?? "", isPresented: Binding(get: { fehler != nil }, set: { if !$0 { fehler = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    private func oeffnen() {
        modell.starten(uid: uid)
        laedt = true
        Task {
            defer { laedt = false }
            do { offen = try await modell.reisechat(reise) }
            catch { fehler = (error as NSError).domain == "Reisechat" ? error.localizedDescription : ChatModell.fehlerText(error, "Reisechat") }
        }
    }
}

nonisolated struct ChatZielId: Identifiable { let id: String }

/// Ein Chat als Seite von rechts über der aktuellen Stelle (Reise-Menü, Reiseseite, Karte …) wie der Chat aus dem
/// Hinweis-Banner: ‹ oben links und Wischen vom linken Rand führen genau dorthin zurück. Kein × (Regel: Seiten mit
/// Zurück haben kein ×; vorher standen × und Tavi-Knopf oben rechts nebeneinander und überlappten, Ferdinand 16.12.2026).
/// Einbau: `.reisechatSeite($cid)` mit `cid: String?`.
struct ReisechatVollbild: View {
    let cid: String
    /// nil: als eigenes fullScreenCover gezeigt → schließt per dismiss (ältere Aufrufer ohne `.reisechatSeite`)
    var fertig: (() -> Void)? = nil
    @Environment(\.reiseAufKarte) private var aufKarte
    @Environment(\.dismiss) private var schliessen

    var body: some View {
        SeiteVonRechts { zu in
            NavigationStack {
                GespraechAnsicht(cid: cid, modell: .shared, reisen: []) { zu() }
                    .profilZiele(uid: ChatModell.shared.ich)
                    // Reisechat-Info › „Karte“: erst diese Seite schließen, dann die Karte an der Reise zeigen
                    .environment(\.reiseAufKarte, aufKarte.map { weiter in { @MainActor @Sendable id, tag in zu(); weiter(id, tag) } })
                    .navigationBarBackButtonHidden()
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button { zu() } label: { Image(systemName: "chevron.left") }
                                .accessibilityLabel("Zurück")
                        }
                    }
            }
        } fertig: { if let fertig { fertig() } else { schliessen() } }
    }
}

/// Zeigt den Chat `cid` als Seite von rechts (ohne die Bewegung von unten des Vollbilds)
struct ReisechatSeite: ViewModifier {
    @Binding var cid: String?
    @State private var gezeigt: ChatZielId?

    func body(content: Content) -> some View {
        content
            .onChange(of: cid, initial: true) { _, neu in
                guard neu != gezeigt?.id else { return }
                ohneBewegung { gezeigt = neu.map(ChatZielId.init) }
            }
            .fullScreenCover(item: $gezeigt) { z in
                ReisechatVollbild(cid: z.id) { ohneBewegung { gezeigt = nil; cid = nil } }
                    .presentationBackground(.clear)
            }
    }

    private func ohneBewegung(_ tun: () -> Void) {
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t, tun)
    }
}

extension View {
    func reisechatSeite(_ cid: Binding<String?>) -> some View { modifier(ReisechatSeite(cid: cid)) }
    /// Variante für Stellen, die `ChatZielId?` halten
    func reisechatSeite(_ z: Binding<ChatZielId?>) -> some View {
        modifier(ReisechatSeite(cid: Binding(get: { z.wrappedValue?.id }, set: { z.wrappedValue = $0.map(ChatZielId.init) })))
    }
}

/// „An Chat senden“: Liste der Chats; Tipp sendet die vorbereitete Nachricht (z. B. Ort aus `ChatTeilen.ort(…)`).
/// „Im Chat schicken“ für ein Reisefoto (Foto-Ansicht, phsend → chPhSendTo): baut die Foto-Nachricht und zeigt dann
/// die Chat-Auswahl von AnChatSenden. Einbau: `.sheet(isPresented: $x) { FotoAnChatSenden(uid: ich, reise: r, foto: f) }`
struct FotoAnChatSenden: View {
    let uid: String
    let reise: String
    let foto: String
    @State private var nachricht: (nachricht: [String: Any], vorschau: String)?
    @State private var fehlt = false
    @Environment(\.dismiss) private var schliessen

    var body: some View {
        Group {
            if let n = nachricht {
                AnChatSenden(uid: uid, nachricht: n.nachricht, vorschau: n.vorschau)
            } else {
                NavigationStack {
                    Group {
                        if fehlt {
                            ContentUnavailableView("Foto nicht gefunden", systemImage: "photo",
                                                   description: Text("Private Fotos und Orte lassen sich nicht im Chat schicken."))
                        } else {
                            ProgressView()
                        }
                    }
                    .navigationTitle("An Chat senden")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }.tint(Farbe.text) } }
                }
            }
        }
        .task(id: foto) {
            if let n = await ChatFotoNachricht.bauen(reise: reise, foto: foto) { nachricht = n } else { fehlt = true }
        }
    }
}

struct AnChatSenden: View {
    let uid: String
    /// Nachricht ohne from/at, z. B. ["place": ChatTeilen.ort(…)]
    let nachricht: [String: Any]
    /// Text für die Chat-Liste (`last.place`), z. B. Ortsname
    let vorschau: String
    @Environment(\.dismiss) private var schliessen
    @State private var suche = ""
    @State private var gesendet: Set<String> = []
    @State private var fehler: String?
    private var modell: ChatModell { .shared }

    var body: some View {
        let l = modell.liste
        let alle = (l.fixiert + l.haupt).filter { modell.chat($0.id)?.mitglieder.contains(uid) == true }
        let q = suche.trimmingCharacters(in: .whitespaces)
        let treffer = q.isEmpty ? alle : alle.filter { ChatLogik.passt(modell.titel($0, reisen: []), suche: q) }
        NavigationStack {
            List {
                if let fehler { Text(fehler).foregroundStyle(Farbe.loeschen) }
                if modell.laedt && alle.isEmpty { ProgressView() }
                ForEach(treffer) { c in
                    HStack(spacing: 12) {
                        ChatBild(chat: c, ich: uid, personen: modell.personen, groesse: 40)
                        Text(modell.titel(c, reisen: [])).lineLimit(1)
                        Spacer()
                        Button(gesendet.contains(c.id) ? "Gesendet" : "Senden") { senden(c) }
                            .buttonStyle(.bordered)
                            .disabled(gesendet.contains(c.id) || Sicherheit.shared.istBlockiert(c.gruppe ? nil : c.partner(ich: uid)))
                    }
                }
            }
            .searchable(text: $suche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Chats suchen")
            .navigationTitle("An Chat senden")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }.tint(Farbe.text) } }
        }
        .task { modell.starten(uid: uid) }
    }

    private func senden(_ c: Chat) {
        gesendet.insert(c.id)
        Task {
            do { try await modell.senden(an: c.id, nachricht: nachricht, ort: vorschau) }
            catch { gesendet.remove(c.id); fehler = ChatModell.fehlerText(error, "Nicht gesendet") }
        }
    }
}

/// Reise im Chat teilen – „Nur ansehen“: Momentaufnahme aus dem öffentlichen Reise-Dokument (json ohne Privates, Server-Filter).
/// Einladen als Beobachter/Mitreisende folgt mit der Reise-Verwaltung (Planer).
struct ReiseTeilenWahl: View {
    let reisen: [ReiseKopf]
    let ich: String
    /// Mitglieder des Chats (für Einladungen)
    var chatMitglieder: [String] = []
    /// Anzeigename je uid (Kopfzeile „… bekommt die Reise“)
    var name: (String) -> String = { _ in "" }
    /// nur für Vorschau-Bilder: Reise schon gewählt (zweiter Schritt sichtbar)
    var vorgewaehlt: ReiseKopf? = nil
    /// aus dem ⋯-Menü „Zu Reise hinzufügen“ (20.12.2026): Titel so, Einladung vorgewählt (Mitreisende, sonst Beobachter)
    var einladen = false
    let senden: ([String: Any], String) -> Void
    @Environment(\.dismiss) private var schliessen

    var body: some View {
        NavigationStack {
            ReiseTeilenListe(reisen: reisen, ich: ich, chatMitglieder: chatMitglieder, name: name, vorgewaehlt: vorgewaehlt, einladen: einladen) { m, l in
                senden(m, l)
                schliessen()
            }
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }.tint(Farbe.text) } }
        }
        .presentationDetents([.medium, .large])
        .blattGrund()
    }
}

/// Eigene Reisen zum Teilen (cxTripsHTML: laufende/aktuelle zuerst), antippen → „Wie teilen“
struct ReiseTeilenListe: View {
    let reisen: [ReiseKopf]
    let ich: String
    var chatMitglieder: [String] = []
    var name: (String) -> String = { _ in "" }
    /// aus dem ⋯-Menü „Zu Reise hinzufügen“ (20.12.2026): Titel so, Einladung vorgewählt
    var einladen = false
    /// im Plus-Bereich (Stufe 2, ohne Kopfleiste): „Wie teilen“ ersetzt die Liste im selben Bereich statt einer Seite von rechts
    var eingebettet = false
    let senden: ([String: Any], String) -> Void
    @State private var gewaehlt: ReiseKopf?

    init(reisen: [ReiseKopf], ich: String, chatMitglieder: [String] = [], name: @escaping (String) -> String = { _ in "" },
         vorgewaehlt: ReiseKopf? = nil, einladen: Bool = false, eingebettet: Bool = false, senden: @escaping ([String: Any], String) -> Void) {
        self.reisen = reisen; self.ich = ich; self.chatMitglieder = chatMitglieder; self.name = name; self.senden = senden
        self.einladen = einladen; self.eingebettet = eingebettet
        _gewaehlt = State(initialValue: vorgewaehlt)
    }

    var body: some View {
        if eingebettet {
            if let k = gewaehlt {
                VStack(spacing: 0) {
                    Button { withAnimation(Bewegung.ruhig) { gewaehlt = nil } } label: {
                        HStack(spacing: 3) { Image(systemName: "chevron.left").fein(15); Text("Reisen"); Spacer() }
                            .foregroundStyle(Farbe.akzent)
                            .padding(.horizontal, 16).padding(.vertical, 8)
                    }
                    .buttonStyle(FlaechenStil())
                    .accessibilityIdentifier("chat-plus-reisen-zurueck")
                    ReiseTeilenRolleSeite(kopf: k, ich: ich, chatMitglieder: chatMitglieder, name: name, einladen: einladen, senden: senden)
                }
                .transition(.opacity)
            } else {
                liste
            }
        } else {
            liste
                .navigationTitle(einladen ? "Zu Reise hinzufügen" : "Reise teilen")
                .navigationBarTitleDisplayMode(.inline)
                .navigationDestination(item: $gewaehlt) { k in
                    // Seite mit Zurück links: kein × (Ferdinand 13.12.2026 20:44)
                    ReiseTeilenRolleSeite(kopf: k, ich: ich, chatMitglieder: chatMitglieder, name: name, einladen: einladen, senden: senden)
                }
        }
    }

    @State private var suche = ""

    private var liste: some View {
        let q = suche.trimmingCharacters(in: .whitespaces)
        let L = reisen.filter { !$0.geloescht && !$0.istZiel && $0.mitglieder.contains(ich) && !$0.beobachter.contains(ich) }
            .filter { q.isEmpty || ChatLogik.passt($0.name, suche: q) || $0.ziele.contains { ChatLogik.passt($0, suche: q) } }
            .sorted { $0.start > $1.start }
        let liste = List {
            // Suche nach Reise oder Ziel (Ferdinand 20.12.2026: „bei Reise teilen fehlt die Suchleiste“)
            if eingebettet { PlusSuchfeld(text: $suche, prompt: "Reisen suchen") }
            if L.isEmpty { Text(q.isEmpty ? "Keine eigenen Reisen" : "Keine Treffer.").foregroundStyle(Farbe.leise) }
            ForEach(L) { r in
                Button { withAnimation(Bewegung.ruhig) { gewaehlt = r } } label: {
                    // Zeile wie die Reise-Karte der Web-App (ts-trip): Titelbild, Name fett, darunter Zeitraum · Ziele
                    HStack(spacing: 12) {
                        ReiseTeilenBild(reise: r)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(r.name.isEmpty ? "Reise" : r.name).font(.body.weight(.semibold)).foregroundStyle(Farbe.text)
                            let sub = [ChatTeilen.zeitraum(r.start, r.ende), r.ziele.prefix(3).joined(separator: ", ")].filter { !$0.isEmpty }.joined(separator: " · ")
                            if !sub.isEmpty { Text(sub).font(.caption).foregroundStyle(Farbe.leise) }
                        }
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote).foregroundStyle(Farbe.leise)
                    }
                }
                .accessibilityIdentifier("chat-reise-teilen-zeile")
            }
        }
        return Group {
            if eingebettet { liste } else { liste.searchable(text: $suche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Reisen suchen") }
        }
    }
}

/// Titelbild der Reise in der Liste „Reise teilen“ (wie `tripCover`: gewähltes oder neuestes Foto), sonst Farbe der Reise mit Koffer
struct ReiseTeilenBild: View {
    let reise: ReiseKopf

    var body: some View {
        Group {
            if let t = reise.titelbild {
                FotoFlaeche(quelle: .reise(reise: reise.id, foto: t), kante: 120)
            } else {
                ZStack {
                    Color(hex: ReiseMenue.farbe(id: reise.id, eigene: reise.titelFarbe)).opacity(0.35)
                    Image(systemName: "suitcase").font(.system(size: 17, weight: .light)).foregroundStyle(Farbe.text.opacity(0.7))
                }
            }
        }
        .frame(width: 44, height: 44)
        .clipShape(.rect(cornerRadius: 10))
        .accessibilityHidden(true)
    }
}

/// Wie teilen: Nur ansehen / Als Beobachter / Als Mitreisende einladen (Entwurf A der Web-App, `cxTripAsk`/`cxTripSend`)
struct ReiseTeilenRolleSeite: View {
    let kopf: ReiseKopf
    let ich: String
    let chatMitglieder: [String]
    let name: (String) -> String
    /// „Zu Reise hinzufügen“: sobald die Rechte bekannt sind, die stärkste erlaubte Einladung vorwählen
    var einladen = false
    let senden: ([String: Any], String) -> Void
    @State private var reise: Reise?
    @State private var recht: ReiseTeilenRecht?
    @State private var wahl: ReiseTeilenRolle = .ansehen
    @State private var info: ReiseTeilenRolle?
    @State private var fehler: String?
    @State private var laeuft = false
    @State private var freunde = FreundeModell.shared

    private var andere: [String] { chatMitglieder.filter { !$0.isEmpty && $0 != ich } }
    private var einer: String? { andere.count == 1 ? name(andere[0]) : nil }

    var body: some View {
        List {
            Section {
                HStack(spacing: 12) {
                    Image(systemName: "suitcase").foregroundStyle(Farbe.leise).frame(width: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(kopf.name.isEmpty ? "Reise" : kopf.name).foregroundStyle(Farbe.text)
                        let z = ChatTeilen.zeitraum(kopf.start, kopf.ende)
                        Text(z.isEmpty ? "Ohne Datum" : z).font(.caption).foregroundStyle(Farbe.leise)
                    }
                }
            }
            Section {
                ForEach(ReiseTeilenRolle.allCases, id: \.self) { r in zeile(r) }
            } header: {
                Text(einer.map { $0.isEmpty ? "Bekommt die Reise" : "\($0) bekommt die Reise" } ?? "Alle im Chat bekommen die Reise")
            } footer: {
                if let g = recht?.grund { Label(g, systemImage: "lock").font(.footnote) }
            }
            if let fehler { Text(fehler).foregroundStyle(Farbe.loeschen) }
        }
        .navigationTitle("Reise teilen")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaBar(edge: .bottom) {
            Button { los() } label: {
                Group { if laeuft { ProgressView() } else { Text("Senden") } }
                    .frame(maxWidth: .infinity).padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
            .disabled(reise == nil || laeuft)
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
        .task(id: kopf.id) { await laden() }
        .onChange(of: freunde.kreis.mails) { _, _ in rechtNeu(nil) }
    }

    @ViewBuilder private func zeile(_ r: ReiseTeilenRolle) -> some View {
        let frei = recht?.erlaubt(r) ?? (r == .ansehen)
        HStack(spacing: 12) {
            Button { if frei { wahl = r } } label: {
                HStack(spacing: 12) {
                    Image(systemName: r == .ansehen ? "eye" : r == .beobachter ? "bubble.left" : "person.2")
                        .foregroundStyle(Farbe.leise).frame(width: 28)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(r.titel).foregroundStyle(frei ? Farbe.text : Farbe.leise)
                        Text(r.unterzeile).font(.caption).foregroundStyle(Farbe.leise)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(wahl == r ? .isSelected : [])
            .accessibilityHint(frei ? "" : "gesperrt")
            Button { info = r } label: { Image(systemName: "info.circle").foregroundStyle(Farbe.leise) }
                .buttonStyle(.borderless)
                .accessibilityLabel("Was bedeutet „\(r.titel)“?")
                .popover(isPresented: Binding(get: { info == r }, set: { if !$0 { info = nil } })) {
                    infoInsel(r).presentationCompactAdaptation(.popover)
                }
            Image(systemName: frei ? (wahl == r ? "checkmark.circle.fill" : "circle") : "lock")
                .foregroundStyle(wahl == r && frei ? Color.accentColor : Farbe.leise)
                .imageScale(.large)
                .frame(width: 26)
        }
    }

    private func infoInsel(_ r: ReiseTeilenRolle) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(r == .ansehen ? (einer.map { "Was \($0) sieht" } ?? "Was alle im Chat sehen")
                               : (einer.map { "Was \($0) sieht und kann" } ?? "Was alle im Chat sehen und können"))
                .font(.subheadline.weight(.semibold))
            ForEach(Array(r.info.enumerated()), id: \.offset) { _, x in
                Label(x.1, systemImage: x.0 ? "checkmark" : "minus")
                    .font(.subheadline)
                    .foregroundStyle(x.0 ? Farbe.text : Farbe.leise)
            }
            Text(r == .ansehen ? "Eine Momentaufnahme in diesem Chat. Niemand muss etwas annehmen."
                               : (einer.map { "\($0) bekommt eine Einladung und kann sie annehmen oder ablehnen." }
                                  ?? "Alle im Chat bekommen eine Einladung und können sie annehmen oder ablehnen."))
                .font(.caption).foregroundStyle(Farbe.leise)
        }
        .padding(16)
        .frame(maxWidth: 300, alignment: .leading)
    }

    private func laden() async {
        // Vorschau/Canvas: kein Firebase, Seite ohne Fehlermeldung zeigen
        guard FirebaseStart.an else { return }
        do {
            let d = try await Firestore.firestore().collection("trips").document(kopf.id).getDocument()
            let f = d.data() ?? [:]
            guard let j = f["json"] as? String, !j.isEmpty else { fehler = "Reise nicht gefunden"; return }
            reise = try Reise(id: kopf.id, jsonText: j)
            rechtNeu(ReiseRollen(besitzer: f["owner"] as? String ?? "", mitglieder: f["members"] as? [String] ?? [],
                                 beobachter: f["viewers"] as? [String] ?? [], admins: f["admins"] as? [String] ?? [],
                                 einladungen: f["invites"] as? [String] ?? [], beobachterEinladungen: f["viewInvites"] as? [String] ?? [],
                                 emails: f["memberEmails"] as? [String: String] ?? [:]))
        } catch {
            fehler = "Reise konnte nicht geladen werden"
        }
    }

    private func rechtNeu(_ rollen: ReiseRollen?) {
        guard let rollen = rollen ?? recht?.rollen else { return }
        let k = freunde.kreis
        recht = ReiseTeilenRecht(rollen: rollen, ich: ich, chatMitglieder: chatMitglieder, freunde: k.freunde, mails: k.mails)
        if let recht, !recht.erlaubt(wahl) { wahl = .ansehen }
        if einladen, wahl == .ansehen, let recht {
            wahl = recht.erlaubt(.mitreisend) ? .mitreisend : recht.erlaubt(.beobachter) ? .beobachter : .ansehen
        }
    }

    private func los() {
        guard let reise, let recht, recht.erlaubt(wahl) else { return }
        laeuft = true; fehler = nil
        Task {
            defer { laeuft = false }
            if wahl != .ansehen {
                do {
                    for m in recht.einzuladen {
                        try await PersonenVerwalten.einladen(reise: kopf.id, mail: m, alsBeobachter: wahl == .beobachter)
                    }
                } catch {
                    fehler = PersonenVerwalten.meldung(error, "Einladen")
                    return
                }
            }
            senden(["trip": ChatTeilen.reiseAnsehen(reise, id: kopf.id, rolle: wahl)],
                   ChatTeilen.reiseLetzte(reise.name.isEmpty ? kopf.name : reise.name))
        }
    }
}

/// Chat-Anfrage oben im Verlauf (Web `anRqBanner`, Ferdinand 16.12.2026): „… möchte dir schreiben · Tipps zu deiner Reise nach …
/// · über @…“ mit Annehmen · Blockieren · Melden. Der Absender sieht nur „Anfrage gesendet …“.
struct AnfrageBanner: View {
    enum Wahl { case annehmen, blockieren, melden }
    let chat: Chat
    let anfrage: ChatAnfrage
    /// Anfrage an mich, noch nicht angenommen
    let offen: Bool
    let name: String
    let ueber: String
    let wahl: (Wahl) -> Void

    var body: some View {
        let nm = name.isEmpty ? "Jemand" : name
        Group {
            if !anfrage.anMich {
                Label {
                    Text("Anfrage gesendet. \(nm) sieht deine Nachrichten unter „Anfragen“, bis er oder sie antwortet.")
                } icon: { Image(systemName: "envelope") }
                .font(.footnote)
                .foregroundStyle(Farbe.leise)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassEffect(.regular, in: .rect(cornerRadius: 18))
            } else if offen {
                VStack(spacing: 8) {
                    Text("\(nm) möchte dir schreiben").font(.subheadline.weight(.semibold)).foregroundStyle(Farbe.text)
                    Text("Tipps" + (anfrage.ziel.isEmpty ? " zu deiner Reise" : " zu deiner Reise nach \(anfrage.ziel)")
                         + (ueber.isEmpty ? "" : " · über @\(ueber)"))
                        .font(.footnote).foregroundStyle(Farbe.leise).multilineTextAlignment(.center)
                    // Knöpfe nie umbrechen (SE zeigte „Blockie-ren“, Rundgang 21.12.2026): passt die Reihe nicht,
                    // verlieren Blockieren/Melden ihre Symbole
                    ViewThatFits(in: .horizontal) {
                        anfrageKnoepfe(symbole: true).fixedSize()
                        anfrageKnoepfe(symbole: false).fixedSize()
                    }
                    .font(.footnote.weight(.medium))
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
                    .padding(.top, 2)
                }
                .padding(14)
                .frame(maxWidth: .infinity)
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
            }
        }
    }

    private func anfrageKnoepfe(symbole: Bool) -> some View {
        HStack(spacing: 8) {
            Button { wahl(.annehmen) } label: { Label("Annehmen", systemImage: "checkmark") }
                .buttonStyle(.borderedProminent)
            Button { wahl(.blockieren) } label: {
                if symbole { Label("Blockieren", systemImage: "hand.raised") } else { Text("Blockieren") }
            }
            .buttonStyle(.bordered).tint(Farbe.text)
            Button { wahl(.melden) } label: {
                if symbole { Label("Melden", systemImage: "flag") } else { Text("Melden") }
            }
            .buttonStyle(.bordered).tint(Farbe.text)
        }
        .lineLimit(1)
    }
}
