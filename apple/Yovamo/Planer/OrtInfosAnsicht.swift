import SwiftUI
import YovamoKern

/// Lädt Webseite/Telefon (Overture-Kacheln, Zweig ortsdaten) und Öffnungszeiten (OpenStreetMap über Overpass) für Orte
/// und merkt sie sich für die Sitzung. Nur offene Quellen, keine Google-Places-Inhalte (Entscheidung E5, 13.12.2026).
@MainActor @Observable
final class OrtInfoDienst {
    static let shared = OrtInfoDienst()

    struct Infos: Equatable {
        var kontakt: OrtInfos.Kontakt?
        var oeffnung: String?
    }

    private var kacheln: [String: [[JSONWert]]] = [:]
    private var oeffnung: [String: String] = [:]   // "" = keine gefunden
    private var overpassFehler: Date?

    private func schluessel(_ name: String, _ l: Lage) -> String {
        "\(Gemerkt.norm(name).prefix(24))|\(String(format: "%.4f,%.4f", l.breite, l.laenge))"
    }

    func infos(name: String, lage: Lage) async -> Infos {
        async let k = kontakt(name: name, lage: lage)
        async let o = oeffnungszeiten(name: name, lage: lage)
        return await Infos(kontakt: k, oeffnung: o)
    }

    private func kontakt(name: String, lage: Lage) async -> OrtInfos.Kontakt? {
        var alle: [[JSONWert]] = []
        for k in OrtInfos.kacheln(lage) {
            if kacheln[k] == nil, let url = URL(string: OrtInfos.kachelAdresse + k + ".json") {
                do {
                    let (daten, antwort) = try await URLSession.shared.data(from: url)
                    let status = (antwort as? HTTPURLResponse)?.statusCode ?? 0
                    if status == 404 { kacheln[k] = [] }
                    else if status == 200, let j = try? JSONWert(jsonText: String(decoding: daten, as: UTF8.self)) {
                        kacheln[k] = j["P"]?.liste?.compactMap(\.liste) ?? []
                    }
                } catch {}
            }
            alle += kacheln[k] ?? []
        }
        return OrtInfos.kontakt(name: name, lage: lage, eintraege: alle)
    }

    /// Schon geladene Öffnungszeiten (für die Tageszeilen); nil = unbekannt oder keine
    func bekannt(name: String, lage: Lage) -> String? {
        oeffnung[schluessel(name, lage)].flatMap { $0.isEmpty ? nil : $0 }
    }

    /// Öffnungszeiten für die Stopps eines Tages mit einer Abfrage vorladen (`ohWant`/`ohLoad`)
    func vorladen(_ orte: [(name: String, lage: Lage)]) async {
        let fehlen = orte.filter { oeffnung[schluessel($0.name, $0.lage)] == nil }.prefix(25)
        guard !fehlen.isEmpty else { return }
        if let f = overpassFehler, Date().timeIntervalSince(f) < 300 { return }
        guard let j = await overpass(OrtInfos.overpassAbfrage(fehlen.map(\.lage))) else { return }
        for o in fehlen { oeffnung[schluessel(o.name, o.lage)] = OrtInfos.oeffnungszeiten(name: o.name, lage: o.lage, antwort: j) ?? "" }
    }

    private func overpass(_ abfrage: String) async -> JSONWert? {
        guard let url = URL(string: OrtInfos.overpassAdresse) else { return nil }
        var anfrage = URLRequest(url: url)
        anfrage.httpMethod = "POST"
        anfrage.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        anfrage.setValue("Yovamo-iOS", forHTTPHeaderField: "User-Agent")
        var erlaubt = CharacterSet.alphanumerics
        erlaubt.insert(charactersIn: "-._~")
        anfrage.httpBody = Data(("data=" + (abfrage.addingPercentEncoding(withAllowedCharacters: erlaubt) ?? "")).utf8)
        do {
            let (daten, antwort) = try await URLSession.shared.data(for: anfrage)
            guard (antwort as? HTTPURLResponse)?.statusCode == 200 else { overpassFehler = Date(); return nil }
            return try JSONWert(jsonText: String(decoding: daten, as: UTF8.self))
        } catch {
            overpassFehler = Date()
            return nil
        }
    }

    func oeffnungszeiten(name: String, lage: Lage) async -> String? {
        let s = schluessel(name, lage)
        if let o = oeffnung[s] { return o.isEmpty ? nil : o }
        // nach einem Fehler 5 Minuten Pause (wie `OHFAIL`), Overpass ist ein freier Dienst
        if let f = overpassFehler, Date().timeIntervalSince(f) < 300 { return nil }
        guard let j = await overpass(OrtInfos.overpassAbfrage(lage)) else { return nil }
        let o = OrtInfos.oeffnungszeiten(name: name, lage: lage, antwort: j)
        oeffnung[s] = o ?? ""
        return o
    }
}

/// Insel „Infos“ im Ort-Bereich: Öffnungszeiten (am geplanten Tag, Woche zum Aufklappen), Webseite, Anrufen – mit Quelle.
/// Erscheint erst, wenn etwas gefunden wurde (nichts springt nachträglich in eine Zeile).
struct OrtInfosInsel: View {
    let name: String
    let lage: Lage
    /// geplanter Tag `JJJJ-MM-TT` und Uhrzeit (für „Am Mo geöffnet …“ / „Um 15:00 geschlossen“)
    let tag: String?
    let uhrzeit: String?
    @State private var infos: OrtInfoDienst.Infos?
    @State private var woche = false
    @Environment(\.openURL) private var oeffnen

    var body: some View {
        Group {
            if let i = infos, i.oeffnung != nil || i.kontakt?.webseite != nil || i.kontakt?.telefon != nil {
                Insel {
                    VStack(spacing: 0) {
                        if let o = i.oeffnung { oeffnungszeilen(o) }
                        if let w = i.kontakt?.webseite, let u = URL(string: w.hasPrefix("http") ? w : "https://" + w) {
                            if i.oeffnung != nil { Divider().padding(.leading, 60) }
                            Button { oeffnen(u) } label: {
                                InselZeile(titel: OrtInfos.host(w), unter: "Webseite · \(OrtInfos.quelleOverture)", pfeil: true) {
                                    SymbolKreis(symbol: "globe")
                                }
                            }
                            .buttonStyle(.plain)
                        }
                        if let t = i.kontakt?.telefon, let u = URL(string: OrtInfos.telLink(t)) {
                            if i.oeffnung != nil || i.kontakt?.webseite != nil { Divider().padding(.leading, 60) }
                            Button { oeffnen(u) } label: {
                                InselZeile(titel: t, unter: "Anrufen · \(OrtInfos.quelleOverture)", pfeil: true) {
                                    SymbolKreis(symbol: "phone")
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .transition(.opacity)
            }
        }
        .task(id: name) {
            let i = await OrtInfoDienst.shared.infos(name: name, lage: lage)
            withAnimation(.easeOut(duration: 0.25)) { infos = i }
        }
    }

    @ViewBuilder private func oeffnungszeilen(_ o: String) -> some View {
        Button { withAnimation(.smooth(duration: 0.3)) { woche.toggle() } } label: {
            HStack(spacing: 12) {
                SymbolKreis(symbol: "clock")
                VStack(alignment: .leading, spacing: 2) {
                    kopfText(o)
                    Text("Öffnungszeiten · \(OrtInfos.quelleOSM)").font(.system(size: 12.5)).foregroundStyle(Farbe.leise)
                }
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(Farbe.leise)
                    .rotationEffect(.degrees(woche ? 180 : 0))
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint(woche ? "Woche ausblenden" : "Ganze Woche zeigen")
        if woche {
            VStack(alignment: .leading, spacing: 3) {
                ForEach(OrtInfos.wochenText(o), id: \.self) { Text($0) }
            }
            .font(.system(size: 14)).foregroundStyle(Farbe.text)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 60).padding(.trailing, 16).padding(.bottom, 10)
        }
    }

    @ViewBuilder private func kopfText(_ o: String) -> some View {
        let wt = tag.flatMap { OrtInfos.wochentag($0) }
        switch tag.flatMap({ OrtInfos.pruefen(o, tag: $0, uhrzeit: uhrzeit) }) {
        case .geschlossen?:
            Text("Am \(wt ?? "Tag") geschlossen").font(.system(size: 15.5, weight: .semibold)).foregroundStyle(.red.opacity(0.8))
        case .zuUm(let z)?:
            Text("Um \(uhrzeit ?? "") geschlossen · \(z)").font(.system(size: 15.5, weight: .semibold)).foregroundStyle(.red.opacity(0.8))
        case .offen(let z)?:
            Text("Am \(wt ?? "Tag") geöffnet \(z)").font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
        case nil:
            Text("Öffnungszeiten").font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
        }
    }
}
