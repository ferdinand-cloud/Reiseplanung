import SwiftUI
import UIKit
import YovamoKern

// „Freunde auf der Karte“ und zweite Seite „Mein Standort teilen“ (Web: frlMainHtml/frlPageHtml, Entscheidungen 08.12.2026).
// Bereich von unten, Titel mittig, × rechts, Hauptaktion unten volle Breite.

struct FreundeEinstellungen: View {
    @Environment(\.dismiss) private var schliessen
    private var m: FreundeStandort { .shared }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle("Freunde zeigen", isOn: Binding(get: { m.einstellung.zeigen }, set: { v in Task { await m.zeigen(v) } }))
                } footer: {
                    if !m.aktiv { Text("Freunde siehst du nur, solange du selbst deinen Standort teilst.") }
                }
                if m.aktiv {
                    let vis = m.sichtbar(alle: true).sorted { ProfilLader.shared.name($0.uid).localizedCompare(ProfilLader.shared.name($1.uid)) == .orderedAscending }
                    Section {
                        if vis.isEmpty {
                            Text("Gerade teilt noch niemand seinen Standort mit dir.").foregroundStyle(Farbe.leise)
                        }
                        ForEach(vis) { v in
                            let an = !m.einstellung.ausgeblendet.contains(v.uid)
                            Button { Task { await m.ausblenden(v.uid) } } label: {
                                HStack(spacing: 12) {
                                    ProfilBild(uid: v.uid, groesse: 38)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(ProfilLader.shared.name(v.uid)).foregroundStyle(Farbe.text)
                                        Text([v.stadt, StandortLogik.vorZeit(v.um, jetzt: Date().timeIntervalSince1970 * 1000)]
                                                .filter { !$0.isEmpty }.joined(separator: " · "))
                                            .font(.system(size: 13)).foregroundStyle(Farbe.leise)
                                    }
                                    Spacer()
                                    // Web .frl-ck: gefüllter Akzentkreis mit Haken, aus = leerer Ring
                                    Image(systemName: an ? "checkmark.circle.fill" : "circle")
                                        .font(.system(size: 24, weight: an ? .regular : .ultraLight))
                                        .symbolRenderingMode(.palette)
                                        .foregroundStyle(an ? .white : Farbe.leise, an ? Farbe.akzent : Farbe.leise)
                                }
                            }
                            .accessibilityAddTraits(an ? .isSelected : [])
                        }
                    } header: {
                        Text("Wen du auf der Karte siehst")
                    } footer: {
                        Text("Ändert nur, was du siehst. Ob jemand dich sieht, stellst du unten ein.")
                    }
                }
                Section {
                    NavigationLink {
                        StandortTeilenSeite(schliessen: { schliessen() })
                    } label: {
                        HStack(spacing: 12) {
                            // Web .frl-ic: Auge in grauem Kreis
                            Image(systemName: "eye").fein(17)
                                .foregroundStyle(Farbe.leise)
                                .frame(width: 36, height: 36)
                                .background(Farbe.feld, in: Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Mein Standort teilen").foregroundStyle(Farbe.text)
                                Text(m.zusammenfassung()).font(.system(size: 13)).foregroundStyle(Farbe.leise)
                            }
                        }
                    }
                }
            }
            // Web: Inseln dicht unter dem Titel
            .listSectionSpacing(.compact)
            .contentMargins(.top, 4, for: .scrollContent)
            .navigationTitle("Freunde auf der Karte")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) }
            }
        }
    }
}

/// Zweite Seite: Schalter, Dauer, neue Freunde, je Freund Genau/Stadt/Aus, Pausieren
struct StandortTeilenSeite: View {
    /// Freunde passend zur Suche (Name, Groß/klein egal)
    private func gefiltert(_ fr: [String]) -> [String] {
        let q = suche.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return fr }
        return fr.filter { ProfilLader.shared.name($0).localizedCaseInsensitiveContains(q) }
    }

    /// schließt den ganzen Bereich (Web: ‹ links, × bleibt rechts)
    var schliessen: (() -> Void)?
    @State private var fragen = false
    /// Suche in der Liste „Wer dich sieht“ (Ferdinand 16.12.2026: sonst bei vielen Freunden ewig lang)
    @State private var suche = ""
    private var m: FreundeStandort { .shared }

    var body: some View {
        @Bindable var mb = FreundeStandort.shared
        List {
            if m.keineRegeln {
                Text("Standort teilen ist noch nicht freigeschaltet. Bitte später noch einmal versuchen.")
                    .foregroundStyle(Farbe.leise)
            }
            Section {
                Toggle(isOn: Binding(get: { m.aktiv }, set: { v in
                    if !v { Task { await m.ausschalten() } }
                    else if m.zugestimmt { Task { await m.einschalten() } }
                    else { fragen = true }
                })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Standort teilen")
                        Text("Nur Freunde, nie Abonnenten").font(.system(size: 13)).foregroundStyle(Farbe.leise)
                    }
                }
                .disabled(m.keineRegeln || !m.geladen)
                LabeledContent("Wie lange") {
                    Picker("Wie lange", selection: Binding(get: { m.einstellung.dauer }, set: { v in Task { await m.dauer(v) } })) {
                        ForEach(StandortDauer.allCases, id: \.self) { Text($0.titel).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 210)
                }
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Neue Freunde")
                            Text("Was Freunde ohne eigene Auswahl sehen").font(.system(size: 13)).foregroundStyle(Farbe.leise)
                        }
                        Spacer()
                        Picker("Neue Freunde", selection: Binding(get: { m.einstellung.neueFreunde }, set: { v in Task { await m.neueFreunde(v) } })) {
                            Text("Stadt").tag(StandortGenauigkeit.stadt)
                            Text("Aus").tag(StandortGenauigkeit.aus)
                        }
                        .pickerStyle(.segmented)
                        .frame(maxWidth: 130)
                    }
                }
            }
            if m.aktiv && m.erlaubnisAbgelehnt {
                Section {
                    Text("Dein iPhone erlaubt Yovamo keinen Standort. Ohne Erlaubnis sieht dich niemand.")
                    Button("Einstellungen öffnen") {
                        if let u = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(u) }
                    }
                }
            } else if m.aktiv && m.nurUngefaehr {
                Section {
                    Text("Dein iPhone gibt nur den ungefähren Standort frei. Freunde sehen höchstens die Stadt.")
                        .font(.system(size: 14)).foregroundStyle(Farbe.leise)
                }
            }
            Section {
                let fr = FreundeModell.shared.kreis.freunde
                if fr.isEmpty {
                    Text("Du hast noch keine Freunde. Teilen geht nur mit Freunden.").foregroundStyle(Farbe.leise)
                }
                if fr.count > 1 {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").foregroundStyle(Farbe.leise)
                        TextField("Freunde suchen", text: $suche)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        if !suche.isEmpty {
                            Button { suche = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Farbe.leise) }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Suche leeren")
                        }
                    }
                }
                let treffer = gefiltert(fr)
                if treffer.isEmpty && !fr.isEmpty {
                    Text("Niemand gefunden").foregroundStyle(Farbe.leise)
                }
                // je Person: Schalter Ein/Aus, daneben Genau/Stadt (Ferdinand 16.12.2026 statt dreiteiligem Umschalter)
                ForEach(treffer, id: \.self) { u in
                    let g = m.einstellung.genauigkeit(u), name = ProfilLader.shared.name(u)
                    HStack(spacing: 10) {
                        ProfilBild(uid: u, groesse: 32)
                        Text(name).lineLimit(1)
                        Spacer(minLength: 6)
                        if g != .aus {
                            Picker("Wie genau sieht \(name) dich", selection: Binding(get: { g }, set: { v in Task { await m.genauigkeit(v, fuer: u) } })) {
                                Text(StandortGenauigkeit.genau.titel).tag(StandortGenauigkeit.genau)
                                Text(StandortGenauigkeit.stadt.titel).tag(StandortGenauigkeit.stadt)
                            }
                            .pickerStyle(.menu)
                            .labelsHidden()
                            .tint(Farbe.leise)
                            .fixedSize()
                        }
                        Toggle("\(name) sieht dich", isOn: Binding(get: { g != .aus }, set: { an in
                            // Einschalten beginnt mit „Stadt“ (ungenauer ist der sichere Anfang), Genau dann daneben wählen
                            Task { await m.genauigkeit(an ? .stadt : .aus, fuer: u) }
                        }))
                        .labelsHidden()
                    }
                    .animation(.snappy, value: g)
                }
            } header: {
                Text("Wer dich sieht · wie genau")
            } footer: {
                Text("Gespeichert wird nur deine letzte Position, kein Verlauf. Nach 24 Std. ohne Aktualisierung wird sie gelöscht. Aktualisiert wird, solange die App offen ist.")
            }
        }
        // Web: Inseln dicht unter dem Titel
        .listSectionSpacing(.compact)
        .contentMargins(.top, 4, for: .scrollContent)
        .navigationTitle("Mein Standort teilen")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let schliessen {
                ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) }
            }
        }
        .safeAreaInset(edge: .bottom) {
            // wie .frl-foot/.frl-pause: blauer Knopf volle Breite auf deckendem Grund (vorher Glas über der Liste, Text lief durch)
            if m.aktiv {
                HauptAktion(titel: m.pausiertBis != nil ? "Wieder teilen" : "Für 1 Stunde pausieren") {
                    Task { await m.pausieren() }
                }
                .padding(.top, 10)
                .background { Rectangle().fill(.regularMaterial).ignoresSafeArea(edges: .bottom) }
            }
        }
        .alert("Standort mit Freunden teilen?", isPresented: $fragen) {
            Button("Einschalten") {
                m.zugestimmt = true
                Task { await m.einschalten() }
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Nur Freunde, die du auswählst, sehen dich – genau oder nur die Stadt, nie Abonnenten. Gespeichert wird nur deine letzte Position, kein Verlauf; nach 24 Std. ohne Aktualisierung wird sie gelöscht. Freunde siehst du nur, solange du selbst teilst. Du kannst es jederzeit ausschalten.")
        }
        .alert(mb.meldung ?? "", isPresented: Binding(get: { mb.meldung != nil }, set: { if !$0 { mb.meldung = nil } })) {
            Button("OK", role: .cancel) {}
        }
        .task { FreundeModell.shared.kreis.freunde.forEach { _ = ProfilLader.shared.profil($0) } }
    }
}
