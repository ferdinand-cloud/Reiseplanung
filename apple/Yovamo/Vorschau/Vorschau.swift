import SwiftUI
import YovamoKern

// Bildvergleich mit der Web-App (Ferdinand 13.12.2026 18:47: „SwiftUI 1:1 angleichen“).
// Start mit Argument:  Yovamo -vorschau <name>  → zeigt diese Seite mit Beispieldaten, ohne Anmeldung und ohne Firebase.
// Die Action „iPhone-App“ startet die App für jeden Namen aus apple/vorschau.txt und legt das Bild
// als build/bilder/vorschau/<name>.png ab (Artefakt + Zweig iphone-bilder).
//
// SO HÄNGT EIN BEREICH SEINE SEITEN EIN (zwei Zeilen, keine weiteren Dateien des Haupt-Threads anfassen):
//  1. In eigener Datei:  func chatVorschau(_ name: String) -> AnyView?   (nil = Name nicht von mir)
//  2. Hier unten in `quellen` eine Zeile `chatVorschau,` und in apple/vorschau.txt die Namen (eine Zeile je Seite).
// Namen mit Bereichs-Vorsilbe (chat-liste, profil-fremd, karte-tag …), nur a–z, 0–9 und „-“.
// Beispieldaten nie aus Firestore laden; Modelle mit festen Werten füllen (Kern: Beispielreise).
enum Vorschau {
    /// Name aus dem Startargument, sonst nil (normale App)
    static let name: String? = {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-vorschau"), i + 1 < a.count else { return nil }
        return a[i + 1]
    }()

    /// Je Bereich eine Zeile (alphabetisch, damit Merges selten kollidieren)
    static var quellen: [(String) -> AnyView?] {
        [
            chatVorschau,
            gemerktRueckblickVorschau,
            grundVorschau,
            planerVorschau,
            profilVorschau,
            reisepassVorschau,
            rundgangVorschau,
            standortStartVorschau,
            teilenVorschau,
            unterwegsVorschau,
        ]
    }

    static func ansicht(_ n: String) -> AnyView? {
        for q in quellen { if let v = q(n) { return v } }
        return nil
    }
}

/// Wurzel im Vorschau-Start
struct VorschauWurzel: View {
    let name: String
    var body: some View {
        Group {
            if let v = Self.einmal(name) { v } else {
                ContentUnavailableView("Vorschau unbekannt", systemImage: "questionmark.square.dashed",
                                       description: Text("„\(name)“ ist in Vorschau.quellen nicht eingetragen."))
            }
        }
        .tint(Farbe.akzent)
        .erscheinungsbild()
    }

    /// Vorschau nur EINMAL aufbauen: Vorschauen füllen Beispieldaten in beobachtete Modelle (z. B. ChatModell.geladen). Liefe
    /// das bei jedem body, hinge dieser body an genau diesen Werten – ändert die Seite sie später (Chat öffnet → geladen),
    /// baut sich alles ohne Ende neu auf (20.12.2026: Oberflächentest „Langer Verlauf“ hing nur deshalb, nicht wegen der Länge)
    nonisolated(unsafe) private static var gebaut: [String: AnyView?] = [:]
    private static func einmal(_ name: String) -> AnyView? {
        if let v = gebaut[name] { return v }
        let v = Vorschau.ansicht(name)
        gebaut[name] = .some(v)
        return v
    }
}

/// Vorschauen des Haupt-Threads
func grundVorschau(_ name: String) -> AnyView? {
    switch name {
    case "leer": AnyView(Color.white.ignoresSafeArea())
    case "bausteine": AnyView(BausteineVorschau())
    case "leiste", "leiste-plan", "leiste-erledigt":
        // Karte in der echten Leiste (Lage der Suchleiste/Knöpfe über Apples Leiste, Web 01-karte mit .bnav);
        // „leiste-erledigt“: Tagesleiste mit zehn Stopps (rollt) – Rollen dort darf die Leiste nicht verkleinern
        AnyView(LeistenVorschau(start: name == "leiste" ? nil : String(name.dropFirst(7))))
    case "besucht":
        // Liste „Erlebt“ (Web Besucht) mit der Beispielreise, Vergleich mit tests/vergleich/web-bilder.mjs
        AnyView(BesuchtListe(reise: Beispielreise.reise(heute: heuteSchluessel())) { _, _ in })
    case "karte-offline":
        // Karte ohne Netz (Haupt/Netz.swift): Hinweis „Keine Internetverbindung“ über der Beispielreise
        AnyView(KartenVorschau(start: nil).offlineInsel().onAppear { Netz.shared.vorschau(online: false) })
    case "suche":
        // Such-Reiter mit 40 Reisen „Reise 1…40“ (Suchfeld fest oben, beim Scrollen weg/wieder da, 20.12.2026)
        AnyView(SucheVorschau())
    case _ where name == "karte" || name.hasPrefix("karte-"):
        AnyView(KartenVorschau(start: name == "karte" ? nil : String(name.dropFirst(6))))
    default: nil
    }
}

/// Such-Reiter ohne Firebase: genug Reisen, damit die Trefferliste scrollt
struct SucheVorschau: View {
    @State private var reisen = ReisenModell()
    var body: some View {
        SucheSeite(uid: "u_me", reisen: reisen) { _ in }
            .onAppear {
                reisen.vorschau((1...40).map { i in
                    ReiseKopf(id: "t\(i)", felder: ["name": "Reise \(i)", "owner": "u_me", "members": ["u_me"]])
                })
            }
    }
}

/// Leiste wie `Hauptseiten` (gleiche Reiter, gleiches Verhalten), andere Seiten leer – nur für den Bildvergleich
struct LeistenVorschau: View {
    let start: String?
    @State private var reiter = "karte"
    var body: some View {
        TabView(selection: $reiter) {
            Tab("Karte", systemImage: "map", value: "karte") { KartenVorschau(start: start) }
            Tab("Entdecken", systemImage: "safari", value: "entdecken") { Color.clear }
            Tab("Suchen", systemImage: "magnifyingglass", value: "suche") { Color.clear }
            Tab("Chats", systemImage: "bubble.left", value: "chats") { Color.clear }
            Tab("Profil", systemImage: "person.crop.circle", value: "profil") { Color.clear }
        }
        .tabBarMinimizeBehavior(.never)
        // Kleinwerden beim Scrollen wie in Hauptseiten (Test: Tagesleiste rollen lässt die Leiste groß)
        .task { try? await Task.sleep(for: .milliseconds(400)); LeisteGroesse.shared.einrichten() }
    }
}

/// Kartenseite mit der Beispielreise (gleiche Daten wie tests/vergleich/web-bilder.mjs)
struct KartenVorschau: View {
    let start: String?
    @State private var reisen = ReisenModell()
    @State private var ziel: OrtTreffer?
    // feste Bindungen wie `Hauptseiten` ($kartenZiel/$kartenZielId): `.constant(nil)` wäre bei jedem Neuzeichnen neu und
    // rechnete die Kartenseite mit (Mac-Messung 20.12.2026: „KarteSeite: reiseZiel, zielKarte changed“ nach dem Einrasten)
    @State private var reiseZiel: ReiseAufKarteZiel?
    @State private var zielKarte: String?
    private let reise = Beispielreise.reise(heute: heuteSchluessel())

    var body: some View {
        KarteSeite(uid: "u_me", reisen: reisen, suchZiel: $ziel, reiseZiel: $reiseZiel, zielKarte: $zielKarte, vorschau: reise, vorschauStart: start)
            .onAppear {
                let json = (try? reise.roh.jsonText()) ?? "{}"
                reisen.vorschau([ReiseKopf(id: reise.id, felder: ["json": json, "owner": "u_me", "members": ["u_me"]])])
            }
    }
}

/// Vorschau einer Seite, die in der App per Push erscheint: zeigt sie mit ‹ Zurück wie im echten Ablauf
struct VorschauGeschoben<Inhalt: View>: View {
    var titel = "Zurück"
    @ViewBuilder let inhalt: () -> Inhalt
    @State private var offen = false

    var body: some View {
        NavigationStack {
            Color.clear
                .navigationTitle(titel)
                .navigationDestination(isPresented: $offen) { inhalt() }
                .onAppear { offen = true }
        }
    }
}
