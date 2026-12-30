import SwiftUI
import Observation
import FirebaseFirestore
import YovamoKern

/// Anzahl ungelesener Nachrichten je Chat wie in der Web-App (`08n-chat-ungelesen-zahl.js`, Ferdinand 19.12.2026, Vorbild WhatsApp).
/// Zählt im geladenen Verlauf (`ChatModell.geladen`, die neuesten Chats sind vorgeladen); sonst holt es nur die Nachrichten nach der
/// Lesestelle (höchstens 100) und danach je neue Nachricht nur diese. Der Stand bleibt je Konto auf dem Gerät (`rp-chun`).
/// Kein Zähler im Chat-Dokument: der wäre für alle Mitglieder lesbar und verriete trotz ausgeschalteter Lesebestätigung, ob man gelesen hat.
@Observable
final class UngelesenZahl {
    static let shared = UngelesenZahl()
    private var staende: [String: ChatUngelesen.Stand] = [:]
    @ObservationIgnored private var konto = ""
    @ObservationIgnored private var laeuft: Set<String> = []
    @ObservationIgnored private var speichernAufgabe: Task<Void, Never>?

    private static let schluessel = "rp-chun"

    /// 0 = keine Zahl bekannt (nur markiert oder noch nicht geholt) → Kreis ohne Zahl; 100 = „99+“
    func zahl(_ c: Chat, modell m: ChatModell) -> Int {
        let ich = m.ich
        guard !ich.isEmpty, ChatLogik.ungelesen(c, ich: ich, chread: m.gelesenBis(c)), let letzte = c.letzte?.at else { return 0 }
        let ohne = c.gruppe ? Sicherheit.shared.blockiert : []
        let ab = max(m.gelesenBis(c), m.einstellung(c).geleert)
        if let L = m.geladen[c.id], ChatUngelesen.deckt(L, ab: ab, letzte: letzte) {
            return ChatUngelesen.zaehlen(L, ab: ab, ich: ich, ohne: ohne)
        }
        laden(ich)
        let s = staende[c.id]
        if s == nil || s?.ab != ab || s!.fehlt(letzte: letzte) {
            // nicht während des Zeichnens ändern: erst danach holen
            let cid = c.id
            Task { @MainActor in self.holen(cid, ab: ab, letzte: letzte, ich: ich, ohne: ohne) }
        }
        guard let s, s.ab == ab, s.da else { return 0 }
        return min(s.n, ChatUngelesen.max + 1)
    }

    private func holen(_ cid: String, ab: Int64, letzte: Int64, ich: String, ohne: Set<String>) {
        guard FirebaseStart.an, !laeuft.contains(cid) else { return }
        var s = staende[cid] ?? ChatUngelesen.Stand(ab: ab)
        if s.ab != ab { s = ChatUngelesen.Stand(ab: ab) }
        guard s.fehlt(letzte: letzte) else { if staende[cid] != s { staende[cid] = s }; return }
        laeuft.insert(cid)
        let k = s.grenze, von = s.bis
        let q = Firestore.firestore().collection("chats").document(cid).collection("msgs")
            .order(by: "at").start(after: [von]).limit(to: k)
        Task { @MainActor in
            defer { self.laeuft.remove(cid) }
            guard let qs = try? await q.getDocuments() else { return }
            var neu = self.staende[cid].flatMap { $0.ab == ab ? $0 : nil } ?? s
            guard neu.bis == von else { return }
            neu.dazu(qs.documents.map { ChatNachricht(id: $0.documentID, felder: $0.data()) }, ich: ich, letzte: letzte, grenze: k, ohne: ohne)
            self.staende[cid] = neu
            self.speichern()
        }
    }

    // MARK: Gerät

    private func laden(_ ich: String) {
        guard konto != ich else { return }
        konto = ich
        staende = [:]
        if let d = UserDefaults.standard.data(forKey: Self.schluessel),
           let o = try? JSONDecoder().decode([String: [String: ChatUngelesen.Stand]].self, from: d) {
            staende = o[ich] ?? [:]
        }
    }

    private func speichern() {
        speichernAufgabe?.cancel()
        let ich = konto
        speichernAufgabe = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled, !ich.isEmpty else { return }
            let m = ChatModell.shared
            let offen = Set(m.chats.filter { m.ungelesen($0) }.map(\.id))
            let o = [ich: self.staende.filter { offen.contains($0.key) }]
            if let d = try? JSONEncoder().encode(o) { UserDefaults.standard.set(d, forKey: Self.schluessel) }
        }
    }
}

/// Kreis in Akzentfarbe (Apple-Glas `AkzentGlas`, Schrift `Farbe.aufAkzent` wie Web var(--onac)) mit Anzahl (ab zwei Ziffern Kapsel), ohne Zahl gleich großer Kreis – Zeile und fixierte Chats
struct UngelesenKreis: View {
    let n: Int
    var hoehe: CGFloat = 20
    var rand: CGFloat = 0

    var body: some View {
        let t = ChatUngelesen.text(n)
        Text(verbatim: t)
            .font(.system(size: hoehe * 0.6, weight: .semibold).monospacedDigit())
            .foregroundStyle(Farbe.aufAkzent)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, t.count > 1 ? hoehe * 0.28 : 0)
            .frame(minWidth: hoehe, minHeight: hoehe, maxHeight: hoehe)
            .akzentFlaeche(Capsule()) // Akzent Apple-Glas (19.12.2026)
            .padding(rand)
            .background { if rand > 0 { Capsule().fill(Color(uiColor: .systemBackground)) } }
            .accessibilityLabel(ChatUngelesen.ansage(n))
    }
}
