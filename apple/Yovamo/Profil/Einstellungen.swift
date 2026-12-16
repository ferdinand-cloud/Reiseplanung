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
                            Circle().fill(Farbe.akzent).frame(width: 7, height: 7)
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
                Button("Abmelden", role: .destructive) { abmeldenFrage = true }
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

// MARK: Mitteilungen, App und Karte, Daten, Hilfe und Info (wie accSubHTML s-mitt/s-app/s-daten/s-hilfe)

struct MitteilungenEinstellungen: View {
    var body: some View {
        List {
            Section("Push") {
                // Push aufs iPhone erlaubt/verbietet man in iOS selbst; die App bekommt Push mit dem Apple-Konto
                if let u = URL(string: UIApplication.openNotificationSettingsURLString) {
                    Link(destination: u) { EinstellungsZeile(titel: "Mitteilungen in den iPhone-Einstellungen", symbol: "app.badge") }
                        .foregroundStyle(Farbe.text)
                }
            }
            Section {
                NavigationLink(value: MitteilungenZiel()) { EinstellungsZeile(titel: "Alle Mitteilungen", symbol: "bell") }
            } footer: {
                Text("Unter „Mitteilungen“ im Profil steht alles weiterhin. Stumm schaltest du einen Chat im Chat über den Namen oben.")
            }
            Section {
                EinstellungsZeile(titel: "Reise-Erinnerungen", symbol: "calendar", unter: "Noch nicht verfügbar")
                    .opacity(0.55)
            }
        }
        .navigationTitle("Mitteilungen")
        .navigationBarTitleDisplayMode(.large)   // wie die Unterseiten der Web-App (großer Titel)
    }
}

struct AppEinstellungen: View {
    @AppStorage("entdecken.quelle") private var quelle = EntdeckenListe.Quelle.alle.rawValue
    @AppStorage(Erscheinungsbild.schluessel) private var erscheinung = ""

    var body: some View {
        // Reihenfolge wie Web s-app: Erscheinungsbild · Offline und Speicher · Gerätezugriff, dann „Was du siehst“
        List {
            Section {
                Picker(selection: $erscheinung) {
                    Text("Auto").tag("")
                    Text("Hell").tag("hell")
                    Text("Dunkel").tag("dunkel")
                } label: { EinstellungsZeile(titel: "Erscheinungsbild", symbol: "sun.max") }
                // Web: s-off „Offline und Speicher“, s-geraet „Gerätezugriff“
                NavigationLink(value: EinstellungenZiel(seite: .speicher)) {
                    EinstellungsZeile(titel: "Offline und Speicher", symbol: "arrow.down.circle", unter: "Offline-Karten, Stadtpakete, Zwischenspeicher")
                }
                NavigationLink(value: EinstellungenZiel(seite: .geraete)) {
                    EinstellungsZeile(titel: "Gerätezugriff", symbol: "iphone", unter: "Standort, Kamera, Fotos, Mikrofon")
                }
            } footer: {
                Text("Auto folgt dem iPhone. Sprache richtet sich nach den iPhone-Einstellungen.")
            }
            Section("Was du siehst") {
                Picker(selection: $quelle) {
                    Text("Abos").tag(EntdeckenListe.Quelle.abos.rawValue)
                    Text("Freunde").tag(EntdeckenListe.Quelle.freunde.rawValue)
                    Text("Alle").tag(EntdeckenListe.Quelle.alle.rawValue)
                } label: { EinstellungsZeile(titel: "Entdecken zeigt", symbol: "globe") }
            }
        }
        .navigationTitle("App und Karte")
        .navigationBarTitleDisplayMode(.large)   // wie die Unterseiten der Web-App (großer Titel)
    }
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
    private var version: String {
        let i = Bundle.main.infoDictionary
        return "\(i?["CFBundleShortVersionString"] as? String ?? "?") (\(i?["CFBundleVersion"] as? String ?? "?"))"
    }

    var body: some View {
        List {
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
                Link(destination: Recht.datenschutz) { EinstellungsZeile(titel: "Datenschutz", symbol: "hand.raised") }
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
                    Button { if profil?.bild == nil { waehlen = true } else { bildFrage = true } } label: {
                        ProfilBild(uid: uid, groesse: 96)
                            .overlay { if arbeitet { ProgressView() } }
                    }
                    .buttonStyle(.plain)
                    .disabled(arbeitet || (profil?.name ?? "").isEmpty)
                    Button(profil?.bild == nil ? "Profilbild hinzufügen" : "Profilbild ändern") {
                        if profil?.bild == nil { waehlen = true } else { bildFrage = true }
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
                NavigationLink(value: EinstellungenZiel(seite: .benutzername)) {
                    LabeledContent("Benutzername", value: (profil?.name).map { $0.isEmpty ? "Noch keiner" : "@\($0)" } ?? "Noch keiner")
                }
                LabeledContent("E-Mail", value: konto.email ?? "")
                NavigationLink("Passwort ändern", value: EinstellungenZiel(seite: .passwort))
            }
            if let p = profil, !p.name.isEmpty {
                Section {
                    Toggle("Creator-Konto", isOn: Binding(get: { p.creator }, set: { v in Task { await setzen(["creator": v]) } }))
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
                Button("Konto löschen", role: .destructive, action: kontoLoeschen)
                    .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("Konto")
        .navigationBarTitleDisplayMode(.large)   // wie die Unterseiten der Web-App (großer Titel)
        .photosPicker(isPresented: $waehlen, selection: $auswahl, matching: .images)
        .confirmationDialog("Profilbild", isPresented: $bildFrage) {
            Button("Anderes Bild wählen") { waehlen = true }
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
        let klein = name.lowercased()
        return await withCheckedContinuation { (fort: CheckedContinuation<String?, Never>) in
            Firestore.firestore().runTransaction({ (tx, fehler) -> Any? in
                let db = Firestore.firestore()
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
                Picker("Stories sichtbar", selection: Binding(get: { storyStunden }, set: { storyDauer($0) })) {
                    Text("24 h").tag(24)
                    Text("48 h").tag(48)
                }
                NavigationLink(value: EinstellungenZiel(seite: .storyArchiv)) { Label("Story-Archiv", systemImage: "archivebox") } // Teilen-Thread; Wert-Link (Stapel mit Pfad, FALLEN 9)
            } header: {
                Text("Stories")
            } footer: {
                Text("Abgelaufene Stories, nur für dich")
            }
            Section {
                Picker("Neues startet als", selection: Binding(get: { neuPrivat }, set: { neuPrivat = $0; GeraeteEinstellung.neuPrivat = $0 })) {
                    Text("Reise").tag(false)
                    Text("Privat").tag(true)
                }
                Toggle(isOn: Binding(get: { teilen }, set: { teilen = $0; GeraeteEinstellung.empfehlungenTeilen = $0 })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Veröffentlichte Orte teilen")
                        Text("Nur Orte, die du unter „Sichtbarkeit“ bewusst veröffentlichst, erscheinen bei deinen Freunden unter „Entdecken“ – mit Bewertung, öffentlicher Notiz und Fotos. Private Notizen und Fotos nie.")
                            .font(.footnote).foregroundStyle(Farbe.leise)
                    }
                }
                // wie locshareset: Standort mit Mitreisenden/Beobachtern während laufender gemeinsamer Reisen; aus = Privatsphäre-Modus
                Toggle(isOn: Binding(get: { !MitreisendeStandort.shared.geist }, set: { MitreisendeStandort.shared.geistSetzen(!$0) })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Standort teilen")
                        Text("Nur während einer laufenden gemeinsamen Reise, mit Mitreisenden und Beobachtern. Aus = Privatsphäre-Modus.")
                            .font(.footnote).foregroundStyle(Farbe.leise)
                    }
                }
                Toggle(isOn: Binding(get: { !(profil?.versteckt ?? false) }, set: { v in Task { await setzen(["hide": !v]) } })) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("In der Suche auffindbar")
                        Text("Andere finden dich über deinen Benutzernamen. Aus: nur noch über deinen Einladungslink; Freunde sehen dich weiter.").font(.footnote).foregroundStyle(Farbe.leise)
                    }
                }
            } header: {
                Text("Wer deine Inhalte sieht")
            } footer: {
                Text("„Neues startet als“ gilt für neue Orte und Fotos von diesem Gerät.")
            }
            Section("Wer mit dir in Kontakt kommt") {
                kontakt("msg", "Wer dir schreiben darf")
                kontakt("inv", "Wer dich zu Reisen einladen darf")
            }
            ChatPrivatsphaere(uid: uid)
            Section("Personen") {
                NavigationLink(value: FreundeZiel()) { Label("Freunde", systemImage: "person.2") }
                NavigationLink(value: EinstellungenZiel(seite: .blockiert)) {
                    LabeledContent {
                        Text("\(Sicherheit.shared.blockiert.count)")
                    } label: {
                        Label("Blockiert", systemImage: "nosign")
                    }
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
    private func kontakt(_ k: String, _ titel: String) -> some View {
        let v = ProfilLader.shared.profil(uid)?.kontakt[k] ?? (k == "msg" ? "f" : "a")
        return Picker(titel, selection: Binding(get: { v == "a" ? "a" : "f" }, set: { neu in Task { await pvSetzen(k, neu) } })) {
            Text("Freunde").tag("f")
            Text("Alle").tag("a")
        }
    }

    /// merge: true führt Maps zusammen – rd/on bleiben erhalten
    private func pvSetzen(_ k: String, _ v: String) async {
        await setzen(["pv": [k: v]])
    }

    private func setzen(_ felder: [String: Any]) async {
        do { try await Firestore.firestore().collection("profiles").document(uid).setData(felder, merge: true); fehler = nil }
        catch { fehler = "Ändern fehlgeschlagen." }
    }

    private func storyDauer(_ h: Int) {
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
