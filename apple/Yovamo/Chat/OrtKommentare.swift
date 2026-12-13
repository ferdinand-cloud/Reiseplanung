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

    private var db: Firestore { Firestore.firestore() }

    /// mitPrivat: Mitreisende lesen zusätzlich `pcomments` (Beobachter dürfen es nicht)
    func beobachten(reise: String, ort: String, mitPrivat: Bool) {
        let s = "\(reise)|\(ort)|\(mitPrivat)"
        guard s != schluessel else { return }
        stoppen()
        schluessel = s
        let sammlungen = mitPrivat ? ["comments", "pcomments"] : ["comments"]
        for col in sammlungen {
            // nur Gleichheit (kein orderBy) → kein zusammengesetzter Index nötig; sortiert wird in KommentarLogik.faden
            horcher.append(db.collection("trips").document(reise).collection(col).whereField("pid", isEqualTo: ort)
                .addSnapshotListener { [weak self] q, _ in
                    MainActor.assumeIsolated {
                        guard let self else { return }
                        self.roh[col] = (q?.documents ?? []).map { Kommentar(id: $0.documentID, felder: $0.data(), privat: col == "pcomments") }
                        self.kommentare = self.roh.values.flatMap { $0 }
                        self.laedt = false
                    }
                })
        }
    }

    func stoppen() {
        horcher.forEach { $0.remove() }
        horcher = []
        roh = [:]
        kommentare = []
        schluessel = ""
        laedt = true
    }

    func senden(reise: String, ort: String, privat: Bool, text: String, ich: String, personen: [String: String],
                antwort: (id: String, uid: String, name: String)?) async -> Bool {
        if Wortfilter.anstoessig(text) { fehler = Wortfilter.hinweis; return false }
        guard let d = KommentarLogik.felder(ort: ort, text: text, ich: ich, email: Auth.auth().currentUser?.email ?? "",
                                            at: ChatLogik.jetztMs(), personen: personen, antwort: antwort) else { return false }
        do {
            _ = try await db.collection("trips").document(reise).collection(privat ? "pcomments" : "comments").addDocument(data: d)
            fehler = nil
            return true
        } catch {
            fehler = ChatModell.fehlerText(error, "Kommentar nicht gespeichert")
            return false
        }
    }

    func loeschen(_ k: Kommentar, reise: String) {
        db.collection("trips").document(reise).collection(k.privat ? "pcomments" : "comments").document(k.id).delete { [weak self] f in
            guard f != nil else { return }
            MainActor.assumeIsolated { self?.fehler = "Löschen fehlgeschlagen" }
        }
    }
}

/// Kommentarbereich für die Ortskarte bzw. den Ort im Tagesplan.
/// `mitreisende`: Mitglieder der Reise (für @Erwähnungen); `privat`: Ort ist privat → `pcomments`;
/// `mitPrivatLesen`: ich bin Besitzer/Mitreisende/r (nicht Beobachter).
struct OrtKommentare: View {
    let reise: String
    let ort: String
    let privat: Bool
    let mitreisende: [String]
    let mitPrivatLesen: Bool
    let uid: String
    @State private var modell = OrtKommentarModell()
    @State private var text = ""
    @State private var antwort: Kommentar?
    @State private var meldung: Meldung?
    @State private var sendet = false
    @FocusState private var fokus: Bool
    private var personen: ChatPersonen { ChatModell.shared.personen }
    private var sicherheit: Sicherheit { .shared }

    var body: some View {
        let faden = KommentarLogik.faden(modell.kommentare.filter { !sicherheit.istBlockiert($0.von) })
        VStack(alignment: .leading, spacing: 12) {
            if modell.laedt {
                ProgressView().frame(maxWidth: .infinity)
            } else if faden.isEmpty {
                Text("Noch keine Kommentare").font(.subheadline).foregroundStyle(Farbe.leise)
            }
            ForEach(faden, id: \.0.id) { k, antworten in
                zeile(k, antwort: false)
                ForEach(antworten) { zeile($0, antwort: true) }
            }
            if let f = modell.fehler { Text(f).font(.caption).foregroundStyle(Farbe.loeschen) }
            eingabe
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

    private func zeile(_ k: Kommentar, antwort ist: Bool) -> some View {
        HStack(alignment: .top, spacing: 10) {
            PersonBild(uid: k.von, personen: personen, name: personen.name(k.von), groesse: ist ? 26 : 32)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(name(k.von)).font(.footnote.weight(.semibold))
                    Text(ChatLogik.zeit(k.at)).font(.caption2).foregroundStyle(Farbe.leise)
                }
                Text(hervorgehoben(k.text)).font(.subheadline)
                Button("Antworten") {
                    antwort = k
                    let n = personen.name(k.von)
                    if k.von != uid, !text.contains("@" + n) { text = "@\(n) " + text }
                    fokus = true
                }
                .font(.caption).foregroundStyle(Farbe.leise)
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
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
            }
            if let a = antwort {
                HStack {
                    Text("Antwort an \(name(a.von))").font(.caption).foregroundStyle(Farbe.leise)
                    Button { antwort = nil } label: { Image(systemName: "xmark").font(.caption2) }
                        .accessibilityLabel("Antworten abbrechen")
                }
            }
            HStack(alignment: .bottom, spacing: 8) {
                TextField(privat ? "Kommentar (nur Mitreisende)" : "Kommentar", text: $text, axis: .vertical)
                    .lineLimit(1...5)
                    .focused($fokus)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .glassEffect(.regular, in: .rect(cornerRadius: 20))
                Button { senden() } label: {
                    Image(systemName: "paperplane.fill")
                        .frame(width: 38, height: 38)
                        .foregroundStyle(.white)
                        .background(Farbe.akzent, in: .circle)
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
        let a = antwort.map { (id: $0.antwortAuf.isEmpty ? $0.id : $0.antwortAuf, uid: $0.von, name: personen.name($0.von)) }
        sendet = true
        Task {
            if await modell.senden(reise: reise, ort: ort, privat: privat, text: t, ich: uid, personen: p, antwort: a) {
                text = ""
                antwort = nil
            }
            sendet = false
        }
    }
}
