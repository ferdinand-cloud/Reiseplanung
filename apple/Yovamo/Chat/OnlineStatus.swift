import SwiftUI
import Observation
import FirebaseFirestore
import YovamoKern

// Online-Status wie die Web-App (08d-online.js), gegenseitig: Lebenszeichen pres/{ich} = {t, v} alle 60 s, solange die App
// sichtbar ist und mein Schalter pv.on nicht aus ist; beim Verlassen v:false. Andere lesen es nur, wenn beide den Status an haben,
// ein Zweier-Chat besteht und niemand blockiert ist (Server-Regeln (11)). Freigabe Ferdinand 13.12.2026 15:24.

@Observable
final class Online {
    static let shared = Online()
    /// uid → (t, v)
    private(set) var status: [String: (t: Int64, v: Bool)] = [:]
    /// Uhr für die Anzeige (alle 30 s neu, damit „online“ verfällt)
    private(set) var jetzt = Date()
    @ObservationIgnored private var ich = ""
    @ObservationIgnored private var an = true
    @ObservationIgnored private var takt: Task<Void, Never>?
    @ObservationIgnored private var uhr: Task<Void, Never>?
    @ObservationIgnored private var horcher: [String: ListenerRegistration] = [:]
    /// gewünschte Personen: nach einem Fehler beim nächsten Öffnen der App wieder verbinden
    @ObservationIgnored private var wunsch: Set<String> = []
    /// Partner des offenen Chats: auch beobachten, wenn er nicht unter den 30 neuesten der Übersicht ist
    @ObservationIgnored private var offen: String?
    /// Konto wird gerade gelöscht: kein Lebenszeichen mehr, sonst bliebe der Eintrag nach dem Löschen stehen (Ferdinand 25.12.2026)
    @ObservationIgnored var gesperrt: String?
    private var db: FirebaseFirestore.Firestore { Firestore.firestore() }

    func offenerChat(_ u: String?) {
        guard offen != u else { return }
        offen = u
        beobachten(wunsch)
    }

    /// App sichtbar/unsichtbar; an = eigener Schalter pv.on
    func sichtbar(_ ja: Bool, uid: String, an: Bool) {
        guard FirebaseStart.an else { return }
        let alt = self.an
        ich = uid
        self.an = an
        takt?.cancel()
        takt = nil
        guard !uid.isEmpty else { return }
        if !an {
            if alt { schreiben(false) }
            beobachten(wunsch)
            return
        }
        guard ja else { schreiben(false); return }
        beobachten(wunsch)
        takt = Task { [weak self] in
            while !Task.isCancelled {
                self?.schreiben(true)
                try? await Task.sleep(for: .seconds(OnlineStatus.herzschlag))
            }
        }
        if uhr == nil {
            uhr = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(30))
                    self?.jetzt = Date()
                }
            }
        }
    }

    private func schreiben(_ v: Bool) {
        guard !Beispielschutz.an else { return }
        guard !ich.isEmpty, ich != gesperrt else { return }
        db.collection("pres").document(ich).setData(["t": ChatLogik.jetztMs(), "v": v])
    }

    /// Partner der Zweier-Chats beobachten (nur wenn mein Status an ist)
    func beobachten(_ uids: Set<String>) {
        guard FirebaseStart.an else { return }
        wunsch = uids
        let soll = an ? uids.union(offen.map { [$0] } ?? []) : []
        for (u, h) in horcher where !soll.contains(u) { h.remove(); horcher[u] = nil; status[u] = nil }
        for u in soll where horcher[u] == nil && !u.isEmpty {
            horcher[u] = db.collection("pres").document(u).addSnapshotListener { [weak self] d, f in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    // Firestore beendet den Horcher nach einem Fehler (z. B. Status dort gerade aus): Platz freigeben,
                    // sonst bliebe diese Person bis zum Neustart der App ohne Online-Status (Nachtprüfung 25.12.2026)
                    if f != nil { self.horcher[u]?.remove(); self.horcher[u] = nil }
                    if f != nil || d?.exists != true { self.status[u] = nil; return }
                    let x = d?.data() ?? [:]
                    self.status[u] = (t: ChatModell.ms(x["t"]), v: (x["v"] as? Bool) ?? false)
                }
            }
        }
    }

    /// Abmelden/Kontowechsel: nichts vom alten Konto weiter beobachten
    func stoppen() {
        takt?.cancel(); takt = nil
        horcher.values.forEach { $0.remove() }
        horcher = [:]; status = [:]; wunsch = []; ich = ""; offen = nil
    }

    func istOnline(_ u: String) -> Bool {
        guard let s = status[u] else { return false }
        return OnlineStatus.online(t: s.t, sichtbar: s.v, jetzt: jetzt)
    }

    func text(_ u: String) -> String {
        guard let s = status[u] else { return "" }
        return OnlineStatus.text(t: s.t, sichtbar: s.v, jetzt: jetzt)
    }
}

/// Schalter „Lesebestätigungen“ und „Online-Status“ (Web: Konto › Privatsphäre › Chats), gegenseitig
struct ChatPrivatsphaere: View {
    let uid: String
    @State private var fehler: String?
    private var personen: ChatPersonen { ChatModell.shared.personen }

    var body: some View {
        let p = personen.personen[uid]
        Section {
            Toggle("Lesebestätigungen", isOn: Binding(get: { p?.lesen ?? true }, set: { setzen("rd", $0) }))
            Toggle("Online-Status", isOn: Binding(get: { p?.online ?? true }, set: { setzen("on", $0) }))
        } header: {
            Text("Chats")
        } footer: {
            Text(fehler ?? "Gilt gegenseitig: Schaltest du es aus, siehst du es auch bei anderen nicht.")
        }
        .task { personen.beobachten([uid]) }
    }

    private func setzen(_ k: String, _ v: Bool) {
        guard !Beispielschutz.an else { return }
        Firestore.firestore().collection("profiles").document(uid).setData(["pv": [k: v]], merge: true) { f in
            guard f != nil else { return }
            MainActor.assumeIsolated { fehler = "Ändern fehlgeschlagen" }
        }
    }
}

extension View {
    /// Lebenszeichen für den Online-Status, einmal an der App-Wurzel (nach der Anmeldung) anbringen
    func onlineHerzschlag(uid: String) -> some View { modifier(OnlineHerzschlag(uid: uid)) }
}

private struct OnlineHerzschlag: ViewModifier {
    let uid: String
    @Environment(\.scenePhase) private var phase
    private var personen: ChatPersonen { ChatModell.shared.personen }

    func body(content: Content) -> some View {
        let an = personen.personen[uid]?.online ?? true
        content
            .task(id: "\(uid)|\(phase == .active)|\(an)") {
                personen.beobachten([uid])
                Online.shared.sichtbar(phase == .active, uid: uid, an: an)
            }
    }
}
