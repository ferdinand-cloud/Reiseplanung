import SwiftUI
import PhotosUI
import CryptoKit
import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (apple/LUECKEN.md „Profil bearbeiten, Einstellungen“).
// Wie Web-App Konto (09-profil.js accMainHTML/accSubHTML): Hauptseite mit Bereichen, Unterseiten von rechts.
// Konto: Profilbild (Storage profiles/{uid}/av_{sha}, photoSt; alte Datei weg), Benutzername (usernames/{klein} per
// Transaktion wie nameClaim), E-Mail, Passwort ändern (frische Anmeldung), Creator-Konto, Konto löschen.
// Privatsphäre: Stories 24/48 h, „Neues startet als“ (Reise/Privat, nur dieses Gerät wie rp-defvis), Veröffentlichte Orte
// teilen, Auffindbar (hide), Wer dir schreiben/dich einladen darf (pv.msg/pv.inv), Chats (ChatPrivatsphaere), Blockiert.

nonisolated struct EinstellungenZiel: Hashable {
    enum Seite: Hashable { case haupt, konto, privatsphaere, benutzername, passwort, blockiert, mitteilungen, app, daten, hilfe,
                            speicher, geraete, feedback, eingangFeedback, eingangMeldungen, storyArchiv }
    var seite: Seite = .haupt
}

/// Einstellungen dieses Geräts (Web: localStorage)
enum GeraeteEinstellung {
    /// „Neues startet als“: true = Privat (Web rp-defvis = "priv")
    static var neuPrivat: Bool {
        get { UserDefaults.standard.string(forKey: "rp-defvis") == "priv" }
        set { UserDefaults.standard.set(newValue ? "priv" : "trip", forKey: "rp-defvis") }
    }
    /// Veröffentlichte Orte als Empfehlung an Freunde (Web rp-recshare, Standard an)
    static var empfehlungenTeilen: Bool {
        get { UserDefaults.standard.string(forKey: "rp-recshare") != "0" }
        set { UserDefaults.standard.set(newValue ? "1" : "0", forKey: "rp-recshare") }
    }
}

extension View {
    /// Ziele der Einstellungen – an der Wurzel des Profil-Stapels
    func einstellungenZiele(uid: String, abmelden: @escaping () -> Void, kontoLoeschen: @escaping () -> Void) -> some View {
        navigationDestination(for: EinstellungenZiel.self) { z in
            switch z.seite {
            case .haupt: EinstellungenSeite(uid: uid, abmelden: abmelden)
            case .konto: KontoEinstellungen(uid: uid, kontoLoeschen: kontoLoeschen)
            case .privatsphaere: PrivatsphaereEinstellungen(uid: uid)
            case .benutzername: BenutzernameSeite(uid: uid)
            case .passwort: PasswortSeite()
            case .blockiert: BlockiertSeite()
            case .mitteilungen: MitteilungenEinstellungen()
            case .app: AppEinstellungen()
            case .daten: DatenEinstellungen(uid: uid)
            case .hilfe: HilfeEinstellungen(uid: uid)
            case .speicher: SpeicherEinstellungen()
            case .geraete: GeraeteZugriff()
            case .feedback: FeedbackSeite()
            case .eingangFeedback: EingangSeite(art: .feedback)
            case .eingangMeldungen: EingangSeite(art: .meldungen)
            case .storyArchiv: StoryArchiv(ich: uid) // Teilen-Thread
            }
        }
    }
}

struct EinstellungenSeite: View {
    let uid: String
    let abmelden: () -> Void
    @Environment(KontoModell.self) private var konto
    @State private var abmeldenFrage = false

    // Aufbau wie accMainHTML: Kontokarte, Tipp ohne Benutzernamen, zwei Gruppen, Abmelden als eigene Karte
    var body: some View {
        let n = ProfilLader.shared.name(uid)
        List {
            Section {
                HStack(spacing: 14) {
                    ProfilBild(uid: uid, groesse: 58)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(n.isEmpty ? (konto.email ?? "Mein Konto") : "@\(n)").font(.system(size: 17, weight: .semibold))
                        if !n.isEmpty, let m = konto.email { Text(m).font(.footnote).foregroundStyle(Farbe.leise) }
                        HStack(spacing: 6) {
                            AkzentGlas(form: Circle()).frame(width: 7, height: 7)
                            Text("Synchronisiert").font(.footnote).foregroundStyle(Farbe.leise)
                        }
                    }
                }
                .padding(.vertical, 6)
            } footer: {
                if n.isEmpty {
                    Text("Tipp: Unter „Konto“ legst du einen Benutzernamen fest, damit dich andere finden.")
                }
            }
            Section {
                NavigationLink(value: EinstellungenZiel(seite: .konto)) { EinstellungsZeile(titel: "Konto", symbol: "person") }
                NavigationLink(value: EinstellungenZiel(seite: .privatsphaere)) { EinstellungsZeile(titel: "Privatsphäre", symbol: "shield") }
                NavigationLink(value: EinstellungenZiel(seite: .mitteilungen)) { EinstellungsZeile(titel: "Mitteilungen", symbol: "bell") }
            }
            Section {
                NavigationLink(value: EinstellungenZiel(seite: .app)) { EinstellungsZeile(titel: "App und Karte", symbol: "iphone") }
                NavigationLink(value: EinstellungenZiel(seite: .daten)) { EinstellungsZeile(titel: "Daten", symbol: "arrow.down.to.line") }
                NavigationLink(value: EinstellungenZiel(seite: .hilfe)) { EinstellungsZeile(titel: "Hilfe und Info", symbol: "info.circle") }
            }
            Section {
                // gedämpft rot wie „Chat löschen“/„Konto löschen“ (Farbe.loeschen), nicht Systemrot
                Button("Abmelden", role: .destructive) { abmeldenFrage = true }
                    .foregroundStyle(Farbe.loeschen)
                    .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("Einstellungen")
        .navigationBarTitleDisplayMode(.large)
        .confirmationDialog("Abmelden?", isPresented: $abmeldenFrage, titleVisibility: .visible) {
            Button("Abmelden", role: .destructive, action: abmelden)
        }
    }
}

/// Zeile der Einstellungen wie `.ag-row` mit Symbol im grauen Kreis (`.ag-ic`)
struct EinstellungsZeile: View {
    let titel: String
    let symbol: String
    var unter: String?

    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: symbol).fein(15).foregroundStyle(Farbe.text)
                .frame(width: 30, height: 30)
                .background(Farbe.feld, in: .circle)
            VStack(alignment: .leading, spacing: 2) {
                Text(titel).font(.system(size: 16, weight: .medium))
                if let unter { Text(unter).font(.footnote).foregroundStyle(Farbe.leise) }
            }
        }
        .padding(.vertical, 2)
    }
}

/// Zeile mit kurzer Auswahl rechts als Segmente (Web .ag-seg), statt Apple-Menü – wie die Web-Einstellungen
struct SegmentZeile<W: Hashable, Inhalt: View>: View {
    let titel: String
    let symbol: String
    var unter: String?
    @Binding var wahl: W
    @ViewBuilder var inhalt: () -> Inhalt

    var body: some View {
        // Passt der Titel neben die Segmente, stehen sie rechts in der Zeile; sonst darunter in voller Breite
        // (vorher brach „Erscheinungsbild“ mitten im Wort um, Mac-Prüfer 16.12.)
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                EinstellungsZeile(titel: titel, symbol: symbol, unter: unter)
                    .fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 4)
                auswahl.fixedSize()
            }
            VStack(alignment: .leading, spacing: 8) {
                EinstellungsZeile(titel: titel, symbol: symbol, unter: unter)
                auswahl.frame(maxWidth: .infinity)
            }
        }
    }

    private var auswahl: some View {
        Picker(titel, selection: $wahl) { inhalt() }
            .pickerStyle(.segmented)
            .labelsHidden()
    }
}

// MARK: Mitteilungen, App und Karte, Daten, Hilfe und Info (wie accSubHTML s-mitt/s-app/s-daten/s-hilfe)

struct MitteilungenEinstellungen: View {
    @State private var offeneArt: MitteilungsArt?
    @State private var stand = 0   // zeichnet die Liste nach dem Umschalten neu (Stand steht in UserDefaults)

    var body: some View {
        List {
            Section {
                // Erlaubnis fragt die App selbst (PushErlaubnis); Push vom Server kommt erst mit dem Apple-Entwicklerkonto
                PushErlaubnisZeilen()
            } header: {
                Text("Push")
            } footer: {
                Text("Push aufs iPhone, wenn Yovamo geschlossen ist, kommt mit dem Apple-Entwicklerkonto. Die Erlaubnis gilt dann schon.")
            }
            // Eigener Ton (nur iPhone-App; iOS erlaubt in den iPhone-Einstellungen nur Töne an/aus), Standard Esel
            Section {
                MitteilungsTonZeilen()
            } header: {
                Text("Ton")
            } footer: {
                Text("Gilt für Push-Mitteilungen auf diesem iPhone. Antippen spielt den Ton. „Gefällt mir“ kommt immer ohne Ton.")
            }
            // wie Web „Was du bekommst“ (ntKindsHTML): in der Liste nichts zum Umschalten, rechts nur der Stand,
            // Tipp öffnet je Art einen Bereich von unten mit dem Schalter (ntkRender)
            Section {
                ForEach(MitteilungsArt.alle) { a in
                    Button { offeneArt = a } label: {
                        HStack(spacing: 10) {
                            EinstellungsZeile(titel: a.name, symbol: a.symbol)
                            Spacer(minLength: 4)
                            if !a.nurPush {
                                Image(systemName: a.an ? "iphone" : "iphone.slash")
                                    .font(.system(size: 14))
                                    .foregroundStyle(a.an ? Farbe.akzent : Farbe.leise)
                            }
                            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(.tertiary)
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(a.name): \(a.nurPush ? "nur als Push" : a.an ? "Hinweis in der App" : "Aus")")
                }
            } header: {
                Text("Was du bekommst")
            } footer: {
                Text("Handy = Hinweis in der App. Tippe auf eine Art, um sie zu ändern. Unter „Mitteilungen“ im Profil steht alles weiterhin.")
            }
            .id(stand)
            // Web „Stummgeschaltet“ (#ntMuted): stumme Chats mit „Wieder an“ (ntunmute)
            Section {
                let chats = ChatModell.shared
                let stumme = chats.chats.filter { chats.stumm($0) }
                if stumme.isEmpty {
                    EinstellungsZeile(titel: "Keine stummen Chats", symbol: "bell.slash", unter: "Stumm schaltest du im Chat über den Namen oben")
                }
                ForEach(stumme, id: \.id) { c in
                    HStack(spacing: 10) {
                        EinstellungsZeile(titel: chats.titel(c, reisen: []), symbol: c.gruppe ? "person.3" : "person", unter: "Chat stumm")
                        Spacer(minLength: 4)
                        Button("Wieder an") { withAnimation(.snappy) { chats.stummSchalten(c) } }
                            .buttonStyle(.glass)
                            .controlSize(.small)
                    }
                }
            } header: {
                Text("Stummgeschaltet")
            }
            Section {
                NavigationLink(value: MitteilungenZiel()) { EinstellungsZeile(titel: "Alle Mitteilungen", symbol: "bell") }
            }
            Section {
                EinstellungsZeile(titel: "Reise-Erinnerungen", symbol: "calendar", unter: "Noch nicht verfügbar")
                    .opacity(0.55)
            }
        }
        .navigationTitle("Mitteilungen")
        .navigationBarTitleDisplayMode(.large)   // wie die Unterseiten der Web-App (großer Titel)
        .sheet(item: $offeneArt, onDismiss: { stand += 1 }) { a in MitteilungsArtBlatt(art: a) }
    }
}

/// Mitteilungen je Art (Web NTK, localStorage rp-ntoff): Aus = kein Hinweis oben, der Eintrag bleibt in der Liste
nonisolated struct MitteilungsArt: Identifiable, Hashable {
    let id: String
    let symbol: String
    let name: String
    let enthaelt: String
    /// nur Push, kein Hinweis in der App (Web NTNOAPP)
    var nurPush: Bool { id == "reise" }

    static let alle: [MitteilungsArt] = [
        .init(id: "chat", symbol: "bubble.left", name: "Chat-Nachrichten", enthaelt: "Neue Nachrichten in Chats und Reisechats"),
        .init(id: "cmt", symbol: "text.bubble", name: "Kommentare und Erwähnungen", enthaelt: "Erwähnungen, Antworten, Kommentare zu deinem Foto und Kommentare in deinen Reisen."),
        .init(id: "like", symbol: "heart", name: "Gefällt mir", enthaelt: "Herzen für dein Foto oder deinen Kommentar."),
        .init(id: "friend", symbol: "person.2", name: "Freunde und Abos", enthaelt: "Neue Freunde, Anfragen, Abos"),
        .init(id: "trip", symbol: "airplane", name: "Reisen", enthaelt: "Einladungen, neue Mitreisende und Beobachter, Anfragen zum Mitverfolgen."),
        .init(id: "plan", symbol: "airplane", name: "Reisepläne und Tipps", enthaelt: "Angekündigte Reisen von Freunden und Tipps für deine Reisen."),
        .init(id: "tag", symbol: "tag", name: "Markierungen", enthaelt: "Wenn dich jemand auf einem Foto oder in einer Story markiert"),
        .init(id: "reise", symbol: "eye", name: "Reisen, denen du folgst", enthaelt: "Losgereist, Tagesrückblick am Abend, wieder zurück"),
    ]

    private static let schluessel = "mitteilungen.aus"
    private static var aus: Set<String> { Set((UserDefaults.standard.string(forKey: schluessel) ?? "").split(separator: ",").map(String.init)) }
    /// Hinweis in der App an? (Web ntOn)
    static func an(_ id: String) -> Bool { !aus.contains(id) }
    var an: Bool { Self.an(id) }
    static func setzen(_ id: String, an: Bool) {
        var a = aus
        if an { a.remove(id) } else { a.insert(id) }
        UserDefaults.standard.set(a.sorted().joined(separator: ","), forKey: schluessel)
    }
}

/// Bereich von unten je Art (Web #ntkPop): Schalter „Hinweis in der App“, Push mit dem Apple-Konto, was dazugehört
struct MitteilungsArtBlatt: View {
    let art: MitteilungsArt
    @State private var an = true

    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: art.name)
            List {
                Section {
                    if !art.nurPush {
                        Toggle(isOn: Binding(get: { an }, set: { an = $0; MitteilungsArt.setzen(art.id, an: $0) })) {
                            EinstellungsZeile(titel: "Hinweis in der App", symbol: "iphone", unter: "Oben, solange Yovamo offen ist")
                        }
                    }
                    EinstellungsZeile(titel: "Push aufs iPhone", symbol: "bell", unter: "Noch nicht verfügbar – kommt mit dem Apple-Entwicklerkonto")
                        .opacity(0.55)
                } footer: {
                    Text(art.enthaelt)
                }
            }
            .scrollContentBackground(.hidden)
        }
        .bereich()
        .onAppear { an = art.an }
    }
}

struct AppEinstellungen: View {
    @AppStorage("entdecken.quelle") private var quelle = EntdeckenListe.Quelle.alle.rawValue
    @AppStorage(Erscheinungsbild.schluessel) private var erscheinung = ""
    @AppStorage(Einheiten.schluessel) private var einheit = ""
    @AppStorage(UnterwegsModell.anSchluessel) private var liveAnzeige = true   // nur iPhone-App
    @AppStorage(KartenEinstellung.dreiDZoomSchluessel) private var dreiDZoom = true
    @AppStorage(KartenEinstellung.navigationDreiDSchluessel) private var nav3d = true
    @AppStorage(KartenEinstellung.fahrtrichtungSchluessel) private var navRichtung = true   // Web rp-unit, wirkt über Geo.text/Navigation.strecke

    var body: some View {
        // Reihenfolge wie Web s-app: Erscheinungsbild · Offline und Speicher · Gerätezugriff, dann „Was du siehst“
        List {
            Section {
                SegmentZeile(titel: "Erscheinungsbild", symbol: "sun.max", wahl: $erscheinung) {
                    Text("Auto").tag("")
                    Text("Hell").tag("hell")
                    Text("Dunkel").tag("dunkel")
                }
                SegmentZeile(titel: "Entfernungen", symbol: "ruler", wahl: $einheit) {
                    Text("Kilometer").tag("")
                    Text("Meilen").tag("mi")
                }
                // Web: s-off „Offline und Speicher“, s-geraet „Gerätezugriff“
                NavigationLink(value: EinstellungenZiel(seite: .speicher)) {
                    EinstellungsZeile(titel: "Offline und Speicher", symbol: "arrow.down.to.line")
                }
                // Web: „Fotoqualität“ als ausgegraute Zeile (noch nicht verfügbar)
                EinstellungsZeile(titel: "Fotoqualität", symbol: "camera", unter: "Beim Hochladen und im Mobilfunk · noch nicht verfügbar")
                    .opacity(0.55)
                    .accessibilityHint("Noch nicht verfügbar")
                NavigationLink(value: EinstellungenZiel(seite: .geraete)) {
                    EinstellungsZeile(titel: "Gerätezugriff", symbol: "iphone")
                }
            } footer: {
                // wie Web: Erklärungen gesammelt unter dem Abschnitt
                VStack(alignment: .leading, spacing: 6) {
                    Text("**Offline und Speicher:** Offline-Karten, Stadtpakete, Kartenbereiche")
                    Text("**Gerätezugriff:** Standort, Kamera, Fotos, Mikrofon")
                    Text("Auto folgt dem iPhone. Sprache richtet sich nach den iPhone-Einstellungen.")
                }
            }
            // Web MAPSETS: 3D beim Hineinzoomen, Navigation in 3D, Fahrtrichtung
            Section {
                Toggle(isOn: $dreiDZoom) { EinstellungsZeile(titel: "3D beim Hineinzoomen", symbol: "map") }
                Toggle(isOn: $nav3d) { EinstellungsZeile(titel: "Navigation in 3D", symbol: "location") }
                Toggle(isOn: $navRichtung) { EinstellungsZeile(titel: "Karte in Fahrtrichtung drehen", symbol: "safari") }
            } header: {
                Text("Karte")
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text("**3D beim Hineinzoomen:** Karte kippt nah ran und zeigt Gebäude")
                    Text("**Navigation in 3D:** Schräge Sicht beim Navigieren")
                    Text("**Karte in Fahrtrichtung drehen:** Beim Navigieren; aus = Norden oben")
                }
            }
            Section {
                Toggle(isOn: $liveAnzeige) { EinstellungsZeile(titel: "Nächster Stopp live", symbol: "clock") }
            } header: {
                Text("Unterwegs")
            } footer: {
                Text("Zeigt an Reisetagen den nächsten Stopp auf dem Sperrbildschirm und in der Dynamic Island, sobald du Yovamo öffnest.")
            }
            Section("Was du siehst") {
                SegmentZeile(titel: "Entdecken zeigt", symbol: "globe", wahl: $quelle) {
                    Text("Abos").tag(EntdeckenListe.Quelle.abos.rawValue)
                    Text("Freunde").tag(EntdeckenListe.Quelle.freunde.rawValue)
                    Text("Alle").tag(EntdeckenListe.Quelle.alle.rawValue)
                }
            }
        }
        .navigationTitle("App und Karte")
        .navigationBarTitleDisplayMode(.large)   // wie die Unterseiten der Web-App (großer Titel)
    }
}

/// Karten-Einstellungen aus „App und Karte“ (Web MAPSETS nav3d/navrot, nur dieses Gerät); die Karte liest sie beim Navigieren
enum KartenEinstellung {
    static let dreiDZoomSchluessel = "karte.dreiDZoom"
    static var dreiDZoom: Bool { UserDefaults.standard.object(forKey: dreiDZoomSchluessel) as? Bool ?? true }
    static let navigationDreiDSchluessel = "karte.nav3d"
    static let fahrtrichtungSchluessel = "karte.navRichtung"
    static var navigationDreiD: Bool { UserDefaults.standard.object(forKey: navigationDreiDSchluessel) as? Bool ?? true }
    static var fahrtrichtung: Bool { UserDefaults.standard.object(forKey: fahrtrichtungSchluessel) as? Bool ?? true }
}

/// Erscheinungsbild wie Web „Auto · Hell · Dunkel“ (rp-theme): gilt für das ganze Fenster (Wurzel in YovamoApp)
enum Erscheinungsbild {
    static let schluessel = "app.erscheinung"
    struct Modifier: ViewModifier {
        @AppStorage(Erscheinungsbild.schluessel) private var wahl = ""
        func body(content: Content) -> some View {
            content.preferredColorScheme(wahl == "hell" ? .light : wahl == "dunkel" ? .dark : nil)
        }
    }
}

extension View {
    /// Fotos/Profil-Thread: Einstellung „Erscheinungsbild“ (App und Karte)
    func erscheinungsbild() -> some View { modifier(Erscheinungsbild.Modifier()) }
}

struct DatenEinstellungen: View {
    let uid: String

    var body: some View {
        List {
            Section {
                AlleDatenZeile(uid: uid)   // DatenExport.swift (dlAllData)
            } footer: {
                Text("Deine Reisen, Fotos und Chats liegen in deinem Konto und sind auf jedem Gerät gleich.")
            }
        }
        .navigationTitle("Daten")
        .navigationBarTitleDisplayMode(.large)   // wie die Unterseiten der Web-App (großer Titel)
    }
}

struct HilfeEinstellungen: View {
    let uid: String

    /// Der Rundgang fragt nach eigenen Reisen (Beispielreise frei ansehen) und Einladungen (Weg „Mitverfolgen“)
    private func rundgang() async {
        guard FirebaseStart.an else { RundgangModell.shared.oeffnen(ausHilfe: true); return }
        let q = try? await Firestore.firestore().collection("trips").whereField("members", arrayContains: uid).getDocuments(source: .cache)
        let reisen = (q?.documents ?? []).map { ReiseKopf(id: $0.documentID, felder: $0.data()) }
        RundgangModell.shared.oeffnen(ausHilfe: true, reisen: ReiseKopf.sichtbar(reisen), uid: uid)
    }

    private var version: String {
        let i = Bundle.main.infoDictionary
        return "\(i?["CFBundleShortVersionString"] as? String ?? "?") (\(i?["CFBundleVersion"] as? String ?? "?"))"
    }

    var body: some View {
        List {
            Section {
                // Rundgang (Ferdinand 24.12.2026): jederzeit wieder, setzt an derselben Stelle fort
                Button { Task { await rundgang() } } label: {
                    EinstellungsZeile(titel: "Was kann Yovamo?", symbol: "sparkles.rectangle.stack", unter: "Kurzer Rundgang mit einer Beispielreise")
                }
                .foregroundStyle(Farbe.text)
            } footer: {
                // Namensnennung nach CC BY-SA (Rundgang/BILDER.md)
                Text("Fotos im Rundgang, verkleinert: [High Line](https://commons.wikimedia.org/wiki/File:Highline_02.jpg) von Wil Fyfordy, [Manhattan bei Sonnenuntergang](https://commons.wikimedia.org/wiki/File:Brooklyn_Bridge_and_Lower_Manhattan_at_sunset_from_the_Manhattan_Bridge,_New_York_City,_October_2024_%281%29.jpg) von NevinThompson, beide [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/deed.de).")
            }
            Section {
                // Web: s-fb „Hilfe und Feedback“ (fbFormHTML)
                NavigationLink(value: EinstellungenZiel(seite: .feedback)) {
                    EinstellungsZeile(titel: "Hilfe und Feedback", symbol: "questionmark.bubble", unter: "Frage, Fehler oder Idee schicken")
                }
                // nur für den Verwalter (keyAdmin), Verwaltung.swift
                if Verwaltung.istVerwalter(uid) {
                    NavigationLink(value: EinstellungenZiel(seite: .eingangFeedback)) {
                        EinstellungsZeile(titel: "Eingegangenes Feedback", symbol: "envelope", unter: "Nur für dich sichtbar")
                    }
                    NavigationLink(value: EinstellungenZiel(seite: .eingangMeldungen)) {
                        EinstellungsZeile(titel: "Meldungen", symbol: "flag", unter: "Gemeldete Inhalte und Personen, binnen 24 Std. prüfen")
                    }
                }
            }
            // Rechtliches wie Web-App (Hilfe und Info › Rechtliches); Pflicht im App Store (docs/STORE.md 1.2, 5.1.1)
            Section("Rechtliches") {
                Link(destination: Recht.nutzungsbedingungen) { EinstellungsZeile(titel: "Nutzungsbedingungen", symbol: "doc.text") }
                Link(destination: Recht.datenschutz) { EinstellungsZeile(titel: "Datenschutz", symbol: "shield") }
                Link(destination: Recht.impressum) { EinstellungsZeile(titel: "Impressum und Kontakt", symbol: "info.circle") }
            }
            .foregroundStyle(Farbe.text)
            Section {
                EinstellungsZeile(titel: "Version", symbol: "info.circle", unter: version)
            }
        }
        .navigationTitle("Hilfe und Info")
        .navigationBarTitleDisplayMode(.large)   // wie die Unterseiten der Web-App (großer Titel)
    }
}

// MARK: Konto

struct KontoEinstellungen: View {
    let uid: String
    let kontoLoeschen: () -> Void
    @Environment(KontoModell.self) private var konto
    @State private var auswahl: PhotosPickerItem?
    @State private var bildFrage = false
    @State private var waehlen = false
    @State private var arbeitet = false
    @State private var fehler: String?
    @State private var entfernenFrage = false

    private var profil: Profil? { ProfilLader.shared.profil(uid) }

    var body: some View {
        List {
            Section {
                VStack(spacing: 10) {
                    Button { if profil?.bild == nil { Task { await MediathekZugriff.beiBedarfFragen(); waehlen = true } } else { bildFrage = true } } label: {
                        ProfilBild(uid: uid, groesse: 96)
                            .overlay { if arbeitet { ProgressView() } }
                    }
                    .buttonStyle(.plain)
                    .disabled(arbeitet || (profil?.name ?? "").isEmpty)
                    Button(profil?.bild == nil ? "Profilbild hinzufügen" : "Profilbild ändern") {
                        if profil?.bild == nil { Task { await MediathekZugriff.beiBedarfFragen(); waehlen = true } } else { bildFrage = true }
                    }
                    .font(.subheadline)
                    .disabled(arbeitet || (profil?.name ?? "").isEmpty)
                    if (profil?.name ?? "").isEmpty {
                        Text("Lege zuerst einen Benutzernamen fest.").font(.footnote).foregroundStyle(Farbe.leise)
                    }
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }
            Section {
                // wie Web s-konto: Zeilen mit Symbol, Wert als Unterzeile
                NavigationLink(value: EinstellungenZiel(seite: .benutzername)) {
                    EinstellungsZeile(titel: "Benutzername", symbol: "person",
                                      unter: (profil?.name).flatMap { $0.isEmpty ? nil : "@\($0)" } ?? "Noch keiner – jetzt festlegen")
                }
                EinstellungsZeile(titel: "E-Mail", symbol: "envelope", unter: konto.email ?? "")
                NavigationLink(value: EinstellungenZiel(seite: .passwort)) {
                    EinstellungsZeile(titel: "Passwort ändern", symbol: "lock")
                }
            }
            if let p = profil, !p.name.isEmpty {
                Section {
                    Toggle(isOn: Binding(get: { p.creator }, set: { v in Task { await setzen(["creator": v]) } })) {
                        EinstellungsZeile(titel: "Creator-Konto", symbol: "star")   // Web: ag-ic star
                    }
                } header: {
                    Text("Creator")
                } footer: {
                    Text("Auch Leute, mit denen du nicht befreundet bist, können dich abonnieren und sehen deine öffentlichen Beiträge in Entdecken. Deine Abonnenten-Zahl ist dann für alle sichtbar.")
                }
            }
            if let fehler {
                Section { Text(fehler).foregroundStyle(Farbe.loeschen) }
            }
            Section {
                // wie Web: gedämpft roter Knopf volle Breite mit Papierkorb
                Button(role: .destructive, action: kontoLoeschen) {
                    Label("Konto löschen", systemImage: "trash").frame(maxWidth: .infinity)
                }
                .foregroundStyle(Farbe.loeschen)
                .listRowBackground(Farbe.loeschen.opacity(0.14))
            }
        }
        .navigationTitle("Konto")
        .navigationBarTitleDisplayMode(.large)   // wie die Unterseiten der Web-App (großer Titel)
        .photosPicker(isPresented: $waehlen, selection: $auswahl, matching: .images)
        .confirmationDialog("Profilbild", isPresented: $bildFrage) {
            Button("Anderes Bild wählen") { Task { await MediathekZugriff.beiBedarfFragen(); waehlen = true } }
            Button("Entfernen", role: .destructive) { entfernenFrage = true }
        }
        // wie avMenu: Entfernen mit eigener Rückfrage
        .alert("Profilbild entfernen?", isPresented: $entfernenFrage) {
            Button("Abbrechen", role: .cancel) {}
            Button("Entfernen", role: .destructive) { Task { await bildEntfernen() } }
        }
        .onChange(of: auswahl) { _, neu in
            guard let neu else { return }
            auswahl = nil
            Task { await bildSetzen(neu) }
        }
    }

    private func setzen(_ felder: [String: Any]) async {
        guard !Beispielschutz.an else { return }
        do { try await Firestore.firestore().collection("profiles").document(uid).setData(felder, merge: true); fehler = nil }
        catch { fehler = "Ändern fehlgeschlagen." }
    }

    /// Profilbild: quadratisch aus der Mitte, 480 px, JPEG (Web avCrop AVZ = 480), nach Storage
    private func bildSetzen(_ item: PhotosPickerItem) async {
        arbeitet = true
        defer { arbeitet = false }
        guard let d = try? await item.loadTransferable(type: Data.self), let b = UIImage(data: d), let j = Self.quadrat(b, kante: 480) else {
            fehler = "Bild konnte nicht gelesen werden."
            return
        }
        let alt = altePfad()
        if let f = await Self.hochladen(uid: uid, jpeg: j, alt: alt) { fehler = f } else { fehler = nil }
    }

    private func bildEntfernen() async {
        arbeitet = true
        defer { arbeitet = false }
        if let f = await Self.entfernen(uid: uid, alt: altePfad()) { fehler = f } else { fehler = nil }
    }

    private func altePfad() -> String? {
        guard let b = profil?.bild, b.hasPrefix("st:profiles/\(uid)/") else { return nil }
        return String(b.dropFirst(3))
    }

    static func quadrat(_ b: UIImage, kante: CGFloat) -> Data? {
        let s = min(b.size.width, b.size.height)
        guard s > 0 else { return nil }
        let k = min(kante, s)
        let f = UIGraphicsImageRendererFormat.default(); f.scale = 1
        let bild = UIGraphicsImageRenderer(size: CGSize(width: k, height: k), format: f).image { _ in
            let z = k / s
            b.draw(in: CGRect(x: -(b.size.width - s) / 2 * z, y: -(b.size.height - s) / 2 * z, width: b.size.width * z, height: b.size.height * z))
        }
        return bild.jpegData(compressionQuality: 0.85)
    }

    nonisolated static func hochladen(uid: String, jpeg: Data, alt: String?) async -> String? {
        if Beispielschutz.an { return Beispielschutz.text }
        let h = SHA256.hash(data: jpeg).prefix(16).map { String(format: "%02x", $0) }.joined()
        let pfad = "profiles/\(uid)/av_\(h)"
        let m = StorageMetadata(); m.contentType = "image/jpeg"
        do {
            _ = try await Storage.storage().reference(withPath: pfad).putDataAsync(jpeg, metadata: m)
            try await Firestore.firestore().collection("profiles").document(uid)
                .setData(["photoSt": "st:" + pfad, "photo": FieldValue.delete()], merge: true)
            if let alt, alt != pfad { try? await Storage.storage().reference(withPath: alt).delete() }
            return nil
        } catch {
            return "Profilbild nicht gespeichert."
        }
    }

    nonisolated static func entfernen(uid: String, alt: String?) async -> String? {
        if Beispielschutz.an { return Beispielschutz.text }
        do {
            try await Firestore.firestore().collection("profiles").document(uid)
                .setData(["photoSt": FieldValue.delete(), "photo": FieldValue.delete()], merge: true)
            if let alt { try? await Storage.storage().reference(withPath: alt).delete() }
            return nil
        } catch { return "Entfernen fehlgeschlagen." }
    }
}

struct BenutzernameSeite: View {
    let uid: String
    @Environment(\.dismiss) private var zurueck
    @State private var name = ""
    @State private var meldung: String?
    @State private var arbeitet = false
    @FocusState private var fokus: Bool

    var body: some View {
        List {
            Section {
                TextField("z. B. ferdinand", text: $name)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($fokus)
                    .submitLabel(.done)
                    .onSubmit { Task { await speichern() } }
            } footer: {
                Text(meldung ?? "3–20 Zeichen: Buchstaben, Zahlen, Punkt, Minus oder Unterstrich. Unter diesem Namen finden dich andere.")
            }
        }
        .navigationTitle("Benutzername")
        .navigationBarTitleDisplayMode(.large)   // wie die Unterseiten der Web-App (großer Titel)
        .safeAreaInset(edge: .bottom) {
            HauptAktion(titel: "Speichern") { Task { await speichern() } }
                .disabled(arbeitet)
        }
        .onAppear {
            name = ProfilLader.shared.profil(uid)?.name ?? ""
            fokus = true
        }
    }

    private func speichern() async {
        let n = name.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "^@", with: "", options: .regularExpression)
        guard n.range(of: "^[a-zA-Z0-9._-]{3,20}$", options: .regularExpression) != nil else {
            meldung = "3–20 Zeichen: Buchstaben, Zahlen, Punkt, Minus oder Unterstrich."
            return
        }
        arbeitet = true
        meldung = "Wird gespeichert …"
        let alt = ProfilLader.shared.profil(uid)?.nameKlein
        let f = await Self.belegen(uid: uid, name: n, alt: alt)
        arbeitet = false
        if let f { meldung = f == "taken" ? "@\(n) ist schon vergeben." : "Speichern fehlgeschlagen." } else { zurueck() }
    }

    /// Wie nameClaim: usernames/{klein} = {uid} belegen und ins Profil schreiben, in einer Transaktion
    nonisolated static func belegen(uid: String, name: String, alt: String?) async -> String? {
        if Beispielschutz.an { return Beispielschutz.text }
        let klein = name.lowercased()
        return await withCheckedContinuation { (fort: CheckedContinuation<String?, Never>) in
            let db = Firestore.firestore()   // im Rumpf dieselbe Datenbank, auch wenn inzwischen der Rundgang offen ist
            db.runTransaction({ (tx, fehler) -> Any? in
                let db = db
                let ref = db.collection("usernames").document(klein)
                do {
                    let s = try tx.getDocument(ref)
                    if s.exists, (s.data()?["uid"] as? String) != uid {
                        fehler?.pointee = NSError(domain: "yovamo", code: 1, userInfo: [NSLocalizedDescriptionKey: "taken"])
                        return nil
                    }
                    if !s.exists { tx.setData(["uid": uid], forDocument: ref) }
                } catch let e as NSError {
                    fehler?.pointee = e
                    return nil
                }
                if let alt, !alt.isEmpty, alt != klein { tx.deleteDocument(db.collection("usernames").document(alt)) }
                tx.setData(["name": name, "nameLower": klein], forDocument: db.collection("profiles").document(uid), merge: true)
                return nil
            }, completion: { _, f in
                fort.resume(returning: f.map { ($0 as NSError).localizedDescription == "taken" ? "taken" : "fehler" })
            })
        }
    }
}

struct PasswortSeite: View {
    @Environment(\.dismiss) private var zurueck
    @State private var alt = ""
    @State private var neu = ""
    @State private var neu2 = ""
    @State private var meldung: String?
    @State private var arbeitet = false
    @State private var fertig = false

    var body: some View {
        List {
            Section {
                SecureField("Aktuelles Passwort", text: $alt).textContentType(.password)
                SecureField("Neues Passwort", text: $neu).textContentType(.newPassword)
                SecureField("Neues Passwort wiederholen", text: $neu2).textContentType(.newPassword)
            } footer: {
                if let meldung { Text(meldung).foregroundStyle(Farbe.loeschen) }
            }
        }
        .navigationTitle("Passwort ändern")
        .navigationBarTitleDisplayMode(.large)   // wie die Unterseiten der Web-App (großer Titel)
        .safeAreaInset(edge: .bottom) {
            HauptAktion(titel: "Passwort ändern") { Task { await aendern() } }
                .disabled(arbeitet)
        }
        .alert("Passwort geändert", isPresented: $fertig) {
            Button("OK") { zurueck() }
        }
    }

    private func aendern() async {
        if alt.isEmpty { meldung = "Bitte dein aktuelles Passwort eingeben."; return }
        if neu.count < 6 { meldung = "Das neue Passwort braucht mindestens 6 Zeichen."; return }
        if neu != neu2 { meldung = "Die beiden neuen Passwörter sind nicht gleich."; return }
        if neu == alt { meldung = "Das neue Passwort ist dasselbe wie das alte."; return }
        arbeitet = true
        meldung = await Self.setzen(alt: alt, neu: neu)
        arbeitet = false
        if meldung == nil { fertig = true }
    }

    nonisolated static func setzen(alt: String, neu: String) async -> String? {
        if Beispielschutz.an { return Beispielschutz.text }
        guard let u = Auth.auth().currentUser, let mail = u.email else { return "Nicht angemeldet." }
        do {
            _ = try await u.reauthenticate(with: EmailAuthProvider.credential(withEmail: mail, password: alt))
            try await u.updatePassword(to: neu)
            return nil
        } catch {
            switch AuthErrorCode(rawValue: (error as NSError).code) {
            case .wrongPassword, .invalidCredential: return "Das aktuelle Passwort stimmt nicht."
            case .tooManyRequests: return "Zu viele Versuche – bitte später erneut."
            case .weakPassword: return "Das neue Passwort ist zu schwach."
            case .networkError: return "Zum Ändern bitte online gehen."
            default: return "Ändern fehlgeschlagen."
            }
        }
    }
}

// MARK: Privatsphäre

struct PrivatsphaereEinstellungen: View {
    let uid: String
    @State private var neuPrivat = GeraeteEinstellung.neuPrivat
    @State private var teilen = GeraeteEinstellung.empfehlungenTeilen
    @State private var storyStunden = 48
    @State private var fehler: String?

    private var profil: Profil? { ProfilLader.shared.profil(uid) }

    var body: some View {
        List {
            Section {
                SegmentZeile(titel: "Stories sichtbar", symbol: "clock", wahl: Binding(get: { storyStunden }, set: { storyDauer($0) })) {
                    Text("24 h").tag(24)
                    Text("48 h").tag(48)
                }
                NavigationLink(value: EinstellungenZiel(seite: .storyArchiv)) { EinstellungsZeile(titel: "Story-Archiv", symbol: "bookmark") } // Teilen-Thread; Wert-Link (Stapel mit Pfad, FALLEN 9)
            } header: {
                Text("Stories")
            } footer: {
                Text("Abgelaufene Stories, nur für dich")
            }
            Section {
                SegmentZeile(titel: "Neues startet als", symbol: "eye", wahl: Binding(get: { neuPrivat }, set: { neuPrivat = $0; GeraeteEinstellung.neuPrivat = $0 })) {
                    Text("Reise").tag(false)
                    Text("Privat").tag(true)
                }
                // wie Web (ag-row mit Symbol im Kreis): Schalter-Zeilen mit Symbol, Erklärungen gesammelt darunter
                Toggle(isOn: Binding(get: { teilen }, set: { teilen = $0; GeraeteEinstellung.empfehlungenTeilen = $0 })) {
                    EinstellungsZeile(titel: "Veröffentlichte Orte teilen", symbol: "square.and.arrow.up")
                }
                // wie locshareset: Standort mit Mitreisenden/Beobachtern während laufender gemeinsamer Reisen; aus = Privatsphäre-Modus
                Toggle(isOn: Binding(get: { !MitreisendeStandort.shared.geist }, set: { MitreisendeStandort.shared.geistSetzen(!$0) })) {
                    EinstellungsZeile(titel: "Standort teilen", symbol: "mappin")
                }
                Toggle(isOn: Binding(get: { !(profil?.versteckt ?? false) }, set: { v in Task { await setzen(["hide": !v]) } })) {
                    EinstellungsZeile(titel: "In der Suche auffindbar", symbol: "safari")
                }
            } header: {
                Text("Wer deine Inhalte sieht")
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    Text("**Neues startet als:** Orte, Fotos, Notizen")
                    Text("**Veröffentlichte Orte teilen:** Nur Orte, die du in den Details unter „Sichtbarkeit“ bewusst für Freunde veröffentlichst, erscheinen bei deinen Freunden unter „Entdecken“ und als Vorschlag – mit Bewertung, öffentlicher Notiz und Fotos. Private Notizen und Fotos nie.")
                    Text("**Standort teilen:** Nur während einer laufenden gemeinsamen Reise, mit Mitreisenden und Beobachtern. Aus = Privatsphäre-Modus.")
                    Text("**In der Suche auffindbar:** Andere finden dich über deinen Benutzernamen. Aus: nur noch über deinen Einladungslink; Freunde sehen dich weiter.")
                }
            }
            Section("Wer mit dir in Kontakt kommt") {
                kontakt("msg", "Nachrichten", "Wer dir schreiben darf", symbol: "bubble.left")
                kontakt("inv", "Einladungen", "Wer dich zu Reisen einladen darf", symbol: "airplane")
                // Web: Textzeile „Kommentare“ (ag-txt)
                EinstellungsZeile(titel: "Kommentare", symbol: "note.text", unter: "Kommentieren können nur Personen in deiner Reise (Mitreisende und Beobachter), die du selbst einlädst.")
            }
            ChatPrivatsphaere(uid: uid)
            Section("Personen") {
                // wie Web (Personen): Zeilen mit Symbol im Kreis und Unterzeile
                NavigationLink(value: FreundeZiel()) {
                    EinstellungsZeile(titel: "Freunde und Gruppen", symbol: "person.2", unter: "Freunde, Abos, deine Freundesgruppen")
                }
                NavigationLink(value: EinstellungenZiel(seite: .blockiert)) {
                    let n = Sicherheit.shared.blockiert.count
                    EinstellungsZeile(titel: "Blockiert", symbol: "nosign", unter: n == 0 ? "Niemand" : n == 1 ? "1 Person" : "\(n) Personen")
                }
            }
            if let fehler { Section { Text(fehler).foregroundStyle(Farbe.loeschen) } }
        }
        .navigationTitle("Privatsphäre")
        .navigationBarTitleDisplayMode(.large)   // wie die Unterseiten der Web-App (großer Titel)
        .task {
            let lokal = UserDefaults.standard.integer(forKey: "rp-stdur-\(uid)")
            storyStunden = lokal == 24 ? 24 : 48
        }
    }

    /// Web pvGet: msg Standard „Freunde“, inv Standard „Alle“
    private func kontakt(_ k: String, _ titel: String, _ unter: String, symbol: String) -> some View {
        let v = ProfilLader.shared.profil(uid)?.kontakt[k] ?? (k == "msg" ? "f" : "a")
        return SegmentZeile(titel: titel, symbol: symbol, unter: unter, wahl: Binding(get: { v == "a" ? "a" : "f" }, set: { neu in Task { await pvSetzen(k, neu) } })) {
            Text("Freunde").tag("f")
            Text("Alle").tag("a")
        }
    }

    /// merge: true führt Maps zusammen – rd/on bleiben erhalten
    private func pvSetzen(_ k: String, _ v: String) async {
        await setzen(["pv": [k: v]])
    }

    private func setzen(_ felder: [String: Any]) async {
        guard !Beispielschutz.an else { return }
        do { try await Firestore.firestore().collection("profiles").document(uid).setData(felder, merge: true); fehler = nil }
        catch { fehler = "Ändern fehlgeschlagen." }
    }

    private func storyDauer(_ h: Int) {
        guard !Beispielschutz.an else { return }
        storyStunden = h
        UserDefaults.standard.set(h, forKey: "rp-stdur-\(uid)")
        Task {
            try? await Firestore.firestore().collection("users").document(uid).collection("cfg").document("story").setData(["dur": h], merge: true)
        }
    }
}

struct BlockiertSeite: View {
    @State private var fehler: String?
    private var s: Sicherheit { Sicherheit.shared }

    var body: some View {
        List {
            if s.liste.isEmpty {
                ContentUnavailableView("Niemand blockiert", systemImage: "nosign")
                    .listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(s.liste, id: \.uid) { b in
                        HStack(spacing: 12) {
                            ProfilBild(uid: b.uid, groesse: 36)
                            Text(b.name.isEmpty ? ProfilLader.shared.name(b.uid) : b.name).lineLimit(1)
                            Spacer()
                            Button("Freigeben") {
                                Task {
                                    do { try await s.freigeben(b.uid) } catch { fehler = "Freigeben fehlgeschlagen." }
                                }
                            }
                            .buttonStyle(.glass)
                        }
                    }
                } footer: {
                    Text(fehler ?? "Blockierte können dir nicht schreiben, dich nicht anfragen und dein Profil nicht öffnen. Sie werden nicht benachrichtigt.")
                }
            }
        }
        .navigationTitle("Blockiert")
        .navigationBarTitleDisplayMode(.large)   // wie die Unterseiten der Web-App (großer Titel)
    }
}
