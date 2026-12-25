import SwiftUI
import UIKit
import YovamoKern

// Bildvergleich mit der Web-App (Vorschau.swift): Chat-Seiten mit festen Beispieldaten, ohne Firebase.
// Gleiche Daten wie tests/vergleich/chat-bilder.mjs (anna, Lissabon 2027, Ludwig, Clara).

func chatVorschau(_ name: String) -> AnyView? {
    guard name.hasPrefix("chat-") else { return nil }
    ChatBeispiel.fuellen()
    let m = ChatModell.shared
    switch name {
    case "chat-liste":
        return AnyView(ChatSeite(uid: ChatBeispiel.ich, reisen: ReisenModell()))
    case "chat-ablauf":
        // Oberflächentests (YovamoUITests/ChatAblaufTests): Chat-Reiter wie in der App (TabView), dazu
        // „Lissabon 2027“ und „Ludwig“ fixiert, „Clara“ archiviert
        m.lokal["g_lissabon"] = { var e = ChatEinstellung(); e.fixiertAt = 2; return e }()
        m.lokal["u2_u_me"] = { var e = ChatEinstellung(); e.fixiertAt = 1; return e }()
        m.lokal["u3_u_me"] = { var e = ChatEinstellung(); e.archiviert = true; return e }()
        return AnyView(TabView {
            Tab("Chats", systemImage: "bubble.left") { ChatSeite(uid: ChatBeispiel.ich, reisen: ReisenModell()) }
            Tab("Profil", systemImage: "person") { Text("Profil") }
        }
        .tabBarMinimizeBehavior(.never)
        // Leiste beim Scrollen kleiner wie in der App (Hauptseiten): für testChatScrollenLaesstLeisteGross
        .task { try? await Task.sleep(for: .milliseconds(400)); LeisteGroesse.shared.einrichten() })
    case "chat-foto":
        // Oberflächentests „Foto …“ (17.12.2026): nur Foto-Nachricht + Antwort darauf, Chat direkt offen – kurzer Baum,
        // kein Hinscrollen (im vollen Verlauf liefen die Abfragen im Sammellauf in Zeitüberschreitungen)
        GespraechModell.vorschau["u1_u_me"] = GespraechModell.vorschau["u1_u_me"]?.filter { ["m6", "m6f", "m6r", "m6g"].contains($0.id) }
        ChatModell.shared.geladen = GespraechModell.vorschau
        return AnyView(NavigationStack { GespraechAnsicht(cid: "u1_u_me", modell: m, reisen: []) })
    case "chat-plus":
        // Oberflächentest „Fotos hochwischen wie WhatsApp“ (19.12.2026): kurzer Chat, Plus mit Beispiel-Raster
        // (60 farbige Fotos ohne Fotozugriff und ohne Rückfrage von iOS)
        ChatPlusVorschau.beispiel = true
        GespraechModell.vorschau["u1_u_me"] = GespraechModell.vorschau["u1_u_me"]?.filter { ["m6", "m6f", "m6r", "m6g"].contains($0.id) }
        ChatModell.shared.geladen = GespraechModell.vorschau
        return AnyView(NavigationStack { GespraechAnsicht(cid: "u1_u_me", modell: m, reisen: []) })
    case "chat-fixiert":
        // Oberflächentest „Fixierte Nachricht“ (19.12.2026): Ludwig mit fixierter Nachricht „Ludwig 28“, Chat direkt offen
        let chats = m.chats.map { c -> Chat in
            guard c.id == "u2_u_me" else { return c }
            let n = Int64(Date().timeIntervalSince1970 * 1000)
            return Chat(id: c.id, felder: ["members": ["u2", ChatBeispiel.ich], "names": ["u2": "Ludwig"], "at": n - 90_000_000,
                                           "pin": ["id": "l28", "t": "Ludwig 28: Tipp Nummer 28 für New York", "from": "u2"] as [String: Any]],
                        ich: ChatBeispiel.ich)
        }
        m.vorschauFuellen(ich: ChatBeispiel.ich, chats: chats, gelesen: m.gelesen)
        ChatModell.shared.geladen = GespraechModell.vorschau
        return AnyView(NavigationStack { GespraechAnsicht(cid: "u2_u_me", modell: m, reisen: []) })
    case "chat-tippt":
        // Oberflächentest „Tippt …“ (25.12.2026): Ludwig schreibt gerade (typ ~50 s in der Zukunft, damit die Blase im Test sicher steht)
        let chats = m.chats.map { c -> Chat in
            guard c.id == "u2_u_me" else { return c }
            let n = Int64(Date().timeIntervalSince1970 * 1000)
            return Chat(id: c.id, felder: ["members": ["u2", ChatBeispiel.ich], "names": ["u2": "Ludwig"], "at": n - 90_000_000,
                                           "typ": ["u2": n + 50_000] as [String: Any]],
                        ich: ChatBeispiel.ich)
        }
        m.vorschauFuellen(ich: ChatBeispiel.ich, chats: chats, gelesen: m.gelesen)
        ChatModell.shared.geladen = GespraechModell.vorschau
        return AnyView(NavigationStack { GespraechAnsicht(cid: "u2_u_me", modell: m, reisen: []) })
    case "chat-sprache":
        // Oberflächentest „Tempo der Sprachnachricht“ (25.12.2026): zwei Sprachnachrichten (von Ludwig und eigene), der Ton
        // (60 s leiser Sinus) liegt wie nach dem ersten Abspielen in der Ablage auf dem Gerät, darum kein Netz nötig
        let nun = Int64(Date().timeIntervalSince1970 * 1000)
        for id in ["vbeispiel1", "vbeispiel2"] { ChatTonAblage.ablegen(cid: "u2_u_me", id: id, ChatBeispiel.tonWav(sekunden: 60)) }
        let vo: (String) -> [String: Any] = { ["id": $0, "st": 1, "n": 1, "d": 60, "mt": "audio/wav", "wv": "246875321358964213579864"] }
        GespraechModell.vorschau["u2_u_me"] = [
            ChatNachricht(id: "s1", felder: ["from": "u2", "at": nun - 240_000, "t": "Hör mal kurz rein"]),
            ChatNachricht(id: "s2", felder: ["from": "u2", "at": nun - 180_000, "t": "", "vo": vo("vbeispiel1")]),
            ChatNachricht(id: "s3", felder: ["from": ChatBeispiel.ich, "at": nun - 60_000, "t": "", "vo": vo("vbeispiel2")]),
        ]
        ChatModell.shared.geladen = GespraechModell.vorschau
        return AnyView(NavigationStack { GespraechAnsicht(cid: "u2_u_me", modell: m, reisen: []) })
    case "chat-lang":
        // Oberflächentest „Langer gespeicherter Verlauf“ (20.12.2026): Ludwig mit 550 Nachrichten aus der Ablage auf dem iPhone,
        // unterschiedlich lang, Antworten, über 18 Tage – wie der Chat, der die App beim Öffnen einfror. Startet in der Übersicht.
        let n0 = Int64(Date().timeIntervalSince1970 * 1000) - 18 * 86_400_000
        GespraechModell.vorschau["u2_u_me"] = nil
        ChatModell.shared.geladen["u2_u_me"] = nil
        GespraechModell.vorschauAblage["u2_u_me"] = (0..<550).map { i in
            var f: [String: Any] = ["from": i % 3 == 0 ? ChatBeispiel.ich : "u2", "at": n0 + Int64(i) * 2_800_000,
                                    "t": "Lang \(i): " + String(repeating: "Tipp für New York ", count: 1 + (i * 7) % 12)]
            if i % 11 == 5 { f["re"] = ["id": "lang\(i - 3)", "from": "u2", "t": "Lang \(i - 3)"] }
            return ChatNachricht(id: "lang\(i)", felder: f)
        }
        return AnyView(TabView {
            Tab("Chats", systemImage: "bubble.left") { ChatSeite(uid: ChatBeispiel.ich, reisen: ReisenModell()) }
        })
    case "chat-bearbeiten":
        // Oberflächentest „Fotos bearbeiten“ (19.12.2026): großes Foto (2400 × 1800) wie aus der Mediathek, scharf und zoombar
        return AnyView(BearbeitenVorschau())
    case "chat-neu-kommt":
        // Oberflächentest Tastatur-Fall 9/11 (25.12.2026): Lissabon offen, 0,15 s nach dem Antippen des Felds (Tastatur fährt
        // gerade hoch) kommt eine neue Nachricht von Ludwig
        GespraechModell.vorschauSpaeter["g_lissabon"] = (0.15, ChatNachricht(id: "g9", felder: [
            "from": "u2", "t": "Gerade angekommen, bis gleich!", "at": Int64(Date().timeIntervalSince1970 * 1000)]))
        return AnyView(NavigationStack { GespraechAnsicht(cid: "g_lissabon", modell: m, reisen: []) })
    case "chat-spaet-kommt":
        // Oberflächentest Tastatur-Fall 13 (25.12.2026): wie oben, aber erst 1,5 s nach dem Antippen (nach allen Nachprüfungen)
        // eine lange Nachricht – der Inhalt wächst unter der offenen Tastatur, das Ende muss über dem Feld bleiben
        GespraechModell.vorschauSpaeter["g_lissabon"] = (1.5, ChatNachricht(id: "g9", felder: [
            "from": "u2", "t": "Später Nachzügler: " + String(repeating: "Wir treffen uns am Bahnhof Rossio. ", count: 8),
            "at": Int64(Date().timeIntervalSince1970 * 1000)]))
        return AnyView(NavigationStack { GespraechAnsicht(cid: "g_lissabon", modell: m, reisen: []) })
    case "chat-mitteilung":
        // Oberflächentest Tastatur-Fall 10 (25.12.2026): Start direkt im Chat wie aus einer Mitteilung (springeZu = neueste),
        // Verlauf kommt nach 0,6 s wie vom Server (der Sprung hängt am Ende des Ladens)
        GespraechModell.vorschauVerzoegert["u1_u_me"] = 0.6
        return AnyView(NavigationStack { GespraechAnsicht(cid: "u1_u_me", modell: m, reisen: [], springeZu: "m7") })
    case "chat-neu-ungelesen":
        // Oberflächentest Tastatur-Fall 12 (25.12.2026): anna ungelesen, Verlauf kommt nach 0,6 s wie vom Server → der Chat
        // springt an „Neue Nachrichten“ (in den übrigen Vorschauen ist der Verlauf sofort da, der Sprung greift dort nie)
        // Gelesen bis vor „Wie schön!“: drei neue Nachrichten (Antwort, Foto, „Bis morgen …“), die Trennlinie steht nah am Ende
        // wie im Alltag (gelesenBis 0 = alles neu, Trennlinie ganz oben außerhalb des Bilds)
        GespraechModell.vorschauVerzoegert["u1_u_me"] = 0.6
        let jetzt = Int64(Date().timeIntervalSince1970 * 1000)
        var gel = m.gelesen
        gel["u1_u_me"] = jetzt - 5_500_000
        m.vorschauFuellen(ich: ChatBeispiel.ich, chats: m.chats, gelesen: gel)
        return AnyView(NavigationStack { GespraechAnsicht(cid: "u1_u_me", modell: m, reisen: []) })
    case "chat-viel":
        return AnyView(NavigationStack { GespraechAnsicht(cid: "u2_u_me", modell: m, reisen: []) })
    case "chat-verlauf":
        return AnyView(NavigationStack { GespraechAnsicht(cid: "u1_u_me", modell: m, reisen: [ChatBeispiel.reise]) })
    case "chat-emoji":
        // Oberflächentest „Einzelne Emojis groß“ (25.12.2026): 1, 2 und 3 Emojis, vier und mit Text als normale Blase
        let n = Int64(Date().timeIntervalSince1970 * 1000)
        GespraechModell.vorschau["u1_u_me"] = [
            ("e1", "u1", "🥰"), ("e2", "u1", "👍🏽 ❤️"), ("e3", "u1", "👨‍👩‍👧🇩🇪🎉"), ("e4", "u1", "😂😂😂😂"), ("e5", "u1", "Schön 😍"), ("e6", ChatBeispiel.ich, "❤️")
        ].enumerated().map { i, x in ChatNachricht(id: x.0, felder: ["from": x.1, "t": x.2, "at": n - 60_000 + Int64(i) * 5_000]) }
        ChatModell.shared.geladen = GespraechModell.vorschau
        return AnyView(NavigationStack { GespraechAnsicht(cid: "u1_u_me", modell: m, reisen: []) })
    case "chat-gruppe":
        return AnyView(NavigationStack { GespraechAnsicht(cid: "g_lissabon", modell: m, reisen: []) })
    case "chat-info":
        return AnyView(NavigationStack { ChatInfo(cid: "u1_u_me", modell: m, g: GespraechModell(cid: "u1_u_me"), reisen: [], zurListe: {}) })
    case "chat-info-gruppe":
        return AnyView(NavigationStack { ChatInfo(cid: "g_lissabon", modell: m, g: GespraechModell(cid: "g_lissabon"), reisen: [], zurListe: {}) })
    case "chat-anfragen", "chat-anfrage":
        // Chat-Anfrage zu einer Ankündigung (rq): Liste mit Zeile „Anfragen“ bzw. Gespräch mit Banner
        let n = Int64(Date().timeIntervalSince1970 * 1000)
        let rq = Chat(id: "u9_u_me", felder: ["members": ["u9", ChatBeispiel.ich], "names": ["u9": "Jonas"], "at": n - 120_000,
                                              "last": ["t": "Hallo! Für Lissabon hätte ich ein paar Tipps.", "from": "u9", "at": n - 120_000],
                                              "rq": ["by": "u9", "p": "p1", "z": "Lissabon", "via": "u1", "vian": "anna"] as [String: Any]],
                      ich: ChatBeispiel.ich)
        m.vorschauFuellen(ich: ChatBeispiel.ich, chats: m.chats + [rq], gelesen: [:])
        if name == "chat-anfragen" { return AnyView(ChatSeite(uid: ChatBeispiel.ich, reisen: ReisenModell())) }
        return AnyView(NavigationStack { GespraechAnsicht(cid: "u9_u_me", modell: m, reisen: []) })
    case "chat-info-reisechat":
        // Reisechat-Info (Vorschlag A, Ferdinand 16.12.): Kreise Karte · Planer · Suchen · Stumm
        let n = Int64(Date().timeIntervalSince1970 * 1000)
        let rc = Chat(id: "gtttest", felder: ["grp": true, "trip": "t_test", "members": [ChatBeispiel.ich, "u1", "u2"],
                                              "names": ["u1": "anna", "u2": "Ludwig"], "at": n - 7_200_000], ich: ChatBeispiel.ich)
        m.vorschauFuellen(ich: ChatBeispiel.ich, chats: m.chats + [rc], gelesen: [:])
        return AnyView(NavigationStack {
            ChatInfo(cid: "gtttest", modell: m, g: GespraechModell(cid: "gtttest"), reisen: [ChatBeispiel.reiseGemeinsam], zurListe: {})
                .environment(\.reiseAufKarte, { @MainActor @Sendable _, _ in })
        })
    case "chat-neu":
        // wie in der App von der Übersicht aus geöffnet (Zurück links, kein Blatt → kein ×)
        return AnyView(NavigationStack {
            ChatListe(modell: m, reisen: [], suche: "", archiv: false)
                .navigationTitle("Chats")
                .navigationDestination(isPresented: .constant(true)) { NeuerChatSeite(modell: m) { _ in } }
        })
    case "chat-abstimmung-neu":
        return AnyView(NavigationStack { GespraechAnsicht(cid: "u1_u_me", modell: m, reisen: []) }
            .sheet(isPresented: .constant(true)) { UmfrageNeu { _, _, _ in true } })
    case "chat-reise-teilen":
        let k = ChatBeispiel.reise
        return AnyView(NavigationStack { GespraechAnsicht(cid: "u1_u_me", modell: m, reisen: [k]) }
            .sheet(isPresented: .constant(true)) {
                ReiseTeilenWahl(reisen: [k], ich: ChatBeispiel.ich, chatMitglieder: ["u1", ChatBeispiel.ich], name: { m.name($0) }) { _, _ in }
            })
    case "chat-suche":
        // Suche wie Web-Bild 11: Abschnitte „Chats“ und „Nachrichten“. Ist die Hauptseite „Chats“ (Reiter) mit eingegebenem
        // Suchwort – wie chat-liste ohne Zurück und ohne ×, rechts oben „+“
        return AnyView(NavigationStack {
            ChatListe(modell: m, reisen: [], suche: "an", archiv: false)
                .navigationTitle("Chats")
                .navigationBarTitleDisplayMode(.large)
                .searchable(text: .constant("an"), placement: .navigationBarDrawer(displayMode: .always), prompt: "Suchen")
                .toolbar { ToolbarItem(placement: .topBarTrailing) { Button {} label: { Image(systemName: "plus") } } }
        })
    case "chat-reise-rolle":
        // zweiter Schritt wie die Web-App (cxTripDraw): Reise oben, darunter „anna bekommt die Reise“ und die Rollen
        return AnyView(NavigationStack { GespraechAnsicht(cid: "u1_u_me", modell: m, reisen: [ChatBeispiel.reise]) }
            .sheet(isPresented: .constant(true)) {
                // in der App per Push aus der Reise-Liste des Blatts: ‹ Zurück links, daher kein × (Ferdinand 13.12. 20:44).
                // Gleicher Stapel wie in der App, Reise vorgewählt (VorschauGeschoben im Blatt zeigte kein Blatt)
                ReiseTeilenWahl(reisen: [ChatBeispiel.reise], ich: ChatBeispiel.ich, chatMitglieder: ["u1", ChatBeispiel.ich],
                                name: { m.name($0) }, vorgewaehlt: ChatBeispiel.reise) { _, _ in }
            })
    case "chat-tipps":
        // „Freunde nach Tipps fragen“ (askHTML): Bereich von unten, Wahl „Auswahl“ zeigt die Freunde
        FreundeModell.shared.vorschau(ich: ChatBeispiel.ich, freunde: ["u1", "u2"])
        return AnyView(Color(uiColor: .systemBackground)
            .sheet(isPresented: .constant(true)) { TippsHolenBlatt(name: "New York", untertitel: "Ziel · 4 Orte gemerkt") })
    default:
        return nil
    }
}

enum ChatBeispiel {
    static let ich = "u_me"
    /// Beispielreise (Daten und Ziele stehen wie im echten Dokument im JSON-Text)
    /// Reise des Vorschau-Reisechats „gtttest“ (läuft gerade, drei Mitreisende)
    static var reiseGemeinsam: ReiseKopf {
        let json = "{\"name\":\"Testreise\",\"start\":\"\(tag(-2))\",\"end\":\"\(tag(3))\",\"orte\":[{\"n\":\"New York\"}]}"
        return ReiseKopf(id: "t_test", felder: ["name": "Testreise", "json": json, "members": [ich, "u1", "u2"], "owner": ich])
    }

    static var reise: ReiseKopf {
        let json = "{\"name\":\"Testreise\",\"start\":\"\(tag(-2))\",\"end\":\"\(tag(3))\",\"orte\":[{\"n\":\"New York\"}],\"places\":{\"p1\":{\"n\":\"Katz Deli\",\"c\":\"essen\",\"la\":40.7223,\"lo\":-73.9874}}}"
        return ReiseKopf(id: "t_test", felder: ["name": "Testreise", "json": json, "members": [ich], "owner": ich])
    }

    /// für #Preview: Seite mit Beispieldaten
    static func ansicht(_ name: String) -> AnyView {
        chatVorschau(name) ?? AnyView(Text("Vorschau „\(name)“ fehlt"))
    }

    static func tag(_ n: Int) -> String {
        let d = Calendar.current.date(byAdding: .day, value: n, to: Date()) ?? Date()
        let k = Calendar.current.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", k.year ?? 2026, k.month ?? 1, k.day ?? 1)
    }

    /// Beispielfoto hochkant (3:4) als data-URL, ohne Datei im Paket
    static let hochkantFoto: String = {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        let b = UIGraphicsImageRenderer(size: CGSize(width: 90, height: 120), format: f).image { k in
            UIColor(red: 0.30, green: 0.45, blue: 0.75, alpha: 1).setFill()
            k.fill(CGRect(x: 0, y: 0, width: 90, height: 120))
            UIColor(red: 0.95, green: 0.75, blue: 0.35, alpha: 1).setFill()
            k.cgContext.fillEllipse(in: CGRect(x: 25, y: 20, width: 40, height: 40))
            UIColor(red: 0.25, green: 0.55, blue: 0.35, alpha: 1).setFill()
            k.fill(CGRect(x: 0, y: 80, width: 90, height: 40))
        }
        return "data:image/jpeg;base64," + (b.jpegData(compressionQuality: 0.7)?.base64EncodedString() ?? "")
    }()

    /// zweites Beispielfoto quer (4:3) für die Fotoansicht (Vorschauleiste, Blättern; 18.12.2026)
    static let querFoto: String = {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        let b = UIGraphicsImageRenderer(size: CGSize(width: 120, height: 90), format: f).image { k in
            UIColor(red: 0.85, green: 0.55, blue: 0.45, alpha: 1).setFill()
            k.fill(CGRect(x: 0, y: 0, width: 120, height: 90))
            UIColor(red: 0.98, green: 0.92, blue: 0.80, alpha: 1).setFill()
            k.fill(CGRect(x: 15, y: 40, width: 90, height: 50))
        }
        return "data:image/jpeg;base64," + (b.jpegData(compressionQuality: 0.7)?.base64EncodedString() ?? "")
    }()

    /// Ludwig: 30 Nachrichten + Brooklyn Bridge (eigene Funktion: als Ausdruck im Wörterbuch zu schwer für den Compiler)
    private static func ludwig(_ n: Int64) -> [ChatNachricht] {
        var L: [ChatNachricht] = []
        // „chat-viel“ (Fehler-Rundgang 21.12.2026): 600 Nachrichten, jede 9. lang, verteilt über viele Tage
        let anzahl = Vorschau.name == "chat-viel" ? 600 : 30
        for i in 1...anzahl {
            let von: String = i % 3 == 0 ? ich : "u2"
            let at: Int64 = n - 90_000_000 - Int64(anzahl + 1 - i) * (anzahl > 30 ? 3_600_000 : 600_000)
            let text = anzahl > 30 && i % 9 == 0 ? String(repeating: "Ludwig \(i): sehr lange Nachricht mit https://www.beispiel-mit-langem-link.example/pfad/zu/einer/seite ", count: 4)
                : "Ludwig \(i): Tipp Nummer \(i) für New York"
            let f: [String: Any] = ["from": von, "t": text, "at": at]
            L.append(ChatNachricht(id: "l\(i)", felder: f))
        }
        let letzte: [String: Any] = ["from": "u2", "t": "Schau dir die Brooklyn Bridge an!", "at": n - 90_000_000]
        L.append(ChatNachricht(id: "l99", felder: letzte))
        return L
    }

    /// 20 „ältere“ Nachrichten für Ludwig, die beim Hochscrollen nachkommen
    private static func ludwigAelter(_ n: Int64) -> [ChatNachricht] {
        var L: [ChatNachricht] = []
        for i in 1...20 {
            let at: Int64 = n - 200_000_000 + Int64(i) * 600_000
            let f: [String: Any] = ["from": "u2", "t": "Älter \(i)", "at": at]
            L.append(ChatNachricht(id: "la\(i)", felder: f))
        }
        return L
    }

    static func fuellen() {
        let n = Int64(Date().timeIntervalSince1970 * 1000)
        let felder: [(String, [String: Any])] = [
            ("u1_u_me", ["members": ["u1", ich], "names": ["u1": "anna"], "at": n - 60_000,
                         "last": ["t": "Bis morgen am Bahnhof!", "from": "u1", "at": n - 60_000]]),
            ("g_lissabon", ["grp": true, "name": "Lissabon 2027", "members": [ich, "u1", "u2", "u3"], "admin": ich,
                            "names": ["u1": "anna", "u2": "Ludwig", "u3": "Clara"], "at": n - 3_600_000,
                            "last": ["t": "Abstimmung: Wohin am Samstag?", "from": "u2", "at": n - 3_600_000]]),
            ("u2_u_me", ["members": ["u2", ich], "names": ["u2": "Ludwig"], "at": n - 90_000_000,
                         "last": ["t": "", "place": "Brooklyn Bridge", "from": ich, "at": n - 90_000_000]]),
            ("u3_u_me", ["members": ["u3", ich], "names": ["u3": "Clara"], "at": n - 400_000_000,
                         "last": ["t": "Danke für die Tipps 😊", "from": "u3", "at": n - 400_000_000]]),
        ]
        let chats = felder.map { Chat(id: $0.0, felder: $0.1, ich: ich) }
        ChatModell.shared.vorschauFuellen(ich: ich, chats: chats,
                                          gelesen: ["g_lissabon": n, "u2_u_me": n, "u3_u_me": n])
        ChatModell.shared.personen.vorschau([ich: "Ferdinand", "u1": "anna", "u2": "Ludwig", "u3": "Clara"])
        let paar: [(String, [String: Any])] = [
            ("m1", ["from": "u1", "t": "Hey, wie war New York?", "at": n - 86_400_000]),
            ("m2", ["from": ich, "t": "Großartig! Die High Line war das Beste.", "at": n - 86_000_000, "rx": ["u1": "❤️"]]),
            ("m3", ["from": ich, "t": "", "at": n - 85_000_000,
                    "place": ["n": "Katz Deli", "c": "essen", "la": 40.7223, "lo": -73.9874, "addr": "205 E Houston St"]]),
            ("m4", ["from": "u1", "t": "Da muss ich auch hin 😍", "at": n - 84_000_000, "re": ["id": "m3", "from": ich, "t": "Katz Deli"]]),
            ("m5", ["from": "u1", "at": n - 7_000_000, "poll": ["q": "Wann treffen wir uns?", "o": [["t": "Freitag"], ["t": "Samstag"], ["t": "Sonntag"]]],
                    "pv": ["u1": [1], ich: [1]]]),
            ("m6", ["from": ich, "t": "Samstag passt perfekt", "at": n - 6_500_000]),
            // Foto hochkant mit Bildunterschrift + Antwort darauf (WhatsApp-Darstellung, Tests „Foto …“ 17.12.2026)
            ("m6f", ["from": ich, "t": "Mein Lieblingsfoto", "at": n - 6_000_000,
                     "al": [["id": "f_hoch", "th": hochkantFoto, "w": 1200, "h": 1600, "la": 38.7117, "lo": -9.1394] as [String: Any]]]),
            ("m6r", ["from": "u1", "t": "Wie schön!", "at": n - 5_000_000, "re": ["id": "m6f", "from": ich, "t": "Foto"]]),
            // Foto ohne Ort von anna (Fotoansicht: Blättern, Kartenknopf aus; 18.12.2026)
            ("m6g", ["from": "u1", "t": "", "at": n - 4_000_000,
                     "al": [["id": "f_quer", "th": querFoto, "w": 1600, "h": 1200] as [String: Any]]]),
            ("m7", ["from": "u1", "t": "Bis morgen am Bahnhof!", "at": n - 60_000]),
        ]
        let gruppe: [(String, [String: Any])] = [
            ("g1", ["from": "u1", "t": "Wer kommt alles mit nach Lissabon?", "at": n - 7_200_000]),
            ("g2", ["from": "u3", "t": "Ich bin dabei!", "at": n - 7_000_000]),
            ("g3", ["from": "u2", "at": n - 3_600_000, "poll": ["q": "Wohin am Samstag?", "o": [["t": "Belém"], ["t": "Sintra"]]],
                    "pv": ["u2": [1], "u3": [1]]]),
        ]
        GespraechModell.vorschau = [
            "u1_u_me": paar.map { ChatNachricht(id: $0.0, felder: $0.1) },
            "g_lissabon": gruppe.map { ChatNachricht(id: $0.0, felder: $0.1) },
            // Ludwig: langer Verlauf (Hochscrollen lädt in der Vorschau 20 „ältere“ nach, Test „ältere ohne Sprung“)
            "u2_u_me": ludwig(n),
            "u3_u_me": [ChatNachricht(id: "c1", felder: ["from": ich, "t": "Hier meine Tipps für Rom", "at": n - 401_000_000]),
                        ChatNachricht(id: "c2", felder: ["from": "u3", "t": "Danke für die Tipps 😊", "at": n - 400_000_000])],
        ]
        GespraechModell.vorschauAeltere = ["u2_u_me": ludwigAelter(n)]
        // Nachrichtensuche der Übersicht sieht den „geladenen“ Verlauf
        ChatModell.shared.geladen = GespraechModell.vorschau
    }
}


/// „Fotos bearbeiten“ mit einem großen Beispielfoto (Sendeauflösung 1600 px), ohne Mediathek
private struct BearbeitenVorschau: View {
    @State private var fotos: [EntwurfFoto] = {
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        let b = UIGraphicsImageRenderer(size: CGSize(width: 2400, height: 1800), format: f).image { k in
            UIColor(red: 0.30, green: 0.45, blue: 0.75, alpha: 1).setFill()
            k.fill(CGRect(x: 0, y: 0, width: 2400, height: 1800))
            UIColor.white.setStroke()
            for i in stride(from: 0, to: 2400, by: 40) { k.cgContext.stroke(CGRect(x: CGFloat(i), y: 0, width: 1, height: 1800)) }
        }
        return [b.jpegData(compressionQuality: 0.9).flatMap { EntwurfFoto.aus($0) }].compactMap { $0 }
    }()
    @State private var text = ""
    var body: some View {
        ChatFotoBearbeiten(fotos: $fotos, unterschrift: $text, hd: false) {}
    }
}

extension ChatBeispiel {
    /// Leiser Sinuston als WAV (8 kHz, 16 Bit, ein Kanal) für die Vorschau „chat-sprache“
    static func tonWav(sekunden: Int) -> Data {
        let rate = 8000, n = rate * sekunden
        var d = Data()
        func zahl<T: FixedWidthInteger>(_ w: T) { withUnsafeBytes(of: w.littleEndian) { d.append(contentsOf: $0) } }
        d.append(contentsOf: Array("RIFF".utf8)); zahl(UInt32(36 + n * 2))
        d.append(contentsOf: Array("WAVEfmt ".utf8)); zahl(UInt32(16)); zahl(UInt16(1)); zahl(UInt16(1))
        zahl(UInt32(rate)); zahl(UInt32(rate * 2)); zahl(UInt16(2)); zahl(UInt16(16))
        d.append(contentsOf: Array("data".utf8)); zahl(UInt32(n * 2))
        for i in 0..<n { zahl(Int16(1200 * sin(2 * Double.pi * 330 * Double(i) / Double(rate)))) }
        return d
    }
}
