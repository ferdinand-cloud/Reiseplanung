import Foundation
import Synchronization

// Chat-Logik wie die Web-App (src/teile/08-chat.js, 08b-chat-info.js, 08c-lesen.js, 08i-chat-gesten.js).
// Ohne Firebase und ohne Oberfläche, damit `swift test` sie prüft.

/// Kennungen der Chats (Regeln prüfen den Aufbau)
public enum ChatKennung {
    /// Zweier-Chat = beide uid sortiert mit `_`
    public static func zweier(_ a: String, _ b: String) -> String { [a, b].sorted().joined(separator: "_") }

    /// Gruppe/Reisechat = `g` + Kleinbuchstaben/Ziffern (ohne `_`)
    public static func istGruppe(_ id: String) -> Bool {
        guard id.count > 1, id.first == "g", !id.contains("_") else { return false }
        return id.dropFirst().allSatisfy { ($0 >= "a" && $0 <= "z") || ($0 >= "0" && $0 <= "9") || ($0 >= "A" && $0 <= "Z") }
    }

    /// Reisechat zur geteilten Reise-ID (`rcId`)
    public static func reisechat(_ reise: String) -> String {
        "gt" + reise.lowercased().filter { ($0 >= "a" && $0 <= "z") || ($0 >= "0" && $0 <= "9") }
    }
}

public enum ChatLogik {
    /// höchstens so viele fixierte Chats oben (CHPINMAX)
    public static let fixiertMax = 3
    /// Nachrichten je Laden (CHN)
    public static let seite = 100

    /// Eigene gelesene Stelle: chread oder Altlast im Chat-Dokument (`chMyRead`)
    public static func gelesen(_ chat: Chat, chread: Int64) -> Int64 { max(chread, chat.altGelesen) }

    /// Ungelesen = letzte Nachricht von jemand anderem und neuer als die eigene Stelle (`chUnread`)
    public static func ungelesen(_ chat: Chat, ich: String, chread: Int64) -> Bool {
        guard let l = chat.letzte, l.at > 0, !l.von.isEmpty, l.von != ich else { return false }
        return l.at > gelesen(chat, chread: chread)
    }

    /// „Chat löschen“ blendet aus, bis eine neue Nachricht kommt (`chDelHid`)
    public static func ausgeblendet(_ chat: Chat, _ e: ChatEinstellung) -> Bool {
        e.geloescht > 0 && (chat.letzte?.at ?? 0) <= e.geloescht
    }

    public struct Liste: Sendable, Equatable {
        public var fixiert: [Chat] = []
        public var archiviert: [Chat] = []
        public var haupt: [Chat] = []
        /// Anfragen an mich (`chRqList`): nicht in Liste/Kreisen/Archiv, sondern Zeile „Anfragen“
        public var anfragen: [Chat] = []
    }

    /// Übersicht: neueste zuerst; fixiert (höchstens 3, nach Zeitpunkt des Fixierens), Archiv getrennt (`chPinned`, `chArcList`, `chMainList`)
    /// `angenommen`: Anfragen, die ich gerade angenommen habe (bis der Server `rq` entfernt hat)
    public static func liste(_ chats: [Chat], angenommen: Set<String> = [], einstellung: (Chat) -> ChatEinstellung) -> Liste {
        let sortiert = chats.sorted { $0.at != $1.at ? $0.at > $1.at : $0.id < $1.id }
        var l = Liste()
        var fix: [(Int64, Chat)] = []
        for c in sortiert {
            let e = einstellung(c)
            if ausgeblendet(c, e) { continue }
            if c.anfrageAnMich && !angenommen.contains(c.id) { l.anfragen.append(c); continue }
            if e.archiviert { l.archiviert.append(c); continue }
            if e.fixiertAt > 0 { fix.append((e.fixiertAt, c)) }
        }
        l.fixiert = fix.sorted { $0.0 < $1.0 }.prefix(fixiertMax).map { $0.1 }
        let fixIds = Set(l.fixiert.map(\.id))
        l.haupt = sortiert.filter { c in
            let e = einstellung(c)
            return !ausgeblendet(c, e) && !e.archiviert && !fixIds.contains(c.id) && !(c.anfrageAnMich && !angenommen.contains(c.id))
        }
        return l
    }

    /// Anzeigename eines Chats: Gruppenname, Reisename, sonst bis zu 3 Mitglieder bzw. die andere Person (`chGrpName`)
    public static func titel(_ chat: Chat, ich: String, reiseName: String?, name: (String) -> String) -> String {
        if !chat.gruppe { return name(chat.partner(ich: ich)) }
        if !chat.name.isEmpty { return chat.name }
        if chat.istReisechat { return reiseName.flatMap { $0.isEmpty ? nil : $0 } ?? "Reise" }
        let n = chat.mitglieder.filter { $0 != ich }.prefix(3).map(name).joined(separator: ", ")
        return n.isEmpty ? "Gruppe" : n
    }

    public struct Vorschau: Sendable, Equatable {
        /// „Du: “ bzw. „Name: “ in Gruppen
        public var wer: String
        public var text: String
        /// SF Symbol vor dem Text (Foto/Ort)
        public var symbol: String?
    }

    /// Zweite Zeile in der Übersicht (`chListRow`); nach „Chat leeren“ leer
    public static func vorschau(_ chat: Chat, ich: String, geleert: Int64, name: (String) -> String) -> Vorschau {
        guard let l = chat.letzte, !(l.at > 0 && l.at <= geleert) else { return Vorschau(wer: "", text: "", symbol: nil) }
        var wer = ""
        if l.von == ich { wer = "Du: " }
        else if chat.gruppe, !l.von.isEmpty, !l.text.isEmpty || !l.ort.isEmpty { wer = name(l.von) + ": " }
        if !l.text.isEmpty { return Vorschau(wer: wer, text: l.text, symbol: nil) }
        if !l.ort.isEmpty { return Vorschau(wer: wer, text: l.ort, symbol: l.foto ? "camera" : "mappin") }
        return Vorschau(wer: "", text: "", symbol: nil)
    }

    /// Zeit in der Übersicht/unter Nachrichten (`chTime`): heute „14:05“, gestern „Gestern“, sonst „3. Dez.“; lang mit Uhrzeit
    public static func zeit(_ ms: Int64, jetzt: Date = Date(), lang: Bool = false, kalender: Calendar = .deutsch) -> String {
        guard ms > 0 else { return "" }
        let d = Date(timeIntervalSince1970: Double(ms) / 1000)
        let uhr = d.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: Locale(identifier: "de_DE"), calendar: kalender, timeZone: kalender.timeZone))
        if kalender.isDate(d, inSameDayAs: jetzt) { return uhr }
        if let g = kalender.date(byAdding: .day, value: -1, to: jetzt), kalender.isDate(d, inSameDayAs: g) {
            return lang ? "Gestern, \(uhr)" : "Gestern"
        }
        var f = Date.FormatStyle(locale: Locale(identifier: "de_DE"), calendar: kalender, timeZone: kalender.timeZone).day().month(.abbreviated)
        if !kalender.isDate(d, equalTo: jetzt, toGranularity: .year) { f = f.year() }
        let tag = d.formatted(f)
        return lang ? "\(tag), \(uhr)" : tag
    }

    /// Tagestrenner im Verlauf: „Sa., 13. Dezember“
    public static func tagTitel(_ ms: Int64, kalender: Calendar = .deutsch) -> String {
        let d = Date(timeIntervalSince1970: Double(ms) / 1000)
        return d.formatted(Date.FormatStyle(locale: Locale(identifier: "de_DE"), calendar: kalender, timeZone: kalender.timeZone)
            .weekday(.abbreviated).day().month(.wide))
    }

    // MARK: Lesebestätigungen (08c-lesen.js)

    public enum Haken: Int, Sendable {
        case keiner = 0, gesendet, zugestellt, gelesen
        /// noch nicht beim Server (offline gesendet, Postausgang mit Uhr wie WhatsApp; Speicherkonzept 17.12.2026)
        case wartet
    }

    /// Zustand einer eigenen Nachricht (`rdState`): gelesen erst, wenn ALLE anderen gelesen haben.
    /// `gelesenVon` = gelesene Stellen der anderen (nur sichtbar, wenn beide Lesebestätigungen an haben; -1 = verweigert).
    public static func haken(_ m: ChatNachricht, chat: Chat, ich: String, gelesenVon: [String: Int64], lesebestaetigungAn: Bool) -> Haken {
        guard m.von == ich, m.system == nil else { return .keiner }
        let andere = chat.mitglieder.filter { $0 != ich }
        if andere.isEmpty { return .gesendet }
        let rd = lesebestaetigungAn ? gelesenVon : [:]
        if andere.allSatisfy({ (rd[$0] ?? 0) >= m.at }) { return .gelesen }
        if andere.allSatisfy({ (rd[$0] ?? 0) >= m.at || (chat.zugestellt[$0] ?? 0) >= m.at }) { return .zugestellt }
        return .gesendet
    }

    /// Haken vor der letzten Nachricht in der Übersicht, nur Zweier-Chats und nur, wenn sie von mir ist
    /// (wie WhatsApp, Ferdinand 14.12.2026). `partnerGelesen` = Lesestelle des anderen (`rd/{uid}.r`, -1 = verweigert).
    public static func listenHaken(_ c: Chat, ich: String, partnerGelesen: Int64?, lesebestaetigungAn: Bool) -> Haken {
        guard !c.gruppe, let l = c.letzte, l.von == ich, l.at > 0 else { return .keiner }
        let p = c.partner(ich: ich)
        guard !p.isEmpty else { return .gesendet }
        let r = partnerGelesen ?? 0
        if lesebestaetigungAn && r >= l.at { return .gelesen }
        if (c.zugestellt[p] ?? 0) >= l.at || r >= l.at { return .zugestellt }
        return .gesendet
    }

    /// Nachrichteninfo: wer hat gelesen, wem zugestellt, wem noch nicht (`rdInfoOpen`)
    public static func info(_ m: ChatNachricht, chat: Chat, ich: String, gelesenVon: [String: Int64], lesebestaetigungAn: Bool)
        -> (gelesen: [String], zugestellt: [String], offen: [String]) {
        let andere = chat.mitglieder.filter { $0 != ich }
        let rd = lesebestaetigungAn ? gelesenVon : [:]
        let g = andere.filter { (rd[$0] ?? 0) >= m.at }
        let z = andere.filter { !g.contains($0) && (chat.zugestellt[$0] ?? 0) >= m.at }
        let o = andere.filter { !g.contains($0) && !z.contains($0) }
        return (g, z, o)
    }

    /// Wer tippt gerade (Zeitstempel jünger als 7 s, nicht ich)
    public static func tippen(_ chat: Chat, ich: String, jetzt: Int64) -> [String] {
        chat.tippt.filter { $0.key != ich && $0.value > 0 && jetzt - $0.value < 7000 }.map(\.key).sorted()
    }

    // MARK: Systemnachrichten (`chSysText`)

    public static func systemText(_ m: ChatNachricht, ich: String, name: (String) -> String) -> String {
        guard let s = m.system else { return "" }
        let du = m.von == ich
        let wer = du ? "Du" : name(m.von)
        let hat = du ? " hast" : " hat"
        let us = s.personen.map { $0 == ich ? "dich" : name($0) }.joined(separator: ", ")
        switch s.art {
        case "slot": return "\(wer)\(hat) „\(s.auswahl)“ für „\(s.name)“ übernommen"
        case "pollend": return "\(wer)\(hat) die Abstimmung zu „\(s.name)“ ohne Übernahme beendet"
        case "slotalt": return "\(wer)\(hat) „\(s.auswahl)“ als Alternative für „\(s.name)“ hinzugefügt – steht in der Abstimmung"
        case "trip": return "\(wer)\(hat) den Reisechat erstellt – alle Mitreisenden sind dabei"
        case "new": return "\(wer)\(hat) die Gruppe „\(s.name)“ erstellt"
        case "add": return "\(wer)\(hat) \(us) hinzugefügt"
        case "rm": return "\(wer)\(hat) \(us) entfernt"
        case "leave": return "\(wer)\(hat) die Gruppe verlassen"
        case "ren": return "\(wer)\(hat) die Gruppe in „\(s.name)“ umbenannt"
        default: return ""
        }
    }

    /// Zitat-Zeile über einer Antwort (`chReQuote`)
    public static func zitatTitel(_ m: ChatNachricht, ich: String, name: (String) -> String) -> String {
        guard let r = m.antwortAuf else { return "" }
        if m.von == ich {
            return "Du hast " + (r.von == ich ? "dir selbst" : name(r.von)) + " geantwortet"
        }
        return name(m.von) + " hat " + (r.von == m.von ? "sich selbst" : r.von == ich ? "dir" : name(r.von)) + " geantwortet"
    }

    /// Name im Zitat innerhalb der Blase wie WhatsApp (Ferdinand 17.12.2026): „Du“ für eigene Nachrichten, sonst der Name
    public static func zitatName(_ r: Zitat, ich: String, name: (String) -> String) -> String {
        r.von == ich ? "Du" : name(r.von)
    }

    /// Zitat, Fotos, Sprachnachricht und Text in EINER Blase (WhatsApp), solange keine Karte (Ort, Tag, Reise …) dabei ist
    public static func eineBlase(_ m: ChatNachricht) -> Bool {
        m.bild == nil && m.umfrage == nil && m.foto == nil && m.ort == nil && m.ankunft == nil && m.tag == nil
            && m.reise == nil && m.kontakt == nil && m.dokument == nil && m.story == nil
    }

    /// Höhe eines einzelnen Fotos in der Blase: volle Breite, Seitenverhältnis des Bilds (begrenzt auf 0,6…1,8 wie `chAlHTML`)
    public static func einzelHoehe(breite: Double, bildBreite: Double, bildHoehe: Double) -> Double {
        let v = bildBreite > 0 && bildHoehe > 0 ? max(0.6, min(1.8, bildBreite / bildHoehe)) : 1
        return (breite / v).rounded()
    }

    /// Wartende Foto-Blasen, deren Nachricht schon im Verlauf steht (vorher vergebene Kennung) – sie werden abgelöst
    public static func angekommen(_ wartend: [String], in nachrichten: [String]) -> Set<String> {
        guard !wartend.isEmpty else { return [] }
        return Set(wartend).intersection(nachrichten)
    }

    // MARK: Verlauf

    public enum Zeile: Sendable, Hashable, Identifiable {
        case tag(id: String, titel: String)
        /// Uhrzeit mittig über einer Nachricht nach einer Pause (wie iMessage; Ferdinand 14.12.2026 „Zeiten ruhiger“)
        case zeit(id: String, titel: String)
        case neu
        case system(id: String, text: String)
        /// `ende` = letzte Blase einer Folge (Zeit + Haken darunter), `absender` = Name darüber (Gruppen)
        case nachricht(ChatNachricht, eigen: Bool, ende: Bool, absender: Bool)

        public var id: String {
            switch self {
            case .tag(let id, _): return "tag-" + id
            case .zeit(let id, _): return "zeit-" + id
            case .neu: return "neu"
            case .system(let id, _): return id
            case .nachricht(let m, _, _, _): return m.id
            }
        }
    }

    /// Ab dieser Pause steht die Uhrzeit mittig über der nächsten Nachricht (15 min)
    public static let zeitPause: Int64 = 900_000

    /// Uhrzeit „7:09“
    public static func uhrzeit(_ ms: Int64, kalender: Calendar = .deutsch) -> String {
        Date(timeIntervalSince1970: Double(ms) / 1000)
            .formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: Locale(identifier: "de_DE"), calendar: kalender, timeZone: kalender.timeZone))
    }

    /// Verlauf wie `chMsgsHTML`: Tagestrenner (mit Uhrzeit), „Neue Nachrichten“ über der ersten ungelesenen fremden, Folgen (5 min) zusammengefasst.
    /// Uhrzeiten nicht unter jeder Folge, sondern mittig nach einer Pause ab 15 min (Ferdinand 14.12.2026, Vorschlag 1).
    /// Ausgeblendet: „Für dich löschen“ und alles bis „Chat leeren“.
    public static func zeilen(_ nachrichten: [ChatNachricht], ich: String, gruppe: Bool, einstellung: ChatEinstellung,
                              neuAb: Int64?, name: (String) -> String, kalender: Calendar = .deutsch,
                              zeitInBlase: Bool = true) -> [Zeile] {
        // zeitInBlase (Ferdinand 17.12.2026, Karte „Uhrzeit wie bei WhatsApp in jeder Blase“): Uhrzeit steht in jeder Blase,
        // Datumszeile ohne Uhrzeit, keine Zeitzeilen nach Pausen mehr (ersetzt „Zeiten ruhiger“ vom 14.12.2026)
        let L = nachrichten.filter { !einstellung.verborgen.contains($0.id) && !($0.at <= einstellung.geleert && einstellung.geleert > 0) }
        var out: [Zeile] = []
        var letzterTag: DateComponents?
        var neu = neuAb
        for (i, m) in L.enumerated() {
            let d = kalender.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: Double(m.at) / 1000))
            if d != letzterTag {
                letzterTag = d
                out.append(.tag(id: m.id, titel: zeitInBlase ? tagTitel(m.at, kalender: kalender)
                                                              : tagTitel(m.at, kalender: kalender) + " " + uhrzeit(m.at, kalender: kalender)))
            } else if !zeitInBlase, i > 0, m.at - L[i - 1].at >= zeitPause {
                out.append(.zeit(id: m.id, titel: uhrzeit(m.at, kalender: kalender)))
            }
            if let n = neu, m.von != ich, m.at > n {
                neu = nil
                out.append(.neu)
            }
            if m.system != nil {
                out.append(.system(id: m.id, text: systemText(m, ich: ich, name: name)))
                continue
            }
            let eigen = m.von == ich
            let nx = i + 1 < L.count ? L[i + 1] : nil
            let ende = nx == nil || nx!.von != m.von || nx!.system != nil || nx!.at - m.at > 300_000
            var absender = false
            if gruppe && !eigen {
                let pv = i > 0 ? L[i - 1] : nil
                let pd = pv.map { kalender.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: Double($0.at) / 1000)) }
                absender = pv == nil || pv!.von != m.von || pv!.system != nil || m.at - pv!.at > 300_000 || pd != d
            }
            out.append(.nachricht(m, eigen: eigen, ende: ende, absender: absender))
        }
        return out
    }

    /// Verlauf aus dem Fenster der letzten Nachrichten mit schon geladenen älteren zusammenführen (`chMerge`)
    public static func zusammenfuehren(alt: [ChatNachricht], neu: [ChatNachricht]) -> [ChatNachricht] {
        guard let erste = neu.first else { return alt.isEmpty ? neu : alt }
        let ids = Set(neu.map(\.id))
        return alt.filter { $0.at < erste.at && !ids.contains($0.id) } + neu
    }

    /// Suche in der Übersicht: Name, Gruppenname oder Mitglied enthält den Suchtext (Akzente egal)
    public static func passt(_ text: String, suche: String) -> Bool {
        let q = suche.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "@", with: "")
        if q.isEmpty { return true }
        return text.range(of: q, options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }

    /// Filter-Kapseln der Übersicht (Ferdinand 14.12.2026, Vorschlag 3): Alle · Ungelesen · Gruppen · Reisen
    public enum Filter: String, CaseIterable, Sendable, Identifiable {
        case alle = "Alle", ungelesen = "Ungelesen", gruppen = "Gruppen", reisen = "Reisen"
        public var id: String { rawValue }
        /// `ungelesen` kommt aus dem App-Modell (Lesestelle + „als ungelesen markiert“)
        public func passt(_ c: Chat, ungelesen: Bool) -> Bool {
            switch self {
            case .alle: return true
            case .ungelesen: return ungelesen
            case .gruppen: return c.gruppe && !c.istReisechat
            case .reisen: return c.istReisechat
            }
        }
    }

    /// Ganzzahlige Millisekunden jetzt
    public static func jetztMs(_ d: Date = Date()) -> Int64 { Int64((d.timeIntervalSince1970 * 1000).rounded()) }
}

extension Calendar {
    /// Gregorianisch, deutsche Wochentage, Zeitzone des Geräts.
    /// Zwischengespeichert (je Zeitzone neu, wichtig auf Reisen): wurde für jede Chat-Zeile und jede Uhrzeit neu gebaut
    public static var deutsch: Calendar {
        let tz = TimeZone.current
        return deutschSpeicher.withLock { k in
            if let k, k.timeZone == tz { return k }
            var n = Calendar(identifier: .gregorian)
            n.locale = Locale(identifier: "de_DE")
            n.timeZone = tz
            k = n
            return n
        }
    }
    private static let deutschSpeicher = Mutex<Calendar?>(nil)
}
