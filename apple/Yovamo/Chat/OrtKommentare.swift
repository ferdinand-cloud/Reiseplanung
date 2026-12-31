import SwiftUI
import Observation
import FirebaseFirestore
import FirebaseAuth
import YovamoKern

// Zuständig: Thread „Chat in der iPhone-App bauen“ (apple/LUECKEN.md B „Kommentare an Orten“).
// Kommentare an einem Ort wie die Web-App: `trips/{reise}/comments` (alle Mitglieder) bzw. `pcomments` (privater Ort, nur Mitreisende),
// @Erwähnungen von Mitreisenden, Antworten als Faden, eigene löschen, fremde melden, Blockierte ausgeblendet.
// Schreiben freigegeben: Ferdinand 13.12.2026 15:24 („alles wie die Web-App“).

@Observable
final class OrtKommentarModell {
    private(set) var kommentare: [Kommentar] = []
    private(set) var laedt = true
    var fehler: String?
    @ObservationIgnored private var horcher: [ListenerRegistration] = []
    @ObservationIgnored private var roh: [String: [Kommentar]] = [:]
    @ObservationIgnored private var schluessel = ""
    /// Herzen an Kommentaren (`lc:{kommentar}`, cmLikes): Kommentar-ID → uids
    private(set) var herzen: [String: [String]] = [:]
    @ObservationIgnored private var herzQuelle: FotoKommentarQuelle?
    @ObservationIgnored private var herzIds: [String] = []
    @ObservationIgnored private var reiseId = ""

    private var db: FirebaseFirestore.Firestore { Firestore.firestore() }

    /// mitPrivat: Mitreisende lesen zusätzlich `pcomments` (Beobachter dürfen es nicht)
    func beobachten(reise: String, ort: String, mitPrivat: Bool) {
        let s = "\(reise)|\(ort)|\(mitPrivat)"
        guard FirebaseStart.an, s != schluessel else { return }
        stoppen()
        schluessel = s
        reiseId = reise
        let sammlungen = mitPrivat ? ["comments", "pcomments"] : ["comments"]
        for col in sammlungen {
            // nur Gleichheit (kein orderBy) → kein zusammengesetzter Index nötig; sortiert wird in KommentarLogik.faden
            horcher.append(db.collection("trips").document(reise).collection(col).whereField("pid", isEqualTo: ort)
                .dauerhaft { [weak self] q, _ in
                    MainActor.assumeIsolated {
                        guard let self else { return }
                        if q == nil, self.roh[col] != nil { return }   // Fehler: letzten Stand behalten
                        self.roh[col] = (q?.documents ?? []).map { Kommentar(id: $0.documentID, felder: $0.data(), privat: col == "pcomments") }
                        self.kommentare = self.roh.values.flatMap { $0 }
                        self.laedt = false
                        self.herzenBeobachten()
                    }
                })
        }
    }

    private func herzenBeobachten() {
        let ids = kommentare.filter(\.istText).map(\.id).sorted()
        guard ids != herzIds else { return }
        herzIds = ids
        herzQuelle?.stoppen()
        herzQuelle = FotoKommentarQuelle(reise: reiseId, pids: ids.map { "lc:\($0)" }) { [weak self] alle in
            var z: [String: [String]] = [:]
            for h in alle where h.pid.hasPrefix("lc:") {
                let k = String(h.pid.dropFirst(3))
                if !(z[k]?.contains(h.von) ?? false) { z[k, default: []].append(h.von) }
            }
            self?.herzen = z
        }
    }

    /// Herz am Kommentar an/aus (cmLike): sofort zeigen, bei Fehler zurück. Dokument `lc_{kommentar}_{ich}` in der Sammlung des Kommentars
    func herzUmschalten(_ k: Kommentar, reise: String, ich: String) {
        guard !Beispielschutz.an else { return }
        let an = !(herzen[k.id]?.contains(ich) ?? false)
        let vorher = herzen[k.id] ?? []
        herzen[k.id] = an ? vorher + [ich] : vorher.filter { $0 != ich }
        let mail = Auth.auth().currentUser?.email ?? ""
        Task {
            let ref = db.collection("trips").document(reise).collection(k.privat ? "pcomments" : "comments").document("lc_\(k.id)_\(ich)")
            let d: [String: Any] = ["pid": "lc:\(k.id)", "text": "❤", "by": ich, "email": mail,
                                    "at": ChatLogik.jetztMs(), "cby": k.von, "on": k.ort]
            do {
                if an { try await ref.setData(d) } else { try await ref.delete() }
            } catch {
                herzen[k.id] = vorher
                fehler = ChatModell.fehlerText(error, "Herz nicht gespeichert")
            }
        }
    }

    func stoppen() {
        herzQuelle?.stoppen()
        herzQuelle = nil
        herzIds = []
        herzen = [:]
        horcher.forEach { $0.remove() }
        horcher = []
        roh = [:]
        kommentare = []
        schluessel = ""
        laedt = true
    }

    func senden(reise: String, ort: String, privat: Bool, text: String, ich: String, personen: [String: String],
                antwort: (id: String, uid: String, name: String)?, teilen: Bool? = nil) async -> Bool {
        guard !Beispielschutz.an else { return false }
        if Wortfilter.anstoessig(text) { fehler = Wortfilter.hinweis; return false }
        guard var d = KommentarLogik.felder(ort: ort, text: text, ich: ich, email: Auth.auth().currentUser?.email ?? "",
                                            at: ChatLogik.jetztMs(), personen: personen, antwort: antwort) else { return false }
        if let teilen, !privat { d["share"] = teilen }
        do {
            _ = try await db.collection("trips").document(reise).collection(privat ? "pcomments" : "comments").addDocument(data: d)
            fehler = nil
            return true
        } catch {
            fehler = ChatModell.fehlerText(error, "Kommentar nicht gespeichert")
            return false
        }
    }

    /// eigenen Kommentar für Freunde freigeben oder zurücknehmen (`cmsharetog` → cmSetShare)
    func teilenUmschalten(_ k: Kommentar, reise: String) async -> Bool {
        guard !Beispielschutz.an else { return false }
        do {
            try await db.collection("trips").document(reise).collection("comments").document(k.id).updateData(["share": k.teilen != true])
            return true
        } catch {
            fehler = ChatModell.fehlerText(error, "Konnte nicht gespeichert werden")
            return false
        }
    }

    /// Kopien freigegebener Kommentare am Ort nachziehen (`pubCmSync`): Freunde lesen die Kommentare der Reise nicht
    static func kopienAbgleichen(_ m: ReiseModell) async {
        guard let r = m.reise, m.darfSchreiben else { return }
        let alle = await SichtbarkeitAbgleich.geteilteKommentare(reise: r.id)
        guard let roh = m.reise?.roh else { return }
        let cm = Sichtbarkeit.pubCm(roh, kommentare: alle) { ProfilLader.shared.profil($0)?.name ?? "" }
        if Sichtbarkeit.mitPubCm(roh, cm) != roh { _ = await m.aendernMit { Sichtbarkeit.mitPubCm($0, cm) } }
    }

    func loeschen(_ k: Kommentar, reise: String) {
        db.collection("trips").document(reise).collection(k.privat ? "pcomments" : "comments").document(k.id).delete { [weak self] f in
            guard f != nil else { return }
            MainActor.assumeIsolated { self?.fehler = "Löschen fehlgeschlagen" }
        }
    }
}

/// Zustand der Kommentare eines Orts (Liste und Eingabe). Eigene Klasse, damit das Kommentarfeld getrennt von der
/// Liste fest unten am Bereich stehen kann (einheitlicher Aufbau A wie Web, Ferdinand 21.12.2026).
@Observable
final class OrtKommentarZustand {
    let modell = OrtKommentarModell()
    var text = ""
    var antwort: Kommentar?
    var auchFreunde = false
    var sendet = false
    /// hochgezählt, wenn die Liste das Feld scharf stellen will („Antworten“)
    var fokusWunsch = 0
}

/// Kommentarbereich für die Ortskarte bzw. den Ort im Tagesplan.
/// `mitreisende`: Mitglieder der Reise (für @Erwähnungen); `privat`: Ort ist privat → `pcomments`;
/// `mitPrivatLesen`: ich bin Besitzer/Mitreisende/r (nicht Beobachter).
/// `reiseModell`: geladene Reise; ist der Ort für Freunde veröffentlicht, gibt es „Auch für Freunde“ (`CMSHARE`/`cmsharetog`).
struct OrtKommentare: View {
    let reise: String
    let ort: String
    let privat: Bool
    let mitreisende: [String]
    let mitPrivatLesen: Bool
    let uid: String
    var reiseModell: ReiseModell? = nil
    /// gemeinsamer Zustand, wenn Liste und Eingabe an zwei Stellen stehen (Ortskarte: Feld fest unten)
    var zustand: OrtKommentarZustand? = nil
    var teil: Teil = .alles
    enum Teil { case alles, liste, eingabe }
    @State private var eigen = OrtKommentarZustand()
    private var z: OrtKommentarZustand { zustand ?? eigen }
    private var modell: OrtKommentarModell { z.modell }
    private var text: String { get { z.text } nonmutating set { z.text = newValue } }
    private var antwort: Kommentar? { get { z.antwort } nonmutating set { z.antwort = newValue } }
    private var auchFreunde: Bool { get { z.auchFreunde } nonmutating set { z.auchFreunde = newValue } }
    private var sendet: Bool { get { z.sendet } nonmutating set { z.sendet = newValue } }
    /// aufgeklappte Fäden (CMOPEN): Antworten erst nach „N Antworten ansehen“ wie Instagram
    @State private var offen: Set<String> = []
    @State private var meldung: Meldung?
    @FocusState private var fokus: Bool
    private var personen: ChatPersonen { ChatModell.shared.personen }
    private var sicherheit: Sicherheit { .shared }

    var body: some View {
        if teil == .eingabe {
            eingabe.onChange(of: z.fokusWunsch) { _, _ in fokus = true }
        } else {
            liste
        }
    }

    private var liste: some View {
        let faden = KommentarLogik.faden(modell.kommentare.filter { !sicherheit.istBlockiert($0.von) })
        return VStack(alignment: .leading, spacing: 12) {
            if modell.laedt {
                ProgressView().frame(maxWidth: .infinity)
            } else if faden.isEmpty {
                Text("Noch keine Kommentare").font(.subheadline).foregroundStyle(Farbe.leise)
            }
            ForEach(faden, id: \.0.id) { k, antworten in
                zeile(k, antwort: false)
                if offen.contains(k.id) {
                    ForEach(antworten) { zeile($0, antwort: true) }
                }
                if !antworten.isEmpty {
                    Button(offen.contains(k.id) ? "Antworten ausblenden"
                           : antworten.count == 1 ? "1 Antwort ansehen" : "\(antworten.count) Antworten ansehen") {
                        withAnimation(.snappy) {
                            if offen.contains(k.id) { offen.remove(k.id) } else { offen.insert(k.id) }
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Farbe.leise)
                    .buttonStyle(.plain)
                    .padding(.leading, 42)
                }
            }
            if let f = modell.fehler { Text(f).font(.caption).foregroundStyle(Farbe.loeschen) }
            if teil == .alles { eingabe }
        }
        .task(id: "\(reise)|\(ort)|\(mitPrivatLesen)") {
            personen.beobachten(mitreisende)
            modell.beobachten(reise: reise, ort: ort, mitPrivat: mitPrivatLesen)
        }
        .onChange(of: modell.kommentare.map(\.von)) { personen.beobachten(modell.kommentare.map(\.von)) }
        .onDisappear { modell.stoppen() }
        .meldenAblauf($meldung)
    }

    private func name(_ u: String) -> String { u == uid ? "Du" : personen.name(u) }

    /// Ort für Freunde/alle veröffentlicht → eigene Kommentare dürfen mit (`cmShareable`)
    private var teilbar: Bool {
        guard !privat, let roh = reiseModell?.reise?.roh, reiseModell?.darfSchreiben == true else { return false }
        let s = Sichtbarkeit.stufe(roh, ort: ort)
        return s == .freunde || s == .alle
    }

    /// oberster Kommentar des Fadens, in dem k steht
    private func wurzel(von k: Kommentar) -> String {
        for (oben, antworten) in KommentarLogik.faden(modell.kommentare) where oben.id == k.id || antworten.contains(where: { a in a.id == k.id }) {
            return oben.id
        }
        return k.id
    }

    private func umschalten(_ k: Kommentar) {
        Task {
            if await modell.teilenUmschalten(k, reise: reise), let m = reiseModell { await OrtKommentarModell.kopienAbgleichen(m) }
        }
    }

    private func zeile(_ k: Kommentar, antwort ist: Bool) -> some View {
        HStack(alignment: .top, spacing: 10) {
            PersonBild(uid: k.von, personen: personen, name: personen.name(k.von), groesse: ist ? 26 : 32)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(name(k.von)).font(.footnote.weight(.semibold))
                    Text(ChatLogik.zeit(k.at)).font(.caption2).foregroundStyle(Farbe.leise)
                    if let n = modell.herzen[k.id]?.count, n > 0 {
                        Text("\(n) „Gefällt mir“").font(.caption2).foregroundStyle(Farbe.leise)
                    }
                    if k.teilen == true, !(teilbar && k.von == uid) {
                        Text("Auch für Freunde").font(.caption2).foregroundStyle(Farbe.akzent)
                    }
                }
                Text(hervorgehoben(k.text)).font(.subheadline)
                if teilbar, k.von == uid, !k.privat {
                    Button { umschalten(k) } label: {
                        Label(k.teilen == true ? "Auch für Freunde" : "Nur Reise",
                              systemImage: k.teilen == true ? "person.2" : "suitcase")
                            .font(.caption2.weight(.medium))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    .tint(k.teilen == true ? Farbe.akzent : Farbe.leise)
                    .accessibilityHint("Umschalten, ob Freunde diesen Kommentar sehen")
                }
                Button("Antworten") {
                    antwort = k
                    offen.insert(wurzel(von: k))
                    let n = personen.name(k.von)
                    if k.von != uid, !text.contains("@" + n) { text = "@\(n) " + text }
                    fokus = true
                    z.fokusWunsch += 1
                }
                .font(.caption).foregroundStyle(Farbe.leise)
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
            let an = modell.herzen[k.id]?.contains(uid) ?? false
            Button { modell.herzUmschalten(k, reise: reise, ich: uid) } label: {
                Image(systemName: an ? "heart.fill" : "heart")
                    .font(.footnote)
                    .foregroundStyle(an ? Color.red.opacity(0.85) : Farbe.leise)
                    .frame(width: 30, height: 30)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.impact(weight: .light), trigger: an)
            .accessibilityLabel(an ? "Gefällt mir nicht mehr" : "Gefällt mir")
        }
        .padding(.leading, ist ? 40 : 0)
        .contextMenu {
            Button("Kopieren", systemImage: "doc.on.doc") { UIPasteboard.general.string = k.text }
            if k.von == uid {
                Button("Löschen", systemImage: "trash", role: .destructive) { modell.loeschen(k, reise: reise) }
            } else {
                Button("Melden", systemImage: "flag", role: .destructive) {
                    meldung = .kommentar(reise: reise, id: k.id, sammlung: k.privat ? "pcomments" : "comments",
                                         von: k.von, name: personen.name(k.von), text: k.text)
                }
            }
        }
    }

    /// @Namen fett wie cmText
    private func hervorgehoben(_ t: String) -> AttributedString {
        var a = AttributedString(t)
        guard let re = try? NSRegularExpression(pattern: "@[A-Za-z0-9._-]{2,20}") else { return a }
        for m in re.matches(in: t, range: NSRange(t.startIndex..., in: t)) {
            if let r = Range(m.range, in: t), let ar = Range(r, in: a) { a[ar].font = .subheadline.weight(.semibold) }
        }
        return a
    }

    private var vorschlaege: [String] {
        guard let anfang = KommentarLogik.erwaehnungsAnfang(text) else { return [] }
        return mitreisende.filter { $0 != uid }.filter {
            let n = personen.name($0)
            return anfang.isEmpty || n.lowercased().hasPrefix(anfang.lowercased())
        }
    }

    private var eingabe: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !vorschlaege.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(vorschlaege, id: \.self) { u in
                            Button("@" + personen.name(u)) { erwaehnen(u) }
                                .buttonStyle(.bordered)
                                .font(.caption)
                        }
                    }
                }
                .scrollGrundAus()
            }
            if teilbar {
                // Sichtbarkeit des neuen Kommentars (cmshLbl): Menü am Knopf
                Menu {
                    Picker("Sichtbarkeit", selection: Binding(get: { z.auchFreunde }, set: { z.auchFreunde = $0 })) {
                        Label("Sichtbar nur für die Reise", systemImage: "suitcase").tag(false)
                        Label("Auch für Freunde sichtbar", systemImage: "person.2").tag(true)
                    }
                } label: {
                    Label(auchFreunde ? "Auch für Freunde sichtbar" : "Sichtbar nur für die Reise",
                          systemImage: auchFreunde ? "person.2" : "suitcase")
                        .font(.caption)
                        .foregroundStyle(Farbe.leise)
                }
            }
            if let a = antwort {
                HStack {
                    Text("Antwort an \(name(a.von))").font(.caption).foregroundStyle(Farbe.leise)
                    Button { antwort = nil } label: { Image(systemName: "xmark").font(.caption2) }
                        .accessibilityLabel("Antworten abbrechen")
                }
            }
            HStack(alignment: .bottom, spacing: 8) {
                TextField(privat ? "Kommentar (nur Mitreisende)" : "Kommentar", text: Binding(get: { z.text }, set: { z.text = $0 }), axis: .vertical)
                    .lineLimit(1...5)
                    .focused($fokus)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .glassEffect(.regular, in: .rect(cornerRadius: 20))
                Button { senden() } label: {
                    Image(systemName: "paperplane.fill")
                        .frame(width: 38, height: 38)
                        .foregroundStyle(Farbe.aufAkzent)
                        .akzentFlaeche(.circle)
                }
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || sendet)
                .accessibilityLabel("Senden")
            }
        }
    }

    private func erwaehnen(_ u: String) {
        guard let i = text.lastIndex(of: "@") else { return }
        text = String(text[..<i]) + "@" + personen.name(u) + " "
    }

    private func senden() {
        let t = text
        var p: [String: String] = [:]
        for u in mitreisende where u != uid { p[u] = personen.name(u) }
        let a = antwort.map { (id: $0.id, uid: $0.von, name: personen.name($0.von)) }
        sendet = true
        Task {
            let teilen: Bool? = teilbar ? auchFreunde : nil
            if await modell.senden(reise: reise, ort: ort, privat: privat, text: t, ich: uid, personen: p, antwort: a, teilen: teilen) {
                text = ""
                antwort = nil
                if teilen == true, let m = reiseModell { await OrtKommentarModell.kopienAbgleichen(m) }
            }
            sendet = false
        }
    }
}
