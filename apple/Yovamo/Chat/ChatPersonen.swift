import SwiftUI
import UIKit
import Observation
import FirebaseFirestore
import YovamoKern

/// Namen und Profilbilder der Personen im Chat, live wie `pfWatch` in der Web-App (08e-profil-live.js):
/// `profiles/{uid}` wird nur beobachtet, solange die Person in einem Chat vorkommt.
/// Später auf den gemeinsamen Profil-Lader des Profil-Threads umstellen.
@Observable
final class ChatPersonen {
    struct Person: Equatable {
        var name = ""
        var bild: UIImage?
        var geloescht = false
        /// Lesebestätigungen an (`pv.rd` != false)
        var lesen = true
        /// Online-Status zeigen (`pv.on`, Standard an)
        var online = true
    }

    private(set) var personen: [String: Person] = [:]
    @ObservationIgnored private var horcher: [String: ListenerRegistration] = [:]
    @ObservationIgnored private var bildText: [String: String] = [:]

    func beobachten(_ uids: some Sequence<String>) {
        guard FirebaseStart.an else { return }
        for u in uids where Kennung.gueltig(u) && horcher[u] == nil {
            horcher[u] = Firestore.firestore().collection("profiles").document(u).addSnapshotListener { [weak self] d, f in
                MainActor.assumeIsolated {
                    // Fehler: Name und Bild behalten (vorher wurden sie gelöscht, die Person hieß „Freund“), Horcher freigeben
                    if f != nil { self?.horcher[u]?.remove(); self?.horcher[u] = nil; return }
                    self?.uebernehmen(u, d?.data())
                }
            }
        }
    }

    private func uebernehmen(_ u: String, _ felder: [String: Any]?) {
        var p = personen[u] ?? Person()
        let f = felder ?? [:]
        p.name = (f["name"] as? String) ?? ""
        p.geloescht = (f["deleted"] as? Bool) ?? false
        p.lesen = ((f["pv"] as? [String: Any])?["rd"] as? Bool) != false
        p.online = ((f["pv"] as? [String: Any])?["on"] as? Bool) != false
        // wie Profil(felder:): neues Profilbild in Storage (`photoSt`) hat Vorrang vor altem Base64 (`photo`)
        let st = (f["photoSt"] as? String) ?? ""
        let foto = st.hasPrefix("st:") ? st : ((f["photo"] as? String) ?? "")
        let neuesBild = bildText[u] != foto
        if neuesBild {
            bildText[u] = foto
            if foto.isEmpty { p.bild = nil }
        }
        if personen[u] != p { personen[u] = p }
        // Entpacken im Hintergrund über den gemeinsamen Foto-Lader (Gerätespeicher, Storage über die Regeln) –
        // vorher lief Base64 + Verkleinern für jedes Profil auf dem Haupt-Thread (Fehlerprotokoll 16.12.2026)
        guard neuesBild, !foto.isEmpty else { return }
        Task { [weak self] in
            let b = await FotoLader.shared.bild(.daten(foto), kante: 48)
            guard let self, self.bildText[u] == foto, var q = self.personen[u] else { return }
            q.bild = b
            if self.personen[u] != q { self.personen[u] = q }
        }
    }

    /// Bildvergleich (Vorschau): Namen ohne Firebase
    func vorschau(_ namen: [String: String]) {
        for (u, n) in namen { personen[u] = Person(name: n) }
    }

    func stoppen() {
        horcher.values.forEach { $0.remove() }
        horcher = [:]
        personen = [:]
        bildText = [:]
    }

    /// Name: Profil, sonst Name aus dem Chat-Dokument, sonst „Freund“ (`chName`)
    func name(_ u: String, chats: [Chat] = []) -> String {
        if let n = personen[u]?.name, !n.isEmpty { return n }
        for c in chats { if let n = c.namen[u] { return n } }
        if personen[u]?.geloescht == true { return "Gelöschter Nutzer" }
        return "Freund"
    }
}

/// Rundes Profilbild; ohne Bild ein Buchstabe auf festem, gedämpftem Farbton je Person (`chHue`)
struct PersonBild: View {
    let uid: String
    let personen: ChatPersonen
    var name: String = ""
    var groesse: CGFloat = 52

    var body: some View {
        Group {
            if let b = personen.personen[uid]?.bild {
                Image(uiImage: b).resizable().scaledToFill()
            } else {
                ZStack {
                    // Verlauf wie die Web-App (.ch-av.init: linear-gradient 155deg, hsl(h 28% 66%) → hsl(h 25% 50%)),
                    // gleiche Farben wie der gemeinsame ProfilBild (Profil-Thread)
                    Circle().fill(LinearGradient(colors: [ProfilBild.ton(uid, s: 0.28, l: 0.66), ProfilBild.ton(uid, s: 0.25, l: 0.50)],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                    Text(String((name.isEmpty ? "?" : name).prefix(1)).uppercased())
                        .font(.system(size: groesse * 0.4, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: groesse, height: groesse)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }

    /// wie chHue: FNV-1a über die uid, goldener Winkel (gerundet wie die Web-App)
    static func ton(_ u: String) -> Double { ProfilBild.farbton(u) / 360 }
}

/// Bild eines Chats: eigenes Gruppenbild (25.12.2026, GruppenBild.swift), sonst Reisechat = Koffer, Gruppe = zwei Profilbilder versetzt, sonst die andere Person (`chGrpAv`)
struct ChatBild: View {
    let chat: Chat
    let ich: String
    let personen: ChatPersonen
    var groesse: CGFloat = 52

    var body: some View {
        if chat.bild.isEmpty {
            ohneBild
        } else {
            GruppenBild(cid: chat.id, pic: chat.bild, groesse: groesse) { ohneBild }
        }
    }

    @ViewBuilder private var ohneBild: some View {
        if chat.istReisechat {
            symbolKreis("suitcase")
        } else if chat.gruppe {
            let us = Array(chat.mitglieder.filter { $0 != ich }.prefix(2))
            if us.count < 2 {
                symbolKreis("person.2")
            } else {
                ZStack(alignment: .topLeading) {
                    PersonBild(uid: us[0], personen: personen, name: personen.name(us[0]), groesse: groesse * 0.68)
                    PersonBild(uid: us[1], personen: personen, name: personen.name(us[1]), groesse: groesse * 0.68)
                        .overlay(Circle().stroke(Color(uiColor: .systemBackground), lineWidth: 2))
                        .offset(x: groesse * 0.32, y: groesse * 0.32)
                }
                .frame(width: groesse, height: groesse, alignment: .topLeading)
            }
        } else {
            let u = chat.partner(ich: ich)
            PersonBild(uid: u, personen: personen, name: personen.name(u, chats: [chat]), groesse: groesse)
        }
    }

    private func symbolKreis(_ s: String) -> some View {
        ZStack {
            Circle().fill(Farbe.feld)
            Image(systemName: s)
                .font(.system(size: groesse * 0.4, weight: .light))
                .foregroundStyle(Farbe.leise)
        }
        .frame(width: groesse, height: groesse)
        .accessibilityHidden(true)
    }
}
