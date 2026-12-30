import SwiftUI
import UIKit
import YovamoKern

// Zuständig: Thread „Neuer Chat von unten wie WhatsApp“ (19.12.2026, Zweig iphone/neuer-chat).
/// „+“ in der Chat-Übersicht wie die Web-App (08o-neuer-chat.js, Ferdinand 19.12.2026, Vorbild WhatsApp IMG_3542/IMG_3543):
/// Bereich von unten fast im Vollbild (nur hoch), × rechts, Suche über die volle Breite, „Neue Gruppe“, „Neue Freunde“
/// (5 zuletzt hinzugefügte), „Meine Freunde“ A–Z mit Buchstaben-Index rechts (iOS 26 `sectionIndexLabel`).
/// „Neue Gruppe“ schiebt sich von rechts im selben Bereich herein (Stapel): × links, „Mitglieder hinzufügen n/31“, „Weiter“ rechts
/// (Apple HIG „Sheets“: mehrere Schritte), Zuletzt kontaktiert, Freundesgruppen (Ferdinand 19.12.: eigener Abschnitt), alle Freunde A–Z
/// mit Auswahlkreis. „Weiter“ → „Neue Gruppe“ (Name, Mitglieder, „Erstellen“).
enum NeuerChatSchritt: Hashable { case mitglieder, name }

struct NeuerChatBlatt: View {
    let modell: ChatModell
    /// geöffnet werden soll diese Chat-ID
    let oeffnen: (String) -> Void
    @Environment(\.dismiss) private var schliessen
    @State private var pfad: [NeuerChatSchritt] = []
    @State private var suche = ""
    @State private var gewaehlt: [String] = []
    @State private var gruppenName = ""
    @State private var hinweis: String?
    private var freunde: FreundeModell { .shared }

    private var meineFreunde: [String] {
        freunde.kreis.freunde.filter { $0 != modell.ich && !Sicherheit.shared.istBlockiert($0) }
    }

    var body: some View {
        NavigationStack(path: $pfad) {
            liste
                .searchable(text: $suche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Name oder @Benutzername")
                .navigationTitle("Neuer Chat")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }
                            .tint(Farbe.text)
                            .accessibilityLabel("Schließen")
                    }
                }
                .navigationDestination(for: NeuerChatSchritt.self) { s in
                    switch s {
                    case .mitglieder:
                        MitgliederHinzufuegen(modell: modell, gewaehlt: $gewaehlt, zurueck: { if !pfad.isEmpty { pfad.removeLast() } },
                                              weiter: { pfad.append(.name) })
                    case .name:
                        GruppeBenennen(modell: modell, gewaehlt: gewaehlt, name: $gruppenName) { cid in schliessen(); oeffnen(cid) }
                    }
                }
        }
        .bereich(nurHoch: true)
        .alert(hinweis ?? "", isPresented: Binding(get: { hinweis != nil }, set: { if !$0 { hinweis = nil } })) {
            Button("OK", role: .cancel) {}
        }
        .task { freunde.starten(uid: modell.ich) }
        .onChange(of: freunde.kreis.freunde, initial: true) { modell.personen.beobachten(freunde.kreis.freunde) }
    }

    @ViewBuilder private var liste: some View {
        let alle = meineFreunde
        let q = suche.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "@", with: "")
        List {
            if q.isEmpty {
                Section {
                    Button {
                        if alle.count < 2 { hinweis = "Für eine Gruppe brauchst du mindestens zwei Freunde"; return }
                        gewaehlt = []; gruppenName = ""; pfad.append(.mitglieder)
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "person.2").fein(19).foregroundStyle(Farbe.akzent)
                                .frame(width: 40, height: 40).background(Farbe.feld, in: Circle())
                            Text("Neue Gruppe").foregroundStyle(Farbe.text)
                        }
                    }
                }
                if !freunde.bereit {
                    Section { ProgressView() }
                } else if alle.isEmpty {
                    Section {
                        Text("Du hast noch keine Freunde. Chatten kannst du mit Freunden und mit Creatorn, die Nachrichten von allen erlauben.")
                            .foregroundStyle(Farbe.leise)
                    }
                } else {
                    Section("Neue Freunde") {
                        ForEach(NeuerChatListe.neueFreunde(alle, seit: freunde.seit), id: \.self) { u in
                            zeile(u, unter: seitText(freunde.seit[u])) { oeffne(u) }
                        }
                    }
                    let abschnitte = NeuerChatListe.abschnitte(alle, name: modell.name)
                    ForEach(abschnitte, id: \.self) { a in
                        let erster = a == abschnitte.first
                        Section {
                            ForEach(a.uids, id: \.self) { u in zeile(u) { oeffne(u) } }
                        } header: {
                            // Überschrift „Meine Freunde“ über dem ersten Buchstaben (wie Web)
                            VStack(alignment: .leading, spacing: 10) {
                                if erster { Text("Meine Freunde") }
                                Text(a.buchstabe)
                            }
                        }
                        .sectionIndexLabel(Text(a.buchstabe))
                    }
                }
            } else {
                treffer(q, alle: alle)
            }
        }
        .listSectionIndexVisibility(q.isEmpty ? .visible : .hidden)
        .tint(Farbe.akzent)
    }

    /// Suche: Freunde, abonnierte Creator, Gruppen-Chats, weitere Chatpartner (Web ncRes1)
    @ViewBuilder private func treffer(_ q: String, alle: [String]) -> some View {
        let fr = Set(alle)
        let hf = NeuerChatListe.sortiert(alle.filter { ChatLogik.passt(modell.name($0), suche: q) }, name: modell.name)
        let ab = AboModell.shared.abos.creator.filter { $0 != modell.ich && !fr.contains($0) && !Sicherheit.shared.istBlockiert($0) && ChatLogik.passt(modell.name($0), suche: q) }
        let gs = modell.chats.filter { c in c.gruppe && (ChatLogik.passt(c.name, suche: q) || c.mitglieder.contains { $0 != modell.ich && ChatLogik.passt(modell.name($0), suche: q) }) }.prefix(20)
        let weitere: [String] = {
            var L: [String] = []
            for c in modell.chats where !c.gruppe {
                let u = c.partner(ich: modell.ich)
                if !u.isEmpty && !fr.contains(u) && !ab.contains(u) && !L.contains(u) && !Sicherheit.shared.istBlockiert(u) && ChatLogik.passt(modell.name(u), suche: q) { L.append(u) }
            }
            return L
        }()
        if !hf.isEmpty { Section("Freunde") { ForEach(hf, id: \.self) { u in zeile(u) { oeffne(u) } } } }
        if !ab.isEmpty { Section("Abonniert") { ForEach(ab, id: \.self) { u in zeile(u, unter: "Creator") { oeffne(u) } } } }
        if !gs.isEmpty {
            Section("Gruppen") {
                ForEach(Array(gs)) { c in
                    Button { schliessen(); oeffnen(c.id) } label: {
                        HStack(spacing: 12) {
                            ChatBild(chat: c, ich: modell.ich, personen: modell.personen, groesse: 40)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(modell.titel(c, reisen: [])).foregroundStyle(Farbe.text).lineLimit(1)
                                Text(c.mitglieder.filter { $0 != modell.ich }.map { modell.name($0) }.joined(separator: ", "))
                                    .font(.caption).foregroundStyle(Farbe.leise).lineLimit(1)
                            }
                        }
                    }
                }
            }
        }
        if !weitere.isEmpty { Section("Weitere Chats") { ForEach(weitere, id: \.self) { u in zeile(u) { oeffne(u) } } } }
        if hf.isEmpty && ab.isEmpty && gs.isEmpty && weitere.isEmpty {
            Text("Niemand mit diesem Namen gefunden.").foregroundStyle(Farbe.leise)
        }
    }

    private func zeile(_ u: String, unter: String? = nil, tipp: @escaping () -> Void) -> some View {
        Button(action: tipp) {
            HStack(spacing: 12) {
                PersonBild(uid: u, personen: modell.personen, name: modell.name(u), groesse: 40)
                VStack(alignment: .leading, spacing: 1) {
                    Text(modell.name(u)).foregroundStyle(Farbe.text).lineLimit(1)
                    if let unter, !unter.isEmpty { Text(unter).font(.caption).foregroundStyle(Farbe.leise) }
                }
            }
            .contentShape(Rectangle())
        }
    }

    private func seitText(_ ms: Double?) -> String? {
        guard let ms, ms > 0 else { return nil }
        let f = DateFormatter(); f.locale = Locale(identifier: "de_DE"); f.setLocalizedDateFormatFromTemplate("d MMM")
        return "Freund seit " + f.string(from: Date(timeIntervalSince1970: ms / 1000))
    }

    /// Freunde und bestehende Chats sofort; andere nur, wenn sie Nachrichten von allen erlauben (Web canMsg, Server prüft dasselbe)
    private func oeffne(_ u: String) {
        let cid = ChatKennung.zweier(modell.ich, u)
        let ok = freunde.kreis.freunde.contains(u) || modell.chat(cid) != nil || ProfilLader.shared.profil(u)?.kontakt["msg"] == "a"
        guard ok else {
            ProfilLader.shared.beobachten(u)
            hinweis = "Chatten könnt ihr, sobald ihr befreundet seid."
            return
        }
        schliessen()
        oeffnen(cid)
    }
}

/// Schritt 2: Mitglieder hinzufügen (von rechts, × links = zurück, „Weiter“ rechts)
private struct MitgliederHinzufuegen: View {
    let modell: ChatModell
    @Binding var gewaehlt: [String]
    let zurueck: () -> Void
    let weiter: () -> Void
    @State private var suche = ""
    private var freunde: FreundeModell { .shared }
    private var freundesgruppen: [Freundesgruppe] {
        let f = Set(freunde.kreis.freunde)
        return AnkuendigenModell.shared.gruppen.compactMap { g in
            let m = g.mitglieder.filter { f.contains($0) }
            return m.isEmpty ? nil : Freundesgruppe(id: g.id, name: g.name, mitglieder: m)
        }
    }

    var body: some View {
        let alle = freunde.kreis.freunde.filter { $0 != modell.ich && !Sicherheit.shared.istBlockiert($0) }
        let q = suche.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "@", with: "")
        List {
            if !gewaehlt.isEmpty {
                Section {
                    ScrollViewReader { sp in
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 14) {
                                ForEach(gewaehlt, id: \.self) { u in
                                    Button { umschalten(u) } label: {
                                        VStack(spacing: 4) {
                                            PersonBild(uid: u, personen: modell.personen, name: modell.name(u), groesse: 44)
                                                .overlay(alignment: .topTrailing) {
                                                    Image(systemName: "xmark.circle.fill").symbolRenderingMode(.palette)
                                                        .foregroundStyle(Farbe.leise, Color.white)
                                                }
                                            Text(modell.name(u)).font(.caption2).lineLimit(1).frame(width: 56)
                                        }
                                    }
                                    .buttonStyle(FlaechenStil())
                                    .id(u)
                                    .accessibilityLabel("\(modell.name(u)) entfernen")
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        .scrollGrundAus()
                        .onChange(of: gewaehlt.count) { if let l = gewaehlt.last { withAnimation { sp.scrollTo(l, anchor: .trailing) } } }
                    }
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
            }
            if !q.isEmpty {
                let h = NeuerChatListe.sortiert(alle.filter { ChatLogik.passt(modell.name($0), suche: q) }, name: modell.name)
                Section {
                    if h.isEmpty { Text("Kein Freund mit diesem Namen.").foregroundStyle(Farbe.leise) }
                    ForEach(h, id: \.self) { u in wahlZeile(u) }
                }
            } else {
                let zl = NeuerChatListe.zuletzt(modell.chats, ich: modell.ich, freunde: Set(alle))
                if !zl.isEmpty {
                    Section("Zuletzt kontaktiert") { ForEach(zl, id: \.self) { u in wahlZeile(u) } }
                }
                if !freundesgruppen.isEmpty {
                    Section("Freundesgruppen") { ForEach(freundesgruppen) { g in gruppenZeile(g) } }
                }
                ForEach(NeuerChatListe.abschnitte(alle, name: modell.name), id: \.self) { a in
                    Section(a.buchstabe) { ForEach(a.uids, id: \.self) { u in wahlZeile(u) } }
                        .sectionIndexLabel(Text(a.buchstabe))
                }
            }
        }
        .listSectionIndexVisibility(q.isEmpty ? .visible : .hidden)
        .tint(Farbe.akzent)
        .searchable(text: $suche, placement: .navigationBarDrawer(displayMode: .always), prompt: "Name oder @Benutzername")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .background(ZurueckWischenAn())
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(role: .close) { zurueck() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }
                    .tint(Farbe.text)
                    .accessibilityLabel("Schließen")
            }
            ToolbarItem(placement: .principal) {
                VStack(spacing: 1) {
                    Text("Mitglieder hinzufügen").font(.headline)
                    Text("\(gewaehlt.count)/\(ChatGruppen.mitgliederMax - 1)").font(.caption).foregroundStyle(Farbe.leise).monospacedDigit()
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Weiter") { weiter() }
                    .buttonStyle(.glassProminent)
                    .disabled(gewaehlt.count < 2 || gewaehlt.count >= ChatGruppen.mitgliederMax)
            }
        }
    }

    private func wahlZeile(_ u: String) -> some View {
        let an = gewaehlt.contains(u)
        return Button { umschalten(u) } label: {
            HStack(spacing: 12) {
                PersonBild(uid: u, personen: modell.personen, name: modell.name(u), groesse: 40)
                Text(modell.name(u)).foregroundStyle(Farbe.text).lineLimit(1)
                Spacer()
                kreis(an)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(an ? .isSelected : [])
    }

    private func gruppenZeile(_ g: Freundesgruppe) -> some View {
        let an = g.mitglieder.allSatisfy { gewaehlt.contains($0) }
        return Button {
            withAnimation(.smooth(duration: 0.3)) {
                if an { gewaehlt.removeAll { g.mitglieder.contains($0) } }
                else { for u in g.mitglieder where !gewaehlt.contains(u) && gewaehlt.count < ChatGruppen.mitgliederMax - 1 { gewaehlt.append(u) } }
            }
        } label: {
            HStack(spacing: 12) {
                ZStack(alignment: .bottomTrailing) {
                    PersonBild(uid: g.mitglieder[0], personen: modell.personen, name: modell.name(g.mitglieder[0]), groesse: 40)
                    if g.mitglieder.count > 1 {
                        Text("+\(g.mitglieder.count - 1)").font(.caption2.weight(.semibold))
                            .padding(3).background(Farbe.feld, in: .circle).offset(x: 6, y: 4)
                    }
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(g.name).foregroundStyle(Farbe.text)
                    Text(g.mitglieder.map { modell.name($0) }.joined(separator: ", ")).font(.caption).foregroundStyle(Farbe.leise).lineLimit(1)
                }
                Spacer()
                kreis(an)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(an ? .isSelected : [])
    }

    /// Auswahlkreis rechts: leer grau, gewählt Akzent-Glas mit weißem Haken (Designsprache)
    private func kreis(_ an: Bool) -> some View {
        ZStack {
            if an {
                Image(systemName: "checkmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(Farbe.aufAkzent)
            }
        }
        .frame(width: 24, height: 24)
        .akzentWahl(an, sonst: .clear, in: Circle())
        .overlay { if !an { Circle().strokeBorder(Farbe.leise.opacity(0.7), lineWidth: 1.5) } }
    }

    private func umschalten(_ u: String) {
        withAnimation(.smooth(duration: 0.3)) {
            if let i = gewaehlt.firstIndex(of: u) { gewaehlt.remove(at: i) }
            else if gewaehlt.count < ChatGruppen.mitgliederMax - 1 { gewaehlt.append(u) }
        }
    }
}

/// Schritt 3: Neue Gruppe benennen und erstellen (‹ links, „Erstellen“ rechts)
private struct GruppeBenennen: View {
    let modell: ChatModell
    let gewaehlt: [String]
    @Binding var name: String
    let fertig: (String) -> Void
    @State private var laeuft = false
    @State private var fehler: String?

    var body: some View {
        List {
            Section {
                TextField("Gruppenname (optional)", text: $name)
                    .onChange(of: name) { if name.count > ChatGruppen.nameMax { name = String(name.prefix(ChatGruppen.nameMax)) } }
            } footer: {
                if let fehler { Text(fehler).foregroundStyle(Farbe.loeschen) }
            }
            Section("Mitglieder: \(gewaehlt.count)") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 68), spacing: 8)], spacing: 14) {
                    ForEach(gewaehlt, id: \.self) { u in
                        VStack(spacing: 5) {
                            PersonBild(uid: u, personen: modell.personen, name: modell.name(u), groesse: 52)
                            Text(modell.name(u)).font(.caption).lineLimit(1)
                        }
                    }
                }
                .padding(.vertical, 6)
            }
        }
        .navigationTitle("Neue Gruppe")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Erstellen") { erstellen() }
                    .buttonStyle(.glassProminent)
                    .disabled(laeuft || gewaehlt.count < 2)
            }
        }
    }

    private func erstellen() {
        laeuft = true
        fehler = nil
        Task {
            do { fertig(try await modell.gruppeErstellen(auswahl: gewaehlt, name: name)) }
            catch { laeuft = false; fehler = ChatModell.fehlerText(error, "Gruppe nicht erstellt") }
        }
    }
}

/// Zurückwischen vom linken Rand bleibt an, auch wenn die Zurück-Taste durch × ersetzt ist (BEWEGUNG Block 3 Nr. 2):
/// `navigationBarBackButtonHidden` schaltet sonst Apples Wischgeste ab.
private struct ZurueckWischenAn: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Halter { Halter() }
    func updateUIViewController(_ vc: Halter, context: Context) {}

    final class Halter: UIViewController, UIGestureRecognizerDelegate {
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            guard let g = navigationController?.interactivePopGestureRecognizer else { return }
            g.isEnabled = true
            g.delegate = self
        }
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool { (navigationController?.viewControllers.count ?? 0) > 1 }
    }
}
