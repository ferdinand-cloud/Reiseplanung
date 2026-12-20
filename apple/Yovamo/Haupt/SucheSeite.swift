import SwiftUI
import MapKit
import FirebaseFirestore
import YovamoKern

/// Such-Reiter (runder Knopf der iOS-26-Leiste). Fotos-Thread (docs/funktionen/07 Nr. 2, 7.2) nach renderGs der Web-App:
/// Personen (Benutzername), Reisen, Orte in deinen Reisen – darunter Orte über Apples Suche (Treffer auf der Karte).
///
/// Suchfeld (Ferdinand 20.12.2026): steht oben fest (eigenes Feld in `.safeAreaBar` statt `.searchable` mit großem Titel –
/// das zog sich beim Herunterziehen samt Titel mit nach unten). Beim Scrollen der Treffer nach unten gleitet es weg,
/// beim Scrollen nach oben sofort wieder herein (Kern `SuchfeldScrollen`, BEWEGUNG.md Block 6 Nr. 13).
struct SucheSeite: View {
    let uid: String
    let reisen: ReisenModell
    let gewaehlt: (OrtTreffer) -> Void
    @State private var modell = OrtSucheModell()
    @State private var personen: [String] = []
    @State private var personenLaedt = false
    @Environment(\.reiseAufKarte) private var reiseAufKarte
    @Environment(\.accessibilityReduceMotion) private var wenigBewegung
    @FocusState private var fokus: Bool
    /// nur bei Wechsel geändert – die Scroll-Lage selbst liegt außerhalb von SwiftUI (`lauf`), sonst rechnete die Seite je Bild neu
    @State private var feldDa = true
    @State private var lauf = SuchfeldLauf()
    @State private var feldHoehe: CGFloat = 60

    var body: some View {
        let q = modell.text.trimmingCharacters(in: .whitespaces)
        let rs = AppSuche.reisen(reisen.reisen, q)
        let os = AppSuche.orte(reisen.reisen, q)
        let es = empfehlungen(q)
        NavigationStack {
            List {
                if !personen.isEmpty {
                    Section("Personen · \(personen.count)") {
                        ForEach(personen, id: \.self) { p in
                            NavigationLink(value: ProfilZiel(uid: p)) {
                                HStack(spacing: 12) {
                                    ProfilBild(uid: p, groesse: 40)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("@" + ProfilLader.shared.name(p)).font(.system(size: 15.5, weight: .medium))
                                        Text(FreundeModell.shared.kreis.freunde.contains(p) ? "Freund" : "Profil ansehen")
                                            .font(.footnote).foregroundStyle(Farbe.leise)
                                    }
                                }
                            }
                        }
                    }
                }
                if !rs.isEmpty {
                    Section("Reisen · \(rs.count)") {
                        ForEach(rs) { k in
                            NavigationLink(value: k) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(k.name.isEmpty ? "Reise" : k.name).font(.system(size: 15.5, weight: .medium))
                                    let teile = [Zeitraum.text(start: k.start, ende: k.ende), k.beobachter.contains(uid) ? "beobachtet" : nil].compactMap { $0 }
                                    if !teile.isEmpty { Text(teile.joined(separator: " · ")).font(.footnote).foregroundStyle(Farbe.leise) }
                                }
                            }
                        }
                    }
                }
                // Ziele und gemerkte Orte (Wunschliste-Thread, `Gemerkt/GemerktSuche.swift`)
                GemerktSuchAbschnitte(anfrage: q, gewaehlt: gewaehlt)
                if !os.isEmpty {
                    Section("Orte in deinen Reisen · \(os.count)") {
                        ForEach(os) { t in
                            Button {
                                gewaehlt(OrtTreffer(id: t.id, name: t.ort.name, adresse: t.reiseName,
                                                    breite: t.ort.breite, laenge: t.ort.laenge, kategorie: ""))
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(t.ort.name).font(.system(size: 15.5)).foregroundStyle(Farbe.text)
                                        Text(t.reiseName).font(.footnote).foregroundStyle(Farbe.leise)
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: "map").font(.system(size: 13)).foregroundStyle(Farbe.akzent)
                                }
                            }
                        }
                    }
                }
                if !es.isEmpty {
                    Section("Empfehlungen von Freunden · \(es.count)") {
                        ForEach(es) { b in
                            Button {
                                if let la = b.breite, let lo = b.laenge {
                                    gewaehlt(OrtTreffer(id: b.id, name: b.name, adresse: b.adresse ?? "", breite: la, laenge: lo, kategorie: b.kategorie))
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    ProfilBild(uid: b.von, groesse: 32)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(b.name).font(.system(size: 15.5)).foregroundStyle(Farbe.text)
                                        let teile = ["@" + ProfilLader.shared.name(b.von), Bewertung.name(b.bewertung), b.reise.isEmpty ? nil : b.reise].compactMap { $0 }
                                        Text(teile.joined(separator: " · ")).font(.footnote).foregroundStyle(Farbe.leise).lineLimit(1)
                                    }
                                }
                            }
                        }
                    }
                }
                if !modell.treffer.isEmpty {
                    Section("Orte") {
                        ForEach(modell.treffer) { t in
                            Button { gewaehlt(t) } label: { OrtTrefferZeile(treffer: t) }
                        }
                    }
                }
            }
            .overlay {
                if q.isEmpty {
                    ContentUnavailableView("Suchen", systemImage: "magnifyingglass",
                                           description: Text("Suche nach Personen, deinen Reisen, Zielen, Orten aus allen Reisen und Orten auf der Karte."))
                } else if personen.isEmpty, rs.isEmpty, os.isEmpty, es.isEmpty, modell.treffer.isEmpty, GemerktSuchAbschnitte.leer(q) {
                    if modell.laedt || personenLaedt { ProgressView() }
                    else { ContentUnavailableView(modell.fehler ?? "Nichts gefunden.", systemImage: "magnifyingglass") }
                }
            }
            .navigationTitle("Suche")
            .toolbar(.hidden, for: .navigationBar)
            .scrollDismissesKeyboard(.immediately)
            .scrollBounceBehavior(.basedOnSize)   // kurze Trefferliste federt nicht; das Feld steht ohnehin fest
            .onScrollGeometryChange(for: SuchLage.self) { g in
                SuchLage(y: g.contentOffset.y + g.contentInsets.top,
                         ende: g.contentSize.height + g.contentInsets.top + g.contentInsets.bottom - g.containerSize.height)
            } action: { _, l in
                lauf.stand.lage(l.y, ende: l.ende, feldHoehe: feldHoehe, fokus: fokus)
                feldZeigen(lauf.stand.sichtbar)
            }
            .onChange(of: fokus) { if fokus { feldZeigen(true) } }
            .safeAreaBar(edge: .top, spacing: 0) {
                suchfeld
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 8)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { feldHoehe = $0 }
                    .offset(y: feldDa ? 0 : -feldHoehe)
                    .opacity(feldDa ? 1 : 0)   // ganz durchsichtig nimmt SwiftUI keine Tipps an; kein accessibilityHidden/allowsHitTesting:
                                               // nach dem Wiedereinblenden meldete iOS das Feld sonst als nicht antippbar (Mac-Prüflauf 20.12.)
            }
            .onChange(of: modell.text) { modell.suchen(umgebung: nil) }
            .task(id: q) { await personenSuchen(q) }
            .task(id: uid) {
                FreundeModell.shared.starten(uid: uid)
                EntdeckenModell.shared.starten(ich: uid)
                ZieleModell.shared.starten(uid: uid)
            }
            .onChange(of: FreundeModell.shared.kreis.freunde, initial: true) {
                EntdeckenModell.shared.freundeSetzen(FreundeModell.shared.kreis.freunde)
            }
            .profilZiele(uid: uid)
            .navigationDestination(for: ReiseKopf.self) { kopf in ReiseAnsicht(kopf: kopf, uid: uid) }
            .navigationDestination(for: ZielZiel.self) { z in ZielDetail(id: z.id) }
        }
    }

    /// Graues Apple-Suchfeld wie die Kartensuche (46 hoch, tertiarySystemFill) – hier deckend unterlegt, weil die Treffer
    /// beim Scrollen darunter durchlaufen
    private var suchfeld: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").font(.system(size: 17, weight: .light)).foregroundStyle(Farbe.leise)
                TextField("Personen, Reisen, Orte …", text: $modell.text)
                    .focused($fokus)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .accessibilityIdentifier("suche-feld")
                if !modell.text.isEmpty {
                    Button { modell.text = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Farbe.leise)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Suchbegriff löschen")
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 46)
            .background(Color(.tertiarySystemFill), in: Capsule())
            .background(Color(.systemGroupedBackground), in: Capsule())
            if fokus {
                Button("Abbrechen") { modell.text = ""; fokus = false }
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(wenigBewegung ? nil : .smooth(duration: 0.25), value: fokus)
    }

    private func feldZeigen(_ da: Bool) {
        guard da != feldDa else { return }
        withAnimation(wenigBewegung ? nil : .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.3)) { feldDa = da }   // Kurve „Ruhig“
    }

    /// Empfehlungen der Freunde (DC.items): Name, Adresse, Notiz, Person, Reise, Kategorie; höchstens 30
    private func empfehlungen(_ q: String) -> [Beitrag] {
        guard !q.isEmpty else { return [] }
        let alle = EntdeckenModell.shared.freunde.values.flatMap { $0 }
            .filter { !Sicherheit.shared.istBlockiert($0.von) }
        return Array(alle.filter { b in
            AppSuche.passt([b.name, b.adresse ?? "", b.notiz ?? "", ProfilLader.shared.name(b.von), b.reise, Kategorie.name(b.kategorie)].joined(separator: " "), q)
        }.prefix(30))
    }

    /// gsPeopleSearch: Benutzernamen ab 2 Zeichen (Präfix auf nameLower), ohne mich, gelöschte, versteckte Nicht-Freunde, Blockierte
    private func personenSuchen(_ q0: String) async {
        let q = q0.replacingOccurrences(of: "^@", with: "", options: .regularExpression).lowercased()
        guard q.count >= 2, FirebaseStart.an else { personen = []; return }
        try? await Task.sleep(for: .milliseconds(250))
        guard !Task.isCancelled else { return }
        personenLaedt = true
        defer { personenLaedt = false }
        guard let qs = try? await Firestore.firestore().collection("profiles")
            .whereField("nameLower", isGreaterThanOrEqualTo: q).whereField("nameLower", isLessThanOrEqualTo: q + "\u{f8ff}")
            .order(by: "nameLower").limit(to: 8).getDocuments(), !Task.isCancelled else { return }
        let freunde = Set(FreundeModell.shared.kreis.freunde)
        personen = qs.documents.compactMap { d in
            let v = d.data()
            guard d.documentID != uid, (v["deleted"] as? Bool) != true,
                  !((v["hide"] as? Bool) == true && !freunde.contains(d.documentID)),
                  !Sicherheit.shared.istBlockiert(d.documentID) else { return nil }
            return d.documentID
        }
    }
}

/// Scroll-Lage der Trefferliste (0 = ganz oben) und größte Lage
nonisolated private struct SuchLage: Equatable {
    let y: Double
    let ende: Double
}

/// Hält den Zustand von `SuchfeldScrollen` außerhalb der Beobachtung von SwiftUI (Lage ändert sich je Bild)
private final class SuchfeldLauf {
    var stand = SuchfeldScrollen()
}
