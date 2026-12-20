import SwiftUI
import YovamoKern

/// Stern an einer Fußweg-Etappe (Web sugBtn → openSug): welche Etappe gerade offen ist
@MainActor @Observable
final class WegVorschlaegeWahl {
    static let shared = WegVorschlaegeWahl()
    struct Auswahl: Identifiable {
        let tag: String
        let weg: KartenWeg
        var id: String { weg.id }
    }
    var weg: Auswahl?
}

/// „Vorschläge auf dem Weg“ als Bereich von unten (Web renderSug): Reiter Gemerkt/Öffentlich, Kategorien mit Zahl,
/// Liste nach Abstand zum Weg; „+“ plant den Ort vor dem Ziel der Etappe ein (Web sugInsertIdx).
/// Reiter „Ziele“ (Web „zl“: in Zielen gemerkte Orte) und „Freunde“ (Web „fr“: Empfehlungen von Freunden aus Entdecken), 16.12.
struct WegVorschlaegeBlatt: View {
    let auswahl: WegVorschlaegeWahl.Auswahl
    let modell: ReiseModell
    /// gezeichnete Linie des Wegs (sonst Start–Wegpunkte–Ziel)
    var linie: [Lage]?
    var zeigen: (Lage) -> Void = { _ in }

    enum Reiter: String, CaseIterable { case gemerkt = "Gemerkt", ziele = "Ziele", freunde = "Freunde", oeffentlich = "Öffentlich" }
    @State private var reiter: Reiter = .gemerkt
    @State private var kategorie = ""
    @State private var oeffentlich: [WegVorschlaege.Eintrag]?
    @State private var laedt = false
    @State private var fehler: String?
    @State private var eingeplant: Set<String> = []
    @State private var arbeitet: String?

    private var weg: KartenWeg { auswahl.weg }
    private var pfad: [Lage] { (linie?.count ?? 0) > 1 ? linie! : WegVorschlaege.pfad(weg) }

    private var alle: [WegVorschlaege.Eintrag] {
        switch reiter {
        case .gemerkt: modell.reise.map { WegVorschlaege.gemerkt($0, weg: weg, pfad: pfad) } ?? []
        case .ziele: ziele
        case .freunde: freunde
        case .oeffentlich: oeffentlich ?? []
        }
    }

    /// Empfehlungen von Freunden nah am Weg (Web „fr“)
    private var freunde: [WegVorschlaege.Eintrag] {
        modell.reise.map { r in
            WegVorschlaege.vonFreunden(EntdeckenModell.shared.freunde.values.flatMap { $0 }, name: { ProfilLader.shared.name($0) },
                                       reise: r, pfad: pfad)
        } ?? []
    }

    /// Ziele-Treffer (für die Wahl des ersten Reiters, Web openSug)
    private var ziele: [WegVorschlaege.Eintrag] {
        modell.reise.map { WegVorschlaege.inZielen(ZieleModell.shared.ziele, reise: $0, pfad: pfad) } ?? []
    }

    var body: some View {
        let liste = alle
        let zahlen = Dictionary(grouping: liste, by: \.kategorie).mapValues(\.count)
        let gezeigt = kategorie.isEmpty ? liste : liste.filter { $0.kategorie == kategorie }
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("\(weg.von.name.isEmpty ? "Hotel" : weg.von.name) → \(weg.nach.name.isEmpty ? "Hotel" : weg.nach.name) · bis \(Int(reiter != .oeffentlich ? WegVorschlaege.radius * 1.6 : WegVorschlaege.radius)) m vom Weg")
                    .font(.system(size: 13))
                    .foregroundStyle(Farbe.leise)
                    .padding(.horizontal, 4)
                Picker("Quelle", selection: $reiter) {
                    ForEach(Reiter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        chip("", name: "Alle", zahl: nil)
                        ForEach(Gemerkt.kategorien.filter { $0 != "event" }, id: \.self) { k in
                            chip(k, name: Kategorie.name(k), zahl: zahlen[k])
                        }
                    }
                }
                .scrollGrundAus()
                .scrollIndicators(.hidden)
                inhalt(gezeigt)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 20)
        }
        .scrollGrundAus()
        .safeAreaInset(edge: .top) { BereichKopf(titel: "Vorschläge auf dem Weg") }
        .bereich()
        .task {
            ZieleModell.shared.starten(uid: modell.ich)
            FreundeModell.shared.starten(uid: modell.ich)
            EntdeckenModell.shared.starten(ich: modell.ich)
        }
        .onChange(of: FreundeModell.shared.kreis.freunde, initial: true) {
            EntdeckenModell.shared.freundeSetzen(FreundeModell.shared.kreis.freunde)
        }
        .onChange(of: reiter) { _, r in if r == .oeffentlich && oeffentlich == nil { Task { await laden() } } }
        .onAppear {
            // gleich den Reiter mit Treffern zeigen (Web openSug)
            if alle.filter({ !$0.inReise }).isEmpty {
                reiter = ziele.contains { !$0.inReise } ? .ziele : freunde.contains { !$0.inReise } ? .freunde : .oeffentlich
            }
        }
    }

    @ViewBuilder private func inhalt(_ l: [WegVorschlaege.Eintrag]) -> some View {
        if reiter == .oeffentlich && laedt {
            HStack(spacing: 8) { ProgressView(); Text("Suche Orte entlang des Wegs …") }
                .font(.system(size: 14)).foregroundStyle(Farbe.leise).padding(.top, 20).frame(maxWidth: .infinity)
        } else if reiter == .oeffentlich, let fehler {
            VStack(spacing: 10) {
                Text(fehler).font(.system(size: 14)).foregroundStyle(Farbe.leise).multilineTextAlignment(.center)
                Button("Nochmal versuchen") { Task { await laden() } }.buttonStyle(.glass)
            }
            .padding(.top, 20).frame(maxWidth: .infinity)
        } else if l.isEmpty {
            Text(reiter == .freunde ? "Deine Freunde haben entlang dieses Wegs noch nichts empfohlen."
                 : reiter != .oeffentlich ? "Keine gemerkten Orte\(kategorie.isEmpty ? "" : " dieser Kategorie") in der Nähe dieses Wegs."
                                    : "Keine öffentlichen Orte\(kategorie.isEmpty ? "" : " dieser Kategorie") direkt am Weg gefunden.")
                .font(.system(size: 14)).foregroundStyle(Farbe.leise).multilineTextAlignment(.center)
                .padding(.top, 20).frame(maxWidth: .infinity)
        } else {
            Insel {
                ForEach(Array(l.enumerated()), id: \.element.id) { i, e in
                    if i > 0 { Divider().padding(.leading, 60) }
                    zeile(e)
                }
            }
        }
    }

    private func zeile(_ e: WegVorschlaege.Eintrag) -> some View {
        let drin = e.inReise || eingeplant.contains(e.id)
        return HStack(spacing: 12) {
            Button { zeigen(e.lage) } label: {
                HStack(spacing: 12) {
                    SymbolKreis(symbol: Kategorie.symbol(e.kategorie))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(e.name).font(.system(size: 15, weight: .medium)).foregroundStyle(Farbe.text).lineLimit(1)
                        Text([e.unterzeile, "\(Int(e.abstand.rounded())) m vom Weg"].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(.system(size: 12.5)).foregroundStyle(Farbe.leise).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if drin {
                Image(systemName: "checkmark").font(.system(size: 14, weight: .semibold)).foregroundStyle(Farbe.leise)
                    .frame(width: 34, height: 34)
                    .accessibilityLabel("In der Reise")
            } else if arbeitet == e.id {
                ProgressView().frame(width: 34, height: 34)
            } else {
                Button { Task { await einplanen(e) } } label: {
                    Image(systemName: "plus").font(.system(size: 15, weight: .semibold))
                        .frame(width: 34, height: 34)
                        .background(Farbe.feld, in: Circle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Farbe.akzent)
                .accessibilityLabel("Auf dem Weg einplanen")
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 9)
    }

    private func chip(_ k: String, name: String, zahl: Int?) -> some View {
        let an = kategorie == k
        return Button { withAnimation(Bewegung.bereich) { kategorie = k } } label: {
            HStack(spacing: 5) {
                if !k.isEmpty { Image(systemName: Kategorie.symbol(k)).font(.system(size: 12)) }
                Text(zahl.map { "\(name) · \($0)" } ?? name).font(.system(size: 13, weight: an ? .semibold : .regular))
            }
            .foregroundStyle(an ? Farbe.aufAkzent : Farbe.text)
            .padding(.horizontal, 11).frame(height: 32)
            .akzentWahl(an, sonst: Farbe.feld, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func laden() async {
        guard let r = modell.reise else { return }
        laedt = true; fehler = nil
        defer { laedt = false }
        guard let url = URL(string: OrtInfos.overpassAdresse) else { return }
        var a = URLRequest(url: url, timeoutInterval: 25)
        a.httpMethod = "POST"
        a.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        a.setValue("Yovamo-iOS", forHTTPHeaderField: "User-Agent")
        var erlaubt = CharacterSet.alphanumerics
        erlaubt.insert(charactersIn: "-._~")
        a.httpBody = Data(("data=" + (WegVorschlaege.overpassAbfrage(pfad).addingPercentEncoding(withAllowedCharacters: erlaubt) ?? "")).utf8)
        do {
            let (d, antwort) = try await URLSession.shared.data(for: a)
            let s = (antwort as? HTTPURLResponse)?.statusCode ?? 0
            guard s == 200, let j = try? JSONWert(jsonText: String(decoding: d, as: UTF8.self)) else {
                fehler = "Öffentliche Vorschläge konnten nicht geladen werden (HTTP \(s))."
                return
            }
            oeffentlich = WegVorschlaege.oeffentlich(j, pfad: pfad, reise: r)
        } catch {
            fehler = "Öffentliche Vorschläge konnten nicht geladen werden (Netz)."
        }
    }

    /// Vor dem Ziel der Etappe einplanen (Web sugadd + sugInsertIdx)
    private func einplanen(_ e: WegVorschlaege.Eintrag) async {
        arbeitet = e.id
        defer { arbeitet = nil }
        let t = auswahl.tag
        let id: String
        if let oid = e.ortId {
            if await modell.aendern(.einplanen(ort: oid, tag: t)) != nil { return }
            id = oid
        } else {
            id = ReiseBearbeiten.neueId("w")
            let tr = OrtTreffer(id: id, name: e.name, adresse: e.adresse, breite: e.lage.breite, laenge: e.lage.laenge, kategorie: e.kategorie)
            var roh = tr.placesEintrag
            roh["note"] = ""
            if await modell.aendern(.ortAnlegen(id: id, eintrag: JSONWert(beliebig: roh), tag: t)) != nil { return }
        }
        var l = modell.reise?.roh["order"]?[t]?.textListe ?? []
        if let alt = l.firstIndex(of: id) {
            l.remove(at: alt)
            let stelle = l.firstIndex(of: weg.nach.id) ?? l.firstIndex(of: weg.von.id).map { $0 + 1 } ?? l.count
            l.insert(id, at: min(stelle, l.count))
            _ = await modell.aendern(.reihenfolge(tag: t, ids: l))
        }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation(Bewegung.bereich) { _ = eingeplant.insert(e.id) }
    }
}
