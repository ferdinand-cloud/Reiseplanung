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
        if !l.ort.isEmpty { return Vorschau(wer: wer, text: l.ort, symbol: l.foto ? "camera" : symbol(l.ort)) }
        return Vorschau(wer: "", text: "", symbol: nil)
    }

    /// Letzte Nachricht, wie ich sie in der Übersicht sehe (Web `chLast`, 25.12.2026): nach „Für mich löschen“ der letzten die davor
    /// (`hl`), in Gruppen nie die einer blockierten Person. `geladen` = bekannter Verlauf des Chats
    public static func sicht(_ c: Chat, einstellung e: ChatEinstellung, blockiert: Set<String>, geladen: [ChatNachricht],
                             ich: String, name: (String) -> String) -> Chat {
        guard let l = c.letzte else { return c }
        if let h = e.ersatz, h.at == l.at { return c.mit(letzte: h.vorschau ?? ChatLetzte(text: "", von: "", at: l.at)) }
        guard letzteBlockiert(c, blockiert) else { return c }
        if let m = vorherige(geladen, einstellung: e, weg: [], gruppe: true, blockiert: blockiert) {
            return c.mit(letzte: ChatLetzte(alsLetzte(m, ich: ich, name: name)))
        }
        return c.mit(letzte: ChatLetzte(text: "Nachricht einer blockierten Person", von: "", at: l.at))
    }

    public static func letzteBlockiert(_ c: Chat, _ blockiert: Set<String>) -> Bool {
        c.gruppe && c.letzte.map { blockiert.contains($0.von) } ?? false
    }

    /// neueste noch sichtbare Nachricht (`chVorher`)
    static func vorherige(_ L: [ChatNachricht], einstellung e: ChatEinstellung, weg: Set<String>, gruppe: Bool, blockiert: Set<String>) -> ChatNachricht? {
        for m in L.reversed() {
            if m.at <= e.geleert { return nil }
            if e.verborgen.contains(m.id) || weg.contains(m.id) { continue }
            if gruppe, m.system == nil, blockiert.contains(m.von) { continue }
            return m
        }
        return nil
    }

    /// Nachricht als Vorschau `{t, from, at, place, ph}` (`chAlsLast`)
    static func alsLetzte(_ m: ChatNachricht, ich: String, name: (String) -> String) -> [String: Any] {
        let t = m.system != nil ? systemText(m, ich: ich, name: name) : m.geloescht ? "Nachricht gelöscht"
            : m.umfrage.map { "Abstimmung: " + $0.frage } ?? ChatSenden.zitatText(m)
        return ["t": String(t.prefix(ChatSenden.vorschauMax)), "from": m.system != nil ? "" : m.von, "at": m.at, "place": "", "ph": false]
    }

    /// `hl` zum „Für mich löschen“ von `weg`; nil = die letzte Nachricht des Chats ist nicht dabei (`chHlNeu`)
    public static func ersatz(_ c: Chat, geladen L: [ChatNachricht], einstellung e: ChatEinstellung, weg: Set<String>, blockiert: Set<String>,
                              ich: String, name: (String) -> String) -> [String: Any]? {
        guard let l = L.last, let z = c.letzte, l.at == z.at, weg.contains(l.id) || e.verborgen.contains(l.id) else { return nil }
        let m = vorherige(L, einstellung: e, weg: weg, gruppe: c.gruppe, blockiert: blockiert)
        return ["at": l.at, "v": m.map { alsLetzte($0, ich: ich, name: name) as Any } ?? NSNull()]
    }

    /// Zweier-Chats, deren Online-Punkt beobachtet wird: fixierte und die `hoechstens` neuesten (Ferdinand 25.12.2026, Web PRLMAX)
    public static func onlinePartner(_ chats: [Chat], ich: String, hoechstens: Int = 30, einstellung: (Chat) -> ChatEinstellung) -> [String] {
        var n = 0, out: [String] = []
        for c in chats.sorted(by: { $0.at != $1.at ? $0.at > $1.at : $0.id < $1.id }) where !c.gruppe {
            let e = einstellung(c), p = c.partner(ich: ich)
            if p.isEmpty || ausgeblendet(c, e) { continue }
            if n < hoechstens || e.fixiertAt > 0 { out.append(p); n += 1 }
        }
        return out
    }

    /// Symbol zur letzten Nachricht ohne Text (Web `chLastIc`): vorher stand auch bei Kontakt, PDF, Reise und Tag die Ortsnadel
    static func symbol(_ ort: String) -> String {
        if ort.hasPrefix("PDF · ") { return "doc" }
        if ort.hasPrefix("Kontakt · ") { return "person.crop.circle" }
        if ort.hasPrefix("Reise · ") { return "suitcase" }
        if ort.hasPrefix("Tag ") || ort.hasPrefix("Gruppe · "), ort.contains(" · ") { return "calendar" }
        return "mappin"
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

    /// Beitritte laut Systemzeilen „hat … hinzugefügt“ im Verlauf – für alle, die vor `jn` (25.12.2026) dazukamen
    public static func beitritte(_ nachrichten: [ChatNachricht]) -> [String: Int64] {
        var o: [String: Int64] = [:]
        for m in nachrichten { if let s = m.system, s.art == "add" { for u in s.personen { o[u] = max(o[u] ?? 0, m.at) } } }
        return o
    }

    /// Mitglieder zum Zeitpunkt einer Nachricht (`rdDamals`): wer später dazukam, zählt nicht mit – sonst wurden blaue Haken wieder grau
    static func damals(_ c: Chat, at: Int64, beitritte: [String: Int64]) -> [String] {
        guard c.gruppe else { return c.mitglieder }
        return c.mitglieder.filter { max(c.beitritt[$0] ?? 0, beitritte[$0] ?? 0) <= at }
    }

    /// Zustand einer eigenen Nachricht (`rdState`): gelesen erst, wenn ALLE anderen gelesen haben.
    /// `gelesenVon` = gelesene Stellen der anderen (nur sichtbar, wenn beide Lesebestätigungen an haben; -1 = verweigert).
    public static func haken(_ m: ChatNachricht, chat: Chat, ich: String, gelesenVon: [String: Int64], lesebestaetigungAn: Bool,
                             beitritte: [String: Int64] = [:]) -> Haken {
        guard m.von == ich, m.system == nil else { return .keiner }
        let andere = damals(chat, at: m.at, beitritte: beitritte).filter { $0 != ich }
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
    public static func info(_ m: ChatNachricht, chat: Chat, ich: String, gelesenVon: [String: Int64], lesebestaetigungAn: Bool,
                            beitritte: [String: Int64] = [:]) -> (gelesen: [String], zugestellt: [String], offen: [String]) {
        let andere = damals(chat, at: m.at, beitritte: beitritte).filter { $0 != ich }
        let rd = lesebestaetigungAn ? gelesenVon : [:]
        let g = andere.filter { (rd[$0] ?? 0) >= m.at }
        let z = andere.filter { !g.contains($0) && (chat.zugestellt[$0] ?? 0) >= m.at }
        let o = andere.filter { !g.contains($0) && !z.contains($0) }
        return (g, z, o)
    }

    // MARK: Lesezeiten und Zustellzeiten (Ferdinand 19.12.2026)
    // Gespeichert wird je Person eine kurze Liste von Zeitpunkten: `rd/{uid}.h` (neue Nachrichten gelesen) und
    // `chats.dlh.{uid}` (neue Nachrichten zugestellt). Die Zeit einer Nachricht ist der kleinste Eintrag ab ihrer Sendezeit.

    public static let lesezeitenHoechstens = 50
    public static let zustellzeitenHoechstens = 20

    /// Liste um einen Zeitpunkt ergänzen: aufsteigend, ohne Doppelte, nur die letzten `hoechstens`
    public static func zeitenErgaenzt(_ alt: [Int64], um at: Int64, hoechstens: Int) -> [Int64] {
        var s = Set(alt.filter { $0 > 0 })
        if at > 0 { s.insert(at) }
        return Array(s.sorted().suffix(max(1, hoechstens)))
    }

    /// Kleinster Zeitpunkt ab `at` (nil = nicht bekannt: ältere Nachricht oder alte App-Version)
    public static func zeitpunkt(ab at: Int64, in zeiten: [Int64]) -> Int64? {
        zeiten.filter { $0 >= at }.min()
    }

    /// Lesezeit einer Nachricht für eine Person: genau, wenn ein Eintrag in `zeiten` (`rd/{uid}.h`) dazu passt. Fehlt er (vor dem 19.12.2026
    /// gelesen oder alte App-Version beim Gegenüber), die späteste mögliche Zeit: die nächste eigene Nachricht dieser Person danach (wer
    /// antwortet, hat gelesen) bzw. ihre Lesestelle. Immer der früheste dieser Zeitpunkte ab der Sendezeit – so bekommt eine alte Nachricht
    /// nie die Zeit eines viel späteren Lesens (Ferdinand 19.12.2026: neben den Haken steht immer eine Uhrzeit).
    public static func lesezeit(ab at: Int64, von uid: String, zeiten: [Int64], stelle: Int64, nachrichten: [ChatNachricht]) -> Int64? {
        let antwort = nachrichten.lazy.filter { $0.von == uid && $0.system == nil && $0.at > at }.map(\.at).min()
        return [zeitpunkt(ab: at, in: zeiten), antwort, stelle >= at && stelle > 0 ? stelle : nil].compactMap { $0 }.min()
    }

    /// Was beim Wischen nach links neben einer Nachricht im Zweier-Chat steht
    public struct Lesemarke: Sendable, Equatable {
        /// .gelesen = zwei blaue Haken, .zugestellt = zwei graue, .keiner = ohne Haken
        public let haken: Haken
        public let zeit: Int64?
        public var leer: Bool { haken == .keiner && zeit == nil }
        public init(haken: Haken, zeit: Int64?) { self.haken = haken; self.zeit = zeit }
    }

    /// Eigene Nachricht: gelesen (blau) mit Lesezeit des Gegenübers, sonst zugestellt (grau) mit Zustellzeit, sonst nichts.
    /// Fremde Nachricht: die eigene Lesezeit ohne Haken. `lesezeiten` = `rd/{uid}.h` je Person (auch die eigene),
    /// `nachrichten` = geladener Verlauf (für die späteste mögliche Lesezeit, siehe `lesezeit`).
    public static func lesemarke(_ m: ChatNachricht, chat: Chat, ich: String, gelesenVon: [String: Int64],
                                 lesezeiten: [String: [Int64]], lesebestaetigungAn: Bool, nachrichten: [ChatNachricht] = []) -> Lesemarke {
        guard m.system == nil else { return Lesemarke(haken: .keiner, zeit: nil) }
        guard m.von == ich else { 
            return Lesemarke(haken: .keiner, zeit: lesezeit(ab: m.at, von: ich, zeiten: lesezeiten[ich] ?? [], stelle: 0, nachrichten: nachrichten))
        }
        let p = chat.partner(ich: ich)
        guard !p.isEmpty else { return Lesemarke(haken: .keiner, zeit: nil) }
        let r = gelesenVon[p] ?? 0
        if lesebestaetigungAn && r >= m.at {
            return Lesemarke(haken: .gelesen, zeit: lesezeit(ab: m.at, von: p, zeiten: lesezeiten[p] ?? [], stelle: r, nachrichten: nachrichten))
        }
        if (chat.zugestellt[p] ?? 0) >= m.at || r >= m.at {
            return Lesemarke(haken: .zugestellt, zeit: zeitpunkt(ab: m.at, in: chat.zustellzeiten[p] ?? []))
        }
        return Lesemarke(haken: .keiner, zeit: nil)
    }

    /// Uhrzeit der Lesemarke: am Tag des Sendens nur „21:55“, sonst mit Wochentag („Sa. 7:12“; Stunden einstellig wie an den Blasen)
    public static func lesezeitText(_ ms: Int64, gesendet: Int64, kalender: Calendar = .deutsch) -> String {
        let d = Date(timeIntervalSince1970: Double(ms) / 1000), s = Date(timeIntervalSince1970: Double(gesendet) / 1000)
        let uhr = uhrzeit(ms, kalender: kalender)
        if kalender.isDate(d, inSameDayAs: s) { return uhr }
        let tag = d.formatted(Date.FormatStyle(locale: Locale(identifier: "de_DE"), calendar: kalender, timeZone: kalender.timeZone).weekday(.abbreviated))
        return "\(tag) \(uhr)"
    }

    /// Eine Person auf der Seite „Nachrichteninfo“ mit Lese- bzw. Zustellzeit (nil = Zeit nicht bekannt)
    public struct InfoEintrag: Sendable, Equatable, Identifiable {
        public let uid: String
        public let zeit: Int64?
        public var id: String { uid }
        public init(uid: String, zeit: Int64?) { self.uid = uid; self.zeit = zeit }
    }

    /// Nachrichteninfo mit Zeiten (Entwurf A, Ferdinand 19.12.2026): gelesen von (mit Lesezeit), zugestellt an (mit Zustellzeit), offen.
    /// Sortiert nach Zeit, Unbekannte hinten.
    public static func infoMitZeiten(_ m: ChatNachricht, chat: Chat, ich: String, gelesenVon: [String: Int64],
                                     lesezeiten: [String: [Int64]], lesebestaetigungAn: Bool, nachrichten: [ChatNachricht] = [])
        -> (gelesen: [InfoEintrag], zugestellt: [InfoEintrag], offen: [InfoEintrag]) {
        let i = info(m, chat: chat, ich: ich, gelesenVon: gelesenVon, lesebestaetigungAn: lesebestaetigungAn, beitritte: beitritte(nachrichten))
        func sortiert(_ l: [InfoEintrag]) -> [InfoEintrag] {
            l.enumerated().sorted { a, b in
                switch (a.element.zeit, b.element.zeit) {
                case let (x?, y?): return x != y ? x < y : a.offset < b.offset
                case (_?, nil): return true
                case (nil, _?): return false
                default: return a.offset < b.offset
                }
            }.map(\.element)
        }
        let g = i.gelesen.map { InfoEintrag(uid: $0, zeit: lesezeit(ab: m.at, von: $0, zeiten: lesezeiten[$0] ?? [], stelle: gelesenVon[$0] ?? 0,
                                                 nachrichten: nachrichten)) }
        let z = i.zugestellt.map { InfoEintrag(uid: $0, zeit: zeitpunkt(ab: m.at, in: chat.zustellzeiten[$0] ?? [])) }
        return (sortiert(g), sortiert(z), i.offen.map { InfoEintrag(uid: $0, zeit: nil) })
    }

    /// Zeit auf der Nachrichteninfo wie WhatsApp: heute nur die Uhrzeit, sonst „gestern“ bzw. „17.12.26“ davor
    public static func infoZeit(_ ms: Int64, jetzt: Date = Date(), kalender: Calendar = .deutsch) -> (tag: String, uhr: String) {
        let d = Date(timeIntervalSince1970: Double(ms) / 1000)
        let uhr = uhrzeit(ms, kalender: kalender)
        if kalender.isDate(d, inSameDayAs: jetzt) { return ("", uhr) }
        if let g = kalender.date(byAdding: .day, value: -1, to: jetzt), kalender.isDate(d, inSameDayAs: g) { return ("gestern", uhr) }
        let t = kalender.dateComponents([.day, .month, .year], from: d)
        return (String(format: "%02d.%02d.%02d", t.day ?? 0, t.month ?? 0, (t.year ?? 0) % 100), uhr)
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
        case "pic": return "\(wer)\(hat) das Gruppenbild \(s.name == "weg" ? "entfernt" : "geändert")"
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
            && m.reise == nil && m.kontakt == nil && m.dokument == nil && m.story == nil && m.einmal == nil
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
        /// `anfang`/`ende` = erste/letzte Blase einer Folge (gleicher Absender, höchstens 5 min Abstand, gleicher Tag) – daraus
        /// die kleinen Ecken der „Weichen Folge“ (25.12.2026); `absender` = Name darüber (Gruppen)
        case nachricht(ChatNachricht, eigen: Bool, ende: Bool, absender: Bool, anfang: Bool)

        public var id: String {
            switch self {
            case .tag(let id, _): return "tag-" + id
            case .zeit(let id, _): return "zeit-" + id
            case .neu: return "neu"
            case .system(let id, _): return id
            case .nachricht(let m, _, _, _, _): return m.id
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
            let pv = i > 0 ? L[i - 1] : nil
            func tag(_ n: ChatNachricht) -> DateComponents { kalender.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: Double(n.at) / 1000)) }
            let ende = nx == nil || nx!.von != m.von || nx!.system != nil || nx!.at - m.at > 300_000 || tag(nx!) != d
            let anfang = pv == nil || pv!.von != m.von || pv!.system != nil || m.at - pv!.at > 300_000 || tag(pv!) != d
            let absender = gruppe && !eigen && anfang
            out.append(.nachricht(m, eigen: eigen, ende: ende, absender: absender, anfang: anfang))
        }
        return out
    }

    /// Beim Öffnen nur die neuesten `seite` Nachrichten zeigen, den Rest (aus der dauerhaften Ablage) als Reserve fürs
    /// Hochscrollen (Ferdinand 20.12.2026: 537 Nachrichten auf einmal im LazyVStack froren die iPhone-App ein).
    /// Sortiert nach Zeit (gleiche Zeit nach Kennung), doppelte Kennungen nur einmal (die spätere Fassung gewinnt).
    public static func beimOeffnen(_ alle: [ChatNachricht], seite: Int = seite) -> (zeigen: [ChatNachricht], reserve: [ChatNachricht]) {
        var je: [String: ChatNachricht] = [:]
        for m in alle { je[m.id] = m }
        let s = je.values.sorted { $0.at == $1.at ? $0.id < $1.id : $0.at < $1.at }
        guard s.count > seite else { return (s, []) }
        return (Array(s.suffix(seite)), Array(s.dropLast(seite)))
    }

    /// Verlauf aus dem Fenster der letzten Nachrichten mit schon geladenen älteren zusammenführen (`chMerge`)
    public static func zusammenfuehren(alt: [ChatNachricht], neu: [ChatNachricht]) -> [ChatNachricht] {
        guard let erste = neu.first else { return alt.isEmpty ? neu : alt }
        let ids = Set(neu.map(\.id))
        return alt.filter { $0.at < erste.at && !ids.contains($0.id) } + neu
    }

    /// Lücke zwischen dem bekannten Verlauf und dem neuen Fenster (Nachtprüfung 25.12.2026): kamen seit dem letzten Öffnen
    /// mehr als `seite` Nachrichten, fehlt der Teil dazwischen. Grenzen (beide ausgeschlossen) der fehlenden Nachrichten, nil = keine Lücke.
    public static func luecke(alt: [ChatNachricht], neu: [ChatNachricht], seite: Int = seite) -> (nach: Int64, vor: Int64)? {
        guard neu.count >= seite, let erste = neu.first, let letzte = alt.map(\.at).max(), letzte < erste.at else { return nil }
        return (letzte, erste.at)
    }

    /// Verlauf auf dem Gerät: Bis wohin ist er vom Anfang an lückenlos, wenn der Server das Fenster der neuesten Nachrichten meldet
    /// (`fenster` = ihre Zeiten, aufsteigend)? nil = unverändert, zwischen beiden fehlt noch etwas.
    public static func lueckenlos(bisher: Int64, fenster: [Int64], seite: Int = seite) -> Int64? {
        guard let erste = fenster.first, let letzte = fenster.last, letzte > bisher else { return nil }
        return fenster.count < seite || erste <= bisher ? letzte : nil
    }

    /// Nachricht für mich noch zu sehen? (nicht „Für mich gelöscht“, nicht vor „Chat leeren“, nicht für alle gelöscht) – Suche der Übersicht
    public static func sichtbar(_ m: ChatNachricht, _ e: ChatEinstellung) -> Bool {
        !m.geloescht && !e.verborgen.contains(m.id) && !(e.geleert > 0 && m.at <= e.geleert)
    }

    /// Stehen über der ältesten geladenen Nachricht noch sichtbare? Nach „Chat leeren“ liegt davor nichts mehr – kein Ladekreis
    public static func aeltereSichtbar(aelteste: Int64, geleert: Int64) -> Bool { geleert <= 0 || aelteste > geleert }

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
