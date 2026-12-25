import SwiftUI
import FirebaseFirestore
import FirebaseStorage
import YovamoKern

// „Weiterleiten an“ (Ferdinand 25.12.2026, Messenger-Punkte 4 und 5), gleich wie Web 08m-chat-auswahl.js (chFwdOpen/chFwdIn/chFwdGo):
// bis zu 10 Chats, Gruppen und Freunde zugleich, Senden unten über die volle Breite; auch Kontakt, PDF (Datei wird in den
// Ziel-Chat kopiert, nur dessen Mitglieder dürfen sie dort lesen) und Reise „Nur ansehen“.

/// Bereich von unten: Suche, Letzte Chats, Freunde ohne Chat; Mehrfachauswahl
struct WeiterleitenWahl: View {
    let modell: ChatModell
    var reisen: [ReiseKopf] = []
    /// mehrere aus der Auswahl: „N Nachrichten weiterleiten an“
    var titel = "Weiterleiten an"
    /// gewählte Ziel-Chats in der Reihenfolge des Antippens
    let senden: ([String]) -> Void
    @Environment(\.dismiss) private var schliessen
    @State private var suche = ""
    @State private var gewaehlt: [String] = []
    @State private var zuViele = false
    private var freunde: FreundeModell { .shared }

    var body: some View {
        let z = ChatTeilen.weiterleitZiele(chats: modell.chats, freunde: freunde.kreis.freunde, ich: modell.ich, suche: suche,
                                           gesperrt: { Sicherheit.shared.istBlockiert($0) }, anfrage: { modell.offeneAnfrage($0) },
                                           titel: { modell.titel($0, reisen: reisen) }, name: { modell.name($0) })
        NavigationStack {
            List {
                if z.chats.isEmpty && z.freunde.isEmpty {
                    Text(suche.trimmingCharacters(in: .whitespaces).isEmpty ? "Werdet zuerst Freunde (Freundschaftsanfrage)." : "Keine Treffer.")
                        .foregroundStyle(Farbe.leise)
                }
                if !z.chats.isEmpty {
                    Section("Letzte Chats") {
                        ForEach(z.chats) { c in
                            zeile(c.id, modell.titel(c, reisen: reisen), mitglieder(c)) {
                                ChatBild(chat: c, ich: modell.ich, personen: modell.personen, groesse: 38)
                            }
                        }
                    }
                }
                if !z.freunde.isEmpty {
                    Section("Freunde") {
                        ForEach(z.freunde, id: \.self) { u in
                            zeile(ChatKennung.zweier(modell.ich, u), modell.name(u), nil) {
                                PersonBild(uid: u, personen: modell.personen, name: modell.name(u), groesse: 38)
                            }
                        }
                    }
                }
            }
            .searchable(text: $suche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Personen und Gruppen")
            .navigationTitle(titel)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }.tint(Farbe.text)
                }
            }
            .hauptAktionUnten {
                HauptAktion(titel: gewaehlt.count > 1 ? "An \(gewaehlt.count) Chats senden" : "Senden") {
                    let ziele = gewaehlt
                    schliessen()
                    senden(ziele)
                }
                .disabled(gewaehlt.isEmpty)
                .accessibilityIdentifier("chat-weiterleiten-senden")
            }
            .alert("Höchstens \(ChatTeilen.weiterleitenMax) Chats auf einmal", isPresented: $zuViele) { Button("OK", role: .cancel) {} }
        }
        .bereich()
        .task { freunde.starten(uid: modell.ich) }
        .onChange(of: freunde.kreis.freunde, initial: true) { modell.personen.beobachten(freunde.kreis.freunde) }
    }

    private func mitglieder(_ c: Chat) -> String? {
        guard c.gruppe else { return nil }
        let n = c.mitglieder.filter { $0 != modell.ich }.map { modell.name($0) }.joined(separator: ", ")
        return n.isEmpty ? nil : n
    }

    private func zeile<B: View>(_ cid: String, _ name: String, _ unter: String?, @ViewBuilder bild: () -> B) -> some View {
        let an = gewaehlt.contains(cid)
        return Button { umschalten(cid) } label: {
            HStack(spacing: 12) {
                bild()
                VStack(alignment: .leading, spacing: 1) {
                    Text(name).foregroundStyle(Farbe.text).lineLimit(1)
                    if let unter { Text(unter).font(.caption).foregroundStyle(Farbe.leise).lineLimit(1) }
                }
                Spacer(minLength: 8)
                Image(systemName: an ? "checkmark.circle.fill" : "circle")
                    .font(.title3.weight(.light))
                    .foregroundStyle(an ? Farbe.akzent : Farbe.leise)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(an ? .isSelected : [])
        .accessibilityIdentifier("chat-weiterleiten-ziel")
    }

    private func umschalten(_ cid: String) {
        if let i = gewaehlt.firstIndex(of: cid) { gewaehlt.remove(at: i); return }
        guard gewaehlt.count < ChatTeilen.weiterleitenMax else { zuViele = true; return }
        gewaehlt.append(cid)
    }
}

extension ChatModell {
    /// An alle Ziele nacheinander (nicht alle Fotos gleichzeitig hochladen); scheitert ein Chat, gehen die übrigen trotzdem raus
    /// und die Meldung nennt ihn. `nur`: einzelne Fotos des Albums (Fotoansicht)
    func weiterleiten(_ ms: [ChatNachricht], aus quelle: String, an ziele: [String], reisen: [ReiseKopf], nur: [AlbumBild]? = nil) {
        guard !ms.isEmpty, !ziele.isEmpty else { return }
        Task {
            let beginn = Date()
            var fehler: [String] = []
            for z in ziele {
                do {
                    for m in ms where ChatLoeschen.weiterleitbar(m) {
                        if !m.album.isEmpty { try await fotosWeiterleiten(m, aus: quelle, in: z, nur: nur) }
                        else if m.dokument != nil { try await dokumentWeiterleiten(m, aus: quelle, in: z) }
                        else { try await inhaltWeiterleiten(m, in: z) }
                    }
                } catch { fehler.append(zielName(z, reisen)) }
            }
            // erst den Bereich schließen lassen, dann melden
            let rest = 0.5 - Date().timeIntervalSince(beginn)
            if rest > 0 { try? await Task.sleep(for: .seconds(rest)) }
            hinweis = ChatTeilen.weiterleitMeldung(nachrichten: ms.count, ziele: ziele.map { zielName($0, reisen) }, fehler: fehler)
        }
    }

    private func zielName(_ cid: String, _ reisen: [ReiseKopf]) -> String {
        if let c = chat(cid) { return titel(c, reisen: reisen) }
        return name(zielPartner(cid))
    }

    /// Die andere Person eines Zweier-Chats, auch wenn es ihn noch nicht gibt; Gruppe = leer
    private func zielPartner(_ cid: String) -> String {
        if ChatKennung.istGruppe(cid) || chat(cid)?.gruppe == true { return "" }
        if let c = chat(cid) { return c.partner(ich: ich) }
        return freundZu(cid)
    }
    private func freundZu(_ cid: String) -> String {
        FreundeModell.shared.kreis.freunde.first { ChatKennung.zweier(ich, $0) == cid } ?? ""
    }

    /// Chat-Dokument des Ziels: Gruppen bekommen nur die letzte Nachricht, Zweier-Chats werden bei Bedarf angelegt
    func zielFelder(_ cid: String, at: Int64, text: String, ort: String, foto: Bool = false) -> [String: Any] {
        let p = zielPartner(cid)
        return ChatSenden.chatFelder(cid: cid, ich: ich, meinName: personen.personen[ich]?.name ?? "", partner: p,
                                     partnerName: p.isEmpty ? "" : name(p), at: at, letzteText: text, ort: ort, foto: foto)
    }

    /// Text, Ort, Reisefoto, Tag, Kontakt, Reise (`chFwdMsg`)
    private func inhaltWeiterleiten(_ m: ChatNachricht, in cid: String) async throws {
        try Beispielschutz.pruefen()
        guard !ich.isEmpty, let w = ChatTeilen.weiterleitung(m) else { throw NSError(domain: "Chat", code: 2) }
        let at = ChatLogik.jetztMs()
        var n = w.nachricht
        n["from"] = ich; n["at"] = at
        try await zielSchreiben(cid, n, zielFelder(cid, at: at, text: m.text, ort: w.ort, foto: m.foto != nil))
    }

    /// PDF: Datei nach `chats/{ziel}/docs/{id}` kopieren (by = eigene uid), dann die Nachricht; scheitert sie, Kopie wieder weg
    private func dokumentWeiterleiten(_ m: ChatNachricht, aus quelle: String, in ziel: String) async throws {
        try Beispielschutz.pruefen()
        guard !ich.isEmpty, let d = m.dokument else { throw NSError(domain: "Chat", code: 2) }
        let daten = try await Storage.storage().reference(withPath: "chats/\(quelle)/docs/\(d.id)").data(maxSize: 10 * 1024 * 1024)
        let id = ChatTeilen.dokumentId(jetzt: ChatLogik.jetztMs())
        let pfad = "chats/\(ziel)/docs/\(id)"
        try await Self.hochladen(pfad, daten, ich: ich, typ: "application/pdf")
        do {
            let at = ChatLogik.jetztMs()
            var n = ChatTeilen.dokument(id: id, name: d.name, groesse: daten.count)
            n["t"] = m.text; n["fwd"] = true; n["from"] = ich; n["at"] = at
            try await zielSchreiben(ziel, n, zielFelder(ziel, at: at, text: m.text, ort: ChatTeilen.dokumentLetzte(d.name)))
        } catch {
            try? await Storage.storage().reference(withPath: pfad).delete()
            throw error
        }
    }

    private func zielSchreiben(_ cid: String, _ nachricht: [String: Any], _ felder: [String: Any]) async throws {
        try Beispielschutz.pruefen()
        let c = db.collection("chats").document(cid)
        let b = db.batch()
        b.setData(felder, forDocument: c, merge: true)
        b.setData(nachricht, forDocument: c.collection("msgs").document())
        try await b.commit()
    }
}
