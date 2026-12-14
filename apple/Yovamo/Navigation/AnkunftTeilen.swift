import SwiftUI
import Observation
import FirebaseFirestore
import YovamoKern

/// Ankunft teilen (Web navShOpen/navShSend/navShTick, Entwurf A 10.12.2026): Chats auswählen (Kreis rechts, mit Suche),
/// geteilt wird erst mit dem Knopf unten. Die Nachricht trägt `eta {n, at, mode, st}` und wird nachgeführt:
/// Ankunftszeit ändert sich um ≥ 2 Min. (höchstens jede Minute), Ankunft = „arr“, Beenden unterwegs = „end“.
/// Geteilt werden nur Ziel und Ankunftszeit, nie der Standort.
@MainActor
@Observable
final class AnkunftTeilen {
    static let shared = AnkunftTeilen()
    private init() {}

    private struct Eintrag { let ref: DocumentReference; var at: Double; var w: Date; var st: String }
    @ObservationIgnored private var an: [String: Eintrag] = [:]
    /// Chats, mit denen gerade geteilt wird
    private(set) var geteilt: Set<String> = []
    var meldung: String?

    private func daten(_ st: String, ziel: String, art: Navigation.Art, eta: Double) -> [String: Any] {
        ["n": String(ziel.prefix(80)), "at": st == "go" ? eta : Date().timeIntervalSince1970 * 1000, "mode": art.rawValue, "st": st]
    }

    private static func zeile(_ st: String, ziel: String, eta: Double) -> String {
        let hm = Date(timeIntervalSince1970: eta / 1000).formatted(date: .omitted, time: .shortened)
        return (st == "arr" ? "Angekommen · " : st == "end" ? "Ankunft teilen beendet · " : "Ankunft \(hm) · ") + ziel
    }

    /// Auswahl übernehmen: neue Chats bekommen eine Nachricht, abgewählte „beendet“
    func uebernehmen(_ auswahl: Set<String>, ziel: String, art: Navigation.Art, eta: Double, angekommen: Bool) {
        let chats = ChatModell.shared
        let ich = chats.ich
        guard !ich.isEmpty, FirebaseStart.an else { meldung = "Teilen geht gerade nicht"; return }
        for cid in geteilt.subtracting(auswahl) {
            if let e = an[cid] { e.ref.updateData(["eta": daten("end", ziel: ziel, art: art, eta: eta)]) }
            an[cid] = nil
        }
        let neu = auswahl.subtracting(geteilt)
        geteilt = auswahl
        if neu.isEmpty { meldung = auswahl.isEmpty ? "Teilen beendet" : nil; return }
        let st = angekommen ? "arr" : "go"
        for cid in neu {
            guard let c = chats.chat(cid) else { continue }
            let jetzt = Date().timeIntervalSince1970 * 1000
            let partner = c.gruppe ? "" : c.partner(ich: ich)
            let cref = chats.db.collection("chats").document(cid)
            let mref = cref.collection("msgs").document()
            let b = chats.db.batch()
            b.setData(ChatSenden.chatFelder(cid: cid, ich: ich, meinName: chats.personen.personen[ich]?.name ?? "", partner: partner,
                                            partnerName: partner.isEmpty ? "" : chats.name(partner), at: Int64(jetzt),
                                            letzteText: Self.zeile(st, ziel: ziel, eta: eta), ort: ""),
                      forDocument: cref, merge: true)
            b.setData(["from": ich, "t": "", "at": Int64(jetzt), "eta": daten(st, ziel: ziel, art: art, eta: eta)], forDocument: mref)
            an[cid] = Eintrag(ref: mref, at: eta, w: Date(), st: st)
            b.commit { [weak self] f in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if f != nil { self.an[cid] = nil; self.geteilt.remove(cid); self.meldung = "Teilen fehlgeschlagen" }
                    else { self.meldung = "Ankunft geteilt" }
                }
            }
        }
    }

    /// Bei jeder neuen Lage: Zeit nachführen, Ankunft melden
    func nachfuehren(ziel: String, art: Navigation.Art, eta: Double, angekommen: Bool) {
        for (cid, e) in an {
            if angekommen {
                if e.st != "arr" { schreiben(cid, "arr", ziel: ziel, art: art, eta: eta) }
            } else if e.st == "go", Date().timeIntervalSince(e.w) > 60, abs(eta - e.at) >= 120_000 {
                schreiben(cid, "go", ziel: ziel, art: art, eta: eta)
            }
        }
    }

    /// Navigation endet: wer noch unterwegs war, bekommt „beendet“ bzw. „angekommen“
    func ende(ziel: String, art: Navigation.Art, eta: Double, angekommen: Bool) {
        for (cid, e) in an where e.st == "go" { schreiben(cid, angekommen ? "arr" : "end", ziel: ziel, art: art, eta: eta) }
        an = [:]; geteilt = []
    }

    private func schreiben(_ cid: String, _ st: String, ziel: String, art: Navigation.Art, eta: Double) {
        guard var e = an[cid] else { return }
        let d = daten(st, ziel: ziel, art: art, eta: eta)
        e.at = d["at"] as? Double ?? eta; e.w = Date(); e.st = st
        an[cid] = e
        e.ref.updateData(["eta": d])
    }
}

/// Bereich „Ankunft teilen“: Suche, Chats mit Kreis zum Auswählen, Hinweis, Knopf unten
struct AnkunftTeilenBlatt: View {
    let reisen: [ReiseKopf]
    @State private var auswahl: Set<String> = AnkunftTeilen.shared.geteilt
    @State private var suche = ""
    @Environment(\.dismiss) private var schliessen
    private var chats: ChatModell { .shared }
    private var nav: NavigationModell { .shared }

    private var liste: [Chat] {
        let q = suche.trimmingCharacters(in: .whitespaces).lowercased()
        return chats.chats.sorted { $0.at > $1.at }.filter { q.isEmpty || chats.titel($0, reisen: reisen).lowercased().contains(q) }
    }

    private var knopf: (String, Bool) {
        let cur = AnkunftTeilen.shared.geteilt
        if auswahl == cur && !cur.isEmpty { return ("Fertig", true) }
        if !auswahl.isEmpty { return ("Mit \(auswahl.count) teilen", true) }
        return cur.isEmpty ? ("Teilen", false) : ("Teilen beenden", true)
    }

    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: "Ankunft teilen", untertitel: nav.fuehrungName + (nav.angekommen ? "" : " · Ankunft \(Date().addingTimeInterval(nav.restSekunden).formatted(date: .omitted, time: .shortened))"))
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(Farbe.leise)
                TextField("Suchen", text: $suche).autocorrectionDisabled().textInputAutocapitalization(.never)
            }
            .padding(.horizontal, 14).frame(height: 40)
            .background(Color(.tertiarySystemFill), in: Capsule())
            .padding(.horizontal, 16).padding(.bottom, 6)
            List {
                if liste.isEmpty {
                    Text(chats.chats.isEmpty ? "Noch keine Chats: Lade Mitreisende ein oder werdet Freunde." : "Niemand gefunden")
                        .foregroundStyle(Farbe.leise)
                }
                ForEach(liste) { c in
                    let an = auswahl.contains(c.id)
                    Button {
                        if an { auswahl.remove(c.id) } else { auswahl.insert(c.id) }
                    } label: {
                        HStack(spacing: 12) {
                            ChatBild(chat: c, ich: chats.ich, personen: chats.personen, groesse: 38)
                            Text(chats.titel(c, reisen: reisen)).font(.system(size: 16)).foregroundStyle(Farbe.text).lineLimit(1)
                            Spacer(minLength: 0)
                            Image(systemName: an ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 22)).foregroundStyle(an ? Farbe.akzent : Farbe.leise)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(an ? .isSelected : [])
                }
                Text("Geteilt werden nur Ziel und Ankunftszeit, nicht dein Standort.")
                    .font(.system(size: 13)).foregroundStyle(Farbe.leise)
                    .listRowSeparator(.hidden)
            }
            .listStyle(.plain)
        }
        .hauptAktionUnten {
            HauptAktion(titel: knopf.0, symbol: "paperplane") {
                if auswahl != AnkunftTeilen.shared.geteilt {
                    AnkunftTeilen.shared.uebernehmen(auswahl, ziel: nav.fuehrungName, art: nav.art,
                                                     eta: nav.ankunftMs, angekommen: nav.angekommen)
                }
                schliessen()
            }
            .disabled(!knopf.1)
        }
        .task { if let u = MitreisendeStandort.shared.uid, !u.isEmpty { chats.starten(uid: u) } }
    }
}
